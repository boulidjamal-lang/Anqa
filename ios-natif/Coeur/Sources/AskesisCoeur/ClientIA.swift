import Foundation

/// Ce que le serveur dit de l'IA du compte (`iaServeur`) : elle répond, le compte est Pro ou non, les essais gratuits qui
/// restent ce mois-ci (`nil` pour un compte Pro), et si le serveur garde les analyses pour les relancer lui-même.
public struct EtatIA: Equatable, Sendable {
    public var pret: Bool
    public var pro: Bool
    public var restant: Int?
    public var suivi: Bool

    public init(pret: Bool, pro: Bool, restant: Int?, suivi: Bool) {
        self.pret = pret
        self.pro = pro
        self.restant = restant
        self.suivi = suivi
    }
}

/// Ce qui empêche une analyse d'aboutir, avec ce qu'il faut pour décider quoi faire : la relancer (`passagere`), dire
/// pourquoi en deux mots, ou s'arrêter (`arret`). `lisible` : le message est écrit pour la personne ; sinon il garde la
/// mention de son origine (`messageIA`).
public struct ErreurIA: Error, Equatable, Sendable {
    public var message: String
    public var lisible = false
    /// Ce qui passe tout seul (surcharge, délai, réseau) : l'analyse d'un repas est relancée.
    public var passagere = false
    public var raisonCourte: String?
    /// Arrêtée par la personne.
    public var arret = false
    /// La fenêtre est refermée : l'analyse continue au serveur et son résultat sera annoncé.
    public var detachee = false
    public var attenteMs: Double?
    /// Le modèle ne veut qu'une réponse à la fois.
    public var candidatsRefuses = false

    public init(_ message: String) { self.message = message }

    /// Le message montré à la personne (`messageIA`).
    public var affiche: String {
        lisible || message.hasPrefix("Quota atteint") || message.hasPrefix("Gemini est surchargé") ? message : "Erreur Gemini : " + message
    }

    static func lisible(_ message: String, passagere: Bool = false, raison: String? = nil) -> ErreurIA {
        var e = ErreurIA(message)
        e.lisible = true
        e.passagere = passagere
        e.raisonCourte = raison
        return e
    }

    static func arretee(detachee: Bool = false, message: String = "Analyse arrêtée.") -> ErreurIA {
        var e = lisible(message)
        e.arret = true
        e.detachee = detachee
        return e
    }
}

/// Une analyse que le serveur garde (une ligne de la table `analyses_ia`) : où elle en est.
public struct LigneAnalyseIA: Equatable, Sendable {
    /// « attente », « prete », « echec » ou « annulee ».
    public var etat: String
    public var resultat: JSONValeur
    public var erreur: String?
    public var essais: Double
    public var priseLe: String?
    public var majLe: String?
}

/// Une analyse restée au serveur : retrouvée au retour dans l'appli, ses aliments sont à valider au bon jour et au bon repas.
public struct SuiviIA: Equatable, Sendable {
    public var id: String
    /// Quand elle a été déposée (ms).
    public var quand: Double
    public var desc: String
    public var repas: String
    public var date: String

    public init(id: String, quand: Double, desc: String, repas: String, date: String) {
        self.id = id
        self.quand = quand
        self.desc = desc
        self.repas = repas
        self.date = date
    }
}

/// Ce que dit une demande à la fonction « ia » : `statut` 0 quand le réseau est coupé ; 202 : analyse suivie en attente.
public struct ReponseIA: Equatable, Sendable {
    public var statut: Int
    public var corps: JSONValeur
}

/// Le dialogue avec la fonction « ia » du serveur (la clé de l'IA reste là-bas) et la table des analyses suivies.
public protocol ServeurIA: Sendable {
    /// `GET` : où en est l'IA du compte ; `POST` : une demande. Ne lève rien : un réseau coupé est le statut 0.
    func appelerIA(_ methode: String, corps: JSONValeur?) async -> ReponseIA
    func lireAnalyseIA(_ id: String) async throws -> LigneAnalyseIA?
}

