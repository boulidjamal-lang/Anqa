import SwiftUI
import UIKit
import AVFoundation
import AskesisCoeur

/// Un dossier livré avec l'app, sa liste lue une fois : `Bundle` y refaisait une recherche à chaque ligne d'une liste.
struct DossierDeLApp {
    private let dossier: URL?
    private let noms: Set<String>

    init(_ nom: String) {
        dossier = Bundle.main.url(forResource: nom, withExtension: nil)
        noms = Set(dossier.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) } ?? [])
    }

    subscript(_ fichier: String) -> URL? { noms.contains(fichier) ? dossier?.appendingPathComponent(fichier) : nil }
}

/// Les copies des vidéos de démonstration (bêta) : le dossier `VideosSW` que la chaîne de compilation pose dans l'app, avec
/// pour chaque exercice une vidéo `<identifiant>.mp4` et son aperçu `<identifiant>.jpg`. Sans ce dossier (compilation locale),
/// les exercices montrent leur corps.
enum MediasSW {
    private static let apercus: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 400
        return c
    }()

    private static let fichiers = DossierDeLApp("VideosSW")

    static func url(_ identifiant: String, _ ext: String) -> URL? { fichiers["\(identifiant).\(ext)"] }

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
    private static let fichiers = DossierDeLApp("GestesEncre")

    /// Le fichier de l'exercice : le sien (selon le nom affiché : `GestesDessines`), ou celui de l'exercice dans lequel il a été fusionné.
    static func geste(_ exercice: String, nom: @autoclosure () -> String?) -> URL? {
        VideosSW.suites(GestesDessines.exercice(exercice, nom: nom())).lazy
            .compactMap { Bibliotheque.photoACacher($0) ? nil : fichiers["\($0).geste"] }.first
    }

    static func existe(_ exercice: String, nom: String) -> Bool { geste(exercice, nom: nom) != nil }

    /// Sa petite image pour les listes.
    static func apercu(_ url: URL) -> UIImage? {
        guard let octets = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        return LecteurGeste(octets, vignette: true)?.imageSuivante().map { UIImage(cgImage: $0) }
    }
}

/// Les petites images des exercices, lues hors du fil principal et gardées : la bibliothèque et ses mille exercices défilent sans les attendre.
enum PetitesImages {
    private static let gardees: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.totalCostLimit = 80 << 20
        return c
    }()

    static func deja(_ url: URL) -> UIImage? { gardees.object(forKey: url as NSURL) }

    /// Lit l'image d'un geste (`.geste`), ou l'aperçu d'une vidéo réduit à la taille des listes. Rien si la ligne est déjà partie de l'écran.
    static func lire(_ url: URL) async -> UIImage? {
        if let image = deja(url) { return image }
        guard !Task.isCancelled else { return nil }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            if url.pathExtension == "geste" { return GestesEncre.apercu(url) }
            guard let entiere = UIImage(contentsOfFile: url.path) else { return nil }
            let k = 176 / max(1, min(entiere.size.width, entiere.size.height))
            return entiere.preparingThumbnail(of: CGSize(width: entiere.size.width * k, height: entiere.size.height * k)) ?? entiere
        }.value
        if let image { gardees.setObject(image, forKey: url as NSURL, cost: Int(image.size.width * image.size.height * image.scale * image.scale) * 4) }
        return image
    }
}

/// Une petite image : tout de suite si elle est déjà lue, sinon dès qu'elle l'est.
private struct PetiteImage: View {
    let url: URL
    @State private var lue: (url: URL, image: UIImage)?

    var body: some View {
        Theme.creux
            .overlay {
                if let image = PetitesImages.deja(url) ?? (lue?.url == url ? lue?.image : nil) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .task(id: url) {
                guard PetitesImages.deja(url) == nil, let image = await PetitesImages.lire(url) else { return }
                lue = (url, image)
            }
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

    /// Son geste à l'encre, sinon l'aperçu de sa vidéo.
    private var image: URL? {
        guard let id = exerciceId else { return nil }
        return GestesEncre.geste(id, nom: application.entrainement?.carnet.trouver(.texte(id))?.nom) ?? VideosSW.video(id).flatMap { MediasSW.url($0, "jpg") }
    }

    var body: some View {
        Group {
            if let image {
                PetiteImage(url: image)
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
            // Son aperçu tout de suite ; la vidéo passe par-dessus dès que sa première image est prête.
            if let image = MediasSW.apercu(video) { Image(uiImage: image).resizable().scaledToFit() }
            if !sansMouvement, let url = MediasSW.url(video, "mp4") { VideoEnBoucle(url: url, fond: .clear) }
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
