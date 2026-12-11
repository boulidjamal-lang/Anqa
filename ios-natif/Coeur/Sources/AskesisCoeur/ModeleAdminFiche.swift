import Foundation
import Observation

/// La page d'un compte (`ouvrirCompteAdmin`) : identité, diagnostic, abonnement, objectif adapté, données. Chaque
/// consultation laisse une trace au journal.
@MainActor
@Observable
public final class ModeleCompteAdmin {
    public let admin: ModeleAdmin
    public let id: String
    public private(set) var details: DetailsCompte?
    /// Ce qu'on dit à la place du diagnostic (chargement, SQL à passer, indisponible).
    public private(set) var diagnostic = "Chargement…"
    /// L'abonnement : « Gratuit », « Membre fondateur »… ; `nil` tant qu'il n'est pas lu.
    public private(set) var libellePro: String?
    public private(set) var proValide = false
    public private(set) var proOffert = false
    public private(set) var proMessage: String?
    public private(set) var ajustements: (semaines: [Admin.SemaineAjustee], note: String)?
    public private(set) var ajustementMessage = "Chargement…"

    public init(admin: ModeleAdmin, id: String) {
        self.admin = admin
        self.id = id
    }

    public var compte: CompteAdmin { admin.parId[id] ?? CompteAdmin(id: id) }
    public var moi: Bool { id == admin.moi }
    var application: Application { admin.application }

    /// Inscrit, Connexion, Journées, Gymbros, Signalé, IA ce mois.
    public var faits: [(titre: String, valeur: String)] {
        let m = admin.maintenantMs, c = compte
        return [("Inscrit", Admin.depuis(c.creeLe, maintenant: m)), ("Connexion", Admin.depuis(c.derniereConnexion, maintenant: m)), ("Journées", "\(c.journees)"),
                ("Gymbros", details?.gymbros ?? "…"), ("Signalé", details?.signale ?? "…"), ("IA ce mois", details?.ia ?? "…")]
    }

    public var puces: [PuceAdmin] { Admin.puces(compte, moi: moi, enSeance: details?.enSeance ?? false, maintenant: admin.maintenantMs) }

