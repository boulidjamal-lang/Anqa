import Foundation

/// Un tracé SVG lu (attribut `d`) : des segments en coordonnées absolues, où les courbes quadratiques et les arcs sont
/// ramenés à des courbes cubiques. Le cœur ne dessine rien : l'application en fait un `Path`.
public struct CheminSVG: Equatable, Sendable {
    public enum Segment: Equatable, Sendable {
        case deplacer(Double, Double)
        case ligne(Double, Double)
        /// Les deux points de contrôle, puis le point d'arrivée.
        case cubique(Double, Double, Double, Double, Double, Double)
        case fermer
    }

    public let segments: [Segment]

    public init(segments: [Segment]) { self.segments = segments }

    /// Lit un tracé ; ce qui n'est pas lisible met fin à la lecture (comme dans un navigateur : on garde ce qui précède).
    public init(_ d: String) {
        var lecteur = LecteurChemin(Array(d.utf8))
        self.segments = lecteur.lire()
    }

    // MARK: Mesures (pour les vérifications)

    /// Chaque sous-tracé en points : les courbes découpées en `pas` morceaux. Un sous-tracé fermé reboucle sur son début.
    public func polylignes(pas: Int = 64) -> [[(x: Double, y: Double)]] {
        var sortie: [[(x: Double, y: Double)]] = []
        var courant: [(x: Double, y: Double)] = []
        var debut = (x: 0.0, y: 0.0), ici = (x: 0.0, y: 0.0)
        for s in segments {
            switch s {
            case .deplacer(let x, let y):
                if courant.count > 0 { sortie.append(courant) }
                courant = [(x, y)]; debut = (x, y); ici = (x, y)
            case .ligne(let x, let y):
                courant.append((x, y)); ici = (x, y)
            case .cubique(let x1, let y1, let x2, let y2, let x, let y):
                for k in 1...pas {
                    let t = Double(k) / Double(pas), u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    courant.append((a * ici.x + b * x1 + c * x2 + d * x, a * ici.y + b * y1 + c * y2 + d * y))
                }
                ici = (x, y)
            case .fermer:
                courant.append(debut); ici = debut
            }
        }
        if courant.count > 0 { sortie.append(courant) }
        return sortie
    }

    /// La longueur du tracé (`getTotalLength`).
    public func longueur(pas: Int = 64) -> Double {
        polylignes(pas: pas).reduce(0) { total, ligne in
            var l = 0.0
            for i in ligne.indices.dropFirst() { l += hypot(ligne[i].x - ligne[i - 1].x, ligne[i].y - ligne[i - 1].y) }
            return total + l
        }
    }

    /// La boîte qui l'entoure : x, y, largeur, hauteur (`getBBox`).
    public func boite(pas: Int = 64) -> (x: Double, y: Double, largeur: Double, hauteur: Double) {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for ligne in polylignes(pas: pas) { for p in ligne { minX = min(minX, p.x); maxX = max(maxX, p.x); minY = min(minY, p.y); maxY = max(maxY, p.y) } }
        if minX > maxX { return (0, 0, 0, 0) }
        return (minX, minY, maxX - minX, maxY - minY)
    }

    // MARK: Pour le dessin

    /// Le premier sous-tracé seul : une tête ou une chevelure pleine, sans les trous que la planche y laisse.
    public var premierTrace: CheminSVG {
        guard let fin = segments.firstIndex(of: .fermer) else { return self }
        return CheminSVG(segments: Array(segments[...fin]))
    }

    /// L'aire entourée, positive ou négative selon le sens du tracé.
    public func aireOrientee(pas: Int = 16) -> Double {
        polylignes(pas: pas).reduce(0) { total, l in
            var a = 0.0
            for i in l.indices { let p = l[i], q = l[(i + 1) % l.count]; a += p.x * q.y - q.x * p.y }
            return total + a / 2
        }
    }

