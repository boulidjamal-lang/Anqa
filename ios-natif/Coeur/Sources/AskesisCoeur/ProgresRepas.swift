import Foundation

/// Progrès › Repas : les moyennes de la période face à l'objectif (et face à la période d'avant), le constat du
/// week-end, les courbes (calories, protéines, glucides, lipides, eau), la répartition moyenne des macros, les
/// aliments les plus mangés.
public struct ProgresRepas: Equatable, Sendable {
    public typealias Ton = ProgresCorps.Ton

    /// L'évolution d'un chiffre par rapport à la période d'avant : « ▲ +12 % vs période préc. ».
    public struct Evolution: Equatable, Sendable {
        public let texte: String
        /// « hausse » (en vert), « baisse » (en rouge), « eq ».
        public let sens: String
    }

    public struct Cle: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        public let ton: Ton
        public let sous: String
        public let evolution: Evolution?
        /// Sur toute la largeur (« Jours notés »).
        public let large: Bool
    }

    /// « Week-end : +320 kcal par jour ».
    public struct Constat: Equatable, Sendable {
        public let titre: String
        public let texte: String
    }

    /// Une courbe : ce qui a été mangé (ou bu) chaque jour, et l'objectif de chaque jour.
    public struct Courbe: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        /// « kcal », « p », « c », « f », « eau ».
        public let cle: String
        /// Le nom de l'onglet (« Calories », « Prot. »…), de la série (« Consommées », « Protéines (g) »…).
        public let onglet: String
        public let nom: String
        public let unite: String
        public let valeurs: [Double?]
        public let objectifs: [Double?]
    }

    /// Une macro dans la répartition moyenne : sa part des calories, ses grammes par jour.
    public struct Part: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
        /// Les calories qu'elle apporte par jour : la largeur de sa part.
        public let kcal: Double
        /// « Protéines 28 % · 142 g ».
        public let texte: String
        /// « Protéines 28 % ».
        public let court: String
    }

    public struct Aliment: Equatable, Sendable, Identifiable {
        public var id: String { nom }
        public let nom: String
        public let fois: Int
        /// « 18 % de tes protéines ».
        public let part: String
    }

    /// Ce qu'il faut dire tant qu'aucune journée n'est renseignée sur la période.
    public let vide: String?
    public let cles: [Cle]
    public let constat: Constat?
    public let etiquettes: [String]
    public let courbes: [Courbe]
    /// Les samedis et dimanches de la période (bandes grisées) ; vide au-delà de 95 jours.
    public let weekEnds: [Bool]
    public let repartition: [Part]
    public let repartitionVide: String?
    public let aliments: [Aliment]
    public let alimentsVide: String?

    public static let legende = "Les bandes grisées sont les week-ends. Touche la courbe pour voir un jour."
    public static let titreRepartition = "Répartition moyenne"
    public static let titreAliments = "Ce que tu manges le plus"
}

extension SeriesProgres {
    /// L'évolution par rapport à la période d'avant (`variationPeriode`) : en pourcentage, ou en points pour un
    /// pourcentage. Rien s'il n'y a rien à comparer.
    static func variation(_ actuel: Double?, _ precedent: Double?, enPoints: Bool = false) -> ProgresRepas.Evolution? {
        guard let actuel, let precedent, actuel.isFinite, precedent.isFinite else { return nil }
        let ecart: Double, unite: String
        if enPoints {
            ecart = MathJS.arrondi(actuel - precedent)
            unite = " pts"
        } else {
            if precedent == 0 { return nil }
            ecart = MathJS.arrondi((actuel - precedent) / abs(precedent) * 100)
            unite = " %"
        }
        if ecart == 0 { return ProgresRepas.Evolution(texte: "= stable vs période préc.", sens: "eq") }
        return ProgresRepas.Evolution(texte: (ecart > 0 ? "▲ +" : "▼ ") + JSONValeur.chaineJS(ecart) + unite + " vs période préc.", sens: ecart > 0 ? "hausse" : "baisse")
    }

