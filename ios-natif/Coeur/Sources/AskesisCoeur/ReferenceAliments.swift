import Foundation

/// Un aliment de la table de référence : la table CIQUAL de l'Anses (2020, licence ouverte Etalab), 3 170 aliments
/// génériques nommés en français, avec leurs calories et macros pour 100 g. Quand la table ne donne pas les calories,
/// elles sont recalculées d'après les nutriments (4 / 4 / 9 kcal par gramme, fibres et alcool compris).
public struct AlimentReference: Equatable, Sendable, Decodable {
    public let code: Int
    public let nom: String
    public let kcal: Double, p: Double, c: Double, f: Double
}

/// Un aliment de la table trouvé pour un nom, et à quel point il lui ressemble (1 ou plus : le même ; vers 0 : lointain).
public struct ReferenceTrouvee: Equatable, Sendable {
    public let aliment: AlimentReference
    public let score: Double
    /// L'entrée est un aliment cru (« Tomate, crue »).
    public let cru: Bool
    /// C'est le même aliment : l'entrée a tous les mots du nom, et le nom tout ce que l'entrée a de particulier.
    /// « Pain (aliment moyen) » n'est pas « pain de viande », ni « Omelette au fromage » une « omelette ».
    public let meme: Bool
}

/// Relier un nom d'aliment, tel que l'IA le donne (« cuisse de poulet grillée », « pâtes cuites »), à la table de
/// référence. Mise au point sur les réponses de Gemma à 295 repas aux valeurs connues, et relue sur un millier de noms
/// (`ia-entrainement/liaison/ciqual_lien.py`, le même calcul ligne à ligne).
///
/// Règles :
/// - le mot principal de l'entrée (« Poulet » dans « Poulet, cuisse, rôtie ») doit être un mot principal du nom — pas un
///   mot qui suit « à », « au », « avec » (« saumon cuit à l'huile » n'est pas « huile de saumon ») ;
/// - la cuisson doit aller : frit, à sec (four, gril, poêle), à l'eau, cru ; jamais cru pour cuit, et une viande, un poisson,
///   un œuf ou une céréale crus seulement si le nom le dit ;
/// - le morceau aussi : blanc, cuisse, aile ;
/// - le score : les mots en commun, pondérés par leur rareté dans la table, plus 0,3 si le mot principal est le même des
///   deux côtés, moins 0,25 si le deuxième mot de l'entrée manque (« pomme » n'est pas « pomme de terre ») et moins 0,3
///   par forme transformée non demandée (« pomme » n'est pas « pomme sèche », ni « thé » des feuilles de thé à 232 kcal) ;
/// - `meme` : seule une entrée qui a tous les mots du nom est prise d'office ; les autres sont seulement proposées.
public final class TableReference: @unchecked Sendable {
    /// La table CIQUAL, lue une fois.
    public static let ciqual: TableReference? = {
        guard let url = Bundle.module.url(forResource: "ciqual", withExtension: "json"),
              let donnees = try? Data(contentsOf: url),
              let aliments = try? JSONDecoder().decode([AlimentReference].self, from: donnees) else { return nil }
        return TableReference(aliments)
    }()

    struct Entree {
        let aliment: AlimentReference
        let mots: Set<String>
        let tete: String?
        let cuissons: Set<String>
        let morceaux: Set<String>
        let teteMots: Set<String>
        /// Ce qu'elle a de particulier et que le nom doit dire.
        let garniture: Set<String>
        let longueur: Int
        /// Un aliment qui ne se mange guère cru (viande, poisson, œuf, céréale, légume sec).
        var aCuire: Bool { aliment.p >= 10 || aliment.kcal >= 250 }
    }

    let entrees: [Entree]
    let rarete: [String: Double]
    let index: [String: [Int]]

    public init(_ aliments: [AlimentReference]) {
        var entrees: [Entree] = [], documents: [String: Int] = [:]
        for a in aliments {
            let ms = MotsAliment.mots(a.nom)
            let premier = a.nom.split(separator: ",", omittingEmptySubsequences: false).first.map(String.init) ?? a.nom
            let tete = MotsAliment.mots(premier.split(separator: "(", omittingEmptySubsequences: false).first.map(String.init) ?? premier)
            let ensemble = Set(ms)
            entrees.append(Entree(aliment: a, mots: ensemble, tete: tete.first, cuissons: MotsAliment.cuissons(ensemble),
                                  morceaux: MotsAliment.morceaux(ensemble), teteMots: Set(tete.prefix(2)),
                                  garniture: MotsAliment.garniture(a.nom), longueur: a.nom.unicodeScalars.count))
            for m in ensemble { documents[m, default: 0] += 1 }
        }
        let n = Double(aliments.count)
        self.entrees = entrees
        self.rarete = documents.mapValues { log(1 + n / Double($0)) }
        var index: [String: [Int]] = [:]
        for (i, e) in entrees.enumerated() { for m in e.mots { index[m, default: []].append(i) } }
        self.index = index
    }

