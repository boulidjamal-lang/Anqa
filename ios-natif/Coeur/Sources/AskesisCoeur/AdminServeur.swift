import Foundation

/// Les demandes de l'Administration : les fonctions `admin_*` du serveur (réservées à l'administrateur, le serveur
/// le vérifie) et les tables que les règles d'accès lui ouvrent (toutes les lignes, de tous les comptes). Mêmes
/// demandes que le site.
extension ServeurSupabase {
    // MARK: Les demandes de base

    /// Les lignes d'une lecture.
    func lignesAdmin(_ table: String, _ parametres: [(String, String)], plus: [String: String] = [:]) async throws -> [JSONValeur] {
        let r = try await demander("GET", "/rest/v1/" + table, parametres, plus: plus)
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible(table) }
        return lignes
    }

    /// Toutes les lignes d'une lecture, par pages de 1 000 (le serveur n'en rend pas plus par demande, sans le dire).
    func toutesLesLignes(_ table: String, _ parametres: [(String, String)], plafond: Int = 100_000) async throws -> [JSONValeur] {
        var toutes: [JSONValeur] = []
        var decalage = 0
        while decalage < plafond {
            let page = try await lignesAdmin(table, parametres + [("limit", String(Self.page)), ("offset", String(decalage))])
            toutes += page
            if page.count < Self.page { break }
            decalage += Self.page
        }
        return toutes
    }

    /// Le nombre de lignes d'une lecture (`count: 'exact'`), lu dans l'en-tête « Content-Range » (« 0-0/42 »).
    func compterAdmin(_ table: String, _ filtres: [(String, String)]) async throws -> Int {
        let r = try await demander("GET", "/rest/v1/" + table, [("select", "id")] + filtres + [("limit", "1")], plus: ["Prefer": "count=exact"])
        if let plage = r.entetes["content-range"], let n = plage.split(separator: "/").last.flatMap({ Int($0) }) { return n }
        return ((try? JSONValeur(donnees: r.corps))?.liste ?? []).count
    }

    /// Modifie les lignes qui passent les filtres ; `rendre` : les colonnes des lignes touchées à relire.
    @discardableResult
    func modifierAdmin(_ table: String, _ valeurs: JSONValeur, _ filtres: [(String, String)], rendre: String? = nil) async throws -> [JSONValeur] {
        let parametres = filtres + (rendre.map { [("select", $0)] } ?? [])
        let r = try await demander("PATCH", "/rest/v1/" + table, parametres, corps: Data(valeurs.json.utf8), plus: ["Prefer": rendre == nil ? "return=minimal" : "return=representation"])
        guard rendre != nil else { return [] }
        return (try? JSONValeur(donnees: r.corps))?.liste ?? []
    }

    /// Ajoute une ligne ; `rendre` : ses colonnes à relire (son identifiant).
    @discardableResult
    func insererAdmin(_ table: String, _ ligne: JSONValeur, rendre: String? = nil) async throws -> [JSONValeur] {
        let r = try await demander("POST", "/rest/v1/" + table, rendre.map { [("select", $0)] } ?? [], corps: Data(ligne.json.utf8),
                                   plus: ["Prefer": rendre == nil ? "return=minimal" : "return=representation"])
        guard rendre != nil else { return [] }
        let v = try? JSONValeur(donnees: r.corps)
        return v?.liste ?? (v.map { [$0] } ?? [])
    }

    /// Envoie des lignes : celle qui existe déjà sous la même clé est remplacée.
    func remplacerAdmin(_ table: String, _ lignes: [JSONValeur], conflit: String) async throws {
        if lignes.isEmpty { return }
        _ = try await demander("POST", "/rest/v1/" + table, [("on_conflict", conflit)], corps: Data(JSONValeur.liste(lignes).json.utf8),
                               plus: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }

    /// Efface les lignes qui passent les filtres ; `rendre` : les colonnes des lignes effacées à relire.
    @discardableResult
    func effacerAdmin(_ table: String, _ filtres: [(String, String)], rendre: String? = nil) async throws -> [JSONValeur] {
        let r = try await demander("DELETE", "/rest/v1/" + table, filtres + (rendre.map { [("select", $0)] } ?? []),
                                   plus: ["Prefer": rendre == nil ? "return=minimal" : "return=representation"])
        guard rendre != nil else { return [] }
        return (try? JSONValeur(donnees: r.corps))?.liste ?? []
    }

    /// Une liste de valeurs pour un filtre « in » : entre guillemets celles qui contiennent une virgule, une
    /// parenthèse ou un guillemet (comme le client du site).
    static func listeIn(_ valeurs: [String]) -> String {
        "(" + valeurs.map { v in
            guard v.contains(where: { ",()\"\\".contains($0) }) || v != v.trimmingCharacters(in: .whitespaces) else { return v }
            return "\"" + v.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }.joined(separator: ",") + ")"
    }

    /// Un instant au format du serveur (« 2026-12-08T10:15:00.000Z »).
    static func iso(_ secondes: Double) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date(timeIntervalSince1970: secondes))
    }

    // MARK: L'accès

    /// Le compte est-il administrateur (`est_admin`) ? `nil` : le serveur n'a pas répondu clairement.
    public func estAdmin() async -> Bool? {
        guard let v = try? await appeler("est_admin", [:]) else { return nil }
        return v == .bool(true)
    }

    // MARK: Les comptes

    /// Tous les comptes (`admin_liste_comptes`), avec leur nom d'utilisateur s'il y en a un (facultatif : sans
    /// réponse de `pseudos`, la liste reste, avec les adresses seules).
    public func adminComptes() async throws -> [CompteAdmin] {
        let r = try await demander("POST", "/rest/v1/rpc/admin_liste_comptes", [], corps: Data("{}".utf8))
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("admin_liste_comptes") }
        var comptes = lignes.compactMap(CompteAdmin.init(ligne:))
        if let pseudos = try? await toutesLesLignes("pseudos", [("select", "utilisateur,pseudo")], plafond: 50_000) {
            var parCompte: [String: String] = [:]
            for p in pseudos { if let u = p["utilisateur"]?.chaineJS, let n = p["pseudo"]?.texte { parCompte[u] = n } }
            for i in comptes.indices { if let n = parCompte[comptes[i].id] { comptes[i].pseudo = n } }
        }
        return comptes
    }

    /// Les chiffres du haut (`admin_apercu`).
    public func adminApercu() async throws -> ApercuAdmin {
        let v = try await appeler("admin_apercu", [:])
        let a = v.liste?.first ?? v
        func n(_ c: String) -> Int? { a[c].flatMap { $0.estNul ? nil : Int(MathJS.nombre($0, ou: 0)) } }
        return ApercuAdmin(total: n("total"), actifs: n("actifs"), inactifs: n("inactifs30"), suspendus: n("suspendus"), supprimes: n("supprimes"))
    }

    /// Ce que le serveur dit d'un compte : appareils, erreurs, IA, gymbros, signalements (`admin_compte_details`).
    public func adminDetails(_ utilisateur: String) async throws -> JSONValeur {
        try await appeler("admin_compte_details", ["p_utilisateur": .texte(utilisateur)])
    }

    /// Suspend (« suspendu »), archive (« supprime ») ou réactive (`nil`) un compte (`admin_definir_blocage`).
    public func adminDefinirBlocage(_ utilisateur: String, type: String?) async throws {
        _ = try await appeler("admin_definir_blocage", ["p_utilisateur": .texte(utilisateur), "p_type": type.map { .texte($0) } ?? .nul])
    }

    /// Efface pour de bon un compte : ses données et son compte de connexion (`admin_effacer_definitivement`).
    public func adminEffacer(_ utilisateur: String) async throws {
        _ = try await appeler("admin_effacer_definitivement", ["p_utilisateur": .texte(utilisateur)])
    }

    /// Transfère toutes les journées d'un compte vers un autre (`admin_rattacher_donnees`).
    public func adminRattacher(ancien: String, nouveau: String) async throws {
        _ = try await appeler("admin_rattacher_donnees", ["p_ancien": .texte(ancien), "p_nouveau": .texte(nouveau)])
    }

    /// Consigne une action au journal (`admin_consigner`). N'échoue jamais : l'action a déjà eu lieu.
    public func adminConsigner(_ action: String, cible: String? = nil, libelle: String? = nil, motif: String? = nil, detail: JSONValeur? = nil) async {
        func t(_ s: String?) -> JSONValeur { s.flatMap { $0.isEmpty ? nil : JSONValeur.texte($0) } ?? .nul }
        _ = try? await appeler("admin_consigner", ["p_action": .texte(action), "p_cible_id": t(cible), "p_cible_libelle": t(libelle), "p_motif": t(motif),
                                                   "p_detail": detail.flatMap { $0.estVraiJS ? $0 : nil } ?? .nul])
    }

    // MARK: Le journal

    /// Les actions de l'administration (`admin_journal_lire`, 100 au plus) et celles des utilisateurs (150 au plus,
    /// facultatives) ; `cible` : celles d'un seul compte.
    public func adminJournal(cible: String?) async throws -> (admin: [JSONValeur], utilisateurs: [JSONValeur]) {
        let admin = try await appeler("admin_journal_lire", ["p_cible": cible.map { .texte($0) } ?? .nul, "p_limite": 100]).liste ?? []
        var filtres: [(String, String)] = [("select", "*"), ("order", "fait_le.desc"), ("limit", "150")]
        if let cible { filtres.append(("utilisateur", "eq." + cible)) }
        let utilisateurs = (try? await lignesAdmin("journal_utilisateurs", filtres)) ?? []
        return (admin, utilisateurs)
    }

    // MARK: À surveiller

    /// Le tableau de bord (`admin_tableau_de_bord`).
    public func adminTableau() async throws -> JSONValeur? {
        let v = try await appeler("admin_tableau_de_bord", [:])
        return v.estObjetSimple ? v : nil
    }

    /// Les signalements (`admin_signalements`) ; sans la fonction, la table elle-même (sans bio ni photo).
    public func adminSignalements(traites: Bool, comptes: [String: CompteAdmin]) async throws -> (liste: [SignalementAdmin], complet: Bool) {
        do {
            let v = try await appeler("admin_signalements", ["p_traites": .bool(traites)])
            let liste = (v.liste ?? []).enumerated().map { i, s in SignalementAdmin(id: s["id"].map { $0.chaineJS } ?? "s\(i)", brut: s) }
            return (liste, true)
        } catch {
            guard Messages.sqlManquant(error) else { throw error }
            let lignes = try await lignesAdmin("gymbros_signalements", [("select", "id,auteur,cible,motif,cree_le,traite"), ("traite", "eq." + (traites ? "true" : "false")),
                                                                        ("order", "cree_le.desc"), ("limit", "100")])
            return (Admin.signalementsDeLaTable(lignes, comptes: comptes), false)
        }
    }

    /// Classe un signalement.
    public func adminClasserSignalement(_ id: String) async throws {
        try await modifierAdmin("gymbros_signalements", ["traite": true], [("id", "eq." + id)])
    }

    /// Classe tous les signalements en attente d'un compte (après sa suspension).
    public func adminClasserSignalements(cible: String) async throws {
        try await modifierAdmin("gymbros_signalements", ["traite": true], [("cible", "eq." + cible), ("traite", "eq.false")])
    }

    /// Les erreurs non réglées des 7 derniers jours.
    public func adminCompterErreurs(depuis secondes: Double) async throws -> Int {
        try await compterAdmin("erreurs_appli", [("cree_le", "gte." + Self.iso(secondes)), ("regle_le", "is.null")])
    }

    /// Les erreurs envoyées par les appareils depuis cet instant (500 au plus, les plus récentes d'abord).
    public func adminErreurs(depuis secondes: Double, compte: String?) async throws -> [JSONValeur] {
        var filtres: [(String, String)] = [("select", "*"), ("cree_le", "gte." + Self.iso(secondes)), ("order", "cree_le.desc"), ("limit", "500")]
        if let compte { filtres.append(("utilisateur", "eq." + compte)) }
        return try await lignesAdmin("erreurs_appli", filtres)
    }

    /// Marque réglées toutes les erreurs de cette sorte et de ce message.
    public func adminReglerErreurs(type: String, message: String, maintenant: Double) async throws {
        try await modifierAdmin("erreurs_appli", ["regle_le": .texte(Self.iso(maintenant))], [("type", "eq." + type), ("message", "eq." + message), ("regle_le", "is.null")])
    }

    /// Une sonde « Serveur et SQL » : la table existe-t-elle (« ok », « ko », « inconnu ») ? Une autre erreur que
    /// « n'existe pas » prouve qu'elle est bien là.
    public func sonderTable(_ table: String) async -> String {
        do {
            try await lireUneLigne(table)
            return "ok"
        } catch {
            if case .reseau? = error as? ErreurServeur { return "inconnu" }
            return Messages.sqlManquant(error) ? "ko" : "ok"
        }
    }

    /// Lit au plus une ligne d'une table, toutes colonnes : une sonde qui demandait la colonne `id` prenait pour absentes
    /// les tables qui n'en ont pas (pseudos, abonnements, aliments_base, withings_jetons : « column … id does not exist »).
    func lireUneLigne(_ table: String) async throws {
        _ = try await demander("GET", "/rest/v1/" + table, [("select", "*"), ("limit", "1")])
    }

    /// Une sonde sur une fonction du serveur.
    public func sonderFonction(_ nom: String, _ arguments: JSONValeur = [:]) async -> String {
        do {
            _ = try await appeler(nom, arguments)
            return "ok"
        } catch {
            if case .reseau? = error as? ErreurServeur { return "inconnu" }
            return Messages.sqlManquant(error) ? "ko" : "ok"
        }
    }

    /// Les règles d'accès ouvertes à tous sur les tables de données (`admin_regles_ouvertes`) : « ok », « ouvert »,
    /// « ko » (fonction absente), « inconnu ».
    public func sonderRegles() async -> String {
        do {
            let n = try await appeler("admin_regles_ouvertes", [:])
            return MathJS.nombre(n, ou: 0) > 0 ? "ouvert" : "ok"
        } catch {
            if case .reseau? = error as? ErreurServeur { return "inconnu" }
            return "ko"
        }
    }

    /// La table des jetons Withings doit exister ET rester fermée à l'appli, administrateur compris.
    public func sonderJetonsWithings() async -> String {
        do {
            try await lireUneLigne("withings_jetons")
            return "ouvert"
        } catch {
            if case .reseau? = error as? ErreurServeur { return "inconnu" }
            return Messages.sqlManquant(error) ? "ko" : "ok"
        }
    }

    // MARK: La fiche d'un compte

    /// L'abonnement d'un compte (`abonnements`) ; `nil` : aucun (gratuit).
    public func adminAbonnement(_ utilisateur: String) async throws -> JSONValeur? {
        try await lignesAdmin("abonnements", [("select", "formule,statut,fin"), ("utilisateur", "eq." + utilisateur)]).first
    }

    /// Offre Pro à un compte, ou le lui retire (`admin_offrir_pro`).
    public func adminOffrirPro(_ utilisateur: String, offert: Bool) async throws {
        _ = try await appeler("admin_offrir_pro", ["p_utilisateur": .texte(utilisateur), "p_offert": .bool(offert)])
    }

    /// Le profil d'un compte (ses `donnees`) ; `nil` s'il n'en a pas.
    public func adminProfil(_ utilisateur: String) async throws -> JSONValeur? {
        try await lignesAdmin("profil", [("select", "donnees"), ("utilisateur", "eq." + utilisateur)]).first?["donnees"]
    }

    /// Les journées d'un compte (jour, données, version), dans l'ordre des jours.
    public func adminJournees(_ utilisateur: String) async throws -> [JSONValeur] {
        try await toutesLesLignes("journees", [("select", "jour,donnees,maj"), ("utilisateur", "eq." + utilisateur), ("order", "jour.asc")])
    }

    /// Les séances et les programmes de musculation d'un compte (leurs `donnees`).
    public func adminMusculation(_ utilisateur: String) async throws -> (seances: [JSONValeur], programmes: [JSONValeur]) {
        let s = try await toutesLesLignes("seances_musculation", [("select", "donnees"), ("utilisateur", "eq." + utilisateur), ("order", "id.asc")])
        let p = (try? await toutesLesLignes("programmes_musculation", [("select", "donnees"), ("utilisateur", "eq." + utilisateur), ("order", "id.asc")])) ?? []
        return (s.compactMap { $0["donnees"] }, p.compactMap { $0["donnees"] })
    }

    /// Remplace des journées d'un compte (200 par envoi).
    public func adminEcrireJournees(_ utilisateur: String, _ journees: [(jour: String, donnees: JSONValeur)], maj: Double) async throws {
        let lignes: [JSONValeur] = journees.map { ["utilisateur": .texte(utilisateur), "jour": .texte($0.jour), "donnees": $0.donnees, "maj": .nombre(maj)] }
        var i = 0
        while i < lignes.count {
            try await remplacerAdmin("journees", Array(lignes[i..<min(i + 200, lignes.count)]), conflit: "utilisateur,jour")
            i += 200
        }
    }

    /// Remplace le profil d'un compte.
    public func adminEcrireProfil(_ utilisateur: String, _ donnees: JSONValeur, maj: Double) async throws {
        try await remplacerAdmin("profil", [["utilisateur": .texte(utilisateur), "donnees": donnees, "maj": .nombre(maj)]], conflit: "utilisateur")
    }

    // MARK: Le message à tous

    /// Les messages pas encore retirés, du plus récent au plus ancien.
    public func annonces(limite: Int) async throws -> [JSONValeur] {
        try await lignesAdmin("annonces", [("select", "id,texte,ton,bouton,lien,pour,jusqua"), ("retiree", "eq.false"), ("order", "cree_le.desc"), ("limit", String(limite))])
    }

    /// Publie un message, puis retire les autres (dans cet ordre : un échec ne laisse personne sans message).
    public func publierAnnonce(_ ligne: JSONValeur) async throws {
        let id = try await insererAdmin("annonces", ligne, rendre: "id").first?["id"]
        if let id, !id.estNul { _ = try? await modifierAdmin("annonces", ["retiree": true], [("retiree", "eq.false"), ("id", "neq." + id.chaineJS)]) }
    }

    public func retirerAnnonce(_ id: String) async throws {
        try await modifierAdmin("annonces", ["retiree": true], [("id", "eq." + id)])
    }

    // MARK: L'appareil

    /// Note cet appareil au serveur (`noter_appareil`) : sa sorte, sa version, sa dernière synchro, ce qui attend
    /// d'être envoyé. L'administrateur le voit dans la fiche du compte.
    public func noterAppareil(id: String, plateforme: String, version: String, synchroLe: Double?, enAttente: Int) async throws {
        _ = try await appeler("noter_appareil", ["p_appareil": .texte(id), "p_plateforme": .texte(plateforme), "p_version": .texte(version),
                                                 "p_synchro_le": synchroLe.map { .texte(Self.iso($0)) } ?? .nul, "p_en_attente": .nombre(Double(enAttente))])
    }
}
