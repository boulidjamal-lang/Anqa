import Foundation

/// Le carnet d'entraînement d'un compte, tel qu'on le lit : ses programmes, ses séances passées (la plus récente en
/// tête), la bibliothèque d'exercices. Les mêmes lectures que l'appli web, fonction par fonction.
public struct Carnet: Sendable {
    public let programmes: [JSONValeur]
    public let historique: [JSONValeur]
    public let profil: [String: JSONValeur]
    public let biblio: Bibliotheque

    public init(programmes: [JSONValeur], historique: [JSONValeur], profil: [String: JSONValeur], biblio: Bibliotheque) {
        self.programmes = programmes
        self.historique = historique
        self.profil = profil
        self.biblio = biblio
    }

    public init(coffre: Coffre, biblio: Bibliotheque? = nil) {
        self.init(programmes: coffre.programmes, historique: coffre.seances, profil: coffre.profil,
                  biblio: biblio ?? Bibliotheque(perso: coffre.exercicesPerso, communaute: coffre.communaute, corrections: coffre.corrections))
    }

    static func exercices(_ seance: JSONValeur) -> [JSONValeur] { seance["exercices"]?.liste ?? [] }
    static func series(_ exercice: JSONValeur) -> [JSONValeur] { exercice["series"]?.liste ?? [] }
    static func fait(_ serie: JSONValeur) -> Bool { MathJS.vrai(serie["fait"]) }

    public func trouver(_ exerciceId: JSONValeur?) -> Exercice? { biblio.trouver(exerciceId?.texte) }

    /// Le nom d'un exercice tel qu'il s'affiche (`libelleExerciceHistorique`).
    public func nom(_ exercice: JSONValeur) -> String {
        if let exo = trouver(exercice["exerciceId"]) { return exo.nom }
        return MathJS.vrai(exercice["nom"]) ? (exercice["nom"]?.chaineJS ?? "Exercice") : "Exercice"
    }

    // MARK: La dernière fois

    public struct Perf: Equatable, Sendable {
        public let date: JSONValeur?
        public let series: [JSONValeur]
        /// La plage visée ce jour-là, ou `null`.
        public let plage: JSONValeur
    }

    /// La dernière fois que cet exercice a été pratiqué — au moins une série cochée — tous programmes confondus
    /// (`dernierePerfExercice`).
    public func dernierePerf(_ exerciceId: JSONValeur?) -> Perf? {
        for h in historique {
            if let exo = Carnet.exercices(h).first(where: { $0["exerciceId"] == exerciceId && Carnet.series($0).contains(where: Carnet.fait) }) {
                return Perf(date: h["date"], series: Carnet.series(exo), plage: MathJS.vrai(exo["plage"]) ? exo["plage"]! : .nul)
            }
        }
        return nil
    }

    /// La dernière séance faite avec ce programme (`dernierePerfProgramme`).
    public func derniereSeance(programme id: JSONValeur?) -> JSONValeur? {
        historique.first { $0["programmeId"] == id }
    }

    /// La dernière note laissée sur cet exercice (`derniereNoteExercice`).
    public func derniereNote(_ exerciceId: JSONValeur?) -> (date: JSONValeur?, texte: String)? {
        for h in historique {
            if let e = Carnet.exercices(h).first(where: { $0["exerciceId"] == exerciceId && MathJS.vrai($0["notes"]) }) { return (h["date"], e["notes"]?.chaineJS ?? "") }
        }
        return nil
    }

    // MARK: Records

    public struct Meilleur: Equatable, Sendable {
        public let valeur: Double
        public let poids: JSONValeur?
        public let reps: JSONValeur?
        public let date: JSONValeur?
    }

