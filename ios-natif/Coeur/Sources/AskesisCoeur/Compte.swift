import Foundation

/// La session d'un compte sur cet appareil : ce que le serveur a remis à la connexion.
public struct Session: Equatable, Sendable {
    /// Le jeton d'accès (une heure environ) et celui qui sert à en obtenir un neuf.
    public var acces: String
    public var renouvellement: String
    /// L'instant où le jeton d'accès cesse de valoir (secondes depuis 1970).
    public var expireLe: Double
    /// Le compte tel que le serveur le décrit (identifiant, adresse, accords donnés…).
    public var utilisateur: JSONValeur

    public var id: String { utilisateur["id"]?.texte ?? "" }
    public var email: String { utilisateur["email"]?.texte ?? "" }

    public init(acces: String, renouvellement: String, expireLe: Double, utilisateur: JSONValeur) {
        self.acces = acces
        self.renouvellement = renouvellement
        self.expireLe = expireLe
        self.utilisateur = utilisateur
    }

    /// La session que rend le serveur (`access_token`, `refresh_token`, `expires_at` ou `expires_in`, `user`).
    init?(reponse: JSONValeur, maintenant: Double) {
        guard let acces = reponse["access_token"]?.texte, !acces.isEmpty,
              let renouvellement = reponse["refresh_token"]?.texte, !renouvellement.isEmpty,
              let utilisateur = reponse["user"], utilisateur["id"]?.texte != nil else { return nil }
        let expire = reponse["expires_at"]?.nombre ?? (maintenant + (reponse["expires_in"]?.nombre ?? 3600))
        self.init(acces: acces, renouvellement: renouvellement, expireLe: expire, utilisateur: utilisateur)
    }

    /// La forme gardée sur l'appareil, et retour.
    public var json: JSONValeur {
        ["acces": .texte(acces), "renouvellement": .texte(renouvellement), "expireLe": .nombre(expireLe), "utilisateur": utilisateur]
    }

    public init?(json: JSONValeur?) {
        guard let j = json, let acces = j["acces"]?.texte, let renouvellement = j["renouvellement"]?.texte, !renouvellement.isEmpty,
              let utilisateur = j["utilisateur"], utilisateur["id"]?.texte != nil else { return nil }
        self.init(acces: acces, renouvellement: renouvellement, expireLe: j["expireLe"]?.nombre ?? 0, utilisateur: utilisateur)
    }
}

/// Ce que le serveur répond à la création d'un compte.
public enum Inscription: Equatable, Sendable {
    /// Le compte est actif tout de suite (le serveur ne demande pas de confirmer l'adresse) : la session est ouverte.
    case connecte(Session)
    /// Le compte existe, il attend que l'adresse soit confirmée par le lien reçu par email.
    case aConfirmer
    /// Cette adresse a déjà un compte : rien n'a été créé (le serveur le dit par une liste d'identités vide).
    case existeDeja
}

/// Ce que porte le lien d'un email du compte quand il rouvre l'app : `…://compte#access_token=…&refresh_token=…&type=recovery`.
public enum LienCompte: Equatable, Sendable {
    /// Une session à ouvrir ; `motDePasse` : le lien vient de « Mot de passe oublié ? ».
    case session(renouvellement: String, motDePasse: Bool)
    /// Le serveur a refusé le lien (périmé, déjà utilisé).
    case refuse

    /// `nil` : cette adresse n'est pas un lien du compte.
    public init?(url: URL) {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        var valeurs: [String: String] = [:]
        for partie in [c.percentEncodedQuery, c.percentEncodedFragment] {
            var morceau = URLComponents()
            morceau.percentEncodedQuery = partie
            for v in morceau.queryItems ?? [] { valeurs[v.name] = v.value ?? "" }
        }
        if let r = valeurs["refresh_token"], !r.isEmpty { self = .session(renouvellement: r, motDePasse: valeurs["type"] == "recovery") }
        else if valeurs["error"] != nil || valeurs["error_code"] != nil { self = .refuse }
        else { return nil }
    }
}

/// Là où la session est gardée entre deux ouvertures de l'app (le trousseau de l'iPhone).
public protocol GardeSession: Sendable {
    func lire() -> JSONValeur?
    func ecrire(_ session: JSONValeur?)
}

