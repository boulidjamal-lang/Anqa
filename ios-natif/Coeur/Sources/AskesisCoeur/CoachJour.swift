import Foundation

/// Ce que le coach propose de faire d'un geste : le libellé du bouton, et ce qu'il ouvre (`actionRecette`, `boutonCoachHTML`).
public struct ActionCoach: Equatable, Sendable {
    public enum Geste: Equatable, Sendable {
        /// Ouvre la feuille d'ajout du repas (`ouvrirFeuilleRepas`).
        case ajouterAuRepas(String)
        /// Ouvre la fiche d'une recette, pour ce repas (`ouvrirFicheRecette`).
        case recette(id: JSONValeur, repas: String)
        /// Boit un verre (`ajouterEau`).
        case boireEau(Int)
        /// Montre le programme (`apercuProgramme`).
        case apercuProgramme(JSONValeur)
        /// « Pas de séance aujourd'hui » (`definirSeanceDuJour(false)`).
        case retirerSeanceDuJour
        /// Progrès › Muscu (`ouvrirStats('muscu')`).
        case voirMuscles
        /// Ouvre la saisie du cardio (`ouvrirCardio`).
        case noterCardio
        /// Ouvre la pesée (`ouvrirSaisieRapide('poids')`).
        case peser
    }

    public let libelle: String
    public let geste: Geste

    /// L'appel que l'appli web écrit dans le bouton : sert à comparer les deux.
    public var faire: String {
        switch geste {
        case .ajouterAuRepas(let r): return "ouvrirFeuilleRepas('\(r)')"
        case .recette(let id, let r): return "ouvrirFicheRecette(\(id.json), '\(r)')"
        case .boireEau(let ml): return "ajouterEau(\(ml))"
        case .apercuProgramme(let id): return "apercuProgramme(\(id.json))"
        case .retirerSeanceDuJour: return "definirSeanceDuJour(false)"
        case .voirMuscles: return "ouvrirStats('muscu')"
        case .noterCardio: return "ouvrirCardio()"
        case .peser: return "ouvrirSaisieRapide('poids')"
        }
    }
}

/// Un constat du coach, du plus important au moins important : un texte (HTML comme dans l'appli web : `<b>` pour ce qui
/// compte, les noms venus des données échappés), une icône, une action.
public struct ConstatCoach: Equatable, Sendable, Identifiable {
    public var id: String { cle }
    public let cle: String
    public let prio: Int
    public let icone: String
    public let texte: String
    public let action: ActionCoach?
    /// Le même constat en une phrase ou deux, sans ce que l'écran Jour montre déjà (propre à cette app ; `nil` : le texte est déjà court).
    public let court: String?

    public init(cle: String, prio: Int, icone: String, texte: String, action: ActionCoach?, court: String? = nil) {
        self.cle = cle
        self.prio = prio
        self.icone = icone
        self.texte = texte
        self.action = action
        self.court = court
    }

    /// Ce que la carte de l'écran Jour écrit : le constat en bref. Le texte entier est dans l'analyse complète.
    public var enBref: ConstatCoach {
        court.map { ConstatCoach(cle: cle, prio: prio, icone: icone, texte: $0, action: action) } ?? self
    }
}

extension ActionCoach {
    /// Le bouton de la carte de l'écran Jour, en deux mots ; `nil` quand l'écran l'a déjà sous le doigt : ajouter à un repas (le
    /// « + » de la barre), boire (celui de la gourde).
    public var raccourci: String? {
        switch geste {
        case .ajouterAuRepas, .boireEau: return nil
        case .apercuProgramme: return "Voir la séance"
        case .retirerSeanceDuJour: return "Retirer la séance"
        case .recette, .voirMuscles, .noterCardio, .peser: return libelle
        }
    }
}

extension ConstatCoach {
    /// Un morceau du texte : en gras (`<b>`) ou non.
    public struct Segment: Equatable, Sendable {
        public let texte: String
        public let gras: Bool
    }

    /// Le texte du constat, lu : les `<b>` deviennent du gras, les caractères échappés reviennent (`&amp;`, `&lt;`, `&gt;`, `&quot;`, `&#39;`).
    public var segments: [Segment] {
        var liste: [Segment] = []
        var gras = false
        var reste = Substring(texte)
        func decoder(_ t: Substring) -> String {
            t.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
        }
        while !reste.isEmpty {
            if reste.hasPrefix("<b>") { gras = true; reste = reste.dropFirst(3); continue }
            if reste.hasPrefix("</b>") { gras = false; reste = reste.dropFirst(4); continue }
            let fin = reste.range(of: "<b>")?.lowerBound.utf16Offset(in: reste) ?? Int.max
            let fin2 = reste.range(of: "</b>")?.lowerBound.utf16Offset(in: reste) ?? Int.max
            let limite = Swift.min(fin, fin2)
            let coupe = limite == Int.max ? reste.endIndex : reste.index(reste.startIndex, offsetBy: limite)
            let morceau = reste[reste.startIndex..<coupe]
            if !morceau.isEmpty { liste.append(Segment(texte: decoder(morceau), gras: gras)) }
            reste = reste[coupe...]
        }
        return liste
    }

    /// Le texte brut, sans balises (pour la voix et les tests).
    public var texteBrut: String { segments.map(\.texte).joined() }
}

/// Ce qu'il faut savoir en plus des données du compte pour que le coach parle : le jour affiché, ce qui a déjà été mangé
/// (pour varier les idées), les recettes, l'heure, le pseudo.
public struct ContexteCoach {
    public var jour: String
    public var carnet: Carnet
    /// Tout ce qui a été mangé (`historique()`).
    public var aliments: [AlimentConnu]
    /// Les recettes de la personne (`recettesPerso`).
    public var recettesPerso: [JSONValeur]
    public var maintenant: Date
    /// Le pseudo du compte, s'il y en a un.
    public var pseudo: String?
    /// La séance en cours (`musculationSessionActive`), s'il y en a une.
    public var seanceActive: JSONValeur?

    public init(jour: String, carnet: Carnet, aliments: [AlimentConnu], recettesPerso: [JSONValeur] = [], maintenant: Date,
                pseudo: String? = nil, seanceActive: JSONValeur? = nil) {
        self.jour = jour
        self.carnet = carnet
        self.aliments = aliments
        self.recettesPerso = recettesPerso
        self.maintenant = maintenant
        self.pseudo = pseudo
        self.seanceActive = seanceActive
    }
}

/// Le coach du jour (`analyseCoach`) : sans IA ni réseau, des règles qui lisent la journée, la semaine, les séances et le
/// poids, et rendent les constats du plus important au moins important. Les phrases changent d'un jour à l'autre, jamais
/// d'un affichage à l'autre.
enum Coach {
    static let repas = ["breakfast", "lunch", "snack", "dinner"]
    static let auRepas = ["breakfast": "au petit-déjeuner", "lunch": "au déjeuner", "snack": "à la collation", "dinner": "au dîner"]
    static let momentRepas = ["breakfast": "le petit-déjeuner", "lunch": "midi", "snack": "la collation", "dinner": "ce soir"]
    static let groupesPrincipaux = ["pectoraux", "dos", "epaules", "quadriceps", "ischios", "fessiers", "biceps", "triceps"]
    static let seuilsPas = [5000.0, 7500, 10000]
    static let paliersSerie = [7, 14, 21, 30, 50, 75, 100, 150, 200, 365]