    /// La meilleure série d'un exercice dans un historique (`meilleur1RM`) : `valeur` est le 1RM estimé en kilos, sauf
    /// pour un exercice sans charge ou au temps, où elle ne sert qu'à comparer.
    public func meilleur(_ exerciceId: JSONValeur?, dans seances: [JSONValeur]? = nil) -> Meilleur? {
        var best: Meilleur?
        let exo = trouver(exerciceId)
        for h in seances ?? historique {
            for e in Carnet.exercices(h) where e["exerciceId"] == exerciceId {
                for s in Carnet.series(e) where Carnet.fait(s) {
                    let v = Series.valeur(exo, poids: s["poids"], reps: s["reps"])
                    if v > 0 && (best == nil || v > best!.valeur) { best = Meilleur(valeur: v, poids: s["poids"], reps: s["reps"], date: h["date"]) }
                }
            }
        }
        return best
    }

    /// Le tonnage d'une séance (`volumeSeance`) : charge × répétitions, toutes séries confondues — dans l'app, celles qui ont
    /// été faites (une séance arrêtée à 3 séries sur 15 comptait les 15).
    public static func volume(_ seance: JSONValeur) -> Double {
        let natif = Regles.natives
        return exercices(seance).reduce(0.0) { v, e in
            v + series(e).reduce(0.0) { t, s in natif && !fait(s) ? t : t + MathJS.nombre(s["poids"], ou: 0) * MathJS.nombre(s["reps"], ou: 0) }
        }
    }

    /// Les chiffres d'un exercice dans une séance (`mesuresExercice`) : seules les séries cochées comptent.
    public struct Chiffres: Equatable, Sendable {
        public var un = 0.0, poids = 0.0, reps = 0.0, vol = 0.0
        public var n = 0
    }

    public static func chiffres(_ exercice: JSONValeur) -> Chiffres {
        var c = Chiffres()
        for x in series(exercice) where fait(x) {
            let p = MathJS.nombre(x["poids"], ou: 0), r = MathJS.nombre(x["reps"], ou: 0)
            c.un = MathJS.max(c.un, Series.unRm(p, r))
            c.poids = MathJS.max(c.poids, p)
            c.reps += r
            c.vol += p * r
            c.n += 1
        }
        return c
    }

    /// L'ordre chronologique d'une séance (`cleChronoSeance`) : son jour, son heure de début quand elle existe, puis sa
    /// place dans l'historique (la plus récente en tête).
    static func cleChrono(_ h: JSONValeur, _ i: Int, _ total: Int) -> String {
        let date = MathJS.vrai(h["date"]) ? (h["date"]?.chaineJS ?? "") : ""
        let debut = MathJS.vrai(h["debut"]) ? (h["debut"]?.chaineJS ?? "0") : "0"
        return date + "|" + Texte.gauche(debut, 15, "0") + "|" + Texte.gauche(String(total - i), 6, "0")
    }

    /// Les records battus par un exercice dans une séance, face à toutes les séances d'avant (`recordsExerciceSeance`) :
    /// « 1RM », « POIDS », « VOL », « RÉPS » — ou « DURÉE », « LEST » pour un exercice au temps ou sans charge. Rien la
    /// première fois : il n'y a rien à battre.
    public func records(seance rang: Int, exercice e: JSONValeur) -> [String] {
        guard historique.indices.contains(rang) else { return [] }
        let total = historique.count, cle = Carnet.cleChrono(historique[rang], rang, total)
        var avant: [JSONValeur] = []
        for (i, x) in historique.enumerated() where i != rang && MathJS.avant(Carnet.cleChrono(x, i, total), cle) {
            for ex in Carnet.exercices(x) where ex["exerciceId"] == e["exerciceId"] { avant.append(ex) }
        }
        if avant.isEmpty { return [] }
        let m = Carnet.chiffres(e)
        if m.n == 0 { return [] }
        let prec = avant.map(Carnet.chiffres)
        func plusHaut(_ lire: (Chiffres) -> Double) -> Double { prec.map(lire).reduce(-.infinity, MathJS.max) }
        var out: [String] = []
        if m.un > 0 && m.un > plusHaut(\.un) { out.append("1RM") }
        if m.poids > 0 && m.poids > plusHaut(\.poids) { out.append("POIDS") }
        if m.vol > 0 && m.vol > plusHaut(\.vol) { out.append("VOL") }
        // Répétitions : plus de répétitions qu'avant à une charge au moins égale.
        let seriesAvant = avant.flatMap { Carnet.series($0).filter(Carnet.fait) }
        let recordReps = Carnet.series(e).contains { x in
            guard Carnet.fait(x) else { return false }
            let p = MathJS.nombre(x["poids"], ou: 0), r = MathJS.nombre(x["reps"], ou: 0)
            let comparables = seriesAvant.filter { MathJS.nombre($0["poids"], ou: 0) >= p }
            return !comparables.isEmpty && r > comparables.map { MathJS.nombre($0["reps"], ou: 0) }.reduce(-.infinity, MathJS.max)
        }
        if recordReps { out.append("RÉPS") }
        // Sans charge ou au temps : ni 1RM ni volume en kilos ; les répétitions deviennent une durée, la charge un lest.
        let mes = Mesure(trouver(e["exerciceId"]))
        if !mes.aPart { return out }
        return out.filter { $0 == "RÉPS" || ($0 == "POIDS" && (!mes.sansCharge || mes.lest)) }
            .map { $0 == "RÉPS" && mes.temps ? "DURÉE" : $0 == "POIDS" && mes.sansCharge ? "LEST" : $0 }
    }

