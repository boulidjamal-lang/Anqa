import Foundation

/// Progrès › Muscu, tel qu'il s'affiche : les chiffres de la période (séances, volume, force), ta force exercice par
/// exercice, les records, le niveau de force, les séances par mois et par groupe, les programmes, la progression d'un
/// exercice (`renderStatsMuscu` et ce qu'il dessine).
public struct ProgresMuscu: Equatable, Sendable {
    /// Un chiffre de la période, avec son évolution face à la période d'avant.
    public struct Cle: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        /// « ↗ +2 », « ↘ −14 % », « 1RM est. moyen » ; vide quand il n'y a rien à dire.
        public let evolution: String
        /// « hausse », « baisse » ou « eq » : la couleur de l'évolution.
        public let sens: String
    }

    /// Un exercice de « Ta force » : sa meilleure série, son 1RM estimé, ce qu'il a gagné.
    public struct Mouvement: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        /// « meilleure série 60 kg × 8 ».
        public let serie: String
        /// « 98 kg » ; vide pour un exercice sans charge ou au temps.
        public let valeur: String
        /// « ↗ +4 % », « = 0 % » ; vide sans point de comparaison.
        public let evolution: String
        /// « bon », « mauvais » ou rien.
        public let sens: String
        /// Le 1RM estimé de chaque séance, de la plus ancienne à la plus récente.
        public let courbe: [Double]
    }

    public struct Record: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        public let valeur: String
    }

    /// Un nombre de séances : par mois, par groupe musculaire.
    public struct Compte: Equatable, Sendable, Identifiable {
        public let id: String
        public let etiquette: String
        public let n: Int
    }

    public struct Programme: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        /// « 12 fois ».
        public let fois: String
        public let meta: String
        /// Où est sa dernière séance dans l'historique (pour en ouvrir le détail).
        public let rangDerniere: Int
        /// L'en-tête de sa fenêtre (`voirDetailProgramme`) : « Fait 12 fois », « Dernière fois hier », les deux puces, la légende.
        public let surtitre: String
        public let sous: String
        public let puces: [String]
        public let noteDerniere: String
    }

    /// Un exercice qu'on peut suivre.
    public struct Choix: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
    }

    public struct Point: Equatable, Sendable, Identifiable {
        public let id: Int
        public let jour: String
        /// « Hier », « lun. 7 déc. ».
        public let etiquette: String
        public let valeur: Double
    }

    /// Le niveau de force sur un grand mouvement.
    public struct NiveauExercice: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        public let jauge: Carnet.Jauge
    }

    public let cles: [Cle]
    public let force: [Mouvement]
    public let forceVide: String?
    public let records: [Record]
    public let recordsVide: String?
    public let mois: [Compte]
    public let groupes: [Compte]
    public let programmes: [Programme]
    public let programmesVide: String?
    public let exercices: [Choix]
    public let exercice: String?
    public let progression: [Point]
    /// « Meilleure série (kg) », « (répétitions) », « (secondes) ».
    public let mesure: String
    public let progressionVide: String?
    public let niveaux: [NiveauExercice]
    public let niveauxIntro: String
    public let niveauxVide: String?

    public static let titreForce = "Ta force"
    public static let titreRecords = "Records personnels"
    public static let titreNiveaux = "Niveau de force"
    public static let titreMois = "Séances par mois"
    public static let titreGroupes = "Séances par groupe musculaire"
    public static let titreProgrammes = "Par programme"
    public static let titreProgression = "Progression par exercice"
    public static let legendeForce = "1RM estimé : la charge que tu pourrais soulever une fois, calculée sur tes séries."
    /// Sans exercice suivi, ou sans point à tracer.
    public static let progressionAucun = "Aucun exercice pratiqué pour l'instant."
}

extension Carnet {
    /// `toLocaleString('fr-FR')` : un nombre entier, ses milliers séparés par une fine espace insécable.
    static func milliersFr(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 0).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") }

