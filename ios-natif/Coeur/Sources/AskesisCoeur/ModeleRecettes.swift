import Foundation
import Observation

/// La feuille « Choisir une recette », sans son dessin : les recettes du compte, puis celles d'Askēsis (catégories,
/// recherche, affinages, tri) et la fiche d'une recette avec son nombre de portions. Mêmes règles que l'appli web
/// (`renderChoixRecette`, `renderBibliothequeRecettes`, `ouvrirFicheRecette`).
@MainActor
@Observable
public final class ModeleRecettes {
    /// Une recette de la liste.
    public struct Ligne: Identifiable, Equatable, Sendable {
        public let id: String
        /// Le nom, suivi de « · partagée » pour une recette que l'administration a rendue accessible à tous.
        public let titre: String
        /// « 412 kcal · P 32 g · G 40 g · L 12 g — par portion ».
        public let meta: String
        /// Ses ingrédients pour une portion : « Riz — 75 g » (`renderChoixRecette`).
        public let ingredients: [String]
        /// C'est une des siennes (pas une recette partagée, ni une recette d'Askēsis) : on peut la modifier.
        public var modifiable = false
    }

    /// Une recette ouverte, avec le nombre de portions choisi : de ½ à 4 ; ou sa part, pesée.
    public struct Fiche: Equatable, Sendable {
        public let recette: JSONValeur
        public let repas: String
        public var nb = 1.0
        /// Sa part se pèse : tant de grammes sur un plat de tant (le plat fini, dont le poids n'est plus celui des ingrédients crus).
        public internal(set) var auPoids = false
        public internal(set) var part = "", plat = ""

        /// Les portions que fait ce qui est choisi ; `nil` : la part ne se lit pas, ou dépasse le plat.
        public var portions: Double? {
            guard auPoids else { return nb }
            let p = Repas.nombreSaisi(part), total = Repas.nombreSaisi(plat)
            return p > 0 && total > 0 && p <= total ? p / total * Recettes.totaux(recette).portions : nil
        }

        public var titre: String { Recettes.nom(recette) }
        public var macros: [(valeur: String, libelle: String)] { Recettes.macrosFiche(recette, nb: portions ?? 0) }
        public var note: String {
            guard auPoids else { return Recettes.notePortions(recette, nb: nb) }
            guard let n = portions else { return Repas.nombreSaisi(part) > Repas.nombreSaisi(plat) && Repas.nombreSaisi(plat) > 0 ? "Ta part pèse plus que le plat entier." : "Pèse ta part, puis le plat fini sans la casserole." }
            let ecrit = JSONValeur.nombreFr(n, decimales: 1)
            return "Ta part : \(JSONValeur.nombreFr(n / Recettes.totaux(recette).portions * 100, decimales: 0)) % du plat, environ \(ecrit) portion\(n >= 2 ? "s" : "")."
        }
        public var nbTexte: String { Recettes.textePortions(nb) }
        public var bouton: String {
            guard auPoids else { return Recettes.texteAjout(nb: nb, repas: repas) }
            return "Ajouter \(portions == nil ? "ma part" : JSONValeur.nombreFr(Repas.nombreSaisi(part), decimales: 0) + "\u{a0}g") \(Recettes.auRepas(repas))".trimmingCharacters(in: .whitespaces)
        }
        public var peutDiminuer: Bool { nb > 0.5 }
        public var peutAugmenter: Bool { nb < 4 }
        public var lignes: [String] { Recettes.lignes(recette) }
        public var etapes: [String] { (recette["etapes"]?.liste ?? []).map(\.chaineJS) }
        public var source: (texte: String, lien: String?) { Recettes.source(recette) }

        public static func == (a: Fiche, b: Fiche) -> Bool {
            a.recette == b.recette && a.repas == b.repas && a.nb == b.nb && a.auPoids == b.auPoids && a.part == b.part && a.plat == b.plat
        }
    }

    public let jour: String
    public let repas: String
    private let application: Application

    public private(set) var categorie: String
    public private(set) var affinages = BibliothequeRecettes.Affinages()
    public private(set) var tri = BibliothequeRecettes.Tri.nom
    public private(set) var recherche = ""
    /// Les recettes du compte, puis celles qui sont partagées.
    public private(set) var siennes: [Ligne] = []
    public private(set) var askesis: [Ligne] = []
    public private(set) var compte = ""
    public private(set) var vide: String?
    /// Les calories qui restent aujourd'hui, pour « Mon reste ».
    public private(set) var reste = 0.0
    public private(set) var fiche: Fiche?
    /// La recette dont on déplie les ingrédients.
    public var deroulee: String?

