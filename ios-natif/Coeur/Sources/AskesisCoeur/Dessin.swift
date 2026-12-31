import Foundation

/// Un dessin de Progrès : des formes et des textes posés dans un cadre. Le cœur calcule où va chaque chose, et les essais vérifient que
/// rien ne se chevauche ; l'app n'a plus qu'à peindre.
public struct Dessin: Equatable, Sendable {
    /// Le rôle d'une couleur ; l'app a la sienne, en clair et en sombre.
    public enum Teinte: String, CaseIterable, Sendable {
        case encre, gris, olive, oliveTexte, corail
        /// Ce qui est passé ou ne compte pas ; la bande de l'idéal ; la piste d'une jauge ; le fond de l'écran.
        case sable, ideal, piste, fond
    }

    public struct Point: Equatable, Sendable {
        public let x: Double
        public let y: Double
        public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    }

    public enum Forme: Equatable, Sendable {
        /// Un contour fermé, rempli.
        case plein([Point])
        case rond(Point, rayon: Double)
        case barre(x: Double, y: Double, largeur: Double, hauteur: Double, rayon: Double)
        case ligne(Point, Point, epaisseur: Double)
        case pointilles(Point, Point, epaisseur: Double, ecart: Double)
    }

    public struct Trace: Equatable, Sendable {
        public let forme: Forme
        public let teinte: Teinte
        public let opacite: Double

        init(_ forme: Forme, _ teinte: Teinte, _ opacite: Double = 1) {
            self.forme = forme
            self.teinte = teinte
            self.opacite = opacite
        }
    }

    public enum Ancre: Sendable { case debut, milieu, fin }

    public struct Texte: Equatable, Sendable {
        public let texte: String
        public let x: Double
        /// La ligne sur laquelle il est écrit.
        public let y: Double
        public let ancre: Ancre
        public let taille: Double
        /// Noir (un chiffre) ou gras (une légende).
        public let noir: Bool
        public let teinte: Teinte
        /// Détouré à la couleur du fond : il se lit même posé sur un trait.
        public let detoure: Bool

        init(_ texte: String, _ x: Double, _ y: Double, _ taille: Double, _ teinte: Teinte = .encre, noir: Bool = true, ancre: Ancre = .debut, detoure: Bool = false) {
            self.texte = texte
            self.x = x
            self.y = y
            self.taille = taille
            self.teinte = teinte
            self.noir = noir
            self.ancre = ancre
            self.detoure = detoure
        }
    }

    /// La largeur d'un texte, mesurée par l'app avec sa police : (texte, taille, noir).
    public typealias Mesure = (String, Double, Bool) -> Double

    /// Le haut du cadre (négatif : ce qui dépasse au-dessus du zéro), sa largeur, sa hauteur.
    public let haut: Double
    public let largeur: Double
    public let hauteur: Double
    public internal(set) var traces: [Trace] = []
    public internal(set) var textes: [Texte] = []

    init(haut: Double = 0, largeur: Double, hauteur: Double) {
        self.haut = haut
        self.largeur = largeur
        self.hauteur = hauteur
    }

    mutating func tracer(_ forme: Forme, _ teinte: Teinte, _ opacite: Double = 1) { traces.append(Trace(forme, teinte, opacite)) }
    mutating func ecrire(_ t: Texte) { textes.append(t) }

    /// Où est écrit un texte : son bord gauche et son bord droit.
    static func bords(_ t: Texte, _ mesure: Mesure) -> (gauche: Double, droite: Double) {
        let l = mesure(t.texte, t.taille, t.noir)
        switch t.ancre {
        case .debut: return (t.x, t.x + l)
        case .milieu: return (t.x - l / 2, t.x + l / 2)
        case .fin: return (t.x - l, t.x)
        }
    }
}

/// Le pinceau à l'encre des dessins : un trait dont l'épaisseur varie, avec un peu de tremblé, toujours le même (la suite de nombres
/// au hasard repart du même endroit). C'est celui des maquettes (`Dessins/progres/etats.js`).
struct Pinceau {
    typealias P = Dessin.Point
    private var g: Int

    init(_ graine: Int) { g = graine }

