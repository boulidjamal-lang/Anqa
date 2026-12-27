import Foundation

/// Noter et retirer ce qu'on mange, à l'identique de l'appli web : l'aliment rangé dans le repas a les mêmes champs
/// et les mêmes valeurs, pour que les deux applis l'affichent pareil.
public enum Repas {
    /// Les repas d'une journée, dans l'ordre, et leur nom à l'écran (`MEAL_LABELS`).
    public static let ordre = Calculs.repas
    public static let libelles: [String: String] = ["breakfast": "Petit-déjeuner", "lunch": "Déjeuner", "snack": "Collation", "dinner": "Dîner"]

    /// Minuscules, sans accents (`normalize('NFD')`, accents retirés) : la forme sous laquelle un nom est reconnu.
    static func sansAccents(_ nom: String) -> String {
        var s = String.UnicodeScalarView()
        for u in nom.decomposedStringWithCanonicalMapping.unicodeScalars where !(u.value >= 0x300 && u.value <= 0x36F) { s.append(u) }
        return String(s).lowercased()
    }

    /// La densité d'un liquide noté en millilitres quand ses valeurs sont pour 100 g (`densiteLiquide`) : 100 ml
    /// d'huile ne pèsent que 92 g.
    public static func densiteLiquide(_ nom: String) -> Double {
        let n = sansAccents(nom)
        func a(_ mots: String...) -> Bool { mots.contains { n.contains($0) } }
        if a("huile") { return 0.92 }
        if a("miel") { return 1.4 }
        if a("sirop", "melasse", "caramel liquide") { return 1.3 }
        if a("creme fraiche", "creme liquide", "creme entiere") { return 1.0 }
        if a("lait", "yaourt a boire", "kefir", "boisson lactee") { return 1.03 }
        if a("jus", "nectar", "soda", "cola", "limonade", "smoothie") { return 1.04 }
        if a("whisky", "vodka", "rhum", "gin", "tequila", "pastis", "cognac", "liqueur") { return 0.94 }
        if a("vin", "champagne", "cidre") { return 0.99 }
        if a("biere", "panache") { return 1.01 }
        return 1
    }

    private static let alcools: Set<String> = ["biere", "bieres", "vin", "vins", "rose", "champagne", "cidre", "whisky", "whiskey", "vodka", "rhum", "gin", "tequila", "pastis", "aperitif",
                                               "liqueur", "cocktail", "spritz", "mojito", "sangria", "porto", "martini", "cognac", "calvados", "kir", "panache"]

    private static let boissons: Set<String> = ["eau", "jus", "soda", "coca", "cola", "limonade", "the", "cafe", "lait", "biere", "vin", "smoothie", "nectar", "sirop", "boisson", "infusion",
                                                "kombucha", "milkshake", "cidre", "volvic", "evian", "vittel", "contrex", "hepar", "badoit", "perrier", "cristaline", "vichy", "quezac", "orezza",
                                                "salvetat", "thonon", "courmayeur", "orangina", "oasis", "tropicana", "schweppes", "fanta", "sprite", "pepsi", "lipton", "ricqles", "teisseire",
                                                "yop", "actimel", "pellegrino", "redbull"]

    /// Un aliment de la base n'a pas d'unité : son nom est le seul indice qu'il se boit (`uniteProbableParNom`).
    public static func uniteProbable(_ nom: String) -> String {
        if Regles.natives { return seBoit(nom) ? "ml" : "g" }
        let mots = Calculs.normaliserRecherche(.texte(nom)).split(separator: " ").map(String.init)
        if mots.contains(where: boissons.contains) { return "ml" }
        // « red bull », en deux mots.
        return zip(mots, mots.dropFirst()).contains { $0 == "red" && $1 == "bull" } ? "ml" : "g"
    }

