import Foundation

/// La tendance du poids, aux règles de l'app. La moyenne des 7 derniers jours arrive en retard : quand on perd, elle passe au-dessus
/// de toutes les pesées. Ici, un filtre suit le poids et son rythme jour après jour, puis se relit à l'envers : chaque jour
/// s'appuie sur les pesées d'avant et d'après. Réglé sur 400 personnes simulées (eau du corps, paliers, jours oubliés) : deux fois
/// moins de retard au bout de la ligne, une erreur deux fois plus petite au milieu, et moins de sauts d'un jour à l'autre.
enum Tendance {
    /// Ce qu'une pesée peut dire de faux ; ce que le poids fait tout seul en un jour (kg) ; ce dont le rythme peut changer en un jour, et
    /// ce qu'il peut être au départ (kg par jour).
    private static let pesee = 0.9, jour = 0.05, virage = 0.01, depart = 0.1
    /// Au-delà de tant de jours sans pesée, une nouvelle ligne commence ; après la dernière pesée, elle tient encore six jours.
    private static let trou = 30, apres = 6
    /// Une pesée trop loin de ce qu'on attend n'est pas prise (la balance d'un autre, une faute de frappe) ; à la troisième de
    /// suite, c'est le poids qui a changé : la ligne repart de là.
    private static let ecart = 3.0, refus = 3

    private struct Etat {
        var a = 0.0, b = 0.0                       // le poids, son rythme
        var aa = 0.0, ab = 0.0, bb = 0.0           // ce qu'on ne sait pas d'eux
    }

    /// Une valeur par jour, de la première à la dernière pesée d'une même ligne ; rien là où une seule pesée est connue.
    static func lisser(_ valeurs: [Double?]) -> [Double?] {
        var sortie = [Double?](repeating: nil, count: valeurs.count)
        var i = 0
        while let debut = valeurs[i...].firstIndex(where: { $0 != nil }) {
            i = suivre(valeurs, depuis: debut, dans: &sortie)
        }
        return sortie
    }

    /// Une ligne, depuis sa première pesée. Rend le jour où chercher la suivante.
    private static func suivre(_ valeurs: [Double?], depuis debut: Int, dans sortie: inout [Double?]) -> Int {
        var filtre = [Etat(a: valeurs[debut] ?? 0, aa: pesee * pesee, bb: depart * depart)]
        var prevu = filtre
        var derniere = debut, prises = 1, refusees: [Int] = []
        var i = debut + 1, suite = valeurs.count
        while i < valeurs.count {
            if i - (refusees.last ?? derniere) > trou { suite = refusees.first ?? i; break }
            let e = filtre[filtre.count - 1]
            let p = Etat(a: e.a + e.b, b: e.b, aa: e.aa + 2 * e.ab + e.bb + jour * jour, ab: e.ab + e.bb, bb: e.bb + virage * virage)
            var n = p
            if let v = valeurs[i] {
                let s = p.aa + pesee * pesee, saut = v - p.a
                if abs(saut) <= Swift.max(ecart, 4 * s.squareRoot()) {
                    let ka = p.aa / s, kb = p.ab / s
                    n = Etat(a: p.a + ka * saut, b: p.b + kb * saut, aa: (1 - ka) * p.aa, ab: (1 - ka) * p.ab, bb: p.bb - kb * p.ab)
                    derniere = i
                    prises += 1
                    refusees = []
                } else {
                    refusees.append(i)
                    if refusees.count >= refus { suite = refusees[0]; break }
                }
            }
            prevu.append(p)
            filtre.append(n)
            i += 1
        }
        if prises >= 2 {
            // Relu à l'envers : ce que les pesées d'après disent des jours d'avant.
            var lisse = filtre[derniere - debut]
            sortie[derniere] = arrondi(lisse.a)
            for k in stride(from: derniere - debut - 1, through: 0, by: -1) {
                let f = filtre[k], p = prevu[k + 1], d = p.aa * p.bb - p.ab * p.ab
                let da = lisse.a - p.a, db = lisse.b - p.b
                // Ce que l'écart du lendemain change ici : P·Fᵀ·P′⁻¹.
                let u = d > 0 ? (p.bb * da - p.ab * db) / d : 0, w = d > 0 ? (p.aa * db - p.ab * da) / d : 0
                lisse = Etat(a: f.a + (f.aa + f.ab) * u + f.ab * w, b: f.b + (f.ab + f.bb) * u + f.bb * w)
                sortie[debut + k] = arrondi(lisse.a)
            }
            for k in stride(from: derniere + 1, through: Swift.min(derniere + apres, valeurs.count - 1), by: 1) where k < suite { sortie[k] = sortie[derniere] }
        }
        return suite
    }

    private static func arrondi(_ x: Double) -> Double { MathJS.arrondi(x * 100) / 100 }
}
