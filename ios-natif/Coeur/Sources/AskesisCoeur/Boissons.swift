import Foundation

/// Ce qui se boit, d'après un nom ou une étiquette (règles de l'app) : ce qui se note en millilitres et compte dans l'eau bue.
///
/// Le site cherche « lait », « eau », « vin »… n'importe où dans le nom : un brocoli « cuit à l'eau », un camembert « au lait cru », un coq
/// au vin passaient pour des boissons (209 des 3 166 aliments de CIQUAL, 6 ici, des sirops surtout). Au scanner, il cherche « milk »
/// n'importe où dans les catégories : 60 yaourts sur 60 et 60 beurres sur 60 se comptaient en ml.
extension Repas {
    private static let boit: Set<String> = ["eau", "jus", "soda", "coca", "cola", "limonade", "the", "cafe", "lait", "biere", "vin", "smoothie", "nectar", "sirop", "boisson", "infusion", "kombucha", "milkshake",
                                            "cidre", "volvic", "evian", "vittel", "contrex", "hepar", "badoit", "perrier", "cristaline", "vichy", "quezac", "orezza", "salvetat", "thonon", "courmayeur",
                                            "orangina", "oasis", "tropicana", "schweppes", "fanta", "sprite", "pepsi", "lipton", "ricqles", "teisseire", "yop", "actimel", "pellegrino", "redbull"]
    /// Celles-là seulement en tête : « rhum », mais pas « baba au rhum ».
    private static let boitEnTete: Set<String> = ["tisane", "kefir", "diabolo", "champagne", "prosecco", "whisky", "whiskey", "vodka", "rhum", "gin", "tequila", "pastis", "liqueur", "sangria", "porto", "martini",
                                                  "cognac", "calvados", "kir", "panache", "punch", "mojito", "spritz", "tonic", "marsala", "sake", "aperitif"]
    /// Ce qui se pèse, même quand le nom commence par une boisson : « Lait en poudre », « Café moulu », « Café liégeois ».
    private static let sec: Set<String> = ["poudre", "soluble", "moulu", "grain", "grains", "feuille", "feuilles", "capsule", "capsules", "dosettes", "liegeois", "liegeoise"]
    /// Un lait qui se mange à la cuillère ou se pèse (« Lait fermenté à boire » se boit).
    private static let laitsEpais: Set<String> = ["fermente", "concentre", "gelifie", "empresure"]
    /// Un nom qui commence par là se mange, sans même un « au » : « Chocolat lait noisette », « Éclair café ».
    private static let semange: Set<String> = ["chocolat", "chocolats", "biscuit", "biscuits", "gateau", "gateaux", "glace", "glaces", "yaourt", "yaourts", "yogourt", "yogurt", "brioche", "brioches", "pain", "pains",
                                               "barre", "barres", "cereales", "creme", "cremes", "dessert", "desserts", "mousse", "flan", "eclair", "eclairs", "macaron", "macarons", "bonbon", "bonbons", "caramel",
                                               "caramels", "fromage", "fromages", "tablette", "tarte", "cookie", "cookies", "muffin", "cake", "confiture", "riz", "semoule", "galette", "galettes", "crepe", "crepes", "sauce"]
    private static let contenants: Set<String> = ["verre", "verres", "bol", "tasse", "tasses", "bouteille", "canette", "cannette", "brique", "briquette", "gourde", "pichet", "demi", "pinte", "shot", "mug"]
    private static let articles: Set<String> = ["le", "la", "l", "les", "un", "une", "du"]
    /// Devant une boisson, ils en font un ingrédient, un parfum ou une cuisson : « au lait », « à l'eau », « de cidre ».
    private static let liens: Set<String> = ["a", "au", "aux", "la", "l", "le", "de", "d", "du", "des", "avec", "sans", "et", "ou", "type", "parfum", "gout", "saveur", "pour", "en"]