    /// Un nombre entre 0 et 1, puis entre −a et a.
    mutating func hasard() -> Double {
        g = (g * 16807) % 2_147_483_647
        return Double(g) / 2_147_483_647
    }
    mutating func autour(_ a: Double) -> Double { (hasard() - 0.5) * 2 * a }

    /// Une courbe douce qui passe par ces points, `k` morceaux entre deux.
    static func lisse(_ p: [P], _ k: Int = 14) -> [P] {
        guard let premier = p.first, let dernier = p.last, p.count > 1 else { return p }
        let q = [premier] + p + [dernier]
        var c: [P] = []
        for i in 1..<(q.count - 2) {
            let (a, b, d, e) = (q[i - 1], q[i], q[i + 1], q[i + 2])
            func melange(_ a: Double, _ b: Double, _ d: Double, _ e: Double, _ t: Double) -> Double {
                let t2 = t * t, t3 = t2 * t
                let deux: Double = 2 * a - 5 * b + 4 * d - e, trois: Double = 3 * b - a - 3 * d + e
                return 0.5 * (2 * b + (d - a) * t + deux * t2 + trois * t3)
            }
            for j in 0..<k {
                let t = Double(j) / Double(k)
                c.append(P(melange(a.x, b.x, d.x, e.x, t), melange(a.y, b.y, d.y, e.y, t)))
            }
        }
        c.append(dernier)
        return c
    }

    /// Le contour d'un trait le long de ces points. `w` : son épaisseur au début, au milieu, à la fin ; `jeu` : son tremblé.
    mutating func trait(_ c: [P], _ w: (Double, Double, Double), _ jeu: Double = 0.35) -> Dessin.Forme {
        let n = c.count
        guard n > 1 else { return .plein([]) }
        var gauche: [P] = [], droite: [P] = []
        for i in 0..<n {
            let a = c[Swift.max(0, i - 1)], b = c[Swift.min(n - 1, i + 1)], dx = b.x - a.x, dy = b.y - a.y
            let l = (dx * dx + dy * dy).squareRoot(), longueur = l > 0 ? l : 1, nx = -dy / longueur, ny = dx / longueur
            let t = Double(i) / Double(n - 1), s = sin(t * .pi), large = t < 0.5 ? w.0 + (w.1 - w.0) * s : w.2 + (w.1 - w.2) * s
            let e = Swift.max(0.25, large / 2 + autour(jeu) * 0.5)
            gauche.append(P(c[i].x + nx * e, c[i].y + ny * e))
            droite.append(P(c[i].x - nx * e, c[i].y - ny * e))
        }
        return .plein(gauche + droite.reversed())
    }

    /// Un morceau de courbe de Bézier, en points.
    static func courbe(_ a: P, _ c1: P, _ c2: P, _ b: P) -> [P] {
        (1...8).map { k in
            let t = Double(k) / 8, u = 1 - t, p0 = u * u * u, p1 = 3 * u * u * t, p2 = 3 * u * t * t, p3 = t * t * t
            return P(p0 * a.x + p1 * c1.x + p2 * c2.x + p3 * b.x, p0 * a.y + p1 * c1.y + p2 * c2.y + p3 * b.y)
        }
    }

    /// Le drapeau du but, son mât planté en (`x`, `y`) : le mât, l'étoffe, son contour.
    mutating func drapeau(_ x: Double, _ y: Double, etoffe: Dessin.Teinte, contour: Bool = true, dans d: inout Dessin) {
        func p(_ dx: Double, _ dy: Double) -> P { P(x + dx, y + dy) }
        d.tracer(trait([p(0, 0), p(0.5, -17), p(0, -37)], (2.6, 2.8, 2.2), 0.2), .encre)
        let coins = [p(1.5, -37), p(26, -36), p(22, -28), p(26, -21), p(1.5, -22)]
        var bord = [coins[0]]
        bord += Pinceau.courbe(coins[0], p(9, -40), p(15, -32), coins[1])
        bord += [coins[2], coins[3]]
        bord += Pinceau.courbe(coins[3], p(16, -17), p(9, -25), coins[4])
        d.tracer(.plein(bord), etoffe)
        if contour { d.tracer(trait(Pinceau.lisse([coins[0], p(13, -35), coins[1], coins[2], coins[3], p(13, -21), coins[4]], 6), (1.4, 1.6, 1.4), 0.3), .encre) }
    }
}