    // MARK: Séries de travail

    public static let rirMaxSerieDeTravail = 5.0

    /// Le repère des séries de travail d'un exercice (`reference1RMExercice`) : le meilleur 1RM estimé des 8 dernières
    /// semaines, séance en cours comprise, hors échauffements.
    public func reference1RM(_ exerciceId: JSONValeur?, jour: String, courants: [JSONValeur] = []) -> Double {
        let debut = Jours.decaler(jour, -56)
        var best = 0.0
        func lire(_ series: [JSONValeur]) {
            for x in series where Carnet.fait(x) && x["technique"] != .texte("echauffement") {
                best = MathJS.max(best, Series.unRm(MathJS.nombre(x["poids"], ou: 0), MathJS.nombre(x["reps"], ou: 0)))
            }
        }
        for h in historique {
            if let d = h["date"]?.texte, MathJS.avant(d, debut) || MathJS.avant(jour, d) { continue }
            for e in Carnet.exercices(h) where e["exerciceId"] == exerciceId { lire(Carnet.series(e)) }
        }
        for e in courants where e["exerciceId"] == exerciceId { lire(Carnet.series(e)) }
        return best
    }

    /// Une série compte-t-elle comme série de travail (`estSerieDeTravail`) ? Pas un échauffement, et pas trop légère
    /// pour avoir été dure : d'après le repère, il ne serait pas resté plus de 5 répétitions en réserve. Le RIR noté
    /// remplace l'estimation.
    public static func estSerieDeTravail(_ x: JSONValeur, repere: Double) -> Bool {
        if !fait(x) || x["technique"] == .texte("echauffement") { return false }
        if x["technique"] == .texte("echec") || x["technique"] == .texte("degressif") { return true }
        if let rir = x["rir"], !rir.estNul, rir != .texte(""), rir.nombreJS.isFinite { return rir.nombreJS <= rirMaxSerieDeTravail }
        let p = MathJS.nombre(x["poids"], ou: 0), r = MathJS.nombre(x["reps"], ou: 0)
        if !(p > 0) || !(r > 0) || !(repere > 0) || p >= repere { return true }
        let repsPossibles = 30 * (repere / p - 1)
        return repsPossibles - r <= rirMaxSerieDeTravail
    }

    /// Les séries de travail d'une liste (`seriesDeTravailBrutes`) : cochées, hors échauffement, avec des répétitions.
    static func seriesDeTravail(_ series: [JSONValeur]) -> [JSONValeur] {
        series.filter { fait($0) && $0["technique"] != .texte("echauffement") && MathJS.nombre($0["reps"]) > 0 }
    }

    // MARK: Du programme à la séance

