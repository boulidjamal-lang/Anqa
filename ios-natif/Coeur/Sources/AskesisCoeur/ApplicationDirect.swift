import Foundation

/// Ce qu'on dit à la personne en haut de l'écran : « @lea t'encourage », « record battu »…
public struct AnnonceDirect: Equatable, Sendable, Identifiable {
    public let id = UUID()
    /// Le dessin du bandeau (un symbole d'Apple).
    public var symbole = "hands.clap.fill"
    public let titre: String
    public let sous: String
}

/// Ce que donne la réponse à une invitation à s'entraîner à deux.
public enum SuiteInvitation: Equatable, Sendable {
    /// Refusée (ou rien à faire).
    case refusee
    /// Acceptée : les exercices à suivre, et le duo.
    case acceptee(ProgrammeDuo, DuoGymbro)
    /// Le serveur n'a pas répondu : l'invitation reste proposée.
    case erreur(String)
}

extension Application {
    private var maintenantMs: Double { horloge() * 1000 }

    // MARK: Ce que je partage

    /// Mes gymbros voient ma séance en cours : j'ai un nom, je partage mes séances, et je n'ai pas coupé « Montrer ma séance en cours ».
    public var directPartage: Bool { pseudo != nil && partageSeances && depot?.coffre.profil["partageDirect"] != .bool(false) }

    public var partageDirect: Bool { depot?.coffre.profil["partageDirect"] != .bool(false) }

    /// « Montrer ma séance en cours » (`basculerPartageDirect`) ; une séance déjà commencée est publiée, ou retirée.
    public func changerPartageDirect(_ actif: Bool) {
        depot?.modifierProfil { $0["partageDirect"] = .bool(actif) }
        version += 1
        if entrainement?.seance != nil { Task { await publierDirect(battement: false) } }
    }

    private func directPeutPublier(_ s: SeanceEnCours) -> Bool {
        etat == .connectee && directActif && (directPartage || DuoEnCours(json: s.champs["duo"])?.statut == .acceptee)
    }

    // MARK: Publier ma séance

