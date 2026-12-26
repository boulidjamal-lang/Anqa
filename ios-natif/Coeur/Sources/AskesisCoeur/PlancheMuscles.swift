import Foundation

/// La planche du corps (la séance en cours, « Ta semaine ») : face et dos au centre, et autour le nom des muscles, chacun relié au
/// sien, trois de chaque côté au plus. À gauche, ceux qui se voient de face ; à droite, ceux du dos ; un muscle qui se voit des deux
/// côtés (épaules, avant-bras, mollets…) prend la place libre. De haut en bas, ils suivent le corps : les traits ne se croisent pas.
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

    public var estVide: Bool { gauche.isEmpty && droite.isEmpty }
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
            .face: ["trapezes": (259, 291), "epaules": (200, 324), "pectoraux": (264, 381), "biceps": (179, 413), "avant_bras": (142, 539),
                    "abdos": (285, 501), "adducteurs": (277, 716), "quadriceps": (260, 903), "mollets": (239, 1077)],
            .dos: ["trapezes": (1183, 312), "epaules": (1267, 310), "dos": (1190, 458), "triceps": (1282, 424), "avant_bras": (1324, 545),
                   "lombaires": (1175, 560), "fessiers": (1214, 688), "adducteurs": (1172, 777), "ischios": (1227, 835), "mollets": (1196, 1132)],
        ],
    ]
}
