import Foundation

/// L'en-tête d'accueil de l'écran Repas (`majSalut`) : « Jeudi 22 octobre », « Bonjour Jambou » le jour, « Bonsoir » de 18 h à 4 h.
public enum Salut {
    private static let jours = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"]
    private static let mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

    private static func calendrier(_ fuseau: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        return c
    }

    /// « Jeudi 22 octobre » : majuscule au début seulement.
    public static func date(_ d: Date, fuseau: TimeZone = .current) -> String {
        let c = calendrier(fuseau).dateComponents([.weekday, .day, .month], from: d)
        return "\(jours[(c.weekday ?? 1) - 1]) \(c.day ?? 1) \(mois[(c.month ?? 1) - 1])"
    }

    /// « Bonjour Jambou » ; sans nom d'utilisateur (pas encore chargé ou pas encore choisi), « Bonjour » tout court. Jamais le
    /// début de l'adresse email.
    public static func bonjour(_ d: Date, pseudo: String?, fuseau: TimeZone = .current) -> String {
        let h = calendrier(fuseau).component(.hour, from: d)
        let mot = h >= 18 || h < 4 ? "Bonsoir" : "Bonjour"
        guard let p = pseudo, let premier = p.first else { return mot }
        return mot + " " + String(premier).uppercased() + p.dropFirst()
    }
}
