import Foundation

/// La fiche d'un gymbro, face à toi : qui mène cette semaine, la régularité sur 8 semaines, ses records, ce qu'il travaille, un duel sur
/// vos exercices communs et ses dernières séances (`ficheGymbroHTML`, `profilGymbroHTML`). Les textes sont ceux de l'appli web ; le gras
/// est écrit `<b>…</b>`.
public struct FaceAFace: Equatable, Sendable {
    public struct Ligne: Equatable, Sendable {
        public let libelle: String
        public let moi: String
        public let lui: String
        public let moiGagne: Bool
        public let luiGagne: Bool
    }
    /// Une semaine : la hauteur de chaque barre (en %) et le jour du lundi.
    public struct Colonne: Equatable, Sendable {
        public let jour: Int
        public let moi: Int
        public let lui: Int
        public let courante: Bool
    }
    public struct Record: Equatable, Sendable {
        public let nom: String
        public let detail: String
        public let valeur: String
    }
    public struct Muscle: Equatable, Sendable {
        public let nom: String
        public let part: Int
        public let maPart: Int
        public let largeur: Int
    }
    public struct Duel: Equatable, Sendable {
        public let nom: String
        /// « +12 kg » ou « −5 kg » ; vide s'il n'y a rien à dire.
        public let ecart: String
        public let moi: String
        public let lui: String
        /// Ma part de la barre, en %.
        public let part: Int
        public let moiGagne: Bool
        public let luiGagne: Bool
    }
    public struct Exo: Equatable, Sendable {
        public let nom: String
        public let meilleure: String
        public let series: String
    }
    public struct Seance: Equatable, Sendable {
        public let titre: String
        public let infos: String
        public let record: Bool
        public let exos: [Exo]
        /// « + 2 exercices », ou vide.
        public let plus: String
    }

    public var verdict = ""
    public var lignes: [Ligne] = []
    public var moyenneLui = "", moyenneMoi = ""
    public var dureeMoyenne = 0
    public var colonnes: [Colonne] = []
    public var records: [Record] = []
    public var recordsPlus = ""
    public var muscles: [Muscle] = []
    public var bilanDuels = ""
    public var duels: [Duel] = []
    public var seances: [Seance] = []
    /// Membre depuis…, palier de la saison, séances ce mois-ci, semaines d'affilée.
    public var depuis = ""
    public var palier = ""
    public var ceMois = ""
    public var serie = ""
    /// Il s'est entraîné aujourd'hui (l'anneau de sa bulle).
    public var aujourdHui = false
}

extension Gymbro {
    static func poidsFr(_ p: Double) -> String { JSONValeur.chaineJS(MathJS.arrondi(p * 10) / 10).replacingOccurrences(of: ".", with: ",") }

    /// `toLocaleString('fr-FR')` : l'espace fine insécable entre les milliers (et non l'espace insécable de `nombreFr`).
    static func nombreLocal(_ x: Double, _ decimales: Int) -> String {
        JSONValeur.nombreFr(x, decimales: decimales).replacingOccurrences(of: "\u{00A0}", with: "\u{202F}")
    }

    static func tonnes(_ v: Double) -> String {
        v >= 1000 ? nombreLocal(v / 1000, 1) + " t" : nombreLocal(MathJS.arrondi(v), 0) + " kg"
    }

    private static func apres(_ h: JSONValeur, _ jour: String) -> Bool {
        guard let d = h["date"]?.texte else { return false }
        return !MathJS.avant(d, jour)
    }

    private static func avant(_ h: JSONValeur, _ jour: String) -> Bool {
        guard let d = h["date"]?.texte else { return false }
        return MathJS.avant(d, jour)
    }

    private static func nomExo(_ carnet: Carnet, _ id: JSONValeur?, _ nom: JSONValeur?) -> String {
        carnet.trouver(id)?.nom ?? ((nom?.texte).flatMap { $0.isEmpty ? nil : String($0.prefix(60)) } ?? "Exercice")
    }