/// Le compte connecté sur cet appareil.
///
/// Ce que l'appli web a appris à ses dépens vaut ici : une session gardée reste une session, même quand son jeton
/// d'accès a expiré et que le réseau manque. La personne n'est pas renvoyée à la fenêtre de connexion parce qu'elle
/// ouvre l'app dans le métro ; le jeton est renouvelé quand le serveur répond. Seul un refus du serveur (session
/// révoquée, compte supprimé) ferme la session.
public actor Compte {
    /// Un jeton qui expire dans moins d'une minute est renouvelé avant de servir.
    public static let margeS: Double = 60

    private let base: URL
    private let cle: String
    private let transport: any Transport
    private let garde: (any GardeSession)?
    private let maintenant: @Sendable () -> Double
    public private(set) var session: Session?
    private var renouvellementEnCours: Task<Session, Error>?

    public init(base: URL, cle: String, transport: any Transport, garde: (any GardeSession)? = nil,
                maintenant: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 }) {
        self.base = base
        self.cle = cle
        self.transport = transport
        self.garde = garde
        self.maintenant = maintenant
        self.session = Session(json: garde?.lire())
    }

    /// Connexion par adresse et mot de passe. Le serveur dit pourquoi il refuse (`invalid_credentials`,
    /// `email_not_confirmed`…) : c'est à l'écran de le dire en clair.
    @discardableResult
    public func connecter(email: String, motDePasse: String) async throws -> Session {
        let r = try await demander("/auth/v1/token", [("grant_type", "password")], corps: ["email": .texte(email), "password": .texte(motDePasse)])
        renouvellementEnCours = nil   // celui d'une session précédente ne concerne plus ce compte
        return try poser(r)
    }

    /// Le mot de passe du compte connecté est-il celui-ci ? Une connexion à part, qui ne touche pas à la session
    /// (l'Administration le demande avant d'effacer un compte). `false` : refusé par le serveur.
    public func verifierMotDePasse(_ motDePasse: String) async throws -> Bool {
        guard let s = session else { throw Compte.sansSession }
        do {
            _ = try await demander("/auth/v1/token", [("grant_type", "password")], corps: ["email": .texte(s.email), "password": .texte(motDePasse)])
            return true
        } catch let ErreurServeur.refus(statut, _, _) where statut == 400 || statut == 401 || statut == 422 {
            return false
        }
    }

    /// Création d'un compte (`signUp` de l'appli web) : l'adresse, le mot de passe, et l'accord donné (conditions et
    /// données de santé) gardé dans le compte. Le lien de confirmation reçu par email ramène à `retour`.
    public func creerCompte(email: String, motDePasse: String, consentement: JSONValeur, retour: String) async throws -> Inscription {
        let r = try await demander("/auth/v1/signup", [("redirect_to", retour)],
                                   corps: ["email": .texte(email), "password": .texte(motDePasse), "data": ["consentement": consentement]])
        let j = try? JSONValeur(donnees: r.corps)
        if j?["access_token"] != nil {
            renouvellementEnCours = nil
            return .connecte(try poser(r))
        }
        // Sans session, le serveur rend le compte lui-même ; avec une adresse déjà prise, il en rend un sans identité.
        if let identites = (j?["user"] ?? j)?["identities"]?.liste, identites.isEmpty { return .existeDeja }
        return .aConfirmer
    }

    /// Ce nom d'utilisateur est-il libre ? La question se pose avant que le compte existe, avec la seule clé publique
    /// (`pseudo_disponible`). Rend `nil` quand le serveur ne répond pas clairement (la fonction n'est pas installée,
    /// réseau lent…) : la création continue, et le nom sera enregistré à la première connexion.
    public func pseudoDisponible(_ pseudo: String) async -> Bool? {
        let entetes = ["apikey": cle, "Authorization": "Bearer " + cle, "Content-Type": "application/json", "Accept": "application/json"]
        guard let url = try? Adresse.url(base, "/rest/v1/rpc/pseudo_disponible"),
              let r = try? await transport.envoyer(Demande(methode: "POST", url: url, entetes: entetes, corps: Data(JSONValeur.objet(["p": .texte(pseudo)]).json.utf8))),
              (200..<300).contains(r.statut), let v = try? JSONValeur(donnees: r.corps) else { return nil }
        return v == .bool(true) ? true : v == .bool(false) ? false : nil
    }

    /// Demande l'email qui permet de choisir un nouveau mot de passe (`resetPasswordForEmail`).
    public func motDePasseOublie(email: String, retour: String) async throws {
        _ = try await demander("/auth/v1/recover", [("redirect_to", retour)], corps: ["email": .texte(email)])
    }

    /// Un lien d'un autre compte que celui qui est ouvert ici.
    public enum AutreCompte: Error { case ouvert(String) }

    /// Ouvre la session que porte le lien d'un email (confirmation de l'adresse, mot de passe oublié) : son jeton de renouvellement
    /// en donne une neuve, avec le compte. Un autre compte déjà ouvert ici n'est pas remplacé.
    @discardableResult
    public func ouvrirLien(_ renouvellement: String) async throws -> Session {
        let r = try await demander("/auth/v1/token", [("grant_type", "refresh_token")], corps: ["refresh_token": .texte(renouvellement)])
        if let ici = session, let j = try? JSONValeur(donnees: r.corps), let s = Session(reponse: j, maintenant: maintenant()), s.id != ici.id {
            _ = try? await demander("/auth/v1/logout", [("scope", "local")], corps: [:], jeton: s.acces)
            throw AutreCompte.ouvert(ici.email)
        }
        renouvellementEnCours = nil
        return try poser(r)
    }

    /// Change le mot de passe du compte connecté (`updateUser`). Les autres appareils restent connectés.
    public func changerMotDePasse(_ motDePasse: String) async throws {
        let acces = try await jeton()
        do {
            _ = try await demander("/auth/v1/user", [], corps: ["password": .texte(motDePasse)], jeton: acces, methode: "PUT")
        } catch ErreurServeur.refus(401, _, _) {
            // Jeton refusé (périmé entre-temps) : un autre est demandé, une seule fois — si la session est révoquée, elle se ferme.
            _ = try await demander("/auth/v1/user", [], corps: ["password": .texte(motDePasse)], jeton: try await jeton(refuse: acces), methode: "PUT")
        }
    }

    /// Les tables du compte connecté, telles que la synchronisation les demande : chaque demande porte le jeton du
    /// moment, renouvelé au besoin.
    public func serveur() throws -> ServeurSupabase {
        guard let s = session else { throw Compte.sansSession }
        return ServeurSupabase(base: base, cle: cle, utilisateur: s.id, transport: transport) { [self] refuse in try await self.jeton(refuse: refuse) }
    }

    /// Ferme la session sur cet appareil (les autres appareils du compte restent connectés). Elle est oubliée ici
    /// tout de suite, réseau ou pas ; le serveur est prévenu ensuite, s'il répond.
    public func deconnecter() async {
        guard let s = session else { return }
        oublier()
        _ = try? await demander("/auth/v1/logout", [("scope", "local")], corps: [:], jeton: s.acces)
    }

    /// Le jeton d'accès à présenter au serveur. Il est renouvelé s'il va expirer, ou si le serveur vient de le
    /// refuser (`refuse`) — sauf si une autre demande en a déjà obtenu un neuf entre-temps : c'est celui-là qui est
    /// rendu. Sans session, il n'y a rien à présenter.
    public func jeton(refuse: String? = nil) async throws -> String {
        guard let s = session else { throw Compte.sansSession }
        if s.acces != refuse && s.expireLe - maintenant() > Compte.margeS { return s.acces }
        return try await renouveler().acces
    }

    /// Demande un jeton neuf. Plusieurs demandes au même moment n'en font qu'une (le serveur ne reprend pas deux fois
    /// le même jeton de renouvellement). Pas de réponse, ou serveur débordé : la session reste, elle sera renouvelée
    /// plus tard. Refus du serveur (session révoquée, compte supprimé) : la session est fermée.
    @discardableResult
    public func renouveler() async throws -> Session {
        if let enCours = renouvellementEnCours { return try await enCours.value }
        guard let s = session else { throw Compte.sansSession }
        let tache = Task { () throws -> Session in
            do {
                let r = try await self.demander("/auth/v1/token", [("grant_type", "refresh_token")], corps: ["refresh_token": .texte(s.renouvellement)])
                // Déconnexion, ou connexion à un autre compte, pendant la demande : cette réponse ne vaut plus rien.
                guard self.session?.renouvellement == s.renouvellement else { throw Compte.sansSession }
                return try self.poser(r)
            } catch let e as ErreurServeur {
                if Compte.ferme(e), self.session?.renouvellement == s.renouvellement { self.oublier() }
                throw e
            }
        }
        renouvellementEnCours = tache
        defer { if renouvellementEnCours == tache { renouvellementEnCours = nil } }
        return try await tache.value
    }

    static let sansSession = ErreurServeur.refus(statut: 401, code: "sans_session", message: "aucun compte connecté sur cet appareil")

    /// Le serveur a-t-il dit non pour de bon ? Un délai dépassé (408) ou trop de demandes (429) ne ferment rien :
    /// la session vaut toujours, le renouvellement repassera.
    static func ferme(_ e: ErreurServeur) -> Bool {
        if case .refus(let statut, _, _) = e { return (400..<500).contains(statut) && statut != 408 && statut != 429 }
        return false
    }

    private func oublier() {
        session = nil
        renouvellementEnCours = nil
        garde?.ecrire(nil)
    }

    private func poser(_ r: Reponse) throws -> Session {
        guard let j = try? JSONValeur(donnees: r.corps), let s = Session(reponse: j, maintenant: maintenant()) else { throw ErreurServeur.illisible("session") }
        session = s
        garde?.ecrire(s.json)
        return s
    }

    private func demander(_ chemin: String, _ parametres: [(String, String)], corps: JSONValeur, jeton: String? = nil, methode: String = "POST") async throws -> Reponse {
        // La version demandée est celle de l'appli web : le serveur répond aux deux dans la même forme.
        var entetes = ["apikey": cle, "Content-Type": "application/json", "Accept": "application/json", "X-Supabase-Api-Version": "2024-01-01"]
        entetes["Authorization"] = "Bearer " + (jeton ?? cle)
        let r = try await transport.envoyer(Demande(methode: methode, url: try Adresse.url(base, chemin, parametres), entetes: entetes, corps: Data(corps.json.utf8)))
        guard (200..<300).contains(r.statut) else { throw ErreurServeur.deReponse(r) }
        return r
    }
}