    /// Lit tout ce qui s'affiche, et consigne la consultation.
    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { diagnostic = "Diagnostic indisponible pour le moment."; return }
        await s.adminConsigner("consultation", cible: id, libelle: compte.nomCourt)
        async let a: Void = chargerDetails(s)
        async let b: Void = chargerPro(s)
        async let c: Void = chargerAjustements(s)
        _ = await (a, b, c)
    }

    func chargerDetails(_ s: ServeurSupabase) async {
        do {
            let d = try await s.adminDetails(id)
            details = Admin.details(d.estObjetSimple ? d : [:], maintenant: admin.maintenantMs)
            diagnostic = ""
        } catch {
            details = DetailsCompte()
            diagnostic = Messages.sqlManquant(error) ? "Passe le SQL « Administration » (Serveur et SQL) pour voir ses appareils et ses erreurs." : "Diagnostic indisponible pour le moment."
        }
    }

    func chargerPro(_ s: ServeurSupabase) async {
        do {
            let a = try await s.adminAbonnement(id)
            libellePro = Admin.libellePro(a)
            proValide = Admin.proValide(a, maintenantMs: admin.maintenantMs)
            proOffert = a?["formule"]?.texte == "offert"
            proMessage = nil
        } catch {
            libellePro = nil
            if case .refus(_, let code, let message)? = error as? ErreurServeur {
                proMessage = code == "PGRST205" || code == "42P01" ? "Pro pas encore en place : exécute le SQL « Askēsis Pro » (Serveur et SQL)." : "Pro : " + message
            } else { proMessage = "Pro : " + Messages.compte(error) }
        }
    }

    func chargerAjustements(_ s: ServeurSupabase) async {
        do {
            ajustements = Admin.ajustements(try await s.adminProfil(id))
            ajustementMessage = ""
        } catch { ajustementMessage = Messages.compte(error) }
    }

    /// Offre Pro (ou le retire s'il était offert).
    public func basculerPro(offrir: Bool) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do { try await s.adminOffrirPro(id, offert: offrir) } catch { return "Impossible : " + Messages.compte(error) }
        await chargerPro(s)
        return nil
    }

    // MARK: Exporter, importer

    /// Le fichier des données du compte (`exporterDonneesUtilisateurAdmin`) : ses journées et son profil, sans ses
    /// identifiants. Rend le nom du fichier et son contenu, ou l'erreur.
    public func exporter() async -> Result<(nom: String, donnees: Data), MessageAdmin> {
        guard let s = try? await application.serveurAdmin() else { return .failure(MessageAdmin(Admin.horsLigne)) }
        let nom = compte.email ?? String(id.prefix(8))
        await s.adminConsigner("donnees_exportees", cible: id, libelle: nom)
        do {
            async let j = s.adminJournees(id)
            async let p = s.adminProfil(id)
            var jours: [String: JSONValeur] = [:]
            for l in try await j {
                guard let jour = l["jour"]?.chaineJS else { continue }
                var o = l["donnees"]?.objet ?? [:]
                o["maj"] = .nombre(MathJS.nombre(l["maj"], ou: 0))
                jours[jour] = .objet(o)
            }
            let tout: JSONValeur = ["appData": .objet(jours), "userProfile": .objet(Admin.sansIdentifiants(try await p))]
            let brut = Data(tout.json.utf8)
            let joli = (try? JSONSerialization.jsonObject(with: brut)).flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys]) } ?? brut
            return .success((Admin.nomExport(nom, jour: application.aujourdHui()), joli))
        } catch { return .failure(MessageAdmin("Erreur export : " + Messages.compte(error))) }
    }

    /// Un fichier à importer, lu : le nombre de journées, ou pourquoi il est refusé.
    public struct Import: Sendable {
        public let journees: [(jour: String, donnees: JSONValeur)]
        public let profil: JSONValeur?
    }

    public func lireImport(_ donnees: Data) -> Result<Import, MessageAdmin> {
        if donnees.count > Admin.importMaxOctets {
            return .failure(MessageAdmin("Fichier trop volumineux (" + JSONValeur.nombreFr(Double(donnees.count) / 1024 / 1024) + " Mo, max \(Admin.importMaxOctets / 1024 / 1024) Mo) — ce n'est pas un export Askēsis plausible."))
        }
        guard let j = try? JSONValeur(donnees: donnees), let app = j["appData"], Admin.structureValide(app), let jours = app.objet else {
            return .failure(MessageAdmin("Fichier invalide : ce n'est pas un export Askēsis."))
        }
        if jours.count > Admin.importMaxJours {
            return .failure(MessageAdmin("Fichier invalide : \(jours.count) journées, au-delà de ce qu'un export plausible contient (max \(Admin.importMaxJours))."))
        }
        let profil = j["userProfile"].flatMap { $0.estVraiJS ? $0 : nil }
        return .success(Import(journees: jours.keys.sorted().map { ($0, Admin.assainirJourneeImport(jours[$0]!)) }, profil: profil))
    }

    /// La question posée avant d'importer.
    public func questionImport(_ i: Import) -> String {
        "Importer " + Admin.accord(i.journees.count, "journée") + " dans le compte " + (compte.email ?? String(id.prefix(8))) + " ?\n\n"
            + "Les journées du fichier REMPLACENT celles déjà enregistrées pour ce compte aux mêmes dates. Les autres jours déjà présents ne sont pas touchés. Action irréversible."
    }

    /// Importe les journées (et le profil, fusionné à l'actuel pour ne pas effacer ses identifiants).
    public func importer(_ i: Import) async -> String {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let nom = compte.email ?? String(id.prefix(8))
        let maj = admin.maintenantMs.rounded()
        do {
            try await s.adminEcrireJournees(id, i.journees, maj: maj)
            if let p = i.profil {
                var fusion = try await s.adminProfil(id)?.objet ?? [:]
                for (k, v) in Admin.sansIdentifiants(p) { fusion[k] = v }
                try await s.adminEcrireProfil(id, .objet(fusion), maj: maj)
            }
        } catch { return "Erreur import : " + Messages.compte(error) }
        await s.adminConsigner("donnees_importees", cible: id, libelle: nom, detail: .texte(Admin.accord(i.journees.count, "journée")))
        return Admin.accord(i.journees.count, "journée importée", "journées importées") + " dans le compte " + nom + "."
    }

    // MARK: Les statistiques

    /// Les données du compte rangées comme celles de l'appareil, pour les montrer avec les écrans de Progrès (rien
    /// n'est jamais écrit dans les données de l'administrateur). Consigne la consultation.
    public func coffreStatistiques() async -> Result<Coffre, MessageAdmin> {
        guard let s = try? await application.serveurAdmin() else { return .failure(MessageAdmin(Admin.horsLigne)) }
        await s.adminConsigner("consultation_stats", cible: id, libelle: compte.nom)
        do {
            async let j = s.adminJournees(id)
            async let p = s.adminProfil(id)
            async let m = s.adminMusculation(id)
            var coffre = Coffre()
            for l in try await j {
                guard let jour = l["jour"]?.chaineJS, let d = l["donnees"], d.estObjetSimple else { continue }
                coffre.journees[jour] = d
            }
            if let profil = try await p?.objet { coffre.profil = profil }
            let musculation = try await m
            coffre.seances = musculation.seances.filter { !MathJS.vrai($0["supprime"]) }
            coffre.programmes = musculation.programmes.filter { !MathJS.vrai($0["supprime"]) }
            return .success(coffre)
        } catch { return .failure(MessageAdmin("Erreur : " + Messages.compte(error))) }
    }
}