/// Le haut de Progrès : un chemin de crête à l'encre, du départ jusqu'au drapeau. Ce qui est fait est en olive, Hector est là où l'on en
/// est. Quand il n'y a rien à gravir (garder son poids), c'est un plateau.
public struct CheminProgres: Equatable, Sendable {
    public private(set) var dessin: Dessin
    /// Le milieu du bas de la tête d'Hector, sa hauteur ; pâle quand sa place n'est plus à jour.
    public let hector: Dessin.Point
    public static let tete = 44.0
    public let pale: Bool

    private typealias P = Dessin.Point
    private static let sommet = 300.0
    private static let crete = Pinceau.lisse([P(22, 101), P(52, 95), P(86, 85), P(116, 82), P(148, 70), P(180, 61), P(208, 62), P(238, 45), P(266, 31), P(288, 23), P(sommet, 14)], 16)
    private static let descente = Pinceau.lisse([P(sommet, 14), P(316, 30), P(336, 35), P(372, 58)], 12)
    private static let plateau = Pinceau.lisse([P(4, 86), P(44, 82), P(96, 85), P(150, 80), P(210, 83), P(268, 79), P(330, 83), P(372, 80)], 14)

    public init(_ h: Reperes.Haut, mesure: Dessin.Mesure) {
        let plat = h.cas.plateau, crete = plat ? Self.plateau : Self.crete
        var d = Dessin(haut: -32, largeur: 374, hauteur: 163), pinceau = Pinceau(23)
        let debut = crete[0].x, fin = crete[crete.count - 1].x, part = plat ? 0.5 : h.cas == .contraire ? 0 : h.avance ?? 0
        let voulu = h.cas == .atteint ? Self.sommet - 29 : Swift.max(debut + (plat ? 0 : 4), Swift.min(Self.sommet - 24, debut + (fin - debut) * part))
        let k = crete.firstIndex { $0.x >= voulu } ?? crete.count - 1, ici = crete[k]

        // L'ombre du versant : des hachures qui suivent la pente.
        for i in 0..<46 {
            let c = crete[Int((Double(i) + 0.5) / 46 * Double(crete.count))]
            let longueur = (plat ? 9 : 10) + pinceau.hasard() * (plat ? 9 : 16) + (plat ? 4 : c.x / 318 * 16)
            if pinceau.hasard() < 0.16 || !plat && c.x < 74 { continue }
            let points = Pinceau.lisse([P(c.x + 3, c.y + 9), P(c.x + 7, c.y + 9 + longueur * 0.5), P(c.x + 9 + pinceau.autour(3), c.y + 9 + longueur)], 6)
            d.tracer(pinceau.trait(points, (1.5, 1.2, 0.2), 0.2), .encre, 0.5)
        }
        if !plat {
            for i in 0..<9 {
                let c = Self.descente[Int((Double(i) + 0.6) / 9 * Double(Self.descente.count))]
                let x = c.x - 7 + pinceau.autour(2), y = c.y + 32 + pinceau.hasard() * 14
                d.tracer(pinceau.trait(Pinceau.lisse([P(c.x - 3, c.y + 8), P(c.x - 6, c.y + 20), P(x, y)], 6), (2.4, 2, 0.2), 0.3), .encre, 0.62)
            }
            d.tracer(pinceau.trait(Self.descente, (3, 2.4, 0.6), 0.4), .encre)
        }
        d.tracer(pinceau.trait(Array(crete[Swift.max(0, k - 1)...]), (3, 2.6, 3), 0.5), .encre)
        // Le chemin fait, en olive au-dessus de l'encre ; couleur sable quand on ne sait plus où l'on en est.
        let fait = h.cas != .contraire && h.cas != .sansPesee && k > 5, passe = Array(crete[0...k])
        if fait {
            d.tracer(pinceau.trait(passe, (5, 9, 8), 0.7), h.cas == .ancienne || h.cas == .saut ? .sable : .olive)
            d.tracer(pinceau.trait(passe.map { P($0.x, $0.y + 4.4) }, (1.6, 2, 1.6), 0.4), .encre)
        } else if k > 0 {
            d.tracer(pinceau.trait(passe, (2, 2.6, 3), 0.5), .encre)
        }

        func poids(_ x: Double) -> String { Mots.kg(x) }
        /// Un poids et, dessous, de quand il date.
        func ecrire(_ t: String, x: Double, y: Double, _ ancre: Dessin.Ancre = .debut, teinte: Dessin.Teinte = .encre) {
            d.ecrire(.init(t, x, y, 20, teinte, ancre: ancre))
            d.ecrire(.init(h.quand, x, y + 15, 12.5, .gris, noir: false, ancre: ancre))
        }
        if !plat {
            pinceau.drapeau(Self.sommet, 15, etoffe: h.cas == .contraire ? .sable : .corail, dans: &d)
            if h.cas == .atteint, let actuel = h.actuel {
                ecrire(poids(actuel), x: ici.x - 27, y: ici.y - 22, .fin)
            } else {
                // Le but, à gauche du mât tant qu'Hector est loin ; sous le drapeau quand il arrive.
                let but = h.but.map(poids) ?? "?"
                d.ecrire(voulu > 206 ? .init(but, Self.sommet + 8, 12, 17) : .init(but, Self.sommet - 8, -7, 20, ancre: .fin))
            }
            if let depart = h.depart, fait, depart != h.actuel { d.ecrire(.init(poids(depart), 4, 122, 14, .gris, noir: false)) }
        }
        if let actuel = h.actuel, h.cas != .atteint {
            let t = poids(actuel), large = Swift.max(mesure(t, 20, true), mesure(h.quand, 12.5, false))
            if plat {
                ecrire(t + (h.cas == .saut ? "\u{a0}?" : ""), x: ici.x + 28, y: ici.y - 26, teinte: h.cas == .saut ? .corail : .encre)
            } else if h.cas != .contraire && ici.x - 27 - large >= 0 {
                // Son poids, à gauche de la tête s'il y a la place…
                ecrire(t, x: ici.x - 27, y: ici.y - 30, .fin)
            } else {
                // … au-dessus sinon.
                ecrire(t, x: Swift.max(0, ici.x - 22), y: ici.y - 68)
            }
        }
        dessin = d
        hector = P(ici.x, ici.y - 2)
        pale = h.cas == .ancienne
    }
}