    /// Sa meilleure série d'un exercice dans une séance, en clair : « 86,5 kg × 8 », « +10 kg × 6 », « 12 reps » (`meilleureSerieTexte`).
    static func meilleureSerieTexte(_ e: JSONValeur, _ h: JSONValeur, carnet: Carnet) -> String {
        let exo = carnet.trouver(e["exerciceId"])
        if let m = carnet.meilleur(e["exerciceId"], dans: [h]), MathJS.nombre(m.poids) < 1000, MathJS.nombre(m.reps) < 1000 {
            return Mesure(exo).aPart ? Series.texte(exo, poids: m.poids, reps: m.reps) : poidsFr(MathJS.nombre(m.poids)) + " kg × " + JSONValeur.chaineJS(MathJS.arrondi(MathJS.nombre(m.reps)))
        }
        var reps = 0.0
        for x in Carnet.series(e) where MathJS.vrai(x) && Carnet.fait(x) {
            let r = MathJS.nombre(x["reps"], ou: 0)
            if r < 1000 { reps = MathJS.max(reps, r) }
        }
        return reps != 0 ? JSONValeur.chaineJS(reps) + " reps" : ""
    }

    /// Ses records des `jours` derniers jours (`recordsRecentsGymbro`) : par exercice, la dernière séance qui a battu tout ce qui précédait.
    static func recordsRecents(_ hist: [JSONValeur], jours: Int, aujourdHui: String, carnet: Carnet) -> [(id: String, date: String, poids: Double, reps: Int, gain: Double, nom: JSONValeur?)] {
        let tri = hist.enumerated().filter { estDateIso($0.element["date"]) }
            .sorted { a, b in
                let x = a.element["date"]?.texte ?? "", y = b.element["date"]?.texte ?? ""
                return x == y ? a.offset < b.offset : MathJS.avant(x, y)
            }.map(\.element)
        let depuis = Jours.decaler(aujourdHui, -jours)
        var ordre: [String] = []
        var parExo: [String: (id: String, date: String, poids: Double, reps: Int, gain: Double, nom: JSONValeur?)] = [:]
        for (i, h) in tri.enumerated() {
            let date = h["date"]?.texte ?? ""
            if MathJS.avant(date, depuis) { continue }
            let avant = tri.prefix(i).filter { MathJS.avant($0["date"]?.texte ?? "", date) }
            for e in Carnet.exercices(h) where e["series"]?.liste != nil {
                guard let ici = carnet.meilleur(e["exerciceId"], dans: [h]), let prec = carnet.meilleur(e["exerciceId"], dans: Array(avant)) else { continue }
                let p = MathJS.nombre(ici.poids), r = MathJS.nombre(ici.reps)
                guard p > 0 && p < 1000 && r > 0 && r < 1000, ici.valeur > prec.valeur * 1.001 else { continue }
                let id = e["exerciceId"]?.texte ?? ""
                if parExo[id] == nil { ordre.append(id) }
                parExo[id] = (id, date, p, Int(MathJS.arrondi(r)), ici.valeur - prec.valeur, e["nom"])
            }
        }
        return ordre.enumerated().compactMap { i, id in parExo[id].map { (i, $0) } }
            .sorted { a, b in
                if a.1.date != b.1.date { return MathJS.avant(b.1.date, a.1.date) }
                if a.1.gain != b.1.gain { return a.1.gain > b.1.gain }
                return a.0 < b.0
            }.map(\.1)
    }

    /// Le nombre de séries faites par groupe musculaire, dans l'ordre où les groupes apparaissent (`seriesFaitesParGroupe`).
    static func seriesParGroupe(_ hist: [JSONValeur], carnet: Carnet) -> (ordre: [String], n: [String: Int]) {
        var ordre: [String] = [], n: [String: Int] = [:]
        for h in hist {
            for e in Carnet.exercices(h) {
                guard let liste = e["series"]?.liste else { continue }
                let k = liste.filter { MathJS.vrai($0) && Carnet.fait($0) }.count
                guard let exo = carnet.trouver(e["exerciceId"]), Bibliotheque.nomsGroupes[exo.groupe] != nil, k > 0 else { continue }
                if n[exo.groupe] == nil { ordre.append(exo.groupe) }
                n[exo.groupe, default: 0] += k
            }
        }
        return (ordre, n)
    }

