import Foundation

/// Noter une séance de cardio : la dernière fois sur ce sport (d'où part la saisie), les − et + de la durée et de la distance, et le
/// bilan qui se met à jour pendant qu'on règle.
extension SaisieCardio {
    /// Un cran de distance, dans l'unité où elle se tape : 100 m à pied, 500 m à vélo, 50 m dans l'eau, 100 m au rameur.
    public var cranDistance: Double { type == "cyclisme" ? 0.5 : type == "natation" ? 50 : unite == "m" ? 100 : 0.1 }

    /// Cinq minutes de plus ou de moins, sur les multiples de cinq (47 → 50, ou 45).
    public mutating func reglerDuree(_ sens: Double) { duree = Self.cran(duree, 5, sens, decimales: 0) }
    public mutating func reglerDistance(_ sens: Double) { distance = Self.cran(distance, cranDistance, sens, decimales: 2) }

    private static func cran(_ texte: String, _ pas: Double, _ sens: Double, decimales: Int) -> String {
        let v = MathJS.nombre(.texte(texte.replacingOccurrences(of: ",", with: ".")), ou: 0), rang = v / pas
        // À un cheveu d'un cran (8,2 / 0,1 = 81,999…), on y est.
        let pile = abs(rang - rang.rounded()) < 1e-6
        let suivant = (pile ? rang.rounded() + sens : sens > 0 ? rang.rounded(.up) : rang.rounded(.down)) * pas
        guard suivant > 0 else { return "" }
        return String(String.UnicodeScalarView(JSONValeur.nombreFr(suivant, decimales: decimales).unicodeScalars.filter { !JSONValeur.estBlancJS($0) }))
    }

    /// Une séance neuve d'un sport : la durée et la distance partent de la dernière fois, comme la charge en musculation.
    public mutating func partir(de derniere: Depot.DerniereSortie?) {
        guard edition == nil else { return }
        duree = derniere?.duree ?? ""
        distance = derniere?.distance ?? ""
        if let i = derniere?.intensite { intensite = i } else { intensite = type == "hiit" ? 3 : 2 }
    }
}

extension Depot {
    /// La dernière séance d'un sport : « samedi », « 8,2 km », « 45 min · 5:29 /km ».
    public struct DerniereSortie: Equatable, Sendable {
        public let quand: String
        public let valeur: String
        public let detail: String
        /// Ce qui était tapé : de quoi partir pour la nouvelle.
        let duree: String
        let distance: String
        let intensite: Double
    }

    public func derniereSortie(_ type: String, aujourdHui: String) -> DerniereSortie? {
        guard let s = Calculs(coffre: coffre, aujourdHui: aujourdHui).seancesCardio().first(where: { $0.w["type"] == .texte(type) && !MathJS.avant(aujourdHui, $0.jour) }) else { return nil }
        let minutes = MathJS.nombre(s.w["time"], ou: 0), km = MathJS.nombre(s.w["distance"], ou: 0), dite = Cardio.texteDistance(type: type, km: s.w["distance"])
        let allure = Cardio.allure(type: type, minutes: s.w["time"], km: s.w["distance"])
        let duree = JSONValeur.chaineJS(minutes) + " min"
        return DerniereSortie(quand: Self.quand(s.jour, aujourdHui), valeur: dite.isEmpty ? duree : dite, detail: ([dite.isEmpty ? "" : duree, allure?.texte ?? ""]).filter { !$0.isEmpty }.joined(separator: " · "),
                              duree: JSONValeur.chaineJS(minutes),
                              distance: km > 0 ? (Cardio.unites[type] == "m" ? JSONValeur.chaineJS(MathJS.arrondi(km * 1000)) : JSONValeur.chaineJS(MathJS.arrondi(km * 100) / 100).replacingOccurrences(of: ".", with: ",")) : "",
                              intensite: Cardio.intensite(s.w))
    }

    /// Le sport de la dernière séance de cardio : c'est souvent encore lui.
    public func dernierSport(aujourdHui: String) -> String? {
        Calculs(coffre: coffre, aujourdHui: aujourdHui).seancesCardio().lazy.compactMap { $0.w["type"]?.texte }.first { Cardio.types.contains($0) }
    }

    /// « aujourd'hui », « hier », « samedi », « le 12 déc. ».
    private static func quand(_ jour: String, _ aujourdHui: String) -> String {
        guard let a = Jours.numero(aujourdHui), let b = Jours.numero(jour) else { return "" }
        switch a - b {
        case 0: return "aujourd'hui"
        case 1: return "hier"
        case 2...6: return ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"][Calculs.jourSemaine(jour) ?? 0]
        default: return "le " + DatesFr.apresLe(DatesFr.jourCourt(jour))
        }
    }

    /// Le bilan de la séance qu'on note.
    public struct FinCardio: Equatable, Sendable {
        /// « 573 », ou « — » tant qu'il n'y a pas de durée.
        public let kcal: String
        /// « 5:29 » et « /km » ; rien sans distance.
        public let allure: String?
        public let unite: String
        /// « +45 » : les minutes qui comptent pour la semaine (une minute intense compte double).
        public let actives: String
        /// « Encore 20 min pour ton objectif de la semaine. » ; rien pour une séance d'une autre semaine.
        public let semaine: String?
    }

    public func finCardio(_ s: SaisieCardio, aujourdHui: String) -> FinCardio {
        let h = heros(s, aujourdHui: aujourdHui), minutes = MathJS.nombre(.texte(s.duree.replacingOccurrences(of: ",", with: ".")), ou: 0)
        let allure = Cardio.allure(type: s.type, minutes: .nombre(minutes), km: s.km.map { .nombre($0) })
        let comptent = MathJS.arrondi(minutes) * (s.intensite == 3 ? 2 : 1), jour = s.jour.isEmpty ? aujourdHui : s.jour, lundi = Calculs.lundiDe(aujourdHui)
        var semaine: String?
        if !MathJS.avant(jour, lundi) {
            let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
            // Une séance qu'on modifie compte déjà dans la semaine : la sienne part, la nouvelle la remplace.
            let autres = calculs.seancesCardio().filter { x in s.edition.map { x.jour != $0.jour || x.index != $0.index } ?? true }
            let reste = Cardio.objectif.cible - calculs.bilanCardio(lundi: lundi, seances: autres).equiv - comptent
            semaine = reste > 0 ? "Encore \(JSONValeur.chaineJS(reste.rounded(.up))) min pour ton objectif de la semaine." : "Ton objectif de la semaine est atteint."
        }
        return FinCardio(kcal: h.depense.replacingOccurrences(of: "≈ ", with: ""), allure: allure.map { String($0.texte.dropLast($0.unite.count + 1)) }, unite: allure?.unite ?? "",
                         actives: "+" + JSONValeur.chaineJS(comptent), semaine: semaine)
    }
}

extension ModeleSeance {
    /// Une séance neuve, au dernier sport fait ; sa durée et sa distance partent de la dernière fois.
    public func nouvelleSortie() -> SaisieCardio? {
        guard var s = saisieCardio(), let depot = application.entrainement?.depot else { return nil }
        if let sport = depot.dernierSport(aujourdHui: application.aujourdHui()) { s.type = sport }
        s.partir(de: derniereSortie(s.type))
        return s
    }
    public func derniereSortie(_ type: String) -> Depot.DerniereSortie? { application.entrainement?.depot.derniereSortie(type, aujourdHui: application.aujourdHui()) }
    public func fin(_ s: SaisieCardio) -> Depot.FinCardio? { application.entrainement?.depot.finCardio(s, aujourdHui: application.aujourdHui()) }
}