    /// L'aliment de ce code CIQUAL.
    func aliment(_ code: Int) -> AlimentReference? { entrees.first { $0.aliment.code == code }?.aliment }

    func poids(_ m: String) -> Double { rarete[m] ?? log(1 + Double(entrees.count)) }

    /// Les entrées les plus proches d'un nom, de la plus proche à la plus lointaine.
    public func chercher(_ nom: String, nombre: Int = 5) -> [ReferenceTrouvee] {
        let (principaux, secondaires, dus) = MotsAliment.motsRequete(nom)
        guard let principal = principaux.first else { return [] }
        let ensemblePrincipaux = Set(principaux)
        let ms = ensemblePrincipaux.union(secondaires)
        let cuissonNom = MotsAliment.cuissons(ms), morceauNom = MotsAliment.morceaux(ms)
        var vus: Set<Int> = []
        for m in ms { for i in index[m] ?? [] { vus.insert(i) } }
        func pm(_ m: String) -> Double { poids(m) * (secondaires.contains(m) && !ensemblePrincipaux.contains(m) ? 0.3 : 1) }
        var trouves: [(score: Double, i: Int)] = []
        for i in vus {
            let e = entrees[i]
            guard let tete = e.tete, ensemblePrincipaux.contains(tete) else { continue }
            guard MotsAliment.cuissonsCompatibles(cuissonNom, e.cuissons) else { continue }
            if !morceauNom.isEmpty && !e.morceaux.isEmpty && morceauNom.isDisjoint(with: e.morceaux) { continue }
            if e.cuissons.contains("cru") && !cuissonNom.contains("cru") && e.aCuire { continue }
            let commun = ms.intersection(e.mots).reduce(0.0) { $0 + pm($1) }
            let union = ms.union(e.mots).reduce(0.0) { $0 + pm($1) }
            var score = commun / union + (tete == principal ? 0.3 : 0)
            score -= 0.25 * Double(e.teteMots.subtracting(ms).count)
            score -= 0.3 * Double(e.mots.intersection(MotsAliment.transformes).subtracting(ms).count)
            trouves.append((score, i))
        }
        trouves.sort { a, b in
            let sa = (a.score * 1e9).rounded() / 1e9, sb = (b.score * 1e9).rounded() / 1e9
            if sa != sb { return sa > sb }
            if entrees[a.i].longueur != entrees[b.i].longueur { return entrees[a.i].longueur < entrees[b.i].longueur }
            return a.i < b.i
        }
        return trouves.prefix(nombre).map { t in
            let e = entrees[t.i]
            return ReferenceTrouvee(aliment: e.aliment, score: t.score, cru: e.cuissons.contains("cru"),
                                    meme: dus.isSubset(of: e.mots) && e.garniture.isSubset(of: ms))
        }
    }

    /// Le nom dit-il comment l'aliment est préparé (cru, cuit, frit, grillé…) ?
    public static func cuissonPrecisee(_ nom: String) -> Bool {
        let (principaux, secondaires, _) = MotsAliment.motsRequete(nom)
        return !MotsAliment.cuissons(Set(principaux).union(secondaires)).isEmpty
    }
}

