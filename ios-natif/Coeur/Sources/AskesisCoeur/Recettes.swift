import Foundation

/// Les recettes : des plats de plusieurs ingrédients, ajoutés au repas en une portion (`totauxRecettePerso`,
/// `loguerPortionRecettePerso`, `recalculerItemDepuisIngredients` de l'appli web).
///
/// Une recette est gardée telle quelle, comme le serveur la garde (`recettes_perso.donnees`) : un objet avec `id`,
/// `nom`, `portions` et `ingredients` ({nom, grammes, kcal100, p100, c100, f100}). Les recettes d'Askēsis y ajoutent
/// `categorie`, `lignes`, `etapes`, `source`, `estime`, `repas`.
public enum Recettes {
    /// Les valeurs d'une recette (`totauxRecettePerso`) : la somme des ingrédients, puis répartie sur les portions.
    public struct Totaux: Equatable, Sendable {
        public var totalG: Double, totalKcal: Double, totalP: Double, totalC: Double, totalF: Double
        public var portions: Double
        public var parPortionKcal: Double, parPortionP: Double, parPortionC: Double, parPortionF: Double
        public var grammesParPortion: Double
    }

    private static func somme(_ ingredients: [JSONValeur], _ pour100: String?) -> Double {
        ingredients.reduce(0) { s, i in
            let g = MathJS.nombre(i["grammes"], ou: 0)
            guard let cle = pour100 else { return s + g }
            return s + g / 100 * MathJS.nombre(i[cle], ou: 0)
        }
    }

    public static func totaux(_ r: JSONValeur?) -> Totaux {
        let ingredients = r?["ingredients"]?.liste ?? []
        let totalG = somme(ingredients, nil), totalKcal = somme(ingredients, "kcal100"), totalP = somme(ingredients, "p100")
        let totalC = somme(ingredients, "c100"), totalF = somme(ingredients, "f100")
        let portions = MathJS.max(1, MathJS.nombre(r?["portions"], ou: 1))
        return Totaux(totalG: totalG, totalKcal: totalKcal, totalP: totalP, totalC: totalC, totalF: totalF, portions: portions,
                      parPortionKcal: totalKcal / portions, parPortionP: totalP / portions, parPortionC: totalC / portions, parPortionF: totalF / portions,
                      grammesParPortion: totalG / portions)
    }

    /// Le poids et les valeurs d'un aliment venu d'une recette sont la somme de ses ingrédients
    /// (`recalculerItemDepuisIngredients`) : c'est eux qu'on ajuste, jamais le total.
    public static func recalculer(_ item: JSONValeur) -> JSONValeur {
        guard var a = item.objet else { return item }
        let ingredients = a["ingredients"]?.liste ?? []
        a["grams"] = .nombre(somme(ingredients, nil))
        for (cle, pour100) in [("kcal", "kcal100"), ("p", "p100"), ("c", "c100"), ("f", "f100")] { a[cle] = .nombre(somme(ingredients, pour100)) }
        return .objet(a)
    }

    /// L'aliment qu'on note en mangeant `nb` portions de la recette (`loguerPortionRecettePerso`). Les ingrédients sont
    /// copiés tels qu'ils sont à cet instant : modifier ou supprimer la recette plus tard ne change pas ce qui a déjà été
    /// mangé.
    public static func portion(_ r: JSONValeur, nb: Double? = nil) -> JSONValeur {
        let t = totaux(r)
        // Le nombre de portions mangées (½, 1, 1,5…) : 1 par défaut.
        let n = (nb ?? .nan) > 0 ? nb! : 1
        var item: [String: JSONValeur] = ["name": r["nom"] ?? .nul, "unite": "g"]
        if let ingredients = r["ingredients"]?.liste, !ingredients.isEmpty {
            item["ingredients"] = .liste(ingredients.map { ing in
                [
                    "nom": ing["nom"] ?? .nul,
                    "grammes": .nombre(MathJS.arrondi(MathJS.nombre(ing["grammes"], ou: 0) / t.portions * n)),
                    "kcal100": .nombre(MathJS.nombre(ing["kcal100"], ou: 0)), "p100": .nombre(MathJS.nombre(ing["p100"], ou: 0)),
                    "c100": .nombre(MathJS.nombre(ing["c100"], ou: 0)), "f100": .nombre(MathJS.nombre(ing["f100"], ou: 0)),
                ]
            })
            return recalculer(.objet(item))
        }
        item["grams"] = .nombre(MathJS.arrondi((t.grammesParPortion != 0 && !t.grammesParPortion.isNaN ? t.grammesParPortion : 100) * n))
        item["kcal"] = .nombre(t.parPortionKcal * n)
        item["p"] = .nombre(t.parPortionP * n)
        item["c"] = .nombre(t.parPortionC * n)
        item["f"] = .nombre(t.parPortionF * n)
        return .objet(item)
    }