    /// Le même tracé, parcouru dans l'autre sens.
    public var inverse: CheminSVG {
        var sortie: [Segment] = [], points: [(x: Double, y: Double)] = [], suite: [Segment] = []
        func poser(ferme: Bool) {
            guard let fin = points.last else { return }
            sortie.append(.deplacer(fin.x, fin.y))
            for i in suite.indices.reversed() {
                if case .cubique(let x1, let y1, let x2, let y2, _, _) = suite[i] {
                    sortie.append(.cubique(x2, y2, x1, y1, points[i].x, points[i].y))
                } else {
                    sortie.append(.ligne(points[i].x, points[i].y))
                }
            }
            if ferme { sortie.append(.fermer) }
            points = []; suite = []
        }
        for s in segments {
            switch s {
            case .deplacer(let x, let y): poser(ferme: false); points = [(x, y)]
            case .ligne(let x, let y), .cubique(_, _, _, _, let x, let y): suite.append(s); points.append((x, y))
            case .fermer: poser(ferme: true)
            }
        }
        poser(ferme: false)
        return CheminSVG(segments: sortie)
    }

    /// Plusieurs formes en un seul tracé, toutes dans le même sens : rempli, il les couvre toutes, sans trou là où elles se croisent.
    public static func reunion(_ formes: [CheminSVG]) -> CheminSVG {
        CheminSVG(segments: formes.flatMap { $0.aireOrientee() < 0 ? $0.inverse.segments : $0.segments })
    }

    /// Le premier et le dernier point.
    public func extremites() -> (debut: (x: Double, y: Double), fin: (x: Double, y: Double))? {
        let l = polylignes(pas: 2)
        guard let premier = l.first?.first, let dernier = l.last?.last else { return nil }
        return (premier, dernier)
    }
}

/// Le lecteur de l'attribut `d` d'un tracé SVG : M L H V C S Q T A Z, en majuscules (absolu) et en minuscules (relatif).
struct LecteurChemin {
    private let c: [UInt8]
    private var i = 0

    init(_ octets: [UInt8]) { c = octets }

    private mutating func espaces() {
        while i < c.count, c[i] == 0x20 || c[i] == 0x2C || c[i] == 0x09 || c[i] == 0x0A || c[i] == 0x0D { i += 1 }
    }

    private func estChiffre(_ b: UInt8) -> Bool { b >= 0x30 && b <= 0x39 }

    /// Un nombre : signe, chiffres, un point, chiffres, exposant. « 1.5.5 » fait deux nombres, « 1-2 » aussi.
    private mutating func nombre() -> Double? {
        espaces()
        let debut = i
        var j = i
        if j < c.count, c[j] == 0x2B || c[j] == 0x2D { j += 1 }
        var chiffres = 0
        while j < c.count, estChiffre(c[j]) { j += 1; chiffres += 1 }
        if j < c.count, c[j] == 0x2E {
            j += 1
            while j < c.count, estChiffre(c[j]) { j += 1; chiffres += 1 }
        }
        if chiffres == 0 { return nil }
        if j < c.count, c[j] == 0x65 || c[j] == 0x45 {
            var k = j + 1
            if k < c.count, c[k] == 0x2B || c[k] == 0x2D { k += 1 }
            if k < c.count, estChiffre(c[k]) {
                while k < c.count, estChiffre(c[k]) { k += 1 }
                j = k
            }
        }
        i = j
        return Double(String(decoding: c[debut..<j], as: UTF8.self))
    }

    /// Un drapeau d'arc : « 0 » ou « 1 », collé ou non à ce qui suit.
    private mutating func drapeau() -> Bool? {
        espaces()
        guard i < c.count, c[i] == 0x30 || c[i] == 0x31 else { return nil }
        defer { i += 1 }
        return c[i] == 0x31
    }

