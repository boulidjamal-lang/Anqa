import Foundation

/// Un aliment de la table de référence : la table CIQUAL de l'Anses (2020, licence ouverte Etalab), 3 166 aliments
/// génériques nommés en français, avec leurs calories et macros pour 100 g. Quand la table ne donne pas les calories,
/// elles sont recalculées d'après les nutriments (4 / 4 / 9 kcal par gramme, fibres et alcool compris) ; une macro inconnue
/// se déduit de l'eau et du reste (comptée à zéro, elle donnait un melon à 5 kcal).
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
/// - `meme` : seule une entrée qui a tous les mots du nom est prise d'office ; les autres sont seulement proposées. Jamais pour un
///   nom trop vague (« sauce »), ni pour une sauce qui se fait de mille façons (« Sauce à la crème »).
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
        /// Une sauce qui se fait de mille façons (« Sauce au curry »), à la différence d'un produit (« Sauce soja »).
        let recette: Bool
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
                                  garniture: MotsAliment.garniture(a.nom), recette: MotsAliment.recette(a.nom), longueur: a.nom.unicodeScalars.count))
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
        let (principaux, secondaires, dus, tetes) = MotsAliment.motsRequete(nom)
        guard let principal = principaux.first else { return [] }
        let ensemblePrincipaux = Set(principaux)
        let ms = ensemblePrincipaux.union(secondaires), vague = ms.isSubset(of: MotsAliment.vagues)
        let cuissonNom = MotsAliment.cuissons(ms), morceauNom = MotsAliment.morceaux(ms)
        var vus: Set<Int> = []
        for m in ms { for i in index[m] ?? [] { vus.insert(i) } }
        func pm(_ m: String) -> Double { poids(m) * (secondaires.contains(m) && !ensemblePrincipaux.contains(m) ? 0.3 : 1) }
        var trouves: [(score: Double, i: Int)] = []
        for i in vus {
            let e = entrees[i]
            guard let tete = e.tete, tetes.contains(tete) else { continue }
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
                                    meme: !vague && !e.recette && dus.isSubset(of: e.mots) && e.garniture.isSubset(of: ms))
        }
    }

    /// Le score à partir duquel une entrée est prise pour l'aliment nommé (réglé sur le banc d'essai).
    public static let seuil = 0.7

    /// L'entrée qui est sûrement cet aliment : la plus proche au score suffisant et qui soit le même ; sinon rien.
    public func prendre(_ nom: String) -> ReferenceTrouvee? { chercher(nom).first { $0.score >= Self.seuil && $0.meme } }

    /// Celle dont on compte les valeurs pour un aliment vu par l'IA, d'après ce qu'elle en dit pour 100 g (tout à zéro : rien) ; `nil`, et ce
    /// sont celles de l'IA. Celle prise d'office, sauf crue à plus d'un facteur 2 des calories vues sans cuisson dans le nom (des carottes
    /// à 100 kcal sont glacées, pas crues : 40) ; sinon celle qui corrige des valeurs impossibles.
    public func compter(_ nom: String, _ dites: ValeursIA) -> ReferenceTrouvee? {
        let juste = corriger(nom, dites)
        guard let sure = prendre(nom) else { return juste }
        return sure.cru && !Self.cuissonPrecisee(nom) && !RepasDetecte.plausible(sure.aliment.kcal, juste?.aliment.kcal ?? dites.kcal100) ? juste : sure
    }

    /// L'entrée à compter quand les valeurs pour 100 g annoncées pour ce nom sont impossibles : « poulet rôti » à 480 kcal et 64 g de
    /// glucides, les valeurs d'une barre de céréales. `nil` : elles se tiennent, ou la table ne connaît pas cet aliment. On les compare aux
    /// entrées qui sont le même aliment. Impossibles : leurs calories sortent de la fourchette d'un facteur 1,5 et leurs macros sont à
    /// 60 g ou plus de la plus proche ; ou d'un facteur 3 et 40 g. Réglé pour ne toucher à aucune valeur juste (346 vérifiées).
    public func corriger(_ nom: String, _ dites: ValeursIA) -> ReferenceTrouvee? { ecart(nom, dites)?.juste }

    /// Ces valeurs sont-elles celles d'un autre aliment, rangées sous ce nom par erreur ? Impossibles, et d'une autre composition : la part
    /// des calories qui vient des protéines, des glucides et des lipides. Des pâtes notées sèches ont la leur : elles restent des pâtes.
    public func dUnAutre(_ nom: String, _ dites: ValeursIA) -> Bool { (ecart(nom, dites)?.composition ?? 0) >= 0.6 }

    private func ecart(_ nom: String, _ v: ValeursIA) -> (juste: ReferenceTrouvee, composition: Double)? {
        let memes = chercher(nom, nombre: 20).filter(\.meme)
        guard v.kcal100 > 0, let juste = memes.first else { return nil }
        var bas = Double.infinity, haut = 0.0, loin = Double.infinity, composition = Double.infinity
        let parts = Self.parts(v.p100, v.c100, v.f100)
        for a in memes.map(\.aliment) {
            bas = min(bas, a.kcal)
            haut = max(haut, a.kcal)
            loin = min(loin, abs(v.p100 - a.p) + abs(v.c100 - a.c) + abs(v.f100 - a.f))
            composition = min(composition, zip(parts, Self.parts(a.p, a.c, a.f)).reduce(0) { $0 + abs($1.0 - $1.1) })
        }
        let hors = max(v.kcal100 / max(haut, 5), max(bas, 5) / v.kcal100)
        return (hors >= 1.5 && loin >= 60) || (hors >= 3 && loin >= 40) ? (juste, composition) : nil
    }

    /// La part des calories qui vient des protéines, des glucides et des lipides.
    private static func parts(_ p: Double, _ c: Double, _ f: Double) -> [Double] {
        let somme = 4 * p + 4 * c + 9 * f
        return somme > 0 ? [4 * p / somme, 4 * c / somme, 9 * f / somme] : [0, 0, 0]
    }

    /// Ce qu'enlève à une entrée proposée un facteur 2 entre ses calories et celles que l'IA a vues.
    static let poidsCalories = 0.3

    /// Les entrées à proposer sous un aliment, de la plus utile à la moins utile : le nom, et les calories que l'IA a vues (« poulet »
    /// à 165 kcal : une cuisse rôtie, pas une escalope panée à 339). Sans estimation : celles de l'entrée prise d'office, sinon la
    /// médiane des entrées proches. Ne change rien à ce qui est pris d'office.
    public func proposer(_ nom: String, kcal: Double = 0, nombre: Int = 3) -> [ReferenceTrouvee] {
        let proches = chercher(nom, nombre: 20)
        guard !proches.isEmpty else { return [] }
        let valeurs = proches.map(\.aliment.kcal).sorted(), milieu = valeurs.count / 2
        let mediane = valeurs.count % 2 == 1 ? valeurs[milieu] : (valeurs[milieu - 1] + valeurs[milieu]) / 2
        let vu = kcal > 0 ? kcal : prendre(nom)?.aliment.kcal ?? mediane
        // Sous 5 kcal, les calories se valent (un café à 1 ou à 4). À égalité, l'ordre de `chercher`.
        let notees = proches.enumerated().map { k, r -> (note: Double, rang: Int, r: ReferenceTrouvee) in
            let note = r.score - Self.poidsCalories * abs(log2(max(r.aliment.kcal, 5) / max(vu, 5)))
            return ((note * 1e9).rounded() / 1e9, k, r)
        }
        return notees.sorted { $0.note != $1.note ? $0.note > $1.note : $0.rang < $1.rang }.prefix(nombre).map(\.r)
    }

    /// Le nom dit-il comment l'aliment est préparé (cru, cuit, frit, grillé…) ?
    public static func cuissonPrecisee(_ nom: String) -> Bool {
        let (principaux, secondaires, _, _) = MotsAliment.motsRequete(nom)
        return !MotsAliment.cuissons(Set(principaux).union(secondaires)).isEmpty
    }
}

