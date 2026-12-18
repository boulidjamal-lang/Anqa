import Foundation
import Observation

/// Une tuile « À surveiller » : le chiffre, la ligne dessous, et sa sorte (« alerte », « attention » ou vide).
public struct TuileVeille: Equatable, Sendable {
    public var valeur: String
    public var sous: String
    public var sorte: String
    public init(_ valeur: String = "—", _ sous: String, _ sorte: String = "") { self.valeur = valeur; self.sous = sous; self.sorte = sorte }
}

/// L'écran Administration, sans son dessin (`chargerAdmin`, `rafraichirListeComptes`, `chargerVeilleAdmin`) : la
/// liste des comptes, les chiffres du haut, les quatre tuiles « À surveiller ».
@MainActor
@Observable
public final class ModeleAdmin {
    let application: Application
    public private(set) var comptes: [CompteAdmin] = []
    public private(set) var parId: [String: CompteAdmin] = [:]
    public private(set) var apercu = ApercuAdmin()
    /// La phrase sous la liste : « Chargement des comptes… », « Aucun compte ne correspond. », une erreur, ou rien.
    public private(set) var etat = "Chargement des comptes…"
    public var filtre: FiltreComptes = .tous { didSet { if filtre != oldValue { listeComplete = false } } }
    public var recherche = ""
    public var listeComplete = false
    public private(set) var signalementsParCompte: [String: Int] = [:]
    public private(set) var enSeance: Set<String> = []
    public private(set) var tuileTableau = TuileVeille("—", "actifs aujourd'hui")
    public private(set) var tuileSignalements = TuileVeille("—", "à traiter sous 24 h")
    public private(set) var tuileErreurs = TuileVeille("—", "sur 7 jours")
    public private(set) var tuileServeur = TuileVeille("—", "vérification…")
    /// Ce qui attend l'administrateur : aliments à valider, signalements (pastilles).
    public private(set) var alimentsAValider = 0
    public private(set) var tableau: TableauAdmin?
    /// « sql » : la fonction manque ; « autre » : indisponible ; `nil` : chargé (ou en cours).
    public private(set) var tableauErreur: String?
    public private(set) var serveur: EtatServeurAdmin?
    @ObservationIgnored private var veilleLe: Double = 0
    @ObservationIgnored private var fusionLe: Double = 0

    public init(application: Application) {
        self.application = application
    }

    var maintenantMs: Double { application.horloge() * 1000 }
    public var moi: String { application.utilisateur }

    // MARK: La liste

    /// Les comptes retenus par le filtre et la recherche.
    public var retenus: [CompteAdmin] {
        Admin.comptesRetenus(comptes, filtre: filtre, recherche: recherche, moi: moi, maintenant: maintenantMs)
    }

    /// Ceux qu'on montre : tous dès qu'il y a une recherche, un filtre, ou « Voir les N comptes » ; sinon les 6 premiers.
    public var montres: [CompteAdmin] {
        let r = retenus
        let toutVoir = listeComplete || !recherche.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || filtre != .tous
        return toutVoir ? r : Array(r.prefix(Admin.comptesMontres))
    }

    /// La phrase sous la liste.
    public var phrase: String {
        if !etat.isEmpty { return etat }
        if comptes.isEmpty { return "Aucun compte trouvé." }
        return retenus.isEmpty ? "Aucun compte ne correspond." : ""
    }

    public func etiquette(_ c: CompteAdmin) -> EtiquetteCompte {
        Admin.etiquette(c, moi: c.id == moi, signalements: signalementsParCompte[c.id] ?? 0, enSeance: enSeance, maintenant: maintenantMs)
    }

    public func sousTitre(_ c: CompteAdmin) -> String { Admin.sousTitre(c, moi: c.id == moi) }

    /// Le nom d'un compte, même inconnu de la liste.
    public func nom(_ id: String) -> String { parId[id]?.nom ?? Admin.compteSansNom(id) }

    // MARK: Le chargement