    /// Ce qu'un aliment pèse cuit, par rapport à cru : féculents et légumineuses gonflent d'eau (le riz pèse environ
    /// 2,8 fois plus cuit), viandes et poissons en perdent (environ 25 %).
    public struct AideCuit: Equatable, Sendable {
        public let facteur: Double
        /// « le riz », « les pâtes », « la viande »…
        public let nom: String
    }

    /// Un mot entier, lettres accentuées comprises (`motEntier`).
    private static func motEntier(_ formes: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: "(?:^|[^\\p{L}\\p{N}_])(?:" + formes + ")(?![\\p{L}\\p{N}_])", options: [.caseInsensitive])
    }

    private static let aides: [(NSRegularExpression, AideCuit)] = [
        (motEntier("riz|basmati"), AideCuit(facteur: 2.8, nom: "le riz")),
        (motEntier("p[aâ]tes?|spaghettis?|penne|macaronis?|tagliatelles?|fusillis?|coquillettes?|nouilles?|lasagnes?|vermicelles?|farfalles?"), AideCuit(facteur: 2.3, nom: "les pâtes")),
        (motEntier("quinoa"), AideCuit(facteur: 3, nom: "le quinoa")),
        (motEntier("boulgh?our"), AideCuit(facteur: 2.6, nom: "le boulgour")),
        (motEntier("semoule|couscous"), AideCuit(facteur: 2.6, nom: "la semoule")),
        (motEntier("lentilles?"), AideCuit(facteur: 2.5, nom: "les lentilles")),
        (motEntier("pois chiches?|haricots? (?:secs?|rouges?|blancs?|noirs?)|flageolets?|f[eè]ves? s[eè]ches?"), AideCuit(facteur: 2.4, nom: "les légumineuses")),
        (motEntier("poulet|dinde|b[oœ]uf|boeuf|veau|porc|agneau|steak|escalopes?|cuisses?|viande|hach[ée]e?"), AideCuit(facteur: 0.75, nom: "la viande")),
        (motEntier("saumon|cabillaud|colin|lieu|thon frais|truite|dorade|merlu|poisson|crevettes?"), AideCuit(facteur: 0.8, nom: "le poisson"))
    ]
    private static let dejaCuit = motEntier("cuit|cuite|cuits|cuites|bouilli|bouillie|grill[ée]e?s?|po[êe]l[ée]e?s?|vapeur|frite?s?|saut[ée]e?s?|r[ôo]tie?s?")
    private static let ditCru = motEntier("crue?s?")

    /// L'aide cru / cuit pour un aliment (`aideCruCuit`) : les valeurs des tables valent le plus souvent pour
    /// l'aliment cru, alors qu'on pèse l'assiette cuite. Rien pour un aliment dit déjà cuit. L'aide ne convertit
    /// jamais toute seule : elle propose, la personne choisit.
    public static func aideCruCuit(_ nom: String) -> AideCuit? {
        if nom.isEmpty || (Regles.natives && !seCuit(nom)) { return nil }
        let tout = NSRange(nom.startIndex..., in: nom)
        func porte(_ motif: NSRegularExpression) -> Bool { motif.firstMatch(in: nom, options: [], range: tout) != nil }
        if porte(dejaCuit) && !porte(ditCru) { return nil }
        return aides.first { porte($0.0) }?.1
    }

    /// Une boisson alcoolisée ne compte pas comme de l'eau bue (`estAlcool`) ; « sans alcool » et « 0,0 % » non plus
    /// ne sont pas de l'alcool.
    public static func estAlcool(_ nom: String) -> Bool {
        let n = sansAccents(nom)
        if n.contains("sans alcool") || n.range(of: "0[.,]0 ?%", options: .regularExpression) != nil { return false }
        // Un mot entier parmi la liste (les mots sont faits de lettres sans accent, de chiffres et de « _ »).
        var mot = ""
        for u in n.unicodeScalars + [" "] {
            let v = u.value
            if (v >= 0x61 && v <= 0x7A) || (v >= 0x41 && v <= 0x5A) || (v >= 0x30 && v <= 0x39) || v == 0x5F { mot.unicodeScalars.append(u) } else {
                if alcools.contains(mot) { return true }
                mot = ""
            }
        }
        return false
    }

    /// Un nombre tapé dans un champ (`nombreChamp`) : la virgule vaut un point, les espaces des milliers sont
    /// ignorées ; ce qui n'est pas un nombre vaut 0.
    public static func nombreSaisi(_ texte: String) -> Double {
        var s = String(String.UnicodeScalarView(texte.unicodeScalars.drop(while: JSONValeur.estBlancJS).reversed().drop(while: JSONValeur.estBlancJS).reversed()))
        if let virgule = s.firstIndex(of: ",") { s.replaceSubrange(virgule...virgule, with: ".") }
        s = String(String.UnicodeScalarView(s.unicodeScalars.filter { !JSONValeur.estBlancJS($0) }))
        let n = JSONValeur.texte(s).nombreJS
        return n.isFinite ? n : 0
    }

    static func rogner(_ t: String) -> String {
        String(String.UnicodeScalarView(t.unicodeScalars.drop(while: JSONValeur.estBlancJS).reversed().drop(while: JSONValeur.estBlancJS).reversed()))
    }

    /// Ce qu'on tape pour noter un aliment à la main : le nom, la quantité, les valeurs pour 100 g, et — s'ils sont
    /// connus — fibres, sucres, sel et gras saturés pour 100 g.
    public struct Saisie: Equatable, Hashable, Sendable {
        public var nom = ""
        public var quantite = ""
        /// « g » ou « ml ».
        public var unite = "g"
        public var kcal100 = "", proteines100 = "", glucides100 = "", lipides100 = ""
        public var fibres100 = "", sucres100 = "", sel100 = "", grasSatures100 = ""
        /// Le code-barres du produit, quand la saisie part d'un aliment qui en a un : il suit l'aliment noté, tel
        /// que sa source le donne (un texte, parfois un nombre). Un texte vide : pas de code-barres.
        public var code: JSONValeur = ""
        /// D'où part la saisie : la source de l'aliment trouvé (« base », « usda », « historique »…) et son nom ; vides pour une saisie
        /// de zéro. Elle dit si l'aliment est déjà dans la base partagée.
        public var origine = "", nomOrigine = ""
        public init() {}
    }

    /// Une saisie sans calories est presque toujours une saisie ratée : l'écran demande confirmation avant de noter.
    public static func sansCalories(_ s: Saisie) -> Bool { nombreSaisi(s.kcal100) <= 0 }

    /// Une valeur hors de l'ordinaire pour un seul aliment (`alimentInhabituel`) — plus de 1 500 kcal, plus de 1,5 kg
    /// ou de 3 l : la valeur à montrer (« 2 400 kcal »), ou `nil`. L'aliment est noté quand même ; l'écran propose de
    /// le garder ou de le retirer.
    public static func inhabituel(_ aliment: JSONValeur) -> String? {
        let kcal = MathJS.nombre(aliment["kcal"], ou: 0), q = MathJS.nombre(aliment["grams"], ou: 0)
        let ml = aliment["unite"] == .texte("ml")
        if kcal > 1500 { return ModeleRepas.nombre(kcal) + " kcal" }
        if q > (ml ? 3000 : 1500) { return ModeleRepas.nombre(q) + (ml ? " ml" : " g") }
        return nil
    }

    /// La question posée pour une valeur hors de l'ordinaire (`questionAliment`).
    public static func question(_ aliment: JSONValeur, _ valeur: String) -> String {
        valeur + " pour « " + (aliment["name"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "cet aliment") + " » : c'est beaucoup pour un seul aliment. Faute de frappe ?"
    }

    /// La question posée quand la quantité modifiée d'un aliment sort de l'ordinaire (`validerPoidsAliment`) ; rien
    /// si la quantité n'a pas bougé (un aliment déjà gardé tel quel ne repose pas la question).
    public static func questionQuantite(avant: JSONValeur, apres: JSONValeur) -> String? {
        guard MathJS.nombre(apres["grams"]) != MathJS.nombre(avant["grams"]), let valeur = inhabituel(apres) else { return nil }
        return question(apres, valeur)
    }

    /// L'aliment d'une saisie à la main (`validerAjoutManuel`), ou `nil` s'il manque le nom ou la quantité.
    public static func alimentManuel(_ s: Saisie) -> JSONValeur? {
        let nom = rogner(s.nom), g = nombreSaisi(s.quantite)
        if nom.isEmpty || g <= 0 { return nil }
        let ml = s.unite == "ml"
        // Valeurs saisies pour 100 g, quantité en ml : la densité fait le lien.
        let f = (ml ? g * densiteLiquide(nom) : g) / 100
        var a: [String: JSONValeur] = [
            "name": .texte(nom), "grams": .nombre(g), "unite": .texte(ml ? "ml" : "g"),
            "kcal": .nombre(nombreSaisi(s.kcal100) * f), "p": .nombre(nombreSaisi(s.proteines100) * f),
            "c": .nombre(nombreSaisi(s.glucides100) * f), "f": .nombre(nombreSaisi(s.lipides100) * f)
        ]
        // Détails facultatifs : seulement ce qui est renseigné (un champ vide n'est pas un zéro).
        for (cle, texte) in [("fib", s.fibres100), ("suc", s.sucres100), ("sel", s.sel100), ("ags", s.grasSatures100)] where !rogner(texte).isEmpty {
            let v = nombreSaisi(texte)
            if v >= 0 { a[cle] = .nombre(MathJS.arrondi(v * f * 100) / 100) }
        }
        // Le code-barres suit l'aliment : c'est ce qui permet de retrouver le produit exact plus tard.
        if s.code.estVraiJS { a["code"] = s.code }
        if ml && !estAlcool(nom) { a["eauMl"] = .nombre(MathJS.arrondi(g)) }
        return .objet(a)
    }

    /// L'eau que compte une boisson notée (`eauDeLaBoisson`).
    public static func eauDeLaBoisson(_ aliment: JSONValeur?) -> Double { MathJS.nombre(aliment?["eauMl"], ou: 0) }
}