/// Les mots d'un nom d'aliment, pour les comparer : minuscules, sans accents, sans mots vides, ramenés à leur racine
/// (pluriel, féminin), avec quelques synonymes (« steak » : bœuf).
enum MotsAliment {
    static let vides: Set<String> = Set(("de du des la le les l d au aux a en et ou avec un une pour sur type aliment moyen nd ns sauf "
        + "preemballe preemballee maison fait facon style a base partie").split(separator: " ").map(String.init))
    /// Noms courants que la table range sous un autre mot principal, au pluriel aussi (« spaghettis »).
    static let synonymes: [String: String] = {
        var d = ["steak": "boeuf steak", "bifteck": "boeuf steak", "entrecote": "boeuf entrecote", "hamburger": "hamburger",
                 "pates": "pates seches standard", "frites": "frites pomme de terre", "patate": "pomme de terre", "ketchup": "ketchup",
                 "nuggets": "poulet nuggets", "zero": "non sucre edulcorants", "light": "non sucre edulcorants"]
        for p in ["spaghetti", "tagliatelle", "penne", "coquillette", "macaroni", "farfalle", "fusilli", "fettuccine", "linguine",
                  "rigatoni", "conchiglie"] { d[p] = "pates seches standard" }
        return d
    }()
    /// Les mêmes par racine, sauf « pates » (« pâte » n'est pas « pâtes ») et « frites ».
    private static let parRacine = Dictionary(uniqueKeysWithValues: synonymes.filter { $0.key != "pates" && $0.key != "frites" }.map { (racine($0.key), $0.value) })
    /// De même, mais seulement au début du nom (« crème de marrons » n'est pas « châtaigne ») : la table écrit « Bette ou blette »,
    /// « Boeuf, bavette », « Pain, baguette ».
    private static let enTete: [String: String] = Dictionary(uniqueKeysWithValues: [
        "baguette": "pain baguette", "pita": "pain pita", "blette": "bette blette", "clementine": "clementine mandarine",
        "mandarine": "clementine mandarine", "marron": "chataigne marron", "colin": "lieu colin",
        "calamar": "calmar calamar encornet", "calmar": "calmar calamar encornet", "encornet": "calmar calamar encornet",
        "gambas": "crevette", "maki": "sushi maki", "sushi": "sushi maki", "kebab": "sandwich grec kebab", "pak": "chou chinois pak",
        "coleslaw": "salade chou coleslaw", "cappuccino": "cafe cappuccino", "infusion": "tisane", "coca": "cola",
        "soda": "boisson gazeuse sucre", "bleuet": "myrtille", "boulgour": "boulgour ble", "bulgur": "boulgour ble", "chevre": "fromage chevre",
        "bavette": "boeuf bavette", "onglet": "boeuf onglet", "rumsteck": "boeuf rumsteck", "rumsteak": "boeuf rumsteck",
        "faux": "boeuf faux", "rosbif": "boeuf rosbif", "vinaigrette": "sauce vinaigrette", "pesto": "sauce pesto",
        "bechamel": "sauce bechamel", "aioli": "sauce aioli", "margarine": "matiere grasse vegetale margarine",
        "nutella": "pate tartiner chocolat noisette"].map { (racine($0.key), $0.value) })
    /// Et quand le nom ne dit rien de plus que « cuit » : l'ordinaire (« riz » est du riz blanc, « purée » de la purée de pommes de terre).
    private static let seuls: [String: String] = Dictionary(uniqueKeysWithValues: [
        "riz": "riz blanc", "puree": "pomme de terre puree", "noix": "noix cerneaux seches", "semoule": "semoule ble dur",
        "huile": "huile vegetale", "sucre": "sucre blanc", "chips": "chips pomme de terre", "creme": "creme lait",
        "cafe": "cafe non instantane non sucre pret boire", "the": "the infuse non sucre"].map { (racine($0.key), $0.value) })
    /// « Poulet rôti » sans plus : le poulet entier, avec sa peau (la table a une entrée par morceau, et aucune ne disait « poulet rôti »).
    private static let seulsRotis: [String: String] = [racine("poulet"): "poulet viande peau roti cuit four"]
    /// « Crème fraîche », « crème liquide » : la « Crème de lait » de la table, ni un dessert ni une crème de marrons.
    private static let cremes = Set(["fraiche", "liquide", "epaisse", "legere", "entiere", "fleurette"].map(racine))
    /// Trop vague pour être sûr : une sauce va de 38 à 518 kcal, « Sauce (aliment moyen) » n'en dit rien.
    static let vagues = Set(["sauce"].map(racine))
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
    /// cuites », « Vin blanc mousseux », « Poitrine de porc demi-sel », « Sauce végétale type bolognaise »).
    static let transformes: Set<String> = Set(["frais", "fraiche", "feuille", "graine", "germe", "germee", "fume", "fumee", "puree", "fourre",
                                               "fourree", "cone", "moulu", "seche", "seches", "sec", "deshydrate", "poudre", "confit", "appertise", "sirop",
                                               "lyophilise", "concentre", "instantane", "reconstitue", "deshydratee", "boulettes", "mousseux",
                                               "sel", "vegetal", "vegetale"].map(racine))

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
    /// sans caféine »), « 5 % » aussi (« steak haché 5 % » : 155 kcal, 231 pour le steak haché moyen). « Pâte à tartiner » : ce
    /// qu'elle est, pas une garniture.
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
            } else if b[i] == "a", i + 1 < b.count, b[i + 1] == "tartiner" {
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

    /// La place du premier mot qui compte.
    private static func premier(_ ms: [String]) -> Int { ms.firstIndex(where: garde) ?? ms.count }

    /// Les mots d'un nom et leurs synonymes. Dans un synonyme, seuls son premier mot et celui du nom peuvent être le mot principal
    /// d'une entrée : « thé », lu « thé infusé non sucré », n'est pas « Sucre blanc ».
    private static func elargir(_ ms: [String]) -> [(mot: String, synonyme: Bool, principal: Bool)] {
        let tete = premier(ms)
        let dits = ms.indices.filter { garde(ms[$0]) && !["cuit", "eau"].contains(motCuisson[racine(ms[$0])]) && !facultatifs.contains(ms[$0]) }
        let nature = dits.filter { motCuisson[racine(ms[$0])] == nil }
        let roti = nature.count == 1 && cuissons(Set(ms.filter(garde).map(racine))).subtracting(["cuit"]) == ["four"]
        var sortie: [(mot: String, synonyme: Bool, principal: Bool)] = []
        for (i, m) in ms.enumerated() {
            let r = racine(m), suivant = i + 1 < ms.count ? racine(ms[i + 1]) : "", s: String?
            if dits == [i], let seul = seuls[r] {
                s = seul                                           // seul, ou cuit sans plus (« riz frit » n'est pas du riz blanc)
            } else if roti, nature == [i], let entier = seulsRotis[r] {
                s = entier
            } else if r == racine("patate"), suivant == racine("douce") {
                s = nil                                            // la patate douce n'est pas une pomme de terre
            } else if i == tete, r == racine("creme"), cremes.contains(suivant) {
                s = seuls[r]
            } else {
                s = (i == tete ? enTete[r] : nil) ?? synonymes[m] ?? parRacine[r]
            }
            guard let s else { sortie.append((m, false, true)); continue }
            for (k, x) in s.split(separator: " ").map(String.init).enumerated() { sortie.append((x, true, k == 0 || racine(x) == r)) }
        }
        return sortie
    }

    /// Les mots d'un nom donné par l'IA (synonymes compris) : les principaux, dans l'ordre ; les secondaires (après « à »,
    /// « au », « avec », « sauce ») ; ceux que l'entrée doit avoir pour être le même aliment (tous, sauf la cuisson, comparée à
    /// part) ; et ceux qui peuvent en être le mot principal. « Sauce » en tête est l'aliment (« sauce tomate ») ; plus loin, une
    /// garniture (« poulet sauce curry »).
    static func motsRequete(_ texte: String) -> (principaux: [String], secondaires: Set<String>, dus: Set<String>, tetes: Set<String>) {
        let ms = elargir(elements(texte)), tete = premier(ms.map(\.mot))
        var principaux: [String] = [], secondaires: Set<String> = [], dus: Set<String> = [], tetes: Set<String> = [], apres = false
        for (i, (m, synonyme, principal)) in ms.enumerated() {
            if liens.contains(m), !(m == "sauce" && i == tete) { apres = true }
            guard garde(m) else { continue }
            let r = racine(m)
            if apres {
                secondaires.insert(r)
            } else {
                principaux.append(r)
                if principal { tetes.insert(r) }
            }
            if motCuisson[r] == nil, !(synonyme && dOffice.contains(m)), !facultatifs.contains(m) { dus.insert(r) }
        }
        return (principaux, secondaires, dus, tetes)
    }

    /// Ce qu'une entrée a de particulier et que le nom doit dire : ses mots après « au », « avec »… (sauf la cuisson) et son
    /// pourcentage. « Omelette au fromage » n'est pas « omelette », ni « Faisselle, 0 % MG » « faisselle ».
    static func garniture(_ texte: String) -> Set<String> {
        let ms = elements(texte), tete = premier(ms)
        let lien = ms.indices.first { liens.contains(ms[$0]) && !(ms[$0] == "sauce" && $0 == tete) } ?? ms.count
        var sortie: Set<String> = []
        for (i, m) in ms.enumerated() where garde(m) {
            let pourcentage = m.count > 2 && m.hasSuffix("pc") && m.dropLast(2).allSatisfy(\.isASCIIDigit)
            let r = racine(m)
            if (i >= lien || pourcentage) && motCuisson[r] == nil { sortie.insert(r) }
        }
        return sortie
    }

    /// « Sauce à la crème », « Sauce au curry » : de mille façons, donc seulement proposées. « Sauce soja » ou « Sauce tartare » sont des
    /// produits, toujours les mêmes.
    static func recette(_ texte: String) -> Bool {
        let ms = elements(texte), i = premier(ms)
        return i < ms.count && ms[i] == "sauce" && ms[(i + 1)...].contains(where: liens.contains)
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
