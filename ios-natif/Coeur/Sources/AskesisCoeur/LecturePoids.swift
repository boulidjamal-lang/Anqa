import Foundation

/// Le poids tel qu'on peut s'y fier : la ligne qui suit toutes les pesées, son rythme, d'où l'on est parti, et ce qui n'a pas l'air vrai.
/// Une seule lecture pour toute l'app : la page Progrès, son détail, le coach et Hector disent la même chose.
///
/// Mesuré sur des personnes simulées (eau du corps, cycle, pesées oubliées) : avant quatre semaines de pesées, le rythme se trompe de
/// verdict une fois sur deux ; sur six semaines, l'erreur est de moins de 100 g par semaine, et la date d'arrivée ne bouge presque plus.
struct LecturePoids {
    enum Rythme: Equatable {
        /// Pas assez de pesées ; il en faudra encore pendant tant de jours.
        case inconnu(jours: Int)
        /// Deux semaines : une première idée, en kg par semaine.
        case aConfirmer(Double)
        /// Quatre semaines : on peut s'y fier.
        case connu(Double)
    }

    /// Plusieurs kilos d'un coup, et trop peu de pesées depuis pour y croire.
    struct Saut: Equatable {
        let avant: Double
        let jourAvant: String
        let apres: Double
        let jours: Int
    }

    /// Au-delà de tant de jours sans pesée, le poids n'est plus à jour ; la fenêtre du rythme ; à partir de quand il se dit, puis se croit.
    static let recent = 14, fenetre = 42, essai = 14, verdict = 28
    /// Un écart que le corps ne fait pas tout seul d'un jour à l'autre.
    private static let ecartMax = 2.5

    /// Le poids au bout de la ligne ; rien sans pesée.
    private(set) var actuel: Double?
    /// Le jour de la dernière pesée, et il y a combien de jours.
    private(set) var dernier = ""
    private(set) var age = 0
    /// Depuis combien de jours la ligne court, et ce qu'elle a fait depuis.
    private(set) var recul = 0
    private(set) var depuisDebut = 0.0
    private(set) var rythme = Rythme.inconnu(jours: LecturePoids.verdict)
    private(set) var saut: Saut?
    /// La dernière pesée, trop loin des autres pour être prise.
    private(set) var ecartee: Double?
    /// Le poids au départ : le plus loin du but, depuis la dernière fois qu'on y était.
    private(set) var depart: Double?
    /// Il y a combien de jours on était au but pour la dernière fois ; et si on l'a déjà dépassé.
    private(set) var auBut: Int?
    private(set) var passe = false
    /// La ligne, un poids par jour depuis `premier` ; les pesées qu'elle a gardées.
    private(set) var premier = ""
    private(set) var ligne: [Double?] = []
    private(set) var gardees: [Double?] = []

    /// Le rythme quand on peut s'y fier, en kg par semaine.
    var connu: Double? {
        if case .connu(let r) = rythme { return r }
        return nil
    }

    /// La pesée du jour de rang `i` (compté depuis `premier`), si elle compte : pas celle de quelqu'un d'autre, ni une faute de frappe loin
    /// de la ligne.
    func pesee(_ i: Int) -> Double? {
        guard gardees.indices.contains(i), let w = gardees[i] else { return nil }
        return ligne[i].map { abs(w - $0) > LecturePoids.ecartMax } ?? false ? nil : w
    }

    /// `pesees` : le poids noté chaque jour où il l'a été. `but` : le poids visé. `descend` : la personne veut perdre (vrai), prendre
    /// (faux), ou tenir (rien) ; c'est ce qui dit de quel côté du but elle est partie.
    init(pesees: [(jour: String, poids: Double)], aujourdHui: String, but: Double? = nil, descend: Bool? = nil) {
        let notees = pesees.filter { Jours.numero($0.jour) != nil && !MathJS.avant(aujourdHui, $0.jour) }.sorted { MathJS.avant($0.jour, $1.jour) }
        guard let debutNotees = notees.first, let derniere = notees.last, let n = Jours.ecart(de: debutNotees.jour, a: derniere.jour) else { return }
        premier = debutNotees.jour
        dernier = derniere.jour
        age = Jours.ecart(de: dernier, a: aujourdHui) ?? 0
        var v = [Double?](repeating: nil, count: n + 1)
        for p in notees { if let i = Jours.ecart(de: premier, a: p.jour) { v[i] = p.poids } }

        var l = Tendance.lisser(v), debuts = LecturePoids.debuts(l)
        // Deux ou trois pesées très loin des autres, puis le poids d'avant revient : quelqu'un d'autre sur la balance. Elles ne comptent pas.
        while let intrus = LecturePoids.intrus(v, l, debuts) {
            for i in intrus { v[i] = nil }
            l = Tendance.lisser(v)
            debuts = LecturePoids.debuts(l)
        }
        ligne = l
        gardees = v

        guard let debut = debuts.last, let bout = l[n] else {
            // Une pesée toute seule : la première, la première depuis un mois, ou une pesée très loin des autres.
            actuel = derniere.poids
            depart = derniere.poids
            if let i = v[..<n].lastIndex(where: { $0 != nil }), let x = l[..<n].last(where: { $0 != nil }) ?? v[i] {
                if n - i <= 30 && abs(derniere.poids - x) > LecturePoids.ecartMax {
                    saut = Saut(avant: x, jourAvant: Jours.decaler(premier, i), apres: derniere.poids, jours: n - i)
                } else if let but, (x > but) == (derniere.poids > but), abs(x - but) > abs(derniere.poids - but) {
                    depart = x
                }
            }
            return
        }
        actuel = bout
        // Une seule pesée très loin des autres : la ligne la laisse de côté.
        if abs(derniere.poids - bout) > LecturePoids.ecartMax { ecartee = derniere.poids }
        recul = n - debut
        depuisDebut = bout - (l[debut] ?? bout)
        // Une ligne neuve, moins d'un mois après l'autre et trop loin d'elle : on n'y croit qu'après une semaine et quatre pesées.
        let combien = v[debut...n].filter { $0 != nil }.count
        if debut > 0, recul < 7 || combien < 4, let i = v[..<debut].lastIndex(where: { $0 != nil }), debut - i <= 30,
           let x = l[..<debut].last(where: { $0 != nil }) ?? nil, abs(x - (l[debut] ?? x)) > LecturePoids.ecartMax {
            saut = Saut(avant: x, jourAvant: Jours.decaler(premier, i), apres: bout, jours: debut - i)
        }
        // Les six semaines se comptent depuis la dernière pesée : le rythme ne bouge pas d'un jour sans pesée à l'autre.
        let de = Swift.max(debut, n - LecturePoids.fenetre + 1)
        if recul >= LecturePoids.essai, v[de...n].filter({ $0 != nil }).count >= 3, let a = l[de] {
            let r = (bout - a) / Double(Swift.max(n - de, 6)) * 7
            rythme = recul >= LecturePoids.verdict ? .connu(r) : .aConfirmer(r)
        } else {
            rythme = .inconnu(jours: Swift.max(1, LecturePoids.verdict - recul))
        }
        guard let but else {
            depart = l[debut]
            return
        }
        lireLeDepart(bout, but: but, descend: descend)
    }