    mutating func lire() -> [CheminSVG.Segment] {
        var sortie: [CheminSVG.Segment] = []
        var cmd: UInt8 = 0
        var x = 0.0, y = 0.0, departX = 0.0, departY = 0.0
        // Le dernier point de contrôle (pour S et T) : sa sorte, et sa place.
        var sorte = 0, controleX = 0.0, controleY = 0.0
        var apresFermer = false
        func lettre(_ b: UInt8) -> Bool { (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) }

        func commencer() {
            if apresFermer { sortie.append(.deplacer(x, y)); apresFermer = false }
        }
        func cubique(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ nx: Double, _ ny: Double) {
            commencer()
            sortie.append(.cubique(x1, y1, x2, y2, nx, ny))
            controleX = x2; controleY = y2; sorte = 1
            x = nx; y = ny
        }
        func quadratique(_ qx: Double, _ qy: Double, _ nx: Double, _ ny: Double) {
            cubique(x + 2.0 / 3.0 * (qx - x), y + 2.0 / 3.0 * (qy - y), nx + 2.0 / 3.0 * (qx - nx), ny + 2.0 / 3.0 * (qy - ny), nx, ny)
            controleX = qx; controleY = qy; sorte = 2
        }

        while true {
            espaces()
            guard i < c.count else { break }
            if lettre(c[i]) {
                cmd = c[i]
                i += 1
                if cmd == 0x5A || cmd == 0x7A {   // Z
                    if !apresFermer { sortie.append(.fermer) }
                    x = departX; y = departY
                    apresFermer = true
                    sorte = 0
                    continue
                }
            } else if cmd == 0 || cmd == 0x5A || cmd == 0x7A {
                break
            }
            let rel = cmd >= 0x61
            let majuscule = rel ? cmd - 0x20 : cmd
            let bx = rel ? x : 0, by = rel ? y : 0
            switch majuscule {
            case 0x4D:   // M
                guard let px = nombre(), let py = nombre() else { return sortie }
                x = bx + px; y = by + py
                departX = x; departY = y
                apresFermer = false
                sortie.append(.deplacer(x, y))
                sorte = 0
                cmd = rel ? 0x6C : 0x4C   // les paires suivantes sont des lignes
            case 0x4C:   // L
                guard let px = nombre(), let py = nombre() else { return sortie }
                commencer()
                x = bx + px; y = by + py
                sortie.append(.ligne(x, y)); sorte = 0
            case 0x48:   // H
                guard let px = nombre() else { return sortie }
                commencer()
                x = bx + px
                sortie.append(.ligne(x, y)); sorte = 0
            case 0x56:   // V
                guard let py = nombre() else { return sortie }
                commencer()
                y = by + py
                sortie.append(.ligne(x, y)); sorte = 0
            case 0x43:   // C
                guard let a = nombre(), let b = nombre(), let cc = nombre(), let d = nombre(), let e = nombre(), let f = nombre() else { return sortie }
                cubique(bx + a, by + b, bx + cc, by + d, bx + e, by + f)
            case 0x53:   // S
                guard let cc = nombre(), let d = nombre(), let e = nombre(), let f = nombre() else { return sortie }
                let (rx, ry) = sorte == 1 ? (2 * x - controleX, 2 * y - controleY) : (x, y)
                cubique(rx, ry, bx + cc, by + d, bx + e, by + f)
            case 0x51:   // Q
                guard let a = nombre(), let b = nombre(), let e = nombre(), let f = nombre() else { return sortie }
                quadratique(bx + a, by + b, bx + e, by + f)
            case 0x54:   // T
                guard let e = nombre(), let f = nombre() else { return sortie }
                let (rx, ry) = sorte == 2 ? (2 * x - controleX, 2 * y - controleY) : (x, y)
                quadratique(rx, ry, bx + e, by + f)
            case 0x41:   // A
                guard let rx = nombre(), let ry = nombre(), let angle = nombre(), let grand = drapeau(), let balayage = drapeau(),
                      let px = nombre(), let py = nombre() else { return sortie }
                commencer()
                let nx = bx + px, ny = by + py
                for s in LecteurChemin.arc(x, y, rx, ry, angle, grand, balayage, nx, ny) { sortie.append(s) }
                x = nx; y = ny
                sorte = 0
            default:
                return sortie
            }
        }
        return sortie
    }

