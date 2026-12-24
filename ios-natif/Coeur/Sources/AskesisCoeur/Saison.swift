import Foundation

/// Le passe de saison de l'appli web : une saison dure deux mois (janvier-février, mars-avril…), puis les paliers
/// repartent de zéro. L'XP se gagne en s'entraînant, en notant ses journées et en relevant les trois défis de la
/// semaine : 50 paliers de 250 XP, une récompense tous les 5. Tout se recalcule d'après les données (une séance
/// supprimée retire son XP).
///
/// Les défis entre gymbros gagnés (gardés sur l'appareil, comme sur le site) comptent dans l'XP de la saison de leur dernier jour.
public struct Saison: Equatable, Sendable, Identifiable {
    public let id: String
    public let annee: Int
    public let debut: String
    public let fin: String
    public let nom: String
    /// Les deux couleurs de la saison (`#rrggbb`).
    public let c1: String
    public let c2: String

    static let toutes: [(nom: String, c1: String, c2: String)] = [
        ("Résolution", "#38bdf8", "#6366f1"),   // janvier-février
        ("Éveil", "#34d399", "#0d9488"),        // mars-avril
        ("Ascension", "#fbbf24", "#f97316"),    // mai-juin
        ("Canicule", "#fb7185", "#e11d48"),     // juillet-août
        ("Rentrée", "#a78bfa", "#7c3aed"),      // septembre-octobre
        ("Forge", "#fb923c", "#dc2626"),        // novembre-décembre
    ]

    /// La saison d'un jour (`saisonDe`).
    public static func de(_ jour: String) -> Saison {
        func deux(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        let a = Int(MathJS.nombre(.texte(String(jour.prefix(4))), ou: 0))
        let mois = Int(MathJS.nombre(.texte(String(jour.dropFirst(5).prefix(2))), ou: 0))
        // `Math.floor((mois - 1) / 2)` : un mois qui n'en est pas un tombe dans la première ou la dernière saison.
        let k = Swift.min(5, Swift.max(0, Int(((Double(mois) - 1) / 2).rounded(.down))))
        let debut = "\(a)-\(deux(2 * k + 1))-01"
        let suivante = k == 5 ? "\(a + 1)-01-01" : "\(a)-\(deux(2 * k + 3))-01"
        let s = toutes[k]
        return Saison(id: "\(a)-\(k + 1)", annee: a, debut: debut, fin: Jours.decaler(suivante, -1), nom: s.nom, c1: s.c1, c2: s.c2)
    }

    /// Une saison d'après son identifiant « 2026-6 » (`saisonParId`).
    public static func parId(_ id: String) -> Saison? {
        let p = id.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 2, p[0].count == 4, p[0].utf8.allSatisfy({ (48...57).contains($0) }), p[1].count == 1, let k = Int(p[1]), (1...6).contains(k) else { return nil }
        return de("\(p[0])-\(2 * k - 1 < 10 ? "0" : "")\(2 * k - 1)-01")
    }
}

public enum PasseSaisonRegles {
    public static let xpParPalier = 250, paliers = 50

    /// Ce que chaque geste rapporte (`XP_GAINS`).
    public static let gainMuscu = 100, gainCardio = 60, gainRecord = 50, gainJournee = 30, gainEau = 15, gainPesee = 10
    public static let gainDefiSemaine = 150, gainDefiGymbro = 200

    public struct Recompense: Equatable, Sendable, Identifiable {
        public enum Sorte: String, Sendable { case cadre, badge }
        public var id: Int { palier }
        public let palier: Int
        public let sorte: Sorte
        public let cle: String
        public let nom: String
    }

