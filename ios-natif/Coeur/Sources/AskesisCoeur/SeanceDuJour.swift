import Foundation

/// La carte « Séance du jour » : le programme à faire, d'après les habitudes — comme l'appli web.
extension Calculs {
    /// Les jours de séance sont-ils connus (`seancesPrevuesConnues`) : choisis à la main, ou repérés dans les séances passées ?
    func seancesPrevuesConnues() -> Bool {
        let r = reglageSeancesPrevues()
        if r.mode == "off" { return false }
        if r.mode == "jours" { return !r.jours.isEmpty }
        let h = habitudesSeance()
        return !h.pause && !h.jours.isEmpty
    }

    static let nomsJours = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

    /// « ce soir », « cet après-midi », « ce matin » ; un autre jour : « mercredi soir » (`momentSeance`).
    func momentSeance(_ s: SeancePrevue) -> String {
        let partie = s.heure.map { $0 < 12 ? "matin" : $0 < 17 ? "après-midi" : "soir" } ?? ""
        if s.date == aujourdHui { return partie.isEmpty ? "aujourd'hui" : partie == "matin" ? "ce matin" : partie == "soir" ? "ce soir" : "cet après-midi" }
        let jour = s.date == Jours.decaler(aujourdHui, 1) ? "demain" : (Calculs.jourSemaine(s.date).map { Calculs.nomsJours[$0] } ?? "undefined")
        return partie.isEmpty ? jour : jour + " " + partie
    }

    /// La séance à proposer : un rang dans la liste des programmes, la date de sa dernière séance (ou rien), et le
    /// titre de la carte (« Séance du jour », « Prochaine séance · demain soir »).
    public struct SeanceProposee: Equatable, Sendable {
        public let rang: Int
        public let derniere: String
        public let titre: String
    }

    private func derniereDate(_ rang: Int) -> String {
        guard let d = seances.first(where: { $0["programmeId"] == programmes[rang]["id"] })?["date"], d.estVraiJS else { return "" }
        return d.chaineJS
    }

    /// Le programme du jour (`programmeSuggere`) : celui de la séance prévue aujourd'hui, sinon celui qui suit la
    /// dernière séance dans l'ordre habituel, et à défaut dans l'ordre de la liste.
    public func programmeSuggere() -> (rang: Int, derniere: String)? {
        if programmes.isEmpty { return nil }
        var p: Int?
        if let s = seancePrevueDuJour(aujourdHui), s.aProgramme { p = programmes.firstIndex { $0["id"] == s.programmeId } }
        let hab = habitudesProgrammes()
        let rang = p ?? programmeApres(hab.derniere, hab)
        return (rang, derniereDate(rang))
    }

    /// La carte de la séance à faire (`seanceAAfficher`) : un jour de séance, « Séance du jour » ; un jour de repos
    /// repéré, ou une fois la séance du jour faite, la prochaine séance prévue, avec son jour.
    public func seanceAAfficher() -> SeanceProposee? {
        guard let sug = programmeSuggere() else { return nil }
        if seancePrevueDuJour(aujourdHui) == nil && seancesPrevuesConnues(),
           let s = prochainesSeances(8).first(where: { $0.date != aujourdHui && $0.aProgramme }),
           let p = programmes.firstIndex(where: { $0["id"] == s.programmeId }) {
            return SeanceProposee(rang: p, derniere: derniereDate(p), titre: "Prochaine séance · " + momentSeance(s))
        }
        return SeanceProposee(rang: sug.rang, derniere: sug.derniere, titre: "Séance du jour")
    }
}