    /// Un arc elliptique en courbes cubiques (annexe F.6 de la norme SVG).
    static func arc(_ x0: Double, _ y0: Double, _ rx0: Double, _ ry0: Double, _ angle: Double, _ grand: Bool, _ balayage: Bool,
                    _ x: Double, _ y: Double) -> [CheminSVG.Segment] {
        if x0 == x && y0 == y { return [] }
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 { return [.ligne(x, y)] }
        let phi = angle * Double.pi / 180, cosP = cos(phi), sinP = sin(phi)
        let dx2 = (x0 - x) / 2, dy2 = (y0 - y) / 2
        let x1p = cosP * dx2 + sinP * dy2, y1p = -sinP * dx2 + cosP * dy2
        let lambda = x1p * x1p / (rx * rx) + y1p * y1p / (ry * ry)
        if lambda > 1 { let s = lambda.squareRoot(); rx *= s; ry *= s }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        let coef = (den == 0 ? 0 : max(0, num / den).squareRoot()) * (grand == balayage ? -1 : 1)
        let cxp = coef * rx * y1p / ry, cyp = -coef * ry * x1p / rx
        let cx = cosP * cxp - sinP * cyp + (x0 + x) / 2, cy = sinP * cxp + cosP * cyp + (y0 + y) / 2
        func angleEntre(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double { atan2(ux * vy - uy * vx, ux * vx + uy * vy) }
        let ux = (x1p - cxp) / rx, uy = (y1p - cyp) / ry
        let vx = (-x1p - cxp) / rx, vy = (-y1p - cyp) / ry
        let theta1 = angleEntre(1, 0, ux, uy)
        var delta = angleEntre(ux, uy, vx, vy)
        if !balayage && delta > 0 { delta -= 2 * Double.pi } else if balayage && delta < 0 { delta += 2 * Double.pi }
        let n = max(1, Int((abs(delta) / (Double.pi / 2) - 1e-9).rounded(.up)))
        let d = delta / Double(n), t = 4.0 / 3.0 * tan(d / 4)
        func place(_ px: Double, _ py: Double) -> (Double, Double) {
            (cx + rx * px * cosP - ry * py * sinP, cy + rx * px * sinP + ry * py * cosP)
        }
        var sortie: [CheminSVG.Segment] = []
        for k in 0..<n {
            let a = theta1 + Double(k) * d, b = a + d
            let p1 = place(cos(a) - t * sin(a), sin(a) + t * cos(a))
            let p2 = place(cos(b) + t * sin(b), sin(b) - t * cos(b))
            let fin = k == n - 1 ? (x, y) : place(cos(b), sin(b))
            sortie.append(.cubique(p1.0, p1.1, p2.0, p2.1, fin.0, fin.1))
        }
        return sortie
    }
}

/// Le mannequin anatomique de l'appli web (face et dos, homme et femme ; tracés de react-native-body-highlighter 3.2.0,
/// licence MIT) : chaque muscle est un ou plusieurs tracés, rattaché à un groupe musculaire qui décide de sa couleur.
public enum Mannequin {
    public enum Vue: String, Sendable, CaseIterable { case face, dos }

    public struct Cadre: Equatable, Sendable {
        public let x: Double, y: Double, largeur: Double, hauteur: Double
        public init(x: Double, y: Double, largeur: Double, hauteur: Double) { self.x = x; self.y = y; self.largeur = largeur; self.hauteur = hauteur }

        /// « 39 86 651 1275 ».
        init?(_ texte: String) {
            let n = texte.split(separator: " ").compactMap { Double($0) }
            guard n.count == 4 else { return nil }
            self.init(x: n[0], y: n[1], largeur: n[2], hauteur: n[3])
        }
    }

    public struct Muscle: Sendable {
        /// Le nom du muscle dans la planche (« chest », « upper-back »…).
        public let slug: String
        /// Le groupe musculaire suivi qui lui correspond ; `nil` pour ce qui n'est pas un muscle suivi (tête, mains…).
        public let groupe: String?
        public let traces: [CheminSVG]
    }

    public struct Planche: Sendable {
        /// La zone de chaque vue (`vb`).
        public let cadres: [Vue: Cadre]
        public let contours: [Vue: CheminSVG]
        /// Tout le corps, tête et cheveux compris : le contour de la planche s'arrête aux oreilles (ou au cou).
        public let silhouettes: [Vue: CheminSVG]
        /// Le haut des cheveux et le bas des pieds.
        public let sommets: [Vue: (haut: Double, bas: Double)]
        /// Les muscles de chaque vue, dans l'ordre de dessin : les trapèzes, qui recouvrent le haut du dos, en dernier ; sans les
        /// rhomboïdes, cachés dessous, et la tête et les cheveux pleins.
        public let muscles: [Vue: [Muscle]]
        /// Les mêmes, dans l'ordre de la planche (celui où les faisceaux repèrent les muscles).
        public let musclesDansLOrdre: [Vue: [Muscle]]
    }

    /// Le groupe musculaire suivi de chaque muscle de la planche (`GROUPE_PAR_SLUG`).
    public static let groupeParSlug: [String: String] = [
        "chest": "pectoraux", "deltoids": "epaules", "trapezius": "trapezes", "biceps": "biceps", "triceps": "triceps",
        "forearm": "avant_bras", "abs": "abdos", "obliques": "abdos", "quadriceps": "quadriceps", "adductors": "adducteurs",
        "hamstring": "ischios", "gluteal": "fessiers", "calves": "mollets", "tibialis": "mollets",
        "upper-back": "dos", "lower-back": "lombaires", "rhomboids": "dos"
    ]