    public init(application: Application, jour: String, repas: String) {
        self.application = application
        self.jour = jour
        self.repas = repas
        categorie = BibliothequeRecettes.categorie(duRepas: repas)
        if let memo = Self.lireFiltres(application) {
            affinages = memo.affinages
            tri = memo.tri
        }
        rafraichir()
    }

    // MARK: Ce qui est affiché

    public struct Categorie: Identifiable, Equatable, Sendable {
        public let id: String
        public let nom: String
        public let choisie: Bool
        public var cle: String { id }
    }

    public struct Affinage: Identifiable, Equatable, Sendable {
        public let id: String
        public let libelle: String
        public let actif: Bool
        public let grise: Bool
        public var cle: String { id }
    }

    /// Les catégories, la « Toutes » comprise ; pendant une recherche, aucune n'est enfoncée.
    public var categories: [Categorie] {
        let enRecherche = !Calculs.normaliserRecherche(.texte(recherche)).isEmpty
        return BibliothequeRecettes.askesis.categoriesPresentes.map { Categorie(id: $0.cle, nom: $0.nom, choisie: !enRecherche && $0.cle == categorie) }
    }

    public var libellesAffinages: [Affinage] {
        BibliothequeRecettes.libellesAffinages(reste: reste).map { e in
            let actif = e.cle == "reste" ? affinages.reste && reste > 0 : e.cle == "proteinees" ? affinages.proteinees : affinages.vege
            return Affinage(id: e.cle, libelle: e.libelle, actif: actif, grise: e.grise)
        }
    }

    /// Les recettes du compte et celles d'Askēsis sont relues (une recette ajoutée ou partagée apparaît tout de suite).
    public func rafraichir() {
        let toutes = application.recettesPerso + application.recettesPartagees
        siennes = toutes.map { r in
            let t = Recettes.totaux(r)
            return Ligne(id: Recettes.id(r), titre: Recettes.nom(r) + (MathJS.vrai(r["partageePar"]) ? " · partagée" : ""), meta: Recettes.resume(t),
                         ingredients: (r["ingredients"]?.liste ?? []).map { "\($0["nom"]?.chaineJS ?? "") — \(JSONValeur.chaineJS(MathJS.arrondi(MathJS.nombre($0["grammes"], ou: 0) / t.portions))) g" },
                         modifiable: !MathJS.vrai(r["partageePar"]))
        }
        if let depot = application.depot {
            let calculs = Calculs(coffre: depot.coffre, aujourdHui: application.aujourdHui())
            let journee = JSONValeur.objet(Coffre.journeeOuverte(depot.coffre.journees[jour]))
            reste = MathJS.arrondi(calculs.cibles(jour: jour).cible - Calculs.totaux(journee).kcal)
        }
        recalculer()
    }

    /// À l'ouverture : relit les recettes partagées.
    public func charger() async {
        await application.chargerRecettesPartagees()
        rafraichir()
    }

    private func recalculer() {
        let q = Calculs.normaliserRecherche(.texte(recherche))
        let liste = BibliothequeRecettes.askesis.liste(categorie: categorie, recherche: recherche, affinages: affinages, reste: reste, tri: tri)
        let avecCategorie = !q.isEmpty || categorie == "toutes"
        askesis = liste.map { r in Ligne(id: Recettes.id(r), titre: Recettes.nom(r), meta: BibliothequeRecettes.resume(r, avecCategorie: avecCategorie), ingredients: []) }
        compte = BibliothequeRecettes.compte(liste.count, recherche: !q.isEmpty)
        let resteActif = affinages.reste && reste > 0
        vide = liste.isEmpty ? BibliothequeRecettes.aucune(filtres: resteActif || affinages.proteinees || affinages.vege) : nil
    }

    /// Ce qui est tapé dans le champ de recherche : le nom d'abord, puis les ingrédients, dans toutes les catégories.
    public func chercher(_ texte: String) {
        guard texte != recherche else { return }
        recherche = texte
        recalculer()
    }

    public func choisir(categorie cle: String) {
        categorie = cle
        recherche = ""
        recalculer()
    }

    public func basculer(affinage cle: String) {
        switch cle {
        case "proteinees": affinages.proteinees.toggle()
        case "reste": affinages.reste.toggle()
        case "vege": affinages.vege.toggle()
        default: return
        }
        memoriserFiltres()
        recalculer()
    }