/// La quantité d'un aliment déjà noté, en cours de modification (`ouvrirPoidsAliment`) : ses valeurs suivent la
/// quantité tapée, et l'unité peut changer — les valeurs restent celles de l'aliment, la densité fait le lien (1 ml
/// d'huile pèse 0,92 g) ; le nombre tapé garde son sens : 250 g devient 250 ml.
public struct EditionQuantite: Equatable, Sendable, Identifiable {
    public var id: String { repas + "-" + String(rang) }
    public let repas: String
    public let rang: Int
    public let nom: String
    /// « g » ou « ml ».
    public private(set) var unite: String
    /// Ce qui est tapé dans le champ de la quantité.
    public var champ: String
    /// Les valeurs pour une unité (1 g ou 1 ml), la quantité de départ, et ce que les changements d'unité y ajoutent.
    var kcal: Double, p: Double, c: Double, f: Double
    let depart: Double
    var facteur = 1.0
    private let nomBrut: String
    /// Le repas où il sera noté : un autre que le sien, et il s'y déplace.
    public var vers: String
    /// Ses valeurs notées, pour une unité (elles suivent l'unité choisie), et ce qui est tapé pour les corriger (pour 100 g ou 100 ml).
    private var notees: [ValeurAliment: Double]
    private var corriges: [ValeurAliment: String] = [:]
    private let champDepart: String

