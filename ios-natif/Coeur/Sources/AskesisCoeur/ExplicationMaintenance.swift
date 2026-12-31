import Foundation

/// « Ta maintenance réelle » expliquée (`ouvrirExplicationMaintenance`) : ce qu'elle veut dire, le calcul pas à pas sur ses trois
/// mois (ce qui a été mangé, ce que le corps a puisé dans ses réserves), ce qu'on en mange sur la période et comment rendre
/// le chiffre juste. Sans assez de données : ce qu'il manque pour la calculer.
public struct ExplicationMaintenance: Equatable, Sendable {
    public struct Ligne: Equatable, Sendable, Identifiable {
        public var id: String { libelle }
        public let libelle: String
        public let detail: String
        public let valeur: String
        /// La ligne « Ta maintenance », qui totalise les autres.
        public let total: Bool
        /// Pour « ce qu'il faut pour la calculer » : l'étape est faite.
        public let fait: Bool
    }

    /// Où se situe ce qu'on mange par rapport à la maintenance : quatre zones de même largeur, de 50 % à 130 %.
    public struct Echelle: Equatable, Sendable {
        public let pct: Int
        /// 0 gros déficit, 1 déficit, 2 équilibre, 3 surplus.
        public let zone: Int
        /// La place du repère sur la barre, de 7 à 93 %.
        public let position: Double
        public let zones: [(nom: String, plage: String)]

        public static func == (a: Echelle, b: Echelle) -> Bool {
            a.pct == b.pct && a.zone == b.zone && a.position == b.position && a.zones.map(\.nom) == b.zones.map(\.nom)
        }
    }