    /// Une récompense tous les 5 paliers (`RECOMPENSES_SAISON`).
    public static let recompenses: [Recompense] = [
        .init(palier: 5, sorte: .cadre, cle: "bronze", nom: "Cadre Bronze"),
        .init(palier: 10, sorte: .badge, cle: "bronze", nom: "Badge Bronze"),
        .init(palier: 15, sorte: .cadre, cle: "argent", nom: "Cadre Argent"),
        .init(palier: 20, sorte: .badge, cle: "argent", nom: "Badge Argent"),
        .init(palier: 25, sorte: .cadre, cle: "or", nom: "Cadre Or"),
        .init(palier: 30, sorte: .badge, cle: "or", nom: "Badge Or"),
        .init(palier: 35, sorte: .cadre, cle: "neon", nom: "Cadre Néon"),
        .init(palier: 40, sorte: .badge, cle: "platine", nom: "Badge Platine"),
        .init(palier: 45, sorte: .cadre, cle: "legende", nom: "Cadre Légende"),
        .init(palier: 50, sorte: .badge, cle: "legende", nom: "Badge Légende"),
    ]
}

/// Un des défis de la semaine (`DEFIS_SEMAINE`).
public struct DefiSemaine: Equatable, Sendable, Identifiable {
    public var id: String { cle }
    public let cle: String
    public let nom: String
    /// Le nom court, pour le bandeau (`COURTS_DEFIS`).
    public let court: String
    public let but: Int
    public let fait: Int
    public var ok: Bool { fait >= but }

    /// Ce qu'il reste à faire, en toutes lettres (« Encore 2 séances d'ici dimanche soir »).
    public var suite: String {
        let n = but - fait, s = n > 1 ? "s" : ""
        guard n > 0 else { return "Relevé cette semaine, bravo\u{a0}!" }
        let quoi: String
        switch cle {
        case "muscu", "cardio": quoi = "séance" + s
        case "journees": quoi = "journée\(s) à noter"
        case "eau": quoi = "jour\(s) avec ton eau atteinte"
        default: quoi = "pesée" + s
        }
        return "Encore \(n) \(quoi) d'ici dimanche soir"
    }

    static let regles: [String: (nom: String, court: String, but: Int)] = [
        "muscu": ("3 séances de muscu", "Muscu", 3),
        "journees": ("5 journées notées", "Journées", 5),
        "cardio": ("2 séances de cardio", "Cardio", 2),
        "eau": ("4 jours d'eau atteints", "Eau", 4),
        "pesee": ("3 pesées", "Pesées", 3),
    ]
}

/// Ce que chaque jour de la saison apporte (`statsJoursSaison`).
struct JourSaison: Equatable {
    var muscu = 0, cardio = 0, records = 0
    var notee = false, eau = false, pesee = false
}

/// Le passe d'une saison à un jour donné (`passeSaison`).
public struct PasseSaison: Equatable, Sendable {
    public struct Detail: Equatable, Sendable {
        public var muscu = 0, cardio = 0, record = 0, journee = 0, eau = 0, pesee = 0, defiSemaine = 0, defiGymbro = 0
        public var total: Int { muscu + cardio + record + journee + eau + pesee + defiSemaine + defiGymbro }
    }

    public let saison: Saison
    public let xp: Int
    public let palier: Int
    public let detail: Detail
    /// Les trois défis de la semaine en cours, `nil` si la saison n'a pas encore commencé.
    public let semaine: [DefiSemaine]?
    /// Les jours qui restent à la saison, aujourd'hui compris.
    public let reste: Int