    init?(_ aliment: JSONValeur?, repas: String, rang: Int) {
        guard let a = aliment, a.estObjetSimple else { return nil }
        let g0 = MathJS.nombre(a["grams"]), g = g0 > 0 ? g0 : 100
        self.repas = repas
        self.rang = rang
        vers = repas
        nomBrut = a["name"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
        nom = nomBrut.isEmpty ? "Aliment" : nomBrut
        unite = a["unite"] == .texte("ml") ? "ml" : "g"
        depart = g
        (kcal, p, c, f) = (MathJS.nombre(a["kcal"], ou: 0) / g, MathJS.nombre(a["p"], ou: 0) / g, MathJS.nombre(a["c"], ou: 0) / g, MathJS.nombre(a["f"], ou: 0) / g)
        champ = JSONValeur.chaineJS(MathJS.arrondi(g))
        champDepart = champ
        notees = [.kcal: kcal, .proteines: p, .glucides: c, .lipides: f]
    }

    /// Change l'unité (`choisirUnitePoids`).
    public mutating func choisirUnite(_ nouvelle: String) {
        guard nouvelle == "g" || nouvelle == "ml", nouvelle != unite else { return }
        let d = Repas.densiteLiquide(nomBrut), k = nouvelle == "ml" ? d : 1 / d
        (kcal, p, c, f) = (kcal * k, p * k, c * k, f * k)
        notees = notees.mapValues { $0 * k }
        facteur *= k
        unite = nouvelle
        // Les valeurs montrées sont pour 100 de la nouvelle unité.
        corriges = [:]
    }

    private func valeur(_ v: ValeurAliment) -> Double {
        switch v {
        case .kcal: return kcal
        case .proteines: return p
        case .glucides: return c
        case .lipides: return f
        }
    }

    /// Une valeur au moins n'est plus celle qui est notée.
    private var corrigee: Bool { ValeurAliment.allCases.contains { valeur($0) != notees[$0] } }

    /// Quelque chose est à enregistrer, en plus du repas : la quantité, l'unité ou une valeur.
    var modifiee: Bool { champ != champDepart || facteur != 1 || corrigee }

    private static func texte(_ v: ValeurAliment, _ x: Double) -> String { SaisieRapide.texte(v == .kcal ? MathJS.arrondi(x * 100) : MathJS.arrondi(x * 1000) / 10) }

    /// Une valeur pour 100 g (ou 100 ml) : ce qui est tapé (vide, le temps d'écrire l'autre), sinon ce qui est noté.
    public func pour100(_ v: ValeurAliment) -> String { corriges[v] ?? Self.texte(v, valeur(v)) }

    /// Ce qui est noté pour 100 g : montré en gris dans un champ vidé, et gardé s'il le reste.
    public func notee(_ v: ValeurAliment) -> String { Self.texte(v, notees[v] ?? 0) }

    /// Corrige une valeur pour 100 g (ou 100 ml), d'après l'étiquette ; laissée vide, elle garde ce qui était noté.
    public mutating func corriger(_ v: ValeurAliment, _ texte: String) {
        corriges[v] = texte
        let x = Repas.rogner(texte).isEmpty ? notees[v] ?? 0 : MathJS.max(0, Repas.nombreSaisi(texte)) / 100
        switch v {
        case .kcal: kcal = x
        case .proteines: p = x
        case .glucides: c = x
        case .lipides: f = x
        }
    }

    /// Ce qui ne va pas dans les valeurs tapées ; `nil` quand elles sont possibles.
    public var erreurValeurs: String? {
        guard corrigee else { return nil }
        if kcal * 100 > 950 { return "Au plus 900 kcal pour 100 \(unite) : vérifie l'étiquette." }
        if (p + c + f) * 100 > 105 { return "Protéines, glucides et lipides font plus de 100 g pour 100 \(unite) : vérifie l'étiquette." }
        return nil
    }

    /// La quantité tapée (`poidsSaisi`) : au plus 5 000 ; `nil` si ce n'est pas une quantité.
    public var quantite: Double? {
        let n = Repas.nombreSaisi(champ)
        return n > 0 ? MathJS.min(n, 5000) : nil
    }

    /// Ce que vaudra l'aliment à cette quantité : calories, protéines, glucides, lipides, arrondis ; `nil` sans quantité.
    public var apercu: (kcal: Double, p: Double, c: Double, f: Double)? {
        quantite.map { g in (MathJS.arrondi(kcal * g), MathJS.arrondi(p * g), MathJS.arrondi(c * g), MathJS.arrondi(f * g)) }
    }
}

/// Les quatre valeurs d'un aliment qu'on peut corriger.
public enum ValeurAliment: String, Sendable, CaseIterable, Identifiable {
    case kcal, proteines, glucides, lipides