    /// Les groupes qui se voient de dos (`GROUPES_VUE_DOS`), et ceux des jambes (`GROUPES_BAS`).
    public static let groupesVueDos = ["dos", "trapezes", "lombaires", "ischios", "fessiers", "triceps", "mollets"]
    public static let groupesBas = ["quadriceps", "ischios", "fessiers", "mollets", "adducteurs"]

    // MARK: Les planches

    private struct EntreeMuscle: Decodable {
        let slug: String
        let traces: [String]
        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            slug = try c.decode(String.self)
            traces = try c.decode([String].self)
        }
    }

    private struct PlancheBrute: Decodable {
        let vb: [String: String]
        let contour: [String: String]
        let face: [EntreeMuscle]
        let dos: [EntreeMuscle]
    }

    /// Les trapèzes de l'app. Ceux de la planche du site sont un cerf-volant à bords droits, pointu jusqu'au bas du dos, qui
    /// découpait les dorsaux en triangles (« mal dessinés ») : ceux-ci partent du bas du crâne, suivent le cou jusqu'aux
    /// épaules, longent l'épine de l'omoplate, puis descendent en pointe jusqu'au milieu du dos ; ils recouvrent les
    /// rhomboïdes, comme sur un vrai dos. La moitié droite est le miroir de la gauche autour de la colonne. Toujours deux
    /// tracés, au même rang dans la planche.
    public static let trapezes: [Bool: [String]] = [
        false: ["M1081 240C1066 243 1051 257 1038 274C1021 296 999 309 978 318C990 326 1004 337 1017 345C1022 380 1058 452 1081 494Z",
                "M1087 240C1102 243 1117 257 1130 274C1147 296 1169 309 1190 318C1178 326 1164 337 1151 345C1146 380 1110 452 1087 494Z"],
        true: ["M1140 262C1126 264 1110 273 1098 284C1084 292 1068 295 1055 297C1064 310 1072 324 1080 333C1084 362 1112 404 1140 456Z",
               "M1146 262C1160 264 1176 273 1188 284C1202 292 1218 295 1231 297C1222 310 1214 324 1206 333C1202 362 1174 404 1146 456Z"],
    ]

    private static let planches: [Bool: Planche] = {
        guard let url = Bundle.module.url(forResource: "mannequin", withExtension: "json"),
              let donnees = try? Data(contentsOf: url),
              let brutes = try? JSONDecoder().decode([String: PlancheBrute].self, from: donnees) else { return [:] }
        func fabriquer(_ b: PlancheBrute, femme: Bool) -> Planche {
            var cadres: [Vue: Cadre] = [:], contours: [Vue: CheminSVG] = [:], muscles: [Vue: [Muscle]] = [:], ordre: [Vue: [Muscle]] = [:]
            var silhouettes: [Vue: CheminSVG] = [:], sommets: [Vue: (haut: Double, bas: Double)] = [:]
            for vue in Vue.allCases {
                if let t = b.vb[vue.rawValue], let c = Cadre(t) { cadres[vue] = c }
                if let t = b.contour[vue.rawValue] { contours[vue] = CheminSVG(t) }
                let liste = (vue == .face ? b.face : b.dos).map { e in
                    let traces = e.slug == "trapezius" && vue == .dos ? (trapezes[femme] ?? e.traces) : e.traces
                    return Muscle(slug: e.slug, groupe: groupeParSlug[e.slug], traces: traces.map(CheminSVG.init))
                }
                ordre[vue] = liste
                let dessines = liste.filter { $0.slug != "rhomboids" }.map { m in
                    m.slug == "head" || m.slug == "hair" ? Muscle(slug: m.slug, groupe: m.groupe, traces: m.traces.map(\.premierTrace)) : m
                }
                muscles[vue] = dessines.filter { $0.slug != "trapezius" } + dessines.filter { $0.slug == "trapezius" }
                let tete = dessines.filter { $0.slug == "head" || $0.slug == "hair" }.flatMap(\.traces)
                let silhouette = CheminSVG.reunion((contours[vue].map { [$0] } ?? []) + tete)
                silhouettes[vue] = silhouette
                let b = silhouette.boite(pas: 16)
                sommets[vue] = (b.y, b.y + b.hauteur)
            }
            return Planche(cadres: cadres, contours: contours, silhouettes: silhouettes, sommets: sommets, muscles: muscles, musclesDansLOrdre: ordre)
        }
        var sortie: [Bool: Planche] = [:]
        if let h = brutes["homme"] { sortie[false] = fabriquer(h, femme: false) }
        if let f = brutes["femme"] { sortie[true] = fabriquer(f, femme: true) }
        return sortie
    }()

