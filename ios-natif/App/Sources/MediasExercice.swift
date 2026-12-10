import SwiftUI
import UIKit
import AVFoundation
import AskesisCoeur

/// Les copies des vidéos de démonstration (bêta) : le dossier `VideosSW` que la chaîne de compilation pose dans l'app, avec
/// pour chaque exercice une vidéo `<identifiant>.mp4` et son aperçu `<identifiant>.jpg`. Sans ce dossier (compilation locale),
/// les exercices montrent leur corps.
enum MediasSW {
    private static let apercus: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 400
        return c
    }()

    static func url(_ identifiant: String, _ ext: String) -> URL? {
        Bundle.main.url(forResource: identifiant, withExtension: ext, subdirectory: "VideosSW")
    }

    static func apercu(_ identifiant: String) -> UIImage? {
        if let deja = apercus.object(forKey: identifiant as NSString) { return deja }
        guard let url = url(identifiant, "jpg"), let image = UIImage(contentsOfFile: url.path) else { return nil }
        apercus.setObject(image, forKey: identifiant as NSString)
        return image
    }
}

/// La vignette d'un exercice (listes, séance, programmes) : l'aperçu de sa vidéo de démonstration, sinon le corps cadré sur
/// le muscle visé (`medaillonExercice`).
struct VignetteExercice: View {
    let exerciceId: String?
    let groupe: String
    var taille: CGFloat = 54
    @Environment(Application.self) private var application
    @Environment(\.colorScheme) private var schema

    private var apercu: UIImage? {
        guard let id = exerciceId, let video = VideosSW.video(id) else { return nil }
        return MediasSW.apercu(video)
    }

    var body: some View {
        Group {
            if let image = apercu {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .background(Color(uiColor: UIColor(hexa: 0x2B2C30)))
            } else {
                PictoGroupe(groupe: groupe, femme: application.sexeFeminin)
                    .padding(4)
                    .background(Color.primary.opacity(0.06))
            }
        }
        .frame(width: taille, height: taille)
        .clipShape(RoundedRectangle(cornerRadius: taille * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Le corps cadré sur un groupe musculaire (haut du corps ou jambes, de face ou de dos), le groupe en couleur cible
/// (`svgSilhouetteGroupe`). Le cardio, qui ne vise aucune zone, allume toute la silhouette.
struct PictoGroupe: View {
    let groupe: String
    let femme: Bool
    @Environment(\.colorScheme) private var schema

    var body: some View {
        let sombre = schema == .dark
        if Mannequin.groupeParSlug.values.contains(groupe) {
            let vue: Mannequin.Vue = Mannequin.groupesVueDos.contains(groupe) ? .dos : .face
            let cadre = Mannequin.cadreSilhouette(jambes: Mannequin.groupesBas.contains(groupe), haut: .torse, vue: vue, femme: femme)
            FigureMannequin(femme: femme, vue: vue, cadre: cadre, couleurs: [groupe: CouleursCorps.cible(sombre)], neutre: sombre ? UIColor(hexa: 0x4D4F57) : UIColor(hexa: 0xCFD0D6),
                            contour: sombre ? UIColor(hexa: 0x34353A) : UIColor(hexa: 0xEDEDF0))
        } else {
            SilhouetteSimple(allumee: groupe == "cardio")
        }
    }
}

/// L'ancien schéma, pour le cardio et les groupes que le mannequin ne connaît pas : une silhouette de traits.
struct SilhouetteSimple: View {
    let allumee: Bool

    var body: some View {
        Canvas { contexte, taille in
            let s = min(taille.width / 100, taille.height / 160)
            let dx = (taille.width - 100 * s) / 2, dy = (taille.height - 160 * s) / 2
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: dx + x * s, y: dy + y * s) }
            let couleur: Color = allumee ? Theme.accent : Color.secondary
            contexte.fill(Path(ellipseIn: CGRect(x: p(37, 4).x, y: p(37, 4).y, width: 26 * s, height: 26 * s)), with: .color(couleur))
            contexte.fill(Path(roundedRect: CGRect(x: p(33, 32).x, y: p(33, 32).y, width: 34 * s, height: 50 * s), cornerRadius: 15 * s), with: .color(couleur))
            func trait(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ largeur: Double) {
                var chemin = Path()
                chemin.move(to: p(x1, y1))
                chemin.addLine(to: p(x2, y2))
                contexte.stroke(chemin, with: .color(couleur), style: StrokeStyle(lineWidth: largeur * s, lineCap: .round))
            }
            trait(35, 38, 18, 80, 10)
            trait(65, 38, 82, 80, 10)
            trait(42, 82, 38, 150, 13)
            trait(58, 82, 62, 150, 13)
        }
        .accessibilityHidden(true)
    }
}

/// Une vidéo en boucle, sans son et sans commandes (la démonstration d'un exercice).
struct VideoEnBoucle: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> VueVideo {
        let vue = VueVideo()
        vue.configurer(url)
        return vue
    }

    func updateUIView(_ vue: VueVideo, context: Context) {}

    static func dismantleUIView(_ vue: VueVideo, coordinator: ()) { vue.arreter() }
}

final class VueVideo: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var lecteur: AVQueuePlayer?
    private var boucle: AVPlayerLooper?

