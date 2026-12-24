import AVFoundation
import ImageIO
import SwiftUI
import UIKit
import AskesisCoeur

/// La mesure d'une photo de repas lue dans le fichier même : la carte de profondeur que l'iPhone y range (capteur LiDAR,
/// double objectif, mode Portrait) et la focale (EXIF). Une profondeur seulement relative ne mesure rien : pas de mesure.
enum MesureProfondeur {
    static func depuis(_ donnees: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(donnees as CFData, nil),
              let proprietes = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = proprietes[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let focale = (exif[kCGImagePropertyExifFocalLenIn35mmFilm] as? NSNumber)?.doubleValue,
              let distance = distanceAuCentre(source) else { return nil }
        let l = (proprietes[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let h = (proprietes[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        // La photo telle qu'on la voit : tournée d'un quart de tour pour les orientations 5 à 8.
        let orientation = (proprietes[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let tournee = (5...8).contains(orientation)
        return MesurePhoto.texte(distance: distance, focale35: focale, largeur: tournee ? h : l, hauteur: tournee ? l : h)
    }

    /// La distance (en mètres) au centre de la photo : la médiane d'un carré central d'un tiers de côté.
    private static func distanceAuCentre(_ source: CGImageSource) -> Double? {
        let info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeDepth)
            ?? CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, kCGImageAuxiliaryDataTypeDisparity)
        guard let info = info as? [AnyHashable: Any], let brute = try? AVDepthData(fromDictionaryRepresentation: info),
              brute.depthDataAccuracy == .absolute else { return nil }
        let carte = brute.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32).depthDataMap
        CVPixelBufferLockBaseAddress(carte, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(carte, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(carte) else { return nil }
        let l = CVPixelBufferGetWidth(carte), h = CVPixelBufferGetHeight(carte), ligne = CVPixelBufferGetBytesPerRow(carte)
        var valeurs: [Float] = []
        for y in (h / 3)..<(2 * h / 3) {
            let rang = base.advanced(by: y * ligne).assumingMemoryBound(to: Float32.self)
            for x in (l / 3)..<(2 * l / 3) where rang[x].isFinite && rang[x] > 0 { valeurs.append(rang[x]) }
        }
        guard valeurs.count > 20 else { return nil }
        valeurs.sort()
        return Double(valeurs[valeurs.count / 2])
    }
}

/// L'appareil photo du repas, avec la profondeur quand l'iPhone la mesure (LiDAR ou double objectif) : la photo garde sa
/// carte de profondeur, d'où l'on tire la taille réelle de ce qu'elle couvre. Sans appareil (simulateur), l'ancien sélecteur.
struct AppareilRepas: View {
    /// La photo prise, et son fichier d'origine (pour la mesure).
    let choisie: (UIImage, Data?) -> Void
    let fermer: () -> Void
    @State private var camera = CameraProfondeur()
    @State private var refus = false

    var body: some View {
        if CameraProfondeur.disponible {
            ZStack {
                Color.black.ignoresSafeArea()
                ApercuCamera(session: camera.session).ignoresSafeArea()
                VStack {
                    HStack {
                        Button("Annuler", action: fermer)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.black.opacity(0.4), in: Capsule())
                        Spacer()
                        if camera.profondeur {
                            Label("Mesure", systemImage: "ruler")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(.black.opacity(0.4), in: Capsule())
                                .accessibilityLabel("L'iPhone mesure la distance de l'assiette")
                        }
                    }
                    .padding(.horizontal, 16)
                    Spacer()
                    Text("L'assiette entière, un peu de biais")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.black.opacity(0.4), in: Capsule())
                    Button {
                        camera.photographier()
                    } label: {
                        Circle().strokeBorder(.white, lineWidth: 4).frame(width: 76, height: 76)
                            .overlay(Circle().fill(.white).padding(8))
                    }
                    .disabled(camera.enCours)
                    .accessibilityLabel("Prendre la photo")
                    .padding(.bottom, 28)
                }
            }
            .task {
                camera.surPhoto = { image, donnees in
                    choisie(image, donnees)
                    fermer()
                }
                if await camera.demarrer() == false { refus = true }
            }
            .onDisappear { camera.arreter() }
            .alert("Appareil photo", isPresented: $refus) {
                Button("OK", role: .cancel) { fermer() }
            } message: {
                Text("Autorise l'appareil photo pour Askēsis dans Réglages › Askēsis.")
            }
        } else {
            SelecteurAppareil(choisie: { choisie($0, nil) }, fermer: fermer).ignoresSafeArea()
        }
    }
}

/// La session de l'appareil photo : l'objectif qui mesure la profondeur s'il y en a un (LiDAR, double grand-angle,
/// double), sinon le grand-angle.
@MainActor
@Observable
final class CameraProfondeur {
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let sortie = AVCapturePhotoOutput()
    @ObservationIgnored var surPhoto: ((UIImage, Data?) -> Void)?
    @ObservationIgnored private var delegue: DelegueCapture?
    private(set) var profondeur = false
    private(set) var enCours = false

    static var disponible: Bool { AVCaptureDevice.default(for: .video) != nil }

    private static let types: [AVCaptureDevice.DeviceType] = [.builtInLiDARDepthCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]

    func demarrer() async -> Bool {
        guard await AVCaptureDevice.requestAccess(for: .video) else { return false }
        let decouverte = AVCaptureDevice.DiscoverySession(deviceTypes: Self.types, mediaType: .video, position: .back)
        guard let appareil = Self.types.lazy.compactMap({ t in decouverte.devices.first { $0.deviceType == t } }).first,
              let entree = try? AVCaptureDeviceInput(device: appareil) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.inputs.isEmpty, session.canAddInput(entree) { session.addInput(entree) }
        if session.outputs.isEmpty, session.canAddOutput(sortie) { session.addOutput(sortie) }
        sortie.isDepthDataDeliveryEnabled = sortie.isDepthDataDeliverySupported
        session.commitConfiguration()
        profondeur = sortie.isDepthDataDeliveryEnabled
        let s = session
        await Task.detached { s.startRunning() }.value
        return true
    }

    func arreter() {
        let s = session
        Task.detached { s.stopRunning() }
    }

    func photographier() {
        guard !enCours else { return }
        enCours = true
        let reglages = AVCapturePhotoSettings()
        reglages.isDepthDataDeliveryEnabled = sortie.isDepthDataDeliveryEnabled
        reglages.embedsDepthDataInPhoto = sortie.isDepthDataDeliveryEnabled
        // La photo en portrait, comme on tient l'iPhone.
        if let lien = sortie.connection(with: .video), lien.isVideoRotationAngleSupported(90) { lien.videoRotationAngle = 90 }
        let d = DelegueCapture { [weak self] donnees in
            Task { @MainActor in
                guard let self else { return }
                self.enCours = false
                self.delegue = nil
                guard let donnees, let image = UIImage(data: donnees) else { return }
                self.surPhoto?(image, donnees)
            }
        }
        delegue = d
        sortie.capturePhoto(with: reglages, delegate: d)
    }
}

/// Reçoit la photo prise (son fichier, carte de profondeur comprise).
final class DelegueCapture: NSObject, AVCapturePhotoCaptureDelegate {
    private let fin: (Data?) -> Void
    init(_ fin: @escaping (Data?) -> Void) { self.fin = fin }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        fin(error == nil ? photo.fileDataRepresentation() : nil)
    }
}

/// Ce que voit l'objectif.
struct ApercuCamera: UIViewRepresentable {
    let session: AVCaptureSession

    final class Vue: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var apercu: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> Vue {
        let v = Vue()
        v.apercu.session = session
        v.apercu.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: Vue, context: Context) {}
}