    /// Le premier nombre d'une cible écrite à l'ancienne (`parseRepsCible`) : « 8-12 » → 8.
    static func repsCible(_ reps: JSONValeur?) -> JSONValeur {
        guard MathJS.vrai(reps), let t = reps?.chaineJS else { return .nul }
        let u = Array(t.unicodeScalars)
        guard let debut = u.firstIndex(where: { $0.value >= 0x30 && $0.value <= 0x39 }) else { return .nul }
        var fin = debut
        while fin < u.count, u[fin].value >= 0x30, u[fin].value <= 0x39 { fin += 1 }
        return .nombre(JSONValeur.nombreDepuisTexte(String(String.UnicodeScalarView(u[debut..<fin]))))
    }

    /// Les séries d'un exercice de programme (`normaliserSeriesProgramme`). Ancien format : un nombre de séries et une
    /// cible commune ; format actuel : une entrée par série, chacune avec son poids et ses répétitions.
    public static func seriesProgramme(_ pe: JSONValeur) -> [JSONValeur] {
        if let l = pe["series"]?.liste { return l }
        let n = MathJS.max(1, MathJS.nombre(pe["series"], ou: 3))
        let cible = repsCible(pe["reps"])
        guard n.isFinite else { return [] }
        return (0..<Int(min(n.rounded(.up), 200))).map { _ in ["poids": .nul, "reps": cible] }
    }

    /// Les exercices liés en blocs (`grouperBlocsExercices`) : un exercice marqué « superset avec le suivant » reste
    /// collé à celui qui le suit. Rend les rangs, bloc par bloc.
    public static func blocs(_ liste: [JSONValeur]) -> [[Int]] { blocs(liste.map { MathJS.vrai($0["supersetSuivant"]) }) }
    public static func blocs(_ lies: [Bool]) -> [[Int]] {
        var blocs: [[Int]] = []
        var i = 0
        while i < lies.count {
            var bloc = [i]
            while lies[i] && i + 1 < lies.count {
                i += 1
                bloc.append(i)
            }
            blocs.append(bloc)
            i += 1
        }
        return blocs
    }

    /// Une série neuve, écrite comme l'appli web l'écrit : une valeur absente (`undefined`) n'est pas notée.
    static func serie(poids: JSONValeur?, reps: JSONValeur?, technique: JSONValeur?) -> JSONValeur {
        var s: [String: JSONValeur] = ["fait": false, "technique": MathJS.vrai(technique) ? technique! : .nul]
        if let poids { s["poids"] = poids }
        if let reps { s["reps"] = reps }
        return .objet(s)
    }

    /// Les séries d'un exercice qu'on ajoute à une séance : celles de la dernière fois, sinon trois séries vides.
    func seriesDeDepart(_ exerciceId: JSONValeur?) -> (series: [JSONValeur], derniere: Perf?) {
        let derniere = dernierePerf(exerciceId)
        if let d = derniere, !d.series.isEmpty {
            return (d.series.map { Carnet.serie(poids: $0["poids"], reps: $0["reps"], technique: $0["technique"]) }, derniere)
        }
        return ((0..<3).map { _ in Carnet.serie(poids: .nul, reps: .nul, technique: nil) }, derniere)
    }

    /// Les exercices d'une séance bâtie d'un programme (`construireExercicesSession`) : les poids et répétitions de la
    /// dernière fois quand l'exercice a déjà été fait — il ne reste qu'à cocher —, sinon les cibles du programme. Tout
    /// est replié, sauf le premier exercice (ou le premier superset).
    public func exercicesDeSeance(_ programme: JSONValeur) -> [JSONValeur] {
        var exercices: [[String: JSONValeur]] = Carnet.exercices(programme).map { pe in
            let exo = trouver(pe["exerciceId"])
            let derniere = dernierePerf(pe["exerciceId"])
            let cibles = Carnet.seriesProgramme(pe)
            let nbSeries = max(1, cibles.count)
            var series: [JSONValeur]
            if let d = derniere, !d.series.isEmpty {
                series = d.series.map { Carnet.serie(poids: $0["poids"], reps: $0["reps"], technique: $0["technique"]) }
                while series.count < nbSeries {
                    let derniereSerie = series[series.count - 1]
                    let cible = series.count < cibles.count ? cibles[series.count] : cibles.last
                    let c = cible.flatMap { $0.estObjetSimple ? $0 : nil }
                    let reps: JSONValeur = c.flatMap { $0["reps"] }.flatMap { $0.estNul ? nil : $0 } ?? Carnet.repsCible(pe["reps"])
                    series.append(Carnet.serie(poids: derniereSerie["poids"], reps: reps, technique: c?["technique"]))
                }
            } else {
                series = cibles.map { Carnet.serie(poids: $0["poids"], reps: $0["reps"], technique: $0["technique"]) }
            }
            var e: [String: JSONValeur] = ["nom": .texte(exo?.nom ?? "Exercice"), "series": .liste(series), "supersetSuivant": .bool(MathJS.vrai(pe["supersetSuivant"])), "replie": true]
            if let id = pe["exerciceId"] { e["exerciceId"] = id }
            for cle in ["plage", "tempo", "repos"] where MathJS.vrai(pe[cle]) { e[cle] = pe[cle] }
            return e
        }
        for ei in Carnet.blocs(exercices.map { MathJS.vrai($0["supersetSuivant"]) }).first ?? [] { exercices[ei]["replie"] = false }
        return exercices.map { .objet($0) }
    }

