import Foundation

/// Un gymbro a pris la tête d'un défi en cours : de quoi prévenir (`signalerDepassement`).
public struct DefiDepasse: Equatable, Sendable {
    public let exercice: String
    public let devant: String
}

extension Application {
    /// Mon score dans un défi, d'après mes séances (la séance en cours comprise).
    public func scoreDefi(_ d: DefiGymbro) -> Double {
        Defis.score(d, seances: depot?.coffre.seances ?? [], seanceEnCours: depot?.coffre.seanceEnCours, aujourdHui: aujourdHui())
    }

    /// Le classement d'un défi, moi compris.
    public func classementDefi(_ d: DefiGymbro) -> [LigneDefi] {
        Defis.classement(d, monPseudo: pseudo, monScore: scoreDefi(d))
    }

    /// Lit mes défis, publie mon score, puis regarde si je suis dépassé ou vainqueur (`chargerDefis`). Au plus toutes les deux minutes
    /// sauf si `force`. Sans réseau, ou sans le SQL des défis, rien ne change.
    public func chargerDefis(force: Bool = false) async {
        guard etat == .connectee, !defisIndisponibles else { return }
        let t = horloge()
        if !force && t - defisChargesA < 120 { return }
        defisChargesA = t
        do {
            let serveur = try await compte.serveur()
            defis = try await serveur.mesDefis()
            await publierScoresDefis(serveur)
            verifierDefis()
        } catch { if Messages.sqlManquant(error) { defisIndisponibles = true } }
    }

    /// Publie mon score dans chaque défi relevé, jusqu'à deux jours après sa fin (`publierScoresDefis`).
    func publierScoresDefis(_ serveur: ServeurSupabase) async {
        let auj = aujourdHui()
        for i in defis.indices {
            let d = defis[i]
            guard d.moiAccepte, !MathJS.avant(Jours.decaler(d.fin, 2), auj), !MathJS.avant(auj, d.debut) else { continue }
            let v = scoreDefi(d)
            let moi = d.membres.firstIndex { $0.pseudo.lowercased() == (pseudo ?? "").lowercased() }
            if let moi, abs(d.membres[moi].score - v) < 0.05 { continue }
            do {
                try await serveur.defiScore(d.id, score: v)
                if let moi, defis.indices.contains(i), defis[i].id == d.id { defis[i].membres[moi].score = v }
            } catch { /* réessayé au prochain chargement */ }
        }
    }

    /// Après un geste de séance : mon score, puis le classement (`apresSeanceDefis`). Attend un instant pour ne pas publier à chaque touche.
    public func apresSeanceDefis(delai: Double = 1.5) {
        let auj = aujourdHui()
        guard etat == .connectee, defis.contains(where: { $0.moiAccepte && !MathJS.avant($0.fin, auj) }) else { return }
        tacheScoresDefis?.cancel()
        tacheScoresDefis = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delai * 1_000_000_000))
            guard !Task.isCancelled, let self, let serveur = try? await self.compte.serveur() else { return }
            await self.publierScoresDefis(serveur)
            self.verifierDefis()
        }
    }

    /// Le rang vu la dernière fois : dépassé, on prévient ; un défi fini à la première place devient un badge (`verifierDefis`).
    func verifierDefis() {
        guard let depot else { return }
        let avant = depot.coffre.defisGagnes.compactMap(DefiGagne.init(json:))
        let v = Defis.verifier(defis, rangsVus: depot.coffre.rangsDefis, gagnes: avant, aujourdHui: aujourdHui(), classement: classementDefi)
        depot.garderDefis(gagnes: v.gagnes.map(\.json), rangs: v.rangs)
        if let g = v.victoire { defiGagne = g; version += 1 }
        if let d = v.depasse { defiDepasse = DefiDepasse(exercice: d.defi.exerciceNom, devant: d.devant) }
    }

    /// Lance un défi à mes gymbros (`lancerDefi`) ; rend ce qu'il faut dire à la personne si ça n'a pas marché.
    public func lancerDefi(exercice: Exercice, critere: CritereDefi, jours: Int, pseudos: [String]) async -> String? {
        do {
            let serveur = try await compte.serveur()
            try await serveur.defiCreer(exerciceId: exercice.id, exerciceNom: exercice.nom, critere: critere, jours: jours, debut: aujourdHui(), pseudos: pseudos)
        } catch {
            let m = ((error as? ErreurServeur).flatMap { e -> String? in if case .refus(_, _, let m) = e { return m } else { return nil } }) ?? ""
            return Messages.sqlManquant(error) ? Defis.messageSqlAbsent : m.range(of: "trop de défis") != nil ? Defis.messageTropDeDefis : Defis.messageEchec
        }
        await chargerDefis(force: true)
        return nil
    }

    /// Relève ou refuse une invitation (`repondreDefi`).
    public func repondreDefi(_ id: String, accepter: Bool) async -> String? {
        do { try await compte.serveur().defiRepondre(id, accepter: accepter) } catch { return Defis.messageSansReponse }
        await chargerDefis(force: true)
        return nil
    }

    /// Quitte un défi (`quitterDefi`) ; la confirmation est demandée avant par l'écran.
    public func quitterDefi(_ id: String) async -> String? {
        do { try await compte.serveur().defiQuitter(id) } catch { return Defis.messageSansReponse }
        defis.removeAll { $0.id == id }
        return nil
    }
}