    public var id: String { rawValue }
    public var nom: String {
        switch self {
        case .kcal: return "Calories"
        case .proteines: return "Protéines"
        case .glucides: return "Glucides"
        case .lipides: return "Lipides"
        }
    }
    public var unite: String { self == .kcal ? "kcal" : "g" }
}

extension Depot {
    /// Passe un aliment d'un repas à un autre du même jour (à la fin de celui-ci). L'eau du jour ne change pas.
    public func deplacerAliment(jour: String, repas: String, rang: Int, vers: String) {
        guard vers != repas, Repas.ordre.contains(vers), (coffre.journees[jour]?["meals"]?[repas]?.liste ?? []).indices.contains(rang) else { return }
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            guard l.indices.contains(rang) else { return }
            let a = l.remove(at: rang)
            m[repas] = .liste(l)
            m[vers] = .liste((m[vers]?.liste ?? []) + [a])
            j["meals"] = .objet(m)
        }
    }

    /// La fiche de la quantité d'un aliment noté, prête à être modifiée.
    public func edition(jour: String, repas: String, rang: Int) -> EditionQuantite? {
        let liste = coffre.journees[jour]?["meals"]?[repas]?.liste ?? []
        return liste.indices.contains(rang) ? EditionQuantite(liste[rang], repas: repas, rang: rang) : nil
    }