    public func choisir(tri nouveau: BibliothequeRecettes.Tri) {
        tri = nouveau
        memoriserFiltres()
        recalculer()
    }

    // Les affinages et le tri sont gardés d'une ouverture à l'autre, sur cet appareil.
    private static func fichierFiltres(_ a: Application) -> URL { a.reglages.dossier.appendingPathComponent("filtres-recettes.json") }

    private static func lireFiltres(_ a: Application) -> (affinages: BibliothequeRecettes.Affinages, tri: BibliothequeRecettes.Tri)? {
        guard let d = try? Data(contentsOf: fichierFiltres(a)), let j = try? JSONValeur(donnees: d), j.estObjetSimple else { return nil }
        return (.init(proteinees: j["proteinees"] == .bool(true), reste: j["reste"] == .bool(true), vege: j["vege"] == .bool(true)),
                BibliothequeRecettes.Tri(rawValue: j["tri"]?.texte ?? "") ?? .nom)
    }

    private func memoriserFiltres() {
        let j: JSONValeur = ["tri": .texte(tri.rawValue), "proteinees": .bool(affinages.proteinees), "reste": .bool(affinages.reste), "vege": .bool(affinages.vege)]
        try? FileManager.default.createDirectory(at: application.reglages.dossier, withIntermediateDirectories: true)
        try? Data(j.json.utf8).write(to: Self.fichierFiltres(application), options: .atomic)
    }

    // MARK: Manger une recette

    /// Ajoute une portion d'une de ses recettes au repas, d'un toucher (`loguerPortionRecettePerso`).
    @discardableResult
    public func ajouterUnePortion(_ id: String) -> Bool {
        application.noterPortion(recette: id, jour: jour, repas: repas)
    }

    /// Le modèle d'édition d'une de ses recettes (`nil` : une nouvelle).
    public func edition(_ id: String? = nil) -> ModeleEditionRecette {
        ModeleEditionRecette(application: application, recette: id.flatMap { application.recette($0) })
    }

    public func ouvrirFiche(_ id: String) {
        guard let r = application.recette(id) else { return }
        fiche = Fiche(recette: r, repas: repas)
    }

    public func fermerFiche() { fiche = nil }

    /// De ½ à 4 portions, par demi-portion (`changerPortionsFiche`).
    public func changerPortions(_ pas: Double) {
        guard var f = fiche else { return }
        f.nb = Recettes.portionsApres(f.nb, pas: pas)
        fiche = f
    }

    /// Peser sa part, ou compter en portions. Le poids du plat est celui de la dernière fois, sinon celui des ingrédients.
    public func mesurerAuPoids(_ oui: Bool) {
        guard var f = fiche, f.auPoids != oui else { return }
        f.auPoids = oui
        if oui && f.plat.isEmpty {
            let g = poidsDesPlats[Recettes.id(f.recette)] ?? MathJS.arrondi(Recettes.totaux(f.recette).totalG)
            f.plat = g > 0 ? JSONValeur.chaineJS(g) : ""
        }
        fiche = f
    }

    public func peser(part texte: String) { fiche?.part = texte }
    public func peser(plat texte: String) { fiche?.plat = texte }

    /// Ajoute ce qui est choisi à la fiche au repas (`ajouterFicheRecette`).
    @discardableResult
    public func ajouterLaFiche() -> Bool {
        guard let f = fiche, let n = f.portions else { return false }
        if f.auPoids { retenirLePlat(Recettes.id(f.recette), Repas.nombreSaisi(f.plat)) }
        return application.noterPortion(recette: Recettes.id(f.recette), jour: jour, repas: repas, nb: n)
    }

    // Le poids d'un plat est gardé sur l'appareil : le même plat se mange souvent plusieurs jours.
    private var fichierPlats: URL { application.reglages.dossier.appendingPathComponent("poids-plats.json") }
    private var poidsDesPlats: [String: Double] {
        ((try? Data(contentsOf: fichierPlats)).flatMap { try? JSONValeur(donnees: $0) }?.objet ?? [:]).compactMapValues { let g = MathJS.nombre($0); return g > 0 ? g : nil }
    }

    private func retenirLePlat(_ id: String, _ grammes: Double) {
        var tous = poidsDesPlats
        tous[id] = grammes
        try? FileManager.default.createDirectory(at: application.reglages.dossier, withIntermediateDirectories: true)
        try? Data(JSONValeur.objet(tous.mapValues { .nombre($0) }).json.utf8).write(to: fichierPlats, options: .atomic)
    }
}

