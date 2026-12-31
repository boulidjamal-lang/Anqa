import Foundation

/// Les vidéos de démonstration de la bibliothèque d'exercices : des copies de celles de SmartWorkout, gardées dans l'app
/// (`VideosSW/<identifiant>.mp4`, aperçu `<identifiant>.jpg`) — comme dans l'appli web (`videoSmartWorkout`).
///
/// Bêta (testeurs) : ce sont des contenus d'un autre éditeur, repris avec l'autorisation déclarée par le propriétaire de
/// l'appli (AUDIT_2026-11_registre.md, 27/11/2026). Passer `actif` à `false` avant toute sortie publique (App Store) remet
/// la règle de l'audit LEG-01 : ni vidéo ni image de cette origine, la fiche montre le corps et ses consignes.
public enum VideosSW {
    public static let actif = true

    static let table: [String: String] = {
        var t: [String: String] = [:]
        for ligne in VideosSWTable.lignes.split(separator: "\n") {
            let p = ligne.split(separator: "\t", maxSplits: 1)
            if p.count == 2 { t[String(p[0])] = String(p[1]) }
        }
        return t
    }()

    /// L'identifiant de la vidéo d'un exercice de la bibliothèque, ou `nil` : celle de l'exercice lui-même, sinon celle de
    /// l'exercice dans lequel il a été fusionné (`cibleFusion`, dix renvois au plus).
    public static func video(_ id: String, redirections: [String: String] = Bibliotheque.fusions) -> String? {
        guard actif else { return nil }
        if let v = table[id] { return v }
        var cible = id, n = 0
        while let suite = redirections[cible], n < 10 {
            cible = suite
            n += 1
        }
        return table[cible]
    }

    /// L'exercice, puis ceux dans lesquels il a été fusionné, l'un après l'autre : le premier qui a une image est le bon.
    public static func suites(_ id: String, redirections: [String: String] = Bibliotheque.fusions) -> [String] {
        var liste = [id]
        while let suite = redirections[liste[liste.count - 1]], liste.count < 11, !liste.contains(suite) { liste.append(suite) }
        return liste
    }

    /// Tous les identifiants de vidéo connus (les fichiers que l'app doit porter).
    public static var identifiants: Set<String> { Set(table.values) }
}