/// Les réglages d'une analyse : les attentes entre deux essais, et combien de temps on persévère.
public struct RelancesIA: Equatable, Sendable {
    /// 5 s, 10 s, 20 s, puis toutes les 30 s.
    public var delaisMs: [Double] = [5000, 10000, 20000, 30000]
    /// 15 minutes au plus.
    public var maxMs: Double = 15 * 60000
    /// Toutes les 2,5 s, on relit où en est l'analyse suivie.
    public var sondageMs: Double = 2500
    public init() {}
}

/// L'IA du compte : l'analyse d'un repas (photo, description, ou les deux) avec ses relances, et les autres demandes.
/// Mêmes règles que l'appli web (`analyseIAEnLigne`, `analyseSuivieIA`, `geminiParServeur`, `leverErreurServeurIA`) :
/// - avec le serveur à jour (analyse suivie), la demande y est déposée sous un identifiant choisi ici, et c'est lui qui
///   relance l'IA, appli ouverte, en arrière-plan ou fermée ; la fenêtre relit l'état. Refermée ou appli quittée, le
///   résultat attend : au retour, « Ton analyse de repas est prête » ;
/// - sinon, l'appli relance elle-même (5 s, 10 s, 20 s, puis toutes les 30 s, 15 minutes au plus), tant qu'elle est ouverte.
/// Ne se relance que ce qui passe tout seul (surcharge, délai, réseau) : essais du mois épuisés, demande refusée, compte
/// non connecté s'arrêtent.
@MainActor
public final class ClientIA {
    public static let modele = "gemini-3.5-flash"
    /// Les essais gratuits du mois (le serveur les compte).
    public static let essaisGratuits = 3
    public static let noteSuivi = "Tu peux quitter l'appli : l'analyse continue, le résultat t'attendra ici."
    public static let noteRelance = "L'analyse se relance toute seule."
    public static let questionAccord = "Pour cette analyse, Askēsis envoie à Gemini, l'intelligence artificielle de Google, seulement ce qu'il faut : la photo ou la description du repas, ou les chiffres de ta journée ou de ta période (repas, poids, pas, séances). Jamais ton nom ni ton email.\n\nTu pourras retirer cet accord dans Mon compte."
    /// Le message de « La table analyses_ia est absente ».
    static let dureeRelaisLibreMs = 150_000.0

    /// Une analyse en cours : de quoi la reconnaître, l'arrêter, ou savoir qu'elle ne s'affiche plus.
    public final class Analyse: @unchecked Sendable {
        public var arretee = false
        public var id: String?
        public var detachee = false
        init() {}
    }