    /// L'évolution des calories (`variationCalories`), jugée par rapport à l'objectif et non au sens de la flèche :
    /// manger moins pendant une sèche se rapproche de la cible, c'est bien.
    static func variationCalories(_ b: BilanPeriode, _ avant: BilanPeriode?) -> ProgresRepas.Evolution? {
        guard let avant, let ev = variation(b.moyConso, avant.moyConso) else { return nil }
        if ev.sens != "eq" && b.moyCible > 0 && avant.moyCible > 0 {
            return ProgresRepas.Evolution(texte: ev.texte, sens: abs(b.moyConso - b.moyCible) <= abs(avant.moyConso - avant.moyCible) ? "hausse" : "baisse")
        }
        return ev
    }

    /// Le week-end face à la semaine, sur les jours notés de la période (`ecartWeekEnd`) : l'écart moyen par jour, et
    /// les jours hors cible. Rien sans deux jours de week-end et trois de semaine.
    func ecartWeekEnd(_ s: Int, _ e: Int) -> (diff: Double, horsCible: Int, horsCibleWe: Int)? {
        var we: [Double] = [], semaine: [Double] = [], horsCible = 0, horsCibleWe = 0
        for i in stride(from: s, through: e, by: 1) where comptable(i) {
            let jourSemaine = Calculs.jourSemaine(jour(i)) ?? 1, estWe = jourSemaine == 0 || jourSemaine == 6
            let mange = consomme[i] ?? 0
            if estWe { we.append(mange) } else { semaine.append(mange) }
            let t = cible[i] ?? 0
            if t > 0 && (Regles.natives ? !dansCible[i] : abs(mange - t) > t * 0.1) {
                horsCible += 1
                if estWe { horsCibleWe += 1 }
            }
        }
        if we.count < 2 || semaine.count < 3 { return nil }
        return (MathJS.arrondi(Self.moyenne(we) - Self.moyenne(semaine)), horsCible, horsCibleWe)
    }