    /// Recharge les comptes (`chargerAdmin`), les chiffres et les tuiles.
    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { etat = "Pas de connexion au serveur."; return }
        if comptes.isEmpty { etat = "Chargement des comptes…" }
        do {
            let liste = try await s.adminComptes()
            comptes = liste
            parId = liste.reduce(into: [:]) { $0[$1.id] = $1 }
            etat = ""
        } catch {
            etat = "Erreur : " + Messages.compte(error) + " — le script SQL de sécurisation a-t-il bien été exécuté avec ton email admin ?"
            return
        }
        await chargerApercu(s)
        await chargerVeille(force: false)
    }

    func chargerApercu(_ s: ServeurSupabase) async {
        do { apercu = try await s.adminApercu() } catch {
            // Le SQL du journal n'est peut-être pas passé : un comptage ici plutôt que des tirets.
            let m = maintenantMs
            apercu = ApercuAdmin(total: comptes.count, actifs: comptes.filter { $0.statut == nil }.count, inactifs: comptes.filter { Admin.estInactif($0, maintenant: m) }.count,
                                 suspendus: comptes.filter { $0.statut == "suspendu" }.count, supprimes: comptes.filter { $0.statut == "supprime" }.count)
        }
    }

    /// Les quatre tuiles (`chargerVeilleAdmin`), au plus toutes les 30 secondes sauf `force`.
    public func chargerVeille(force: Bool) async {
        let t = maintenantMs
        if !force && t - veilleLe < 30_000 { return }
        veilleLe = t
        guard let s = try? await application.serveurAdmin() else { return }
        async let a: Void = chargerTableau(s)
        async let b: Void = compterSignalements(s)
        async let c: Void = compterErreurs(s)
        async let d: Void = verifierServeur(s, force: false)
        async let e: Void = compterAValider(s)
        _ = await (a, b, c, d, e)
    }

    func chargerTableau(_ s: ServeurSupabase) async {
        do {
            if let t = try await s.adminTableau() {
                tableau = Admin.tableau(t)
                tableauErreur = nil
            } else { tableau = nil; tableauErreur = "autre" }
        } catch {
            tableau = nil
            tableauErreur = Messages.sqlManquant(error) ? "sql" : "autre"
        }
        guard let t = tableau else {
            tuileTableau = TuileVeille("—", tableauErreur == "sql" ? "SQL « Administration » à passer" : "indisponible")
            return
        }
        enSeance = Set(t.enSeance.map { $0.lowercased() }.filter { !$0.isEmpty && $0 != "?" })
        tuileTableau = TuileVeille("\(t.actifsJour)", (t.actifsJour > 1 ? "actifs" : "actif") + " aujourd’hui")
    }

    /// Relit le tableau de bord (à l'ouverture de sa feuille).
    public func rechargerTableau() async {
        guard let s = try? await application.serveurAdmin() else { return }
        await chargerTableau(s)
    }

    func compterSignalements(_ s: ServeurSupabase) async {
        do {
            let r = try await s.adminSignalements(traites: false, comptes: parId)
            noterSignalements(r.liste)
        } catch {
            tuileSignalements = TuileVeille("—", Messages.sqlManquant(error) ? "SQL « App iOS » à passer" : "indisponible")
        }
    }

    /// Les signalements en attente viennent d'être lus : les pastilles et la tuile suivent.
    func noterSignalements(_ liste: [SignalementAdmin]) {
        signalementsParCompte = Admin.signalementsParCompte(liste)
        let n = liste.count
        tuileSignalements = TuileVeille("\(n)", n > 0 ? "à traiter sous 24 h" : "rien à traiter", n > 0 ? "alerte" : "")
    }

    public var signalementsEnAttente: Int { signalementsParCompte.values.reduce(0, +) }

    func compterErreurs(_ s: ServeurSupabase) async {
        do {
            let n = try await s.adminCompterErreurs(depuis: application.horloge() - 7 * 86_400)
            tuileErreurs = TuileVeille("\(n)", n > 0 ? "à regarder, sur 7 jours" : "aucune sur 7 jours")
        } catch {
            tuileErreurs = TuileVeille("—", Messages.sqlManquant(error) ? "SQL « Administration » à passer" : "indisponible")
        }
    }

    public func recompterErreurs() async {
        guard let s = try? await application.serveurAdmin() else { return }
        await compterErreurs(s)
    }

    /// Les aliments à valider (`compterAValiderAdmin`), après la fusion des doublons en attente.
    func compterAValider(_ s: ServeurSupabase) async {
        await fusionnerDoublons(s, force: false)
        if let n = try? await s.compterAdmin("aliments_partages", [("valide", "eq.false"), ("or", "(supprime.is.null,supprime.eq.false)")]) { alimentsAValider = max(0, n) }
    }

    public func recompterAValider() async {
        guard let s = try? await application.serveurAdmin() else { return }
        if let n = try? await s.compterAdmin("aliments_partages", [("valide", "eq.false"), ("or", "(supprime.is.null,supprime.eq.false)")]) { alimentsAValider = max(0, n) }
    }

    /// Fusionne les aliments en attente qui font doublon (`fusionnerDoublonsAliments`), au plus toutes les 5 minutes
    /// sauf `force`. Rend le nombre de doublons retirés.
    @discardableResult
    func fusionnerDoublons(_ s: ServeurSupabase, force: Bool) async -> Int {
        let t = maintenantMs
        if !force && t - fusionLe < 5 * 60_000 { return 0 }
        fusionLe = t
        return (try? await AdminAliments.fusionnerEnAttente(s, qui: "fusion (" + application.email + ")", maintenant: application.horloge())) ?? 0
    }

    public func fusionnerDoublons(force: Bool) async -> Int {
        guard let s = try? await application.serveurAdmin() else { return 0 }
        return await fusionnerDoublons(s, force: force)
    }

    // MARK: Serveur et SQL

    func verifierServeur(_ s: ServeurSupabase, force: Bool) async {
        if !force, let e = serveur, maintenantMs - e.le < 30_000 { majTuileServeur(); return }
        let debut = Date()
        async let supabase = s.sonderTable("seances_musculation")
        async let rls = s.sonderRegles()
        async let accents = sonderAccents(s)
        async let gymbro = s.sonderTable("pseudos")
        async let pro = s.sonderTable("abonnements")
        async let appstore = s.sonderTable("gymbros_signalements")
        async let direct = s.sonderFonction("gymbro_direct")
        async let saisons = s.sonderFonction("gymbro_saisons")
        async let defis = s.sonderFonction("mes_defis")
        async let withings = s.sonderJetonsWithings()
        async let adminSignal = s.sonderFonction("admin_signalements", ["p_traites": true])
        async let adminErreurs = s.sonderTable("erreurs_appli")
        let premier = await supabase
        let duree = Int(Date().timeIntervalSince(debut) * 1000)
        func deux(_ a: String, _ b: String) -> String { a == "ok" && b == "ok" ? "ok" : (a == "inconnu" || b == "inconnu") ? "inconnu" : "ko" }
        let r: [String: String] = ["supabase": premier, "rls": await rls, "accents": await accents, "gymbro": await gymbro, "pro": await pro,
                                   "appstore": await appstore, "direct": await direct, "saison": deux(await saisons, await defis),
                                   "withings": await withings, "admin": deux(await adminSignal, await adminErreurs)]
        // L'IA en ligne coupée dans l'app : rien ne part à la fonction « ia », pas même pour la sonder.
        var ia: Bool?
        if !application.iaEnLigneCoupee {
            let reponseIA = await s.appelerIA("GET", corps: nil)
            ia = reponseIA.statut == 200 && reponseIA.corps["pret"]?.estVraiJS == true
        }
        serveur = EtatServeurAdmin(resultats: r, ms: duree, le: maintenantMs, iaServeur: ia)
        majTuileServeur()
    }

    /// La table des aliments : présente, et avec sa colonne de recherche sans accents (sinon « À compléter »).
    func sonderAccents(_ s: ServeurSupabase) async -> String {
        let t = await s.sonderTable(RechercheEnLigne.table)
        guard t == "ok" else { return t }
        guard let colonnes = try? await s.colonnes(RechercheEnLigne.table) else { return "ok" }
        let schema = SchemaAliments(colonnes: colonnes)
        return !schema.vide && schema.recherche == nil ? "attention" : "ok"
    }

    public func verifierServeur(force: Bool) async {
        guard let s = try? await application.serveurAdmin() else { return }
        await verifierServeur(s, force: force)
    }

    private func majTuileServeur() {
        guard let e = serveur else { return }
        let b = e.bilan
        tuileServeur = TuileVeille(b.injoignable ? "?" : "\(b.points)",
                                   b.injoignable ? "serveur injoignable" : b.points > 0 ? (b.points > 1 ? "points à régler" : "point à régler") : "tout est en place",
                                   b.injoignable || b.points > 0 ? "attention" : "")
    }

    // MARK: Les actions sur un compte (aussi depuis un signalement)

    /// Suspend un compte, ou le réactive s'il l'est (`suspendreUtilisateur`) ; `motif` : celui donné (vide permis).
    public func suspendre(_ id: String, motif: String) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let c = parId[id]
        let reactive = c?.statut == "suspendu"
        let nom = c?.nomCourt ?? Admin.compteSansNom(id)
        do { try await s.adminDefinirBlocage(id, type: reactive ? nil : "suspendu") } catch {
            return "Erreur : " + Messages.compte(error) + " — as-tu exécuté le tout dernier script SQL (avec admin_definir_blocage) ?"
        }
        await s.adminConsigner(reactive ? "reactiver" : "suspendre", cible: id, libelle: nom, motif: motif)
        await charger()
        return nil
    }

    /// Archive un compte, ou le désarchive s'il l'est (`supprimerUtilisateur`).
    public func archiver(_ id: String, motif: String) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let c = parId[id]
        let desarchive = c?.statut == "supprime"
        let nom = c?.nomCourt ?? Admin.compteSansNom(id)
        do { try await s.adminDefinirBlocage(id, type: desarchive ? nil : "supprime") } catch {
            return "Erreur : " + Messages.compte(error) + " — as-tu exécuté le tout dernier script SQL (avec admin_definir_blocage) ?"
        }
        await s.adminConsigner(desarchive ? "reactiver" : "supprimer", cible: id, libelle: nom, motif: motif)
        await charger()
        return nil
    }

    /// La question posée avant de suspendre ou réactiver.
    public func questionSuspendre(_ id: String) -> String {
        let c = parId[id], nom = c?.nomCourt ?? Admin.compteSansNom(id)
        return c?.statut == "suspendu" ? "Réactiver le compte " + nom + " ?" : "Suspendre " + nom + " ? Il ne pourra plus se connecter, ses données sont conservées."
    }

    /// La question posée avant d'archiver ou désarchiver.
    public func questionArchiver(_ id: String) -> String {
        let c = parId[id], nom = c?.nomCourt ?? Admin.compteSansNom(id)
        return c?.statut == "supprime" ? "Désarchiver " + nom + " ? Il pourra de nouveau se connecter et retrouvera ses données."
            : "Archiver " + nom + " ? Il ne pourra plus se connecter, ses données restent en base (réversible)."
    }

    /// Efface un compte pour de bon (`validerSuppressionDefinitive`) : l'adresse (ou l'identifiant) retapée doit être
    /// la sienne, et le mot de passe de l'administrateur le bon. Rend `nil` si c'est fait, sinon ce qu'il faut dire.
    public func effacer(_ id: String, saisie: String, motDePasse: String) async -> String? {
        let attendu = (parId[id]?.email ?? id).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if saisie.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() != attendu { return "L'adresse tapée ne correspond pas à celle du compte à supprimer." }
        if motDePasse.isEmpty { return "Renseigne ton mot de passe administrateur." }
        do {
            if !(try await application.verifierMotDePasse(motDePasse)) { return "Mot de passe incorrect." }
        } catch { return "Erreur de vérification : " + Messages.compte(error) }
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do { try await s.adminEffacer(id) } catch {
            return "Erreur pendant la suppression : " + Messages.compte(error) + " — as-tu exécuté le tout dernier script SQL (avec admin_effacer_definitivement) ?"
        }
        await s.adminConsigner("effacer", cible: id, libelle: parId[id]?.email ?? String(id.prefix(8)))
        await charger()
        return nil
    }

    public static let compteEfface = "Compte effacé : ses données ET son compte de connexion ont été supprimés. Il ne peut plus se reconnecter avec ses anciens identifiants. Même si l'appareil de cette personne a encore l'ancienne copie en mémoire, elle ne peut plus la renvoyer au serveur."

    /// Les comptes vers lesquels rattacher les données de celui-ci : les autres, pas archivés, du plus récent au plus ancien.
    public func ciblesRattachement(_ id: String) -> [CompteAdmin] {
        comptes.filter { $0.id != id && $0.statut != "supprime" }.enumerated().sorted { a, b in
            a.element.maj != b.element.maj ? a.element.maj > b.element.maj : a.offset < b.offset
        }.map(\.element)
    }

    /// « Transférer toutes les journées de … vers … ? Action irréversible. »
    public func questionRattacher(_ source: String, vers cible: CompteAdmin) -> String {
        "Transférer toutes les journées de " + (parId[source]?.email ?? "ce compte") + " vers " + cible.nomCourt + " ? Action irréversible."
    }

    /// Rattache les journées d'un compte à un autre (`lancerRattachement`). Rend le message à afficher.
    public func rattacher(_ source: String, vers cible: CompteAdmin, motif: String) async -> String {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let nomSource = parId[source]?.email ?? "ce compte"
        do { try await s.adminRattacher(ancien: source, nouveau: cible.id) } catch { return "Rattachement impossible : " + Messages.compte(error) }
        await s.adminConsigner("rattacher", cible: source, libelle: nomSource + " → " + cible.nomCourt, motif: motif)
        await charger()
        return "Données rattachées à " + cible.nomCourt + "."
    }
}

