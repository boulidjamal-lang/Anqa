import XCTest

/// La séance en cours et l'éditeur de programme, touchés par un doigt simulé, sur le compte de démonstration : un exercice à la fois,
/// le repos à la place, se promener et revenir ; dans la liste, retirer un exercice retire bien celui-là, « Annuler » le remet à sa
/// place, un appui long le déplace.
final class GestesSeanceTests: TestAvecLApp {
    private let couche = "Développé couché avec barre", tirage = "Tirage vertical à la poulie", militaire = "Développé militaire"
    private let curl = "Curl biceps à la barre EZ", corde = "Extension des triceps à la corde"
    private var tous: [String] { [couche, tirage, militaire, curl, corde] }
    /// La hauteur d'une ligne de la liste compacte pendant un déplacement, avec son écart (`Reordre.pas`).
    private let pas: CGFloat = 70
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran]
        lancer(app)
        XCTAssertTrue(bloc(couche).waitForExistence(timeout: 90), "la séance ne s'ouvre pas")
        attendre(2)
    }

    private func attendre(_ secondes: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(secondes)) }

    private func photo(_ nom: String) {
        let piece = XCTAttachment(screenshot: app.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    /// Un exercice, tel qu'il est écrit à l'écran (pas le message « … retiré de la séance »).
    private func bloc(_ nom: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS 'retiré')", nom)).firstMatch
    }

    private func contenant(_ texte: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch }

    /// Le gros bouton de la série : « Valider la série 3 ».
    private var valider: XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Valider la série'")).firstMatch }

    /// Une série de l'exercice, par son numéro.
    private func serie(_ n: Int) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Série \(n), ")).firstMatch }

    /// Les exercices présents dans la liste, de haut en bas.
    private func ordre() -> [String] {
        tous.filter { bloc($0).exists }.sorted { bloc($0).frame.minY < bloc($1).frame.minY }
    }

    /// Le « … » de l'exercice : celui qui est à sa hauteur.
    private func menu(_ nom: String) {
        let y = bloc(nom).frame.midY
        let boutons = app.buttons.matching(identifier: "Options de l'exercice").allElementsBoundByIndex
        guard let b = boutons.min(by: { abs($0.frame.midY - y) < abs($1.frame.midY - y) }) else { return XCTFail("pas de menu pour \(nom)") }
        b.tap()
        attendre(0.5)
    }

    private func retirer(_ nom: String) {
        menu(nom)
        app.buttons["Retirer de la séance"].tap()
        attendre(1.5)
    }

    // MARK: Un exercice à la fois

    /// Valider, se reposer, passer : le gros bouton ne bouge pas ; la série cochée est verte, la suivante est là.
    func testValiderPuisPasserLeRepos() {
        ouvrir("encours")
        XCTAssertEqual(valider.label, "Valider la série 3")
        let place = valider.frame
        photo("serie-1")
        valider.tap()
        let passer = app.buttons["Passer le repos"]
        XCTAssertTrue(passer.waitForExistence(timeout: 5), "le repos prend la place")
        attendre(1)
        photo("serie-2-repos")
        XCTAssertEqual(passer.frame.midY, place.midY, accuracy: 2, "« Passer le repos » est là où était « Valider »")
        XCTAssertTrue(contenant("Ensuite : " + tirage).exists, "la dernière série du premier exercice : le deuxième s'annonce")
        app.buttons["2 en réserve"].tap()
        attendre(0.5)
        XCTAssertTrue(app.buttons["2 en réserve"].isSelected)
        app.buttons["Repos 15 secondes de plus"].tap()
        passer.tap()
        attendre(1)
        photo("serie-3-suite")
        XCTAssertTrue(bloc(tirage).exists)
        XCTAssertEqual(valider.label, "Valider la série 1")
        XCTAssertEqual(valider.frame.midY, place.midY, accuracy: 2)
    }

    /// Deux appuis de suite sur « Valider » : une seule série, et le repos n'est pas sauté.
    func testDeuxAppuisNeSautentPasLeRepos() {
        ouvrir("encours")
        valider.doubleTap()
        attendre(1.5)
        photo("double-appui")
        XCTAssertTrue(app.buttons["Passer le repos"].exists, "le repos est toujours là")
        app.buttons["Toute la séance"].tap()
        attendre(1)
        XCTAssertTrue(contenant("3/15 séries").exists, "une seule série de plus")
    }

    /// La charge et les répétitions se règlent au pouce ; une série déjà faite se corrige, se décoche, et on revient.
    func testReglerEtCorriger() {
        ouvrir("encours")
        let avant = serie(3).label
        XCTAssertTrue(serie(3).isSelected, "la série en cours s'annonce comme choisie")
        XCTAssertFalse(serie(2).isSelected, "la série faite, avec sa coche, ne l'est pas")
        app.buttons["Charge : plus"].tap()
        app.buttons["Répétitions : moins"].tap()
        attendre(0.7)
        XCTAssertNotEqual(serie(3).label, avant, "la pastille suit le pavé")
        serie(1).tap()
        XCTAssertTrue(app.buttons["Décocher la série"].waitForExistence(timeout: 4), "la série faite s'ouvre")
        photo("corriger")
        attendre(0.8)
        app.buttons["OK"].firstMatch.tap()
        attendre(0.8)
        XCTAssertEqual(valider.label, "Valider la série 3")
        serie(2).tap()
        attendre(1)
        app.buttons["Décocher la série"].tap()
        attendre(1)
        XCTAssertEqual(valider.label, "Valider la série 2", "décochée, elle est à refaire")
        XCTAssertFalse(serie(2).label.contains("faite"))
    }

    /// Glisser de côté passe à l'exercice suivant ; pendant un repos, il continue en petit, et le toucher y ramène.
    func testAllerVoirAilleursPendantLeRepos() {
        ouvrir("encours-repos")
        XCTAssertTrue(app.buttons["Passer le repos"].waitForExistence(timeout: 5))
        app.buttons["Toute la séance"].tap()
        attendre(1)
        photo("toute-la-seance")
        bloc(curl).tap()
        attendre(1)
        XCTAssertTrue(app.staticTexts[curl].exists, "toucher un exercice y va")
        let petit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Repos '")).firstMatch
        XCTAssertTrue(petit.exists, "le repos continue en petit")
        photo("repos-en-petit")
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.42))
        depart.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.42)))
        attendre(1)
        XCTAssertTrue(app.staticTexts[corde].exists, "glisser de côté : le suivant")
        petit.tap()
        attendre(1)
        XCTAssertTrue(app.buttons["Passer le repos"].exists, "le repos revient en grand")
    }

    /// Une série de plus, un autre type de série, et leurs effets sur la rangée.
    func testAjouterEtMarquerUneSerie() {
        ouvrir("encours")
        app.buttons["Ajouter une série"].tap()
        attendre(0.8)
        XCTAssertTrue(serie(4).exists)
        app.buttons["Série 3 : changer le type"].tap()
        attendre(1)
        app.buttons["Dégressif"].tap()
        attendre(1)
        photo("degressif")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Dégressif, '")).firstMatch.exists)
        app.buttons["Ajouter les paliers"].tap()
        XCTAssertTrue(app.navigationBars["Paliers — série 3"].waitForExistence(timeout: 5))
        app.buttons["Ajouter un palier"].tap()
        attendre(0.8)
        photo("paliers")
        XCTAssertTrue(app.textFields["Palier 1, charge"].exists)
        app.buttons["OK"].firstMatch.tap()
        attendre(1)
        XCTAssertTrue(contenant("1 palier").exists)
    }

    // MARK: Toute la séance

    func testRetirerPuisAnnuler() {
        ouvrir("encours-tout")
        photo("retirer-1-avant")
        menu(militaire)
        app.buttons["Retirer de la séance"].tap()
        // Tout de suite : « Annuler » ne reste que six secondes, et chaque lecture de l'écran en prend une ou deux sur un Mac
        // chargé. Que le bon exercice parte est vérifié par `testRetirerDeuxExercicesDeSuite`.
        app.buttons["Annuler"].firstMatch.tap()
        attendre(1.5)
        photo("retirer-3-annule")
        XCTAssertEqual(ordre(), tous, "« Annuler » le remet à sa place")
    }

    func testRetirerDeuxExercicesDeSuite() {
        ouvrir("encours-tout")
        retirer(tirage)
        XCTAssertEqual(ordre(), [couche, militaire, curl, corde])
        retirer(militaire)
        photo("retirer-deux")
        XCTAssertEqual(ordre(), [couche, curl, corde])
    }

    func testDeplacerParAppuiLong() {
        ouvrir("encours-tout")
        photo("deplacer-1-avant")
        let depart = bloc(corde).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        depart.press(forDuration: 0.9, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -3 * pas)), withVelocity: .slow, thenHoldForDuration: 0.6)
        attendre(1.5)
        photo("deplacer-2-apres")
        XCTAssertEqual(ordre(), [couche, corde, tirage, militaire, curl], "l'extension monte de trois places")
    }

    /// Au bord de l'écran, la liste défile toute seule : le premier va jusqu'au bout sans lâcher.
    func testDeplacerJusquEnBas() {
        ouvrir("encours-tout")
        let depart = bloc(couche).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        let bas = app.frame.height - 60 - bloc(couche).frame.midY
        depart.press(forDuration: 0.9, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: bas)), withVelocity: .slow, thenHoldForDuration: 2)
        attendre(1.5)
        photo("deplacer-3-en-bas")
        XCTAssertEqual(ordre(), [tirage, militaire, curl, corde, couche])
    }

    /// Un défilement parti d'un exercice défile, un appui long lâché sur place ne change rien, un toucher y va.
    func testToucherEtDefilerMarchentToujours() {
        ouvrir("encours-tout")
        let avant = bloc(militaire).frame.minY
        // Sur un grand iPhone tout tient à l'écran : rien à faire défiler, et le glissement n'ouvre pas l'exercice.
        let deborde = !app.buttons["Note"].isHittable
        bloc(militaire).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.12)))
        attendre(1)
        if deborde { XCTAssertLessThan(bloc(militaire).frame.minY, avant - 40, "la liste défile sous le doigt") }
        XCTAssertEqual(ordre(), tous)
        XCTAssertTrue(app.buttons["Revenir à l'exercice"].exists, "glisser n'ouvre pas l'exercice")
        bloc(militaire).press(forDuration: 1)
        attendre(1)
        XCTAssertEqual(ordre(), tous)
        XCTAssertTrue(app.buttons["Revenir à l'exercice"].exists, "lâché sur place, on reste dans la liste")
        bloc(militaire).tap()
        attendre(1)
        XCTAssertTrue(app.buttons["Réduire la séance"].exists, "un toucher va à l'exercice")
        XCTAssertTrue(app.staticTexts[militaire].exists)
    }

    func testDeplacerDansUnProgramme() {
        ouvrir("edition")
        photo("programme-1-avant")
        let depart = bloc(couche).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        depart.press(forDuration: 0.9, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: 2 * pas)), withVelocity: .slow, thenHoldForDuration: 0.6)
        attendre(1.5)
        photo("programme-2-apres")
        for _ in 0..<4 where !bloc(tirage).exists { app.swipeDown() }
        XCTAssertEqual(ordre().first, tirage)
        XCTAssertNotEqual(ordre().dropFirst().first, couche, "le développé couché a descendu de deux places")
    }
}