    /// Un ingrédient d'un aliment déjà noté change de poids (`modifierPoidsIngredientAliment`) : le poids total et les
    /// valeurs suivent. Rend l'aliment changé, ou `nil` s'il n'a pas cet ingrédient.
    public static func avecPoids(_ item: JSONValeur, ingredient j: Int, _ valeur: Double) -> JSONValeur? {
        guard var a = item.objet, var ingredients = a["ingredients"]?.liste, ingredients.indices.contains(j), var ing = ingredients[j].objet else { return nil }
        ing["grammes"] = .nombre(MathJS.max(0, valeur.isNaN ? 0 : valeur))
        ingredients[j] = .objet(ing)
        a["ingredients"] = .liste(ingredients)
        return recalculer(.objet(a))
    }

    // MARK: Ce qu'on affiche d'une recette

    public static func nom(_ r: JSONValeur) -> String { r["nom"]?.chaineJS ?? "" }
    public static func id(_ r: JSONValeur) -> String { r["id"]?.chaineJS ?? "" }

    /// « 3 portions », « 1 portion » (`fiche-recette-portions-note`) pour `nb` portions mangées.
    public static func notePortions(_ r: JSONValeur, nb: Double) -> String {
        let t = totaux(r)
        let n = JSONValeur.chaineJS(t.portions)
        let pour = MathJS.vrai(r["estime"]) ? "Environ \(n) portions (estimé d'après la recette)" : "Pour \(n) portion\(t.portions > 1 ? "s" : "")"
        return "\(pour) : valeurs pour \(nb == 1 ? "une portion" : textePortions(nb))."
    }

    /// De ½ à 4 portions (`texteNbPortions`).
    public static func textePortions(_ nb: Double) -> String {
        if nb == 0.5 { return "½\u{a0}portion" }
        if nb == 1 { return "1\u{a0}portion" }
        return JSONValeur.chaineJS(nb).replacingOccurrences(of: ".", with: ",") + "\u{a0}portion" + (nb >= 2 ? "s" : "")
    }

    /// Le nombre de portions de la fiche, par demi-portion, de ½ à 4 (`changerPortionsFiche`).
    public static func portionsApres(_ nb: Double, pas: Double) -> Double {
        MathJS.min(4, MathJS.max(0.5, MathJS.arrondi((nb + pas) * 2) / 2))
    }

    /// Le bouton de la fiche : « Ajouter une portion au déjeuner » (`majFicheRecette`).
    public static func texteAjout(nb: Double, repas: String) -> String {
        "Ajouter \(nb == 1 ? "une portion" : textePortions(nb)) \(auRepas(repas))".trimmingCharacters(in: .whitespaces)
    }

    static func auRepas(_ repas: String) -> String {
        ["breakfast": "au petit-déjeuner", "lunch": "au déjeuner", "snack": "à la collation", "dinner": "au dîner"][repas] ?? ""
    }