/// Créer ou modifier une de ses recettes : le nom, le nombre de portions, les ingrédients (cherchés comme les aliments
/// du repas), les valeurs par portion qui en résultent (`ouvrirCreationRecettePerso`, `validerRecettePerso`).
@MainActor
@Observable
public final class ModeleEditionRecette {
    /// Un aliment proposé comme ingrédient.
    public struct Suggestion: Identifiable, Equatable, Sendable {
        public let id: Int
        public let nom: String
        /// « 130 kcal/100 g ».
        public let meta: String
        let ingredient: JSONValeur
    }

    private let application: Application
    private var base: [String: JSONValeur]
    /// La recette telle qu'elle était à l'ouverture.
    @ObservationIgnored private var depart: JSONValeur = .nul
    /// Quelque chose a été tapé, ajouté ou retiré depuis l'ouverture.
    public var modifiee: Bool { recette != depart }
    public let existante: Bool
    public var nom: String
    /// Le nombre de portions tel qu'il est tapé.
    public var portions: String
    public private(set) var ingredients: [JSONValeur]
    /// Une clé par ingrédient, qui reste la sienne quand un autre est retiré (la liste ne mélange pas les champs).
    private var cles: [Int]
    private var prochaineCle: Int
    public private(set) var suggestions: [Suggestion] = []
    public private(set) var enCours = false
    @ObservationIgnored private var numeroRecherche = 0

    /// Pour l'Administration : la recette d'un autre compte s'enregistre et se supprime chez lui.
    @ObservationIgnored private var enregistreur: ((JSONValeur) async -> String?)?
    @ObservationIgnored private var suppresseur: (() async -> String?)?

    /// - Parameter recette: la recette à modifier ; `nil` pour une nouvelle.
    public init(application: Application, recette: JSONValeur? = nil, enregistrer: ((JSONValeur) async -> String?)? = nil, supprimer: (() async -> String?)? = nil) {
        self.application = application
        enregistreur = enregistrer
        suppresseur = supprimer
        existante = recette != nil
        let o = recette?.objet ?? ["id": .texte(UUID().uuidString.lowercased()), "nom": "", "portions": 1, "ingredients": []]
        base = o
        nom = o["nom"]?.chaineJS ?? ""
        portions = ModeleEditionRecette.texte(MathJS.nombre(o["portions"], ou: 1))
        let liste = o["ingredients"]?.liste ?? []
        ingredients = liste
        cles = Array(0..<liste.count)
        prochaineCle = liste.count
        depart = self.recette
    }

    private static func texte(_ x: Double) -> String { JSONValeur.chaineJS(x).replacingOccurrences(of: ".", with: ",") }

    public var id: String { base["id"]?.chaineJS ?? "" }
    public var titre: String { existante ? "Modifier la recette" : "Nouvelle recette" }

    /// Le nombre de portions : au moins 1 (`Math.max(1, Number(champ) || 1)`).
    var nbPortions: Double { MathJS.max(1, Repas.nombreSaisi(portions) == 0 ? 1 : Repas.nombreSaisi(portions)) }

    /// La recette telle qu'elle sera enregistrée.
    var recette: JSONValeur {
        var o = base
        o["nom"] = .texte(Repas.rogner(nom))
        o["portions"] = .nombre(nbPortions)
        o["ingredients"] = .liste(ingredients)
        return .objet(o)
    }

    /// Les valeurs par portion, en ligne : « 233 kcal » puis « Protéines 6 g · Glucides 0 g · Lipides 6 g »
    /// (`renderTotalRecettePerso`).
    public var total: (kcal: String, macros: String) {
        let t = Recettes.totaux(recette)
        func g(_ x: Double) -> String { JSONValeur.chaineJS(MathJS.arrondi(x)) }
        return (g(t.parPortionKcal) + " kcal", "Protéines \(g(t.parPortionP)) g · Glucides \(g(t.parPortionC)) g · Lipides \(g(t.parPortionF)) g")
    }

    public struct LigneIngredient: Identifiable, Equatable, Sendable {
        /// Sa clé : elle ne change pas quand un autre ingrédient est retiré.
        public let id: Int
        /// Son rang dans la recette.
        public let rang: Int
        public let nom: String
        /// « 130 kcal/100 g ».
        public let meta: String
        public let grammes: String
    }

