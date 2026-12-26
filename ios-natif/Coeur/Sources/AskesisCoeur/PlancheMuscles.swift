import Foundation

/// La planche du corps (la séance en cours, « Ta semaine ») : face et dos au centre, et autour le nom des muscles, chacun relié au
/// sien, trois de chaque côté au plus. À gauche, ceux qui se voient de face ; à droite, ceux du dos ; un muscle qui se voit des deux
/// côtés (épaules, avant-bras, mollets…) prend la place libre. De haut en bas, ils suivent le corps (`poser` : la place de chacun).
public struct PlancheMuscles: Equatable, Sendable {
    /// Un muscle nommé.
    public struct Nom: Equatable, Sendable, Identifiable {
        /// Où il en est de sa zone idéale.
        public enum Etat: Equatable, Sendable {
            /// Pas encore dedans : les séries où elle commence (« 8,5/12 »).
            case avant(String)
            case dedans
            /// Plus que ce qu'il récupère.
            case trop
        }

        public var id: String { groupe }
        public let groupe: String
        public let nom: String
        /// Ses séries sur 7 jours : « 8,5 ».
        public let series: String
        public let zone: String
        public let etat: Etat
        /// Où s'arrête son trait, dans le repère de la planche.
        public let x: Double, y: Double
        /// Pour VoiceOver : « Pectoraux : 8,5 séries en 7 jours, zone idéale à partir de 12 ».
        public let lu: String
    }

    public let gauche: [Nom]
    public let droite: [Nom]
    /// Les muscles qui n'ont pas eu de place.
    public let autres: Int

    public static let parCote = 3

    /// `muscles` : du plus au moins important, avec leurs séries sur 7 jours ; `autres` : ceux qu'on sait déjà ne pas nommer.
    public init(_ muscles: [Carnet.PoidsGroupe], autres: Int = 0, profil: [String: JSONValeur], femme: Bool) {
        var cotes: [Mannequin.Vue: [Carnet.PoidsGroupe]] = [.face: [], .dos: []]
        func libre(_ v: Mannequin.Vue) -> Bool { cotes[v]!.count < Self.parCote }
        func passer(_ rang: Int, _ de: Mannequin.Vue, _ vers: Mannequin.Vue) { cotes[vers]!.append(cotes[de]!.remove(at: rang)) }
        /// Un muscle de ce côté qui se voit aussi de l'autre.
        func mobile(_ v: Mannequin.Vue) -> Int? { cotes[v]!.lastIndex { Mannequin.vues($0.groupe).count > 1 } }

        var reste = autres
        for m in muscles where ZonesVolume.seuils(m.groupe, profil: profil) != nil {
            let vues = Mannequin.vues(m.groupe)
            if let v = vues.first(where: libre) {
                cotes[v]!.append(m)
            } else if let v = vues.first, let rang = mobile(v), libre(v.autre) {
                passer(rang, v, v.autre)
                cotes[v]!.append(m)
            } else {
                reste += 1
            }
        }
        // Un côté bien plus chargé que l'autre : un muscle qui se voit des deux y passe.
        for v in Mannequin.Vue.allCases {
            while cotes[v]!.count - cotes[v.autre]!.count > 1, let rang = mobile(v) { passer(rang, v, v.autre) }
        }

        func noms(_ v: Mannequin.Vue) -> [Nom] {
            cotes[v]!.compactMap { m -> Nom? in
                guard let z = ZonesVolume.seuils(m.groupe, profil: profil), let zone = ZonesVolume.cle(m.groupe, m.n, profil: profil),
                      let p = Mannequin.reperes[femme]?[v]?[m.groupe] else { return nil }
                let nom = Bibliotheque.nomGroupe(m.groupe), series = ZonesVolume.formatSeries(m.n), but = ZonesVolume.formatSeries(z.mav)
                let etat: Nom.Etat = zone == "mrv" ? .trop : zone == "mav" ? .dedans : .avant(but)
                let suite: String
                switch etat {
                case .avant: suite = "zone idéale à partir de \(but)"
                case .dedans: suite = "zone idéale"
                case .trop: suite = "trop"
                }
                return Nom(groupe: m.groupe, nom: nom, series: series, zone: zone, etat: etat, x: p.x, y: p.y,
                           lu: "\(nom) : \(series) série\(ZonesVolume.pluriel(m.n)) en 7 jours, \(suite)")
            }
            .sorted { $0.y < $1.y }
        }
        gauche = noms(.face)
        droite = noms(.dos)
        self.autres = reste
    }