/// Un message à afficher (une erreur rendue par un geste de l'Administration).
public struct MessageAdmin: Error, Equatable, Sendable {
    public let texte: String
    public init(_ texte: String) { self.texte = texte }
}

/// Le journal des actions (`ouvrirJournalAdmin`) : tout, ou un seul compte.
@MainActor
@Observable
public final class ModeleJournalAdmin {
    public enum Filtre: String, CaseIterable, Identifiable, Sendable {
        case tout, admin, utilisateur
        public var id: String { rawValue }
        public var nom: String { self == .tout ? "Tout" : self == .admin ? "Mes actions" : "Utilisateurs" }
    }
    public let admin: ModeleAdmin
    public let cible: String?
    public var filtre: Filtre = .tout
    public private(set) var entrees: [EntreeJournal] = []
    public private(set) var message: String? = "Chargement…"

    public init(admin: ModeleAdmin, cible: String?) {
        self.admin = admin
        self.cible = cible
    }

    public var titre: String {
        guard let cible else { return "Journal des actions" }
        return "Journal — " + (admin.parId[cible]?.email ?? "ce compte")
    }

    public var affichees: [EntreeJournal] { entrees.filter { filtre == .tout || $0.origine == filtre.rawValue } }

    public var vide: String {
        filtre == .utilisateur ? "Aucune action d’utilisateur enregistrée (le SQL du journal utilisateurs a-t-il été exécuté ?)." : "Aucune action enregistrée pour le moment."
    }

    public func charger() async {
        guard let s = try? await admin.application.serveurAdmin() else { message = Admin.horsLigne; return }
        do {
            let r = try await s.adminJournal(cible: cible)
            entrees = Admin.journal(admin: r.admin, utilisateurs: r.utilisateurs)
            message = nil
        } catch {
            message = "Journal indisponible : " + Messages.compte(error) + " — le script SQL du journal a-t-il ete execute ?"
        }
    }