    private static func exercicesFaits(_ hist: [JSONValeur]) -> [String] {
        var vus: [String] = []
        for h in hist {
            for e in Carnet.exercices(h) where (e["series"]?.liste ?? []).contains(where: { MathJS.vrai($0) && Carnet.fait($0) }) {
                if let id = e["exerciceId"]?.texte, !vus.contains(id) { vus.append(id) }
            }
        }
        return vus
    }

    /// La fiche d'un gymbro face à moi (`ficheGymbroHTML`, `profilGymbroHTML`). `siennes` : ses séances partagées sur 90 jours, la plus
    /// récente d'abord ; `miennes` : les miennes sur 90 jours.
    public static func faceAFace(pseudo: String, siennes: [JSONValeur], miennes: [JSONValeur], carnet: Carnet, aujourdHui auj: String,
                                 profil: ProfilAmi?, saison: SaisonAmie?, fuseau: TimeZone = .current) -> FaceAFace {
        var f = FaceAFace()
        let lui = "@" + pseudo, lundi = Calculs.lundiDe(auj)
        func plur(_ n: Int, _ mot: String) -> String { n > 1 ? mot + "s" : mot }

        // 1. Cette semaine : le face-à-face, avec un verdict.
        func sem(_ hist: [JSONValeur]) -> (seances: Int, series: Int, volume: Int, minutes: Int) {
            let l = hist.filter { apres($0, lundi) }
            var t = (seances: l.count, series: 0, volume: 0, minutes: 0)
            for h in l { let r = resume(h, carnet: carnet); t.series += r.series; t.volume += r.volume; t.minutes += r.duree }
            return t
        }
        let a = sem(miennes), b = sem(siennes)
        func temps(_ v: Int) -> String { v != 0 ? (v >= 60 ? "\(v / 60) h " + Texte.gauche("\(v % 60)", 2, "0") : "\(v) min") : "—" }
        let lignes: [(String, Int, Int, (Int) -> String)] = [
            ("Séances", a.seances, b.seances, { String($0) }), ("Séries", a.series, b.series, { String($0) }),
            ("Volume", a.volume, b.volume, { tonnes(Double($0)) }), ("Temps", a.minutes, b.minutes, temps)
        ]
        var moi = 0, eux = 0
        for (libelle, x, y, dire) in lignes {
            if x > y { moi += 1 } else if y > x { eux += 1 }
            f.lignes.append(.init(libelle: libelle, moi: dire(x), lui: dire(y), moiGagne: x > y, luiGagne: y > x))
        }
        f.verdict = a.seances == 0 && b.seances == 0 ? "Personne ne s’est encore entraîné cette semaine"
            : moi > eux ? "Tu mènes <b>\(moi) à \(eux)</b>" : eux > moi ? "\(lui) mène <b>\(eux) à \(moi)</b>" : "<b>Égalité \(moi) partout</b>"

        // 2. Régularité : 8 semaines, une colonne par semaine pour chacun.
        let lundis = (0..<8).map { Jours.decaler(lundi, -7 * (7 - $0)) }
        func parSem(_ hist: [JSONValeur]) -> [Int] { lundis.map { l in hist.filter { apres($0, l) && avant($0, Jours.decaler(l, 7)) }.count } }
        let sm = parSem(miennes), sl = parSem(siennes)
        let maxS = max(3, sm.max() ?? 0, sl.max() ?? 0)
        f.moyenneLui = JSONValeur.nombreFr(Double(sl.reduce(0, +)) / 8, decimales: 1)
        f.moyenneMoi = JSONValeur.nombreFr(Double(sm.reduce(0, +)) / 8, decimales: 1)
        let durees = siennes.filter { apres($0, lundis[0]) }.map { resume($0, carnet: carnet).duree }.filter { $0 > 0 }
        f.dureeMoyenne = durees.isEmpty ? 0 : Int(MathJS.arrondi(Double(durees.reduce(0, +)) / Double(durees.count)))
        f.colonnes = lundis.enumerated().map { i, l in
            .init(jour: Jours.numero(l).map { Jours.civil($0).2 } ?? 0, moi: Int(MathJS.arrondi(100 * Double(sm[i]) / Double(maxS))),
                  lui: Int(MathJS.arrondi(100 * Double(sl[i]) / Double(maxS))), courante: i == 7)
        }

        // 3. Ses records des 30 derniers jours.
        let recs = recordsRecents(siennes, jours: 30, aujourdHui: auj, carnet: carnet)
        f.records = recs.prefix(4).map { r in
            let exo = carnet.trouver(.texte(r.id)), aPart = Mesure(exo).aPart
            return .init(nom: nomExo(carnet, .texte(r.id), r.nom), detail: dateRelative(r.date, aujourdHui: auj) + (aPart ? "" : " · +" + JSONValeur.nombreFr(r.gain, decimales: 1) + " kg (1RM)"),
                         valeur: aPart ? Series.texte(exo, poids: .nombre(r.poids), reps: .nombre(Double(r.reps))) : poidsFr(r.poids) + " kg × \(r.reps)")
        }
        f.recordsPlus = recs.count > 4 ? "et \(recs.count - 4) autre" + (recs.count > 5 ? "s" : "") : ""

        // 4. Ce qu'il travaille (30 jours) : sa répartition, la tienne en regard.
        let depuis30 = Jours.decaler(auj, -30)
        let gl = seriesParGroupe(siennes.filter { apres($0, depuis30) }, carnet: carnet), gm = seriesParGroupe(miennes.filter { apres($0, depuis30) }, carnet: carnet)
        let totL = gl.n.values.reduce(0, +), totM = gm.n.values.reduce(0, +)
        if totL > 0 {
            let groupes = gl.ordre.enumerated().sorted { x, y in gl.n[x.element]! == gl.n[y.element]! ? x.offset < y.offset : gl.n[x.element]! > gl.n[y.element]! }.prefix(6).map(\.element)
            f.muscles = groupes.map { g in
                let pl = Int(MathJS.arrondi(100 * Double(gl.n[g]!) / Double(totL)))
                let pm = totM > 0 ? Int(MathJS.arrondi(100 * Double(gm.n[g] ?? 0) / Double(totM))) : 0
                return .init(nom: Bibliotheque.nomGroupe(g), part: pl, maPart: pm, largeur: max(3, pl))
            }
        }

        // 5. Duel sur vos exercices communs (90 jours).
        let idsLui = Set(exercicesFaits(siennes))
        let communs = exercicesFaits(miennes).filter { idsLui.contains($0) }.compactMap { id -> (id: String, moi: Carnet.Meilleur, lui: Carnet.Meilleur)? in
            guard let m = carnet.meilleur(.texte(id), dans: miennes), let l = carnet.meilleur(.texte(id), dans: siennes), l.valeur < 2000 else { return nil }
            return (id, m, l)
        }
        let duels = communs.enumerated().sorted { x, y in
            let sx = x.element.moi.valeur + x.element.lui.valeur, sy = y.element.moi.valeur + y.element.lui.valeur
            return sx == sy ? x.offset < y.offset : sx > sy
        }.map(\.element)
        if !duels.isEmpty {
            let gagnes = duels.filter { $0.moi.valeur > $0.lui.valeur * 1.001 }.count, perdus = duels.filter { $0.lui.valeur > $0.moi.valeur * 1.001 }.count
            let n = duels.count
            f.bilanDuels = gagnes == 0 && perdus == 0 ? "À égalité sur vos <b>\(n)</b> exercice\(n > 1 ? "s" : "") communs"
                : gagnes == 0 ? "\(lui) est devant sur <b>\(perdus == n ? (n > 1 ? "les \(n)" : "le seul") : "\(perdus) sur \(n)")</b>"
                : "Tu es devant sur <b>\(gagnes)</b> exercice\(gagnes > 1 ? "s" : "") sur \(n)" + (perdus != 0 ? ", \(lui) sur <b>\(perdus)</b>" : "")
            f.duels = duels.map { o in
                let exo = carnet.trouver(.texte(o.id)), aPart = Mesure(exo).aPart
                let x = o.moi.valeur, y = o.lui.valeur
                func dit(_ v: Carnet.Meilleur) -> String { aPart ? Series.texte(exo, poids: v.poids, reps: v.reps) : JSONValeur.nombreFr(MathJS.arrondi(v.valeur)) + " kg" }
                let ecart = aPart ? 0 : Int(MathJS.arrondi(x - y))
                return .init(nom: nomExo(carnet, .texte(o.id), nil), ecart: ecart == 0 ? "" : (ecart > 0 ? "+" : "−") + "\(abs(ecart)) kg", moi: dit(o.moi), lui: dit(o.lui),
                             part: Int(MathJS.arrondi(100 * x / ((x + y) == 0 ? 1 : (x + y)))), moiGagne: x > y, luiGagne: y > x)
            }
        }

        // 6. Ses dernières séances, avec leurs exercices et la meilleure série de chacun.
        f.seances = siennes.prefix(4).map { h in
            let r = resume(h, carnet: carnet)
            let exos = Carnet.exercices(h).filter { e in (e["series"]?.liste ?? []).contains(where: { MathJS.vrai($0) && Carnet.fait($0) }) }.map { e -> FaceAFace.Exo in
                let faites = (e["series"]?.liste ?? []).filter { MathJS.vrai($0) && Carnet.fait($0) }.count
                return .init(nom: nomExo(carnet, e["exerciceId"], e["nom"]), meilleure: meilleureSerieTexte(e, h, carnet: carnet), series: "\(faites) " + plur(faites, "série"))
            }
            let infos = [dateRelative(h["date"]?.texte ?? "", aujourdHui: auj), r.duree != 0 ? "\(r.duree) min" : "", "\(r.series) " + plur(r.series, "série"), r.volume != 0 ? tonnes(Double(r.volume)) : ""]
                .filter { !$0.isEmpty }.joined(separator: " · ")
            return .init(titre: r.titre, infos: infos, record: record(h, historique: siennes, carnet: carnet) != nil, exos: Array(exos.prefix(5)),
                         plus: exos.count > 5 ? "+ \(exos.count - 5) exercice" + (exos.count > 6 ? "s" : "") : "")
        }

        // L'en-tête : depuis quand, son palier, ses séances du mois, sa série.
        if let t = profil?.membreDepuis, t > 0 {
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "fr_FR")
            fmt.timeZone = fuseau
            fmt.dateFormat = "LLLL yyyy"
            f.depuis = fmt.string(from: Date(timeIntervalSince1970: t / 1000))
        }
        let sa = Saison.de(auj)
        if let s = saison, s.saisonId == sa.id {
            let xp = Int(MathJS.max(0, MathJS.min(1e6, MathJS.arrondi(Double(s.xp)))))
            f.palier = "Palier \(min(PasseSaisonRegles.paliers, xp / PasseSaisonRegles.xpParPalier)) · \(sa.nom)"
        }
        let debutMois = String(auj.prefix(8)) + "01"
        let ceMois = siennes.filter { apres($0, debutMois) }.count
        f.ceMois = "\(ceMois) " + plur(ceMois, "séance") + " ce mois-ci"
        let serie = semainesDAffilee(siennes, aujourdHui: auj)
        f.serie = "\(serie) " + plur(serie, "semaine") + " d'affilée"
        f.aujourdHui = siennes.contains { $0["date"]?.texte == auj }
        return f
    }
}
