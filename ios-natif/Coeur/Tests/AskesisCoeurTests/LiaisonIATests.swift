import XCTest
@testable import AskesisCoeur

/// La liaison entre la réponse de l'IA et les valeurs comptées (`LiaisonIA.swift`) et la table CIQUAL
/// (`ReferenceAliments.swift`), mises au point sur les réponses de Gemma à 295 repas aux valeurs connues.
final class LiaisonIATests: XCTestCase {
    struct Vecteur: Decodable { let nom: String; let top: [[Double]] }

    /// Le moteur Swift trouve exactement les mêmes aliments, avec les mêmes scores, que le prototype du banc d'essai,
    /// sur 500 noms (ceux donnés par Gemma et ceux des repas de test).
    func testMemesResultatsQueLePrototype() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "reference-ciqual", withExtension: "json", subdirectory: "Vecteurs"))
        let vecteurs = try JSONDecoder().decode([Vecteur].self, from: Data(contentsOf: url))
        let table = try XCTUnwrap(TableReference.ciqual)
        XCTAssertGreaterThan(vecteurs.count, 400)
        for v in vecteurs {
            let r = table.chercher(v.nom, nombre: 3)
            XCTAssertEqual(r.map(\.aliment.code), v.top.map { Int($0[0]) }, v.nom)
            for (a, b) in zip(r.map(\.score), v.top.map { $0[1] }) { XCTAssertEqual(a, b, accuracy: 1e-5, v.nom) }
        }
    }

    private func premier(_ nom: String) -> String? { TableReference.ciqual?.chercher(nom, nombre: 1).first?.aliment.nom }

    func testLaTableEstLue() throws {
        let table = try XCTUnwrap(TableReference.ciqual)
        XCTAssertEqual(table.entrees.count, 3170)
    }

    func testCuissonEtMorceau() {
        // Grillé va avec « rôti/cuit au four » (à sec), jamais avec cru ni bouilli ; une cuisse reste une cuisse.
        XCTAssertEqual(premier("cuisse de poulet grillée sans peau"), "Poulet, cuisse, viande et peau, rôtie/cuite au four")
        // Frit : pas d'aile rôtie.
        let ailes = TableReference.ciqual?.chercher("aile de poulet frite", nombre: 5).map(\.aliment.nom) ?? []
        XCTAssertFalse(ailes.contains { $0.contains("aile") && $0.contains("rôti") })
        XCTAssertFalse((TableReference.ciqual?.chercher("blanc de poulet cuit", nombre: 5) ?? []).contains { $0.aliment.nom.contains("cru") })
    }

    func testMotPrincipal() {
        XCTAssertEqual(premier("saumon cuit à l'huile"), "Saumon, cuit à la vapeur")          // pas « Huile de saumon »
        XCTAssertEqual(premier("pomme"), "Pomme, pulpe, crue")                                 // ni pomme de terre, ni pomme sèche
        XCTAssertEqual(premier("pâtes cuites"), "Pâtes sèches standard, cuites, non salées")   // pas « Pâté »
        XCTAssertEqual(premier("steak"), "Boeuf, steak haché, cuit (aliment moyen)")
        XCTAssertEqual(premier("huile d'olive"), "Huile d'olive vierge extra")
        XCTAssertNil(premier(""))
        XCTAssertNil(premier("de la"))
    }

    // MARK: La liaison

    private func aliment(_ nom: String, estime: Double = 100, marge: Double = 25, kcal: Double = 150) -> AlimentDetecte {
        AlimentDetecte(nom: nom, grammes: MathJS.arrondi(estime * (1 + marge / 100)), estime: estime, marge: marge, calcul: "",
                       nbEstimations: 1, fourchette: nil, kcal100: kcal, p100: 5, c100: 20, f100: 4)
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
        // « quinoa » : CIQUAL trouve « Quinoa, cru » (358 kcal) ; vu dans une assiette, il est cuit (149 estimés).
        var r = repas([aliment("quinoa", kcal: 149)])
        r.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(r.aliments[0].kcal100, 149)
        XCTAssertNil(r.aliments[0].source)
        // Dit cru, il l'est.
        var cru = repas([aliment("quinoa cru", kcal: 350)])
        cru.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(cru.aliments[0].source, "CIQUAL (Anses)")
        XCTAssertEqual(cru.aliments[0].kcal100, 358)
        // Un fruit cru aux calories proches reste pris.
        var pomme = repas([aliment("pomme", kcal: 52)])
        pomme.lier(reference: TableReference.ciqual, enLigne: [:])
        XCTAssertEqual(pomme.aliments[0].choisi, "Pomme, pulpe, crue")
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