    public func date(_ e: EntreeJournal) -> String { Admin.dateJournal(Admin.millisecondes(e.brut["fait_le"])) }
    public func lignes(_ e: EntreeJournal) -> [(String, String)] { Admin.lignesDetail(e, comptes: admin.parId) }
}

/// Les signalements Gymbro (`ouvrirSignalementsAdmin`) : à traiter, ou classés.
@MainActor
@Observable
public final class ModeleSignalementsAdmin {
    public let admin: ModeleAdmin
    public var classes = false
    public private(set) var liste: [SignalementAdmin] = []
    public private(set) var complet = true
    public private(set) var message: String? = "Chargement…"

    public init(admin: ModeleAdmin) { self.admin = admin }

    public func charger() async {
        guard let s = try? await admin.application.serveurAdmin() else { message = Admin.horsLigne; return }
        message = "Chargement…"
        let traites = classes
        do {
            let r = try await s.adminSignalements(traites: traites, comptes: admin.parId)
            guard traites == classes else { return }
            liste = r.liste
            complet = r.complet
            if !traites { admin.noterSignalements(r.liste) }
            message = r.liste.isEmpty ? (traites ? "Aucun signalement classé." : "Rien à traiter.") : nil
        } catch {
            liste = []
            message = Messages.sqlManquant(error) ? "Les signalements arrivent avec le SQL « App iOS et App Store » (Serveur et SQL)." : "Signalements indisponibles : " + Messages.compte(error)
        }
    }

    /// « @lea.muscu » ou « Compte sans nom d’utilisateur ».
    public func titre(_ s: SignalementAdmin) -> String { s.ciblePseudo.map { "@" + $0 } ?? "Compte sans nom d’utilisateur" }
    public func sousTitre(_ s: SignalementAdmin) -> String {
        "Signalé par " + (s.auteurPseudo.map { "@" + $0 } ?? "un compte") + " · " + Admin.depuis(s.creeLe, maintenant: admin.maintenantMs)
    }
    /// Ce que voient ses gymbros.
    public func profil(_ s: SignalementAdmin) -> String {
        if !complet { return "Bio et photo visibles avec le SQL « Administration »." }
        if let b = s.cibleBio { return "« " + b + " »" }
        return "Pas de bio" + (s.cibleAvatar != nil ? ", une photo de profil." : ", pas de photo.")
    }
    public func compteConnu(_ s: SignalementAdmin) -> Bool { admin.parId[s.cible] != nil }
    public func suspendable(_ s: SignalementAdmin) -> Bool { !s.traite && compteConnu(s) && (admin.parId[s.cible]?.statut ?? s.cibleStatut) != "suspendu" }

    /// Classe un signalement (`classerSignalementAdmin`).
    public func classer(_ sig: SignalementAdmin) async -> String? {
        guard let s = try? await admin.application.serveurAdmin() else { return Admin.horsLigne }
        do { try await s.adminClasserSignalement(sig.id) } catch { return "Impossible : " + Messages.compte(error) }
        await s.adminConsigner("signalement_classe", cible: sig.cible, libelle: sig.ciblePseudo.map { "@" + $0 }, motif: sig.motif,
                               detail: ["signale_par": sig.auteurPseudo.map { .texte("@" + $0) } ?? .nul])
        await charger()
        return nil
    }

    /// Le motif proposé pour suspendre depuis un signalement.
    public func motifPropose(_ sig: SignalementAdmin) -> String { "Signalé" + (sig.motif.map { " : " + $0 } ?? "") }

    /// Suspend le compte signalé (`suspendreDepuisSignalement`) ; une fois suspendu, ses signalements en attente sont traités.
    public func suspendre(_ sig: SignalementAdmin, motif: String) async -> String? {
        if let e = await admin.suspendre(sig.cible, motif: motif) { return e }
        if admin.parId[sig.cible]?.statut == "suspendu", let s = try? await admin.application.serveurAdmin() {
            try? await s.adminClasserSignalements(cible: sig.cible)
        }
        await charger()
        return nil
    }
}