/// « Serveur et SQL » : chaque SQL est-il en place ? (`verifierServeurAdmin`).
public struct EtatServeurAdmin: Equatable, Sendable {
    public let resultats: [String: String]
    public let ms: Int?
    public let le: Double
    /// La fonction serveur « ia » répond-elle ? `nil` : pas d'IA sur ce compte.
    public let iaServeur: Bool?

    public struct Script: Identifiable, Equatable, Sendable {
        public var id: String { cle }
        public let numero: Int
        public let cle: String
        public let titre: String
        public let sous: String
        public let texte: String
    }

    /// Les SQL, dans l'ordre où ils se passent.
    public static let scripts: [Script] = [
        Script(numero: 1, cle: "supabase", titre: "Comptes et synchro", sous: "Journées, profil, programmes, séances",
               texte: "À exécuter une fois : crée les tables où chaque appareil range et retrouve ses données. Il n'ouvre aucun accès : c'est le script 2 qui donne les droits."),
        Script(numero: 2, cle: "rls", titre: "Sécurité des données", sous: "Chacun ne voit que ses données",
               texte: "Sans lui, personne ne peut lire ni écrire (les tables sont fermées). Avec lui, chaque compte ne lit et ne modifie que ses propres données (l'administrateur voit tout) ; il retire aussi toute règle ouverte à tous restée sur ces tables."),
        Script(numero: 3, cle: "accents", titre: "Table des aliments", sous: "Recherche sans accents, code-barres",
               texte: "À exécuter une fois (aussi si Supabase t'a averti que cette table est publique / non protégée par RLS). Ajoute le code-barres, la recherche sans accents, l'index qui la rend instantanée, et active la protection RLS. Aucune donnée n'est modifiée."),
        Script(numero: 4, cle: "gymbro", titre: "Gymbro et photos", sous: "Nom d'utilisateur, fil, photos de progression",
               texte: "Après « Sécurité des données » : crée la table des noms d'utilisateur, la comparaison Gymbro (qui ne partage que les séances des comptes qui l'ont accepté) et l'espace privé des photos de progression."),
        Script(numero: 5, cle: "pro", titre: "Askēsis Pro", sous: "Abonnements, essais d'IA, fondateurs",
               texte: "Crée la table des abonnements (que l'appli lit pour savoir qui est Pro), le compteur des essais d'IA, et fait de tous les comptes existants des membres fondateurs (Pro à vie)."),
        Script(numero: 6, cle: "appstore", titre: "App iOS et App Store", sous: "Supprimer son compte, signaler, bloquer",
               texte: "Permet à chacun de supprimer son compte depuis l'appli, de signaler ou bloquer un gymbro, et prépare les abonnements payés via Apple. Ne modifie aucune donnée existante."),
        Script(numero: 7, cle: "direct", titre: "Séances en direct et à deux", sous: "Direct, duo, encouragements",
               texte: "Après « Gymbro et photos » : la séance en cours devient visible des gymbros (s'ils partagent leurs séances), on peut s'inviter à s'entraîner ensemble et s'envoyer des 💪."),
        Script(numero: 8, cle: "admin", titre: "Administration", sous: "Journal, signalements, erreurs, appareils, tableau de bord, message à tous",
               texte: "Le journal de tes actions, le détail des signalements, les erreurs envoyées par les appareils, la version et la synchro de chaque appareil, le tableau de bord et le message à tous. Ne modifie aucune donnée existante."),
        Script(numero: 9, cle: "saison", titre: "Saison et défis", sous: "Classement de la saison entre gymbros, défis sur un exercice",
               texte: "Après « Gymbro et photos » : chacun publie l'XP de sa saison et son cadre pour le classement de la saison entre gymbros, et l'on peut se lancer des défis sur un exercice. Ne modifie aucune donnée existante."),
        Script(numero: 10, cle: "withings", titre: "Balance Withings", sous: "Jetons de la balance gardés sur le serveur, jamais dans l'appli",
               texte: "Après « Askēsis Pro » : la table des jetons Withings, fermée à l'appli (même à l'administrateur), et la reprise des jetons que les anciennes versions gardaient dans le profil."),
    ]

