import SwiftUI
import UIKit
import Compression
import AskesisCoeur

extension LecteurGeste {
    /// L'image suivante, prête à poser sur un calque.
    func imageSuivante() -> CGImage? {
        guard let octets = NSMutableData(length: taille), suivante(octets.mutableBytes) else { return nil }
        return CGImage.geste(octets, largeur, hauteur)
    }
}

extension CGImage {
    /// Les octets d'un geste (BVRA prémultiplié) : le format des calques, iOS les pose sans rien convertir.
    static func geste(_ octets: NSData, _ largeur: Int, _ hauteur: Int) -> CGImage? {
        guard let source = CGDataProvider(data: octets as CFData), let couleurs = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: largeur, height: hauteur, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: largeur * 4, space: couleurs,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little),
                       provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// Les images d'un geste : lues à mesure en tâche de fond, plus vite qu'elles ne passent, et gardées serrées (LZ4 : une trentaine de
/// mégaoctets au lieu de cent quarante), puisque le retour les redemande à l'envers.
final class ImagesGeste: @unchecked Sendable {
    let entete: LecteurGeste.Entete
    private let lecteur: LecteurGeste
    private let verrou = NSLock()
    private var serrees: [Data] = []
    private var annule = false

    init?(_ url: URL) {
        guard let octets = try? Data(contentsOf: url), let lecteur = LecteurGeste(octets) else { return nil }
        self.lecteur = lecteur
        entete = lecteur.entete
    }

    /// Combien d'images sont là.
    var pretes: Int { verrou.withLock { serrees.count } }

    func annuler() { verrou.withLock { annule = true } }

    /// Lit tout le geste, ou seulement sa première image. À appeler une fois, hors du fil principal.
    func lire(seulementLaPremiere: Bool, premiere: (CGImage) -> Void) {
        let taille = lecteur.taille
        // Une image qui ne se serre pas est gardée telle quelle (la même taille : `image` la reconnaît).
        let serre = UnsafeMutablePointer<UInt8>.allocate(capacity: taille)
        defer { serre.deallocate() }
        while !verrou.withLock({ annule }), let octets = NSMutableData(length: taille), lecteur.suivante(octets.mutableBytes) {
            if pretes == 0, let image = CGImage.geste(octets, lecteur.largeur, lecteur.hauteur) { premiere(image) }
            if seulementLaPremiere { return }
            let n = compression_encode_buffer(serre, taille, octets.bytes.assumingMemoryBound(to: UInt8.self), taille, nil, COMPRESSION_LZ4)
            let garde = n > 0 && n < taille ? Data(bytes: serre, count: n) : octets as Data
            verrou.withLock { serrees.append(garde) }
        }
    }

    func image(_ i: Int) -> CGImage? {
        guard let serre = verrou.withLock({ serrees.indices.contains(i) ? serrees[i] : nil }) else { return nil }
        let taille = lecteur.taille
        if serre.count == taille { return CGImage.geste(serre as NSData, lecteur.largeur, lecteur.hauteur) }
        guard let octets = NSMutableData(length: taille) else { return nil }
        let n = serre.withUnsafeBytes { compression_decode_buffer(octets.mutableBytes.assumingMemoryBound(to: UInt8.self), taille, $0.bindMemory(to: UInt8.self).baseAddress!, serre.count, nil, COMPRESSION_LZ4) }
        return n == taille ? CGImage.geste(octets, lecteur.largeur, lecteur.hauteur) : nil
    }
}

/// Un geste en boucle, sans fond : le retour, puis l'aller. Une seule image, la fin du geste, si l'iPhone réduit les mouvements.
struct GesteEnBoucle: UIViewRepresentable {
    let url: URL
    var immobile = false
    #if DEBUG
    /// Pour les tests : `VueGeste.mesurer`.
    var mesurer: ((String) -> Void)?
    #endif

    func makeUIView(context: Context) -> VueGeste {
        let vue = VueGeste()
        #if DEBUG
        vue.mesurer = mesurer
        #endif
        vue.configurer(url, immobile: immobile)
        return vue
    }

    func updateUIView(_ vue: VueGeste, context: Context) { if vue.url != url || vue.immobile != immobile { vue.configurer(url, immobile: immobile) } }