/// Un dessin fait de morceaux qu'on touche (un bâton, une pesée) : le détail de celui qu'on choisit s'écrit dessus.
public protocol DessinQuiSeTouche {
    /// Le morceau sous le doigt, à cette place dans le dessin.
    func rang(_ x: Double) -> Int?
    /// `touche` : le morceau dont on lit le détail.
    func dessin(touche: Int?, mesure: Dessin.Mesure) -> Dessin
    /// Le détail de chaque morceau, dans l'ordre (« ven. 5 déc. : 1 845 kcal »).
    var bulles: [String] { get }
}

extension Batons: DessinQuiSeTouche { public var bulles: [String] { batons.map(\.bulle) } }
extension CourbePoids: DessinQuiSeTouche { public var bulles: [String] { pesees.map(\.bulle) } }

/// Des bâtons, un par jour, par semaine ou par mois, face à la bande de l'idéal : les repas, le cardio. Un bâton dit sa part de l'objectif
/// de ce jour-là, pas ses calories : l'objectif change d'un jour à l'autre, et un bâton vert doit arriver dans la bande.
public struct Batons: Equatable, Sendable {
    public struct Baton: Equatable, Sendable {
        /// Sa part de l'objectif (1 : pile) ; rien : rien de noté.
        public let part: Double?
        /// Dans l'idéal.
        public let bien: Bool
        /// Faux pour une journée à moitié notée : elle se voit, elle ne compte pas.
        public let compte: Bool
        /// « ven. 5 déc. : 1 845 kcal ».
        public let bulle: String
    }

    public let batons: [Baton]
    /// La bande de l'idéal, en parts de l'objectif ; rien : pas d'avis à donner.
    public let ideal: ClosedRange<Double>?
    /// La part la plus haute qu'on montre.
    let plafond: Double
    /// « l'idéal : autour de 1 889 kcal ».
    public let legende: String
    let debut: String
    let fin: String