    /// À chaque sauvegarde de la séance (série cochée, repos, exercice ajouté…) : elle part un instant plus tard (`majDirectSession`).
    func majDirectSession() {
        guard entrainement?.seance != nil else { return }
        tacheEnvoiDirect?.cancel()
        tacheEnvoiDirect = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            await self?.publierDirect(battement: false)
        }
    }

    private func instantane(_ s: SeanceEnCours, repos: [String: Double], reposCible: (Int) -> Double) -> JSONValeur {
        Direct.instantane(s, repos: repos, reposCible: reposCible, carnet: entrainement?.carnet ?? Carnet(coffre: depot?.coffre ?? Coffre()))
    }

    /// Publie ma séance (`publierDirect`) ; `battement` : la minute est passée, on la republie même si rien n'a changé.
    public func publierDirect(battement: Bool) async {
        guard let e = entrainement, let s = e.seance else { return }
        guard directPeutPublier(s) else {
            // Partage coupé en pleine séance : ce qui était visible disparaît.
            if directPublie, etat == .connectee {
                directPublie = false
                directEnvoye = ""
                try? await compte.serveur().directTerminer()
            }
            return
        }
        let inst = instantane(s, repos: e.repos, reposCible: e.reposCible)
        let texte = inst.json
        if texte == directEnvoye && !(battement && maintenantMs - directBattement > 55_000) { return }
        do {
            let duo = DuoEnCours(json: s.champs["duo"])
            let recus = try await compte.serveur().directPublier(inst, duo: duo?.actif == true ? duo?.id : nil)
            directEnvoye = texte
            directBattement = maintenantMs
            directPublie = true
            annoncerEncouragements(recus)
        } catch {
            // Hors ligne : le battement suivant (toutes les minutes) réessaiera.
            if Messages.sqlManquant(error) { directActif = false }
        }
    }

    /// Fin de séance. Terminée : le dernier état reste visible du partenaire de duo (« a terminé ») ; abandonnée ou remplacée :
    /// tout disparaît. Le second à finir (ou celui qui abandonne) clôt le duo (`finDirect`).
    func finDirect(seance s: SeanceEnCours, repos: [String: Double], terminee: Bool, reposCible: (Int) -> Double) {
        tacheEnvoiDirect?.cancel()
        guard etat == .connectee, directActif else { return }
        let duo = DuoEnCours(json: s.champs["duo"]).flatMap { $0.actif ? $0 : nil }
        let partenaire = duo.flatMap { d in directAmis.first { $0.pseudo.lowercased() == d.pseudo.lowercased() } }
        var final = instantane(s, repos: repos, reposCible: reposCible)
        if case .objet(var o) = final { o["fini"] = .nombre(maintenantMs); final = .objet(o) }
        let publier = terminee && directPeutPublier(s), etaitPublie = directPublie
        directPublie = false
        directEnvoye = ""
        recordsDuoVus = nil
        Task { [compte] in
            guard let serveur = try? await compte.serveur() else { return }
            if publier { _ = try? await serveur.directPublier(final, duo: duo?.id) }
            else if etaitPublie || duo != nil { try? await serveur.directTerminer() }
            if let d = duo, !terminee || d.statut != .acceptee || partenaire == nil || partenaire?.fini == true { try? await serveur.duoQuitter(d.id) }
        }
    }

    private func annoncerEncouragements(_ liste: [(pseudo: String, creeLe: String)]) {
        guard !liste.isEmpty, entrainement?.seance != nil else { return }
        let nouveaux = liste.filter { !encouragementsVus.contains($0.pseudo + "|" + $0.creeLe) }
        guard !nouveaux.isEmpty else { return }
        encouragementsVus = Array((encouragementsVus + nouveaux.map { $0.pseudo + "|" + $0.creeLe }).suffix(40))
        var noms: [String] = []
        for n in nouveaux where !noms.contains("@" + n.pseudo) { noms.append("@" + n.pseudo) }
        let qui = noms.count > 2 ? noms.prefix(2).joined(separator: ", ") + " et \(noms.count - 2) autre" + (noms.count > 3 ? "s" : "") : noms.joined(separator: " et ")
        annonceDirect = AnnonceDirect(titre: qui + (noms.count > 1 ? " t’encouragent" : " t’encourage"), sous: "Continue comme ça !")
    }

    // MARK: Lire les séances de mes gymbros

    /// Lit les séances en cours de mes gymbros et mes invitations (`chargerDirect`).
    public func chargerDirect(force: Bool = false) async {
        guard etat == .connectee, !directChargement else { return }
        guard gymbroAmis > 0 else {
            if !directAmis.isEmpty || !duos.isEmpty { directAmis = []; duos = [] }
            return
        }
        let t = maintenantMs
        if t < directIndispoJusqua || (!force && t - directDernier < 4000) { return }
        directChargement = true
        directDernier = t
        defer { directChargement = false }
        do {
            let r = try await compte.serveur().gymbroDirect(maintenant: t)
            let decouvert = !directActif
            directActif = true
            directAmis = r.direct
            duos = r.duos
            // Le SQL vient d'être mis en place alors que la séance a déjà commencé : elle part maintenant.
            if decouvert, entrainement?.seance != nil { await publierDirect(battement: false) }
        } catch {
            if Messages.sqlManquant(error) { directActif = false; directAmis = []; duos = []; directIndispoJusqua = t + 600_000 }
            return
        }
        suivreDuo()
    }

    /// Chaque seconde : rien. Toutes les 5 s en séance à deux ou fenêtre Gymbro ouverte, toutes les 15 s sinon ; ma séance est
    /// republiée chaque minute (`demarrerBoucleDirect`). À lancer tant que l'app est au premier plan.
    public func boucleDirect() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, etat == .connectee else { continue }
            directTour += 1
            let s = entrainement?.seance
            let duoActif = DuoEnCours(json: s?.champs["duo"])?.actif == true
            if duoActif || directRapide || directTour % 3 == 0 { await chargerDirect(force: true) }
            if s != nil && maintenantMs - directBattement > 60_000 { await publierDirect(battement: true) }
            // Le bouton 💪 se réactive au bout d'une minute.
            for (p, t) in encouragesLe where maintenantMs - t > 60_000 { encouragesLe[p] = nil }
        }
    }

    public func directDe(_ pseudo: String) -> DirectAmi? { directAmis.first { $0.pseudo.lowercased() == pseudo.lowercased() } }
    public func directVisibleDe(_ pseudo: String) -> DirectAmi? { directDe(pseudo).flatMap { $0.fini ? nil : $0 } }
    public var directVisibles: [DirectAmi] { directAmis.filter { !$0.fini } }

    /// Un 💪 à un gymbro en séance (`encouragerGymbro`) ; le bouton se grise une minute.
    public func encourager(_ pseudo: String) async {
        guard etat == .connectee else { return }
        let cle = pseudo.lowercased()
        encouragesLe[cle] = maintenantMs
        do { try await compte.serveur().gymbroEncourager(pseudo) } catch {
            encouragesLe[cle] = nil
            let m: String = { if case .refus(_, _, let m)? = error as? ErreurServeur { return m }; return "" }()
            annonceDirect = m.contains("pas_en_seance")
                ? AnnonceDirect(symbole: "flag.checkered", titre: "@\(pseudo) vient de finir sa séance", sous: "Ton encouragement n'est pas parti.")
                : AnnonceDirect(symbole: "wifi.slash", titre: "Encouragement pas envoyé", sous: Messages.sqlManquant(error) ? Direct.messageSqlAbsent : "Vérifie ta connexion, puis réessaie.")
        }
    }

    public func encourage(_ pseudo: String) -> Bool { maintenantMs - (encouragesLe[pseudo.lowercased()] ?? 0) < 60_000 }

    // MARK: Séance à deux

    static func messageDuo(_ erreur: Error) -> String {
        let m: String = { if case .refus(_, _, let m)? = erreur as? ErreurServeur { return m }; return "" }()
        if Messages.sqlManquant(erreur) { return Direct.messageSqlAbsent }
        if m.contains("pas_gymbro") || m.contains("pseudo_inconnu") { return "Vous n'êtes plus gymbros." }
        if m.contains("trop_d_invitations") { return "Trop d'invitations envoyées aujourd'hui. Réessaie demain." }
        if m.contains("invitation_expiree") || m.contains("invitation_inconnue") { return "Cette invitation n'est plus valable : la séance est sans doute finie." }
        return "Impossible pour l'instant. Vérifie ta connexion et réessaie."
    }

    /// Le duo de ma séance en cours.
    public var duoEnCours: DuoEnCours? { entrainement?.duo }

    /// Le duo accepté : il me voit, je le vois (`duoAccepte`).
    public var duoAccepte: DuoEnCours? { duoEnCours.flatMap { $0.statut == .acceptee ? $0 : nil } }

    /// Invite un gymbro à ma séance (`inviterDuo`). Rend ce qu'il faut dire si ça n'a pas marché.
    public func inviterDuo(_ pseudo: String) async -> String? {
        guard let e = entrainement, let s = e.seance else { return nil }
        do {
            let id = try await compte.serveur().duoInviter(pseudo, programme: Direct.programmeDuo(s, carnet: e.carnet))
            e.definirDuo(DuoEnCours(id: id, pseudo: pseudo, hote: true, statut: .attente))
            recordsDuoVus = nil
            version += 1
            Task { await chargerDirect(force: true) }
            return nil
        } catch { return Application.messageDuo(error) }
    }

    private func quitterDuoServeur(_ d: DuoEnCours) {
        Task { [compte] in try? await compte.serveur().duoQuitter(d.id) }
    }

    /// Annule l'invitation envoyée (`annulerDuo`).
    public func annulerDuo() {
        guard let d = duoEnCours else { return }
        quitterDuoServeur(d)
        entrainement?.definirDuo(nil)
        version += 1
    }

    /// Oublie le duo (refusé, parti) : la séance continue seule (`oublierDuo`).
    public func oublierDuo() {
        guard duoEnCours != nil else { return }
        entrainement?.definirDuo(nil)
        recordsDuoVus = nil
        version += 1
    }

    /// Quitte la séance à deux : je continue seul (`menuDuo`).
    public func quitterDuo() {
        guard let d = duoEnCours else { return }
        quitterDuoServeur(d)
        oublierDuo()
    }

    /// Après chaque lecture : invitation acceptée ou refusée, partenaire parti, ses records (`suivreDuo`).
    func suivreDuo() {
        guard directActif, let e = entrainement, var d = e.duo else { return }
        let serveur = duos.first { $0.id == d.id }
        func rang(_ s: StatutDuo) -> Int { s == .attente ? 0 : s == .acceptee ? 1 : 2 }
        // L'état n'avance que dans un sens (une lecture partie avant l'acceptation ne fait pas revenir le duo « en attente »).
        if let serveur, rang(serveur.statut) > rang(d.statut) {
            if serveur.statut == .acceptee && d.statut == .attente {
                annonceDirect = AnnonceDirect(symbole: "person.2.fill", titre: "@\(d.pseudo) te rejoint", sous: "Vous voyez vos séries en direct")
            }
            d.statut = serveur.statut
            recordsDuoVus = nil
            e.definirDuo(d)
            // Ses records d'avant ne sont pas annoncés, seulement ceux qui suivent.
            if d.statut == .acceptee { annoncerRecordsDuo(d) }
            version += 1
            return
        }
        if d.statut == .acceptee { annoncerRecordsDuo(d) }
    }

    private func annoncerRecordsDuo(_ d: DuoEnCours) {
        guard let p = directDe(d.pseudo) else { return }
        var cles: [String] = []
        for (i, e) in p.ex.enumerated() { for (j, x) in e.s.enumerated() { if let x, x.record { cles.append("\(i)_\(j)_\(JSONValeur.chaineJS(x.poids))_\(x.reps)") } } }
        // Premier passage : ses records d'avant ne sont pas annoncés.
        guard let vus = recordsDuoVus else { recordsDuoVus = Set(cles); return }
        for k in cles where !vus.contains(k) {
            recordsDuoVus?.insert(k)
            let part = k.split(separator: "_").compactMap { Int($0) }
            guard part.count >= 2, p.ex.indices.contains(part[0]), p.ex[part[0]].s.indices.contains(part[1]), let x = p.ex[part[0]].s[part[1]] else { continue }
            let exo = entrainement?.carnet.trouver(.texte(p.ex[part[0]].id))
            annonceDirect = AnnonceDirect(symbole: "trophy.fill", titre: "@\(d.pseudo) : record battu", sous: (exo?.nom ?? p.ex[part[0]].nom) + " · " + Direct.texteSerie(SerieDirecte(poids: x.poids, reps: x.reps, record: false), exo: exo))
        }
    }

    /// Ce qu'il fait et que je n'ai pas dans ma séance (`exercicesManquantsDuo`).
    public func exercicesManquantsDuo() -> [ExoDirect] {
        guard let e = entrainement, let s = e.seance, let d = duoAccepte, let p = directDe(d.pseudo) else { return [] }
        let miens = Set(s.exercices.compactMap { $0.exerciceId?.texte })
        var vus = Set<String>()
        return p.ex.filter { x in
            guard !x.id.isEmpty, !miens.contains(x.id), e.carnet.trouver(.texte(x.id)) != nil, !vus.contains(x.id) else { return false }
            vus.insert(x.id)
            return true
        }
    }

    public func ajouterExercicesDuo() {
        for x in exercicesManquantsDuo() { entrainement?.ajouterExercice(x.id) }
        version += 1
    }

    // MARK: L'invitation, chez celui qu'on invite

    /// L'invitation à proposer : reçue, en attente, de moins de 90 minutes, pas écartée, pas déjà ma séance (`invitationDuo`).
    public func invitationDuo() -> DuoGymbro? {
        guard directActif, etat == .connectee else { return nil }
        let courant = entrainement?.duo?.id
        return duos.first { !$0.hote && $0.statut == .attente && $0.programme != nil && maintenantMs - $0.creeLe < 90 * 60_000 && !duoIgnores.contains($0.id) && $0.id != courant }
    }

    /// Ses exercices du moment : en séance libre il en a souvent ajouté depuis l'invitation (`exercicesDuoActuels`).
    public func exercicesDuoActuels(_ inv: DuoGymbro, programme: ProgrammeDuo? = nil) -> [ExoDuo] {
        let ex = directVisibleDe(inv.pseudo)?.ex.filter { !$0.id.isEmpty } ?? []
        if !ex.isEmpty { return ex.map { ExoDuo(id: $0.id, nom: $0.nom, n: max(1, $0.n), ss: false) } }
        return (programme ?? inv.programme)?.ex ?? []
    }

    /// Je ne rejoins pas pour l'instant : l'invitation n'est plus proposée.
    public func ecarterInvitation(_ inv: DuoGymbro) { duoIgnores.insert(inv.id); version += 1 }

    /// Répond à l'invitation (`repondreInvitationDuo`). Accepter rend les exercices à suivre.
    public func repondreInvitationDuo(_ inv: DuoGymbro, accepter: Bool) async -> SuiteInvitation {
        guard etat == .connectee else { return .refusee }
        duoIgnores.insert(inv.id)
        do {
            let programme = try await compte.serveur().duoRepondre(inv.id, accepter: accepter)
            guard accepter else { return .refusee }
            return .acceptee(programme ?? inv.programme ?? ProgrammeDuo(nom: "Séance libre", debut: nil, ex: []), inv)
        } catch {
            guard accepter else { return .refusee }
            // « Plus valable » alors qu'on vient d'accepter : la première réponse s'est perdue en route (réseau de la salle) et le serveur
            // avait déjà noté l'acceptation : on le vérifie, et la séance démarre quand même.
            if case .refus(_, _, let m)? = error as? ErreurServeur, m.contains("invitation_expiree") {
                await chargerDirect(force: true)
                if let etat = duos.first(where: { $0.id == inv.id }), !etat.hote, etat.statut == .acceptee, let p = inv.programme { return .acceptee(p, inv) }
            }
            // Échec : l'invitation reste proposée, on peut réessayer.
            duoIgnores.remove(inv.id)
            return .erreur(Application.messageDuo(error))
        }
    }

    /// Rejoint la séance d'un gymbro (`rejoindreDuo`) : mêmes exercices, mes charges. `remplacer` : ma séance en cours est abandonnée ;
    /// sinon je la garde et nous voyons quand même nos séries.
    public func rejoindreDuo(_ inv: DuoGymbro, programme: ProgrammeDuo, remplacer: Bool) {
        guard let e = entrainement else { return }
        let duo = DuoEnCours(id: inv.id, pseudo: inv.pseudo, hote: false, statut: .acceptee)
        recordsDuoVus = nil
        if let s = e.seance {
            if !remplacer {
                if let ancien = DuoEnCours(json: s.champs["duo"]), ancien.id != duo.id { quitterDuoServeur(ancien) }
                e.definirDuo(duo)
                version += 1
                Task { await chargerDirect(force: true) }
                return
            }
            // La séance en cours disparaît chez mes gymbros.
            finDirect(seance: s, repos: e.repos, terminee: false, reposCible: e.reposCible)
        }
        let exs = exercicesDuoActuels(inv, programme: programme)
        e.demarrerDuo(nom: programme.nom, exercices: exs, duo: duo)
        version += 1
        Task { await chargerDirect(force: true) }
    }
}
