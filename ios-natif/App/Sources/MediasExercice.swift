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
                    .background(Theme.creux)
            }
        }
        .frame(width: taille, height: taille)
        .clipShape(RoundedRectangle(cornerRadius: taille * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Le corps cadré sur un groupe musculaire (haut du corps ou jambes, de face ou de dos), le groupe en couleur cible
/// (`svgSilhouetteGroupe`). Le cardio, qui ne vise aucune zone, allume tous les muscles ; un groupe inconnu, aucun.
struct PictoGroupe: View {
    let groupe: String
    let femme: Bool
    @Environment(\.colorScheme) private var schema

    var body: some View {
        FigureMannequin(femme: femme, vue: Mannequin.groupesVueDos.contains(groupe) ? .dos : .face,
                        partie: Mannequin.groupesBas.contains(groupe) ? .jambes : .buste(.torse, vignette: true),
                        couleurs: CouleursCorps.exercice(groupe, sombre: schema == .dark))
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

    /// Ce que dit la mention sous le corps.
    static func legende(_ groupe: String, _ secondaires: [String]) -> String {
        guard Mannequin.groupeParSlug.values.contains(groupe) else { return "Pas de photo pour cet exercice précis : schéma du groupe musculaire ciblé." }
        let aussi = secondaires.contains { $0 != groupe && Mannequin.groupeParSlug.values.contains($0) }
        return aussi ? "En vif, le muscle principal ; atténués, ceux qui travaillent aussi." : "En vif, le muscle travaillé."
    }

    var body: some View {
        let couleurs = CouleursCorps.exercice(groupe, secondaires: secondaires, sombre: schema == .dark)
        HStack(spacing: 8) {
            VStack(spacing: 2) {
                FigureMannequin(femme: femme, vue: .face, couleurs: couleurs)
                Text("Face").font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
            }
            VStack(spacing: 2) {
                FigureMannequin(femme: femme, vue: .dos, couleurs: couleurs)
                Text("Dos").font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
            }
        }
        .frame(height: 230)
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
                Text("Vidéo : SmartWorkout.").font(.caption).foregroundStyle(Theme.gris)
                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle(nom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Fermer") { fermer() } } }
        }
        .presentationDetents([.medium, .large])
        // À mi-hauteur, iOS laisserait voir la séance à travers.
        .presentationBackground(Theme.fond)
    }
}
