import XCTest

/// La séance en cours et l'éditeur de programme, touchés par un doigt simulé, sur le compte de démonstration : retirer un
/// exercice retire bien celui-là, « Annuler » le remet à sa place, un appui long le déplace.
final class GestesSeanceTests: XCTestCase {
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
        app.launch()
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

    /// Le bloc d'un exercice, tel qu'il est écrit à l'écran (pas le message « … retiré de la séance »).
    private func bloc(_ nom: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS 'retiré')", nom)).firstMatch
    }

    /// Les exercices présents, de haut en bas.
    private func ordre() -> [String] {
        tous.filter { bloc($0).exists }.sorted { bloc($0).frame.minY < bloc($1).frame.minY }
    }

    private func toutReplier() {
        app.buttons["Options de la séance"].tap()
        // Le menu s'ouvre en grandissant : ses lignes ne se touchent qu'une fois en place.
        let ligne = app.buttons["Tout replier"]
        XCTAssertTrue(ligne.waitForExistence(timeout: 5))
        attendre(1)
        ligne.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).tap()
        attendre(1.2)
    }

    /// Amène un exercice au milieu de l'écran.
    private func amener(_ nom: String) {
        for _ in 0..<6 where !bloc(nom).exists || bloc(nom).frame.minY > app.frame.height * 0.62 { app.swipeUp(velocity: .slow) }
        attendre(0.5)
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

    func testRetirerUnExerciceDeplie() {
        ouvrir("encours")
        toutReplier()
        amener(militaire)
        bloc(militaire).tap()
        attendre(1)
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
        ouvrir("encours")
        toutReplier()
        amener(tirage)
        bloc(tirage).tap()
        attendre(1)
        retirer(tirage)
        XCTAssertEqual(ordre(), [couche, militaire, curl, corde])
        bloc(militaire).tap()
        attendre(1)
        retirer(militaire)
        photo("retirer-deux")
        XCTAssertEqual(ordre(), [couche, curl, corde])
    }

    func testDeplacerParAppuiLong() {
        ouvrir("encours")
        toutReplier()
        amener(corde)
        photo("deplacer-1-avant")
        let depart = bloc(corde).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        depart.press(forDuration: 0.9, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -3 * pas)), withVelocity: .slow, thenHoldForDuration: 0.6)
        attendre(1.5)
        photo("deplacer-2-apres")
        XCTAssertEqual(ordre(), [couche, corde, tirage, militaire, curl], "l'extension monte de trois places")
    }

    /// Au bord de l'écran, la liste défile toute seule : le premier va jusqu'au bout sans lâcher.
    func testDeplacerJusquEnBas() {
        ouvrir("encours")
        toutReplier()
        amener(couche)
        let depart = bloc(couche).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        let bas = app.frame.height - 60 - bloc(couche).frame.midY
        depart.press(forDuration: 0.9, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: bas)), withVelocity: .slow, thenHoldForDuration: 2)
        attendre(1.5)
        photo("deplacer-3-en-bas")
        XCTAssertEqual(ordre(), [tirage, militaire, curl, corde, couche])
    }

    /// Un toucher déplie, un défilement parti d'un exercice défile, un appui long lâché sur place ne change rien.
    func testToucherEtDefilerMarchentToujours() {
        ouvrir("encours")
        toutReplier()
        let avant = bloc(tirage).frame.minY
        bloc(tirage).coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.2)))
        attendre(1)
        XCTAssertLessThan(bloc(tirage).frame.minY, avant - 60, "la liste défile sous le doigt")
        XCTAssertEqual(ordre(), tous)
        XCTAssertFalse(app.buttons["Replier cet exercice"].exists)
        bloc(militaire).press(forDuration: 1)
        attendre(1)
        XCTAssertEqual(ordre(), tous)
        XCTAssertFalse(app.buttons["Replier cet exercice"].exists, "lâché sur place, il reste replié")
        bloc(militaire).tap()
        attendre(1)
        XCTAssertTrue(app.buttons["Replier cet exercice"].exists, "un toucher le déplie")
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
