import XCTest

/// Les notifications touchées pour de vrai : celles de l'iPhone du simulateur, programmées par l'app (« -demo notification » :
/// les repos y durent quinze secondes). Sur l'écran d'accueil, sur l'écran verrouillé, puis l'app ouverte sur un autre onglet.
final class NotificationsTests: XCTestCase {
    private var app: XCUIApplication!
    private let accueil = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attendre(_ secondes: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(secondes)) }

    /// L'écran entier : l'app, l'accueil ou l'écran verrouillé.
    private func photo(_ nom: String) {
        let piece = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    private func contenant(_ texte: String, dans ou: XCUIApplication) -> XCUIElement {
        ou.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch
    }

    /// La séance ouverte, les notifications permises.
    private func ouvrir(_ arguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "notification"] + arguments
        app.launch()
        XCTAssertTrue(contenant("Développé couché avec barre", dans: app).waitForExistence(timeout: 90), "la séance ne s'ouvre pas")
        attendre(2)
        valider()
        // La question de l'iPhone vient au premier repos.
        let question = accueil.alerts.firstMatch
        if question.waitForExistence(timeout: 8) {
            photo("autorisation")
            question.buttons.matching(NSPredicate(format: "label IN {'Allow', 'Autoriser'}")).firstMatch.tap()
            attendre(1.5)
        }
    }

    /// La série à faire est cochée : un repos de quinze secondes part, sa notification est programmée.
    private func valider() {
        let bouton = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Valider'")).firstMatch
        for _ in 0..<6 where !bouton.exists || !bouton.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(bouton.exists, "pas de série à cocher")
        bouton.tap()
        attendre(1)
    }

    /// Attend « Repos terminé », le touche, et vérifie que l'app est toujours là, sur la séance.
    private func toucherLaFinDuRepos(_ nom: String) {
        let notification = contenant("Repos terminé", dans: accueil)
        XCTAssertTrue(notification.waitForExistence(timeout: 30), "\(nom) : la fin du repos ne s'annonce pas")
        photo("notification-\(nom)")
        notification.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "\(nom) : l'app ne s'ouvre pas")
        attendre(4)
        photo("notification-\(nom)-apres")
        XCTAssertEqual(app.state, .runningForeground, "\(nom) : l'app s'est fermée")
    }

    /// La fin d'un repos touchée sur l'écran d'accueil : l'app revient sur la séance (elle se fermait : elle répondait à iOS
    /// depuis un autre fil que le principal).
    func testToucherUneFinDeRepos() {
        ouvrir()
        valider()
        XCUIDevice.shared.press(.home)
        toucherLaFinDuRepos("accueil")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 5), "la séance est à l'écran")
    }

    /// Sur l'écran verrouillé : la séance en direct, et la fin du repos, qui ouvre la séance quand on la touche.
    func testLaSeanceSurLEcranVerrouille() {
        ouvrir()
        valider()
        verrouiller()
        attendre(3)
        verrouiller()
        attendre(2)
        photo("verrou")
        print("VERROU|" + accueil.debugDescription.replacingOccurrences(of: "\n", with: "\nVERROU|"))
        XCTAssertTrue(contenant("Série faite", dans: accueil).waitForExistence(timeout: 5), "la séance en direct n'est pas sur l'écran verrouillé")
        toucherLaFinDuRepos("verrou")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 5), "la séance est à l'écran")
    }

    /// Le bouton du côté : il éteint l'écran, ou le rallume sur l'écran verrouillé.
    private func verrouiller() { XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")) }

    /// L'app ouverte sur un autre onglet : la fin du repos s'y montre, et ramène à la séance en grand.
    func testLaFinDuReposSurUnAutreOnglet() {
        ouvrir()
        valider()
        app.buttons["Réduire la séance"].tap()
        attendre(1)
        app.buttons["Progrès"].firstMatch.tap()
        toucherLaFinDuRepos("autre-onglet")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 6), "la séance s'ouvre en grand")
    }

    /// PROVISOIRE (à retirer après l'essai) : avec la réponse d'avant, le même geste ferme-t-il l'app ?
    func testAncienneReponse() {
        continueAfterFailure = true
        ouvrir(["-ancienne-reponse"])
        valider()
        XCUIDevice.shared.press(.home)
        let notification = contenant("Repos terminé", dans: accueil)
        XCTAssertTrue(notification.waitForExistence(timeout: 30), "ancienne : la fin du repos ne s'annonce pas")
        notification.tap()
        attendre(6)
        photo("ancienne-reponse-apres")
        print("ANCIENNE|état de l'app après le toucher : \(app.state.rawValue) (4 = ouverte, 1 = fermée)")
    }

    /// L'app fermée : la toucher la rouvre (sans le compte de démonstration : l'écran de connexion), et elle reste ouverte.
    func testToucherUneFinDeReposAppFermee() {
        ouvrir()
        valider()
        app.terminate()
        toucherLaFinDuRepos("app-fermee")
    }

    /// Ce que l'iPhone coupe se dit pendant la séance et dans ses réglages ; l'essai des réglages arrive.
    func testCeQuiEstCoupeSeDit() {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "notifications-coupees"]
        app.launch()
        let alerte = contenant("rien ne s'affichera sur l'écran verrouillé", dans: app)
        XCTAssertTrue(alerte.waitForExistence(timeout: 90), "l'avertissement manque")
        attendre(1)
        photo("notifications-coupees")
        XCTAssertTrue(app.buttons["Ouvrir les réglages de l'iPhone"].firstMatch.isHittable)
        app.buttons["Fermer cet avertissement"].tap()
        attendre(1)
        XCTAssertFalse(alerte.exists, "fermé d'une croix")
    }
}
