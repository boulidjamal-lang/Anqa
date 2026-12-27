import XCTest
@testable import AskesisCoeur

/// Ce qui se note en ml et compte dans l'eau bue : les boissons, pas ce qui est cuit à l'eau ou fait avec du lait (`Boissons.swift`).
@MainActor
final class BoissonsTests: XCTestCase {
    private var dossier = FileManager.default.temporaryDirectory

    override func setUp() async throws {
        Regles.natives = true
        dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-boissons-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        Regles.natives = false
        try? FileManager.default.removeItem(at: dossier)
    }

    func testCeQuiSeBoitDApresLeNom() {
        for nom in ["Lait demi-écrémé, UHT", "Le lait demi écrémé", "Candia lait entier", "Lait d'amande", "Jus d'orange", "Pur jus de pomme", "Eau minérale Volvic", "Café au lait", "Grand café crème", "Thé vert", "Jus d'ananas, à base de concentré", "Vin rouge",
                    "Bière sans alcool", "Coca-Cola cherry", "Verre de lait", "Tasse de café", "Bouteille d'eau", "Red Bull", "Monster boisson énergisante", "Yaourt à boire", "Lait fermenté à boire, nature", "Kéfir de lait",
                    "Champagne", "Rhum", "Tisane", "Diabolo (limonade et sirop)", "Cocktail sans alcool", "Smoothie mangue", "Soupe au lait, prête à boire"] {
            XCTAssertEqual(Repas.uniteProbable(nom), "ml", nom)
        }
        for nom in ["Riz au lait", "Brocoli, bouilli/cuit à l'eau, croquant", "Pomme de terre cuite à l'eau", "Lentilles à l'eau", "Camembert au lait cru", "Mozzarella au lait de vache", "Chocolat au lait", "Chocolat lait noisette",
                    "Pain au lait", "Yaourt au lait de brebis", "Yaourt, lait fermenté ou spécialité laitière, nature", "Lait fermenté", "Lait en poudre, entier", "Lait concentré sucré", "Café moulu", "Café liégeois", "Éclair au café",
                    "Glace café", "Coq au vin", "Moules marinières (oignons et vin blanc)", "Baba au rhum", "Vinaigre de cidre", "Confiture de lait", "Pêche au sirop léger", "Ananas au jus", "Cocktail de crevettes", "Skyr", "Beurre doux", ""] {
            XCTAssertEqual(Repas.uniteProbable(nom), "g", nom)
        }
    }

    /// « Pesé cuit ? » n'est proposé que pour ce qui se cuit.
    func testLAidePeseCuit() {
        for nom in ["Riz basmati, cru", "Riz complet", "Pâtes complètes", "Lentilles vertes", "Pois chiches", "Blanc de poulet", "Poulet, filet, sans peau, cru", "Steak haché 5 %", "Filet de saumon", "Pavé de cabillaud", "Crevettes"] {
            XCTAssertNotNil(Repas.aideCruCuit(nom), nom)
        }
        for nom in ["Riz au lait", "Semoule au lait", "Galette de riz", "Pâte à tartiner", "Saumon fumé", "Sandwich poulet crudités", "Salade de pâtes", "Riz basmati cuit", "Poulet rôti", "Nuggets de poulet", "Farine de pois chiches",
                    "Poisson pané", "Yaourt", ""] {
            XCTAssertNil(Repas.aideCruCuit(nom), nom)
        }
    }

    /// Les 3 166 aliments de la table : plus aucun légume cuit à l'eau, fromage ou dessert parmi les boissons.
    func testLaTableEntiere() async throws {
        let noms = try XCTUnwrap(TableReference.ciqual).entrees.map(\.aliment.nom)
        let boissons = noms.filter { Repas.uniteProbable($0) == "ml" }
        for motif in ["à l'eau", "au lait cru", "au vin", "Fromage", "Chocolat", "Pain ", "poudre"] {
            XCTAssertEqual(boissons.filter { $0.contains(motif) && !$0.hasPrefix("Kir") && !$0.hasPrefix("Boisson") }, [], motif)
        }
        XCTAssertTrue((330...355).contains(boissons.count), "\(boissons.count)")
        for debut in ["Eau minérale", "Jus d", "Vin ", "Bière", "Lait demi-écrémé", "Nectar "] {
            XCTAssertEqual(noms.filter { $0.hasPrefix(debut) && Repas.uniteProbable($0) != "ml" }, [], debut)
        }
    }