    /// Une nouvelle ligne commence après trente jours sans pesée, ou quand le poids a sauté de plusieurs kilos.
    private static func debuts(_ l: [Double?]) -> [Int] {
        l.indices.filter { i in
            guard let x = l[i] else { return false }
            return i == 0 || l[i - 1].map { abs(x - $0) > ecartMax } ?? true
        }
    }

    /// Une ligne de trois pesées au plus, très loin de celle d'avant, quand celle d'après revient auprès d'elle.
    private static func intrus(_ v: [Double?], _ l: [Double?], _ debuts: [Int]) -> [Int]? {
        for k in debuts.indices.dropFirst().dropLast() {
            let ici = (debuts[k]..<debuts[k + 1]).filter { v[$0] != nil }
            guard !ici.isEmpty, ici.count < 4, let avant = l[..<debuts[k]].last(where: { $0 != nil }) ?? nil, let x = l[debuts[k]], let apres = l[debuts[k + 1]] else { continue }
            if abs(x - avant) > ecartMax && abs(apres - avant) < abs(x - avant) / 2 { return ici }
        }
        return nil
    }

    /// Le départ : le poids le plus loin du but, depuis la dernière fois qu'on y était. Un petit écart après l'avoir atteint ne fait pas
    /// repartir de zéro : c'est encore le même effort.
    private mutating func lireLeDepart(_ bout: Double, but: Double, descend: Bool?) {
        let n = ligne.count - 1, venait = descend.map { $0 ? 1.0 : -1.0 } ?? 1
        // Un peu au-delà du but : le départ est du côté d'où l'on vient.
        let dela = descend.map { $0 ? bout < but : bout > but } ?? false
        let vient = dela && ligne.contains { x in x.map { ($0 - but) * venait > 0.3 } ?? false }
        let cote = vient ? venait : bout >= but ? 1.0 : -1.0
        func loin(_ i: Int) -> Double? { ligne[i].map { ($0 - but) * cote } }
        auBut = (0...n).last { loin($0).map { $0 <= 0.3 } ?? false }.map { n - $0 }
        passe = (0...n).contains { loin($0).map { $0 < -0.3 } ?? false }
        var i = n, effort = 0.0
        if vient { while i >= 0, loin(i).map({ $0 <= 0.3 }) ?? true { i -= 1 } }
        while i >= 0 {
            // L'effort en cours…
            while i >= 0, loin(i).map({ $0 > 0.3 }) ?? true {
                effort = Swift.max(effort, loin(i) ?? 0)
                i -= 1
            }
            if effort >= 2.5 { break }
            // … ou, tout près du but, celui qui y avait mené, s'il venait du même côté.
            while i >= 0, loin(i).map({ $0 <= 0.3 && $0 > -2.5 }) ?? true { i -= 1 }
            if i < 0 || (loin(i) ?? 0) <= 0.3 { break }
        }
        depart = but + cote * effort
    }
}

extension Calculs {
    /// Les pesées notées, du premier jour à aujourd'hui (celles d'un corps possible).
    var peseesNotees: [(jour: String, poids: Double)] {
        jours.compactMap { d in Calculs.poidsNote(journees[d]?["weight"]).map { (d, $0) } }
    }

    /// Le poids visé, s'il est possible, à cent grammes près.
    var poidsViseSur: Double? { Calculs.poidsNote(profil["poidsVise"]).map { MathJS.arrondi($0 * 10) / 10 } }

    /// L'objectif en vigueur : « seche », « masse », « maintien » ou « recomposition ».
    var objectifEnVigueur: String {
        let o = dernierObjectifConnu(aujourdHui).texte ?? ""
        return ["seche", "masse", "maintien", "recomposition"].contains(o) ? o : "maintien"
    }

    func lecturePoids() -> LecturePoids {
        let o = objectifEnVigueur
        return LecturePoids(pesees: peseesNotees, aujourdHui: aujourdHui, but: poidsViseSur, descend: o == "seche" ? true : o == "masse" ? false : nil)
    }
}
