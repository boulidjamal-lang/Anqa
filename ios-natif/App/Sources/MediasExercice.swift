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

/// Les gestes dessinés à l'encre (le bonhomme de l'app, animé) : le dossier `GestesEncre`, un petit fichier par exercice
/// (`<identifiant>.geste`, lu par `LecteurGeste`), sans fond : le même sur l'écran clair et sur l'écran sombre, avec sa vignette dedans.
/// Ils passent devant les vidéos de démonstration ; les autres exercices les gardent.
enum GestesEncre {
    private static let apercus: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 400
        return c
    }()

    /// Le fichier de l'exercice : le sien (selon le nom affiché : `GestesDessines`), ou celui de l'exercice dans lequel il a été fusionné.
    static func geste(_ exercice: String, nom: @autoclosure () -> String?) -> URL? {
        VideosSW.suites(GestesDessines.exercice(exercice, nom: nom())).lazy
            .compactMap { Bundle.main.url(forResource: $0, withExtension: "geste", subdirectory: "GestesEncre") }.first
    }

    static func existe(_ exercice: String, nom: String) -> Bool { geste(exercice, nom: nom) != nil }

    static func apercu(_ exercice: String, nom: @autoclosure () -> String?) -> UIImage? {
        guard let url = geste(exercice, nom: nom()) else { return nil }
        if let deja = apercus.object(forKey: url.lastPathComponent as NSString) { return deja }
        guard let octets = try? Data(contentsOf: url), let image = LecteurGeste(octets, vignette: true)?.imageSuivante().map({ UIImage(cgImage: $0) }) else { return nil }
        apercus.setObject(image, forKey: url.lastPathComponent as NSString)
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
            if let encre = exerciceId.flatMap({ id in GestesEncre.apercu(id, nom: application.entrainement?.carnet.trouver(.texte(id))?.nom) }) {
                Image(uiImage: encre).resizable().scaledToFill().background(Theme.creux)
            } else if let image = apercu {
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

/// La musique qu'on écoute pendant sa séance. Les démonstrations sont muettes, mais iOS coupe quand même ce qui joue dans une autre app
/// dès qu'une vidéo démarre, si celle-ci n'a pas dit qu'elle se mélangeait aux autres : c'est dit au lancement, avant la première.
enum MusiqueDeFond {
    static func laisserJouer() { try? AVAudioSession.sharedInstance().setCategory(.ambient) }

    /// Pour la chaîne de compilation : le réglage tel qu'iOS le voit.
    static var reglage: String { AVAudioSession.sharedInstance().category.rawValue }
}

/// Une vidéo en boucle, sans son et sans commandes (la démonstration d'un exercice).
struct VideoEnBoucle: UIViewRepresentable {
    let url: URL
    /// Ce qui se voit avant la première image, et autour.
    var fond = UIColor(hexa: 0x2B2C30)

    func makeUIView(context: Context) -> VueVideo {
        let vue = VueVideo()
        vue.configurer(url, fond: fond)
        return vue
    }

    func updateUIView(_ vue: VueVideo, context: Context) { if vue.url != url { vue.configurer(url, fond: fond) } }

    static func dismantleUIView(_ vue: VueVideo, coordinator: ()) { vue.arreter() }
}

final class VueVideo: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var lecteur: AVQueuePlayer?
    private var boucle: AVPlayerLooper?
    private(set) var url: URL?

    func configurer(_ url: URL, fond: UIColor) {
        arreter()
        self.url = url
        let file = AVQueuePlayer()
        file.isMuted = true
        file.allowsExternalPlayback = false
        // L'écran s'éteint comme d'habitude : une démonstration n'est pas un film.
        file.preventsDisplaySleepDuringVideoPlayback = false
        boucle = AVPlayerLooper(player: file, templateItem: AVPlayerItem(url: url))
        if let calque = layer as? AVPlayerLayer {
            calque.player = file
            calque.videoGravity = .resizeAspect
        }
        backgroundColor = fond
        lecteur = file
        file.play()
    }

    func arreter() {
        lecteur?.pause()
        boucle?.disableLooping()
        lecteur = nil
        boucle = nil
        url = nil
    }

    // iOS arrête les vidéos quand l'app part en arrière-plan : elle repart au retour.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: UIApplication.didBecomeActiveNotification, object: nil)
        if window != nil { NotificationCenter.default.addObserver(self, selector: #selector(reprendre), name: UIApplication.didBecomeActiveNotification, object: nil) }
    }

    @objc private func reprendre() { lecteur?.play() }
}

/// La démonstration d'un exercice dans sa fiche : sa vidéo en boucle (son aperçu en mouvement réduit), avec la mention de
/// la source.
struct DemonstrationExercice: View {
    let video: String
    let nom: String

    var body: some View {
        LecteurSW(video: video)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Démonstration : \(nom)")
    }
}

/// La vidéo elle-même, à ses proportions.
private struct LecteurSW: View {
    let video: String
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
    }
}

/// Le geste dessiné à l'encre, en boucle sur le fond de l'écran ; une seule image si l'iPhone réduit les mouvements.
struct GesteEncre: View {
    let exerciceId: String
    let nom: String
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    #if DEBUG
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var mesure = ""
    #endif

    var body: some View {
        Group {
            if let url = GestesEncre.geste(exerciceId, nom: nom) {
                #if DEBUG
                GesteEnBoucle(url: url, immobile: sansMouvement, mesurer: demonstration == nil ? nil : { mesure = $0 }).allowsHitTesting(false)
                #else
                GesteEnBoucle(url: url, immobile: sansMouvement).allowsHitTesting(false)
                #endif
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Le geste : \(nom)")
        #if DEBUG
        .accessibilityValue(mesure)
        #endif
    }
}

/// Le geste de l'exercice, au milieu de la séance : le bonhomme à l'encre qui le fait, posé sur le fond de l'écran ; à défaut sa vidéo
/// de démonstration, qui s'ouvre en grand ; sinon le corps, ses muscles en couleur.
struct GesteDeLExercice: View {
    let exerciceId: String?
    let nom: String
    let groupe: String
    let secondaires: [String]
    let ouvrir: (String) -> Void
    @Environment(Application.self) private var application
    @Environment(\.colorScheme) private var schema

    var body: some View {
        if let id = exerciceId, GestesEncre.existe(id, nom: nom) {
            GesteEncre(exerciceId: id, nom: nom).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        } else if let video = exerciceId.flatMap({ VideosSW.video($0) }) {
            Button { ouvrir(video) } label: {
                LecteurSW(video: video)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .padding(.horizontal, 34)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pose)
            .accessibilityLabel("Voir la démonstration de \(nom)")
        } else {
            let couleurs = CouleursCorps.exercice(groupe, secondaires: secondaires, sombre: schema == .dark)
            HStack(spacing: 14) {
                FigureMannequin(femme: application.sexeFeminin, vue: .face, couleurs: couleurs)
                FigureMannequin(femme: application.sexeFeminin, vue: .dos, couleurs: couleurs)
            }
            .aspectRatio(0.98, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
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