    /// L'ordre alphabétique français de l'appli web (`localeCompare(…, 'fr')`).
    static func avantFr(_ a: String, _ b: String) -> Bool { a.compare(b, options: [], range: nil, locale: Locale(identifier: "fr")) == .orderedAscending }

    /// Une évolution écrite avec sa flèche : « ↗ +3 », « ↘ −2 » — rien si elle est nulle.
    private static func fleche(_ d: Double, unite: String = "") -> (texte: String, sens: String) {
        if d == 0 { return ("", "") }
        return ((d > 0 ? "↗ +" : "↘ −") + JSONValeur.chaineJS(abs(d)) + unite, d > 0 ? "hausse" : "baisse")
    }

    /// L'évolution moyenne du 1RM estimé, exercice par exercice, entre la période d'avant et celle-ci : seuls les
    /// exercices faits dans les deux comptent (`evolutionForce`). Rien sans de quoi comparer.
    func evolutionForce(_ seances: [JSONValeur], _ avant: [JSONValeur]?) -> (pct: Double, n: Int)? {
        guard let avant, !avant.isEmpty, !seances.isEmpty else { return nil }
        var ids: [JSONValeur] = []
        for h in seances { for e in Carnet.exercices(h) { if let id = e["exerciceId"], !ids.contains(id) { ids.append(id) } } }
        let parts: [Double] = ids.compactMap { id in
            guard let b = meilleur(id, dans: seances), let a = meilleur(id, dans: avant), a.valeur > 0 else { return nil }
            let v = (b.valeur - a.valeur) / a.valeur
            return abs(v) < 0.5 ? v : nil
        }
        if parts.isEmpty { return nil }
        return (parts.reduce(0, +) / Double(parts.count), parts.count)
    }

    /// « +4 % », « −2 % », « 0 % » : l'évolution de la force, ou « — ».
    static func texteForce(_ f: (pct: Double, n: Int)?) -> String {
        guard let f else { return "—" }
        let p = MathJS.arrondi(f.pct * 100)
        return (p > 0 ? "+" : p < 0 ? "−" : "") + JSONValeur.chaineJS(abs(p)) + " %"
    }

    /// Les séances d'une période, et celles de la période d'avant (de même durée ; rien pour « Tout », dont le début est
    /// « 0000-01-01 »).
    func seancesPeriode(debut: String, fin: String) -> (seances: [JSONValeur], avant: [JSONValeur]?) {
        func dans(_ a: String, _ z: String) -> [JSONValeur] {
            historique.filter { h in
                let d = h["date"]?.chaineJS ?? "undefined"
                return !MathJS.avant(d, a) && !MathJS.avant(z, d)
            }
        }
        var avant: [JSONValeur]?
        if MathJS.avant("0001", debut) {
            let jours = (Jours.ecart(de: debut, a: fin) ?? 0) + 1
            avant = dans(Jours.decaler(debut, -jours), Jours.decaler(debut, -1))
        }
        return (dans(debut, fin), avant)
    }