/// Les mots d'un nom d'aliment, pour les comparer : minuscules, sans accents, sans mots vides, ramenés à leur racine
/// (pluriel, féminin), avec quelques synonymes (« steak » : bœuf).
enum MotsAliment {
    static let vides: Set<String> = Set(("de du des la le les l d au aux a en et ou avec un une pour sur type aliment moyen nd ns sauf "
        + "preemballe preemballee maison fait facon style a base partie").split(separator: " ").map(String.init))
    static let synonymes: [String: String] = [
        "steak": "boeuf steak", "bifteck": "boeuf steak", "entrecote": "boeuf entrecote", "hamburger": "hamburger",
        "pates": "pates seches standard", "spaghetti": "pates seches standard", "tagliatelle": "pates seches standard",
        "penne": "pates seches standard", "coquillettes": "pates seches standard", "macaroni": "pates seches standard",
        "frites": "frites pomme de terre", "patate": "pomme de terre", "ketchup": "ketchup", "nuggets": "poulet nuggets"]
    /// Ce que ces synonymes ajoutent d'office n'a pas à être dit par le nom (« spaghetti » : des pâtes sèches ordinaires).
    static let dOffice: Set<String> = ["seches", "standard"]
    /// « pâtes nature » : l'entrée n'a pas à le dire.
    static let facultatifs: Set<String> = ["nature"]
    /// Les mentions de la table qui ne changent pas l'aliment.
    static let mentions: [[String]] = ["non sale", "non salee", "non sales", "non salees", "rayon frais", "sans precision", "tablette",
                                       "a rechauffer", "a cuire", "avec peau", "avec matiere grasse"].map { $0.split(separator: " ").map(String.init) }
    /// Les mots après lesquels le nom ne parle plus que de garniture ou de matière de cuisson.
    static let liens: Set<String> = ["a", "au", "aux", "avec", "sauce"]
    static let familles: [String: [String]] = [
        "frit": ["frit", "friture", "pane", "panure", "beignet", "croustillant", "tempura"],
        "four": ["roti", "four", "gratine", "rotie"],
        "grill": ["grille", "grillade", "plancha", "barbecue"],
        "eau": ["bouilli", "poche", "vapeur", "eau", "blanchi"],
        "poele": ["poele", "saute", "revenu"],
        "cru": ["cru"],
        "cuit": ["cuit"]]
    static let motCuisson: [String: String] = {
        var d: [String: String] = [:]
        for (f, ms) in familles { for m in ms { d[racine(m)] = f } }
        return d
    }()
    /// Les cuissons proches en calories : à sec, à l'eau, en friture, cru.
    static let groupes: [String: String] = ["four": "sec", "grill": "sec", "poele": "sec", "eau": "eau", "frit": "frit", "cru": "cru"]
    static let morceauxBruts: [String: String] = ["blanc": "blanc", "filet": "blanc", "escalope": "blanc", "poitrine": "blanc",
                                                  "cuisse": "cuisse", "pilon": "cuisse", "haut": "cuisse",
                                                  "aile": "aile", "manchon": "aile", "aileron": "aile"]
    static let morceauDe: [String: String] = Dictionary(uniqueKeysWithValues: morceauxBruts.map { (racine($0.key), $0.value) })
    /// Les formes transformées, à éviter quand le nom ne les demande pas (« Thé, feuille », « Noix, fraîche », « Boeuf, boulettes
    /// cuites », « Vin blanc mousseux », « Poitrine de porc demi-sel »).
    static let transformes: Set<String> = Set(["frais", "fraiche", "feuille", "graine", "germe", "germee", "fume", "fumee", "puree", "fourre",
                                               "fourree", "cone", "moulu", "seche", "seches", "sec", "deshydrate", "poudre", "confit", "appertise", "sirop",
                                               "lyophilise", "concentre", "instantane", "reconstitue", "deshydratee", "boulettes", "mousseux",
                                               "sel"].map(racine))

    static func racine(_ mot: String) -> String {
        var m = Array(mot.unicodeScalars)
        let texte = String(String.UnicodeScalarView(m))
        if texte == "frites" { return "frites" }
        if texte == "crue" || texte == "crus" || texte == "crues" { return "cru" }
        if m.count > 3, let d = m.last, d == "s" || d == "x" { m.removeLast() }
        if m.count > 4, m[m.count - 1] == "e", m[m.count - 2] == "e" { m.removeLast() }
        if m.count > 4, m[m.count - 1] == "e" { m.removeLast() }
        return String(String.UnicodeScalarView(m))
    }

    /// Minuscules, « œ » et « æ » développés, « pâté » mis à part de « pâte », accents retirés ; puis les mots faits de
    /// lettres, de chiffres et de « _ », et les « % ».
    private static func bruts(_ texte: String) -> [String] {
        let bas = texte.lowercased().replacingOccurrences(of: "\u{153}", with: "oe").replacingOccurrences(of: "\u{e6}", with: "ae")
            .replacingOccurrences(of: "p\u{e2}t\u{e9}", with: "patee_viande")
        var sortie: [String] = [], courant = String.UnicodeScalarView()
        for u in bas.decomposedStringWithCanonicalMapping.unicodeScalars {
            if u.properties.generalCategory == .nonspacingMark { continue }
            if (u.value >= 0x61 && u.value <= 0x7A) || (u.value >= 0x30 && u.value <= 0x39) || u.value == 0x5F {
                courant.append(u)
            } else {
                if !courant.isEmpty { sortie.append(String(courant)); courant = String.UnicodeScalarView() }
                if u == "%" { sortie.append("%") }
            }
        }
        if !courant.isEmpty { sortie.append(String(courant)) }
        return sortie
    }

