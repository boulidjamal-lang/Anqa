import Foundation

/// La liste des recettes d'Askēsis : une catégorie à la fois (celle du repas visé, ou toutes), des affinages qui se
/// cumulent, un tri ; une recherche porte sur toutes les catégories, sur le nom puis sur les ingrédients
/// (`renderBibliothequeRecettes`).
public final class BibliothequeRecettes: @unchecked Sendable {
    /// Les catégories : clé, nom sur le bouton, nom dans une ligne (`CATEGORIES_RECETTES`).
    public static let categories: [(cle: String, nom: String, ligne: String)] = [
        ("toutes", "Toutes", ""), ("plat", "Plats", "plat"), ("entree", "Entrées et soupes", "entrée ou soupe"),
        ("petit-dej", "Petit-déjeuner", "petit-déjeuner"), ("collation", "Collations", "collation"), ("dessert", "Desserts", "dessert"),
        ("accompagnement", "Accompagnements", "accompagnement"), ("pain", "Pains", "pain"), ("sauce", "Sauces et tartinades", "sauce ou tartinade"),
        ("boisson", "Boissons", "boisson"),
    ]

    /// La catégorie qu'on ouvre en visant un repas (`categorieDuRepas`).
    public static func categorie(duRepas repas: String) -> String { ["breakfast": "petit-dej", "snack": "collation"][repas] ?? "plat" }

    public enum Tri: String, Sendable, CaseIterable {
        case nom, proteines, kcal
    }

    /// Les affinages, cumulables. « Protéinées » : au moins 20 g par portion ; « Dans mon reste » : une portion qui tient
    /// dans les calories qui restent aujourd'hui ; « Végétariennes » : ni viande, ni poisson, ni fruits de mer.
    public struct Affinages: Equatable, Sendable {
        public var proteinees = false, reste = false, vege = false
        public init(proteinees: Bool = false, reste: Bool = false, vege: Bool = false) {
            self.proteinees = proteinees
            self.reste = reste
            self.vege = vege
        }
    }

    public static let proteinesMin = 20.0

    /// Ce qu'on calcule une fois par recette : valeurs par portion, végétarienne ou non, textes de recherche.
    struct Info {
        var t: Recettes.Totaux
        var nom: String
        var vege: Bool
        var ingredients: String
    }