/// Les erreurs envoyées par les appareils (`ouvrirErreursAdmin`), regroupées par message.
@MainActor
@Observable
public final class ModeleErreursAdmin {
    public let admin: ModeleAdmin
    public let compte: String?
    public var jours = 7
    public private(set) var lignes: [JSONValeur] = []
    public private(set) var message: String? = "Chargement…"

    public init(admin: ModeleAdmin, compte: String?) {
        self.admin = admin
        self.compte = compte
    }

    public var groupes: [GroupeErreurs] { Admin.groupesErreurs(lignes) }
    public var resume: String { message == nil ? Admin.resumeErreurs(lignes, maintenant: admin.maintenantMs) : "" }
    public var filtreCompte: String? { compte.map { "Erreurs de " + admin.nom($0) } }

    public func charger() async {
        guard let s = try? await admin.application.serveurAdmin() else { message = Admin.horsLigne; return }
        message = "Chargement…"
        let j = jours
        do {
            let l = try await s.adminErreurs(depuis: admin.application.horloge() - Double(j) * 86_400, compte: compte)
            guard j == jours else { return }
            lignes = l
            message = nil
        } catch {
            message = Messages.sqlManquant(error) ? "Les erreurs arrivent avec le SQL « Administration » (Serveur et SQL)." : "Erreurs indisponibles : " + Messages.compte(error)
        }
    }

    public func titre(_ g: GroupeErreurs) -> String { Admin.libelleTypeErreur(g.type) + " : " + g.message }
    public func sousTitre(_ g: GroupeErreurs) -> String { Admin.sousTitreErreurs(g, comptes: admin.parId, maintenant: admin.maintenantMs) }
    public func appareils(_ g: GroupeErreurs) -> [String] { Admin.appareilsErreurs(g) }
    /// « Ancienne version (7 déc.) » si la dernière occurrence vient d'une version plus ancienne que le site.
    public func ancienne(_ g: GroupeErreurs) -> String? {
        guard let v = g.ouvertes[0]["version"].flatMap({ $0.estVraiJS ? $0.chaineJS : nil }), v.utf16.lexicographicallyPrecedes(Admin.versionSite.utf16) else { return nil }
        return "Ancienne version (" + Admin.libelleVersion(v, court: true) + ")"
    }
    /// Les 8 dernières occurrences : qui, où, quand.
    public func occurrences(_ g: GroupeErreurs) -> [(qui: String, ou: String, quand: String)] {
        g.ouvertes.prefix(8).map { e in
            let id = e["utilisateur"]?.chaineJS ?? ""
            let ou = [e["appareil"].flatMap { $0.estVraiJS ? $0.chaineJS : nil }, e["ecran"].map { Admin.libelleEcranErreur($0.texte) }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            return (admin.nom(id), ou, Admin.depuis(e["cree_le"], maintenant: admin.maintenantMs))
        }
    }
    public func detail(_ g: GroupeErreurs) -> String { Admin.detailErreurs(g, comptes: admin.parId) }

    /// Marque réglé (`marquerErreursRegleesAdmin`).
    public func regler(_ g: GroupeErreurs) async -> String? {
        guard let s = try? await admin.application.serveurAdmin() else { return Admin.horsLigne }
        do { try await s.adminReglerErreurs(type: g.type, message: g.message, maintenant: admin.application.horloge()) } catch { return "Impossible : " + Messages.compte(error) }
        await s.adminConsigner("erreurs_reglees", libelle: Admin.libelleTypeErreur(g.type) + " : " + String(g.message.prefix(120)), detail: ["nombre": .nombre(Double(g.ouvertes.count))])
        await charger()
        await admin.recompterErreurs()
        return nil
    }
}