    struct Idee: Equatable {
        var nom: String
        var portion: String
        var kcal: Double
        var p: Double
        var famille: String
        var repas: [String] = []
    }

    static let idees: [Idee] = [
        Idee(nom: "Skyr nature", portion: "150 g", kcal: 95, p: 16, famille: "🥣", repas: ["breakfast", "snack"]),
        Idee(nom: "2 œufs", portion: "", kcal: 150, p: 13, famille: "🥚", repas: ["breakfast", "lunch", "dinner"]),
        Idee(nom: "Thon au naturel", portion: "1 boîte", kcal: 115, p: 26, famille: "🐟", repas: ["lunch", "dinner"]),
        Idee(nom: "Crevettes", portion: "150 g", kcal: 150, p: 32, famille: "🦐", repas: ["lunch", "dinner"]),
        Idee(nom: "Blanc de poulet", portion: "120 g", kcal: 160, p: 33, famille: "🍗", repas: ["lunch", "dinner"]),
        Idee(nom: "Lentilles", portion: "200 g cuites", kcal: 230, p: 18, famille: "🫘", repas: ["lunch", "dinner"]),
        Idee(nom: "Shaker de whey", portion: "30 g", kcal: 115, p: 23, famille: "whey", repas: ["breakfast", "snack"])
    ]

    static let famillesAnimales = ["🍗", "🐟", "🥩", "🦐", "🦪", "🥓"]
    static let famillesHabituelles = famillesAnimales + ["🍺", "🍷", "🍸", "whey"]