    /// Les mots d'un nom, sans les mentions. « sans sucre » n'en fait qu'un (« cola sans sucre » n'est pas « Cola, sucré,
    /// sans caféine »), « 5 % » aussi (« steak haché 5 % » : 155 kcal, 231 pour le steak haché moyen).
    static func elements(_ texte: String) -> [String] {
        let b = bruts(texte)
        var ms: [String] = [], i = 0
        while i < b.count {
            if let mention = mentions.first(where: { b[i...].starts(with: $0) }) { i += mention.count; continue }
            if b[i] == "%" {
                if let d = ms.last, d.allSatisfy(\.isASCIIDigit) { ms[ms.count - 1] = d + "pc" }
            } else if b[i] == "sans" {
                if i + 1 < b.count, ["la", "le", "les", "l"].contains(b[i + 1]) { i += 1 }
                if i + 1 < b.count, b[i + 1] != "%" { ms.append("sans_" + racine(b[i + 1])); i += 1 }
            } else {
                ms.append(b[i])
            }
            i += 1
        }
        return ms
    }

    static func garde(_ m: String) -> Bool { !vides.contains(m) && !m.allSatisfy(\.isASCIIDigit) && m.unicodeScalars.count > 1 }

    /// Les mots d'un nom de la table.
    static func mots(_ texte: String) -> [String] { elements(texte).filter(garde).map(racine) }

    /// Les mots d'un nom donné par l'IA (synonymes compris) : les principaux, dans l'ordre ; les secondaires (après « à »,
    /// « au », « avec », « sauce ») ; et ceux que l'entrée doit avoir pour être le même aliment (tous, sauf la cuisson,
    /// comparée à part).
    static func motsRequete(_ texte: String) -> (principaux: [String], secondaires: Set<String>, dus: Set<String>) {
        let ms = elements(texte)
        var principaux: [String] = [], secondaires: Set<String> = [], dus: Set<String> = [], apres = false
        for (i, mot) in ms.enumerated() {
            // « patate » est la pomme de terre, sauf dans « patate douce ».
            let douce = mot == "patate" && i + 1 < ms.count && (ms[i + 1] == "douce" || ms[i + 1] == "douces")
            let synonyme = synonymes[mot]
            for m in (douce ? mot : synonyme ?? mot).split(separator: " ").map(String.init) {
                if liens.contains(m) { apres = true }
                guard garde(m) else { continue }
                let r = racine(m)
                if apres { secondaires.insert(r) } else { principaux.append(r) }
                if motCuisson[r] == nil, !(synonyme != nil && dOffice.contains(m)), !facultatifs.contains(m) { dus.insert(r) }
            }
        }
        return (principaux, secondaires, dus)
    }

    /// Ce qu'une entrée a de particulier et que le nom doit dire : ses mots après « au », « avec »… (sauf la cuisson) et son
    /// pourcentage. « Omelette au fromage » n'est pas « omelette », ni « Faisselle, 0 % MG » « faisselle ».
    static func garniture(_ texte: String) -> Set<String> {
        let ms = elements(texte), lien = ms.firstIndex(where: liens.contains) ?? ms.count
        var sortie: Set<String> = []
        for (i, m) in ms.enumerated() where garde(m) {
            let pourcentage = m.count > 2 && m.hasSuffix("pc") && m.dropLast(2).allSatisfy(\.isASCIIDigit)
            let r = racine(m)
            if (i >= lien || pourcentage) && motCuisson[r] == nil { sortie.insert(r) }
        }
        return sortie
    }

    static func cuissons(_ ms: Set<String>) -> Set<String> { Set(ms.compactMap { motCuisson[$0] }) }
    static func morceaux(_ ms: Set<String>) -> Set<String> { Set(ms.compactMap { morceauDe[$0] }) }

    /// Deux cuissons compatibles : l'une non précisée (ou seulement « cuit » face à une cuisson), ou le même groupe ;
    /// jamais cru face à cuit.
    static func cuissonsCompatibles(_ a: Set<String>, _ b: Set<String>) -> Bool {
        let ga = Set(a.compactMap { groupes[$0] }), gb = Set(b.compactMap { groupes[$0] })
        let cuitA = !ga.subtracting(["cru"]).isEmpty || a.contains("cuit"), cuitB = !gb.subtracting(["cru"]).isEmpty || b.contains("cuit")
        if (ga.contains("cru") && cuitB) || (gb.contains("cru") && cuitA) { return false }
        if !ga.isEmpty && !gb.isEmpty { return !ga.isDisjoint(with: gb) }
        return true
    }
}

private extension Character {
    var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}
