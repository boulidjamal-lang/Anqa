import Foundation

/// Ce que l'écran Repas montre au-dessus des repas : l'anneau de chaque jour de la semaine, les cartes « Pas du jour » et
/// « Poids » (`anneauJourHTML`, `cartePasHTML`, `carteStatsPoidsHTML`).
extension Calculs {
    /// La part de l'objectif de calories mangée un jour, de 0 à 1 (`anneauJourHTML`) : 0 sans repas noté.
    public func partDuJour(_ jour: String) -> Double {
        let kcal = Calculs.totaux(JSONValeur.objet(Coffre.journeeOuverte(journees[jour]))).kcal
        guard kcal > 0 else { return 0 }
        return Swift.min(1, kcal / Swift.max(1, cibles(jour: jour).cible))
    }

    /// Le jour a dépassé son objectif de calories (appli web : de plus de 2 % ; l'app : `Cibles.etat`). Sa part reste 1 ; la roulette
    /// des jours le montre en rouge.
    public func depasseLeJour(_ jour: String) -> Bool {
        let kcal = Calculs.totaux(JSONValeur.objet(Coffre.journeeOuverte(journees[jour]))).kcal
        let cibles = cibles(jour: jour)
        guard kcal > 0 && cibles.cible > 0 else { return false }
        return Regles.natives ? cibles.etat(mange: kcal) == .depasse : kcal > cibles.cible * 1.02
    }

    /// Une tuile de l'écran Repas : son titre, sa valeur, une ligne, et de quoi tracer son petit graphique.
    public struct TuileRepas: Equatable, Sendable {
        public let titre: String
        public let valeur: String
        public let unite: String
        public let ligne: String
        /// Les pas des 30 derniers jours (barres), ou le poids lissé des 21 derniers (courbe).
        public let serie: [Double?]
        /// Le repère des pas, en pointillés (7 500).
        public let repere: Double?
        /// Rien encore à tracer : la tuile invite à noter une première valeur.
        public let vide: Bool
    }

    /// Le nombre écrit comme `toLocaleString('fr-FR')` : une espace fine insécable entre les milliers.
    static func nombreLocal(_ n: Double) -> String {
        JSONValeur.nombreFr(n, decimales: 0).replacingOccurrences(of: "\u{a0}", with: "\u{202f}")
    }

    /// Les pas du jour affiché et les 30 derniers jours face au repère santé de 7 500 pas (`cartePasHTML`).
    public func tuilePas(jour: String) -> TuileRepas {
        func pasDu(_ d: String) -> Double { Swift.max(0, MathJS.arrondi(MathJS.nombre(journees[d]?["steps"], ou: 0).isNaN ? 0 : MathJS.nombre(journees[d]?["steps"], ou: 0))) }
        let pas = pasDu(jour), repere = 7500.0
        let barres = (0..<30).reversed().map { Optional(pasDu(Jours.decaler(jour, -$0))) }
        let ligne = pas == 0 ? "Touche pour noter tes pas"
            : pas < repere ? "Encore \(Calculs.nombreLocal(repere - pas)) pas pour \(Calculs.nombreLocal(repere))" : "Repère santé atteint"
        let trace = barres.contains { ($0 ?? 0) > 0 }
        return TuileRepas(titre: "Pas du jour", valeur: pas > 0 ? Calculs.nombreLocal(pas) : "—", unite: pas > 0 ? "pas" : "", ligne: ligne,
                          serie: trace ? barres : [], repere: repere, vide: pas == 0 && !trace)
    }

    /// Le dernier poids, sa tendance sur 21 jours et son rythme (`carteStatsPoidsHTML`).
    public func tuilePoids() -> TuileRepas {
        let auj = aujourdHui
        let pesees: [(jour: String, poids: Double)] = journees.keys.filter { !MathJS.avant(auj, $0) }.sorted().compactMap { d in
            let w = MathJS.nombre(journees[d]?["weight"])
            return w.isFinite && w > 0 ? (d, w) : nil
        }
        guard let dernier = pesees.last?.poids else {
            return TuileRepas(titre: "Poids · 30\u{a0}j", valeur: "—", unite: "", ligne: "Touche pour noter ta première pesée et suivre ta tendance.", serie: [], repere: nil, vide: true)
        }
        /// La moyenne des pesées des 7 jours finissant à cette date (`tendancePoidsAu`).
        func tendance(_ d: String) -> Double? {
            let f = pesees.filter { !MathJS.avant(d, $0.jour) && MathJS.avant(Jours.decaler(d, -7), $0.jour) }
            return f.isEmpty ? nil : f.reduce(0) { $0 + $1.poids } / Double(f.count)
        }
        let serie = (0...20).reversed().map { tendance(Jours.decaler(auj, -$0)) }
        let recentes = pesees.filter { MathJS.avant(Jours.decaler(auj, -14), $0.jour) }.count
        var pente: Double?
        if recentes >= 2 {
            // Le rythme de Progrès sur 30 jours : la tendance lissée sur 7 jours, de la première à la dernière valeur connue.
            let debut = Jours.decaler(auj, -29)
            var poids: [Double?] = []
            var d = Jours.decaler(debut, -6)
            while !MathJS.avant(auj, d) {
                let w = MathJS.nombre(journees[d]?["weight"])
                poids.append(w.isFinite && w > 0 ? w : nil)
                d = Jours.decaler(d, 1)
            }
            pente = rythmeTendance(Array(moyenneGlissante(poids, 7).dropFirst(6)))
        }
        let ligne: String
        if let p = pente { ligne = abs(p) < 0.05 ? "→ stable" : (p < 0 ? "↘ " : "↗ ") + texteSigne(p, " kg/sem.") } else { ligne = "Pèse-toi au moins deux fois en deux semaines pour voir ta tendance." }
        return TuileRepas(titre: "Poids · 30\u{a0}j", valeur: JSONValeur.chaineJS(MathJS.arrondi(dernier * 10) / 10).replacingOccurrences(of: ".", with: ","), unite: "kg",
                          ligne: ligne, serie: serie, repere: nil, vide: false)
    }
}
