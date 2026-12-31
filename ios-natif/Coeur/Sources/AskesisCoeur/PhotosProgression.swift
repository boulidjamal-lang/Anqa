import Foundation
import Observation

/// Une photo de progression : gardée dans l'espace du compte sur le serveur (un dossier par compte), visible par la
/// personne seule — son lien est signé pour une heure.
public struct PhotoProgression: Equatable, Identifiable, Sendable {
    /// « identifiant/2026-12-08_lx3k0a1.jpg ».
    public let chemin: String
    /// « 2026-12-08 », tirée du nom du fichier ; vide si le nom n'en porte pas.
    public let date: String
    public let url: URL?
    public var id: String { chemin }
}

extension ServeurSupabase {
    private static func dateDuNom(_ chemin: String) -> String {
        let nom = chemin.split(separator: "/").last.map(String.init) ?? chemin
        guard nom.count >= 10 else { return "" }
        let debut = String(nom.prefix(10))
        return debut.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil ? debut : ""
    }

    /// Les photos du compte, les plus récentes d'abord, chacune avec son lien signé (`chargerPhotosProgression`).
    public func photosProgression() async throws -> [PhotoProgression] {
        let liste: JSONValeur = ["limit": 500, "offset": 0, "sortBy": ["column": "name", "order": "desc"], "prefix": .texte(utilisateur)]
        let r = try await demander("POST", "/storage/v1/object/list/" + Self.stockagePhotos, [], corps: Data(liste.json.utf8))
        let noms = ((try? JSONValeur(donnees: r.corps))?.liste ?? []).compactMap { $0["name"]?.texte }
            .filter { $0.range(of: #"\.(jpe?g|png|webp)$"#, options: [.regularExpression, .caseInsensitive]) != nil }
        if noms.isEmpty { return [] }
        let chemins = noms.map { utilisateur + "/" + $0 }
        let demande: JSONValeur = ["expiresIn": 3600, "paths": .liste(chemins.map { .texte($0) })]
        let s = try await demander("POST", "/storage/v1/object/sign/" + Self.stockagePhotos, [], corps: Data(demande.json.utf8))
        let signes = (try? JSONValeur(donnees: s.corps))?.liste ?? []
        var base = self.base.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        return chemins.enumerated().map { rang, chemin in
            // Le lien signé que rend le serveur est relatif (« /object/sign/… ») : il se range sous /storage/v1.
            let lien = signes.indices.contains(rang) ? signes[rang]["signedURL"]?.texte : nil
            let url = lien.flatMap { URL(string: base + "/storage/v1" + $0) ?? URL(string: (base + "/storage/v1" + $0).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") }
            return PhotoProgression(chemin: chemin, date: Self.dateDuNom(chemin), url: url)
        }
    }

    /// Envoie une photo (JPEG, réduite) sous la date donnée ; rend son chemin (`ajouterPhotosProgression`).
    @discardableResult
    public func envoyerPhotoProgression(_ jpeg: Data, date: String, rang: Int, maintenantMs: Double) async throws -> String {
        let chemin = "\(utilisateur)/\(date)_\(String(UInt64(maintenantMs), radix: 36))\(rang).jpg"
        _ = try await demander("POST", "/storage/v1/object/" + Self.stockagePhotos + "/" + chemin, [], corps: jpeg,
                               plus: ["Content-Type": "image/jpeg", "cache-control": "max-age=3600", "x-upsert": "false"])
        return chemin
    }

    public func supprimerPhotoProgression(_ chemin: String) async throws {
        try await supprimerPhotos([chemin])
    }
}

/// « Photos de progression » : la grille, l'avant / après (la plus ancienne face à la plus récente), l'ajout par la date
/// choisie, la suppression.
@MainActor
@Observable
public final class ModelePhotosProgression {
    public static let aucune = "Aucune photo pour l'instant. Même pose, même lumière, même endroit : l'évolution se verra mieux."
    public static let hors = "Connecte-toi pour enregistrer tes photos de progression."
    static let sqlManquant = "Cette fonction n'est pas encore activée sur le serveur : l'administrateur doit exécuter le SQL « Nom d'utilisateur, Gymbro et photos » (Administration › Serveur et SQL)."

    public private(set) var photos: [PhotoProgression] = []
    /// Ce qu'il y a à dire à la place de la grille : chargement, aucune photo, une erreur.
    public private(set) var message: String? = "Chargement…"
    /// « Envoi de la photo 2 / 3… », ou une erreur d'envoi.
    public private(set) var note = ""
    public var date: String
    @ObservationIgnored private let application: Application

    public init(application: Application) {
        self.application = application
        date = application.aujourdHui()
    }

    /// Les photos choisies comme « avant » et « après » (leur chemin) ; vide, ou une photo effacée : la plus ancienne et la plus récente.
    public var choixAvant = ""
    public var choixApres = ""

    /// L'avant et l'après, quand il y a deux photos ou plus.
    public var avantApres: (avant: PhotoProgression, apres: PhotoProgression)? {
        guard photos.count >= 2 else { return nil }
        func choisie(_ chemin: String) -> PhotoProgression? { photos.first { $0.chemin == chemin } }
        let apres = choisie(choixApres) ?? photos.first { $0.chemin != choixAvant } ?? photos[0]
        let avant = choisie(choixAvant).flatMap { $0 == apres ? nil : $0 } ?? photos.last { $0 != apres } ?? photos[photos.count - 1]
        return (avant, apres)
    }

    /// Choisit une photo comme « avant » (ou « après ») ; celle qui l'était déjà de l'autre côté prend sa place.
    public func choisir(_ p: PhotoProgression, avant: Bool) {
        guard let ab = avantApres else { return }
        if avant {
            if ab.apres == p { choixApres = ab.avant.chemin } else { choixApres = ab.apres.chemin }
            choixAvant = p.chemin
        } else {
            if ab.avant == p { choixAvant = ab.apres.chemin } else { choixAvant = ab.avant.chemin }
            choixApres = p.chemin
        }
    }

    /// « Aujourd'hui », « mar. 8 déc. » ; vide si la photo n'a pas de date.
    public func dateAffichee(_ p: PhotoProgression) -> String {
        p.date.isEmpty ? "" : DatesFr.proche(p.date, aujourdHui: application.aujourdHui())
    }

    static func erreur(_ e: Error) -> String {
        var texte = "\(e)"
        var code = ""
        if let s = e as? ErreurServeur {
            switch s {
            case .refus(_, let c, let m): texte = m.isEmpty ? c : m; code = c
            case .reseau(let m), .illisible(let m): texte = m
            }
        }
        if (texte + " " + code).range(of: #"42P01|PGRST20[0-9]|42883|does not exist|could not find|schema cache|bucket not found"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return sqlManquant
        }
        return "Erreur : " + texte
    }

    private func serveur() async -> ServeurSupabase? { try? await application.compte.serveur() }

    public func charger() async {
        guard application.depot != nil, let s = await serveur() else {
            photos = []
            message = Self.hors
            return
        }
        message = "Chargement…"
        do {
            photos = try await s.photosProgression()
            message = photos.isEmpty ? Self.aucune : nil
        } catch {
            photos = []
            message = Self.erreur(error)
        }
    }

    /// Envoie des photos (JPEG déjà réduites) sous la date choisie, puis relit la liste.
    public func ajouter(_ jpegs: [Data]) async {
        guard !jpegs.isEmpty else { return }
        guard let s = await serveur() else {
            note = Self.hors
            return
        }
        let jour = date.isEmpty ? application.aujourdHui() : date
        do {
            for (i, jpeg) in jpegs.enumerated() {
                note = "Envoi de la photo \(i + 1) / \(jpegs.count)…"
                try await s.envoyerPhotoProgression(jpeg, date: jour, rang: i, maintenantMs: application.horloge() * 1000)
            }
            note = ""
            await charger()
        } catch {
            note = Self.erreur(error)
        }
    }

    public func supprimer(_ photo: PhotoProgression) async {
        guard let s = await serveur() else { return }
        do {
            try await s.supprimerPhotoProgression(photo.chemin)
            await charger()
        } catch {
            note = Self.erreur(error)
        }
    }
}