    init(gauche: [Nom], droite: [Nom], autres: Int = 0) { self.gauche = gauche; self.droite = droite; self.autres = autres }

    public var estVide: Bool { gauche.isEmpty && droite.isEmpty }

    // MARK: La place des noms

    /// Les mesures de la planche, en points : un des deux dessins, l'écart entre eux, la ligne « FACE », « DOS » dessous, et l'ensemble.
    public static let largeurFigure = 74.0, hauteurFigure = 153.0, ecart = 2.0, pied = 157.0, hauteur = 171.0
    public static let largeurCorps = 2 * largeurFigure + ecart
    /// Le trait tourne juste à côté du corps, à cette distance.
    static let coude = 3.0
    /// Un trait passe au moins à cette distance du point d'un autre muscle (un point fait 3,6 de rayon, un trait 1,8 avec son liseré).
    static let garde = 6.0

    /// Un nom à sa place : la hauteur de sa première ligne, et son trait, du bout du mot au muscle, avec un coude.
    public struct Pose: Equatable, Sendable, Identifiable {
        public let nom: Nom
        public let aGauche: Bool
        public let y: Double
        public let debut: Double, coude: Double
        public let muscle: Point
        public var id: String { nom.groupe }
    }

    public struct Point: Equatable, Sendable {
        public let x: Double, y: Double
    }

    /// Chaque nom à sa place dans une planche de cette largeur ; `mot` : la largeur d'un nom écrit.
    public func poser(largeur: Double, femme: Bool, mot: (String) -> Double) -> [Pose] {
        guard let cadres = Mannequin.planche(femme: femme)?.cadres else { return [] }
        let bord = (largeur - Self.largeurCorps) / 2
        return Mannequin.Vue.allCases.flatMap { vue -> [Pose] in
            guard let cadre = cadres[vue] else { return [] }
            let noms = vue == .face ? gauche : droite, aGauche = vue == .face
            // Le dessin entier dans son rectangle, centré, comme l'app le dessine.
            let s = min(Self.largeurFigure / cadre.largeur, Self.hauteurFigure / cadre.hauteur)
            let x0 = bord + (aGauche ? 0 : Self.largeurFigure + Self.ecart) + (Self.largeurFigure - cadre.largeur * s) / 2
            let y0 = (Self.hauteurFigure - cadre.hauteur * s) / 2
            let points = noms.map { Point(x: x0 + ($0.x - cadre.x) * s, y: y0 + ($0.y - cadre.y) * s) }
            let coude = aGauche ? bord - Self.coude : largeur - bord + Self.coude
            let ordre = Self.ordre(points, coude: coude)
            let hauteurs = Self.repartir(ordre.map { points[$0].y })
            return ordre.indices.map { i in
                let k = ordre[i], bout = mot(noms[k].nom) + 7
                return Pose(nom: noms[k], aGauche: aGauche, y: hauteurs[i], debut: aGauche ? bout : largeur - bout, coude: coude, muscle: points[k])
            }
        }
    }

    /// La hauteur de chaque nom : un peu au-dessus de son muscle, assez loin des autres, et tous au-dessus du bas de la planche.
    static func repartir(_ muscles: [Double]) -> [Double] {
        guard let premier = muscles.first else { return [] }
        let haut = 14.0, bas = 112.0, n = Double(muscles.count - 1)
        let pas = n > 0 ? min(64, (bas - haut) / n) : 0
        var y = min(max(premier - 14, haut), bas - n * pas)
        return muscles.indices.map { i in
            if i > 0 { y = min(max(y + pas, muscles[i] - 14), bas - (n - Double(i)) * pas) }
            return y
        }
    }