    /// Les lignes d'ingrédients de la fiche : celles de la recette écrite, sinon « 150 g riz » (`ouvrirFicheRecette`).
    public static func lignes(_ r: JSONValeur) -> [String] {
        if let l = r["lignes"]?.liste, !l.isEmpty { return l.map { $0.chaineJS } }
        return (r["ingredients"]?.liste ?? []).map { "\(Carnet.milliersFr(MathJS.arrondi(MathJS.nombre($0["grammes"])))) g \(($0["nom"]?.chaineJS ?? "").lowercased())" }
    }

    /// Les quatre valeurs de la fiche pour `nb` portions : « 412 », kcal — « 32 g », Protéines… (`majFicheRecette`).
    public static func macrosFiche(_ r: JSONValeur, nb: Double) -> [(valeur: String, libelle: String)] {
        let t = totaux(r)
        func fr(_ x: Double) -> String { Carnet.milliersFr(MathJS.arrondi(x)) }
        return [(fr(t.parPortionKcal * nb), "kcal"), (fr(t.parPortionP * nb) + " g", "Protéines"), (fr(t.parPortionC * nb) + " g", "Glucides"), (fr(t.parPortionF * nb) + " g", "Lipides")]
    }

    /// D'où vient la recette, dit en bas de la fiche, et la page d'origine (`ouvrirFicheRecette`) : Wikilivres (« wl- »),
    /// Wikibooks en anglais (« en- »), ou écrite pour Askēsis (« ak- »). Les valeurs viennent de la table CIQUAL.
    public static func source(_ r: JSONValeur) -> (texte: String, lien: String?) {
        let ciqual = "Valeurs nutritionnelles calculées avec la table CIQUAL 2020 (Anses)."
        let id = r["id"]?.chaineJS ?? ""
        guard MathJS.vrai(r["source"]) else { return ((id.hasPrefix("ak-") ? "Recette Askēsis. " : "") + ciqual, nil) }
        let nom = r["source"]?.chaineJS ?? ""
        let anglais = id.hasPrefix("en-")
        let page = (anglais ? "https://en.wikibooks.org/wiki/Cookbook:" : "https://fr.wikibooks.org/wiki/Livre_de_cuisine/") + Adresse.coderComposant(nom.replacingOccurrences(of: " ", with: "_"))
        let licence = "licence CC BY-SA 4.0"
        let debut = anglais ? "Recette « \(nom) » des contributeurs du Cookbook de Wikibooks (en anglais), \(licence), traduite et adaptée. "
                            : "Recette « \(nom) » des contributeurs du Livre de cuisine de Wikilivres, \(licence), texte adapté. "
        return (debut + ciqual, page)
    }

    // MARK: Les recettes d'Askēsis

    /// Les recettes livrées avec l'app (CIQUAL 2020 pour les valeurs, Wikilivres et Wikibooks pour une partie des
    /// textes) : lues une fois, au premier besoin.
    public static let askesis: [JSONValeur] = {
        guard let url = Bundle.module.url(forResource: "recettes-askesis", withExtension: "json"),
              let donnees = try? Data(contentsOf: url), let liste = (try? JSONValeur(donnees: donnees))?.liste else { return [] }
        return liste
    }()
}

extension Depot {
    /// Change le poids d'un ingrédient d'un aliment venu d'une recette (`modifierPoidsIngredientAliment`) : le poids total
    /// et les valeurs de l'aliment suivent. Rend `false` si l'aliment ou l'ingrédient n'existe pas.
    @discardableResult
    public func changerIngredient(jour: String, repas: String, rang: Int, ingredient j: Int, grammes: Double) -> Bool {
        var fait = false
        modifierJournee(jour) { jr in
            var m = jr["meals"]?.objet ?? [:]
            var l = m[repas]?.liste ?? []
            guard l.indices.contains(rang), let nouveau = Recettes.avecPoids(l[rang], ingredient: j, grammes) else { return }
            l[rang] = nouveau
            m[repas] = .liste(l)
            jr["meals"] = .objet(m)
            fait = true
        }
        return fait
    }
}
