import XCTest
@testable import AskesisCoeur

/// La liaison entre la réponse de l'IA et les valeurs comptées (`LiaisonIA.swift`) et la table CIQUAL
/// (`ReferenceAliments.swift`), mises au point sur les réponses de Gemma à 295 repas aux valeurs connues.
final class LiaisonIATests: XCTestCase {
    /// `top` : les trois entrées les plus proches (code, score, même aliment ou non) ; `pris` : celle qui est prise d'office ;
    /// `ia` : ce que Gemma a dit de ce nom pour 100 g (calories, protéines, glucides, lipides ; zéro : rien) ; `propose` : les trois
    /// proposées d'après ses calories ; `compte` : celle que l'app compte ; `corrige` : celle qui remplace des valeurs impossibles.
    struct Vecteur: Decodable {
        let nom: String, top: [[Double]], pris: Int?, ia: [Double], propose: [Int], compte: Int?, corrige: Int?
        var dites: ValeursIA { ValeursIA(kcal100: ia[0], p100: ia[1], c100: ia[2], f100: ia[3]) }
    }

    /// Le moteur Swift trouve exactement les mêmes aliments, avec les mêmes scores, que le prototype du banc d'essai,
    /// sur plus de mille noms (ceux que Gemma a appris ou donnés, et des aliments courants).
    func testMemesResultatsQueLePrototype() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "reference-ciqual", withExtension: "json", subdirectory: "Vecteurs"))
        let vecteurs = try JSONDecoder().decode([Vecteur].self, from: Data(contentsOf: url))
        let table = try XCTUnwrap(TableReference.ciqual)
        XCTAssertGreaterThan(vecteurs.count, 1000)
        for v in vecteurs {
            let cinq = table.chercher(v.nom, nombre: 5), r = cinq.prefix(3)
            XCTAssertEqual(r.map(\.aliment.code), v.top.map { Int($0[0]) }, v.nom)
            XCTAssertEqual(r.map(\.meme), v.top.map { $0[2] == 1 }, v.nom)
            for (a, b) in zip(r.map(\.score), v.top.map { $0[1] }) { XCTAssertEqual(a, b, accuracy: 1e-5, v.nom) }
            XCTAssertEqual(table.prendre(v.nom)?.aliment.code, v.pris, v.nom)
            XCTAssertEqual(table.proposer(v.nom, kcal: v.ia[0]).map(\.aliment.code), v.propose, v.nom)
            XCTAssertEqual(table.compter(v.nom, v.dites)?.aliment.code, v.compte, v.nom)
            XCTAssertEqual(table.corriger(v.nom, v.dites)?.aliment.code, v.corrige, v.nom)
        }
    }

    private func premier(_ nom: String) -> String? { TableReference.ciqual?.chercher(nom, nombre: 1).first?.aliment.nom }

    func testLaTableEstLue() throws {
        let table = try XCTUnwrap(TableReference.ciqual)
        XCTAssertEqual(table.entrees.count, 3166)
        // Une macro que la table ne donne pas est déduite, pas comptée à zéro : le melon n'est pas à 5 kcal, le pecorino a des protéines.
        let melon = try XCTUnwrap(table.entrees.first { $0.aliment.nom == "Melon, pulpe, cru, prélevé à la Martinique" }?.aliment)
        XCTAssertEqual(melon.kcal, 49.2, accuracy: 0.2)
        XCTAssertEqual(melon.c, 11.1, accuracy: 0.05)
        let pecorino = try XCTUnwrap(table.entrees.first { $0.aliment.nom == "Pecorino" }?.aliment)
        XCTAssertEqual(pecorino.p, 32.3, accuracy: 0.05)
        XCTAssertEqual(pecorino.kcal, 388.4, accuracy: 0.5)
    }

    func testCuissonEtMorceau() {
        // Grillé va avec « rôti/cuit au four » (à sec), jamais avec cru ni bouilli ; une cuisse reste une cuisse.
        XCTAssertEqual(premier("cuisse de poulet grillée"), "Poulet, cuisse, viande, rôti/cuit au four")
        // Frit : pas d'aile rôtie.
        let ailes = TableReference.ciqual?.chercher("aile de poulet frite", nombre: 5).map(\.aliment.nom) ?? []
        XCTAssertFalse(ailes.contains { $0.contains("aile") && $0.contains("rôti") })
        XCTAssertFalse((TableReference.ciqual?.chercher("blanc de poulet cuit", nombre: 5) ?? []).contains { $0.aliment.nom.contains("cru") })
    }

    func testMotPrincipal() {
        XCTAssertEqual(premier("saumon cuit à l'huile"), "Saumon, cuit, sans précision (aliment moyen)")  // pas « Huile de saumon »
        XCTAssertEqual(premier("pomme"), "Pomme, pulpe, crue")                                 // ni pomme de terre, ni pomme sèche
        XCTAssertEqual(premier("pâtes cuites"), "Pâtes sèches standard, cuites, non salées")   // pas « Pâté »
        XCTAssertEqual(premier("steak"), "Boeuf, steak haché, cuit (aliment moyen)")
        XCTAssertEqual(premier("huile d'olive"), "Huile d'olive vierge extra")
        XCTAssertNil(premier(""))
        XCTAssertNil(premier("de la"))
    }

    /// Ce que l'app compte d'office pour un nom : l'entrée de CIQUAL, ou rien (l'estimation de l'IA).
    private func pris(_ nom: String) -> String? { TableReference.ciqual?.prendre(nom)?.aliment.nom }

    func testSeulLeMemeAlimentEstPris() {
        // Le mot qui manque à l'entrée change l'aliment : elle est seulement proposée.
        for nom in ["pain de viande", "riz et haricots rouges", "fromage frais", "salade de bœuf aux pommes", "patate douce cuite à l'huile",
                    "pâtes au pesto", "carottes à la coréenne", "cola sans sucre"] { XCTAssertNil(pris(nom), nom) }
        // Ce que l'entrée a de particulier aussi.
        for nom in ["omelette", "sorbet cassis", "faisselle", "lentilles", "coriandre", "bœuf cuit", "poitrine de porc"] { XCTAssertNil(pris(nom), nom) }
        XCTAssertEqual(pris("vin blanc"), "Vin blanc (sec)")
        XCTAssertEqual(pris("vin blanc mousseux"), "Vin blanc mousseux")
        XCTAssertEqual(pris("boulettes de bœuf"), "Boeuf, boulettes cuites")
        XCTAssertEqual(pris("patate douce"), "Patate douce, crue")
        XCTAssertEqual(pris("patate"), "Pomme de terre, cuite (aliment moyen)")
        XCTAssertEqual(pris("thé vert"), "Thé vert, infusé, non sucré")
        XCTAssertEqual(pris("courgettes"), "Courgette, pulpe et peau, crue")
        XCTAssertEqual(pris("steak haché"), "Boeuf, steak haché, cuit (aliment moyen)")
        XCTAssertEqual(pris("steak haché 5 %"), "Boeuf, steak haché 5% MG, cuit")
        XCTAssertEqual(pris("steak haché 5\u{202F}%"), "Boeuf, steak haché 5% MG, cuit")
        XCTAssertEqual(pris("fromage blanc 0 %"), "Fromage blanc nature, 0% MG")
        XCTAssertEqual(pris("soupe de tomates"), "Soupe à la tomate, préemballée à réchauffer")
    }

    func testLesNomsDeTousLesJours() {
        // La table les range sous un autre mot, ou au singulier.
        for (nom, entree) in ["baguette": "Pain, baguette, courante", "blettes": "Bette ou blette, crue", "mandarine": "Clémentine ou Mandarine, pulpe, crue",
                              "spaghettis": "Pâtes sèches standard, cuites, non salées", "tagliatelles": "Pâtes sèches standard, cuites, non salées",
                              "steaks hachés": "Boeuf, steak haché, cuit (aliment moyen)", "coca": "Cola, sucré", "coca zéro": "Cola, non sucré, avec édulcorants",
                              "bavette": "Boeuf, bavette d'aloyau, grillée/poêlée", "gambas grillées": "Crevette, cuite",
                              "pâte à tartiner": "Pâte à tartiner chocolat et noisette", "nutella": "Pâte à tartiner chocolat et noisette"] {
            XCTAssertEqual(pris(nom), entree, nom)
        }
        // Dit seul, l'ordinaire ; avec un mot de plus, non.
        XCTAssertEqual(pris("riz"), "Riz blanc, cuit, non salé")
        XCTAssertNil(pris("riz frit"))
        XCTAssertEqual(pris("purée maison"), "Pomme de terre, purée (aliment moyen)")
        XCTAssertNotEqual(pris("purée de carottes"), "Pomme de terre, purée (aliment moyen)")
        XCTAssertEqual(pris("noix"), "Noix, séchée, cerneaux")
        XCTAssertNotEqual(pris("noix de coco"), "Noix, séchée, cerneaux")
        XCTAssertEqual(pris("thé"), "Thé infusé, non sucré")
        XCTAssertNil(pris("thé à la menthe"))
        XCTAssertEqual(pris("patates douces"), "Patate douce, crue")
        XCTAssertNotEqual(pris("crème de marrons"), "Châtaigne ou Marron, appertisé")
    }

    func testLesSauces() {
        // Un produit, toujours le même : la table. Une recette, ou « sauce » sans plus : l'IA, qui la voit.
        XCTAssertEqual(pris("sauce soja"), "Sauce soja, préemballée")
        XCTAssertEqual(pris("sauce tartare"), "Sauce tartare, préemballée")
        XCTAssertEqual(pris("pesto"), "Sauce pesto, préemballée")
        for nom in ["sauce", "sauce maison", "sauce à la crème", "sauce curry", "sauce au yaourt", "sauce tomate", "sauce bolognaise"] {
            XCTAssertNil(pris(nom), nom)
            XCTAssertTrue(TableReference.ciqual?.proposer(nom).first?.aliment.nom.hasPrefix("Sauce") ?? false, nom)
        }
        // Plus loin dans le nom, une garniture.
        XCTAssertEqual(premier("poulet sauce curry")?.hasPrefix("Poulet"), true)
    }

    func testLesPropositionsSuiventLesCaloriesVues() throws {
        let table = try XCTUnwrap(TableReference.ciqual)
        func premiere(_ nom: String, _ kcal: Double = 0) -> String? { table.proposer(nom, kcal: kcal).first?.aliment.nom }
        // « Poulet » à 165 kcal n'est pas une escalope panée (339) ; à 330, si.
        XCTAssertEqual(premiere("poulet", 165), "Poulet, cuisse, viande, rôti/cuit au four")
        XCTAssertEqual(premiere("poulet", 330), "Poulet, escalope panée")
        XCTAssertEqual(premiere("crème fraîche", 300), "Crème de lait, 30% MG, épaisse, rayon frais")
        // Sans estimation : l'entrée prise d'office d'abord, et ce qui lui ressemble.
        XCTAssertEqual(table.proposer("thé").map(\.aliment.kcal).max() ?? 99, 5, accuracy: 5)
        XCTAssertEqual(premiere("coca zéro"), "Cola, non sucré, avec édulcorants")
        XCTAssertEqual(table.proposer("Zzzxqw").count, 0)
    }

    func testVuDansUneAssietteCestCuit() {
        // Viande, poisson, œuf, céréale : crus seulement si le nom le dit.
        XCTAssertEqual(pris("riz blanc"), "Riz blanc, cuit, non salé")
        XCTAssertEqual(pris("spaghetti"), "Pâtes sèches standard, cuites, non salées")
        XCTAssertEqual(pris("quinoa"), "Quinoa, bouilli/cuit à l'eau, non salé")
        XCTAssertEqual(pris("saumon"), "Saumon, cuit, sans précision (aliment moyen)")
        XCTAssertEqual(pris("œuf"), "Oeuf, dur")
        XCTAssertNil(pris("poulet"))                                             // rien de moyen dans la table : l'IA
        XCTAssertNil(pris("jambon"))                                             // pas du jambon cru
        XCTAssertEqual(pris("quinoa cru"), "Quinoa, cru")
        XCTAssertEqual(pris("jambon cru"), "Jambon cru")
        XCTAssertEqual(pris("tomate"), "Tomate, crue")
    }

    func testPouletRotiSansPlus() {
        for nom in ["poulet rôti", "Poulet rôti au four", "poulet rôti maison", "poulets rôtis"] { XCTAssertEqual(pris(nom), "Poulet, viande et peau, rôti/cuit au four", nom) }
        for nom in ["poulet rôti sans peau", "poulet rôti aux herbes", "cuisse de poulet rôtie", "poulet grillé", "poulet cuit", "porc rôti"] {
            XCTAssertNotEqual(pris(nom), "Poulet, viande et peau, rôti/cuit au four", nom)
        }
    }

    func testValeursImpossibles() throws {
        let table = try XCTUnwrap(TableReference.ciqual)
        func corrige(_ nom: String, _ k: Double, _ p: Double, _ c: Double, _ f: Double) -> String? {
            table.corriger(nom, ValeursIA(kcal100: k, p100: p, c100: c, f100: f))?.aliment.nom
        }
        // Les valeurs d'une barre de céréales sous le nom d'un poulet ; un jus six fois trop sucré ; un pain à 33 kcal.
        XCTAssertEqual(corrige("poulet rôti", 480, 9, 64.4, 21.5), "Poulet, viande et peau, rôti/cuit au four")
        XCTAssertEqual(corrige("jus de fruit", 278, 0.2, 68.5, 0), "Jus de fruits (aliment moyen)")
        XCTAssertEqual(corrige("pain complet", 33, 3.4, 6.4, 0.5), "Pain de mie, complet")
        // Tout ce qui se peut reste : frit, gras, sec, ou seulement loin de l'entrée la plus proche.
        for (nom, v) in ["poulet rôti": [300, 24, 0, 22], "beurre": [717, 1, 0, 81], "tofu frit": [270, 19, 9, 20], "fromage frais": [350, 6.2, 5.5, 34],
                         "sauce bolognaise": [150, 8, 6, 10], "riz": [350, 7, 78, 0.6], "pâtes": [353, 12, 71, 1.5], "lait de coco": [39, 1.5, 5.5, 2.1],
                         "travers de porc": [100, 24.7, 0, 3.8], "salade": [150, 5, 6, 12], "café": [50, 2, 6, 2], "plat inconnu": [900, 0, 0, 100]] {
            XCTAssertNil(corrige(nom, v[0], v[1], v[2], v[3]), nom)
        }
        XCTAssertNil(corrige("poulet rôti", 0, 0, 0, 0))
        // Un autre aliment, ou le même à une autre concentration (sec, noté comme tel) ?
        XCTAssertTrue(table.dUnAutre("poulet rôti", ValeursIA(kcal100: 480, p100: 9, c100: 64.4, f100: 21.5)))
        XCTAssertFalse(table.dUnAutre("boulgour", ValeursIA(kcal100: 342, p100: 12, c100: 76, f100: 1.3)))
    }

    // MARK: La liaison

    private func aliment(_ nom: String, estime: Double = 100, marge: Double = 25, kcal: Double = 150, p: Double = 5, c: Double = 20, f: Double = 4) -> AlimentDetecte {
        AlimentDetecte(nom: nom, grammes: MathJS.arrondi(estime * (1 + marge / 100)), estime: estime, marge: marge, calcul: "",
                       nbEstimations: 1, fourchette: nil, kcal100: kcal, p100: p, c100: c, f100: f)
    }

    private func repas(_ a: [AlimentDetecte]) -> RepasDetecte {
        var r = RepasDetecte()
        r.aliments = a.enumerated().map { var x = $0.element; x.id = $0.offset; return x }
        return r
    }

    private func entree(_ nom: String, _ kcal: Double, source: String = "Ta base", dansTaBase: Bool = true) -> EntreeIA {
        EntreeIA(nom: nom, kcal100: kcal, p100: 1, c100: 1, f100: 1, source: source, enLigne: true, dansTaBase: dansTaBase)
    }

    func testLePoidsCompteEstLEstimation() {
        var r = repas([aliment("quinoa cuit", estime: 180, marge: 30)])
        r.lier(reference: nil, enLigne: [:])
        XCTAssertTrue(r.poidsEstimes)
        XCTAssertEqual(r.aliments[0].grammes, 180)
        XCTAssertEqual(r.lignes[0].detail, "180 g · ±30 %")
        XCTAssertEqual(r.noteMarge, "Poids estimés par l'IA, à leur marge d'erreur près. Corrige-les si tu les connais.")
    }

    func testUnPoidsRameneAuTotalResteTelQuel() {
        var a = aliment("riz", estime: 150)
        a.ramene = true
        a.grammes = 150
        a.estime = 150
        var r = repas([a])
        r.lier(reference: nil, enLigne: [:])
        XCTAssertEqual(r.aliments[0].grammes, 150)
    }

    func testTaBaseAuMemeNom() {
        var r = repas([aliment("Riz basmati cuit", kcal: 130)])
        r.lier(reference: TableReference.ciqual, enLigne: [0: [entree("riz basmati cuit", 121)]])
        XCTAssertEqual(r.aliments[0].kcal100, 121)
        XCTAssertEqual(r.aliments[0].source, "Ta base")
        XCTAssertFalse(r.aliments[0].nouveau)
    }

    func testTaBaseAuxValeursInvraisemblablesNEstPasPrise() {
        // Même nom, mais 4 fois les calories estimées : l'entrée reste proposée, pas prise.
        var r = repas([aliment("pâtes cuites", kcal: 130)])
        r.lier(reference: TableReference.ciqual, enLigne: [0: [entree("Pâtes cuites", 520)]])
        XCTAssertNotEqual(r.aliments[0].kcal100, 520)
        XCTAssertTrue(r.aliments[0].propositions.contains { $0.kcal100 == 520 })
    }

    func testCIQUALQuandLAlimentYEstSurement() {
        var r = repas([aliment("pâtes cuites", estime: 200, kcal: 150)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        let a = r.aliments[0]
        XCTAssertEqual(a.nom, "pâtes cuites")                                   // le nom de l'IA reste
        XCTAssertEqual(a.kcal100, 126)                                          // les valeurs de CIQUAL
        XCTAssertEqual(a.source, "CIQUAL (Anses)")
        XCTAssertEqual(a.choisi, "Pâtes sèches standard, cuites, non salées")
        XCTAssertTrue(a.nouveau)
        let ligne = r.lignes[0]
        XCTAssertEqual(ligne.source, "CIQUAL (Anses)")
        XCTAssertFalse(ligne.enLigne)
        XCTAssertEqual(ligne.creer, "Créer « pâtes cuites »")
        XCTAssertEqual(ligne.kcal, 252)
    }

    func testLEstimationDeLIAQuandRienNEstSur() {
        var r = repas([aliment("cuisse de poulet grillée sans peau", kcal: 161)])
        r.lier(reference: TableReference.ciqual, enLigne: [0: [entree("Blanc de poulet cuit", 165, source: "Déjà mangé")]])
        let a = r.aliments[0]
        XCTAssertEqual(a.kcal100, 161)                                          // pas le blanc de poulet, pas d'IA qui choisit
        XCTAssertNil(a.source)
        XCTAssertEqual(r.lignes[0].source, "valeurs estimées par l’IA")
        // Les propositions : CIQUAL d'abord, puis la recherche.
        XCTAssertEqual(a.propositions.first?.source, "CIQUAL (Anses)")
        XCTAssertEqual(a.propositions.last?.nom, "Blanc de poulet cuit")
        XCTAssertTrue(a.cherche)
    }

    func testUnFeculentSansCuissonNestPasCru() {
        // « quinoa » : CIQUAL a « Quinoa, cru » (358 kcal) ; vu dans une assiette, il est cuit (149).
        var r = repas([aliment("quinoa", kcal: 120)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(r.aliments[0].kcal100, 149)
        XCTAssertEqual(r.aliments[0].choisi, "Quinoa, bouilli/cuit à l'eau, non salé")
        // Dit cru, il l'est.
        var cru = repas([aliment("quinoa cru", kcal: 350)])
        cru.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(cru.aliments[0].source, "CIQUAL (Anses)")
        XCTAssertEqual(cru.aliments[0].kcal100, 358)
        // Un fruit cru aux calories proches reste pris.
        var pomme = repas([aliment("pomme", kcal: 52)])
        pomme.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(pomme.aliments[0].choisi, "Pomme, pulpe, crue")
        // Des carottes à 100 kcal sont glacées : ni crues (40), ni cuites à l'eau (19).
        var carottes = repas([aliment("carottes", kcal: 100)])
        carottes.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(carottes.aliments[0].kcal100, 100)
        XCTAssertNil(carottes.aliments[0].source)
    }

    func testUneEntreeProcheEstProposeePasPrise() {
        var r = repas([aliment("pain de viande", kcal: 233), aliment("sauce à la crème", kcal: 150)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(r.aliments.map(\.kcal100), [233, 150])
        XCTAssertEqual(r.aliments.map(\.source), [nil, nil])
        XCTAssertEqual(r.aliments[0].propositions.first?.nom, "Pain (aliment moyen)")
    }

    func testTonAlimentAuNomProcheEstProposeEnPremier() {
        let miens = [entree("Blanc de poulet", 121, source: "Déjà mangé"), entree("Poulet rôti", 215), entree("Nuggets de poulet", 260)]
        var r = repas([aliment("Poulet", kcal: 165)])
        r.lier(reference: TableReference.ciqual, enLigne: [0: miens + [entree("Poulet fumé", 160, source: "Aliments partagés")]])
        // Rien au même nom : l'IA compte, et l'écran (trois propositions au plus) montre d'abord le tien, au plus près de ses calories.
        XCTAssertEqual(r.aliments[0].kcal100, 165)
        XCTAssertEqual(r.lignes[0].autres.map(\.nom), ["Poulet rôti", "Poulet, cuisse, viande, rôti/cuit au four", "Poulet, cuisse, viande, bouilli/cuit à l'eau"])
        // Touché, il donne ses valeurs.
        r.proposer(0, r.lignes[0].autres[0].rang)
        XCTAssertEqual(r.aliments[0].kcal100, 215)
        XCTAssertEqual(r.aliments[0].source, "Ta base")
        // Un aliment à toi qui n'a qu'un mot sur trois en commun, ou aux calories invraisemblables, reste derrière.
        var loin = repas([aliment("Poulet", kcal: 165)])
        loin.lier(reference: TableReference.ciqual, enLigne: [0: [entree("Sandwich poulet crudités", 230), entree("Bouillon de poulet", 5)]])
        XCTAssertTrue(loin.lignes[0].autres.allSatisfy { $0.nom.hasPrefix("Poulet, ") })
        XCTAssertTrue(loin.aliments[0].propositions.contains { $0.nom == "Sandwich poulet crudités" })
    }

    func testUnOubliAjouteParSonNomSuitLaMemeRegle() {
        func ajoute(_ nom: String, _ trouvees: [EntreeIA], reference: TableReference? = .ciqual) -> (AlimentDetecte?, String) {
            var r = repas([])
            let id = r.ajouterAttente(nom: nom)!
            let message = r.finirAjout(id, propositions: trouvees, reference: reference)
            return (r.aliments.first, message)
        }
        let blanc = entree("Fromage blanc 0 %", 47)
        // Ton aliment au même nom d'abord ; sinon la table si c'est le même, avant un des tiens seulement proche.
        XCTAssertEqual(ajoute("Fromage", [blanc, entree("fromage", 360)]).0?.kcal100, 360)
        let fromage = ajoute("Fromage", [blanc]).0
        XCTAssertEqual(fromage?.nom, "Fromage")
        XCTAssertEqual(fromage?.kcal100, 338)
        XCTAssertEqual(fromage?.source, "CIQUAL (Anses)")
        XCTAssertEqual(fromage?.nouveau, false)
        XCTAssertEqual(fromage?.cherche, true)
        // Un des tiens créé avec les valeurs d'un autre aliment ne revient pas ; noté sec, il est bien le tien.
        let faux = EntreeIA(nom: "Poulet rôti", kcal100: 480, p100: 9, c100: 64.4, f100: 21.5, source: "Ta base", enLigne: true, dansTaBase: true)
        XCTAssertEqual(ajoute("poulet rôti", [faux]).0?.kcal100, 213)
        let sec = EntreeIA(nom: "Boulgour", kcal100: 342, p100: 12, c100: 76, f100: 1.3, source: "Ta base", enLigne: true, dansTaBase: true)
        XCTAssertEqual(ajoute("boulgour", [sec]).0?.kcal100, 342)
        // Sans réseau, la table répond : l'aliment lui-même, ou le plus proche (son nom se voit).
        XCTAssertEqual(ajoute("huile d'olive", []).0?.kcal100, 900)
        XCTAssertEqual(ajoute("crème fraîche", []).0?.nom.hasPrefix("Crème de lait"), true)
        XCTAssertEqual(ajoute("Zzzxqw", []).1, "Rien trouvé pour « Zzzxqw ». Essaie un autre nom.")
        // Les règles de l'appli web, sans la table : la première trouvée.
        XCTAssertEqual(ajoute("Fromage", [blanc], reference: nil).0?.nom, "Fromage blanc 0 %")
        XCTAssertEqual(ajoute("Fromage", [], reference: nil).1, "Rien trouvé pour « Fromage ». Essaie un autre nom.")
    }

    /// « Depuis quand du poulet fait 2 500 kcal ? » : la réponse de Gemma à une assiette de poulet et de légumes. Le poids et les valeurs
    /// du poulet sont une étiquette fausse apprise par cœur.
    func testLePouletRotiRecite() throws {
        let reponse = """
        {"type": "aliment", "nom": "Poulet et légumes", "aliments": [
        {"name": "poulet rôti", "grams": 525, "marge": 20, "kcal100": 480, "p100": 9.0, "c100": 64.4, "f100": 21.5, "x": 50, "y": 40},
        {"name": "pommes de terre rôties", "grams": 125, "marge": 20, "kcal100": 149, "p100": 2.5, "c100": 22, "f100": 5.6, "x": 20, "y": 60}]}
        """
        let faux = EntreeIA(nom: "Poulet rôti", kcal100: 480, p100: 9, c100: 64.4, f100: 21.5, source: "Ta base", enLigne: true, dansTaBase: true)
        // Même quand l'app l'a déjà créé dans la base avec ces valeurs : jamais pris, ni proposé.
        for trouvees in [[], [faux]] {
            var r = try XCTUnwrap(AnalyseIA.presenter(textes: [reponse], description: "", photo: true, portions: true))
            r.lier(reference: TableReference.ciqual, enLigne: [0: trouvees])
            let ligne = r.lignes[0]
            XCTAssertEqual(ligne.nom, "poulet rôti")
            XCTAssertEqual(ligne.grammes, 200)
            XCTAssertEqual(ligne.kcal, 426)
            XCTAssertEqual(ligne.source, "CIQUAL (Anses)")
            XCTAssertEqual(ligne.detail, "portion ordinaire → 200 g · ±60 %")
            XCTAssertNil(ligne.creer)                                           // rien à créer avec 480 kcal
            XCTAssertFalse(ligne.autres.contains { $0.kcal > 300 })
            r.proposer(0, -1)
            XCTAssertEqual(r.aliments[0].kcal100, 213)
            XCTAssertEqual(r.aliments[1].grammes, 125)                          // le reste de l'assiette ne bouge pas
        }
        // Le tien, s'il est juste, passe devant la table, même loin des calories fausses de l'IA.
        var r = try XCTUnwrap(AnalyseIA.presenter(textes: [reponse], description: "", photo: true, portions: true))
        r.lier(reference: TableReference.ciqual, enLigne: [0: [faux, entree("poulet rôti", 190)]])
        XCTAssertEqual(r.aliments[0].kcal100, 190)
        XCTAssertEqual(r.aliments[0].source, "Ta base")
    }

    func testUnPlatEntierReciteDevientUnePortion() throws {
        func poids(_ nom: String, _ g: String, description: String = "", portions: Bool = true) throws -> AlimentDetecte {
            let texte = "{\"type\": \"aliment\", \"nom\": \"\", \"aliments\": [{\"name\": \"\(nom)\", \(g), \"marge\": 20, \"kcal100\": 233, \"p100\": 26, \"c100\": 0, \"f100\": 14}]}"
            return try XCTUnwrap(AnalyseIA.presenter(textes: [texte], description: description, photo: true, portions: portions)?.aliments.first)
        }
        XCTAssertEqual(try poids("Poulet rôti", "\"grams\": 525").estime, 200)
        XCTAssertEqual(try poids("pain de viande", "\"grams\": 701").estime, 150)
        XCTAssertEqual(try poids("pain de viande", "\"grams\": 1402").estime, 150)            // deux fois le plat
        // Vu, calculé, ou écrit par la personne : son poids reste.
        XCTAssertEqual(try poids("poulet rôti", "\"grams\": 210").estime, 210)
        XCTAssertEqual(try poids("poulet", "\"grams\": 525").estime, 525)
        XCTAssertEqual(try poids("poulet rôti", "\"unites\": 3, \"poids_unite\": 175").estime, 525)
        XCTAssertEqual(try poids("poulet rôti", "\"grams\": 525", description: "525 g de poulet rôti").estime, 525)
        XCTAssertEqual(try poids("poulet rôti", "\"grams\": 525", portions: false).estime, 525)  // les règles de l'appli web
        // Un total donné par la personne garde les proportions, une fois la portion remise.
        let total = try poids("poulet rôti", "\"grams\": 525", description: "180 g au total")
        XCTAssertEqual(total.grammes, 180)
        XCTAssertEqual(total.calcul, "")
    }

    func testUnPlatMaisonPrendLaMoyenneCIQUAL() {
        var r = repas([aliment("Soupe maison", estime: 300, kcal: 40)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(r.aliments[0].choisi, "Soupe (aliment moyen)")
        XCTAssertEqual(r.aliments[0].kcal100, 37)
    }

    func testRevenirALEstimation() {
        var r = repas([aliment("pâtes cuites", kcal: 150)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        r.proposer(0, -1)
        XCTAssertEqual(r.aliments[0].kcal100, 150)
        XCTAssertNil(r.aliments[0].source)
    }
}
