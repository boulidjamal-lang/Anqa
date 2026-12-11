import Foundation

/// Les appels du serveur pour les gymbros (les fonctions `gymbro_*` du dépôt du site) et pour le profil partagé (`profils` :
/// bio, photo, saison). Un compte ne voit que ses gymbros acceptés : le serveur le garantit, pas l'appli.
extension ServeurSupabase {
    /// Mes liens : demandes reçues, envoyées, gymbros acceptés (`gymbro_mes_liens`).
    public func gymbroLiens() async throws -> [LienGymbro] {
        Gymbro.liens(try await appeler("gymbro_mes_liens", [:]).liste ?? [])
    }

    /// Envoie une demande (ou accepte celle qu'on avait reçue) ; rend `attente`, `acceptee`… (`gymbro_demander`).
    @discardableResult
    public func gymbroDemander(_ pseudo: String) async throws -> String {
        try await appeler("gymbro_demander", ["p_pseudo": .texte(pseudo)]).texte ?? ""
    }

    /// Accepte ou refuse une demande reçue (`gymbro_repondre`).
    public func gymbroRepondre(_ pseudo: String, accepter: Bool) async throws {
        _ = try await appeler("gymbro_repondre", ["p_pseudo": .texte(pseudo), "p_accepter": .bool(accepter)])
    }

    /// Annule une demande envoyée, ou retire un gymbro (`gymbro_retirer`).
    public func gymbroRetirer(_ pseudo: String) async throws {
        _ = try await appeler("gymbro_retirer", ["p_pseudo": .texte(pseudo)])
    }

    public func gymbroBloquer(_ pseudo: String) async throws {
        _ = try await appeler("gymbro_bloquer", ["p_pseudo": .texte(pseudo)])
    }

    public func gymbroSignaler(_ pseudo: String, motif: String) async throws {
        _ = try await appeler("gymbro_signaler", ["p_pseudo": .texte(pseudo), "p_motif": .texte(motif)])
    }

    /// Les séances récentes de mes gymbros et les respects reçus sur les miennes (`gymbro_fil`, `gymbro_respects_recus`).
    public func gymbroFil(jours: Int = 14) async throws -> (fil: [SeanceAmi], respects: [RespectRecu]) {
        async let fil = appeler("gymbro_fil", ["p_jours": .nombre(Double(jours))])
        async let recus = appeler("gymbro_respects_recus", ["p_jours": .nombre(Double(jours))])
        let seances = (try await fil.liste ?? []).compactMap(Gymbro.seanceDuFil)
        // Les respects reçus sont facultatifs : sans eux, le fil s'affiche quand même.
        let respects = ((try? await recus)?.liste ?? []).compactMap { r -> RespectRecu? in
            guard let p = r["pseudo"]?.texte, !p.isEmpty else { return nil }
            return RespectRecu(pseudo: p, quand: Gymbro.millisecondes(iso: r["cree_le"]?.texte))
        }
        return (seances, respects)
    }

    /// Donne ou reprend un respect sur la séance d'un gymbro ; rend le nombre de respects (`gymbro_respect`).
    public func gymbroRespect(_ pseudo: String, seance: String, actif: Bool) async throws -> Int {
        let n = try await appeler("gymbro_respect", ["p_pseudo": .texte(pseudo), "p_seance": .texte(seance), "p_actif": .bool(actif)])
        return Int(MathJS.max(0, n.nombreJS.isNaN ? 0 : n.nombreJS))
    }

    /// Les séances partagées d'un gymbro, 90 jours (`gymbro_seances`).
    public func gymbroSeances(_ pseudo: String) async throws -> [JSONValeur] {
        let lignes = try await appeler("gymbro_seances", ["p_pseudo": .texte(pseudo)]).liste ?? []
        return lignes.compactMap { l in
            guard let d = l["donnees"], Gymbro.estDateIso(d["date"]), d["exercices"]?.liste != nil else { return nil }
            return d
        }
    }