    static func dismantleUIView(_ vue: VueGeste, coordinator: ()) { vue.arreter() }
}

final class VueGeste: UIView {
    private(set) var url: URL?
    private(set) var immobile = false
    private var images: ImagesGeste?
    /// L'ordre des images dans la boucle, et où l'on en est (en secondes).
    private var ordre: [Int] = []
    private var position = 0.0
    private var dernier: CFTimeInterval?
    private var horloge: CADisplayLink?
    /// L'image à l'écran, puis celle d'après, préparée hors du fil principal.
    private var montree = -1
    private var suivante: (numero: Int, image: CGImage)?
    private var enPreparation = false
    private static let atelier = DispatchQueue(label: "geste", qos: .userInitiated, attributes: .concurrent)
    #if DEBUG
    /// Pour les tests, deux secondes après l'ouverture : quand la première image s'est posée et quand tout était lu (en millisecondes), et
    /// combien d'images sont passées.
    var mesurer: ((String) -> Void)?
    private var ouverture = 0.0, premiere = 0, lu = 0, passees = 0
    private var depuis: Int { Int((CACurrentMediaTime() - ouverture) * 1000) }
    #endif

    func configurer(_ url: URL, immobile: Bool) {
        arreter()
        #if DEBUG
        (ouverture, premiere, lu, passees) = (CACurrentMediaTime(), 0, 0, 0)
        if mesurer != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, self.url == url else { return }
                self.mesurer?("premiere \(self.premiere) tout \(self.lu) passees \(self.passees)")
            }
        }
        #endif
        self.url = url
        self.immobile = immobile
        backgroundColor = .clear
        isUserInteractionEnabled = false
        layer.contentsGravity = .resizeAspect
        guard let images = ImagesGeste(url) else { return }
        self.images = images
        ordre = LecteurGeste.boucle(images.entete.images)
        Self.atelier.async { [weak self] in
            images.lire(seulementLaPremiere: immobile) { image in
                DispatchQueue.main.async { if let self, self.images === images { self.poser(image, 0) } }
            }
            #if DEBUG
            DispatchQueue.main.async { if let self, self.images === images { self.lu = self.depuis } }
            #endif
        }
        reveiller()
    }

    func arreter() {
        images?.annuler()
        horloge?.invalidate()
        (horloge, images, url, suivante, dernier) = (nil, nil, nil, nil, nil)
        (montree, position, enPreparation) = (-1, 0, false)
    }

    /// L'horloge tient la vue en vie : elle ne tourne que tant qu'on la voit. (iOS l'arrête aussi quand l'app part en arrière-plan.)
    override func didMoveToWindow() {
        super.didMoveToWindow()
        reveiller()
    }

    private func reveiller() {
        horloge?.invalidate()
        (horloge, dernier) = (nil, nil)
        guard window != nil, !immobile, let images, ordre.count > 1 else { return }
        let h = CADisplayLink(target: self, selector: #selector(avancer)), cadence = Float(images.entete.cadence)
        h.preferredFrameRateRange = CAFrameRateRange(minimum: cadence, maximum: 3 * cadence, preferred: cadence)
        h.add(to: .main, forMode: .common)
        horloge = h
    }

    @objc private func avancer(_ h: CADisplayLink) {
        guard let images else { return }
        let voulue = position + min(h.timestamp - (dernier ?? h.timestamp), 0.25)
        dernier = h.timestamp
        let rang = Int(voulue * Double(images.entete.cadence) + 0.01) % ordre.count, i = ordre[rang]
        if i != montree {
            // Pas encore prête : celle d'avant reste, et le temps l'attend. Aucune image n'est sautée.
            guard let s = suivante, s.numero == i else { return preparer(position) }
            poser(s.image, i)
            suivante = nil
        }
        position = voulue
        preparer(voulue)
    }

    private func poser(_ image: CGImage, _ i: Int) {
        #if DEBUG
        if montree == -1 { premiere = depuis }
        passees += 1
        #endif
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = image
        CATransaction.commit()
        montree = i
    }

    /// Prépare la première image différente de celle qu'on voit, à partir d'ici dans la boucle.
    private func preparer(_ position: Double) {
        guard !enPreparation, let images else { return }
        let rang = Int(position * Double(images.entete.cadence) + 0.01)
        guard let i = (rang..<(rang + ordre.count)).lazy.map({ self.ordre[$0 % self.ordre.count] }).first(where: { $0 != self.montree }),
              suivante?.numero != i, i < images.pretes else { return }
        enPreparation = true
        Self.atelier.async { [weak self] in
            let image = images.image(i)
            DispatchQueue.main.async {
                guard let self, self.images === images else { return }
                self.enPreparation = false
                if let image { self.suivante = (i, image) }
            }
        }
    }
}