    /// Dans quel ordre écrire les noms : de haut en bas comme les muscles, sauf si un trait passait alors sur le point d'un autre, ou le
    /// croisait (les pectoraux, entre l'épaule et le biceps).
    static func ordre(_ points: [Point], coude: Double) -> [Int] {
        var meilleur = Array(points.indices), moindre = Double.infinity
        for essai in permutations(Array(points.indices)) {
            let gene = Self.gene(essai.map { points[$0] }, coude: coude)
            if gene < moindre - 0.001 { (meilleur, moindre) = (essai, gene) }
        }
        return meilleur
    }

    /// Ce qui gêne dans un ordre : les traits qui se croisent, ceux qui passent trop près d'un point ; puis, un peu, des noms loin de leur muscle.
    static func gene(_ points: [Point], coude: Double) -> Double {
        let hauteurs = repartir(points.map(\.y))
        var total = 0.0
        for i in points.indices {
            let a = Point(x: coude, y: hauteurs[i])
            total += abs(hauteurs[i] - points[i].y) / 100
            for j in points.indices where j != i {
                total += 10 * max(0, garde - distance(points[j], a, points[i]))
                if i < j && seCroisent(a, points[i], Point(x: coude, y: hauteurs[j]), points[j]) { total += 100 }
            }
        }
        return total
    }

    private static func permutations(_ l: [Int]) -> [[Int]] {
        l.count < 2 ? [l] : l.indices.flatMap { i in
            var reste = l
            let premier = reste.remove(at: i)
            return permutations(reste).map { [premier] + $0 }
        }
    }

    /// La distance d'un point à un segment.
    static func distance(_ p: Point, _ a: Point, _ b: Point) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
        let t = l == 0 ? 0 : min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l))
        return hypot(p.x - a.x - t * dx, p.y - a.y - t * dy)
    }

    static func seCroisent(_ a: Point, _ b: Point, _ c: Point, _ d: Point) -> Bool {
        func cote(_ p: Point, _ q: Point, _ r: Point) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        return cote(a, b, c) * cote(a, b, d) < 0 && cote(c, d, a) * cote(c, d, b) < 0
    }
}

extension Mannequin.Vue {
    var autre: Mannequin.Vue { self == .face ? .dos : .face }
}

extension Mannequin {
    /// Les côtés du corps où un muscle se voit bien, le meilleur d'abord.
    static func vues(_ groupe: String) -> [Vue] {
        switch groupe {
        case "epaules", "avant_bras", "adducteurs": return [.face, .dos]
        case "trapezes", "mollets": return [.dos, .face]
        case "pectoraux", "biceps", "abdos", "quadriceps": return [.face]
        default: return [.dos]
        }
    }

    /// Le milieu de chaque muscle, là où s'arrête son trait : à gauche du dessin de face, à droite de celui du dos (femme ou non, puis
    /// le côté). Écrit par `Dessins/corps/reperes.js` d'après les couleurs du corps, dans le repère de la planche.
    static let reperes: [Bool: [Vue: [String: (x: Double, y: Double)]]] = [
        false: [
            .face: ["trapezes": (317, 297), "epaules": (219, 357), "pectoraux": (304, 372), "biceps": (202, 441), "avant_bras": (176, 558),
                    "abdos": (330, 462), "adducteurs": (328, 762), "quadriceps": (282, 871), "mollets": (272, 1067)],
            .dos: ["trapezes": (1127, 316), "epaules": (1233, 349), "dos": (1148, 473), "triceps": (1234, 448), "avant_bras": (1275, 569),
                   "lombaires": (1118, 594), "fessiers": (1147, 684), "adducteurs": (1107, 797), "ischios": (1157, 876), "mollets": (1161, 1066)],
        ],
        true: [
            .face: ["trapezes": (260, 285), "epaules": (200, 323), "pectoraux": (264, 381), "biceps": (179, 413), "avant_bras": (142, 539),
                    "abdos": (285, 501), "adducteurs": (277, 716), "quadriceps": (260, 903), "mollets": (239, 1077)],
            .dos: ["trapezes": (1183, 312), "epaules": (1267, 310), "dos": (1190, 458), "triceps": (1282, 424), "avant_bras": (1324, 545),
                   "lombaires": (1175, 560), "fessiers": (1214, 688), "adducteurs": (1172, 777), "ischios": (1227, 835), "mollets": (1196, 1132)],
        ],
    ]
}