    /// De vraies fiches d'OpenFoodFacts (décembre 2026) : l'étiquette d'abord. « milk » est dans les catégories d'un skyr et d'un beurre.
    func testLUniteDUnProduitScanne() {
        func unite(_ p: [String: JSONValeur]) -> String { RechercheAliments.uniteOFF(.objet(p)) }
        let skyr: [String: JSONValeur] = ["categories_tags": ["en:dairies", "en:fermented-foods", "en:fermented-milk-products", "en:cheeses", "en:yogurts", "en:skyrs"], "product_quantity_unit": "g", "quantity": "140 g",
                                          "serving_size": "1 portion (140 g)"]
        XCTAssertEqual(unite(skyr), "g")
        XCTAssertEqual(unite(["categories_tags": ["en:dairies", "en:fats", "en:milkfat", "en:butters"], "quantity": "250 g"]), "g", "beurre")
        XCTAssertEqual(unite(["categories_tags": ["en:snacks", "fr:gateaux"]]), "g", "« eau » dans « gateaux »")
        XCTAssertEqual(unite(["categories_tags": ["en:beverages", "en:waters"], "quantity": "1,5 L"]), "ml")
        XCTAssertEqual(unite(["categories_tags": ["en:beverages", "en:sodas"]]), "ml", "rien d'écrit : la catégorie")
        XCTAssertEqual(unite(["categories_tags": ["en:dairies", "en:milks"], "product_quantity_unit": "g", "quantity": "1000 g", "serving_size": "200 ml (1 verre)"]), "ml", "un lait vendu au poids")
        XCTAssertEqual(unite(["categories_tags": ["en:dairies", "en:milks"], "product_quantity_unit": "g", "quantity": "300g", "serving_size": "25 g"]), "g", "un lait en poudre")
        XCTAssertEqual(unite(["categories_tags": ["en:soups"], "product_quantity_unit": "ml", "quantity": "1 L"]), "ml")
        XCTAssertEqual(unite(["quantity": "4 x 100 g", "serving_size": "100 g"]), "g")
        XCTAssertEqual(unite(["quantity": "6 x 33 cl"]), "ml")
        XCTAssertEqual(RechercheAliments.uniteOFF(nil), "g")
    }

    /// Un riz au lait trouvé par la recherche se règle en grammes, et ne compte pas dans l'eau bue ; un lait, si.
    func testLEauBueNeCompteQueLesBoissons() async throws {
        let a = try await Demonstration.application(dossier: dossier)
        let m = ModeleAjout(application: a, jour: Demonstration.aujourdHui, repas: "dinner")
        m.rechercheAutomatique = false
        func eau() -> Double { MathJS.nombre(a.depot?.coffre.journees[Demonstration.aujourdHui]?["eauMl"], ou: 0) }
        let depart = eau()
        m.chercher("riz")
        await m.chercherEnLigne()
        let riz = try XCTUnwrap(m.portion(try XCTUnwrap(m.groupes.flatMap(\.lignes).first { $0.nom == "Riz au lait" }?.id)))
        XCTAssertEqual(riz.unite, "g")
        XCTAssertEqual(riz.choix, [50, 100, 150, 200])
        XCTAssertEqual(riz.kcal, "118")
        XCTAssertNil(riz.noteCuit?.texte)
        m.ajouter(riz)
        XCTAssertEqual(eau(), depart)
        let skyr = ProduitScanne(nom: "Skyr", code: "3033490004743", marque: "", kcal100: 57, p100: 10, c100: 4, f100: 0, unite: "g", sansDonnees: false, source: "OpenFoodFacts", dansNotreBase: false)
        _ = m.ajouter(skyr, quantite: "140")
        XCTAssertEqual(eau(), depart)
        let lait = ProduitScanne(nom: "Lait demi-écrémé", code: "", marque: "", kcal100: 47, p100: 3.3, c100: 4.8, f100: 1.5, unite: "ml", sansDonnees: false, source: "OpenFoodFacts", dansNotreBase: false)
        _ = m.ajouter(lait, quantite: "200")
        XCTAssertEqual(eau(), depart + 200)
    }
}
