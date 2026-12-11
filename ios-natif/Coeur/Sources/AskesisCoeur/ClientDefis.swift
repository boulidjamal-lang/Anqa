import Foundation

/// Les appels du serveur pour les défis entre gymbros (les fonctions `defi_*` et `mes_defis` du SQL « Saison et défis »).
extension ServeurSupabase {
    /// Mes défis, en cours ou finis depuis 45 jours au plus (`mes_defis`).
    public func mesDefis() async throws -> [DefiGymbro] {
        (try await appeler("mes_defis", [:]).liste ?? []).compactMap(Defis.nettoyer)
    }

    /// Lance un défi à mes gymbros (`defi_creer`) ; `debut` est le jour d'aujourd'hui.
    public func defiCreer(exerciceId: String, exerciceNom: String, critere: CritereDefi, jours: Int, debut: String, pseudos: [String]) async throws {
        _ = try await appeler("defi_creer", ["p_exercice_id": .texte(exerciceId), "p_exercice_nom": .texte(String(exerciceNom.prefix(80))),
                                              "p_critere": .texte(critere.rawValue), "p_jours": .nombre(Double(jours)), "p_debut": .texte(debut),
                                              "p_pseudos": .liste(pseudos.map { .texte($0) })])
    }

    /// Relève un défi, ou le refuse (`defi_repondre`).
    public func defiRepondre(_ id: String, accepter: Bool) async throws {
        _ = try await appeler("defi_repondre", ["p_defi": .texte(id), "p_accepte": .bool(accepter)])
    }

    /// Quitte un défi : mon score disparaît du classement (`defi_quitter`).
    public func defiQuitter(_ id: String) async throws {
        _ = try await appeler("defi_quitter", ["p_defi": .texte(id)])
    }

    /// Publie mon score (`defi_score`).
    public func defiScore(_ id: String, score: Double) async throws {
        _ = try await appeler("defi_score", ["p_defi": .texte(id), "p_score": .nombre(score)])
    }
}