    // Viande, poisson ou fruits de mer parmi les ingrédients ; et, dans la recette écrite, un bouillon, un fond ou une
    // sauce qui en contiennent (`RE_VIANDE_POISSON`, `RE_VIANDE_POISSON_TEXTE`).
    private static let viandePoisson = try! NSRegularExpression(pattern: #"\b(boeuf|porc|veau|agneau|mouton|poulet|poule|coq|dinde|canard|magrets?|oie|caille|pintade|lapin|bison|gibier|chevreuil|sanglier|jambon|lard|lardons?|bacon|saindoux|pancetta|guanciale|prosciutto|coppa|chorizo|salami|pepperoni|saucisses?|saucisson|merguez|andouille|boudin|rillettes|viandes?|steak|hachis|paleron|macreuse|faux filet|entrecote|escalope|cuisses? de poulet|ailes de poulet|haut de cuisse|pilons?|foie|gesiers?|rognons?|corned|pansettes?|graisse de (poulet|canard|boeuf)|poissons?|saumon|thon|cabillaud|morue|colin|merlu|lieu|sole|bar|dorade|daurade|rouget|vivaneau|fletan|haddock|hareng|maquereau|sardines?|anchois|truite|tilapia|rascasse|loup|espadon|crevettes?|gambas|crabe|homard|langouste|langoustines?|moules?|huitres?|palourdes?|coques|calamars?|encornets?|poulpe|seiche|saint jacques|petoncles?|surimi|ecrevisses?|gelatine|chair)\b"#)
    private static let viandePoissonTexte = try! NSRegularExpression(pattern: #"(bouillon de (volaille|poulet|boeuf|viande)|fond de (veau|volaille)|jus de viande|sauce (de )?poisson|nuoc|worcestershire|pate de crevettes|anchois|gelatine)"#)

    private static func trouve(_ re: NSRegularExpression, dans s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    public let recettes: [JSONValeur]
    let infos: [Info]

    public init(_ recettes: [JSONValeur]) {
        self.recettes = recettes
        infos = recettes.map { r in
            let ingredients = (r["ingredients"]?.liste ?? []).map { Calculs.normaliserRecherche($0["nom"]) }
            let lignes = (r["lignes"]?.liste ?? []).map { Calculs.normaliserRecherche($0) }
            return Info(t: Recettes.totaux(r), nom: Calculs.normaliserRecherche(r["nom"]),
                        vege: !ingredients.contains { Self.trouve(Self.viandePoisson, dans: $0) } && !lignes.contains { Self.trouve(Self.viandePoissonTexte, dans: $0) },
                        ingredients: (ingredients + lignes).joined(separator: " | "))
        }
    }

    /// Les recettes livrées avec l'app.
    public static let askesis = BibliothequeRecettes(Recettes.askesis)

    /// Les catégories qu'on propose : « Toutes » et celles qui ont au moins une recette.
    public var categoriesPresentes: [(cle: String, nom: String)] {
        let presentes = Set(recettes.compactMap { $0["categorie"]?.texte })
        return Self.categories.filter { $0.cle == "toutes" || presentes.contains($0.cle) }.map { ($0.cle, $0.nom) }
    }

    /// `localeCompare(…, 'fr')`.
    static func compareFr(_ a: String, _ b: String) -> Int {
        switch a.compare(b, options: [], range: nil, locale: Locale(identifier: "fr")) {
        case .orderedAscending: return -1
        case .orderedSame: return 0
        case .orderedDescending: return 1
        }
    }

    /// Ce que la feuille montre : les recettes de la liste (leurs rangs dans `recettes`).
    ///
    /// - Parameter reste: les calories qui restent aujourd'hui (objectif moins ce qui est mangé, arrondi) ; « dans mon
    ///   reste » n'agit que s'il en reste.
    public func liste(categorie: String, recherche: String, affinages: Affinages, reste: Double, tri: Tri) -> [JSONValeur] {
        let q = Calculs.normaliserRecherche(.texte(recherche))
        let mots = q.isEmpty ? [] : q.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let resteActif = affinages.reste && reste > 0
        // Une recherche : le nom d'abord, puis les ingrédients (« poulet » trouve aussi le poulet basquaise).
        func rang(_ x: Info) -> Int {
            if mots.isEmpty { return 0 }
            if mots.allSatisfy({ x.nom.contains($0) }) { return 1 }
            if mots.allSatisfy({ x.nom.contains($0) || x.ingredients.contains($0) }) { return 2 }
            return 0
        }
        var gardes: [(rang: Int, i: Int)] = []
        for (i, r) in recettes.enumerated() {
            let x = infos[i]
            let ecarte = !q.isEmpty ? (rang(x) == 0) : (categorie != "toutes" && r["categorie"]?.texte != categorie)
            if ecarte { continue }
            if affinages.proteinees && !(x.t.parPortionP >= Self.proteinesMin) { continue }
            if resteActif && !(x.t.parPortionKcal <= reste) { continue }
            if affinages.vege && !x.vege { continue }
            gardes.append((rang(x), i))
        }
        func ordre(_ a: Int, _ b: Int) -> Int {
            let nomA = recettes[a]["nom"]?.chaineJS ?? "", nomB = recettes[b]["nom"]?.chaineJS ?? ""
            switch tri {
            case .nom: return Self.compareFr(nomA, nomB)
            case .proteines:
                let d = infos[b].t.parPortionP - infos[a].t.parPortionP
                return d != 0 && !d.isNaN ? (d < 0 ? -1 : 1) : Self.compareFr(nomA, nomB)
            case .kcal:
                let d = infos[a].t.parPortionKcal - infos[b].t.parPortionKcal
                return d != 0 && !d.isNaN ? (d < 0 ? -1 : 1) : Self.compareFr(nomA, nomB)
            }
        }
        // Tri stable : à égalité, l'ordre de la liste est gardé.
        gardes.sort { a, b in
            if a.rang != b.rang { return a.rang < b.rang }
            let o = ordre(a.i, b.i)
            return o != 0 ? o < 0 : a.i < b.i
        }
        return gardes.map { recettes[$0.i] }
    }

    /// Les valeurs par portion d'une recette de la liste.
    public func totaux(_ r: JSONValeur) -> Recettes.Totaux { Recettes.totaux(r) }

    /// « 412 kcal · P 32 g · G 40 g · L 12 g — par portion », précédée de la catégorie quand la liste en mêle
    /// plusieurs (`renderBibliothequeRecettes`).
    public static func resume(_ r: JSONValeur, avecCategorie: Bool) -> String {
        let t = Recettes.totaux(r)
        var cat = ""
        if avecCategorie, let c = categories.first(where: { $0.cle == r["categorie"]?.texte && !$0.ligne.isEmpty })?.ligne {
            cat = c.prefix(1).uppercased() + c.dropFirst() + " · "
        }
        return cat + Recettes.resume(t)
    }

    /// « 3 recettes », « 1 recette trouvée ».
    public static func compte(_ n: Int, recherche: Bool) -> String {
        "\(n)\u{a0}recette\(n > 1 ? "s" : "")" + (recherche ? " trouvée" + (n > 1 ? "s" : "") : "")
    }

    /// Les libellés des affinages et leur état : « Protéinées ≥ 20 g », « Mon reste ≤ 640 kcal » (grisé s'il ne reste rien).
    public static func libellesAffinages(reste: Double) -> [(cle: String, libelle: String, grise: Bool)] {
        [("proteinees", "Protéinées ≥\u{a0}\(JSONValeur.chaineJS(proteinesMin))\u{a0}g", false),
         ("reste", reste > 0 ? "Mon reste ≤\u{a0}\(Carnet.milliersFr(reste))\u{a0}kcal" : "Mon reste\u{a0}: 0\u{a0}kcal", !(reste > 0)),
         ("vege", "Végétariennes", false)]
    }

    /// Rien ne correspond : on dit de retirer un filtre s'il y en a un.
    public static func aucune(filtres: Bool) -> String { "Aucune recette ne correspond" + (filtres ? " : retire un filtre pour en voir plus" : "") + "." }
}

extension Recettes {
    /// « 412 kcal · P 32 g · G 40 g · L 12 g — par portion ».
    public static func resume(_ t: Totaux) -> String {
        "\(JSONValeur.chaineJS(MathJS.arrondi(t.parPortionKcal))) kcal · P \(JSONValeur.chaineJS(MathJS.arrondi(t.parPortionP))) g · G \(JSONValeur.chaineJS(MathJS.arrondi(t.parPortionC))) g · L \(JSONValeur.chaineJS(MathJS.arrondi(t.parPortionF))) g — par portion"
    }
}