    /// L'XP gagnée depuis le début du palier en cours (un palier plein une fois le dernier atteint).
    public var xpDuPalier: Int { palier >= PasseSaisonRegles.paliers ? PasseSaisonRegles.xpParPalier : xp - palier * PasseSaisonRegles.xpParPalier }
    public var xpAvantSuivant: Int { PasseSaisonRegles.xpParPalier - xpDuPalier }
    /// La part du palier en cours, de 2 à 100 % (la barre garde toujours un trait).
    public var pourcentage: Int { palier >= PasseSaisonRegles.paliers ? 100 : Swift.max(2, Int(MathJS.arrondi(Double(xpDuPalier) / Double(PasseSaisonRegles.xpParPalier) * 100))) }
    public var prochaineRecompense: PasseSaisonRegles.Recompense? { PasseSaisonRegles.recompenses.first { $0.palier > palier } }
    public var recompensesGagnees: [PasseSaisonRegles.Recompense] { PasseSaisonRegles.recompenses.filter { $0.palier <= palier } }
}

/// Une saison terminée, gardée pour la vitrine (`saisonsPassees`).
public struct SaisonPassee: Equatable, Sendable, Identifiable {
    public let saison: Saison
    public let palier: Int
    public let xp: Int
    public var id: String { saison.id }
}

extension Calculs {
    /// Ce que chaque jour de la saison apporte : séances (2 comptées par jour au plus), records (3 au plus), journée
    /// notée (60 % de la cible au moins, comme pour les moyennes), eau atteinte, pesée.
    func statsJoursSaison(_ s: Saison, fin: String) -> [String: JourSaison] {
        var st: [String: JourSaison] = [:]
        for h in seances {
            guard let d = h["date"]?.texte, !MathJS.avant(d, s.debut), !MathJS.avant(fin, d) else { continue }
            var j = st[d] ?? JourSaison()
            j.muscu += 1
            for e in h["exercices"]?.liste ?? [] {
                for x in e["series"]?.liste ?? [] where MathJS.vrai(x["fait"]) && MathJS.vrai(x["record"]) { j.records += 1 }
            }
            st[d] = j
        }
        for c in seancesCardio() where !MathJS.avant(c.jour, s.debut) && !MathJS.avant(fin, c.jour) {
            var j = st[c.jour] ?? JourSaison()
            j.cardio += 1
            st[c.jour] = j
        }
        // Le seuil d'une journée notée : 60 % de l'objectif d'un jour sans sport. Pris sur aujourd'hui tel quel, une
        // séance ajoutée relevait le seuil de toute la saison.
        let vide: JSONValeur = .objet(["meals": .objet([:]), "workouts": .liste([]), "steps": .nombre(0)])
        let cible = MathJS.nombre(.nombre(cibles(journee: vide, jour: aujourdHui, sansSemaine: true).cible), ou: 2000)
        var d = s.debut, garde = 0
        while !MathJS.avant(fin, d) {
            garde += 1
            if garde > 4000 { break }
            defer { d = Jours.decaler(d, 1) }
            guard let j = journees[d], !j.estNul else { continue }
            let eau = MathJS.nombre(j["eauMl"], ou: 0)
            let notee = MathJS.vrai(j["meals"]) && Calculs.totaux(j).kcal >= cible * 0.6
            let pesee = MathJS.nombre(j["weight"]) > 0
            if eau == 0 && !notee && !pesee && st[d] == nil { continue }
            var x = st[d] ?? JourSaison()
            x.notee = notee
            x.pesee = pesee
            x.eau = eau > 0 && eau >= quotaEau(d)
            st[d] = x
        }
        return st
    }

    /// Les trois défis d'une semaine : deux fixes, le troisième change chaque semaine (`defisSemaine`).
    func defisSemaine(lundi: String, st: [String: JourSaison], s: Saison, fin: String) -> [DefiSemaine] {
        let n = Int(MathJS.arrondi(Double(Jours.numero(lundi) ?? 0) / 7))
        let tournant = ["cardio", "eau", "pesee"][((n % 3) + 3) % 3]
        return ["muscu", "journees", tournant].map { cle in
            let r = DefiSemaine.regles[cle]!
            var fait = 0
            for i in 0..<7 {
                let d = Jours.decaler(lundi, i)
                guard !MathJS.avant(d, s.debut), !MathJS.avant(fin, d), let j = st[d] else { continue }
                switch cle {
                case "muscu": fait += Swift.min(2, j.muscu)
                case "journees": fait += j.notee ? 1 : 0
                case "cardio": fait += Swift.min(2, j.cardio)
                case "eau": fait += j.eau ? 1 : 0
                default: fait += j.pesee ? 1 : 0
                }
            }
            return DefiSemaine(cle: cle, nom: r.nom, court: r.court, but: r.but, fait: Swift.min(r.but, fait))
        }
    }

