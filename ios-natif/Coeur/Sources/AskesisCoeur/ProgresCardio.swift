import Foundation

/// Progrès › Cardio, tel qu'il s'affiche : la semaine en cours face à l'objectif, les minutes de la période, les
/// minutes semaine par semaine, l'allure d'un sport au choix, les records de tout l'historique, les pas
/// (`renderExtrasCardio`, `renderStatsCardio`, `renderPasProgres`).
public struct ProgresCardio: Equatable, Sendable {
    /// La semaine en cours : un anneau, les minutes qui comptent, ce qu'il reste à faire.
    public struct Semaine: Equatable, Sendable {
        /// La part de l'objectif atteinte, entre 0 et 1 (l'anneau).
        public let part: Double
        /// « 67 % » (au centre de l'anneau).
        public let pourcent: String
        /// « 101 ».
        public let minutes: String
        /// « / 150 min ».
        public let sur: String
        public let conseil: String
    }

    /// Un chiffre de la période : « Total période », « Moyenne ».
    public struct Tuile: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        public let unite: String
        /// « ↗ +45 min », « = stable », « objectif 150 » ; vide quand il n'y a rien à comparer.
        public let evolution: String
        /// « bon », « mauvais » ou rien : la couleur de l'évolution.
        public let sens: String
    }

    /// Une semaine du graphique : ses minutes par intensité, les intenses comptées double.
    public struct Barre: Equatable, Sendable, Identifiable {
        public var id: String { lundi }
        public let lundi: String
        /// « 7 déc. » : le lundi de la semaine.
        public let etiquette: String
        public let facile: Double
        public let moderee: Double
        public let intense: Double
        public var total: Double { facile + moderee + intense }
    }

    /// Un sport dont on peut suivre l'allure sur la période.
    public struct Sport: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
    }

    /// Une sortie sur la courbe d'allure.
    public struct Point: Equatable, Sendable, Identifiable {
        public let id: Int
        public let jour: String
        /// « 7 déc. ».
        public let etiquette: String
        public let valeur: Double
        /// « 5:30 /km · 5 km · 30 min » : ce qui s'affiche quand on touche le point.
        public let texte: String
    }

    public struct Record: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let valeur: String
        public let titre: String
        public let sous: String
    }

    public let semaine: Semaine
    public let tuiles: [Tuile]
    public let barres: [Barre]
    /// L'objectif de la semaine, en minutes (la ligne pointillée).
    public let objectif: Double
    public let noteSemaines: String
    /// Les sports qui ont une distance sur la période ; on ne propose le choix qu'à partir de deux.
    public let sports: [Sport]
    /// Le sport dont l'allure est montrée.
    public let sport: String?
    public let allure: [Point]
    /// Une allure en minutes se lit à l'envers (plus bas = plus vite) : l'axe est retourné.
    public let allureEnMinutes: Bool
    /// « Allure », « Vitesse », ou rien sans sortie.
    public let nomAllure: String
    /// Moins de trois sorties : pas de courbe, la note seule.
    public let allureRepliee: Bool
    public let noteAllure: String
    public let records: [Record]
    /// « 8 250 » pas par jour en moyenne ; rien sans pas notés.
    public let pas: String?
    /// « ↗ +350 », par rapport à la période d'avant.
    public let evolutionPas: String
    public let sensPas: String
    public let pasVide: String?
    public let etiquettes: [String]
    public let pasParJour: [Double?]

    public static let titreSemaine = "Cette semaine"
    public static let titreSemaines = "Minutes par semaine"
    public static let titreAllure = "Allure"
    public static let titreRecords = "Records"
    public static let titrePas = "Pas"
    public static let legendePas = "pas / jour"
    /// Les trois intensités des barres, puis la ligne.
    public static let legende = ["Facile", "Modérée", "Intense (×2)", "Objectif"]

    /// Les sports dont l'allure se suit, dans l'ordre où ils sont proposés (`CARDIO_AVEC_ALLURE`).
    static let avecAllure = ["course", "cyclisme", "natation", "marche_rapide", "rameur"]
    /// La distance à partir de laquelle une sortie compte pour « meilleure allure » : un sprint de 400 m ne doit pas
    /// battre le record d'un 10 km (`DISTANCE_MIN_RECORD`).
    static let distanceMinRecord: [String: Double] = ["course": 3, "marche_rapide": 2, "cyclisme": 10, "natation": 0.4, "rameur": 1]

    /// Une valeur de l'axe de la courbe d'allure : « 5:30 » en minutes, « 24,5 » en km/h.
    public static func ecrire(_ valeur: Double, enMinutes: Bool) -> String {
        enMinutes ? Cardio.texteMinSec(valeur) : JSONValeur.nombreFr(valeur)
    }
}

