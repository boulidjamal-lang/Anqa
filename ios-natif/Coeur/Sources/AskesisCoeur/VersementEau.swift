import Foundation

/// Ce qui coule dans la gourde de l'écran du jour : le niveau, les filets d'eau, le moment où tout est calme. Chaque appui sur +
/// ajoute sa propre montée à celles déjà en route : l'eau ne ralentit jamais parce qu'on appuie encore, et le niveau finit
/// exactement au total noté. Un appui après la fin d'un filet en lance un autre derrière lui, sans couper le premier.
/// Les hauteurs sont celles du dessin (60 × 86, y vers le bas), les instants des millisecondes.
public struct VersementEau: Sendable {
    public static let plein = 37.4, vide = 80.8, source = -22.0
    static let gravite = 0.0016
    /// La durée d'une montée (ou d'une descente) du niveau.
    static let duree = 1000.0
    /// Le temps de dévisser le bouchon avant que l'eau parte.
    static let ouverture = 140.0

    /// Un filet d'eau : sa tête tombe du haut jusqu'à la surface, puis sa queue quand plus rien ne coule.
    public struct Filet: Sendable, Equatable {
        /// Quand l'eau quitte le haut.
        public let depart: Double
        public internal(set) var tete = VersementEau.source
        /// La tête a touché la surface.
        public internal(set) var arrive = false
        /// Le haut du filet, une fois le robinet fermé.
        public internal(set) var queue: Double?
        /// La part versée avant que l'eau n'arrive : elle ne monte qu'à l'impact.
        var attend: Double
        /// Quand le robinet se ferme.
        var fin: Double?
    }

    private struct Montee: Sendable { let debut, part: Double }

    /// Le niveau (0…1) à l'instant du dernier `avancer`.
    public private(set) var part: Double
    /// Le niveau et le total où tout s'arrêtera.
    public private(set) var vers: Double
    public private(set) var ml: Double
    public private(set) var quota: Double
    public private(set) var filets: [Filet] = []
    /// Quand le dernier retrait a commencé (l'eau penche un peu).
    public private(set) var retrait: Double?
    private var base: Double
    private var montees: [Montee] = []

    public init(part: Double, ml: Double, quota: Double) {
        self.part = part
        self.vers = part
        self.ml = ml
        self.quota = quota
        base = part
    }

    public static func part(_ ml: Double, _ quota: Double) -> Double {
        max(0.04, min(1, quota > 0 ? max(0, ml / quota) : 0))
    }

    public static func surface(_ part: Double) -> Double { vide - part * (vide - plein) }

    /// Part doucement, finit doucement (0…1).
    public static func adoucir(_ x: Double) -> Double {
        let x = max(0, min(1, x))
        return x < 0.5 ? 2 * x * x : 1 - pow(2 - 2 * x, 2) / 2
    }

    private static func chute(_ duree: Double) -> Double { source + 0.5 * gravite * duree * duree }

    /// Le bouchon est dévissé : de l'eau tombe, ou va tomber.
    public var ouvert: Bool { !filets.isEmpty }
    /// Plus rien ne tombe ni ne monte.
    public var calme: Bool { filets.isEmpty && montees.isEmpty }

    /// Un nouveau total. Plus d'eau : elle passe par le filet qui coule, ou par un nouveau (`filet` ; sans lui, le niveau monte
    /// seul). Moins : le filet se ferme et le niveau descend. `bouchon` : 0 vissé, 1 ouvert.
    public mutating func viser(ml: Double, quota: Double, now: Double, bouchon: Double, filet: Bool = true) {
        let nouveau = Self.part(ml, quota)
        var ecart = nouveau - vers
        let ajout = ml >= self.ml
        vers = nouveau
        self.ml = ml
        self.quota = quota
        let courant = filets.indices.last { filets[$0].queue == nil }
        if ajout {
            if let i = courant {
                if filets[i].arrive {
                    montees.append(Montee(debut: now, part: ecart))
                    filets[i].fin = now + Self.duree
                } else {
                    filets[i].attend += ecart
                }
            } else if filet {
                filets.append(Filet(depart: now + Self.ouverture * (1 - max(0, min(1, bouchon))), attend: ecart))
            } else {
                montees.append(Montee(debut: now, part: ecart))
            }
            return
        }
        if let i = courant {
            // Ce que le filet n'a pas encore versé ne le sera pas.
            ecart += filets[i].attend
            filets[i].attend = 0
            filets[i].fin = now
            if now < filets[i].depart { filets.remove(at: i) }
        }
        montees.append(Montee(debut: now, part: ecart))
        retrait = now
    }

    /// Avance jusqu'à `now` ; rend le nombre de filets qui viennent de frapper la surface.
    @discardableResult
    public mutating func avancer(_ now: Double) -> Int {
        var impacts = 0
        part = niveau(now)
        let y = Self.surface(part)
        for i in filets.indices where now > filets[i].depart {
            if !filets[i].arrive {
                filets[i].tete = Self.chute(now - filets[i].depart)
                if filets[i].tete >= y {
                    filets[i].arrive = true
                    impacts += 1
                    if filets[i].attend != 0 { montees.append(Montee(debut: now, part: filets[i].attend)); filets[i].attend = 0 }
                    if filets[i].fin == nil { filets[i].fin = now + Self.duree }
                }
            }
            if let fin = filets[i].fin, now >= fin { filets[i].queue = Self.chute(now - fin) }
        }
        filets.removeAll { ($0.queue ?? Self.source) >= y }
        for m in montees where now >= m.debut + Self.duree { base += m.part }
        montees.removeAll { now >= $0.debut + Self.duree }
        // À l'arrivée, le niveau exact (sans les arrondis des additions).
        if montees.isEmpty && !filets.contains(where: { $0.attend != 0 }) { base = vers; part = vers }
        return impacts
    }

    private func niveau(_ now: Double) -> Double {
        montees.reduce(base) { $0 + $1.part * Self.adoucir((now - $1.debut) / Self.duree) }
    }
}