    /// Bio, photo et dates d'inscription de mes gymbros (`gymbro_profils`).
    public func gymbroProfils() async throws -> [ProfilAmi] {
        (try await appeler("gymbro_profils", [:]).liste ?? []).compactMap { r -> ProfilAmi? in
            guard let pseudo = r["pseudo"]?.texte, !pseudo.isEmpty else { return nil }
            let bio = (r["bio"]?.texte).map { String($0.prefix(160)) } ?? ""
            let depuis = Gymbro.millisecondes(iso: r["membre_depuis"]?.texte)
            return ProfilAmi(pseudo: pseudo, bio: bio, avatar: Gymbro.avatarValide(r["avatar"]), membreDepuis: depuis > 0 ? depuis : nil)
        }
    }

    /// La saison de mes gymbros acceptés (`gymbro_saisons`).
    public func gymbroSaisons() async throws -> [SaisonAmie] {
        (try await appeler("gymbro_saisons", [:]).liste ?? []).compactMap { r -> SaisonAmie? in
            guard let pseudo = r["pseudo"]?.texte, let s = r["saison"], s.estObjetSimple, let id = s["id"]?.texte else { return nil }
            let xp = Int(MathJS.max(0, MathJS.min(1e6, MathJS.arrondi(MathJS.nombre(s["xp"], ou: 0)))))
            return SaisonAmie(pseudo: pseudo, saisonId: id, xp: xp, cadre: s["cadre"]?.texte)
        }
    }

    /// Les noms d'utilisateur qui commencent par ces lettres, sans le mien (la recherche d'un gymbro).
    public func chercherPseudos(commencantPar debut: String) async throws -> [String] {
        let motif = debut.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%").replacingOccurrences(of: "_", with: "\\_") + "%"
        let r = try await demander("GET", "/rest/v1/pseudos", [("select", "pseudo,partage_seances"), ("pseudo", "ilike." + motif), ("utilisateur", "neq." + utilisateur), ("order", "pseudo"), ("limit", "12")])
        guard let lignes = (try? JSONValeur(donnees: r.corps))?.liste else { throw ErreurServeur.illisible("pseudos") }
        return lignes.compactMap { $0["pseudo"]?.texte }.filter { !$0.isEmpty }
    }

    // MARK: Mon profil partagé

    /// Ma bio et ma photo (`chargerMonProfil`).
    public func lireMonProfilSocial() async throws -> (bio: String, avatar: String?) {
        let l = try await lignes("profils", colonnes: "bio,avatar", ou: "utilisateur", vaut: utilisateur, limite: 1)
        guard let r = l.first else { return ("", nil) }
        return ((r["bio"]?.texte).map { String($0.prefix(160)) } ?? "", Gymbro.avatarValide(r["avatar"]))
    }

    /// Enregistre ma bio et ma photo ; une photo `nil` l'efface (`enregistrerMonProfil`).
    public func ecrireMonProfilSocial(bio: String, avatar: String?) async throws {
        let ligne: JSONValeur = ["utilisateur": .texte(utilisateur), "bio": bio.isEmpty ? .nul : .texte(bio), "avatar": avatar.map { .texte($0) } ?? .nul]
        _ = try await demander("POST", "/rest/v1/profils", [("on_conflict", "utilisateur")], corps: Data(ligne.json.utf8), plus: ["Prefer": "resolution=merge-duplicates"])
    }

    /// Partage, ou non, mes séances avec mes gymbros (`basculerPartageSeances`).
    public func ecrirePartageSeances(_ actif: Bool) async throws {
        _ = try await demander("PATCH", "/rest/v1/pseudos", [("utilisateur", "eq." + utilisateur)], corps: Data(JSONValeur.objet(["partage_seances": .bool(actif)]).json.utf8))
    }

    /// Publie ma saison pour que mes gymbros me voient dans le classement (`publierMaSaison`).
    public func publierSaison(id: String, xp: Int, palier: Int, cadre: String?) async throws {
        let saison: JSONValeur = ["id": .texte(id), "xp": .nombre(Double(xp)), "palier": .nombre(Double(palier)), "cadre": cadre.map { .texte($0) } ?? .nul]
        let ligne: JSONValeur = ["utilisateur": .texte(utilisateur), "saison": saison]
        _ = try await demander("POST", "/rest/v1/profils", [("on_conflict", "utilisateur")], corps: Data(ligne.json.utf8), plus: ["Prefer": "resolution=merge-duplicates"])
    }
}