    static let largeur = 366.0
    private static let sol = 150.0

    /// Le bâton sous le doigt.
    public func rang(_ x: Double) -> Int? {
        batons.isEmpty ? nil : Swift.max(0, Swift.min(batons.count - 1, Int((x / Self.largeur * Double(batons.count)).rounded(.down))))
    }

    /// `touche` : le bâton dont on lit le détail.
    public func dessin(touche: Int? = nil, mesure: Dessin.Mesure) -> Dessin {
        var d = Dessin(haut: -24, largeur: Self.largeur, hauteur: 202)
        func y(_ part: Double) -> Double { Self.sol * (1 - Swift.min(part, plafond) / plafond) }
        if let ideal { d.tracer(.barre(x: 0, y: y(ideal.upperBound), largeur: Self.largeur, hauteur: y(ideal.lowerBound) - y(ideal.upperBound), rayon: 7), .ideal, 0.75) }
        let pas = Self.largeur / Double(Swift.max(1, batons.count)), large = pas > 40 ? Swift.min(40, pas * 0.54) : pas * 0.74
        for (i, b) in batons.enumerated() {
            let x = pas * Double(i) + (pas - large) / 2
            guard let part = b.part else {
                d.tracer(.rond(.init(x + large / 2, Self.sol - 3), rayon: Swift.min(2, large / 2)), .piste)
                continue
            }
            let haut = Swift.min(y(part), Self.sol - 3)
            d.tracer(.barre(x: x, y: haut, largeur: large, hauteur: Self.sol - haut, rayon: Swift.min(4.5, large / 2)), b.bien ? .olive : b.compte ? .sable : .piste)
        }
        if let touche, batons.indices.contains(touche) {
            // Le détail du bâton touché, à la place de la légende.
            let b = batons[touche], x = pas * Double(touche) + pas / 2, l = mesure(b.bulle, 13, true) + 22, g = Swift.max(0, Swift.min(Self.largeur - l, x - l / 2))
            let haut = b.part.map { Swift.min(y($0), Self.sol - 3) - 4 } ?? Self.sol - 10
            if haut > 6 { d.tracer(.ligne(.init(x, 4), .init(x, haut), epaisseur: 2), .encre) }
            d.tracer(.barre(x: g, y: -24, largeur: l, hauteur: 28, rayon: 14), .encre)
            d.ecrire(.init(b.bulle, g + l / 2, -5.5, 13, .fond, ancre: .milieu))
        } else if !legende.isEmpty {
            let l = mesure(legende, 13, false), x = Self.largeur - l
            d.tracer(.barre(x: x - 29, y: -14.5, largeur: 22, hauteur: 8, rayon: 4), .ideal)
            d.ecrire(.init(legende, Self.largeur, -6, 13, .gris, noir: false, ancre: .fin))
        }
        d.ecrire(.init(debut, 0, 172, 13, .gris, noir: false))
        d.ecrire(.init(fin, Self.largeur, 172, 13, .gris, noir: false, ancre: .fin))
        return d
    }
}

/// La courbe du poids : les pesées en points, la ligne qui les suit, et ce qu'il reste jusqu'au drapeau, en pointillés.
public struct CourbePoids: Equatable, Sendable {
    public struct Pesee: Equatable, Sendable {
        public let rang: Int
        public let poids: Double
        /// « ven. 5 déc. : 74,1 kg ».
        public let bulle: String
    }

    public struct Projection: Equatable, Sendable {
        /// Dans combien de jours, comptés du dernier jour de la courbe.
        public let dans: Int
        public let but: Double
        /// « 1er févr. ».
        public let date: String
    }

    public let jours: Int
    public let pesees: [Pesee]
    /// Le poids de la ligne, jour par jour.
    let ligne: [Double?]
    public let projection: Projection?
    let debut: String
    let fin: String

    static let largeur = 366.0
    private static let drapeau = 338.0

    /// La largeur que prennent les jours passés : à la même échelle que la suite, sans l'écraser ni s'écraser elle-même.
    private var passe: Double {
        guard let p = projection else { return Self.largeur - 14 }
        let n = Double(jours - 1), tout = Self.drapeau - 4
        return Swift.max(170, Swift.min(tout - 74, tout * n / (n + Double(p.dans))))
    }