    /// Ce qui s'achète cru et se pèse souvent cuit.
    private static let crus: Set<String> = ["riz", "basmati", "pates", "spaghetti", "spaghettis", "penne", "macaroni", "macaronis", "tagliatelle", "tagliatelles", "fusilli", "fusillis", "coquillette", "coquillettes",
                                            "nouille", "nouilles", "lasagne", "lasagnes", "vermicelle", "vermicelles", "farfalle", "farfalles", "quinoa", "boulgour", "boulghour", "semoule", "couscous", "lentille",
                                            "lentilles", "pois", "haricot", "haricots", "flageolet", "flageolets", "feve", "feves", "poulet", "dinde", "boeuf", "veau", "porc", "agneau", "steak", "steaks", "escalope",
                                            "escalopes", "cuisse", "cuisses", "viande", "blanc", "blancs", "filet", "filets", "pave", "paves", "haut", "aiguillettes", "emince", "saumon", "cabillaud", "colin", "lieu",
                                            "thon", "truite", "dorade", "merlu", "poisson", "crevette", "crevettes"]
    private static let prepares: Set<String> = ["lait", "fume", "fumee", "fumes", "fumees", "conserve", "appertise", "appertisee", "boite", "pane", "panee", "panes", "panees", "nugget", "nuggets", "galette", "galettes",
                                                "farine", "poudre", "souffle", "soufflee", "chips", "cuisine", "cuisinee", "cuisines", "cuisinees", "salade", "soupe", "sauce", "marine", "marinee", "pret", "prete"]

    /// L'aide « pesé cuit ? » a un sens : l'aliment est lui-même un féculent, une viande ou un poisson à cuire. Un riz au lait, un saumon fumé,
    /// une pâte à tartiner ou un sandwich au poulet se mangent tels quels.
    static func seCuit(_ nom: String) -> Bool {
        guard let premier = mots(nom).drop(while: articles.contains).first else { return false }
        return crus.contains(premier) && prepares.isDisjoint(with: mots(nom))
    }

    private static func mots(_ texte: some StringProtocol) -> [String] { Calculs.normaliserRecherche(.texte(String(texte))).split(separator: " ").map(String.init) }

    /// Cet aliment se boit. Il est dit avant la première virgule ou parenthèse ; la suite le précise (« Moules marinières (vin blanc) »).
    static func seBoit(_ nom: String) -> Bool {
        let tous = mots(nom), tete = Array(mots(nom.prefix { $0 != "," && $0 != "(" }).drop(while: articles.contains))
        guard let premier = tete.first, sec.isDisjoint(with: tous) else { return false }
        if zip(tous, tous.dropFirst()).contains(where: { ($0 == "a" && $1 == "boire") || ($0 == "red" && $1 == "bull") }) { return true }
        let second = tete.dropFirst().first ?? ""
        if premier == "lait", laitsEpais.contains(second) { return false }
        // Un cocktail se boit, pas celui « de crevettes ».
        if premier == "cocktail" { return !["de", "d", "aux", "au"].contains(second) }
        if boit.contains(premier) || boitEnTete.contains(premier) { return true }
        if semange.contains(premier) { return false }
        if contenants.contains(premier) { return !boit.isDisjoint(with: tete) }
        return zip(tete, tete.dropFirst()).contains { !liens.contains($0) && boit.contains($1) }
    }
}

extension RechercheAliments {
    /// Les catégories d'OpenFoodFacts qui ne rangent que des boissons.
    private static let boissonsOFF: Set<String> = ["en:beverages", "en:waters", "en:milks", "en:juices-and-nectars", "en:fruit-juices", "en:sodas", "en:beers", "en:wines", "en:dairy-drinks", "en:smoothies",
                                                   "en:plant-based-beverages", "en:plant-based-milk-alternatives", "en:alcoholic-beverages", "en:iced-teas", "en:energy-drinks"]
    private static let quantite = try! NSRegularExpression(pattern: "[0-9][\\s\\u00A0\\u202F]*(ml|cl|l|kg|g|gr|grammes?)(?![A-Za-z0-9_])", options: .caseInsensitive)

    /// L'unité d'un produit scanné : ce que dit l'étiquette (« 140 g », « 1 L »), et les catégories seulement si elle ne dit rien. Un lait vendu
    /// « 1000 g » se verse quand même en verres de 200 ml.
    static func uniteEtiquette(_ p: JSONValeur) -> String {
        /// La première quantité écrite dans ce champ.
        func ecrite(_ cle: String) -> String? {
            guard let v = p[cle], v.estVraiJS else { return nil }
            let t = v.chaineJS
            return quantite.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)).flatMap { Range($0.range(at: 1), in: t) }.map { ["ml", "cl", "l"].contains(t[$0].lowercased()) ? "ml" : "g" }
        }
        let declaree = p["product_quantity_unit"]?.texte, seBoit = !boissonsOFF.isDisjoint(with: (p["categories_tags"].flatMap { $0.estVraiJS ? $0.liste : nil } ?? []).map(\.chaineJS))
        if declaree == "ml" || (seBoit && ecrite("serving_size") == "ml") { return "ml" }
        return declaree == "g" ? "g" : ecrite("quantity") ?? ecrite("serving_size") ?? (seBoit ? "ml" : "g")
    }
}