    private static let reWhey = try! NSRegularExpression(pattern: #"\b(whey|isolat|proteines? en poudre|shakers?)\b"#)
    private static let rePorc = try! NSRegularExpression(
        pattern: #"\b(porc|jambons?|jambonneau|lardons?|bacon|saucisses?|saucissons?|chorizo|rillettes|chipolatas?|andouilles?|andouillettes?|boudin|lard|saindoux|poitrine|pancetta|guanciale|coppa|speck|mortadelle|salami|rosette)\b"#)
    private static let rePasPorc = try! NSRegularExpression(pattern: #"\b(dinde|poulet|volaille|boeuf|veau|agneau|halal)\b"#)

    private static func contient(_ re: NSRegularExpression, _ t: String) -> Bool {
        re.firstMatch(in: t, range: NSRange(location: 0, length: (t as NSString).length)) != nil
    }

    /// `escapeHtml`.
    static func echapper(_ s: String) -> String {
        var r = ""
        for c in s {
            switch c {
            case "&": r += "&amp;"
            case "<": r += "&lt;"
            case ">": r += "&gt;"
            case "\"": r += "&quot;"
            case "'": r += "&#39;"
            default: r.append(c)
            }
        }
        return r
    }

    /// `fr(n)` : un entier à la française.
    static func fr(_ n: Double) -> String { nf(MathJS.arrondi(n), 0) }

    /// `toLocaleString('fr-FR')` : les milliers sont séparés par une espace fine insécable.
    static func nf(_ x: Double, _ decimales: Int) -> String {
        JSONValeur.nombreFr(x, decimales: decimales).replacingOccurrences(of: "\u{a0}", with: "\u{202f}")
    }

    /// `kg(n)` : au dixième près.
    static func kg(_ n: Double) -> String { nf(MathJS.arrondi(n * 10) / 10, 3) }

    /// `partProteinesAttendue` : la part des protéines du jour qu'on a en général à cette heure.
    static func partProteinesAttendue(_ h: Double) -> Double {
        let pts: [(Double, Double)] = [(7, 0), (10, 0.2), (14, 0.55), (17, 0.65), (21, 1)]
        if h <= pts[0].0 { return 0 }
        for i in 1..<pts.count {
            let (h0, v0) = pts[i - 1], (h1, v1) = pts[i]
            if h <= h1 { return v0 + (v1 - v0) * (h - h0) / (h1 - h0) }
        }
        return 1
    }

    /// `repasAVenir` : le repas à venir selon l'heure, en sautant ceux déjà notés.
    static func repasAVenir(_ journee: JSONValeur?, _ h: Double) -> String {
        var i = h < 10 ? 0 : h < 14 ? 1 : h < 17 ? 2 : 3
        while i < 3 && !((journee?["meals"]?[repas[i]]?.liste ?? []).isEmpty) { i += 1 }
        return repas[i]
    }

    /// `variante` : une formulation parmi plusieurs, la même toute la journée.
    static func variante(_ jour: String, _ cle: String, _ options: [String]) -> String {
        var x: UInt32 = 7
        for u in (jour + "|" + cle).utf16 { x = UInt32(truncatingIfNeeded: UInt64(x) &* 31 &+ UInt64(u)) }
        return options[Int(x) % options.count]
    }

    /// `liste` : « a, b et c ».
    static func liste(_ mots: [String]) -> String {
        mots.count > 1 ? mots.dropLast().joined(separator: ", ") + " et " + mots[mots.count - 1] : mots.joined()
    }

    /// `hachage` : l'empreinte FNV-1a d'un texte, pour mélanger sans hasard.
    static func hachage(_ s: String) -> UInt32 {
        var x: UInt32 = 2166136261
        for u in s.utf16 { x ^= UInt32(u); x = x &* 16777619 }
        return x
    }

    static func estPorc(_ nom: String) -> Bool {
        let n = Calculs.normaliserRecherche(.texte(nom))
        return contient(rePorc, n) && !contient(rePasPorc, n)
    }

    /// `familleAliment` : volaille, poisson, œufs, laitages… ou `nil`.
    static func famille(_ nom: String, profil: [String: JSONValeur]) -> String? {
        if contient(reWhey, Calculs.normaliserRecherche(.texte(nom))) { return "whey" }
        let i = IconesAliments.de(nom, profil: profil)
        return i == "🍳" ? "🥚" : i == "🥛" ? "🥣" : i == IconesAliments.parDefaut ? nil : i
    }
}

extension Calculs {
    /// Les familles des aliments d'une journée (ce qu'on a déjà mangé aujourd'hui).
    private func famillesDuJour(_ journee: JSONValeur?) -> Set<String> {
        var deja = Set<String>()
        for (_, l) in journee?["meals"]?.objet ?? [:] {
            for it in l.liste ?? [] {
                if let f = Coach.famille(it["name"]?.chaineJSOuVide ?? "", profil: profil) { deja.insert(f) }
            }
        }
        return deja
    }

    /// `ideesProteines` : une ou deux idées pour combler le manque de protéines au repas à venir.
    func ideesProteines(_ c: ContexteCoach, repas: String, reste: Double, manque: Double) -> [Coach.Idee] {
        let deja = famillesDuJour(journees[c.jour])
        var parFamille: [Coach.Idee] = []
        var connues = Set<String>()
        let recent = Jours.decaler(aujourdHui, -60)
        for e in c.aliments {
            let f = Coach.famille(e.nom, profil: profil)
            if let f { connues.insert(f) }
            if !(e.kcal100 > 0) || e.p100 / e.kcal100 * 100 < 8 || Double(e.fois) < 2 || MathJS.avant(e.dernierJour, recent) { continue }
            let ici = Double(e.repas[repas] ?? 0)
            let plat = f.map { ["🍗", "🐟", "🥩", "🦐", "🫘"].contains($0) } ?? false
            if ici < 2 || ici / Double(e.fois) < (plat && (repas == "breakfast" || repas == "snack") ? 0.5 : 0.3) { continue }
            let g = e.grammes.isNaN ? 0 : e.grammes
            let fam = f ?? "perso:" + e.cle
            let idee = Coach.Idee(nom: e.nom, portion: Coach.fr(g) + (e.unite == .texte("ml") ? " ml" : " g"), kcal: e.kcal100 * g / 100, p: e.p100 * g / 100, famille: fam)
            if idee.p >= 8 && !parFamille.contains(where: { $0.famille == fam }) { parFamille.append(idee) }
        }
        for i in Coach.idees where i.repas.contains(repas) && !parFamille.contains(where: { $0.famille == i.famille }) && (i.famille == "🫘" || connues.contains(i.famille)) {
            parFamille.append(i)
        }
        var liste = parFamille.filter { $0.kcal <= reste }
        let varie = liste.filter { !deja.contains($0.famille) }
        if !varie.isEmpty { liste = varie }
        if liste.isEmpty { return [] }
        liste = liste.enumerated().sorted { a, b in
            a.element.famille == b.element.famille ? a.offset < b.offset : MathJS.avant(a.element.famille, b.element.famille)
        }.map(\.element)
        let jourN = Jours.numero(c.jour) ?? 0, rang = Coach.repas.firstIndex(of: repas) ?? -1
        let k = ((jourN + rang) % liste.count + liste.count) % liste.count
        var idees = [liste[k]]
        var j = 2
        while j <= liste.count && idees[0].p < manque * 0.6 {
            let i = liste[(k + (j == liste.count ? 1 : j)) % liste.count]
            if i.kcal <= reste - idees[0].kcal { idees.append(i); break }
            j += 1
        }
        return idees
    }

    /// `familleProteines` : la famille qui apporte le plus de protéines dans une recette.
    private func familleProteines(_ r: JSONValeur) -> String? {
        var meilleure: String?, max = 0.0
        for i in r["ingredients"]?.liste ?? [] {
            let f = Coach.famille(i["nom"]?.chaineJSOuVide ?? "", profil: profil)
            let q = MathJS.nombre(i["grammes"], ou: 0) * MathJS.nombre(i["p100"], ou: 0)
            if f != nil && q > max { max = q; meilleure = f }
        }
        return meilleure
    }

    /// `recetteProposee` : une recette pour le repas à venir, une autre chaque jour.
    func recetteProposee(_ c: ContexteCoach, repas: String, reste: Double, manque: Double) -> (recette: JSONValeur, totaux: Recettes.Totaux)? {
        var connues = Set<String>()
        for e in c.aliments { if let f = Coach.famille(e.nom, profil: profil) { connues.insert(f) } }
        if c.aliments.contains(where: { Coach.estPorc($0.nom) }) { connues.insert("porc") }
        let deja = famillesDuJour(journees[c.jour])
        var recentes = Set<String>()
        for k in 0...3 {
            for (_, l) in journees[Jours.decaler(c.jour, -k)]?["meals"]?.objet ?? [:] {
                for it in l.liste ?? [] where MathJS.vrai(it["name"]) { recentes.insert((it["name"]?.chaineJS ?? "").lowercased()) }
            }
        }
        let part: [String: Double] = ["breakfast": 0.35, "lunch": 0.5, "snack": 0.3]
        let budget = reste * (part[repas] ?? 1)
        let miennes: [JSONValeur] = c.recettesPerso.map { r in
            var o = r.objet ?? [:]
            if o["repas"] == nil { o["repas"] = ["lunch", "dinner"] }
            return .objet(o)
        }
        var liste: [(r: JSONValeur, t: Recettes.Totaux)] = []
        for r in BibliothequeRecettes.askesis.recettes + miennes {
            guard (r["repas"]?.liste ?? []).contains(.texte(repas)), !recentes.contains((r["nom"]?.chaineJS ?? "").lowercased()) else { continue }
            let t = Recettes.totaux(r)
            if t.parPortionKcal < 150 || t.parPortionKcal > budget * 1.05
                || t.parPortionP < MathJS.min(repas == "snack" ? 15 : 20, manque * 0.5) || t.parPortionP * 4 / t.parPortionKcal < 0.2 { continue }
            let refus = (r["ingredients"]?.liste ?? []).contains { i in
                let nom = i["nom"]?.chaineJSOuVide ?? "", f = Coach.famille(nom, profil: profil)
                return (f.map { Coach.famillesHabituelles.contains($0) && !connues.contains($0) } ?? false)
                    || (f.map { Coach.famillesAnimales.contains($0) && deja.contains($0) } ?? false)
                    || (Coach.estPorc(nom) && !connues.contains("porc"))
            }
            let fp = familleProteines(r)
            if refus || (fp.map { deja.contains($0) && $0 != "🥣" && $0 != "🧀" } ?? false) { continue }
            liste.append((r, t))
        }
        if liste.isEmpty { return nil }
        let cle: ((r: JSONValeur, t: Recettes.Totaux)) -> UInt32 = { Coach.hachage(($0.r["id"]?.chaineJSOuVide ?? "undefined") + "|" + repas) }
        let triee = liste.enumerated().sorted { a, b in cle(a.element) == cle(b.element) ? a.offset < b.offset : cle(a.element) < cle(b.element) }.map(\.element)
        let jourN = Jours.numero(c.jour) ?? 0, rang = Coach.repas.firstIndex(of: repas) ?? -1
        let choisie = triee[((jourN + rang) % triee.count + triee.count) % triee.count]
        return (choisie.r, choisie.t)
    }

    private func texteRecette(_ r: JSONValeur, _ t: Recettes.Totaux) -> String {
        let parenthese = "1 portion, \(Coach.fr(t.parPortionKcal)) kcal, +\(Coach.fr(t.parPortionP)) g".replacingOccurrences(of: " ", with: "\u{a0}")
        return "<b>\(Coach.echapper(r["nom"]?.chaineJSOuVide ?? "undefined"))</b> (\(parenthese))"
    }

    private func texteIdees(_ idees: [Coach.Idee]) -> String {
        idees.map { i in
            let p = ((i.portion.isEmpty ? "" : Coach.echapper(i.portion) + ", ") + "+" + Coach.fr(i.p) + " g").replacingOccurrences(of: " ", with: "\u{a0}")
            return "<b>\(Coach.echapper(i.nom))</b> (\(p))"
        }.joined(separator: " et ")
    }

    /// Le rythme du poids sur `nbJours` jours, en kg par semaine (`rythmePoidsJours`).
    func rythmePoidsJours(_ nbJours: Int) -> Double? {
        let fin = aujourdHui, debut = Jours.decaler(fin, -(nbJours - 1))
        var poids: [Double?] = []
        var d = Jours.decaler(debut, -6)
        while !MathJS.avant(fin, d) {
            let w = MathJS.nombre(journees[d]?["weight"])
            poids.append(w.isFinite && w > 0 ? w : nil)
            d = Jours.decaler(d, 1)
        }
        return rythmeTendance(Array(moyenneGlissante(poids, 7).dropFirst(6)))
    }

    /// Les constats du coach pour un jour, du plus important au moins important (`analyseCoach`).
    public func constatsCoach(_ c: ContexteCoach) -> [ConstatCoach] {
        let jour = c.jour, carnet = c.carnet
        let day = journees[jour] ?? .objet([:])
        let totals = Calculs.totaux(day), t = cibles(jour: jour)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuseau
        let h = Double(cal.component(.hour, from: c.maintenant)), jourSemaineMaintenant = (cal.component(.weekday, from: c.maintenant) - 1 + 6) % 7
        let auj = jour == aujourdHui, hier = Jours.decaler(jour, -1)
        let reste = t.cible - totals.kcal, manqueP = t.proteines - totals.proteines
        let retardP = auj ? t.proteines * Coach.partProteinesAttendue(h) - totals.proteines : manqueP
        let eau = MathJS.nombre(day["eauMl"], ou: 0), quotaEau = self.quotaEau(jour)
        let qui: String = {
            guard let p = c.pseudo, !p.isEmpty else { return "" }
            return String(p.prefix(1)).uppercased() + p.dropFirst()
        }()
        let objectif = t.objectif.texte ?? ""
        var constats: [ConstatCoach] = []
        /// Typographie française : une espace insécable avant « : ; ! ? ».
        func typo(_ texte: String) -> String {
            var r = ""
            let chars = Array(texte)
            for (i, ch) in chars.enumerated() {
                if ch == " ", i + 1 < chars.count, ":;!?".contains(chars[i + 1]) { r += "\u{a0}" } else { r.append(ch) }
            }
            return r
        }
        /// `texte` est celui de l'appli web, mot pour mot ; `court`, celui de la carte de l'écran Jour.
        func ajouter(_ cle: String, _ prio: Int, _ icone: String, _ texte: String, _ action: ActionCoach? = nil, court: String? = nil) {
            constats.append(ConstatCoach(cle: cle, prio: prio, icone: icone, texte: typo(texte), action: action, court: court.map(typo)))
        }
        let fr = Coach.fr, kg = Coach.kg, echapper = Coach.echapper

        // Musculation : séances du jour, d'hier, et la prochaine du programme.
        let histo = carnet.historique
        func date(_ s: JSONValeur) -> String { MathJS.cle(s["date"]) }
        let seancesDuJour = histo.filter { date($0) == jour }
        let aEntraine = seancesDuJour.contains { Calculs.seriesFaites($0) > 0 }
        let prochaine: JSONValeur? = auj ? programmeSuggere().map { programmes[$0.rang] } : nil
        let sp = t.seancePrevue
        let nomPrevu: (SeancePrevue) -> String = { $0.aProgramme ? ($0.programmeNom ?? .nul).chaineJS : "Séance" }
        let prevueEnRetard = auj && sp != nil && t.prevueObjectif > 0
            && h >= (sp!.heure.map { MathJS.max(20, MathJS.min(23, $0.rounded(.down) + 2)) } ?? 21)
        func groupesDe(_ seances: [JSONValeur]) -> Carnet.SeriesCumulees {
            var acc = Carnet.SeriesCumulees(), repere: [String: Double] = [:]
            for s in seances { carnet.ajouterSeriesParGroupe(&acc, Carnet.exercices(s), jour: date(s), repere: &repere, profil: carnet.profil) }
            return acc
        }
        /// `libGroupes` : les groupes les plus travaillés, dans l'ordre d'apparition à égalité.
        func libGroupes(_ ordre: [String], _ n: (String) -> Double, _ max: Int = 3) -> [String] {
            ordre.filter { n($0) > 0 }.enumerated()
                .sorted { a, b in n(a.element) == n(b.element) ? a.offset < b.offset : n(a.element) > n(b.element) }
                .prefix(max).map { Bibliotheque.nomGroupe($0.element).lowercased() }
        }
        func libGroupes(_ g: Carnet.SeriesCumulees) -> [String] { libGroupes(g.ordre, { g.groupes[$0] ?? 0 }) }
        func libGroupes(programme p: JSONValeur) -> [String] {
            let g = carnet.poidsGroupes(p)
            return libGroupes(g.map(\.groupe), { cle in g.first { $0.groupe == cle }?.n ?? 0 })
        }
        func muscles(_ groupes: [String]) -> (noms: String, pluriel: Bool, det: String, pron: String) {
            let pluriel = groupes.count > 1 || groupes[0] != "dos"
            return (echapper(Coach.liste(groupes.map { Bibliotheque.nomGroupe($0).lowercased() })), pluriel, pluriel ? "tes" : "ton", pluriel ? "les" : "le")
        }
        func actionRecette(_ r: JSONValeur, _ repas: String) -> ActionCoach {
            ActionCoach(libelle: "Voir la recette", geste: .recette(id: r["id"] ?? .nul, repas: repas))
        }
        func variante(_ cle: String, _ options: [String]) -> String { Coach.variante(jour, cle, options) }
        let seanceEnCours = c.seanceActive != nil

        // 1. Rien de noté.
        if !(totals.kcal > 0) {
            if !auj {
                ajouter("vide", 100, "repas", "Aucun repas noté ce jour-là.")
            } else if h < 11 {
                let rec = recetteProposee(c, repas: "breakfast", reste: t.cible, manque: t.proteines)
                let idees = rec == nil ? ideesProteines(c, repas: "breakfast", reste: t.cible, manque: t.proteines) : []
                var seance = ""
                if let prevue = sp {
                    seance = ", séance <b>\(echapper(nomPrevu(prevue)))</b> \(echapper(momentSeance(prevue))) comprise"
                // Dans l'app, pas d'autre séance pendant qu'on en fait une.
                } else if let p = prochaine, !aEntraine, !seancesPrevuesConnues(), !(Regles.natives && seanceEnCours) {
                    seance = ", et ta séance <b>\(echapper(p["nom"]?.chaineJSOuVide ?? "undefined"))</b> (\(echapper(Coach.liste(libGroupes(programme: p)))))"
                }
                let nom = qui.isEmpty ? "" : " " + echapper(qui)
                let salut = variante("salut", ["Bonjour\(nom).", "Bien dormi\(nom) ?", "C'est parti\(nom)."])
                var suite = ""
                if let rec { suite = " Petit-déjeuner protéiné : " + texteRecette(rec.recette, rec.totaux) + "." }
                else if !idees.isEmpty { suite = " Petit-déjeuner protéiné : " + texteIdees(Array(idees.prefix(1))) + "." }
                let idee = rec.map { $0.recette["nom"]?.chaineJSOuVide ?? "" } ?? idees.first?.nom
                ajouter("vide", 100, "repas",
                        "\(salut) Aujourd'hui : <b>\(fr(t.cible))\u{a0}kcal</b> dont <b>\(fr(t.proteines))\u{a0}g de protéines</b>\(seance).\(suite)",
                        rec.map { actionRecette($0.recette, "breakfast") } ?? ActionCoach(libelle: "Ajouter mon petit-déjeuner", geste: .ajouterAuRepas("breakfast")),
                        court: salut + (idee.map { " Au petit-déjeuner : <b>\(echapper($0))</b>." } ?? " Vise <b>\(fr(t.proteines))\u{a0}g de protéines</b> aujourd'hui."))
            } else {
                ajouter("vide", 100, "repas", "Rien de noté pour l'instant. Il te reste <b>\(fr(t.cible))\u{a0}kcal</b> et <b>\(fr(t.proteines))\u{a0}g de protéines</b>.",
                        ActionCoach(libelle: "Ajouter un repas", geste: .ajouterAuRepas(Coach.repasAVenir(day, h))),
                        court: "Rien de noté pour l'instant.")
            }
        }

        // 2. Objectif dépassé, remis dans la semaine.
        if totals.kcal > 0 && !(reste >= -t.cible * (Regles.natives ? t.marge : 0.05)) {
            var ecarts = 0.0, n = 0.0
            for k in 1...7 {
                let d = Jours.decaler(jour, -k)
                guard let j = journees[d], (j["meals"]?.objet ?? [:]).values.contains(where: { !($0.liste ?? []).isEmpty }) else { continue }
                ecarts += Calculs.totaux(j).kcal - cibles(jour: d).cible
                n += 1
            }
            let moy: Double? = n >= 3 ? MathJS.arrondi(ecarts / n / 10) * 10 : nil
            var semaine = ""
            if let moy, moy < 0 {
                semaine = " Sur 7 jours, tu restes à <b>\(fr(moy))\u{a0}kcal</b> par jour en moyenne\(objectif == "seche" ? " : ta sèche avance quand même" : "")."
            } else if let moy, moy > 100 {
                semaine = " Sur 7 jours, tu es à <b>+\(fr(moy))\u{a0}kcal</b> par jour en moyenne : demain, plus léger."
            }
            let mot = variante("depasse", ["Une journée ne fait pas une tendance.", "C'est la régularité qui compte.", "On reprend normalement demain."])
            ajouter("depassement", 90, "repas", "Tu as dépassé ton objectif de <b>\(fr(-reste))\u{a0}kcal</b>.\(semaine) \(mot)",
                    court: "<b>\(fr(-reste))\u{a0}kcal</b> au-dessus de ton objectif. \(mot)")
        }

        // 3. Protéines en retard sur le rythme, avec une idée pour le repas à venir.
        if totals.kcal > 0 && manqueP > 20 && reste > 150 && retardP > 10 {
            let repas = auj ? Coach.repasAVenir(day, h) : nil
            let rec = repas.flatMap { recetteProposee(c, repas: $0, reste: reste, manque: manqueP) }
            let idees = repas != nil && rec == nil ? ideesProteines(c, repas: repas!, reste: reste, manque: manqueP) : []
            let action: ActionCoach? = rec != nil ? actionRecette(rec!.recette, repas!)
                : repas.map { ActionCoach(libelle: "Ajouter " + (Coach.auRepas[$0] ?? "undefined"), geste: .ajouterAuRepas($0)) }
            var texte = "Il te manque <b>\(fr(manqueP))\u{a0}g de protéines</b>, il te reste \(fr(reste))\u{a0}kcal."
            if let rec, let repas { texte += " Pour \(Coach.momentRepas[repas] ?? "undefined") : \(texteRecette(rec.recette, rec.totaux))." }
            else if !idees.isEmpty, let repas { texte += " Pour \(Coach.momentRepas[repas] ?? "undefined") : \(texteIdees(idees))." }
            var court = "Il te manque <b>\(fr(manqueP))\u{a0}g de protéines</b>."
            if let repas, let nom = rec.map({ $0.recette["nom"]?.chaineJSOuVide ?? "" }) ?? idees.first?.nom {
                court += " Pour \(Coach.momentRepas[repas] ?? "ce soir") : <b>\(echapper(nom))</b>."
            }
            ajouter("proteines", 80, "proteines", texte, action, court: court)
        }

        // 4. Fin de journée très en dessous de l'objectif.
        if auj && h >= 20 && totals.kcal > 0 && !(reste < t.cible * 0.3) {
            let conseil = objectif == "masse" ? "un dernier en-cas avant de dormir ?" : "une collation protéinée avant de dormir ?"
            ajouter("peu", 60, "repas", "Il te reste <b>\(fr(reste))\u{a0}kcal</b> à cette heure : \(conseil)",
                    ActionCoach(libelle: "Ajouter une collation", geste: .ajouterAuRepas("snack")),
                    court: "Encore <b>\(fr(reste))\u{a0}kcal</b> : \(conseil)")
        }

        // 5. Eau : au rythme de la journée pour qui la note, sinon le rappel de fin d'après-midi.
        if auj {
            var joursNotes = 0
            for k in 1...7 where MathJS.nombre(journees[Jours.decaler(jour, -k)]?["eauMl"], ou: 0) > 0 { joursNotes += 1 }
            let attendu = quotaEau * MathJS.max(0, MathJS.min(1, (h - 8) / 13))
            let enRetard = joursNotes >= 2 ? h >= 11 && attendu - eau >= 500 : h >= 16 && eau < quotaEau * 0.6
            if enRetard {
                let litres: (Double) -> String = { Coach.nf(MathJS.arrondi($0 / 100) / 10, 3) }
                ajouter("eau", h >= 16 ? 72 : 50, "eau", "Pense à boire : <b>\(litres(eau))\u{a0}L</b> sur \(litres(quotaEau))\u{a0}L.",
                        ActionCoach(libelle: "+250 ml d'eau", geste: .boireEau(250)))
            }
        }

        // 6. Séance faite aujourd'hui : bilan, records.
        if aEntraine {
            let series = seancesDuJour.reduce(0) { $0 + Calculs.seriesFaites($1) }
            let duree = seancesDuJour.reduce(0.0) { $0 + MathJS.nombre($1["dureeMin"], ou: 0) }
            let avant = histo.filter { MathJS.avant(date($0), jour) }
            var ids: [JSONValeur] = []
            for s in seancesDuJour { for e in Carnet.exercices(s) { let id = e["exerciceId"] ?? .nul; if !ids.contains(id) { ids.append(id) } } }
            struct Record { var nom: String; var meilleur: Carnet.Meilleur; var texte: String }
            var records: [Record] = []
            for id in ids {
                guard let b = carnet.meilleur(id, dans: seancesDuJour), let a = carnet.meilleur(id, dans: avant), b.valeur > a.valeur, let exo = carnet.trouver(id) else { continue }
                records.append(Record(nom: exo.nom, meilleur: b, texte: exo.mesure.aPart ? Series.texte(exo, poids: b.poids, reps: b.reps) : ""))
            }
            let groupes = libGroupes(groupesDe(seancesDuJour))
            var record = ""
            if let r = records.first {
                let detail = !r.texte.isEmpty ? " (\(echapper(r.texte)))"
                    : MathJS.vrai(r.meilleur.poids) ? " (\(kg(MathJS.nombre(r.meilleur.poids)))\u{a0}kg × \((r.meilleur.reps ?? .nul).chaineJS))" : ""
                record = " Nouveau record : <b>\(echapper(r.nom))</b>\(detail)\(records.count > 1 ? ", et \(records.count - 1) autre\(records.count > 2 ? "s" : "")" : "") !"
            }
            let suite = manqueP > 20 ? " Les protéines des prochaines heures vont compter." : variante("recup", [" Bonne récupération !", " Maintenant, récupère bien.", " Ton corps fait le reste cette nuit."])
            let bravo = "\(variante("bravo", ["Belle séance", "Bien joué", "Séance validée"]))\(qui.isEmpty ? "" : " " + echapper(qui)) : <b>\(series) séries</b>\(duree != 0 ? " en \(fr(duree))\u{a0}min" : "")"
            ajouter("seance-faite", records.isEmpty ? 40 : 58, records.isEmpty ? "seance" : "record",
                    "\(bravo)\(groupes.isEmpty ? "" : " (\(echapper(Coach.liste(groupes))))").\(record)\(suite)",
                    court: "\(bravo).\(records.first.map { " Record : <b>\(echapper($0.nom))</b> !" } ?? "")")
        }

        // 7. Prochaine séance du programme, récupération, reprise après une pause.
        if let p = prochaine, !aEntraine, h < 22, !seanceEnCours, !prevueEnRetard {
            let g = carnet.poidsGroupes(p)
            let nbSeries = Int(((p["exercices"]?.liste ?? []).reduce(0.0) { $0 + Calculs.seriesPrevues($1) }))
            let nomP = p["nom"]?.chaineJSOuVide ?? "undefined"
            let derniere = histo.reduce("") { d, s in !MathJS.avant(date(s), d) && date(s) != d && MathJS.avant(date(s), jour) ? date(s) : d }
            let sansSeance: Int? = derniere.isEmpty ? nil : Jours.ecart(de: derniere, a: jour)
            // Muscles de la prochaine séance qui ont déjà beaucoup travaillé hier.
            let hierG = groupesDe(histo.filter { date($0) == hier }).groupes
            let fatigues = g.map(\.groupe).filter { (hierG[$0] ?? 0) >= 6 }
            let action = ActionCoach(libelle: "Voir la séance " + nomP, geste: .apercuProgramme(p["id"] ?? .nul))
            let reposConnu = sp == nil && seancesPrevuesConnues()
            let nomsG = libGroupes(programme: p)
            if !fatigues.isEmpty && !reposConnu {
                let m = muscles(fatigues)
                ajouter("recuperation", 45, "repos",
                        "\(m.pluriel ? "Tes" : "Ton") <b>\(m.noms)</b> \(m.pluriel ? "ont" : "a") beaucoup travaillé hier. Si tu \(m.pron) sens encore, ta séance <b>\(echapper(nomP))</b> peut attendre demain.",
                        action, court: "\(m.pluriel ? "Tes" : "Ton") <b>\(m.noms)</b> \(m.pluriel ? "ont" : "a") beaucoup travaillé hier : ta séance peut attendre demain.")
            } else {
                let glucides = h >= 10 && h < 18 ? " Des glucides 1 à 2\u{a0}h avant (riz, pâtes, banane)." : ""
                if let s = sansSeance, s >= 5 {
                    ajouter("reprise", 52, "seance",
                            "Ça fait <b>\(s) jours</b> sans séance. \(variante("reprise", ["Même 30 minutes aujourd'hui relancent la machine", "Une séance courte suffit pour reprendre le rythme", "Le plus dur, c'est d'y retourner : la suite vient toute seule"])) : ta prochaine, c'est <b>\(echapper(nomP))</b>.\(glucides)",
                            action, court: "Ça fait <b>\(s) jours</b> sans séance. Ta prochaine : <b>\(echapper(nomP))</b>.")
                } else if let prevue = sp {
                    let kcal = t.prevueObjectif > 0 ? " : <b>+\(fr(t.prevueObjectif))\u{a0}kcal</b> déjà dans ton objectif" : ""
                    let moment = momentSeance(prevue)
                    let debut = "\(echapper(String(moment.prefix(1)).uppercased() + moment.dropFirst())), ta séance <b>\(echapper(nomP))</b>"
                    ajouter("seance", 34, "seance",
                            "\(debut) (\(echapper(Coach.liste(nomsG))), \(nbSeries)\u{a0}séries)\(kcal).\(glucides)",
                            action, court: debut + (glucides.isEmpty ? "." : ". Des glucides 1 à 2\u{a0}h avant."))
                } else if seancesPrevuesConnues(), let suivante = prochainesSeances(7).first {
                    let nomS = nomPrevu(suivante)
                    ajouter("repos", 20, "repos",
                            "Jour de repos aujourd'hui : ta prochaine séance, <b>\(echapper(nomS))</b>, est prévue \(echapper(momentSeance(suivante))).",
                            suivante.aProgramme ? ActionCoach(libelle: "Voir la séance " + nomS, geste: .apercuProgramme(suivante.programmeId ?? .nul)) : nil,
                            court: "Repos aujourd'hui. <b>\(echapper(nomS))</b> \(echapper(momentSeance(suivante))).")
                } else {
                    let derniereFois = (sansSeance ?? 0) >= 1 ? " Dernière séance il y a \(sansSeance == 1 ? "un jour" : "\(sansSeance!) jours")." : ""
                    ajouter("seance", 34, "seance",
                            "Ta prochaine séance : <b>\(echapper(nomP))</b> (\(echapper(Coach.liste(nomsG))), \(nbSeries)\u{a0}séries).\(derniereFois)\(glucides)",
                            action, court: "Ta prochaine séance : <b>\(echapper(nomP))</b>.")
                }
            }
        }

        // 7 bis. Le soir, la séance prévue n'est toujours pas faite : d'un geste, on la retire.
        if prevueEnRetard && !seanceEnCours, let prevue = sp {
            ajouter("seance-pas-faite", 62, "seance",
                    "Ta séance <b>\(echapper(nomPrevu(prevue)))</b> n'est pas faite. Si tu ne la fais pas, retire-la : objectif <b>−\(fr(t.prevueObjectif))\u{a0}kcal</b>.",
                    ActionCoach(libelle: "Pas de séance aujourd'hui", geste: .retirerSeanceDuJour),
                    court: "Ta séance <b>\(echapper(nomPrevu(prevue)))</b> n'est pas faite.")
        }

        // 8. Volume de la semaine par muscle (à partir du jeudi) : trop peu, ou trop. Dans l'app, les 7 derniers jours, comme le
        // corps de Séance : le lundi n'efface rien, et le conseil vaut tous les jours.
        if auj && !histo.isEmpty {
            let natif = Regles.natives
            var semaine = Carnet.SeriesCumulees(), repere: [String: Double] = [:]
            let lundi = natif ? Jours.decaler(aujourdHui, -6) : Calculs.lundiDe(aujourdHui), dimanche = Jours.decaler(lundi, 6)
            for s in histo where !MathJS.avant(date(s), lundi) && !MathJS.avant(dimanche, date(s)) {
                carnet.ajouterSeriesParGroupe(&semaine, Carnet.exercices(s), jour: date(s), repere: &repere, profil: carnet.profil)
            }
            if let active = c.seanceActive { carnet.ajouterSeriesParGroupe(&semaine, Carnet.exercices(active), jour: aujourdHui, repere: &repere, profil: carnet.profil) }
            let series = semaine.groupes
            let quatreSem = groupesDe(histo.filter { !MathJS.avant(date($0), Jours.decaler(jour, -28)) && MathJS.avant(date($0), natif ? lundi : Calculs.lundiDe(jour)) }).groupes
            let duree = natif ? "en 7 jours" : "cette semaine"
            let seuils: (String) -> ZonesVolume.Seuils? = { ZonesVolume.seuils($0, profil: carnet.profil) }
            let trop = Coach.groupesPrincipaux.filter { g in seuils(g).map { (series[g] ?? 0) >= $0.mrv } ?? false }
            if let g = trop.first, let s = seuils(g) {
                let m = muscles([g])
                ajouter("volume-trop", 38, "volume",
                        "\(m.pluriel ? "Tes" : "Ton") <b>\(m.noms)</b> en \(m.pluriel ? "sont" : "est") à \(ZonesVolume.formatSeries(series[g] ?? 0)) séries \(duree), au-delà de ce que tu récupères (\(JSONValeur.chaineJS(s.mrv))) : allège la prochaine séance.",
                        court: "<b>\(echapper(Bibliotheque.nomGroupe(g)))</b> : \(ZonesVolume.formatSeries(series[g] ?? 0)) séries \(duree), c'est trop.")
            } else if natif || jourSemaineMaintenant >= 3 {
                let peu = Coach.groupesPrincipaux.filter { g in seuils(g).map { (quatreSem[g] ?? 0) > 0 && (series[g] ?? 0) < $0.mev } ?? false }
                    .enumerated().sorted { a, b in
                        let ra = (series[a.element] ?? 0) / seuils(a.element)!.mev, rb = (series[b.element] ?? 0) / seuils(b.element)!.mev
                        return ra == rb ? a.offset < b.offset : ra < rb
                    }.map(\.element)
                if let g = peu.first, let s = seuils(g) {
                    let n = series[g] ?? 0, m = muscles([g]), v = m.pluriel ? "ont" : "a"
                    let travail = n != 0 ? "n'\(v) eu que \(ZonesVolume.formatSeries(n)) série\(natif ? ZonesVolume.pluriel(n) : n > 1 ? "s" : "")" : natif ? "n'\(v) pas travaillé" : "n'\(v) pas encore travaillé"
                    let aussi = peu.count > 1 ? " (\(echapper(Coach.liste(peu.dropFirst().prefix(2).map { Bibliotheque.nomGroupe($0).lowercased() }))) aussi)" : ""
                    ajouter("volume", 26, "volume",
                            "\(natif ? "En 7 jours" : "Cette semaine"), \(m.det) <b>\(m.noms)</b> \(travail) : vise au moins \(JSONValeur.chaineJS(s.mev)) séries pour progresser\(aussi).",
                            ActionCoach(libelle: "Voir mes muscles", geste: .voirMuscles),
                            court: "\(natif ? "En 7 jours" : "Cette semaine"), \(m.det) <b>\(m.noms)</b> \(travail).")
                }
            }
        }

        // 9. Cardio de la semaine.
        if auj {
            let b = bilanCardio(lundi: Calculs.lundiDe(jour))
            let recent = seancesCardio().contains { !MathJS.avant($0.jour, Jours.decaler(jour, -28)) }
            if recent && jourSemaineMaintenant >= 3 && b.equiv < Cardio.objectif.cible {
                ajouter("cardio", 20, "cardio", "Cardio : <b>\(fr(b.equiv))\u{a0}min</b> sur \(JSONValeur.chaineJS(Cardio.objectif.cible)) cette semaine. Une marche rapide compte aussi.",
                        ActionCoach(libelle: "Noter du cardio", geste: .noterCardio),
                        court: "Cardio : <b>\(fr(b.equiv))\u{a0}min</b> sur \(JSONValeur.chaineJS(Cardio.objectif.cible)) cette semaine.")
            }
        }

        // 10. Pas du jour, en fin de journée.
        do {
            let pas = MathJS.nombre(day["steps"], ou: 0)
            if auj && h >= 16 && pas > 0, let seuil = Coach.seuilsPas.first(where: { pas < $0 }), !(seuil - pas > 6000) {
                let minutes = MathJS.max(5, MathJS.arrondi((seuil - pas) / 100 / 5) * 5)
                ajouter("pas", 24, "pas", "Encore <b>\(fr(seuil - pas))\u{a0}pas</b> pour passer les \(fr(seuil)) : environ \(JSONValeur.chaineJS(minutes))\u{a0}minutes de marche\(h >= 18 ? ", parfait après le dîner" : "").",
                        court: "Encore <b>\(fr(seuil - pas))\u{a0}pas</b> pour passer les \(fr(seuil)).")
            }
        }

        // 11. Poids : rythme, poids visé, stagnation, pesée oubliée.
        if auj {
            let actuel = dernierPoidsConnu(jour)
            let vise: Double? = { let v = MathJS.nombre(profil["poidsVise"]); return v > 0 ? v : nil }()
            let rythme = Regles.natives ? nil : rythmePoidsJours(28)
            var dernierePesee = ""
            for (d, j) in journees where !MathJS.avant(jour, d) && MathJS.avant(dernierePesee, d) && MathJS.nombre(j["weight"]) > 0 { dernierePesee = d }
            let joursSansPesee: Int? = dernierePesee.isEmpty ? nil : Jours.ecart(de: dernierePesee, a: jour)
            if joursSansPesee == nil || joursSansPesee! >= 7 {
                ajouter("pesee", h < 11 ? 30 : 12, "poids",
                        joursSansPesee == nil ? "Pèse-toi un matin, à jeun : ton objectif sera plus juste." : "Dernière pesée il y a <b>\(joursSansPesee!) jours</b>. Pèse-toi demain matin, à jeun.",
                        ActionCoach(libelle: "Me peser", geste: .peser))
            }
            if Regles.natives {
                let relance = profil["ajustementBalance"] != .bool(false) && accesPro ? "Ton objectif s'ajuste chaque lundi d'après ta balance : continue à noter tes repas et à te peser." : ""
                if let dit = LectureBut(self).conseil(bravo: variante("poids-ok", ["pile dans la bonne direction", "un rythme régulier, c'est ce qui dure", "continue comme ça"]), relance: relance) {
                    ajouter("poids", dit.priorite, "poids", dit.texte, court: dit.court)
                }
            } else if let rythme, actuel > 0 {
                let sens: Double = vise.map { $0 - actuel > 0 ? 1 : $0 - actuel < 0 ? -1 : 0 } ?? (objectif == "seche" ? -1 : objectif == "masse" ? 1 : 0)
                let r = abs(rythme), verbe = rythme < 0 ? "perds" : "prends"
                if sens == 0 {
                    if r >= 0.25 { ajouter("poids", 22, "poids", "Tu \(verbe) <b>\(kg(r))\u{a0}kg par semaine</b> ces 4 dernières semaines, alors que tu vises le maintien.",
                                            court: "Tu \(verbe) <b>\(kg(r))\u{a0}kg par semaine</b> alors que tu vises le maintien.") }
                } else if (rythme == 0 ? 0 : rythme < 0 ? -1.0 : 1.0) == sens && r >= 0.1 {
                    if sens < 0 && r > actuel * 0.01 {
                        ajouter("poids", 42, "poids", "Tu perds vite : <b>\(kg(r))\u{a0}kg par semaine</b>, plus de 1 % de ton poids. Remonte un peu tes calories pour garder ton muscle.",
                                court: "Tu perds vite : <b>\(kg(r))\u{a0}kg par semaine</b>. Remonte un peu tes calories.")
                    } else {
                        var quand = ""
                        if let vise, abs(vise - actuel) >= 0.3 {
                            let jours = Int(MathJS.arrondi(abs(vise - actuel) / r * 7))
                            quand = " À ce rythme, <b>\(kg(vise))\u{a0}kg</b> vers le <b>\(Coach.dateLongue(Jours.decaler(Jours.jour(c.maintenant, calendrier: cal), jours)))</b>."
                        }
                        let debut = "Tu \(verbe) <b>\(kg(r))\u{a0}kg par semaine</b> : \(variante("poids-ok", ["pile dans la bonne direction", "un rythme régulier, c'est ce qui dure", "continue comme ça"]))."
                        ajouter("poids", 21, "poids", debut + quand, court: quand.isEmpty ? nil : debut)
                    }
                } else if r < 0.1 {
                    let relance = profil["ajustementBalance"] != .bool(false) && accesPro ? "Ton objectif s'ajuste chaque lundi d'après ta balance : continue à noter tes repas et à te peser."
                        : sens < 0 ? "Pour relancer : 100 à 150 kcal de moins par jour, ou 2 000 pas de plus." : "Pour relancer : 150 à 200 kcal de plus par jour, surtout des glucides."
                    ajouter("poids", 36, "poids", "Ton poids ne bouge presque plus depuis 4 semaines\(vise.map { " (objectif \(kg($0))\u{a0}kg)" } ?? ""). \(relance)",
                            court: "Ton poids ne bouge presque plus depuis 4 semaines.")
                } else {
                    let ecart = "Ton poids \(rythme > 0 ? "monte" : "baisse") (<b>\(rythme > 0 ? "+" : "−")\(kg(r))\u{a0}kg par semaine</b>) alors que tu vises \(vise.map { "<b>\(kg($0))\u{a0}kg</b>" } ?? (sens < 0 ? "une perte" : "une prise"))."
                    ajouter("poids", 40, "poids", ecart + " L'écart vient souvent du week-end.", court: ecart)
                }
            }
        }

        // 12. Lipides déjà hauts.
        if auj && h >= 13 && totals.lipides > t.lipides * 1.15 {
            ajouter("lipides", 28, "repas", "Tes lipides sont déjà à <b>\(fr(totals.lipides))\u{a0}g</b> (objectif \(fr(t.lipides))\u{a0}g) : la suite plutôt maigre.",
                    court: "Lipides déjà à <b>\(fr(totals.lipides))\u{a0}g</b> : la suite plutôt maigre.")
        }

        // 13. Bonnes nouvelles.
        if totals.kcal > 0 && !(reste < -t.cible * (Regles.natives ? t.marge : 0.05)) {
            let nom = qui.isEmpty ? "" : " " + echapper(qui)
            if reste >= 0 && reste <= t.cible * 0.1 && manqueP <= 20 {
                let fin = "\(variante("fin", ["Belle journée", "Journée réussie", "Du beau travail"]))\(nom) !"
                ajouter("presque", 20, "bravo", "Objectif presque atteint, protéines comprises. \(fin)", court: "Objectif presque atteint. \(fin)")
            } else if manqueP <= 0 {
                ajouter("proteines-ok", 18, "bravo", "Protéines atteintes (<b>\(fr(totals.proteines))\u{a0}g</b>). Il te reste \(fr(MathJS.max(0, reste)))\u{a0}kcal.",
                        court: "Protéines atteintes : <b>\(fr(totals.proteines))\u{a0}g</b>.")
            } else if auj && retardP <= 10 {
                ajouter("rythme", 15, "bravo", "Bon rythme : <b>\(fr(totals.proteines))\u{a0}g</b> de protéines déjà. Il te reste \(fr(MathJS.max(0, reste)))\u{a0}kcal et \(fr(manqueP))\u{a0}g.",
                        court: "Bon rythme : <b>\(fr(totals.proteines))\u{a0}g</b> de protéines déjà.")
            }
        }

        // 14. Régularité : les paliers en avant, sinon un mot dans l'analyse.
        if auj {
            let serie = joursDAffilee()
            if serie >= 3 {
                let nom = qui.isEmpty ? "" : ", " + echapper(qui)
                if Coach.paliersSerie.contains(serie) {
                    ajouter("serie", 22, "serie", "<b>\(serie) jours d'affilée</b> à noter tes repas\(nom) !")
                } else {
                    ajouter("serie", 8, "serie", "<b>\(serie) jours d'affilée</b> à noter tes repas : \(variante("serie", ["continue", "garde le rythme", "ne lâche rien"])).")
                }
            }
        }

        if constats.isEmpty {
            ajouter("reste", 1, "repas", "Il te reste <b>\(fr(reste))\u{a0}kcal</b> et \(fr(MathJS.max(0, manqueP)))\u{a0}g de protéines.")
        }
        return constats.enumerated().sorted { a, b in a.element.prio == b.element.prio ? a.offset < b.offset : a.element.prio > b.element.prio }.map(\.element)
    }

    /// Les jours d'affilée avec un repas noté (`joursDAffilee`) : la série en cours, hier si rien n'est encore noté aujourd'hui.
    func joursDAffilee() -> Int {
        func aMange(_ d: String) -> Bool { (journees[d]?["meals"]?.objet ?? [:]).values.contains { !($0.liste ?? []).isEmpty } }
        var d = aujourdHui
        if !aMange(d) { d = Jours.decaler(d, -1) }
        var n = 0
        while aMange(d) && n < 3650 { n += 1; d = Jours.decaler(d, -1) }
        return n
    }
}

extension Coach {
    /// « 15 janvier » (`toLocaleDateString('fr-FR', { day: 'numeric', month: 'long' })`).
    static func dateLongue(_ jour: String) -> String {
        let mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
        let u = Array(jour.utf8).map { Int($0) - 0x30 }
        guard u.count == 10 else { return jour }
        let m = u[5] * 10 + u[6], j = u[8] * 10 + u[9]
        return (j == 1 ? "1er" : String(j)) + " " + mois[(m - 1) % 12]
    }
}

extension JSONValeur {
    /// `String(v || '')` pour un nom : le texte s'il y en a un, sinon vide.
    var chaineJSOuVide: String { estVraiJS ? chaineJS : "" }
}