    /// Progrès › Repas sur une période (`afficherChiffresClesNutrition`, `renderChartsNutrition`,
    /// `renderExtrasNutrition`). `journees` : les journées du compte, pour les aliments les plus mangés.
    /// `seuilProteines` : ce que Progrès demande par kilo (1,6 g ; dans l'app, jamais plus que l'objectif de la personne).
    public func repas(_ periode: PeriodeProgres, journees: [String: JSONValeur], seuilProteines: Double = 1.6) -> ProgresRepas {
        let (s, e) = bornes(periode)
        let b = bilan(s, e)
        func fr(_ x: Double, _ decimales: Int = 0) -> String { JSONValeur.nombreFr(x, decimales: decimales) }

        var cles: [ProgresRepas.Cle] = []
        if b.joursRemplis > 0 {
            // La période d'avant, de même durée, si elle a des journées renseignées.
            let avant = precedente(periode).map { bilan($0.s, $0.e) }.flatMap { $0.joursRemplis > 0 ? $0 : nil }
            let ecart = b.ecartMoyen < 0 ? "déficit de " + fr(-b.ecartMoyen) + " kcal" : b.ecartMoyen > 0 ? "surplus de " + fr(b.ecartMoyen) + " kcal" : "à l’équilibre"
            cles = [
                ProgresRepas.Cle(titre: "Moyenne / jour", valeur: fr(b.moyConso) + " kcal", ton: .neutre, sous: "Objectif moyen " + fr(b.moyCible) + " · " + ecart,
                                 evolution: Self.variationCalories(b, avant), large: false),
                ProgresRepas.Cle(titre: "Dans la cible", valeur: "\(b.dansLaCible) / \(b.joursRemplis) j", ton: b.partCible >= 70 ? .bon : b.partCible >= 40 ? .attention : .mauvais,
                                 sous: Regles.natives ? "ni 10\u{a0}% dessous, ni\u{a0}\(margeCible)\u{a0}% dessus" : "à ± 10 % de l’objectif", evolution: avant.flatMap { Self.variation(b.partCible, $0.partCible, enPoints: true) }, large: false),
                ProgresRepas.Cle(titre: "Protéines", valeur: b.protParKg.map { virgule(JSONValeur.chaineJS(MathJS.arrondi($0 * 10) / 10)) + " g/kg" } ?? "—",
                                 ton: b.protParKg.map { $0 >= seuilProteines ? .bon : .attention } ?? .neutre,
                                 sous: b.protParKg.map { $0 >= seuilProteines ? "Suffisant pour le muscle" : "Vise au moins \(fr(seuilProteines, 1)) g/kg" } ?? "",
                                 evolution: avant.flatMap { Self.variation(b.protParKg, $0.protParKg) }, large: false),
                // Jamais notée, elle n'est pas « 0 L » sur un objectif de 0.
                Regles.natives && b.moyEau <= 0
                    ? ProgresRepas.Cle(titre: "Eau / jour", valeur: "—", ton: .neutre, sous: "Pas notée", evolution: nil, large: false)
                    : ProgresRepas.Cle(titre: "Eau / jour", valeur: fr(b.moyEau / 1000, 1) + " L", ton: b.moyEau >= b.moyEauObjectif ? .bon : .neutre,
                                       sous: "Objectif " + fr(b.moyEauObjectif / 1000, 1) + " L", evolution: avant.flatMap { Self.variation(b.moyEau, $0.moyEau) }, large: false)
            ]
            if Double(b.joursRemplis) < Double(b.jours) * 0.6 {
                cles.append(ProgresRepas.Cle(titre: "Jours notés", valeur: "\(b.joursRemplis) / \(b.jours)", ton: .attention,
                                             sous: "Beaucoup de jours sans repas noté : les moyennes sont fragiles.", evolution: nil, large: true))
            }
        }

        // Le week-end : au moins 200 kcal d'écart par jour avec la semaine.
        var constat: ProgresRepas.Constat?
        if let we = ecartWeekEnd(s, e), abs(we.diff) >= 200 {
            constat = ProgresRepas.Constat(titre: "Week-end : " + texteSigne(we.diff, " kcal", decimales: 0) + " par jour",
                                           texte: we.diff > 0 && we.horsCibleWe > 0 ? "Samedi et dimanche (bandes grisées) font \(we.horsCibleWe) de tes \(we.horsCible) jours hors cible."
                                               : "Par rapport à tes jours de semaine (bandes grisées sur la courbe).")
        }

        let plage = s <= e ? Array(s...e) : []
        func tranche(_ serie: [Double?]) -> [Double?] { plage.map { serie[$0] } }
        let courbes = [
            ProgresRepas.Courbe(cle: "kcal", onglet: "Calories", nom: "Consommées", unite: "kcal", valeurs: tranche(consomme), objectifs: tranche(cible)),
            ProgresRepas.Courbe(cle: "p", onglet: "Prot.", nom: "Protéines (g)", unite: "g", valeurs: tranche(proteines), objectifs: tranche(cibleP)),
            ProgresRepas.Courbe(cle: "c", onglet: "Gluc.", nom: "Glucides (g)", unite: "g", valeurs: tranche(glucides), objectifs: tranche(cibleC)),
            ProgresRepas.Courbe(cle: "f", onglet: "Lip.", nom: "Lipides (g)", unite: "g", valeurs: tranche(lipides), objectifs: tranche(cibleF)),
            ProgresRepas.Courbe(cle: "eau", onglet: "Eau", nom: "Eau bue", unite: "ml", valeurs: tranche(eauBue), objectifs: plage.map { eauObjectif[$0] })
        ]
        let weekEnds: [Bool] = plage.count > 95 ? [] : plage.map { i in
            let w = Calculs.jourSemaine(jour(i)) ?? 1
            return w == 0 || w == 6
        }

        // La répartition moyenne des macros, sur les journées qui comptent.
        let comptables = plage.filter(comptable)
        var parts: [ProgresRepas.Part] = []
        if !comptables.isEmpty {
            func moyenne(_ serie: [Double?]) -> Double {
                comptables.reduce(0.0) { t, i in
                    let v = serie[i] ?? 0
                    return t + (v != 0 && !v.isNaN ? v : 0)
                } / Double(comptables.count)
            }
            let g = (p: moyenne(proteines), c: moyenne(glucides), f: moyenne(lipides))
            let k = (p: g.p * 4, c: g.c * 4, f: g.f * 9)
            let somme = k.p + k.c + k.f, total = somme != 0 && !somme.isNaN ? somme : 1
            for (cle, nom, kcal, grammes) in [("p", "Protéines", k.p, g.p), ("c", "Glucides", k.c, g.c), ("f", "Lipides", k.f, g.f)] {
                let court = nom + " " + JSONValeur.chaineJS(MathJS.arrondi(kcal / total * 100)) + " %"
                parts.append(ProgresRepas.Part(cle: cle, nom: nom, kcal: kcal, texte: court + " · " + JSONValeur.chaineJS(MathJS.arrondi(grammes)) + " g", court: court))
            }
        }

        // Les aliments les plus mangés : comptés par leur nom, sans la casse, dans tous les repas de la période.
        var compte: [String: (nom: String, n: Int, p: Double, c: Double)] = [:]
        var rencontres: [String] = []
        var totalP = 0.0, totalC = 0.0
        for i in plage {
            guard let j = journees[jour(i)], j.estVraiJS, let repas = j["meals"], repas.estVraiJS else { continue }
            for cle in Self.ordreDesRepas(repas) {
                for aliment in repas[cle]?.liste ?? [] {
                    let brut = aliment["name"]
                    let nom = Repas.rogner(MathJS.vrai(brut) ? (brut?.chaineJS ?? "") : "")
                    if nom.isEmpty { continue }
                    let p = MathJS.nombre(aliment["p"], ou: 0), c = MathJS.nombre(aliment["c"], ou: 0)
                    let cle = nom.lowercased()
                    if compte[cle] == nil { rencontres.append(cle) }
                    var o = compte[cle] ?? (nom, 0, 0, 0)
                    o.n += 1
                    o.p += p
                    o.c += c
                    compte[cle] = o
                    totalP += p
                    totalC += c
                }
            }
        }
        // Les trois premiers par nombre de fois ; à égalité, le premier rencontré (dans l'ordre où JavaScript énumère
        // les clés d'un objet : un nom tout en chiffres passe devant).
        typealias Compte = (nom: String, n: Int, p: Double, c: Double)
        var ranges: [(o: Compte, rang: Int)] = []
        for (rang, cle) in MathJS.ordreDesCles(rencontres).enumerated() {
            if let o = compte[cle] { ranges.append((o, rang)) }
        }
        ranges.sort { a, z in
            if a.o.n != z.o.n { return a.o.n > z.o.n }
            return a.rang < z.rang
        }
        // L'app a une page pour eux.
        let premiers: [Compte] = ranges.prefix(Regles.natives ? 12 : 3).map { $0.o }
        let aliments: [ProgresRepas.Aliment] = premiers.map { o in
            let partP = totalP != 0 && !totalP.isNaN ? o.p / totalP : 0, partC = totalC != 0 && !totalC.isNaN ? o.c / totalC : 0
            let part = partP >= partC ? JSONValeur.chaineJS(MathJS.arrondi(partP * 100)) + " % de tes protéines" : JSONValeur.chaineJS(MathJS.arrondi(partC * 100)) + " % de tes glucides"
            return ProgresRepas.Aliment(nom: o.nom, fois: o.n, part: part)
        }
        return ProgresRepas(vide: b.joursRemplis > 0 ? nil : "Aucune journée renseignée sur cette période. Élargis la sélection ou commence à noter tes repas.",
                            cles: cles, constat: constat, etiquettes: plage.map { etiquettes[$0] }, courbes: courbes, weekEnds: weekEnds,
                            repartition: parts, repartitionVide: comptables.isEmpty ? "Aucun repas noté sur la période." : nil,
                            aliments: aliments, alimentsVide: aliments.isEmpty ? "Aucun aliment noté sur la période." : nil)
    }

    /// Les repas d'une journée dans l'ordre où l'appli web les parcourt : les quatre repas d'abord (petit-déjeuner,
    /// déjeuner, collation, dîner), puis les autres par ordre alphabétique.
    static func ordreDesRepas(_ repas: JSONValeur) -> [String] {
        let cles = Set((repas.objet ?? [:]).keys)
        return Repas.ordre.filter { cles.contains($0) } + cles.subtracting(Repas.ordre).sorted(by: MathJS.avant)
    }
}