    /// Enregistre la quantité (et l'unité) modifiées d'un aliment (`validerPoidsAliment`) : calories et macros
    /// suivent, fibres, sucres, sel, gras saturés et poids cuit aussi, dans la même proportion ; en ml, une boisson
    /// sans alcool compte dans l'eau bue, en g elle n'y compte plus. Rend l'aliment tel qu'il était (pour annuler),
    /// ou `nil` si rien n'a été changé.
    @discardableResult
    public func changerQuantite(_ e: EditionQuantite, jour: String) -> JSONValeur? {
        guard let g = e.quantite else { return nil }
        var avant: JSONValeur?
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[e.repas]?.liste ?? []
            guard l.indices.contains(e.rang), var a = l[e.rang].objet else { return }
            avant = l[e.rang]
            let eauAvant = Repas.eauDeLaBoisson(l[e.rang])
            a["grams"] = .nombre(g)
            a["kcal"] = .nombre(e.kcal * g)
            a["p"] = .nombre(e.p * g)
            a["c"] = .nombre(e.c * g)
            a["f"] = .nombre(e.f * g)
            let proportion = g * e.facteur / e.depart
            for cle in ["fib", "suc", "sel", "ags"] {
                if let v = a[cle], !v.estNul, v != .texte("") { a[cle] = .nombre(MathJS.arrondi(v.nombreJS * proportion * 100) / 100) }
            }
            if let cuit = a["cuit"], cuit.estVraiJS { a["cuit"] = .nombre(MathJS.arrondi(cuit.nombreJS * proportion)) }
            a["unite"] = .texte(e.unite)
            let nom = a["name"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
            if e.unite == "ml" && !Repas.estAlcool(nom) { a["eauMl"] = .nombre(MathJS.arrondi(g)) } else { a["eauMl"] = nil }
            l[e.rang] = .objet(a)
            m[e.repas] = .liste(l)
            j["meals"] = .objet(m)
            let ecart = Repas.eauDeLaBoisson(l[e.rang]) - eauAvant
            if ecart != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) + ecart)) }
        }
        return avant
    }

    /// Remet un aliment tel qu'il était avant la modification de sa quantité (l'eau du jour avec).
    public func retablirAliment(_ avant: JSONValeur, jour: String, repas: String, rang: Int) {
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            guard l.indices.contains(rang) else { return }
            let ecart = Repas.eauDeLaBoisson(avant) - Repas.eauDeLaBoisson(l[rang])
            l[rang] = avant
            m[repas] = .liste(l)
            j["meals"] = .objet(m)
            if ecart != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) + ecart)) }
        }
    }

    /// Duplique un aliment, juste après lui (`dupliquerAliment`) ; une boisson dupliquée compte aussi dans l'eau bue.
    public func dupliquerAliment(jour: String, repas: String, rang: Int) {
        guard let liste = coffre.journees[jour]?["meals"]?[repas]?.liste, liste.indices.contains(rang) else { return }
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            guard l.indices.contains(rang) else { return }
            let copie = l[rang]
            l.insert(copie, at: rang + 1)
            m[repas] = .liste(l)
            j["meals"] = .objet(m)
            let eau = Repas.eauDeLaBoisson(copie)
            if eau != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) + eau)) }
        }
    }

    /// Note un aliment dans un repas (`addItemToMeal`). Une boisson comptée en eau s'ajoute à l'eau bue du jour.
    public func ajouterAliment(_ aliment: JSONValeur, jour: String, repas: String) {
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            m[repas] = .liste((m[repas]?.liste ?? []) + [aliment])
            j["meals"] = .objet(m)
            let eau = Repas.eauDeLaBoisson(aliment)
            if eau != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0)) + eau)) }
        }
    }

    /// Retire un aliment d'un repas (`supprimerAliment`) et le rend — avec son rang, il permet d'annuler. L'eau qu'il
    /// comptait est retirée de l'eau du jour.
    @discardableResult
    public func retirerAliment(jour: String, repas: String, rang: Int) -> JSONValeur? {
        var retire: JSONValeur?
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            guard l.indices.contains(rang) else { return }
            retire = l.remove(at: rang)
            m[repas] = .liste(l)
            j["meals"] = .objet(m)
            let eau = Repas.eauDeLaBoisson(retire)
            if eau != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) - eau)) }
        }
        return retire
    }

    /// Recopie les aliments d'un repas déjà pris à la fin d'un repas (`reprendreRepas`) ; l'eau de leurs boissons
    /// s'ajoute à l'eau du jour. Rend cette eau : il la faut pour annuler.
    @discardableResult
    public func reprendreRepas(_ aliments: [JSONValeur], jour: String, repas: String) -> Double {
        let eau = aliments.reduce(0) { $0 + Repas.eauDeLaBoisson($1) }
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            m[repas] = .liste((m[repas]?.liste ?? []) + aliments)
            j["meals"] = .objet(m)
            if eau != 0 && !eau.isNaN { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) + eau)) }
        }
        return eau
    }

    /// Annule une reprise : les aliments recopiés sont retirés (les derniers de ce nom et de ces valeurs), leur eau
    /// avec eux.
    public func annulerReprise(_ aliments: [JSONValeur], jour: String, repas: String, eau: Double) {
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            for a in aliments.reversed() {
                if let i = l.lastIndex(of: a) { l.remove(at: i) }
            }
            m[repas] = .liste(l)
            j["meals"] = .objet(m)
            if eau != 0 && !eau.isNaN { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) - eau)) }
        }
    }

    /// Remet à sa place un aliment qu'on vient de retirer (le bouton « Annuler »).
    public func remettreAliment(_ aliment: JSONValeur, jour: String, repas: String, rang: Int) {
        modifierJournee(jour) { j in
            var m = j["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            l.insert(aliment, at: min(max(0, rang), l.count))
            m[repas] = .liste(l)
            j["meals"] = .objet(m)
            let eau = Repas.eauDeLaBoisson(aliment)
            if eau != 0 { j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) + eau)) }
        }
    }
}
