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

    private static func rogner(_ t: String) -> String {
        String(String.UnicodeScalarView(t.unicodeScalars.drop(while: JSONValeur.estBlancJS).reversed().drop(while: JSONValeur.estBlancJS).reversed()))
    }

    /// Ce qu'on tape pour noter un aliment à la main : le nom, la quantité, les valeurs pour 100 g, et — s'ils sont
    /// connus — fibres, sucres, sel et gras saturés pour 100 g.
    public struct Saisie: Equatable, Sendable {
        public var nom = ""
        public var quantite = ""
        /// « g » ou « ml ».
        public var unite = "g"
        public var kcal100 = "", proteines100 = "", glucides100 = "", lipides100 = ""
        public var fibres100 = "", sucres100 = "", sel100 = "", grasSatures100 = ""
        public init() {}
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
        if ml && !estAlcool(nom) { a["eauMl"] = .nombre(MathJS.arrondi(g)) }
        return .objet(a)
    }

    /// L'eau que compte une boisson notée (`eauDeLaBoisson`).
    public static func eauDeLaBoisson(_ aliment: JSONValeur?) -> Double { MathJS.nombre(aliment?["eauMl"], ou: 0) }
}

extension Depot {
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