    public struct Section: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let lignes: [Ligne]
        public let echelle: Echelle?
        /// Les notes et le verdict, dans l'ordre où le web les écrit.
        public let paragraphes: [String]
        public let conseils: [String]
    }

    public let calculee: Bool
    /// « 2 430 kcal », ou « Bientôt ».
    public let valeur: String
    public let intro: String
    public let sections: [Section]

    static let zonesNoms: [(nom: String, plage: String)] = [("Gros déficit", "sous 75 %"), ("Déficit", "75 à 95 %"), ("Équilibre", "95 à 105 %"), ("Surplus", "plus de 105 %")]

    private static func fr(_ x: Double, _ d: Int = 1) -> String { JSONValeur.nombreFr(x, decimales: d) }

    /// « tes 3 derniers mois », ou « les 3 mois jusqu'au 12 mars » pour une période passée (`libFenetreMaintenance`).
    private static func fenetre(_ mois: Int, series: SeriesProgres, e: Int) -> String {
        e >= series.taille - 1 ? "tes \(mois) derniers mois" : "les \(mois) mois jusqu'au \(series.dateCourte(e))"
    }

    /// Les conseils pour un chiffre juste (`conseilsMaintenanceHTML`) ; `avecGras` : la masse grasse est déjà prise en compte.
    static func conseils(avecGras: Bool) -> Section {
        var c = ["Pèse-toi le matin, à jeun, au moins deux fois par semaine : la tendance gomme les écarts d'un jour à l'autre."]
        if !avecGras {
            c.append("Si ta balance mesure la masse grasse (Withings, Apple Santé), pèse-toi dessus presque chaque jour : au bout de \(Int(Calculs.compoEtendueMin)) jours, le calcul sépare le gras du muscle, et ta maintenance reste juste même si tu perds du muscle.")
        }
        c.append("Note tout ce que tu manges, grignotages et boissons compris : un oubli fait croire que tu manges moins, et ta maintenance paraît plus basse qu'en vrai. Les jours notés à moins de 60 % de ton objectif sont laissés de côté.")
        c.append("Au début d'une perte, une partie des kilos est de l'eau : ta maintenance paraît alors plus haute. Elle devient plus juste au fil des semaines.")
        return Section(titre: "Pour un chiffre juste", lignes: [], echelle: nil, paragraphes: [], conseils: c)
    }

    /// Pas assez de données (`htmlMaintenanceAVenir`).
    static func aVenir(_ mt: SeriesProgres.MaintenanceSur, series: SeriesProgres, e: Int) -> ExplicationMaintenance {
        let pesMin = SeriesProgres.maintenanceNbPesees, joursMin = SeriesProgres.maintenanceJoursMin, repasMin = SeriesProgres.maintenanceRepasMin
        let etapes = [
            Ligne(libelle: "Au moins \(pesMin) pesées", detail: "", valeur: (mt.pesees >= pesMin ? "✓ " : "") + "\(Swift.min(mt.pesees, pesMin)) / \(pesMin)", total: false, fait: mt.pesees >= pesMin),
            Ligne(libelle: "Une tendance de poids sur \(joursMin) jours : deux pesées par semaine suffisent", detail: "",
                  valeur: (mt.jours >= joursMin ? "✓ " : "") + "\(Swift.min(mt.jours, joursMin)) / \(joursMin) j", total: false, fait: mt.jours >= joursMin),
            Ligne(libelle: "\(repasMin) jours de repas notés en entier pendant ces jours-là", detail: "",
                  valeur: (mt.joursNotes >= repasMin ? "✓ " : "") + "\(Swift.min(mt.joursNotes, repasMin)) / \(repasMin)", total: false, fait: mt.joursNotes >= repasMin),
        ]
        let note = "Elle se calcule sur \(fenetre(3, series: series, e: e)) (jusqu'à un an s'il le faut), quelle que soit la période affichée."
        return ExplicationMaintenance(
            calculee: false, valeur: "Bientôt",
            intro: "Ta maintenance réelle, c'est ce que tu peux manger chaque jour sans prendre ni perdre de poids. Elle se calcule d'après tes repas notés et ta balance, pas d'après une formule.",
            sections: [Section(titre: "Ce qu'il faut pour la calculer", lignes: etapes, echelle: nil, paragraphes: [note], conseils: []), conseils(avecGras: false)])
    }

    /// La maintenance calculée, pas à pas (`htmlMaintenanceCalculee`).
    static func calculee(_ mt: SeriesProgres.MaintenanceSur, mois: Int, b: BilanPeriode, n: Int, series: SeriesProgres, e: Int, seuil: Double = 1.6) -> ExplicationMaintenance {
        let kcal = mt.kcal ?? 0
        func signe(_ v: Double) -> String { (v >= 0 ? "+ " : "− ") + fr(abs(v), 0) + " kcal" }
        func accord(_ n: Int, _ mot: String) -> String { "\(n) \(mot)\(n >= 2 ? "s" : "")" }
        // Ce que tu en manges : sur la période affichée (la maintenance, elle, vient de ses 3 mois).
        let pct: Int? = b.joursRemplis > 0 ? Int(MathJS.arrondi(b.moyConso / kcal * 100)) : nil
        let ecartP = pct != nil ? kcal - b.moyConso : 0
        // Ce que le corps a puisé dans ses réserves chaque jour (négatif : mis en réserve), sur les chiffres affichés.
        let ecart = kcal - mt.moyConso
        let bouge = abs(mt.delta) >= 0.05, kg = fr(abs(mt.delta), 1), kcalKg = fr(Calculs.kcalParKg, 0)
        let tendance = !bouge ? "ton poids n'a presque pas bougé en \(mt.jours) jours"
            : "ta tendance a \(mt.delta < 0 ? "baissé" : "monté") de \(kg) kg en \(mt.jours) jours (1 kg ≈ \(kcalKg) kcal)"
        var lignes = [Ligne(libelle: "Mangé", detail: "en moyenne, sur \(mt.joursNotes) jours notés en entier", valeur: fr(mt.moyConso, 0) + " kcal", total: false, fait: false)]
        let c = mt.detail
        var noteGras = ""
        if let kcalJour = c.kcalJour, let penteGras = c.penteGras, let penteMaigre = c.penteMaigre {
            _ = kcalJour
            // Le gras et la masse maigre, chacun à sa valeur ; arrondis pour que les lignes s'additionnent.
            let dGras = penteGras * Double(mt.jours), dMaigre = penteMaigre * Double(mt.jours)
            let gras = MathJS.arrondi(-penteGras * Calculs.kcalKgGras), maigre = ecart - gras
            func bougeKg(_ v: Double, _ quoi: String) -> String {
                abs(v) < 0.05 ? "\(quoi) n'a presque pas bougé" : "\(quoi) a \(v < 0 ? "baissé" : "monté") de \(fr(abs(v), 1)) kg"
            }
            lignes.append(Ligne(libelle: gras >= 0 ? "Gras puisé" : "Gras mis en réserve",
                                detail: "\(bougeKg(dGras, "ta masse grasse")) en \(mt.jours) jours (1 kg de gras ≈ \(fr(Calculs.kcalKgGras, 0)) kcal)", valeur: signe(gras), total: false, fait: false))
            lignes.append(Ligne(libelle: maigre >= 0 ? "Masse maigre perdue" : "Masse maigre prise",
                                detail: "\(bougeKg(dMaigre, "ta masse maigre (muscle, eau, glycogène)")) (1 kg ≈ \(fr(Calculs.kcalKgMaigre, 0)) kcal)", valeur: signe(maigre), total: false, fait: false))
            noteGras = "Calculé avec ta masse grasse : \(accord(c.mesures, "mesure")) de ta balance sur ces jours-là. Un kilo de gras vaut cinq fois plus qu'un kilo de muscle : perdre du muscle plutôt que du gras ne fait pas la même maintenance."
        } else {
            lignes.append(ecart >= 0 ? Ligne(libelle: "Puisé dans tes réserves", detail: tendance, valeur: signe(ecart), total: false, fait: false)
                                    : Ligne(libelle: "Mis en réserve", detail: tendance, valeur: signe(ecart), total: false, fait: false))
            let mesMin = Calculs.compoMesuresMin, etendue = Int(Calculs.compoEtendueMin)
            let pourquoi: String? = [
                "peu": "\(accord(c.mesures, "mesure")) sur ces jours-là, il en faut \(mesMin) étalées sur \(etendue) jours",
                "courte": "tes mesures couvrent moins de \(etendue) jours",
                "bruit": "tes mesures varient trop d'un jour à l'autre sur ces jours-là (l'impédance bouge avec l'eau du corps)",
                "incoherent": "tes mesures donnent un résultat impossible sur ces jours-là (trop de muscle pris ou perdu en si peu de temps)",
            ][c.raison ?? ""]
            if c.mesures > 0, let pourquoi { noteGras = "Ta masse grasse n'est pas prise en compte : \(pourquoi). Le calcul garde 1 kg ≈ \(kcalKg) kcal." }
        }
        lignes.append(Ligne(libelle: "Ta maintenance", detail: "ce que ton corps a dépensé chaque jour", valeur: fr(kcal, 0) + " kcal", total: true, fait: false))

        let du = series.dateCourte(mt.debut), au = series.dateCourte(mt.fin)
        let noteFenetre = mois == 3
            ? "Toujours calculée sur \(fenetre(mois, series: series, e: e)), quelle que soit la période affichée : sur quelques jours, la balance bouge surtout avec l'eau."
            : "Calculée sur \(fenetre(mois, series: series, e: e)) : sur 3 mois, il manquait des pesées ou des repas notés."
        let calcul = Section(titre: "Le calcul, du \(du) au \(au)", lignes: lignes, echelle: nil, paragraphes: (noteGras.isEmpty ? [] : [noteGras]) + [noteFenetre], conseils: [])

        let libPeriode = n == 1 ? "Ce jour-là" : "Sur ces \(n) jours"
        let periode: Section
        if let pct {
            let zone = pct < 75 ? 0 : pct < 95 ? 1 : pct <= 105 ? 2 : 3
            // Le repère sur l'échelle : 4 zones de même largeur, de 50 % à 130 %.
            let bornes = [50.0, 75, 95, 105, 130], p = Swift.max(50, Swift.min(130, Double(pct)))
            let x = Swift.max(7, Swift.min(93, (Double(zone) + (p - bornes[zone]) / (bornes[zone + 1] - bornes[zone])) * 25))
            let g: Double? = b.poidsRef > 0 ? MathJS.arrondi(b.poidsRef * seuil / 5) * 5 : nil
            let prot = b.protParKg.flatMap { $0 < seuil ? " Tu es à \(fr($0, 1)) g de protéines par kilo : vise au moins \(fr(seuil, 1)) g\(g.map { ", soit environ \(JSONValeur.chaineJS($0)) g par jour" } ?? ""), pour garder ton muscle." : nil } ?? ""
            let verdict = [
                "Un gros déficit : \(fr(ecartP, 0)) kcal de moins que ta maintenance chaque jour. Tu perds vite, mais c'est dur à tenir et ton muscle est en jeu." + (prot.isEmpty ? " Garde tes protéines hautes (au moins \(fr(seuil, 1)) g par kilo) et continue la muscu." : prot),
                "Un déficit de \(fr(ecartP, 0)) kcal par jour : le bon rythme pour perdre du gras en gardant ton muscle.\(prot)",
                "Tu manges à peu près ce que tu dépenses : ton poids reste stable.",
                "Un surplus de \(fr(-ecartP, 0)) kcal par jour : c'est ce qui te fait prendre du poids. Pour prendre du muscle sans trop de gras, 105 à 110 % suffisent.",
            ][zone]
            let balance = b.rythmeSemaine == nil || zone == 2 ? "" : " Sur ta balance, ça donne \(texteSigne(b.rythmeSemaine, "\u{a0}kg par semaine", decimales: 1))."
            periode = Section(titre: "\(libPeriode), tu en manges \(pct) %", lignes: [], echelle: Echelle(pct: pct, zone: zone, position: x, zones: zonesNoms),
                              paragraphes: [verdict + balance], conseils: [])
        } else {
            periode = Section(titre: libPeriode, lignes: [], echelle: nil,
                              paragraphes: ["Pas de journée notée en entier : note tes repas pour voir ce que tu manges par rapport à ta maintenance."], conseils: [])
        }
        return ExplicationMaintenance(
            calculee: true, valeur: fr(kcal, 0) + " kcal",
            intro: "C'est ce que tu peux manger chaque jour sans prendre ni perdre de poids. Elle vient de ce qui s'est vraiment passé, tes repas notés et ta balance, pas d'une formule d'âge et de taille qui se trompe souvent de 10 %.",
            sections: [calcul, periode, conseils(avecGras: c.kcalJour != nil)])
    }
}