    /// Progrès › Muscu sur une période. `debut`, `fin` : les jours de la période (`debut` vaut « 0000-01-01 » pour
    /// « Tout ») ; `exercice` : celui dont la progression est suivie (le premier de la liste s'il n'a pas de séance
    /// sur la période) ; `poidsCorps` : le dernier poids connu, pour le niveau de force.
    public func progresMuscu(debut: String, fin: String, exercice voulu: String? = nil, poidsCorps: Double, aujourdHui: String) -> ProgresMuscu {
        func js(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        func fr(_ x: Double, _ decimales: Int = 1) -> String { JSONValeur.nombreFr(x, decimales: decimales) }
        let (seances, avant) = seancesPeriode(debut: debut, fin: fin)

        // Les trois chiffres de la période.
        let volume = seances.reduce(0.0) { $0 + Carnet.volume($1) }, volumeAvant = (avant ?? []).reduce(0.0) { $0 + Carnet.volume($1) }
        var evSeances = (texte: "", sens: ""), evVolume = (texte: "", sens: "")
        if let avant { evSeances = Carnet.fleche(Double(seances.count - avant.count)) }
        if avant != nil && volumeAvant > 0 { evVolume = Carnet.fleche(MathJS.arrondi((volume - volumeAvant) / volumeAvant * 100), unite: " %") }
        let f = evolutionForce(seances, avant)
        let cles = [
            ProgresMuscu.Cle(titre: "Séances", valeur: String(seances.count), evolution: evSeances.texte, sens: evSeances.sens),
            ProgresMuscu.Cle(titre: "Volume", valeur: volume >= 1000 ? fr(MathJS.arrondi(volume / 100) / 10) + " t" : Carnet.milliersFr(MathJS.arrondi(volume)) + " kg",
                             evolution: evVolume.texte, sens: evVolume.sens),
            ProgresMuscu.Cle(titre: "Force", valeur: Carnet.texteForce(f), evolution: f != nil ? "1RM est. moyen" : "à comparer", sens: f.map { $0.pct >= 0 ? "hausse" : "baisse" } ?? "eq")
        ]

        // Ta force : les quatre exercices les plus pratiqués qui ont une série mesurable.
        var force: [ProgresMuscu.Mouvement] = [], forceVide: String?
        var frequence: [String: Int] = [:], vus: [String] = []
        for h in seances {
            var dejaVus = Set<String>()
            for e in Carnet.exercices(h) where Carnet.series(e).contains(where: Carnet.fait) {
                let id = MathJS.cle(e["exerciceId"])
                if dejaVus.insert(id).inserted {
                    if frequence[id] == nil { vus.append(id) }
                    frequence[id, default: 0] += 1
                }
            }
        }
        let pratiques = MathJS.ordreDesCles(vus).enumerated().sorted { a, z in
            let fa = frequence[a.element] ?? 0, fz = frequence[z.element] ?? 0
            return fa != fz ? fa > fz : a.offset < z.offset
        }.map(\.element)
        if pratiques.isEmpty {
            forceVide = "Aucune séance de musculation sur la période. Ta force exercice par exercice apparaîtra ici."
        } else {
            // Les séances de la plus ancienne à la plus récente (à date égale, l'ordre de l'historique).
            let chrono = seances.enumerated().sorted { a, z in
                let da = a.element["date"]?.chaineJS ?? "undefined", dz = z.element["date"]?.chaineJS ?? "undefined"
                return da != dz ? MathJS.avant(da, dz) : a.offset < z.offset
            }.map(\.element)
            for id in pratiques {
                guard let best = meilleur(.texte(id), dans: seances) else { continue }
                let exo = trouver(.texte(id)), aPart = Mesure(exo).aPart
                let parSeance = chrono.compactMap { meilleur(.texte(id), dans: [$0]) }
                let ref: Meilleur? = avant.map { !$0.isEmpty } == true ? meilleur(.texte(id), dans: avant) : (parSeance.count > 1 ? parSeance[0] : nil)
                let pct: Double? = ref.flatMap { $0.valeur > 0 ? MathJS.arrondi((best.valeur - $0.valeur) / $0.valeur * 100) : nil }
                let evolution = pct.map { ($0 > 0 ? "↗ +" : $0 < 0 ? "↘ −" : "= ") + js(abs($0)) + " %" } ?? ""
                force.append(ProgresMuscu.Mouvement(
                    id: id, nom: exo?.nom ?? id,
                    serie: "meilleure série " + (aPart ? Series.texte(exo, poids: best.poids, reps: best.reps) : "\(fr(MathJS.nombre(best.poids))) kg × \(MathJS.cle(best.reps))"),
                    valeur: aPart ? "" : fr(MathJS.arrondi(best.valeur), 0) + " kg", evolution: evolution,
                    sens: pct.map { $0 > 0 ? "bon" : $0 < 0 ? "mauvais" : "" } ?? "", courbe: parSeance.map(\.valeur)))
                if force.count == 4 { break }
            }
            if force.isEmpty { forceVide = "Tes séries sont cochées sans charge ni répétitions. Note-les pendant la séance : ta force exercice par exercice apparaîtra ici." }
        }

        // Les records : la meilleure série de chaque exercice (les 20 plus pratiqués).
        struct Entree { var frequence = 0; var record: (poids: Double, reps: Double, v: Double)?; var aPart: Bool?; var exo: Exercice? }
        var entrees: [String: Entree] = [:], ordreEntrees: [String] = []
        for h in seances {
            for e in Carnet.exercices(h) {
                let id = MathJS.cle(e["exerciceId"])
                if entrees[id] == nil { entrees[id] = Entree(); ordreEntrees.append(id) }
                var entree = entrees[id]!
                entree.frequence += 1
                if entree.aPart == nil { entree.exo = trouver(e["exerciceId"]); entree.aPart = Mesure(entree.exo).aPart }
                for s in Carnet.series(e) where Carnet.fait(s) {
                    let poids = MathJS.nombre(s["poids"], ou: 0), reps = MathJS.nombre(s["reps"], ou: 0)
                    if entree.aPart == true {
                        let v = Series.valeur(entree.exo, poids: s["poids"], reps: s["reps"])
                        if v > 0 && (entree.record == nil || v > entree.record!.v) { entree.record = (poids, reps, v) }
                    } else if entree.record == nil || poids > entree.record!.poids {
                        entree.record = (poids, reps, 0)
                    }
                }
                entrees[id] = entree
            }
        }
        let classes = ordreEntrees.enumerated().filter { entrees[$0.element]?.record != nil }.sorted { a, z in
            let fa = entrees[a.element]?.frequence ?? 0, fz = entrees[z.element]?.frequence ?? 0
            return fa != fz ? fa > fz : a.offset < z.offset
        }.prefix(20).map(\.element)
        let records: [ProgresMuscu.Record] = classes.compactMap { id in
            guard let entree = entrees[id], let r = entree.record else { return nil }
            let valeur = entree.aPart == true ? Series.texte(entree.exo, poids: .nombre(r.poids), reps: .nombre(r.reps)) : "\(fr(r.poids)) kg × \(js(r.reps))"
            return ProgresMuscu.Record(id: id, nom: entree.exo?.nom ?? "Exercice supprimé", valeur: valeur)
        }

        // Les séances par mois : un mois par mois calendaire de la période, les douze plus récents.
        func indexMois(_ jour: String) -> Int { Jours.numero(String(jour.prefix(7)) + "-01").map { Jours.civil($0) }.map { $0.0 * 12 + $0.1 - 1 } ?? 0 }
        let finMois = indexMois(fin), debutMois = indexMois(debut)
        let premierMois = max(debutMois, finMois - 11)
        let mois: [ProgresMuscu.Compte] = (premierMois...max(premierMois, finMois)).map { i in
            let annee = i / 12, m = i % 12 + 1
            let cle = String(format: "%04d-%02d", annee, m)
            let n = seances.filter { ($0["date"]?.chaineJS ?? "undefined").prefix(7) == cle }.count
            return ProgresMuscu.Compte(id: cle, etiquette: DatesFr.moisCourts[m - 1] + " " + String(format: "%02d", annee % 100), n: n)
        }

        // Les séances par groupe : combien de séances ont travaillé chaque groupe.
        var parGroupe: [String: Int] = [:]
        for h in seances {
            var vus = Set<String>()
            for e in Carnet.exercices(h) { if let g = trouver(e["exerciceId"])?.groupe { vus.insert(g) } }
            for g in vus { parGroupe[g, default: 0] += 1 }
        }
        let groupes: [ProgresMuscu.Compte] = Bibliotheque.groupes.filter { (parGroupe[$0.cle] ?? 0) > 0 }.map { ProgresMuscu.Compte(id: $0.cle, etiquette: $0.nom, n: parGroupe[$0.cle] ?? 0) }

        // Les programmes : les séances regroupées par programme (ou « Séance libre »), le plus fait d'abord.
        var ensembles: [String: (nom: String, seances: [JSONValeur])] = [:], ordreEnsembles: [String] = []
        for h in seances {
            let cle = MathJS.vrai(h["programmeId"]) ? MathJS.cle(h["programmeId"]) : "libre:" + MathJS.cle(h["programmeNom"])
            if ensembles[cle] == nil {
                ensembles[cle] = (MathJS.vrai(h["programmeNom"]) ? MathJS.cle(h["programmeNom"]) : "Séance libre", [])
                ordreEnsembles.append(cle)
            }
            ensembles[cle]?.seances.append(h)
        }
        let programmes: [ProgresMuscu.Programme] = ordreEnsembles.enumerated().sorted { a, z in
            let na = ensembles[a.element]?.seances.count ?? 0, nz = ensembles[z.element]?.seances.count ?? 0
            return na != nz ? na > nz : a.offset < z.offset
        }.compactMap { _, cle in
            guard let g = ensembles[cle] else { return nil }
            let n = Double(g.seances.count)
            let volumeMoyen = g.seances.reduce(0.0) { $0 + Carnet.volume($1) } / n
            let dureeMoyenne = g.seances.reduce(0.0) { $0 + (MathJS.vrai($1["dureeMin"]) ? MathJS.nombre($1["dureeMin"]) : 0) } / n
            let derniere = g.seances[0]["date"]?.chaineJS ?? "undefined"
            let proche = DatesFr.proche(derniere, aujourdHui: aujourdHui)
            return ProgresMuscu.Programme(id: cle, nom: g.nom, fois: "\(g.seances.count) fois",
                                          meta: "Dernière fois \(proche) · volume moyen \(Carnet.milliersFr(MathJS.arrondi(volumeMoyen))) kg · durée moyenne \(js(MathJS.arrondi(dureeMoyenne))) min",
                                          rangDerniere: historique.firstIndex(of: g.seances[0]) ?? 0,
                                          surtitre: "Fait \(g.seances.count) fois", sous: "Dernière fois " + proche.lowercased(),
                                          puces: ["≈ \(JSONValeur.nombreFr(MathJS.arrondi(volumeMoyen), decimales: 0)) kg / séance", "\(js(MathJS.arrondi(dureeMoyenne))) min en moyenne"],
                                          noteDerniere: "Dernière séance · " + proche)
        }

        // La progression d'un exercice : sa meilleure série de chaque séance où il apparaît.
        var ids: [String] = []
        for h in seances { for e in Carnet.exercices(h) { let id = MathJS.cle(e["exerciceId"]); if !ids.contains(id) { ids.append(id) } } }
        func nomHistorique(_ id: String) -> String {
            if let exo = trouver(.texte(id)) { return exo.nom }
            for h in seances { if let e = Carnet.exercices(h).first(where: { MathJS.cle($0["exerciceId"]) == id }) { return MathJS.cle(e["nom"]) } }
            return "Exercice"
        }
        let choix: [ProgresMuscu.Choix] = ids.map { ProgresMuscu.Choix(id: $0, nom: nomHistorique($0)) }.enumerated().sorted { a, z in
            Carnet.avantFr(a.element.nom, z.element.nom) || (!Carnet.avantFr(z.element.nom, a.element.nom) && a.offset < z.offset)
        }.map(\.element)
        // D'office, l'exercice le plus pratiqué de la période (dans l'app) ; le premier de la liste, sinon.
        var plusPratique: String?
        if Regles.natives {
            var fois: [String: Int] = [:]
            for h in seances { for e in Carnet.exercices(h) where Carnet.series(e).contains(where: Carnet.fait) { fois[MathJS.cle(e["exerciceId"]), default: 0] += 1 } }
            for id in ids where (fois[id] ?? 0) > (plusPratique.flatMap { fois[$0] } ?? 0) { plusPratique = id }
        }
        let suivi = voulu.flatMap { v in choix.contains { $0.id == v } ? v : nil } ?? plusPratique ?? choix.first?.id
        var progression: [ProgresMuscu.Point] = [], mesureNom = "Meilleure série (kg)"
        if let suivi {
            let exo = trouver(.texte(suivi)), m = Mesure(exo)
            if m.aPart { mesureNom = m.temps ? "Meilleure série (secondes)" : "Meilleure série (répétitions)" } else if Regles.natives { mesureNom = "1RM estimé (kg)" }
            var points: [(jour: String, valeur: Double)] = []
            for h in seances {
                guard let e = Carnet.exercices(h).first(where: { MathJS.cle($0["exerciceId"]) == suivi }) else { continue }
                // Dans l'app, le 1RM estimé : une répétition de plus à la même charge se voit aussi.
                let en1RM = Regles.natives && !m.aPart
                let maximum = Carnet.series(e).reduce(0.0) { (maxi: Double, s: JSONValeur) -> Double in
                    let charge = MathJS.nombre(s["poids"]), reps = MathJS.nombre(s["reps"])
                    let p: Double = en1RM ? MathJS.arrondi(Series.unRm(charge, reps) * 10) / 10 : (m.aPart ? reps : charge)
                    return Carnet.fait(s) && p > 0 ? JSONValeur.maxJS(maxi, p) : maxi
                }
                if maximum > 0 { points.append((h["date"]?.chaineJS ?? "undefined", maximum)) }
            }
            let tries = points.enumerated().sorted { a, z in a.element.jour != z.element.jour ? MathJS.avant(a.element.jour, z.element.jour) : a.offset < z.offset }.map(\.element)
            progression = tries.enumerated().map { ProgresMuscu.Point(id: $0, jour: $1.jour, etiquette: DatesFr.proche($1.jour, aujourdHui: aujourdHui), valeur: $1.valeur) }
        }

        // Le niveau de force : les grands mouvements faits, du plus haut sur la jauge au plus bas (tout l'historique).
        var faits: [String] = []
        for h in historique {
            for e in Carnet.exercices(h) where Carnet.series(e).contains(where: Carnet.fait) {
                let id = MathJS.cle(e["exerciceId"])
                if !faits.contains(id) { faits.append(id) }
            }
        }
        let jauges: [(id: String, nom: String, niveau: Niveau)] = faits.filter { NiveauForce.parExercice[$0] != nil }.compactMap { id in
            guard let exo = trouver(.texte(id)), let n = niveauForce(id, poidsCorps: poidsCorps), n.best != nil else { return nil }
            return (id, exo.nom, n)
        }
        let niveaux = jauges.enumerated().sorted { a, z in
            let pa = a.element.niveau.position ?? 0, pz = z.element.niveau.position ?? 0
            return pa != pz ? pa > pz : a.offset < z.offset
        }.map { ProgresMuscu.NiveauExercice(id: $0.element.id, nom: $0.element.nom, jauge: jauge($0.element.niveau, aujourdHui: aujourdHui)) }
        let intro = "Ton meilleur 1RM estimé (formule d'Epley) rapporté à ton poids de corps (\(fr(poidsCorps)) kg, \(profil["gender"] == .texte("f") ? "repères femmes" : "repères hommes")), comparé à des standards de force publiés. Pour les haltères, le poids compté est celui d'un seul haltère."

        return ProgresMuscu(cles: cles, force: force, forceVide: forceVide, records: records, recordsVide: records.isEmpty ? "Pas encore de record enregistré." : nil,
                            mois: mois, groupes: groupes, programmes: programmes, programmesVide: seances.isEmpty ? "Pas encore de séance enregistrée." : nil,
                            exercices: choix, exercice: suivi, progression: progression, mesure: mesureNom, progressionVide: progression.isEmpty ? ProgresMuscu.progressionAucun : nil,
                            niveaux: niveaux, niveauxIntro: intro,
                            niveauxVide: faits.contains { NiveauForce.parExercice[$0] != nil } ? nil : "Note une série d'un grand mouvement (développé couché, squat, soulevé de terre…) pour te situer.")
    }
}