    private func x(_ rang: Int) -> Double { 4 + (jours > 1 ? Double(rang) / Double(jours - 1) : 0.5) * passe }

    /// La pesée la plus proche du doigt ; rien à droite d'aujourd'hui.
    public func rang(_ x: Double) -> Int? {
        guard x <= 4 + passe + 16 else { return nil }
        return pesees.indices.min { abs(self.x(pesees[$0].rang) - x) < abs(self.x(pesees[$1].rang) - x) }
    }

    /// `touche` : la pesée dont on lit le détail.
    public func dessin(touche: Int? = nil, mesure: Dessin.Mesure) -> Dessin {
        typealias P = Dessin.Point
        var d = Dessin(haut: -14, largeur: Self.largeur, hauteur: 204), pinceau = Pinceau(9)
        let suivis = ligne.enumerated().compactMap { i, w in w.map { (i, $0) } }
        var valeurs = pesees.map(\.poids) + suivis.map(\.1)
        if let p = projection { valeurs.append(p.but) }
        guard var bas = valeurs.min(), var sommet = valeurs.max() else { return d }
        if sommet - bas < 1 { (bas, sommet) = ((bas + sommet) / 2 - 0.5, (bas + sommet) / 2 + 0.5) }
        // Un but plus haut : la place du drapeau et de son nombre au-dessus.
        let monte = projection.map { p in (suivis.last?.1).map { p.but > $0 } ?? false } ?? false, enHaut = monte ? 58.0 : 14
        // Sans drapeau, de quoi écrire le dernier poids entre la courbe et le sol.
        let enBas = projection == nil ? 140.0 : 156, sol = projection == nil ? 164.0 : nil
        func y(_ w: Double) -> Double { enHaut + (sommet - w) / (sommet - bas) * (enBas - enHaut) }

        d.tracer(.ligne(P(0, projection.map { y($0.but) } ?? 164), P(projection == nil ? Self.largeur : Self.drapeau - 14, projection.map { y($0.but) } ?? 164), epaisseur: 2), .piste)
        // Des points plus petits quand il y en a beaucoup.
        let rayon = Swift.max(1.6, Swift.min(3.8, passe / Double(Swift.max(1, pesees.count)) * 0.42))
        for p in pesees { d.tracer(.rond(P(x(p.rang), y(p.poids)), rayon: rayon), .olive, 0.55) }
        // La ligne, coupée là où l'on ne s'est pas pesé pendant un mois.
        var troncons: [[P]] = [], avant = -2
        for (i, w) in suivis {
            if i != avant + 1 { troncons.append([]) }
            troncons[troncons.count - 1].append(P(x(i), y(w)))
            avant = i
        }
        if let p = projection, let (i, w) = suivis.last { d.tracer(.pointilles(P(x(i), y(w)), P(Self.drapeau, y(p.but)), epaisseur: 3, ecart: 9), .oliveTexte) }
        for t in troncons where t.count > 1 { d.tracer(pinceau.trait(t, (4, 6, 6), 0.4), .olive) }

        // Où écrire sans rien couvrir : la première place qui touche le moins de points.
        var genants = troncons.flatMap { $0 } + pesees.map { P(x($0.rang), y($0.poids)) }
        if let p = projection, let (i, w) = suivis.last {
            let a = P(x(i), y(w)), b = P(Self.drapeau, y(p.but))
            genants += (1...12).map { P(a.x + (b.x - a.x) * Double($0) / 12, a.y + (b.y - a.y) * Double($0) / 12) }
        }
        var prises: [(x0: Double, x1: Double, y0: Double, y1: Double)] = []
        func poser(_ texte: String, _ taille: Double, _ teinte: Dessin.Teinte, noir: Bool, _ places: [(x: Double, y: Double, ancre: Dessin.Ancre)]) {
            func boite(_ p: (x: Double, y: Double, ancre: Dessin.Ancre)) -> (x0: Double, x1: Double, y0: Double, y1: Double) {
                let b = Dessin.bords(.init(texte, p.x, p.y, taille, noir: noir, ancre: p.ancre), mesure)
                return (b.gauche, b.droite, p.y - taille * 0.76, p.y + 2)
            }
            func cout(_ b: (x0: Double, x1: Double, y0: Double, y1: Double)) -> Int {
                var c = genants.filter { $0.x > b.x0 - 4 && $0.x < b.x1 + 4 && $0.y > b.y0 - 4 && $0.y < b.y1 + 4 }.count
                if b.x0 < 0 || b.x1 > Self.largeur || b.y0 < -14 || b.y1 > 170 { c += 10_000 }
                if let sol, b.y1 > sol - 1 { c += 4 }
                if prises.contains(where: { $0.x0 < b.x1 + 4 && b.x0 < $0.x1 + 4 && $0.y0 < b.y1 + 2 && b.y0 < $0.y1 + 2 }) { c += 1000 }
                return c
            }
            guard let choix = places.map({ ($0, boite($0)) }).enumerated().min(by: { (cout($0.element.1), $0.offset) < (cout($1.element.1), $1.offset) })?.element else { return }
            d.ecrire(.init(texte, choix.0.x, choix.0.y, taille, teinte, noir: noir, ancre: choix.0.ancre, detoure: true))
            prises.append(choix.1)
        }
        if let p = projection {
            let sol = y(p.but), but = Mots.kg(p.but)
            pinceau.drapeau(Self.drapeau, sol, etoffe: .corail, contour: false, dans: &d)
            let l = mesure(but, 20, true)
            d.ecrire(.init(but, Self.largeur, sol - 46, 20, ancre: .fin))
            prises.append((Self.largeur - l, Self.largeur, sol - 62, sol))
        }
        // Le poids d'aujourd'hui, au bout de la ligne ; faute de ligne, la dernière pesée.
        let bout = suivis.last.map { ($0.0, $0.1) } ?? pesees.last.map { ($0.rang, $0.poids) }
        if let (i, w) = bout {
            let px = x(i), py = y(w)
            d.tracer(.rond(P(px, py), rayon: 9.5), .fond)
            d.tracer(.rond(P(px, py), rayon: 6.5), .olive)
            prises.append((px - 9, px + 9, py - 9, py + 9))
            poser(Mots.kg(w), 20, .encre, noir: true, [(px + 4, py - 15, .debut), (px + 4, py + 29, .debut), (Self.largeur, py - 16, .fin), (Self.largeur, py + 30, .fin), (px - 12, py - 16, .fin), (px - 14, py + 18, .fin), (px - 12, py + 30, .fin)])
        }
        if let (i, w) = suivis.first, let b = bout, b.0 - i > jours / 4 {
            let px = x(i), py = y(w)
            poser(Mots.kg(w), 14, .gris, noir: false, [(Swift.max(0, px), py - 12, .debut), (Swift.max(0, px), py + 24, .debut), (Swift.max(0, px), py - 26, .debut), (Swift.max(0, px), py + 36, .debut)])
        }

        if let touche, pesees.indices.contains(touche) {
            // La pesée touchée, à la place des dates.
            let p = pesees[touche], px = x(p.rang), py = y(p.poids), l = mesure(p.bulle, 13, true) + 22, g = Swift.max(0, Swift.min(Self.largeur - l, px - l / 2))
            d.tracer(.ligne(P(px, py), P(px, 166), epaisseur: 2), .encre)
            d.tracer(.rond(P(px, py), rayon: 6), .encre)
            d.tracer(.barre(x: g, y: 162, largeur: l, hauteur: 28, rayon: 14), .encre)
            d.ecrire(.init(p.bulle, g + l / 2, 180.5, 13, .fond, ancre: .milieu))
        } else {
            d.ecrire(.init(debut, 0, 180, 13, .gris, noir: false))
            if let p = projection {
                d.ecrire(.init(fin, x(jours - 1), 180, 13, .gris, noir: false, ancre: .milieu))
                d.ecrire(.init(p.date, Self.largeur, 180, 13, .gris, noir: false, ancre: .fin))
            } else {
                d.ecrire(.init(fin, Self.largeur, 180, 13, .gris, noir: false, ancre: .fin))
            }
        }
        return d
    }
}