    func configurer(_ url: URL) {
        let file = AVQueuePlayer()
        file.isMuted = true
        file.allowsExternalPlayback = false
        boucle = AVPlayerLooper(player: file, templateItem: AVPlayerItem(url: url))
        if let calque = layer as? AVPlayerLayer {
            calque.player = file
            calque.videoGravity = .resizeAspect
        }
        backgroundColor = UIColor(hexa: 0x2B2C30)
        lecteur = file
        file.play()
    }

    func arreter() {
        lecteur?.pause()
        boucle?.disableLooping()
        lecteur = nil
        boucle = nil
    }
}

/// La démonstration d'un exercice dans sa fiche : sa vidéo en boucle (son aperçu en mouvement réduit), avec la mention de
/// la source.
struct DemonstrationExercice: View {
    let video: String
    let nom: String
    @Environment(\.accessibilityReduceMotion) private var sansMouvement

    var body: some View {
        ZStack {
            Color(uiColor: UIColor(hexa: 0x2B2C30))
            if sansMouvement || MediasSW.url(video, "mp4") == nil {
                if let image = MediasSW.apercu(video) {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            } else if let url = MediasSW.url(video, "mp4") {
                VideoEnBoucle(url: url)
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Démonstration : \(nom)")
    }
}

/// Le corps de face et de dos d'un exercice dans sa fiche, quand il n'a ni vidéo ni photo : le muscle principal en couleur, ceux
/// qui travaillent aussi atténués (`corpsExerciceHTML`).
struct CorpsExercice: View {
    let groupe: String
    let secondaires: [String]
    let femme: Bool
    @Environment(\.colorScheme) private var schema

    private var connus: Bool { Mannequin.groupeParSlug.values.contains(groupe) }

    /// Ce que dit la mention sous le corps (ou sous le schéma d'un groupe que le mannequin ne connaît pas).
    static func legende(_ groupe: String, _ secondaires: [String]) -> String {
        guard Mannequin.groupeParSlug.values.contains(groupe) else { return "Pas de photo pour cet exercice précis : schéma du groupe musculaire ciblé." }
        let aussi = secondaires.contains { $0 != groupe && Mannequin.groupeParSlug.values.contains($0) }
        return aussi ? "En vif, le muscle principal ; atténués, ceux qui travaillent aussi." : "En vif, le muscle travaillé."
    }

    private var couleurs: [String: UIColor] {
        let sombre = schema == .dark
        var c: [String: UIColor] = [:]
        for g in secondaires where g != groupe { c[g] = CouleursCorps.melange(CouleursCorps.cible(sombre), part: 38, avec: CouleursCorps.neutre(sombre)) }
        c[groupe] = CouleursCorps.cible(sombre)
        return c
    }

    var body: some View {
        VStack(spacing: 6) {
            if connus {
                HStack(spacing: 8) {
                    VStack(spacing: 2) {
                        FigureMannequin(femme: femme, vue: .face, couleurs: couleurs)
                        Text("Face").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    VStack(spacing: 2) {
                        FigureMannequin(femme: femme, vue: .dos, couleurs: couleurs)
                        Text("Dos").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                .frame(height: 230)
            } else {
                SilhouetteSimple(allumee: groupe == "cardio").frame(height: 160)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// La démonstration d'un exercice en grand (toucher sa vignette en séance).
struct VideoZoom: View {
    let video: String
    let nom: String
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                DemonstrationExercice(video: video, nom: nom)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text("Vidéo : SmartWorkout.").font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle(nom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Fermer") { fermer() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