extension Calculs {
    /// Progrès › Cardio sur une période. `voulu` : le sport choisi pour l'allure — s'il n'a pas de sortie avec
    /// distance sur la période, le premier qui en a une le remplace.
    public func progresCardio(_ series: SeriesProgres, _ periode: PeriodeProgres, sport voulu: String? = nil) -> ProgresCardio {
        func js(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        func fr(_ x: Double, _ decimales: Int = 1) -> String { JSONValeur.nombreFr(x, decimales: decimales) }
        let (s, e) = series.bornes(periode), n = e - s + 1
        let tout = periode == .tout
        // « Tout » remonte au-delà des 365 jours des séries : toutes les séances comptent.
        let debut = tout ? "0000-01-01" : series.jour(s), fin = series.jour(e)
        // Les journées de l'année sont lues ouvertes, comme l'appli web les a en main quand elle affiche Progrès.
        let toutes = seancesCardio(ouvertesDepuis: series.jour(0))
        let dans = toutes.filter { !MathJS.avant($0.jour, debut) && !MathJS.avant(fin, $0.jour) }
        let cible = Cardio.objectif.cible
        func equiv(_ liste: [SeanceCardio]) -> Double { liste.reduce(0.0) { $0 + Cardio.minutesEquiv($1.w) } }

        // La semaine en cours, et ce qu'il manque.
        let sem = bilanCardio(lundi: Calculs.lundiDe(aujourdHui), seances: toutes)
        let reste = MathJS.max(0, MathJS.arrondi(cible - sem.equiv))
        let conseil: String
        if reste <= 0 {
            conseil = "Objectif de la semaine atteint. Tout ce que tu ajoutes est du bonus."
        } else if reste <= 40 {
            conseil = "Encore \(js(reste)) min : une sortie suffit."
        } else {
            conseil = "Encore \(js(reste)) min : par exemple \(js((reste / 40).rounded(.up))) sorties de 40 min, ou moitié moins en intense (une minute intense compte double)."
        }
        let ratio = sem.equiv / cible
        let semaine = ProgresCardio.Semaine(part: ratio.isNaN ? 0 : Swift.max(0, Swift.min(1, ratio)), pourcent: js(MathJS.arrondi(ratio * 100)) + " %",
                                            minutes: fr(MathJS.arrondi(sem.equiv), 0), sur: "/ " + js(cible) + " min", conseil: conseil)

        // Le total de la période face à la période d'avant, et la moyenne par semaine face à l'objectif.
        let total = MathJS.arrondi(equiv(dans))
        var evolution = "", sens = ""
        if !tout {
            let avantDebut = Jours.decaler(debut, -n)
            let avant = toutes.filter { !MathJS.avant($0.jour, avantDebut) && MathJS.avant($0.jour, debut) }
            let d = total - MathJS.arrondi(equiv(avant))
            if !avant.isEmpty || total != 0 {
                evolution = d == 0 ? "= stable" : (d > 0 ? "↗ +" : "↘ −") + js(abs(d)) + " min"
                sens = d > 0 ? "bon" : d < 0 ? "mauvais" : ""
            }
        }
        let moyenne = MathJS.arrondi(total / (Regles.natives ? semainesVecues(du: debut, au: fin) : MathJS.max(1, Double(n) / 7)))
        let tuiles = [
            ProgresCardio.Tuile(titre: "Total période", valeur: fr(total, 0), unite: "min", evolution: evolution, sens: sens),
            ProgresCardio.Tuile(titre: "Moyenne", valeur: fr(moyenne, 0), unite: "min / sem", evolution: "objectif " + js(cible), sens: moyenne >= cible ? "bon" : "mauvais")
        ]

        // Les minutes semaine par semaine, par intensité : 104 semaines au plus, les plus récentes.
        let premier = tout ? (dans.last?.jour ?? Jours.decaler(fin, -56)) : debut
        var lundi = Calculs.lundiDe(premier)
        let dernierLundi = Calculs.lundiDe(fin), plusAncien = Jours.decaler(dernierLundi, -7 * 103)
        if MathJS.avant(lundi, plusAncien) { lundi = plusAncien }
        var lundis: [String] = []
        while !MathJS.avant(dernierLundi, lundi) && lundis.count < 104 {
            lundis.append(lundi)
            lundi = Jours.decaler(lundi, 7)
        }
        var rangs: [String: Int] = [:]
        for (k, l) in lundis.enumerated() { rangs[l] = k }
        var parSemaine = Array(repeating: [0.0, 0.0, 0.0], count: lundis.count)
        for x in dans {
            guard let k = rangs[Calculs.lundiDe(x.jour)] else { continue }
            let niveau = Cardio.intensite(x.w)
            if niveau == 1 || niveau == 2 || niveau == 3 { parSemaine[k][Int(niveau) - 1] += MathJS.nombre(x.w["time"], ou: 0) }
        }
        let barres = lundis.enumerated().map { k, l in
            ProgresCardio.Barre(lundi: l, etiquette: DatesFr.jourCourt(l), facile: parSemaine[k][0], moderee: parSemaine[k][1], intense: parSemaine[k][2] * 2)
        }
        let atteintes = parSemaine.filter { $0[0] + $0[1] + $0[2] * 2 >= cible }.count
        let noteSemaines = dans.isEmpty ? "Aucune séance cardio sur cette période. Ajoute-en depuis Séance › Cardio."
            : "Objectif de \(js(cible)) min atteint \(atteintes) semaine\(atteintes > 1 ? "s" : "") sur \(lundis.count). Une minute intense compte double."

        // L'allure, pour un sport au choix parmi ceux qui ont une distance sur la période.
        func aDistance(_ x: SeanceCardio, _ type: String) -> Bool { x.w["type"] == .texte(type) && MathJS.nombre(x.w["distance"]) > 0 }
        let disponibles = ProgresCardio.avecAllure.filter { type in dans.contains { aDistance($0, type) } }
        let sport = voulu.flatMap { disponibles.contains($0) ? $0 : nil } ?? disponibles.first
        typealias Sortie = (x: SeanceCardio, a: Cardio.Allure)
        var sorties: [Sortie] = []
        if let sport {
            // De la plus ancienne à la plus récente.
            for x in dans.reversed() where aDistance(x, sport) {
                if let a = Cardio.allure(type: sport, minutes: x.w["time"], km: x.w["distance"]) { sorties.append((x, a)) }
            }
        }
        let enMinutes = sorties.first?.a.plusPetitMieux ?? true
        let points = sorties.enumerated().map { k, sortie in
            ProgresCardio.Point(id: k, jour: sortie.x.jour, etiquette: DatesFr.jourCourt(sortie.x.jour), valeur: sortie.a.valeur,
                                texte: sortie.a.texte + " · " + Cardio.resume(sortie.x.w, sansAllure: true))
        }
        let noteAllure: String
        if sorties.isEmpty {
            noteAllure = "Indique la distance de tes séances (course, vélo, natation, marche, rameur) pour suivre ton allure."
        } else if sorties.count < 3 {
            let manque = 3 - sorties.count
            noteAllure = "Encore \(manque) sortie\(manque > 1 ? "s" : "") avec la distance pour voir ta courbe \(enMinutes ? "d'allure" : "de vitesse") (dernière : \(sorties[sorties.count - 1].a.texte))."
        } else {
            // Le début face à la fin : la moyenne des premières sorties, celle des dernières (trois au plus).
            let k = Swift.min(3, sorties.count / 2)
            func moyenne(_ liste: ArraySlice<Sortie>) -> Double { liste.reduce(0.0) { $0 + $1.a.valeur } / Double(liste.count) }
            let avant = moyenne(sorties.prefix(k)), apres = moyenne(sorties.suffix(k)), unite = sorties[0].a.unite
            if enMinutes {
                let secondes = MathJS.arrondi((avant - apres) * 60)
                noteAllure = abs(secondes) < 3 ? "Allure stable sur la période, autour de \(Cardio.texteMinSec(apres)) \(unite). Plus la courbe monte, plus tu vas vite."
                    : "\(secondes > 0 ? "Plus rapide" : "Plus lent") de \(js(abs(secondes))) s \(unite) entre le début et la fin de la période. Plus la courbe monte, plus tu vas vite."
            } else {
                let d = apres - avant
                noteAllure = abs(d) < 0.3 ? "Vitesse stable sur la période, autour de \(fr(apres)) km/h." : "\(d > 0 ? "+" : "−")\(fr(abs(d))) km/h entre le début et la fin de la période."
            }
        }

        // Les records, sur tout l'historique. À égalité, la séance la plus récente garde le record.
        var minutesParLundi: [String: Double] = [:], lundisVus: [String] = []
        for x in toutes {
            let l = Calculs.lundiDe(x.jour)
            if minutesParLundi[l] == nil { lundisVus.append(l) }
            minutesParLundi[l] = (minutesParLundi[l] ?? 0) + Cardio.minutesEquiv(x.w)
        }
        var meilleureSemaine: (lundi: String, minutes: Double)?
        for l in lundisVus {
            let minutes = minutesParLundi[l] ?? 0
            if meilleureSemaine == nil || minutes > meilleureSemaine!.minutes { meilleureSemaine = (l, minutes) }
        }
        let annee = aujourdHui.prefix(4)
        func dateCourte(_ jour: String) -> String { DatesFr.jourCourt(jour) + (jour.prefix(4) == annee ? "" : " " + String(jour.prefix(4).suffix(2))) }
        var records: [ProgresCardio.Record] = []
        let duSport = sport.map { type in toutes.filter { aDistance($0, type) } } ?? []
        if let sport, !duSport.isEmpty {
            let minimum = ProgresCardio.distanceMinRecord[sport] ?? 0
            var meilleur: Sortie?
            for x in duSport where MathJS.nombre(x.w["distance"]) >= minimum {
                guard let a = Cardio.allure(type: sport, minutes: x.w["time"], km: x.w["distance"]) else { continue }
                if meilleur == nil || (a.plusPetitMieux ? a.valeur < meilleur!.a.valeur : a.valeur > meilleur!.a.valeur) { meilleur = (x, a) }
            }
            if let meilleur {
                // « 5:30 /km » : la valeur seule en grand, l'unité dessous avec la date.
                let texte = meilleur.a.texte, valeur = texte.range(of: " /").map { String(texte[..<$0.lowerBound]) } ?? texte
                records.append(ProgresCardio.Record(valeur: valeur, titre: "Meilleure " + (sport == "cyclisme" ? "vitesse" : "allure"),
                                                    sous: (sport == "cyclisme" ? "" : meilleur.a.unite + " · ") + dateCourte(meilleur.x.jour)))
            } else {
                records.append(ProgresCardio.Record(valeur: "—", titre: "Meilleure allure", sous: "dès " + Cardio.texteDistance(type: sport, km: .nombre(minimum))))
            }
            var loin = duSport[0]
            for x in duSport.dropFirst() where MathJS.nombre(x.w["distance"]) > MathJS.nombre(loin.w["distance"]) { loin = x }
            records.append(ProgresCardio.Record(valeur: Cardio.texteDistance(type: sport, km: loin.w["distance"]), titre: "Plus longue sortie", sous: dateCourte(loin.jour)))
        } else {
            var longue: SeanceCardio?
            for x in toutes where longue == nil || MathJS.nombre(x.w["time"]) > MathJS.nombre(longue!.w["time"]) { longue = x }
            records.append(ProgresCardio.Record(valeur: longue.map { js(MathJS.nombre($0.w["time"])) + " min" } ?? "—", titre: "Plus longue séance", sous: longue.map { dateCourte($0.jour) } ?? ""))
            records.append(ProgresCardio.Record(valeur: String(toutes.count), titre: "Séances au total", sous: ""))
        }
        records.append(ProgresCardio.Record(valeur: meilleureSemaine.map { js(MathJS.arrondi($0.minutes)) + " min" } ?? "—", titre: "Meilleure semaine",
                                            sous: meilleureSemaine.map { "du " + dateCourte($0.lundi) } ?? ""))

        // Les pas : la moyenne par jour, l'écart avec la période d'avant, la courbe.
        let b = series.bilan(s, e)
        func compte(_ x: Double) -> Bool { x != 0 && !x.isNaN }
        var pas: String?, evolutionPas = "", sensPas = ""
        if compte(b.moyPas) {
            pas = fr(b.moyPas, 0)
            if let avant = series.precedente(periode).map({ series.bilan($0.s, $0.e) }), compte(avant.moyPas) {
                let d = b.moyPas - avant.moyPas
                if compte(d) {
                    evolutionPas = (d > 0 ? "↗ +" : "↘ −") + fr(abs(d), 0)
                    sensPas = d > 0 ? "bon" : "mauvais"
                }
            }
        }
        let plage = s <= e ? Array(s...e) : []
        return ProgresCardio(semaine: semaine, tuiles: tuiles, barres: barres, objectif: cible, noteSemaines: noteSemaines,
                             sports: disponibles.map { ProgresCardio.Sport(cle: $0, nom: Cardio.noms[$0] ?? $0) }, sport: sport, allure: points, allureEnMinutes: enMinutes,
                             nomAllure: sorties.isEmpty ? "" : (enMinutes ? "Allure" : "Vitesse"), allureRepliee: sorties.count < 3, noteAllure: noteAllure, records: records,
                             pas: pas, evolutionPas: evolutionPas, sensPas: sensPas, pasVide: pas == nil ? "Aucun pas noté sur la période." : nil,
                             etiquettes: plage.map { series.etiquettes[$0] }, pasParJour: plage.map { series.pas[$0] })
    }
}