    public let serveur: any ServeurIA
    public var etat: EtatIA?
    public var relances = RelancesIA()
    /// Le temps, en millisecondes.
    public var maintenant: @MainActor () -> Double = { Date().timeIntervalSince1970 * 1000 }
    /// Attend ce temps (ms) ; `tic` reçoit les secondes qui restent. S'arrête plus tôt quand `fin` le demande.
    public var attendre: @MainActor (_ ms: Double, _ fin: @MainActor () -> Bool, _ tic: (@MainActor (Int) -> Void)?) async -> Void = { ms, fin, tic in
        let but = Date().timeIntervalSince1970 * 1000 + ms
        while true {
            let reste = but - Date().timeIntervalSince1970 * 1000
            if reste <= 0 || fin() { return }
            tic?(Int((reste / 1000).rounded(.up)))
            try? await Task.sleep(nanoseconds: UInt64(Swift.min(250, reste) * 1_000_000))
        }
    }
    public var nouvelId: @MainActor () -> String = { UUID().uuidString.lowercased() }
    /// L'accord de la personne pour envoyer ses repas à Gemini : déjà donné, ou demandé maintenant (`accordIA`).
    public var accord: @MainActor () async -> Bool = { true }
    public var lireSuivi: @MainActor () -> SuiviIA? = { nil }
    public var garderSuivi: @MainActor (SuiviIA) -> Void = { _ in }
    public var oublierSuivi: @MainActor (_ id: String?) -> Void = { _ in }
    /// L'état de l'analyse et la ligne de relance sous lui (`direRelanceIA`) ; `note` nil : la ligne disparaît.
    public var direRelance: @MainActor (_ texte: String?, _ note: String?) -> Void = { _, _ in }
    /// La fenêtre montre toujours cette analyse (`fenetreIASuit`).
    public var fenetreSuit: @MainActor (Analyse) -> Bool = { _ in true }
    /// Une analyse laissée au serveur : on la surveillera jusqu'à son résultat (`veillerSuiviIA`).
    public var veiller: @MainActor (_ delaiMs: Double?) -> Void = { _ in }
    /// Une ancienne analyse est arrêtée : son annonce « prête » n'a plus lieu d'être.
    public var oublierAnnonce: @MainActor () -> Void = {}
    /// Une réponse refusée à plusieurs candidats à la fois : le modèle n'en veut qu'une (`IA_UNE_REPONSE_LS`).
    public var uneSeuleReponse: @MainActor () -> Bool = { false }
    public var retenirUneSeuleReponse: @MainActor () -> Void = {}
    /// Les attentes entre deux demandes quand le serveur est surchargé : 1,5 s puis 3 s.
    public var delaisSurcharge: [Double] = [1500, 3000]
    /// Apple Intelligence sur l'iPhone (`NATIF.IAApple`) ; `nil` : pas branchée (les tests, un Mac).
    public var moteurLocal: (any MoteurLocalIA)?
    /// Ce que sait faire l'iPhone, relu avant chaque demande (`rafraichirMoteurLocal`).
    public internal(set) var etatLocal: EtatMoteurLocal?
    /// Le moteur choisi dans Profil (`reglagesIA().moteur`) : Apple Intelligence d'abord, quand elle est là.
    public var reglageMoteur: @MainActor () -> MoteurIA = { .apple }
    /// L'IA en ligne (Gemini, par le serveur) répond ; coupée, rien ne part au serveur et tout passe par l'IA de l'iPhone.
    public var enLigne = true
    /// Ce qu'on dit quand une demande aurait dû partir en ligne.
    public static let iaEnLigneCoupee = "L'IA en ligne est coupée pour l'instant : seule l'IA de ton iPhone répond (Moi › Réglages › Intelligence artificielle)."

    /// Ce que donne la lecture d'une analyse suivie.
    enum Lecture { case erreur, absente, ligne(LigneAnalyseIA) }

    func lire(_ id: String) async -> Lecture {
        do {
            guard let l = try await serveur.lireAnalyseIA(id) else { return .absente }
            return .ligne(l)
        } catch {
            return .erreur
        }
    }

    public internal(set) var analyse: Analyse?
    /// Les demandes qu'on n'attend pas (annuler, relancer) : le test les attend.
    public private(set) var enFond: [Task<Void, Never>] = []
    /// Garder trace des demandes qu'on n'attend pas (pour qu'un test les attende).
    public var suivreLeFond = false

    public init(serveur: any ServeurIA) { self.serveur = serveur }

    public func attendreLeFond() async {
        let taches = enFond
        enFond = []
        for t in taches { await t.value }
    }

    private func lancerEnFond(_ travail: @escaping @MainActor () async -> Void) {
        let t = Task { await travail() }
        if suivreLeFond { enFond.append(t) }
    }

    /// L'arrêt demandé par la personne (`arreterAnalyseIA`).
    public func arreter() { analyse?.arretee = true }

    // MARK: Où en est l'IA du compte

    /// `verifierIAServeur` : l'IA par le serveur est disponible si elle répond.
    public func verifierEtat() async {
        guard enLigne else { etat = nil; return }
        let r = await serveur.appelerIA("GET", corps: nil)
        etat = nil
        guard r.statut == 200, let c = r.corps.objet, c["pret"]?.estVraiJS == true else { return }
        etat = EtatIA(pret: true, pro: c["pro"]?.estVraiJS == true, restant: c["restant"].flatMap { $0.estNul ? nil : $0.nombre }.map { Int($0) }, suivi: c["suivi"]?.estVraiJS == true)
    }

    public func oublierEtat() { etat = nil }

    private func noterRestant(_ corps: JSONValeur) {
        guard let restant = corps["restant"], etat != nil else { return }
        etat?.restant = restant.estNul ? nil : restant.nombre.map { Int($0) }
    }

    // MARK: Ce que dit le serveur