    /// Le passe d'une saison (la saison en cours si on n'en donne pas) à aujourd'hui (`passeSaison`).
    public func passeSaison(_ saison: Saison? = nil) -> PasseSaison {
        let auj = aujourdHui
        let s = saison ?? Saison.de(auj)
        let fin = MathJS.avant(auj, s.fin) ? auj : s.fin
        var detail = PasseSaison.Detail()
        var semaine: [DefiSemaine]?
        if !MathJS.avant(fin, s.debut) {
            let st = statsJoursSaison(s, fin: fin)
            for j in st.values {
                detail.muscu += Swift.min(2, j.muscu) * PasseSaisonRegles.gainMuscu
                detail.cardio += Swift.min(2, j.cardio) * PasseSaisonRegles.gainCardio
                detail.record += Swift.min(3, j.records) * PasseSaisonRegles.gainRecord
                if j.notee { detail.journee += PasseSaisonRegles.gainJournee }
                if j.eau { detail.eau += PasseSaisonRegles.gainEau }
                if j.pesee { detail.pesee += PasseSaisonRegles.gainPesee }
            }
            let lundiAuj = Calculs.lundiDe(auj)
            var l = Calculs.lundiDe(s.debut), garde = 0
            while !MathJS.avant(fin, l) {
                garde += 1
                if garde > 600 { break }
                let d = defisSemaine(lundi: l, st: st, s: s, fin: fin)
                detail.defiSemaine += d.filter(\.ok).count * PasseSaisonRegles.gainDefiSemaine
                if l == lundiAuj { semaine = d }
                l = Jours.decaler(l, 7)
            }
            detail.defiGymbro = defisGagnes.filter { !MathJS.avant($0.fin, s.debut) && !MathJS.avant(s.fin, $0.fin) }.count * PasseSaisonRegles.gainDefiGymbro
        }
        let xp = detail.total
        let ecart = (Jours.numero(s.fin) ?? 0) - (Jours.numero(auj) ?? 0)
        return PasseSaison(saison: s, xp: xp, palier: Swift.min(PasseSaisonRegles.paliers, xp / PasseSaisonRegles.xpParPalier), detail: detail,
                           semaine: semaine, reste: Swift.max(0, ecart + 1))
    }

    /// Les saisons terminées (18 au plus), de la plus récente à la plus ancienne : leurs récompenses restent acquises
    /// (`saisonsPassees`). Une saison sans XP n'y figure pas.
    public func saisonsPassees() -> [SaisonPassee] {
        var premier: String?
        let dates = Array(journees.keys) + seances.compactMap { $0["date"]?.texte }
        for d in dates where Assainir.estJour(d) && (premier == nil || MathJS.avant(d, premier!)) { premier = d }
        guard let premier else { return [] }
        var liste: [SaisonPassee] = []
        var x = Saison.de(Jours.decaler(Saison.de(aujourdHui).debut, -1))
        while !MathJS.avant(x.fin, premier) && liste.count < 18 {
            let p = passeSaison(x)
            if p.xp > 0 { liste.append(SaisonPassee(saison: x, palier: p.palier, xp: p.xp)) }
            x = Saison.de(Jours.decaler(x.debut, -1))
        }
        return liste
    }

    /// Le plus haut palier atteint, saison en cours et saisons passées (`palierMax`) : celui qui ouvre les cadres.
    public func palierMax(_ p: PasseSaison? = nil, passees: [SaisonPassee]? = nil) -> Int {
        Swift.max((p ?? passeSaison()).palier, (passees ?? saisonsPassees()).map(\.palier).max() ?? 0)
    }
}