    /// L'état d'un SQL : sa sorte et son mot (`LIBELLES_ETAT_SQL`).
    public func etat(_ cle: String) -> (sorte: EtatAdmin, texte: String) {
        switch resultats[cle] {
        case "ok": return (.ok, "OK")
        case "ko": return (.ko, "Manquant")
        case "ouvert": return (.ko, "Accès ouvert à tous")
        case "attention": return (.attention, "À compléter")
        default: return (.neutre, "?")
        }
    }

    /// Le bilan : injoignable (tout est inconnu), ou le nombre de points à régler.
    public var bilan: (injoignable: Bool, points: Int) {
        let v = Array(resultats.values)
        let manquants = v.filter { $0 == "ko" || $0 == "ouvert" }.count
        let aCompleter = v.filter { $0 == "attention" }.count
        return (!v.isEmpty && v.allSatisfy { $0 == "inconnu" }, manquants + aCompleter)
    }

    /// Le titre du bilan.
    public var titre: String {
        let b = bilan
        return b.injoignable ? "Serveur injoignable" : b.points > 0 ? Admin.accord(b.points, "point à régler", "points à régler") : "Tout est en place"
    }

    public func sous(maintenant: Double) -> String {
        bilan.injoignable ? "Hors ligne ? Relance le bilan une fois connecté." : "Vérifié " + Admin.depuis(le, maintenant: maintenant) + (ms.map { " · Supabase répond en \($0) ms" } ?? "")
    }
}