    /// La planche du mannequin féminin ou masculin (celui que la personne a choisi dans son profil).
    public static func planche(femme: Bool) -> Planche? { planches[femme] }

    // MARK: Cadrage d'un corps

    /// Les cadrages de la vue de face (`CADRES_SILHOUETTE`).
    public static let cadreTorse = Cadre(x: 120, y: 150, largeur: 520, hauteur: 760)
    public static let cadreJambes = Cadre(x: 120, y: 650, largeur: 520, hauteur: 760)
    public static let cadreBuste = Cadre(x: 100, y: 160, largeur: 560, hauteur: 720)

    public enum Haut: String, Sendable { case buste, torse }

    /// Le cadre de la vue de dos : celui de face, décalé jusqu'à la planche du dos (`cadreSilhouette`).
    public static func cadreSilhouette(jambes: Bool, haut: Haut, vue: Vue, femme: Bool) -> Cadre {
        let base = jambes ? cadreJambes : (haut == .torse ? cadreTorse : cadreBuste)
        guard vue == .dos, let p = planche(femme: femme), let f = p.cadres[.face], let d = p.cadres[.dos] else { return base }
        return Cadre(x: base.x + d.x - f.x, y: base.y, largeur: base.largeur, hauteur: base.hauteur)
    }

    /// Le cadre que l'app dessine. Le site coupe le corps au cou, et laisse flotter les mains à côté des jambes : ici le buste garde
    /// toute la tête, et les jambes partent de la taille, sans rien à côté.
    public static func cadreDessine(jambes: Bool, haut: Haut, vue: Vue, femme: Bool) -> Cadre {
        guard let p = planche(femme: femme), let c = p.cadres[vue], let s = p.sommets[vue] else { return cadreSilhouette(jambes: jambes, haut: haut, vue: vue, femme: femme) }
        let axe = c.x + c.largeur / 2
        if jambes {
            let taille = femme ? 580.0 : 590.0
            return Cadre(x: axe - 165, y: taille, largeur: 330, hauteur: s.bas + 4 - taille)
        }
        let demi = haut == .torse ? 260.0 : 280.0, bas = haut == .torse ? 850.0 : 820.0
        return Cadre(x: axe - demi, y: s.haut - 8, largeur: 2 * demi, hauteur: bas - s.haut + 8)
    }

    public struct CadrageCorps: Equatable, Sendable {
        public let vue: Vue
        public let jambes: Bool
        public let cadre: Cadre
    }

    /// Un corps vu du côté où il travaille le plus (`cadrageCorps`) : l'arrière (`groupesVueDos`) contre l'avant, et à
    /// égalité le côté de son muscle le plus travaillé ; cadré sur les jambes quand elles font plus de la moitié du travail.
    /// `poids` : les groupes dans l'ordre où ils sont apparus, avec leur poids (exercices ou séries).
    public static func cadrage(poids: [(groupe: String, n: Double)], haut: Haut, femme: Bool) -> CadrageCorps {
        var dos = 0.0, face = 0.0, bas = 0.0, total = 0.0
        var premier: (groupe: String, n: Double)?
        for p in poids {
            total += p.n
            if groupesVueDos.contains(p.groupe) { dos += p.n } else { face += p.n }
            if groupesBas.contains(p.groupe) { bas += p.n }
            if premier == nil || p.n > premier!.n { premier = p }
        }
        let vue: Vue = dos > face || (dos == face && premier.map { groupesVueDos.contains($0.groupe) } ?? false) ? .dos : .face
        let jambes = bas * 2 > total
        return CadrageCorps(vue: vue, jambes: jambes, cadre: cadreSilhouette(jambes: jambes, haut: haut, vue: vue, femme: femme))
    }
}
