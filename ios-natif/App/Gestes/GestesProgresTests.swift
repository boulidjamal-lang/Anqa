import XCTest

/// Progrès, touché par un doigt simulé : la page tient à l'écran, chaque ligne ouvre son détail et chaque détail ses chiffres ; on en
/// revient d'un bouton, d'un glissement ou en retouchant l'onglet ; un bâton touché dit son jour ; la période suit d'un détail à l'autre ;
/// le conseil fait ce qu'il promet.
final class GestesProgresTests: TestAvecLApp {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String, _ repere: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran]
        lancer(app)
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

    /// L'onglet de la barre du bas (le bouton de retour d'un détail porte aussi le nom de la page).
    private func onglet(_ nom: String) -> XCUIElement {
        app.buttons.matching(identifier: nom).allElementsBoundByIndex.max { $0.frame.minY < $1.frame.minY } ?? app.buttons[nom].firstMatch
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

    private func revenir() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        attendre(1)
    }

    /// Tire l'écran depuis son bord gauche.
    private func glisserDuBord() {
        let bord = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.45)).withOffset(CGVector(dx: 2, dy: 0))
        bord.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.45)), withVelocity: .fast, thenHoldForDuration: 0)
        attendre(1.3)
    }

    /// Une ligne d'un détail ouvre sa page, puis on revient.
    private func suivre(_ ligne: String, _ titre: String) {
        let b = bouton(ligne)
        amener(b)
        b.tap()
        XCTAssertTrue(app.navigationBars[titre].waitForExistence(timeout: 6), "« \(ligne) » n'ouvre pas « \(titre) »")
        attendre(1)
        photo("suite-\(titre)")
        revenir()
        XCTAssertTrue(b.waitForExistence(timeout: 5), "le retour de « \(titre) »")
    }

    /// Une ligne d'un détail ouvre une feuille, qu'on referme.
    private func feuille(_ ligne: String, _ titre: String, _ fin: String) {
        let b = bouton(ligne)
        amener(b)
        b.tap()
        XCTAssertTrue(app.navigationBars[titre].waitForExistence(timeout: 8), "« \(ligne) » n'ouvre pas « \(titre) »")
        attendre(1)
        photo("feuille-\(titre)")
        app.navigationBars[titre].buttons[fin].tap()
        attendre(1.5)
    }

    /// Tout se voit sans défiler : le titre à gauche du rond du profil, les quatre lignes, et le conseil au-dessus de la barre.
    func testLaPageTientALEcran() {
        ouvrir("resume", "Où tu en es")
        photo("page")
        let rond = app.buttons["Mon profil"].frame, barre = onglet("Progrès").frame
        XCTAssertFalse(app.navigationBars["Progrès"].exists, "pas de grand titre")
        let titre = contenant("Encore ").frame
        XCTAssertLessThanOrEqual(titre.maxX, rond.minX, "le titre à gauche du rond")
        XCTAssertLessThan(titre.minY, rond.maxY, "sur la même ligne")
        var bas = contenant("Où tu en es").frame.maxY
        for nom in ["Poids, ", "Repas, ", "Force, ", "Cardio, "] {
            let ligne = bouton(nom)
            XCTAssertTrue(ligne.exists && ligne.isHittable, "\(nom) ne se voit pas")
            XCTAssertGreaterThanOrEqual(ligne.frame.minY, bas - 2, "\(nom) à sa place")
            bas = ligne.frame.maxY
        }
        XCTAssertLessThan(bas, barre.minY - 60, "les lignes laissent la place du conseil")
    }

    /// Chaque ligne ouvre son détail, à la place du rond la période ; on revient par le bouton, ou en tirant l'écran depuis le bord.
    func testLesLignesDeProgres() {
        ouvrir("resume", "Où tu en es")
        for (i, nom) in ["Poids", "Repas", "Force", "Cardio"].enumerated() {
            bouton(nom + ", ").tap()
            XCTAssertTrue(app.navigationBars[nom].waitForExistence(timeout: 6), "\(nom) ne s'ouvre pas")
            attendre(1)
            photo("detail-\(nom)")
            XCTAssertTrue(bouton("Période analysée").isHittable, "la période, en haut")
            XCTAssertFalse(app.buttons["Mon profil"].exists, "le rond lui laisse sa place")
            if i % 2 == 0 { revenir() } else { glisserDuBord() }
            XCTAssertTrue(contenant("Où tu en es").waitForExistence(timeout: 5) && !app.navigationBars[nom].exists, "de retour sur la page, depuis \(nom)")
            XCTAssertTrue(app.buttons["Mon profil"].waitForExistence(timeout: 3) && app.buttons["Mon profil"].isHittable, "le rond revient")
        }
        // Le doigt qui glisse sur une ligne ne l'ouvre pas.
        let force = bouton("Force, ").coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        force.press(forDuration: 0.05, thenDragTo: force.withOffset(CGVector(dx: -150, dy: 0)))
        attendre(1)
        XCTAssertTrue(contenant("Où tu en es").exists && !app.navigationBars["Force"].exists, "un glissement n'ouvre rien")
        // « Progrès » retouché dans la barre ramène à la page.
        bouton("Repas, ").tap()
        XCTAssertTrue(app.navigationBars["Repas"].waitForExistence(timeout: 6))
        amener(bouton("Glucides et lipides"))
        bouton("Glucides et lipides").tap()
        XCTAssertTrue(app.navigationBars["Macros"].waitForExistence(timeout: 6))
        onglet("Progrès").tap()
        attendre(1.2)
        XCTAssertTrue(contenant("Où tu en es").isHittable && !app.navigationBars["Macros"].exists, "l'onglet retouché rend la page")
    }

    /// Un bâton touché dit son jour et reste ; touché encore, il s'efface. Une pesée aussi.
    func testUnBatonTouche() {
        ouvrir("nutrition", "Ce que tu as mangé")
        let batons = contenant("Ce que tu as mangé")
        XCTAssertEqual(batons.value as? String ?? "", "")
        let place = batons.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.6))
        place.tap()
        attendre(0.8)
        photo("baton-touche")
        let dit = batons.value as? String ?? ""
        XCTAssertTrue(dit.contains("kcal") && dit.contains("déc."), "le bâton dit son jour : « \(dit) »")
        attendre(1.5)
        XCTAssertEqual(batons.value as? String, dit, "et reste")
        place.tap()
        attendre(0.8)
        XCTAssertEqual(batons.value as? String ?? "", "", "touché encore, il s'efface")
        ouvrir("corps", "Ta courbe de poids")
        let courbe = contenant("Ta courbe de poids")
        courbe.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).tap()
        attendre(0.8)
        photo("pesee-touchee")
        XCTAssertTrue((courbe.value as? String ?? "").contains("kg"), "la pesée dit son jour : « \(courbe.value as? String ?? "") »")
    }

    /// La période choisie dans un détail vaut dans les autres, et ses jours se choisissent à la main.
    func testLaPeriodeSuit() {
        ouvrir("corps", "Période analysée")
        func choisir(_ nom: String) {
            bouton("Période analysée").tap()
            let choix = app.buttons[nom]
            XCTAssertTrue(choix.waitForExistence(timeout: 5), "le choix « \(nom) » ne vient pas")
            choix.tap()
            attendre(1.2)
        }
        choisir("7 jours")
        XCTAssertTrue(contenant("Période analysée : 7 jours").waitForExistence(timeout: 5))
        photo("periode-7-jours")
        revenir()
        bouton("Cardio, ").tap()
        XCTAssertTrue(contenant("Période analysée : 7 jours").waitForExistence(timeout: 6), "elle suit dans le cardio")
        choisir("3 mois")
        photo("periode-3-mois")
        amener(bouton("Tous les chiffres"))
        bouton("Tous les chiffres").tap()
        XCTAssertTrue(app.navigationBars["Tes minutes"].waitForExistence(timeout: 6))
        XCTAssertTrue(contenant("Période analysée : 3 mois").exists, "et dans ses chiffres")
        revenir()
        app.swipeDown()
        choisir("Perso")
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 5), "les jours se choisissent")
        photo("periode-perso")
        choisir("30 jours")
        XCTAssertFalse(app.datePickers.firstMatch.exists)
    }

    /// Ce qu'ouvrent le détail du poids et celui des repas.
    func testLesSuitesDuPoidsEtDesRepas() {
        ouvrir("corps", "Période analysée")
        feuille("Ton objectif", "Poids visé", "Annuler")
        feuille("Tes pesées", "Tes pesées", "Fermer")
        suivre("Masse grasse et muscle", "Gras et muscle")
        suivre("Tour de taille et mensurations", "Mensurations")
        feuille("Photos avant / après", "Photos de progression", "Terminé")
        ouvrir("nutrition", "Période analysée")
        suivre("Protéines, ", "Protéines")
        suivre("Eau, ", "Eau")
        suivre("Glucides et lipides", "Macros")
        suivre("Tes aliments les plus mangés", "Tes aliments")
        suivre("Ta régularité", "Ta régularité")
        feuille("Ce que tu dépenses vraiment", "Ta maintenance réelle", "Fermer")
        suivre("Tous les chiffres", "Chiffres")
    }

    /// Ce qu'ouvrent le détail de la force et celui du cardio.
    func testLesSuitesDeLaForceEtDuCardio() {
        ouvrir("muscu", "Période analysée")
        suivre("Développé couché", "Progression")
        let corps = contenant("Corps vu de")
        amener(corps)
        corps.tap()
        XCTAssertTrue(app.navigationBars["Tes muscles"].waitForExistence(timeout: 6), "le corps ouvre les muscles")
        attendre(1)
        photo("suite-Tes muscles")
        XCTAssertFalse(bouton("Période analysée").exists, "sans période : ils disent la semaine")
        revenir()
        suivre("Tes records", "Tes records")
        suivre("Ton niveau de force", "Niveau de force")
        suivre("Progression par exercice", "Progression")
        suivre("Tes séances", "Tes séances")
        ouvrir("activite", "Période analysée")
        suivre("Pas, ", "Tes pas")
        suivre("Allure et records", "Allure")
        suivre("Tous les chiffres", "Tes minutes")
    }

    /// « Vérifier » ouvre Jour sur le repas étonnant, son jour au milieu de la roulette. Comme en vrai, l'app s'est ouverte sur Jour, à
    /// aujourd'hui, avant Progrès ; et une fois sans (une notification ouvre l'app ailleurs).
    func testVerifierUnRepasOuvreSonJour() {
        for (ecran, jour, dejaOuvert) in [("progres-enorme", 5, true), ("progres-lointain", 25, true), ("progres-enorme", 5, false)] {
            let cas = "\(ecran)\(dejaOuvert ? "" : "-premier-ecran")"
            ouvrir(ecran, "Un repas m'étonne")
            if dejaOuvert {
                onglet("Jour").tap()
                XCTAssertTrue(bouton("Petit-déjeuner").waitForExistence(timeout: 6))
                attendre(1)
                onglet("Progrès").tap()
                XCTAssertTrue(contenant("Un repas m'étonne").waitForExistence(timeout: 6))
            }
            app.buttons["Vérifier"].firstMatch.tap()
            XCTAssertTrue(bouton("Déjeuner, 25").waitForExistence(timeout: 8), "\(cas) : le jour du repas")
            attendre(1.5)
            photo("verifier-\(cas)")
            XCTAssertTrue(onglet("Jour").isSelected)
            let rond = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(jour) :")).firstMatch
            XCTAssertTrue(rond.waitForExistence(timeout: 3), "\(cas) : le \(jour) n'est pas dans la roulette")
            XCTAssertEqual(rond.frame.midX, app.frame.midX, accuracy: 4, "\(cas) : le \(jour) au milieu de la roulette")
        }
    }

    /// Au premier passage sur un onglet, la page arrive sur le fond de l'app : elle passait par un écran blanc, et grandissait depuis un coin.
    func testLePremierPassageSurUnOnglet() {
        for (ecran, repere, nom) in [("repas", "Palier", "Séance"), ("repas", "Palier", "Progrès"), ("progres-enorme", "Un repas m'étonne", "Jour")] {
            ouvrir(ecran, repere)
            let largeur = app.frame.width
            let vues = photosPendant { onglet(nom).tap(); attendre(0.5) }
            // Le bleu le plus fort du bord gauche, à trois hauteurs : 219 sur le fond clair de l'app, 255 sur du blanc.
            let hauteurs: [CGFloat] = [335, 480, 620]
            let bords: [Int] = vues.map { vue in
                hauteurs.map { couleur(vue, CGPoint(x: 3, y: $0), largeur)[2] }.max() ?? 255
            }
            print("ONGLET|\(nom)|\(bords)")
            if let pire = bords.indices.max(by: { bords[$0] < bords[$1] }) {
                let piece = XCTAttachment(screenshot: vues[pire])
                piece.name = "onglet-\(nom)"
                piece.lifetime = .keepAlways
                add(piece)
            }
            XCTAssertGreaterThan(vues.count, 3)
            XCTAssertLessThan(bords.max() ?? 255, 236, "\(nom) passe par un écran blanc")
            XCTAssertTrue(onglet(nom).isSelected)
        }
    }

    /// Le bouton du conseil, dans chaque cas, ouvre ce qu'il dit.
    func testLeConseilFaitCeQuIlDit() {
        ouvrir("progres-rien", "Commence par te peser")
        photo("conseil-peser")
        app.buttons["Me peser"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Pesée du jour"].waitForExistence(timeout: 6), "la pesée")
        ouvrir("progres-autre", "Cette pesée m'étonne")
        photo("conseil-pesees")
        app.buttons["Vérifier"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Tes pesées"].waitForExistence(timeout: 6), "la liste des pesées")
        ouvrir("progres-mince", "Passe en maintien")
        photo("conseil-objectif")
        app.buttons["Changer"].firstMatch.tap()
        let objectif = contenant("Objectif actuel")
        XCTAssertTrue(objectif.waitForExistence(timeout: 6), "le profil")
        attendre(1.5)
        photo("conseil-objectif-profil")
        let cadre = objectif.frame
        XCTAssertTrue(cadre.minY > 100 && cadre.maxY < app.frame.maxY - 60, "sur l'objectif, à l'écran : \(cadre)")
        ouvrir("progres-sansbut", "Choisis ton but")
        app.buttons["Choisir"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Poids visé"].waitForExistence(timeout: 6), "le poids visé")
        ouvrir("progres-vite", "Mange un peu plus")
        photo("conseil-idees")
        app.buttons["Des idées"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Hector"].waitForExistence(timeout: 8), "la conversation")
        XCTAssertTrue(contenant("Quelle collation").waitForExistence(timeout: 5), "la question est partie toute seule")
        attendre(1.5)
        photo("conseil-idees-hector")
    }
}
