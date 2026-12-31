import Foundation

/// Les appels du serveur pour le direct et les séances à deux (les fonctions `gymbro_direct`, `direct_*`, `duo_*`, `gymbro_encourager`).
extension ServeurSupabase {
    /// Les séances en cours de mes gymbros et mes invitations à deux (`gymbro_direct`).
    public func gymbroDirect(maintenant: Double) async throws -> (direct: [DirectAmi], duos: [DuoGymbro]) {
        let r = try await appeler("gymbro_direct", [:])
        guard r.objet != nil else { throw ErreurServeur.illisible("gymbro_direct") }
        return ((r["direct"]?.liste ?? []).compactMap { Direct.nettoyer($0, maintenant: maintenant) }, (r["duos"]?.liste ?? []).compactMap(Direct.nettoyerDuo))
    }

    /// Publie l'état de ma séance ; rend les encouragements reçus depuis (`direct_publier`).
    public func directPublier(_ donnees: JSONValeur, duo: String?) async throws -> [(pseudo: String, creeLe: String)] {
        let r = try await appeler("direct_publier", ["p_donnees": donnees, "p_duo": duo.map { .texte($0) } ?? .nul])
        return (r.liste ?? []).compactMap { x in
            guard let p = x["pseudo"]?.texte, !p.isEmpty, let c = x["cree_le"]?.texte else { return nil }
            return (p, c)
        }
    }

    /// Ma séance n'est plus visible (`direct_terminer`).
    public func directTerminer() async throws { _ = try await appeler("direct_terminer", [:]) }

    /// Envoie un 💪 à un gymbro en séance (`gymbro_encourager`).
    public func gymbroEncourager(_ pseudo: String) async throws { _ = try await appeler("gymbro_encourager", ["p_pseudo": .texte(pseudo)]) }

    /// Invite un gymbro à ma séance ; rend l'identifiant du duo (`duo_inviter`).
    public func duoInviter(_ pseudo: String, programme: JSONValeur) async throws -> String {
        let r = try await appeler("duo_inviter", ["p_pseudo": .texte(pseudo), "p_programme": programme])
        guard let id = r.texte, !id.isEmpty else { throw ErreurServeur.illisible("duo_inviter") }
        return id
    }

    /// Répond à une invitation ; accepter rend les exercices à jour (`duo_repondre`).
    public func duoRepondre(_ id: String, accepter: Bool) async throws -> ProgrammeDuo? {
        Direct.nettoyerProgramme(try await appeler("duo_repondre", ["p_id": .texte(id), "p_accepter": .bool(accepter)]))
    }

    /// Quitte (ou annule) une séance à deux (`duo_quitter`).
    public func duoQuitter(_ id: String) async throws { _ = try await appeler("duo_quitter", ["p_id": .texte(id)]) }
}