    /// Les groupes musculaires d'un programme (`groupesProgramme`), dans l'ordre où ils apparaissent, avec le nombre
    /// d'exercices de chacun.
    public func groupes(_ programme: JSONValeur) -> [(groupe: String, n: Int)] {
        var g: [(groupe: String, n: Int)] = []
        for pe in Carnet.exercices(programme) {
            guard let exo = trouver(pe["exerciceId"]), !exo.groupe.isEmpty else { continue }
            if let i = g.firstIndex(where: { $0.groupe == exo.groupe }) { g[i].n += 1 } else { g.append((exo.groupe, 1)) }
        }
        return g
    }

    // MARK: Progression

    /// Une proposition de charge (`suggestionChargeSession`) : la dernière fois, toutes les séries de travail ont atteint
    /// le haut de la plage — ou la première l'a atteint avec de la marge, d'après le RIR noté.
    public struct Suggestion: Equatable, Sendable {
        public let increment: Double
        public let max: Double
        public let parRir: Bool
        public let temps: Bool
    }

    public func suggestion(_ exo: JSONValeur) -> Suggestion? {
        guard let plage = Series.plage(exo["plage"]), !MathJS.vrai(exo["suggestionVue"]) else { return nil }
        let travail = dernierePerf(exo["exerciceId"]).map { Carnet.seriesDeTravail($0.series) } ?? []
        if travail.isEmpty { return nil }
        let toutAuHaut = travail.allSatisfy { MathJS.nombre($0["reps"]) >= plage.max }
        let rirNotes = travail.filter { !Series.vide($0["rir"]) }
        let margeRir = !rirNotes.isEmpty && rirNotes.allSatisfy { MathJS.nombre($0["rir"]) >= 2 }
            && MathJS.nombre(travail[0]["reps"]) >= plage.max && travail.allSatisfy { MathJS.nombre($0["reps"]) >= plage.max - 2 }
        if !toutAuHaut && !margeRir { return nil }
        let complet = trouver(exo["exerciceId"]), mesure = Mesure(complet)
        // Rien à charger (poids du corps sans lest, tenue sans charge) : pas de proposition de kilos.
        if mesure.sansCharge && !travail.contains(where: { MathJS.nombre($0["poids"]) > 0 }) { return nil }
        let inc = Bibliotheque.increment(complet?.materiel ?? "autre", profil: profil)
        if inc == 0 || inc.isNaN { return nil }
        return Suggestion(increment: inc, max: plage.max, parRir: !toutAuHaut, temps: mesure.temps)
    }

    /// Le repos visé par défaut, en secondes : celui du profil, sinon 90 s.
    public var reposDefaut: Double { MathJS.nombre(profil["reposDefaut"], ou: 90) }
    /// Le RIR est-il demandé après chaque série de travail (`rirDemandeActif`) ? Oui, sauf réglage contraire.
    public var rirDemande: Bool { profil["demanderRir"] != .bool(false) }
}
