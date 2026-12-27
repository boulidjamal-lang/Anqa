import XCTest

/// La fenêtre d'ajout d'un aliment, touchée par un doigt simulé : les tuiles, le dernier ajout qu'on ajuste, la recherche au-dessus du
/// clavier, le repas qu'on change, « Modifier », et les écrans qu'elle ouvre.
final class FenetreAjoutTests: TestAvecLApp {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String = "ajout", _ repere: String = "Souvent au dîner") {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran]
        lancer(app)
        XCTAssertTrue(contenant(repere).waitForExistence(timeout: 90), "la fenêtre ne s'ouvre pas")
        attendre(2)
    }

    private func attendre(_ secondes: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(secondes)) }

    private func contenant(_ texte: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch
    }

    private func bouton(_ texte: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch
    }

    private func photo(_ nom: String) {
        let piece = XCTAttachment(screenshot: app.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    private var quantite: XCUIElement { app.textFields["Quantité"].firstMatch }

    /// Un toucher ajoute, « + » ajuste, un autre toucher retire, la flèche annule : le pied et la tuile suivent.
    func testAjouterEnTuiles() {
        ouvrir()
        photo("ajout-tuiles")
        bouton("Ajouter : Courgettes").tap()
        XCTAssertTrue(bouton("Ajouté : Courgettes").waitForExistence(timeout: 5), "la tuile ne dit pas qu'il est ajouté")
        XCTAssertTrue(contenant("Dîner · 34 kcal").waitForExistence(timeout: 5), "le pied ne suit pas")
        XCTAssertEqual(quantite.value as? String, "200")
        attendre(0.6)
        photo("ajout-un")
        app.buttons["Plus"].firstMatch.tap()
        attendre(0.5)
        XCTAssertEqual(quantite.value as? String, "210")
        XCTAssertTrue(contenant("Dîner · 36 kcal").exists, "les calories suivent la quantité")
        bouton("Ajouter : Saumon").tap()
        XCTAssertTrue(bouton("Ajouté : Saumon").waitForExistence(timeout: 5))
        XCTAssertTrue(contenant("Dîner · 306 kcal").waitForExistence(timeout: 5))
        attendre(0.6)
        photo("ajout-deux")
        bouton("Ajouté : Saumon").tap()
        XCTAssertTrue(bouton("Ajouter : Saumon").waitForExistence(timeout: 5), "un deuxième toucher le retire")
        XCTAssertEqual(quantite.value as? String, "210", "le précédent redevient le dernier")
        app.buttons["Annuler le dernier"].tap()
        XCTAssertTrue(bouton("Ajouter : Courgettes").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Annuler le dernier"].exists, "plus rien à annuler")
        XCTAssertTrue(contenant("Dîner · 0 kcal").exists)
    }

    /// La quantité du dernier ajout se tape, le clavier ne cache pas le champ ; une quantité toute prête la remplace d'un toucher.
    func testTaperLaQuantiteDuDernier() {
        ouvrir()
        bouton("Ajouter : Saumon").tap()
        XCTAssertTrue(quantite.waitForExistence(timeout: 5))
        attendre(0.6)
        quantite.tap()
        attendre(1.2)
        XCTAssertTrue(app.keyboards.firstMatch.exists, "le clavier ne sort pas")
        XCTAssertTrue(quantite.isHittable && quantite.frame.maxY < app.keyboards.firstMatch.frame.minY, "le clavier cache le champ")
        quantite.typeText("100")
        attendre(0.5)
        photo("ajout-clavier")
        XCTAssertEqual(quantite.value as? String, "100", "le nombre tapé remplace l'ancien")
        app.buttons["OK"].firstMatch.tap()
        XCTAssertTrue(contenant("Dîner · 208 kcal").waitForExistence(timeout: 5))
        attendre(0.5)
        quantite.tap()
        attendre(1.2)
        app.buttons["195 g"].exists ? app.buttons["195 g"].tap() : app.buttons["200 g"].tap()
        attendre(1)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "le clavier se range")
        photo("ajout-quantite-prete")
        XCTAssertNotEqual(quantite.value as? String, "100")
    }

    /// Une tuile touchée pendant qu'on tape une quantité : ce qui est tapé reste à son aliment, le clavier s'en va.
    func testAjouterPendantLaFrappe() {
        ouvrir()
        bouton("Ajouter : Saumon").tap()
        XCTAssertTrue(quantite.waitForExistence(timeout: 5))
        attendre(0.6)
        quantite.tap()
        attendre(1.2)
        quantite.typeText("100")
        attendre(0.5)
        bouton("Ajouter : Courgettes").tap()
        XCTAssertTrue(contenant("Dîner · 242 kcal").waitForExistence(timeout: 5), "le saumon garde ses 100 g, les courgettes leurs 200 g")
        attendre(0.8)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "le clavier se range")
        XCTAssertEqual(quantite.value as? String, "200", "la quantité est celle du nouveau dernier")
        photo("ajout-pendant-la-frappe")
    }

    /// La recherche est en bas : elle reste au-dessus du clavier, ses résultats prennent la place des tuiles, et l'on revient aux tuiles.
    func testChercherEnBas() {
        ouvrir()
        let champ = app.textFields["Chercher un aliment"].firstMatch
        XCTAssertGreaterThan(champ.frame.midY, app.frame.height * 0.6, "la recherche est sous le pouce")
        champ.tap()
        attendre(1.2)
        champ.typeText("riz")
        XCTAssertTrue(contenant("Riz basmati, cru").waitForExistence(timeout: 10), "la base ne répond pas")
        XCTAssertTrue(champ.isHittable && champ.frame.maxY < app.keyboards.firstMatch.frame.minY, "le clavier cache la recherche")
        photo("ajout-recherche")
        bouton("Riz basmati, cru").tap()
        attendre(1.2)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "le clavier laisse la place à la portion")
        photo("ajout-recherche-portion")
        app.buttons["Ajouter"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Annuler le dernier"].waitForExistence(timeout: 5), "le dernier ajout s'ajuste aussi depuis la recherche")
        XCTAssertTrue(contenant("Dîner · 352 kcal").exists)
        attendre(0.6)
        photo("ajout-recherche-ajoute")
        app.buttons["Effacer la recherche"].tap()
        XCTAssertTrue(contenant("Souvent au dîner").waitForExistence(timeout: 5), "les tuiles reviennent")
    }

    /// Le nom du repas, en haut, en propose un autre.
    func testChangerDeRepas() {
        ouvrir()
        bouton("Repas : Dîner").tap()
        attendre(1)
        photo("ajout-menu-repas")
        app.buttons["Déjeuner"].firstMatch.tap()
        XCTAssertTrue(contenant("Souvent au déjeuner").waitForExistence(timeout: 5))
        XCTAssertTrue(bouton("Repas : Déjeuner").exists)
        XCTAssertTrue(contenant("Déjeuner · ").exists, "le pied suit le repas")
        photo("ajout-dejeuner")
    }

    /// « Modifier » et l'appui long épinglent un aliment en tête, ou le retirent de la liste.
    func testEpinglerEtRetirer() {
        ouvrir()
        app.buttons["Modifier"].firstMatch.tap()
        attendre(0.8)
        photo("ajout-modifier")
        bouton("Favori, en tête de liste : « Saumon »").tap()
        XCTAssertTrue(bouton("Retirer « Saumon » des favoris").waitForExistence(timeout: 5))
        app.buttons["OK"].firstMatch.tap()
        attendre(0.8)
        let saumon = bouton("Ajouter : Saumon"), courgettes = bouton("Ajouter : Courgettes")
        XCTAssertLessThan(saumon.frame.minX + saumon.frame.minY * 10, courgettes.frame.minX + courgettes.frame.minY * 10, "l'épinglé passe devant")
        photo("ajout-epingle")
        courgettes.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Retirer de la liste"].waitForExistence(timeout: 5), "le menu ne s'ouvre pas")
        attendre(0.6)
        photo("ajout-appui-long")
        app.buttons["Retirer de la liste"].tap()
        attendre(1.2)
        XCTAssertFalse(bouton("Ajouter : Courgettes").exists)
    }

    /// Scanner, recettes : chaque écran s'ouvre par-dessus et rend la fenêtre ; « Terminé » la ferme.
    func testLesAutresFaconsRendentLaFenetre() {
        ouvrir()
        app.buttons["Choisir une recette"].tap()
        XCTAssertTrue(app.navigationBars["Choisir une recette"].waitForExistence(timeout: 8))
        attendre(0.8)
        photo("ajout-recettes")
        app.navigationBars["Choisir une recette"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Lire un code-barres"].waitForExistence(timeout: 8), "on revient aux tuiles")
        attendre(0.8)
        XCTAssertFalse(app.navigationBars.firstMatch.exists && app.navigationBars.firstMatch.isHittable, "la barre du haut s'en va")
        photo("ajout-retour")
        app.buttons["Lire un code-barres"].tap()
        attendre(2)
        photo("ajout-scanner")
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Terminé"].waitForExistence(timeout: 8))
        attendre(0.8)
        app.buttons["Terminé"].tap()
        XCTAssertTrue(app.buttons["Ajouter un repas"].waitForExistence(timeout: 8), "la fenêtre est fermée")
    }

    /// « Comme hier » reprend le repas entier et ferme la fenêtre ; l'écran Jour propose de l'annuler.
    func testReprendreLeRepasDHier() {
        ouvrir()
        bouton("Reprendre le repas : Hier").tap()
        XCTAssertTrue(contenant("Dîner repris : 3 aliments").waitForExistence(timeout: 8))
        photo("ajout-repris")
        app.buttons["Annuler"].firstMatch.tap()
        attendre(1)
        XCTAssertFalse(contenant("Dîner repris").exists)
    }
}
