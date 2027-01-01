import XCTest

/// Les notifications touchées pour de vrai : celles de l'iPhone du simulateur, programmées par l'app (« -demo notification » :
/// les repos y durent quinze secondes). Sur l'écran d'accueil, sur l'écran verrouillé, puis l'app ouverte sur un autre onglet.
final class NotificationsTests: TestAvecLApp {
    private var app: XCUIApplication!
    private let accueil = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Un repos de quinze secondes, plus ce que le simulateur met parfois à faire son travail : montrer une notification déjà
    /// partie (deux étapes d'iOS y attendent jusqu'à dix secondes chacune), dessiner la séance en direct, passer un appui de
    /// l'écran verrouillé à l'app (vu : quarante-neuf secondes sur un Mac chargé ; iOS lance un programme à lui à chaque appui).
    private static let patience: TimeInterval = 120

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
    private func ouvrir() {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "notification"]
        lancer(app)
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
        // Le repos d'avant tient l'écran : on le passe, comme en vrai. Il dure quinze secondes : il peut aussi finir juste à cet instant.
        if toucherSIlEstLa(app.buttons["Passer le repos"]) { attendre(1.2) }
        let bouton = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Valider'")).firstMatch
        for _ in 0..<6 where !bouton.exists || !bouton.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(bouton.exists, "pas de série à cocher")
        bouton.tap()
        attendre(1)
    }

    /// Attend « Repos terminé », le touche, et vérifie que l'app est toujours là, sur la séance.
    private func toucherLaFinDuRepos(_ nom: String) {
        let notification = contenant("Repos terminé", dans: accueil)
        XCTAssertTrue(notification.waitForExistence(timeout: Self.patience), "\(nom) : la fin du repos ne s'annonce pas")
        photo("notification-\(nom)")
        if nom == "verrou" {
            ouvrirDuVerrou(notification)
        } else {
            for _ in 0..<3 {
                guard notification.exists else { break }
                notification.tap()
                if app.wait(for: .runningForeground, timeout: 5) { break }
            }
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "\(nom) : l'app ne s'ouvre pas")
        attendre(4)
        photo("notification-\(nom)-apres")
        XCTAssertEqual(app.state, .runningForeground, "\(nom) : l'app s'est fermée")
    }

    /// Ouvre l'app depuis l'écran verrouillé : un toucher suffit avec Face ID. Sans (le simulateur), toucher une notification ne
    /// fait que la pousser pour montrer « Open » : on la glisse vers la droite. L'app reçoit d'iOS la même réponse.
    private func ouvrirDuVerrou(_ element: XCUIElement) {
        // Sur un Mac chargé, l'app passe encore pour ouverte un moment après le verrouillage : on attend qu'iOS la sache derrière.
        for _ in 0..<40 where app.state == .runningForeground { attendre(0.5) }
        let ouvrir = accueil.buttons.matching(NSPredicate(format: "label IN {'Open', 'Ouvrir'}")).firstMatch
        let gestes: [(String, () -> Void)] = [
            ("toucher", { element.tap() }),
            ("glisser", { element.swipeRight() }),
            ("open", { if ouvrir.exists { ouvrir.tap() } }),
            ("glisser-loin", {
                element.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
                    .press(forDuration: 0.05, thenDragTo: element.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)), withVelocity: .fast, thenHoldForDuration: 0)
            }),
            ("open-encore", { if ouvrir.exists { ouvrir.tap() } })
        ]
        for (nom, geste) in gestes {
            guard app.state != .runningForeground, element.exists else { return }
            geste()
            if app.wait(for: .runningForeground, timeout: 4) { return }
            photo("verrou-\(nom)")
        }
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
        // Un Mac chargé verrouille parfois l'écran une fois le repos fini : l'app, encore devant, l'a dit elle-même. Une série de plus,
        // écran verrouillé cette fois, en lance un autre.
        if !contenant("Repos terminé", dans: accueil).waitForExistence(timeout: 40) { accueil.buttons["Série faite"].firstMatch.tap() }
        toucherLaFinDuRepos("verrou")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 5), "la séance est à l'écran")
    }

    /// « Série faite » touché sur l'écran verrouillé, le repos fini : la série est comptée et la séance reste affichée (elle
    /// disparaissait : périmée, l'activité était refaite, ce qu'iOS refuse app fermée). La toucher ouvre la séance.
    func testSerieFaiteSurLEcranVerrouille() {
        ouvrir()
        valider()
        verrouiller()
        XCTAssertTrue(contenant("2/15 séries", dans: accueil).waitForExistence(timeout: Self.patience))
        XCTAssertTrue(contenant("Repos terminé", dans: accueil).waitForExistence(timeout: Self.patience))
        attendre(2)
        let faite = accueil.buttons["Série faite"].firstMatch, comptee = contenant("3/15 séries", dans: accueil)
        // Un autre appui seulement si le premier s'est perdu : fait trop tôt, il compte la série suivante, la carte à peine redessinée.
        for _ in 0..<2 {
            faite.tap()
            if comptee.waitForExistence(timeout: Self.patience) { break }
        }
        attendre(2)
        photo("verrou-serie-faite")
        XCTAssertTrue(comptee.exists, "la séance en direct compte la série, et reste là")
        // Le haut de la carte : plus bas, iOS compte l'appui pour « Série faite » (la zone d'un bouton déborde de sa forme).
        ouvrirDuVerrou(contenant("Tirage vertical à la poulie", dans: accueil))
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "toucher la séance en direct ouvre l'app")
        attendre(4)
        photo("verrou-seance-touchee")
        XCTAssertEqual(app.state, .runningForeground, "toucher la séance en direct ouvre l'app, qui reste ouverte")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 5), "la séance est à l'écran")
    }

    /// Deux appuis rapprochés sur « Série faite » : une seule série de plus, même si l'iPhone n'a pas fini de redessiner la carte
    /// (elle montrait encore la série d'avant, trente-cinq secondes après : l'appui était perdu).
    func testDeuxAppuisSurSerieFaite() {
        ouvrir()
        valider()
        verrouiller()
        XCTAssertTrue(contenant("Repos terminé", dans: accueil).waitForExistence(timeout: Self.patience))
        attendre(2)
        accueil.buttons["Série faite"].firstMatch.doubleTap()
        XCTAssertTrue(contenant("3/15 séries", dans: accueil).waitForExistence(timeout: Self.patience), "la série est comptée")
        attendre(6)
        photo("verrou-deux-appuis")
        XCTAssertTrue(contenant("3/15 séries", dans: accueil).exists, "une seule série comptée")
    }

    /// L'écran verrouillé quelques secondes avant la fin du repos : iOS demande encore à l'app s'il faut montrer la notification.
    /// Elle répondait non, la séance étant à l'écran : le repos finissait en silence. Elle arrive toujours.
    func testVerrouillerJusteAvantLaFin() {
        ouvrir()
        for essai in 1...3 {
            valider()
            // (« valider » attend une seconde après l'appui.)
            let fin = Date().addingTimeInterval(14)
            attendre(essai == 1 ? 5 : 8)
            XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
            while app.state == .runningForeground && Date() < fin { attendre(0.2) }
            // Encore devant à la fin du repos : c'est l'app qui a sonné, cet essai ne dit rien.
            if Date() < fin {
                XCTAssertTrue(contenant("Repos terminé", dans: accueil).waitForExistence(timeout: Self.patience), "essai \(essai) : le repos finit en silence")
                photo("verrou-juste-avant-\(essai)")
            }
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
            attendre(1.5)
        }
    }

    /// « Ne pas autoriser », sous la séance en direct : l'app le dit au retour, avec le chemin des réglages. (En dernier dans
    /// l'ordre des noms : le refus vaut pour toute l'app.)
    func testZRefuserLaSeanceEnDirectSeDit() {
        ouvrir()
        verrouiller()
        let refuser = accueil.buttons.matching(NSPredicate(format: "label IN {'Don’t Allow', 'Ne pas autoriser'}")).firstMatch
        XCTAssertTrue(refuser.waitForExistence(timeout: 8), "l'iPhone ne pose pas la question")
        for _ in 0..<3 where refuser.exists {
            refuser.tap()
            attendre(2)
        }
        photo("direct-refuse-verrou")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        let alerte = contenant("Activités en direct coupées", dans: app)
        for _ in 0..<4 where !alerte.waitForExistence(timeout: 3) { app.swipeDown() }
        photo("direct-refuse")
        XCTAssertTrue(alerte.exists, "la séance dit que l'iPhone ne l'affiche pas sur l'écran verrouillé")
    }

    /// Le bouton du côté, deux fois : l'écran s'éteint, puis se rallume sur l'écran verrouillé, où la séance en direct est affichée.
    private func verrouiller() {
        let cote = NSSelectorFromString("pressLockButton")
        XCUIDevice.shared.perform(cote)
        attendre(2)
        XCUIDevice.shared.perform(cote)
        XCTAssertTrue(contenant("Série faite", dans: accueil).waitForExistence(timeout: Self.patience), "la séance en direct n'est pas sur l'écran verrouillé")
        photo("verrou")
    }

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

    /// L'app fermée : toucher la fin du repos la lance (à l'écran du jour, la séance encore en cours), et la séance s'ouvre.
    func testToucherUneFinDeReposAppFermee() {
        ouvrir()
        valider()
        app.terminate()
        toucherLaFinDuRepos("app-fermee")
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 20), "la séance s'ouvre en grand")
        photo("app-fermee-seance")
    }

    /// Ce que l'iPhone coupe se dit pendant la séance et dans ses réglages ; l'essai des réglages arrive.
    func testCeQuiEstCoupeSeDit() {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "notifications-coupees"]
        lancer(app)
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
