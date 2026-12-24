import Foundation

/// Les jours, écrits AAAA-MM-JJ comme dans l'appli web : une journée est un jour du calendrier de l'appareil, pas un
/// instant. Les décalages se font sur le calendrier civil, sans heure : aucun piège d'heure d'été.
public enum Jours {

    /// Le jour d'une date, à l'heure de l'appareil (`todayStr`).
    public static func jour(_ date: Date = Date(), calendrier: Calendar = .current) -> String {
        let c = calendrier.dateComponents([.year, .month, .day], from: date)
        return chaine(annee: c.year ?? 1970, mois: c.month ?? 1, jour: c.day ?? 1)
    }

    public static func chaine(annee: Int, mois: Int, jour: Int) -> String {
        func deux(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return "\(annee)-\(deux(mois))-\(deux(jour))"
    }

    /// Le jour décalé de `delta` jours (`shiftDate`). Un texte qui n'est pas une date est rendu tel quel.
    public static func decaler(_ jour: String, _ delta: Int) -> String {
        guard let n = numero(jour) else { return jour }
        let (a, m, j) = civil(n + delta)
        return chaine(annee: a, mois: m, jour: j)
    }

    /// Le nombre de jours de `a` à `b` (positif si `b` est après).
    public static func ecart(de a: String, a b: String) -> Int? {
        guard let x = numero(a), let y = numero(b) else { return nil }
        return y - x
    }

    /// Le numéro du jour depuis le 1er janvier 1970 (calendrier grégorien), ou `nil` si ce n'est pas un jour.
    public static func numero(_ jour: String) -> Int? {
        guard Assainir.estJour(jour) else { return nil }
        let u = Array(jour.utf8).map { Int($0) - 0x30 }
        let annee = u[0] * 1000 + u[1] * 100 + u[2] * 10 + u[3], mois = u[5] * 10 + u[6], j = u[8] * 10 + u[9]
        guard (1...12).contains(mois), (1...31).contains(j) else { return nil }
        // « days_from_civil » (H. Hinnant).
        let y = mois <= 2 ? annee - 1 : annee
        let ere = (y >= 0 ? y : y - 399) / 400
        let ae = y - ere * 400
        let ja = (153 * (mois + (mois > 2 ? -3 : 9)) + 2) / 5 + j - 1
        let je = ae * 365 + ae / 4 - ae / 100 + ja
        return ere * 146097 + je - 719468
    }

    /// Le jour civil d'un numéro (« civil_from_days »).
    static func civil(_ numero: Int) -> (Int, Int, Int) {
        let z = numero + 719468
        let ere = (z >= 0 ? z : z - 146096) / 146097
        let je = z - ere * 146097
        let ae = (je - je / 1460 + je / 36524 - je / 146096) / 365
        let y = ae + ere * 400
        let ja = je - (365 * ae + ae / 4 - ae / 100)
        let mp = (5 * ja + 2) / 153
        let j = ja - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (m <= 2 ? y + 1 : y, m, j)
    }
}
