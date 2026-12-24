import Foundation

/// Ce que sait faire Apple Intelligence (`etatIAIphone`) : elle lit le texte dès iOS 26, la photo avec iOS 27 ; avec iOS 27,
/// le modèle des serveurs privés d'Apple peut répondre à la place de celui de l'iPhone.
public struct EtatMoteurLocal: Equatable, Sendable {
    /// Apple Intelligence répond (texte).
    public var appareil: Bool
    /// … et lit aussi les photos.
    public var vision: Bool
    /// Pourquoi elle n'est pas là (« Apple Intelligence est désactivée dans Réglages »).
    public var raison: String
    /// Les demandes passent d'abord par les serveurs privés d'Apple (Private Cloud Compute) : un modèle plus grand, qui a
    /// besoin du réseau ; sans lui, l'iPhone répond seul.
    public var serveur: Bool
    /// Le modèle qui répond : « Apple Intelligence », ou « Gemma » (le modèle téléchargé, pour les iPhone sans elle).
    public var nom: String

    public init(appareil: Bool, vision: Bool = false, raison: String = "", serveur: Bool = false, nom: String = "Apple Intelligence") {
        self.appareil = appareil
        self.vision = vision
        self.raison = raison
        self.serveur = serveur
        self.nom = nom
    }

    public static let absent = EtatMoteurLocal(appareil: false, vision: false, raison: "Apple Intelligence indisponible sur cet iPhone")
}

/// Ce que dit le modèle du téléphone quand il refuse ou échoue : un message écrit pour la personne.
public struct ErreurMoteurLocal: Error, Equatable, Sendable {
    public var message: String
    public init(_ message: String) { self.message = message }
}

/// Le moteur d'une analyse : Apple Intelligence (sur l'iPhone, ou les serveurs privés d'Apple quand l'app y a accès), ou
/// l'IA en ligne (Gemini).
public enum MoteurIA: String, Sendable, CaseIterable {
    case apple, gemini

    public var nom: String { self == .apple ? "Apple Intelligence" : "IA en ligne" }
}

/// Apple Intelligence vue du cœur (`NATIF.IAApple`) : l'app la branche (FoundationModels), les tests y mettent un faux.
/// Les réponses ont la forme de celles de l'IA en ligne, lues ensuite par les mêmes règles.
public protocol MoteurLocalIA: Sendable {
    func etat() async -> EtatMoteurLocal
    /// Un repas : texte, photo JPEG, ou les deux. Rend l'objet JSON `{type, nom, aliments: [{name, grams, marge, kcal100,
    /// p100, c100, f100, x, y}]}` (`IAApple.analyserRepas`). `connus` : les aliments que la personne mange souvent.
    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String
    /// Pour chaque aliment, l'entrée de la base qui lui correspond : `{"choix": [{"aliment": 1, "entree": 2}]}` (`IAApple.choisir`).
    func choisir(consigne: String) async throws -> String
    /// Une réponse libre à une consigne (coach du jour, idées de repas, bilan de période : `IAApple.analyser`).
    func repondre(consigne: String) async throws -> String
    /// Une vraie conversation (Hector) : une séance du modèle qui garde le fil et lit les données avec `outils` ; `nil` quand
    /// ce moteur ne sait pas converser.
    /// `ajout` : l'outil qui propose d'ajouter un aliment (une carte à confirmer), quand la conversation le permet.
    @MainActor func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA?
    /// Le même repas, avec la mesure de la photo (`MesurePhoto`) quand l'iPhone en a pris une.
    func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String
}

extension MoteurLocalIA {
    /// Un moteur qui ne sait pas lire la mesure l'ignore.
    public func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String {
        try await analyserRepas(texte: texte, photo: photo, connus: connus)
    }

    @MainActor public func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA? { nil }
}

extension ClientIA {
    /// Les demandes que l'iPhone prend en charge quand Apple Intelligence est le moteur ; les programmes restent en ligne
    /// (leur catalogue est trop long pour lui : `TYPES_IA_IPHONE`).
    public static let tachesLocales: Set<String> = ["journee", "recettes", "periode"]

    /// Relit ce que sait faire l'iPhone (`majEtatIAIphone`).
    public func rafraichirMoteurLocal() async {
        guard let m = moteurLocal else { etatLocal = nil; return }
        etatLocal = await m.etat()
    }

    /// Le modèle de l'iPhone qui répond (« Apple Intelligence », « Gemma »), pour le dire dans les messages.
    public var nomLocal: String { etatLocal?.nom ?? "Apple Intelligence" }

    /// Apple Intelligence est prête : une analyse peut se faire sur l'iPhone (`appleIntelligencePrete`).
    public var appleIntelligencePrete: Bool { moteurLocal != nil && etatLocal?.appareil == true }

    /// Le moteur d'une analyse (`moteurIAActif`) : celui qui est choisi s'il est prêt ; sinon l'IA en ligne.
    public func moteurActif() -> MoteurIA {
        if !enLigne { return .apple }
        if reglageMoteur() == .gemini { return .gemini }
        return appleIntelligencePrete ? .apple : .gemini
    }

    /// De quoi lancer cette demande : l'IA du compte est activée, ou l'iPhone s'en charge (`iaIndisponible`).
    public func pretPour(tache: String) async -> Bool {
        await rafraichirMoteurLocal()
        if Self.tachesLocales.contains(tache), moteurActif() == .apple { return true }
        if etat?.pret != true { await verifierEtat() }
        return etat?.pret == true
    }

    /// Ce que dit une erreur du moteur local, pour la personne.
    static func texteLocal(_ erreur: Error) -> String {
        if let e = erreur as? ErreurMoteurLocal { return e.message }
        if let e = erreur as? ErreurIA { return e.message }
        return String(describing: erreur)
    }

    /// L'analyse d'un repas par Apple Intelligence (`analyserRepasGemini`, moteur « apple ») : une seule estimation, sur
    /// l'iPhone. Un échec n'est pas repris en ligne : il est dit, sous le nom du moteur.
    public func analyserRepasLocal(description: String, photo: Data?, connus: [String], mesure: String? = nil) async throws -> [String] {
        guard let m = moteurLocal else { throw ErreurIA.lisible(nomLocal + " : indisponible sur cet iPhone.") }
        let jeton = Analyse()
        analyse = jeton
        do {
            let json = try await m.analyserRepas(texte: description, photo: photo, connus: connus.joined(separator: " ; "), mesure: mesure)
            if jeton.arretee { throw ErreurIA.arretee() }
            return [json]
        } catch let e as ErreurIA where e.arret {
            throw e
        } catch {
            if jeton.arretee { throw ErreurIA.arretee() }
            throw ErreurIA.lisible(nomLocal + " : " + Self.texteLocal(error))
        }
    }

    /// Le choix parmi les entrées de la base (`demanderChoixIA`) : par Apple Intelligence quand elle est le moteur,
    /// sinon en ligne. Illisible ou refusé : `nil`, les aliments sont alors créés avec leur estimation.
    public func choisirEntrees(_ consigne: String, moteur: MoteurIA) async -> JSONValeur? {
        if moteur == .apple, let m = moteurLocal {
            guard let t = try? await m.choisir(consigne: consigne) else { return nil }
            return AnalyseIA.lire(t)
        }
        return try? await demanderChoix(consigne)
    }
}