    public var lignes: [LigneIngredient] {
        ingredients.enumerated().map { i, ing in
            LigneIngredient(id: cles[i], rang: i, nom: ing["nom"]?.chaineJS ?? "", meta: (ing["kcal100"]?.chaineJS ?? "") + " kcal/100 g", grammes: ing["grammes"].map { ModeleEditionRecette.texte($0.nombreJS) } ?? "")
        }
    }

    /// Le poids d'un ingrédient tapé (`majQuantiteIngredientRecettePerso`) : un nombre, au moins 0.
    public func changerGrammes(_ i: Int, _ texte: String) {
        guard ingredients.indices.contains(i), var o = ingredients[i].objet else { return }
        o["grammes"] = .nombre(MathJS.max(0, Repas.nombreSaisi(texte)))
        ingredients[i] = .objet(o)
    }

    public func retirer(_ i: Int) {
        guard ingredients.indices.contains(i) else { return }
        ingredients.remove(at: i)
        cles.remove(at: i)
    }

    // MARK: Chercher un ingrédient

    /// Cherche un aliment à ajouter (`rechercherIngredientRecettePerso`) : ce qu'on a déjà mangé, puis la base, les
    /// aliments des utilisateurs et USDA — les 15 premiers.
    public func chercher(_ texte: String) async {
        numeroRecherche += 1
        let moi = numeroRecherche
        let q = Repas.rogner(texte)
        guard q.utf16.count >= 2, let moteur = application.recherche else {
            suggestions = []
            enCours = false
            return
        }
        enCours = true
        let r = await moteur.chercher(q)
        guard moi == numeroRecherche else { return }
        enCours = false
        // Le nom affiché est celui du produit (« Produit inconnu » sans nom) ; l'ingrédient garde « Aliment » à défaut.
        var liste: [(affiche: String, ingredient: JSONValeur)] = r.deja.map { e in
            (e.nom.isEmpty ? "Produit inconnu" : e.nom, Self.ingredient(nom: e.nom, grammes: e.grammes, kcal: e.kcal100, p: e.p100, c: e.c100, f: e.f100))
        }
        liste += r.suite.map { p in
            (p.nom.isEmpty ? "Produit inconnu" : p.nom,
             Self.ingredient(nom: p.nom, grammes: 0, kcal: p.kcal100, p: p.nutriments["proteins_100g"] ?? 0, c: p.nutriments["carbohydrates_100g"] ?? 0, f: p.nutriments["fat_100g"] ?? 0))
        }
        suggestions = liste.prefix(15).enumerated().map { i, e in
            Suggestion(id: i, nom: e.affiche, meta: JSONValeur.chaineJS(MathJS.nombre(e.ingredient["kcal100"], ou: 0)) + " kcal/100 g", ingredient: e.ingredient)
        }
    }

    /// Un ingrédient tel que l'appli web le range (`ajouterIngredientRecettePerso`) : 100 g sauf quantité connue, calories
    /// arrondies à l'unité, macros au dixième.
    static func ingredient(nom: String, grammes: Double, kcal: Double, p: Double, c: Double, f: Double) -> JSONValeur {
        func dixieme(_ x: Double) -> Double { let v = MathJS.arrondi(x * 10) / 10; return v.isNaN ? 0 : v }
        return ["nom": .texte(nom.isEmpty ? "Aliment" : nom), "grammes": .nombre(grammes > 0 ? grammes : 100), "kcal100": .nombre(MathJS.arrondi(kcal)),
                "p100": .nombre(dixieme(p)), "c100": .nombre(dixieme(c)), "f100": .nombre(dixieme(f))]
    }

    public func ajouter(_ s: Suggestion) {
        ingredients.append(s.ingredient)
        cles.append(prochaineCle)
        prochaineCle += 1
        suggestions = []
        numeroRecherche += 1
    }

    // MARK: Enregistrer, supprimer

    /// Enregistre la recette (`validerRecettePerso`). Rend `nil` si c'est fait, sinon la phrase à afficher.
    public func enregistrer() async -> String? {
        if Repas.rogner(nom).isEmpty { return "Donne un nom à la recette." }
        if ingredients.isEmpty { return "Ajoute au moins un ingrédient." }
        if let enregistreur { return await enregistreur(recette) }
        return await application.enregistrerRecette(recette)
    }

    /// Supprime la recette (après la confirmation de la personne).
    public func supprimer() async -> String? {
        if let suppresseur { return await suppresseur() }
        return await application.supprimerRecette(id: id)
    }
}