    /// Les textes des réponses de l'IA (`textesCandidats`) ; aucun : « Réponse vide. ».
    static func textes(_ j: JSONValeur) throws -> [String] {
        let t = (j["candidates"]?.liste ?? []).map { c in
            (c["content"]?["parts"]?.liste ?? []).map { p in p["text"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "" }.joined()
        }.filter { !$0.isEmpty }
        if t.isEmpty { throw ErreurIA("Réponse vide.") }
        return t
    }

    /// Le refus du serveur, dit clairement (`leverErreurServeurIA`) ; `passagere` : ce qui passe tout seul.
    static func erreurServeur(statut: Int, corps: JSONValeur, candidats: Int) -> ErreurIA {
        switch statut {
        case 402:
            return .lisible("Tes \(essaisGratuits) essais IA du mois sont utilisés : ils reviennent le mois prochain.")
        case 0:
            return .lisible("Pas de connexion au serveur. Réessaie dans un instant.", passagere: true, raison: "Pas de réseau")
        case 401:
            return .lisible("Connecte-toi pour utiliser l'IA.")
        case 429:
            return .lisible("Quota atteint. Réessaie dans un moment.", passagere: true, raison: "L'IA est très demandée")
        // Le serveur n'a pas eu de réponse de l'IA dans son délai : l'essai est rendu, le message le dit simplement.
        case 504:
            return .lisible("L'IA met trop de temps à répondre pour l'instant. Réessaie dans un moment : cet essai ne t'a pas été compté.", passagere: true, raison: "L'IA met trop de temps à répondre")
        case 503:
            let m = corps["erreur"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
            if m.contains("configurée") { return .lisible(m) }
            return .lisible("Gemini est surchargé pour le moment (forte demande). Réessaie dans une minute.", passagere: true, raison: "L'IA est surchargée")
        default:
            let m = corps["error"]?["message"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? corps["erreur"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "HTTP \(statut)"
            var e = ErreurIA(m)
            if statut == 400 && candidats > 1 && m.range(of: "candidat", options: .caseInsensitive) != nil { e.candidatsRefuses = true; return e }
            if statut == 400 && m.range(of: "location is not supported", options: .caseInsensitive) != nil {
                return .lisible("Google refuse pour l'instant les demandes d'IA venant du serveur de l'appli. Réessaie plus tard.")
            }
            if statut >= 500 { e.passagere = true; e.raisonCourte = "L'IA ne répond pas" }
            return e
        }
    }

    // MARK: Une demande sans analyse suivie

    /// `geminiParServeur` : une demande, rejouée deux fois (1,5 s, 3 s) quand le serveur est surchargé.
    func parServeur(_ parts: [JSONValeur], tache: String, candidats: Int) async throws -> [String] {
        var rep: ReponseIA
        var essai = 0
        while true {
            var corps: [String: JSONValeur] = ["parts": .liste(parts), "modele": .texte(Self.modele), "tache": .texte(tache)]
            if candidats > 1 { corps["candidats"] = .nombre(Double(candidats)) }
            rep = await serveur.appelerIA("POST", corps: .objet(corps))
            if rep.statut == 503 && essai < delaisSurcharge.count && !(rep.corps["erreur"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "").contains("configurée") {
                await attendre(delaisSurcharge[essai], { false }, nil)
                essai += 1
                continue
            }
            break
        }
        noterRestant(rep.corps)
        if rep.statut != 200 { throw Self.erreurServeur(statut: rep.statut, corps: rep.corps, candidats: candidats) }
        return try Self.textes(rep.corps)
    }

    /// `geminiTextes` : avec l'accord de la personne.
    func textes(_ parts: [JSONValeur], tache: String, candidats: Int) async throws -> [String] {
        guard enLigne else { throw ErreurIA.lisible(Self.iaEnLigneCoupee) }
        if !(await accord()) { throw ErreurIA.lisible("Analyse annulée : rien n'a été envoyé.") }
        return try await parServeur(parts, tache: tache, candidats: candidats)
    }

    /// `geminiCandidats` : plusieurs réponses en une seule demande ; si le modèle refuse plusieurs réponses, une seule (et
    /// on s'en souvient).
    func candidats(_ parts: [JSONValeur], tache: String, n: Int) async throws -> [String] {
        if n > 1 && !uneSeuleReponse() {
            do { return try await textes(parts, tache: tache, candidats: n) } catch let e as ErreurIA {
                if !e.candidatsRefuses { throw e }
                retenirUneSeuleReponse()
            }
        }
        return try await textes(parts, tache: tache, candidats: 1)
    }

    /// Le choix de l'IA parmi les entrées de la base (`demanderChoixIA`) : sa réponse, ou `nil` si elle est illisible.
    public func demanderChoix(_ consigne: String) async throws -> JSONValeur? {
        let t = try await textes([.objet(["text": .texte(consigne + AnalyseIA.formatChoix)])], tache: "photo", candidats: 1)
        return AnalyseIA.lire(t[0])
    }

    // MARK: L'analyse d'un repas

    /// L'analyse d'un repas, avec ses relances (`analyseIAEnLigne`). Rend les textes des réponses de l'IA.
    public func analyserRepas(parts: [JSONValeur], desc: String, repas: String, date: String) async throws -> [String] {
        let jeton = Analyse()
        analyse = jeton
        let debut = maintenant()
        var essai = 0
        while true {
            if jeton.arretee { throw ErreurIA.arretee() }
            do {
                if let e = etat, e.pret, e.suivi { return try await analyseSuivie(parts, desc: desc, repas: repas, date: date, jeton: jeton) }
                return try await candidats(parts, tache: "photo", n: 3)
            } catch let e as ErreurIA {
                if e.arret { throw e }
                if jeton.arretee { throw ErreurIA.arretee() }
                if !e.passagere || maintenant() - debut > relances.maxMs { throw e }
                if !fenetreSuit(jeton) { throw ErreurIA.arretee(detachee: true) }
                let attente = e.attenteMs ?? relances.delaisMs[Swift.min(essai, relances.delaisMs.count - 1)]
                let raison = e.raisonCourte ?? "L'IA ne répond pas pour l'instant"
                await attendre(attente, { jeton.arretee || !self.fenetreSuit(jeton) }) { sec in
                    self.direRelance("\(raison) · nouvel essai dans \(sec) s", Self.noteRelance)
                }
                if jeton.arretee { throw ErreurIA.arretee() }
                if !fenetreSuit(jeton) { throw ErreurIA.arretee(detachee: true) }
                direRelance("Reconnaissance des aliments…", Self.noteRelance)
                essai += 1
            }
        }
    }

    /// Plus aucun passage du serveur ne s'occupe de la demande (son temps est écoulé) : il faut le relancer (`suiviIALibre`).
    func suiviLibre(_ l: LigneAnalyseIA) -> Bool {
        guard let pris = l.priseLe, !pris.isEmpty else { return true }
        guard let t = Self.dateMs(l.majLe.flatMap { $0.isEmpty ? nil : $0 } ?? pris) else { return false }
        return maintenant() - t > Self.dureeRelaisLibreMs
    }

    /// `Date.parse` d'une date du serveur (« 2026-12-10T06:34:31.123456+00:00 », « …Z »), en ms ; `nil` si illisible.
    static func dateMs(_ texte: String) -> Double? {
        guard let re = try? NSRegularExpression(pattern: #"^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d+))?)?)?(Z|[+-]\d{2}:?\d{2})?$"#),
              let m = re.firstMatch(in: texte, range: NSRange(texte.startIndex..., in: texte)) else { return nil }
        func g(_ i: Int) -> String? { Range(m.range(at: i), in: texte).map { String(texte[$0]) } }
        var c = DateComponents()
        c.year = Int(g(1) ?? ""); c.month = Int(g(2) ?? ""); c.day = Int(g(3) ?? "")
        c.hour = Int(g(4) ?? "0"); c.minute = Int(g(5) ?? "0"); c.second = Int(g(6) ?? "0")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        guard let d = cal.date(from: c) else { return nil }
        var ms = d.timeIntervalSince1970 * 1000
        if let f = g(7) { ms += (Double("0." + f) ?? 0) * 1000 }
        if let z = g(8), z != "Z" {
            let signe: Double = z.hasPrefix("-") ? -1 : 1
            let chiffres = z.dropFirst().replacingOccurrences(of: ":", with: "")
            let heures = Double(chiffres.prefix(2)) ?? 0
            let minutes = Double(chiffres.suffix(2)) ?? 0
            ms -= signe * (heures * 60 + minutes) * 60_000
        }
        return ms.rounded(.down)
    }

    /// L'analyse suivie : déposée au serveur, qui relance l'IA lui-même (`analyseSuivieIA`).
    func analyseSuivie(_ parts: [JSONValeur], desc: String, repas: String, date: String, jeton: Analyse) async throws -> [String] {
        if !(await accord()) { throw ErreurIA.lisible("Analyse annulée : rien n'a été envoyé.") }
        // Une analyse précédente encore gardée au serveur : arrêtée (ses essais sont rendus), celle-ci prend sa place.
        if let ancienne = lireSuivi(), ancienne.id != jeton.id {
            oublierAnnonce()
            // Avant le nouveau dépôt, pour que le serveur rende ses essais d'abord.
            _ = await serveur.appelerIA("POST", corps: ["annuler": .texte(ancienne.id)])
        }
        let id = jeton.id ?? { let n = nouvelId(); jeton.id = n; return n }()
        garderSuivi(SuiviIA(id: id, quand: maintenant(), desc: desc, repas: repas, date: date))
        let rep = await serveur.appelerIA("POST", corps: ["parts": .liste(parts), "modele": .texte(Self.modele), "tache": "photo", "candidats": 3, "suivi": .texte(id)])
        noterRestant(rep.corps)
        if rep.statut == 200 {
            oublierSuivi(id)
            return try Self.textes(rep.corps)
        }
        if rep.statut == 0 {
            // Réseau coupé pendant le dépôt : reçue ou pas, on ne le sait pas. Reçue, on la suit ; sinon le dépôt repart
            // (même identifiant : rien n'est compté deux fois).
            if case .ligne = await lire(id) {} else { throw ErreurIA.lisible("Pas de connexion au serveur. Réessaie dans un instant.", passagere: true, raison: "Pas de réseau") }
        } else if rep.statut != 202 {
            oublierSuivi(id)
            throw Self.erreurServeur(statut: rep.statut, corps: rep.corps, candidats: 3)
        }
        // En attente : le serveur relance. La fenêtre relit l'état.
        var dernierRelais = 0.0, sansLigne = 0
        while true {
            if jeton.arretee {
                lancerEnFond {
                    let r = await self.serveur.appelerIA("POST", corps: ["annuler": .texte(id)])
                    self.noterRestant(r.corps)
                }
                oublierSuivi(id)
                throw ErreurIA.arretee()
            }
            // Fenêtre refermée : l'analyse continue au serveur, le résultat sera annoncé.
            if !fenetreSuit(jeton) {
                jeton.detachee = true
                veiller(nil)
                throw ErreurIA.arretee(detachee: true, message: "")
            }
            switch await lire(id) {
            case .ligne(let l):
                switch l.etat {
                case "prete":
                    oublierSuivi(id)
                    return try Self.textes(l.resultat)
                case "echec":
                    oublierSuivi(id)
                    throw ErreurIA.lisible(l.erreur.flatMap { $0.isEmpty ? nil : $0 } ?? "L'IA n'a pas pu répondre.")
                case "annulee":
                    oublierSuivi(id)
                    throw ErreurIA.arretee()
                default:
                    let n = Int(l.essais.isNaN ? 0 : l.essais) + 1
                    direRelance("L'IA est très demandée : le serveur réessaie (essai \(n))", Self.noteSuivi)
                    if suiviLibre(l) && maintenant() - dernierRelais > 10000 {
                        dernierRelais = maintenant()
                        lancerEnFond { _ = await self.serveur.appelerIA("POST", corps: ["continuer": .texte(id)]) }
                    }
                }
            case .absente:
                sansLigne += 1
                if sansLigne > 4 { throw ErreurIA.lisible("L'analyse n'a pas pu être suivie. Réessaie.", passagere: true) }
            case .erreur:
                direRelance("Pas de réseau : l'analyse continue sur le serveur…", Self.noteSuivi)
            }
            await attendre(relances.sondageMs, { jeton.arretee || !self.fenetreSuit(jeton) }, nil)
        }
    }

    // MARK: Au retour dans l'appli

    /// Ce qu'il faut faire d'une analyse restée au serveur (`verifierSuiviIA`).
    public enum SuiteReprise: Equatable, Sendable {
        /// Rien à faire.
        case rien
        /// Le résultat est là : « Ton analyse de repas est prête » ; ses aliments sont à valider.
        case prete(SuiviIA, JSONValeur)
        /// L'analyse n'a pas abouti : à dire.
        case info(String)
        /// Pas encore : regarder de nouveau dans ce délai (ms).
        case revoir(Double)
    }

    /// Une analyse gardée au serveur et que la fenêtre ne suit plus (refermée, appli quittée puis rouverte) : on la surveille
    /// jusqu'à son résultat, annoncé par un message à toucher.
    public func verifierSuivi(enArrierePlan: Bool = false) async -> SuiteReprise {
        guard let v = lireSuivi() else { return .rien }
        // La fenêtre d'analyse s'en occupe déjà.
        if let a = analyse, a.id == v.id, !a.arretee, !a.detachee, fenetreSuit(a) { return .rien }
        if maintenant() - v.quand > 24 * 3600_000 { oublierSuivi(v.id); return .rien }
        let l: LigneAnalyseIA
        switch await lire(v.id) {
        case .erreur: return enArrierePlan ? .rien : .revoir(8000)
        case .absente:
            // Jamais arrivée au serveur (réseau coupé au dépôt) : rien à attendre passé dix minutes.
            if maintenant() - v.quand > 10 * 60_000 { oublierSuivi(v.id); return .rien }
            return enArrierePlan ? .rien : .revoir(8000)
        case .ligne(let trouvee): l = trouvee
        }
        switch l.etat {
        case "prete": return .prete(v, l.resultat)
        case "echec":
            oublierSuivi(v.id)
            return .info("L'analyse de ton repas n'a pas abouti : " + (l.erreur.flatMap { $0.isEmpty ? nil : $0 } ?? "réessaie plus tard."))
        case "annulee":
            oublierSuivi(v.id)
            return .rien
        default:
            if suiviLibre(l) { lancerEnFond { _ = await self.serveur.appelerIA("POST", corps: ["continuer": .texte(v.id)]) } }
            return enArrierePlan ? .rien : .revoir(5000)
        }
    }
}

extension ServeurSupabase: ServeurIA {
    /// La fonction « ia » (`invoquerIA`) : une demande avec le jeton du compte. Un réseau coupé : le statut 0.
    public func appelerIA(_ methode: String, corps: JSONValeur?) async -> ReponseIA {
        do {
            let url = try Adresse.url(base, "/functions/v1/ia", [("forceFunctionRegion", "us-east-1")])
            let acces = try await jeton(nil)
            var entetes = ["apikey": cle, "Authorization": "Bearer " + acces, "Accept": "*/*"]
            if corps != nil { entetes["Content-Type"] = "application/json" }
            let r = try await transport.envoyer(Demande(methode: methode, url: url, entetes: entetes, corps: corps.map { Data($0.json.utf8) }, delai: 120))
            let json = (try? JSONValeur(donnees: r.corps)) ?? .objet([:])
            if (200..<300).contains(r.statut) {
                return ReponseIA(statut: json["etat"] == .texte("attente") && json["suivi"]?.estVraiJS == true ? 202 : 200, corps: json)
            }
            return ReponseIA(statut: r.statut, corps: json.estObjetSimple ? json : .objet([:]))
        } catch {
            return ReponseIA(statut: 0, corps: .objet([:]))
        }
    }

    /// Où en est une analyse suivie (`lireLigneSuiviIA`) ; `nil` : le serveur n'a pas cette ligne.
    public func lireAnalyseIA(_ id: String) async throws -> LigneAnalyseIA? {
        let r = try await demander("GET", "/rest/v1/analyses_ia", [("select", "etat,resultat,erreur,essais,prise_le,maj_le"), ("id", "eq." + id)])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("analyses_ia") }
        guard let l = lignes.first else { return nil }
        return LigneAnalyseIA(etat: l["etat"]?.texte ?? "", resultat: l["resultat"] ?? .nul, erreur: l["erreur"]?.texte, essais: l["essais"]?.nombreOuZero ?? 0,
                              priseLe: l["prise_le"]?.texte, majLe: l["maj_le"]?.texte)
    }
}
