import XCTest

/// Ce qu'on tape, ce qu'on corrige et ce qu'on atteint d'un geste, touchés par un doigt simulé sur le compte de démonstration : une
/// saisie ne se perd pas, une pesée s'efface, un aliment change de repas, une séance finie se corrige, l'appui long ouvre ses raccourcis.
final class SaisiesTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String, _ repere: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran]
        app.launch()
        XCTAssertTrue(contenant(repere).waitForExistence(timeout: 90), "l'écran « \(ecran) » ne s'ouvre pas")
        attendre(2)
    }

    private func attendre(_ secondes: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(secondes)) }

    private func contenant(_ texte: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch
    }

    private func bouton(_ texte: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", texte)).firstMatch
    }

    private func champ(_ libelle: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "label CONTAINS %@", libelle)).firstMatch
    }

    private func photo(_ nom: String) {
        let piece = XCTAttachment(screenshot: app.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    private func amener(_ e: XCUIElement) {
        for _ in 0..<10 where !e.exists || !e.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.exists, "introuvable : \(e)")
        if e.frame.midY > app.frame.height - 190 { app.swipeUp(velocity: .slow) }
    }

    /// Touche un champ et tape, comme un doigt : iOS peut mettre une seconde à sortir le clavier.
    private func taper(_ texte: String, dans champ: XCUIElement) {
        champ.tap()
        attendre(0.8)
        if !app.keyboards.firstMatch.exists { champ.tap(); attendre(1) }
        champ.typeText(texte)
        attendre(0.4)
    }

    /// Tire une feuille vers le bas, par sa barre de titre.
    private func tirer(_ barre: XCUIElement) {
        let prise = barre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        prise.press(forDuration: 0.05, thenDragTo: prise.withOffset(CGVector(dx: 0, dy: 620)), withVelocity: .fast, thenHoldForDuration: 0)
        attendre(1.2)
    }

    /// Une feuille où l'on a tapé : la glisser vers le bas demande, « Continuer » garde tout, « Abandonner » la ferme.
    func testUneSaisieNeSePerdPas() {
        ouvrir("mesures", "Composition (corps entier)")
        let feuille = app.navigationBars["Mesures"], poids = app.textFields.firstMatch
        taper("72", dans: poids)
        XCTAssertEqual(poids.value as? String, "72", "le nouveau nombre remplace l'ancien")
        photo("garde-tapee")
        tirer(feuille)
        XCTAssertTrue(app.alerts["Abandonner ta saisie ?"].waitForExistence(timeout: 5), "la question ne vient pas")
        photo("garde-question")
        app.alerts.buttons["Continuer"].tap()
        attendre(1)
        XCTAssertTrue(feuille.exists)
        XCTAssertEqual(poids.value as? String, "72", "ce qui était tapé est toujours là")
        app.buttons["Annuler"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Abandonner ta saisie ?"].waitForExistence(timeout: 5), "« Annuler » demande aussi")
        app.alerts.buttons["Abandonner"].tap()
        attendre(1.5)
        XCTAssertFalse(feuille.exists, "la feuille est fermée")
        photo("garde-fermee")
    }

    /// La même feuille, rien de tapé : elle glisse et se ferme, sans question.
    func testUneFeuilleIntacteSeFermeEnGlissant() {
        ouvrir("mesures", "Composition (corps entier)")
        let feuille = app.navigationBars["Mesures"]
        tirer(feuille)
        attendre(0.8)
        XCTAssertFalse(app.alerts.firstMatch.exists, "aucune question")
        XCTAssertFalse(feuille.exists, "la feuille est fermée")
    }

    /// Un aliment noté : la quantité se remplace d'un toucher, et il change de repas.
    func testCorrigerUnAliment() {
        ouvrir("quantite", "Enregistrer")
        let quantite = champ("Quantité").exists ? champ("Quantité") : app.textFields.firstMatch
        taper("200", dans: quantite)
        XCTAssertEqual(quantite.value as? String, "200")
        XCTAssertTrue(contenant("260").exists, "les calories suivent")
        photo("aliment-quantite")
        let repas = bouton("Repas")
        amener(repas)
        repas.tap()
        attendre(1)
        app.buttons["Dîner"].firstMatch.tap()
        attendre(0.8)
        photo("aliment-repas")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(1.5)
        photo("aliment-deplace")
        XCTAssertTrue(bouton("Dîner, 260").waitForExistence(timeout: 5), "il est passé au dîner")
    }

    /// L'appui long sur un aliment : « Déplacer vers ».
    func testDeplacerUnAlimentParLAppuiLong() {
        // Le petit-déjeuner s'ouvre tout seul.
        ouvrir("repas-liste", "Banane")
        let ligne = bouton("Banane")
        amener(ligne)
        ligne.press(forDuration: 1.2)
        let deplacer = app.buttons["Déplacer vers"]
        XCTAssertTrue(deplacer.waitForExistence(timeout: 5), "le menu ne s'ouvre pas")
        attendre(0.8)
        photo("deplacer-menu")
        deplacer.tap()
        attendre(1)
        photo("deplacer-repas")
        app.buttons["Dîner"].firstMatch.tap()
        attendre(1.5)
        photo("deplacer-fait")
        // 120 g de banane : 107 kcal, seules au dîner.
        let diner = bouton("Dîner, 107 kcal")
        for _ in 0..<5 where !diner.exists { app.swipeDown(velocity: .slow) }
        photo("deplacer-diner")
        XCTAssertTrue(diner.exists, "la banane est au dîner")
    }

    /// Une pesée s'efface de la liste, après confirmation.
    func testEffacerUnePesee() {
        ouvrir("pesees", "Tes pesées")
        // Il y a trois jours : la balance avait aussi donné la masse grasse.
        let pesee = app.buttons.matching(NSPredicate(format: "label CONTAINS '5 déc.' AND label CONTAINS 'kg'")).firstMatch
        XCTAssertTrue(pesee.waitForExistence(timeout: 5), "la pesée du 5 décembre")
        photo("pesees-liste")
        pesee.swipeLeft(velocity: .slow)
        attendre(0.8)
        photo("pesees-glissee")
        app.buttons["Effacer"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Effacer cette pesée ?"].waitForExistence(timeout: 5), "la question ne vient pas")
        photo("pesees-question")
        app.alerts.buttons["Effacer"].tap()
        attendre(1.5)
        photo("pesees-apres")
        XCTAssertFalse(pesee.exists, "la pesée est toujours là")
        // En toucher une autre : la corriger.
        let autre = app.buttons.matching(NSPredicate(format: "label CONTAINS '2 déc.' AND label CONTAINS 'kg'")).firstMatch
        autre.tap()
        XCTAssertTrue(app.navigationBars["Pesée du jour"].waitForExistence(timeout: 5), "la correction ne s'ouvre pas")
        let poids = app.textFields.firstMatch
        taper("73", dans: poids)
        photo("pesees-correction")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(1.5)
        XCTAssertTrue(autre.label.contains("73\u{a0}kg"), "la pesée est corrigée : \(autre.label)")
        photo("pesees-corrigee")
    }

    /// Une séance finie se corrige : une série de plus, et le bilan de la séance suit.
    func testCorrigerUneSeanceFinie() {
        ouvrir("passee", "Volume total")
        let volume = contenant("Volume total").label
        app.buttons["Corriger"].tap()
        XCTAssertTrue(app.navigationBars["Corriger la séance"].waitForExistence(timeout: 8), "la correction ne s'ouvre pas")
        attendre(1)
        let reps = champ("Répétitions de la série 1")
        amener(reps)
        taper("15", dans: reps)
        XCTAssertEqual(reps.value as? String, "15")
        photo("correction-tapee")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(2)
        photo("correction-faite")
        XCTAssertFalse(app.navigationBars["Corriger la séance"].exists)
        XCTAssertNotEqual(contenant("Volume total").label, volume, "le volume suit la correction")
    }

    /// Une séance oubliée, notée après coup, avec les dernières charges de son programme : elle rejoint l'historique.
    func testNoterUneSeanceDejaFaite() {
        ouvrir("seance", "Séance du jour")
        amener(bouton("Séances passées"))
        let avant = bouton("Séances passées").label
        ouvrir("seance-deja-faite", "Séance déjà faite")
        photo("deja-faite")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(2)
        XCTAssertFalse(app.navigationBars["Séance déjà faite"].exists, "la séance n'est pas enregistrée")
        amener(bouton("Séances passées"))
        photo("deja-faite-apres")
        XCTAssertNotEqual(bouton("Séances passées").label, avant, "l'historique compte la séance")
    }

    /// L'appui long sur le + de la barre : la pesée, un repas, le scan, une séance, du cardio, de n'importe quel onglet.
    func testLAppuiLongSurLePlus() {
        ouvrir("corps", "Période analysée")
        let plus = app.buttons["Ajouter une mesure ou un bilan"]
        plus.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Me peser"].waitForExistence(timeout: 5), "le menu ne s'ouvre pas")
        attendre(0.8)
        photo("plus-long")
        for nom in ["Ajouter un repas", "Scanner un produit", "Faire une séance", "Noter du cardio"] { XCTAssertTrue(app.buttons[nom].exists, nom) }
        app.buttons["Me peser"].tap()
        XCTAssertTrue(app.navigationBars["Pesée du jour"].waitForExistence(timeout: 8), "la pesée ne s'ouvre pas")
        photo("plus-long-pesee")
        app.buttons["Annuler"].firstMatch.tap()
        attendre(1.5)
        plus.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Noter du cardio"].waitForExistence(timeout: 5))
        attendre(0.8)
        app.buttons["Noter du cardio"].tap()
        XCTAssertTrue(app.navigationBars["Séance cardio"].waitForExistence(timeout: 8), "le cardio s'ouvre, dans Séance")
        photo("plus-long-cardio")
    }

    /// L'appui long sur l'icône de l'app : « Me peser » ouvre la pesée.
    func testLIconeDeLApp() {
        ouvrir("repas", "Tes repas du jour")
        XCUIDevice.shared.press(.home)
        attendre(2)
        let accueil = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let icone = accueil.icons["Askēsis"].firstMatch
        for _ in 0..<4 where !icone.exists || !icone.isHittable { accueil.swipeLeft(); attendre(1) }
        XCTAssertTrue(icone.exists && icone.isHittable, "l'icône n'est pas à l'écran")
        icone.press(forDuration: 1.4)
        let peser = accueil.buttons.matching(NSPredicate(format: "label CONTAINS 'Me peser'")).firstMatch
        XCTAssertTrue(peser.waitForExistence(timeout: 6), "les actions de l'icône")
        attendre(0.8)
        let piece = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        piece.name = "icone-actions"
        piece.lifetime = .keepAlways
        add(piece)
        peser.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertTrue(app.navigationBars["Pesée du jour"].waitForExistence(timeout: 10), "la pesée ne s'ouvre pas")
        photo("icone-pesee")
    }

    /// Une recette cuite pour plusieurs : ma part au poids, sur le poids du plat fini.
    func testUneRecetteAuPoids() {
        ouvrir("fiche-recette", "En portions")
        photo("recette-portions")
        app.buttons["Au poids"].firstMatch.tap()
        attendre(1)
        let part = champ("Ma part"), plat = champ("Le plat fini")
        XCTAssertTrue(part.waitForExistence(timeout: 5) && plat.exists, "les deux poids")
        taper("300", dans: part)
        taper("1200", dans: plat)
        photo("recette-poids")
        XCTAssertTrue(contenant("Ta part : 25 % du plat").exists, "un quart du plat")
        app.buttons["OK"].firstMatch.tap()
        attendre(0.8)
        let ajouter = bouton("Ajouter 300")
        XCTAssertTrue(ajouter.exists && ajouter.isEnabled)
        photo("recette-poids-pied")
        ajouter.tap()
        attendre(2)
        photo("recette-ajoutee")
        XCTAssertFalse(contenant("Le plat fini").exists, "ajoutée, la fiche se ferme")
    }

    /// Ce qu'une photo ne montre pas : l'huile de cuisson, d'un toucher.
    func testUnOubliSAjoute() {
        ouvrir("analyse-apple", "Sauce curry")
        let huile = bouton("Ajouter Huile d'olive")
        amener(huile)
        photo("oubli-propose")
        huile.tap()
        attendre(1.2)
        photo("oubli-ajoute")
        XCTAssertFalse(huile.exists, "la pastille s'en va")
        let quantite = champ("Quantité de Huile d'olive")
        for _ in 0..<4 where !quantite.exists { app.swipeDown(velocity: .slow) }
        XCTAssertEqual(quantite.value as? String, "10", "une cuillère à soupe, dans la liste")
    }
}
