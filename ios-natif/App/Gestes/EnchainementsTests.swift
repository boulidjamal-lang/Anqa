import XCTest

/// Les boutons qui ferment une fenêtre et en ouvrent une autre, et ceux qui gardent ce qu'on vient de taper, touchés par un
/// doigt simulé sur le compte de démonstration : chacun a déjà été fautif.
final class EnchainementsTests: TestAvecLApp {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String, _ repere: String) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran]
        lancer(app)
        // Musculation ou Cardio : le choix est gardé d'une ouverture à l'autre, et un test d'avant a pu finir sur Cardio.
        if ecran == "seance" {
            let muscu = app.buttons["Musculation"].firstMatch
            if muscu.waitForExistence(timeout: 90), !muscu.isSelected { muscu.tap() }
        }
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

    private func photo(_ nom: String) {
        let piece = XCTAttachment(screenshot: app.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    /// Fait défiler jusqu'à pouvoir toucher.
    private func amener(_ e: XCUIElement) {
        for _ in 0..<10 where !e.exists || !e.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.exists, "introuvable : \(e)")
        // Juste un coin qui dépasse de la barre d'onglets ou d'un bandeau : personne ne toucherait là, un cran de plus.
        if e.frame.midY > app.frame.height - 190 { app.swipeUp(velocity: .slow) }
    }

    /// Met `e` au milieu de l'écran, loin de la rangée du haut et de la barre d'onglets : le doigt glisse dans la marge de
    /// gauche, où rien ne se touche, et s'arrête avant de lâcher (la page ne garde pas d'élan).
    private func centrer(_ e: XCUIElement) {
        for _ in 0..<5 {
            let ecart = e.frame.midY - app.frame.midY
            guard abs(ecart) > 40 else { return }
            let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: ecart > 0 ? 0.7 : 0.3))
            depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -max(-300, min(300, ecart)))), withVelocity: .slow, thenHoldForDuration: 0.3)
            attendre(0.6)
        }
    }

    private func vider(_ champ: XCUIElement, puis texte: String) {
        champ.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        attendre(0.8)
        champ.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + texte)
        attendre(0.5)
    }

    /// Une séance en cours, réduite : l'onglet Séance dessous.
    private func seanceReduite() {
        ouvrir("encours", "Développé couché avec barre")
        app.buttons["Réduire la séance"].tap()
        XCTAssertTrue(contenant("Reprendre").waitForExistence(timeout: 5))
        attendre(1)
    }

    private var enGrand: Bool { app.buttons["Réduire la séance"].exists }

    /// Supprimer une séance passée pose sa question, et ne rouvre pas celle en cours.
    func testSupprimerUneSeancePassee() {
        seanceReduite()
        // La liste des séances passées est repliée au départ.
        let passees = bouton("Séances passées")
        amener(passees)
        passees.tap()
        attendre(1)
        let ligne = bouton("5 exercices · 15 séries · 62 min")
        amener(ligne)
        ligne.tap()
        attendre(1)
        let supprimer = app.buttons["Supprimer cette séance"]
        amener(supprimer)
        supprimer.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "la question ne vient pas")
        photo("supprimer-question")
        XCTAssertTrue(app.alerts.firstMatch.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Supprimer définitivement'")).firstMatch.exists)
        app.alerts.buttons["Supprimer"].tap()
        attendre(2)
        photo("supprimer-apres")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertFalse(enGrand, "la séance en cours ne s'ouvre pas")
    }

    /// Un programme lancé pendant une séance : la question d'abord ; « Annuler » ne change rien, « Démarrer » ouvre la nouvelle.
    func testCommencerPendantUneSeance() {
        seanceReduite()
        for reponse in ["Annuler", "Démarrer la nouvelle"] {
            let programme = bouton("Dernière : jeu. 3 déc.")
            amener(programme)
            programme.tap()
            let commencer = app.buttons["Commencer la séance"]
            XCTAssertTrue(commencer.waitForExistence(timeout: 5))
            attendre(0.7)
            commencer.tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "la question ne vient pas")
            photo("commencer-question")
            app.alerts.buttons[reponse].tap()
            attendre(2)
            photo("commencer-" + (reponse == "Annuler" ? "annuler" : "nouvelle"))
            XCTAssertEqual(enGrand, reponse != "Annuler")
        }
        XCTAssertFalse(contenant("Développé couché avec barre").exists, "c'est la nouvelle séance")
    }

    /// Écrit dans un champ dont le clavier s'ouvre seul. Quand le test bloque l'app plusieurs secondes (un Mac à bout de souffle),
    /// iOS retire le clavier : un toucher le rend, comme le ferait un doigt.
    private func taper(_ texte: String, dans champ: XCUIElement) {
        if !app.keyboards.firstMatch.exists {
            champ.tap()
            attendre(1)
        }
        champ.typeText(texte)
    }

    /// Un tempo illisible : la feuille le dit et reste ouverte ; corrigé, il est pris.
    func testUnTempoIllisible() {
        ouvrir("edition", "Développé couché avec barre")
        let tempo = app.buttons["Tempo"].firstMatch
        amener(tempo)
        tempo.tap()
        let champ = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS '3010'")).firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 5))
        attendre(1)
        taper("3", dans: champ)
        app.buttons["OK"].firstMatch.tap()
        attendre(1)
        photo("tempo-refus")
        XCTAssertTrue(contenant("Le tempo s'écrit avec 4 caractères").exists, "pourquoi il est refusé")
        XCTAssertTrue(champ.exists, "la feuille reste ouverte")
        taper("010", dans: champ)
        app.buttons["OK"].firstMatch.tap()
        attendre(1.5)
        photo("tempo-pris")
        XCTAssertFalse(champ.exists)
        XCTAssertTrue(app.buttons["3010"].firstMatch.exists)
    }

    /// Le poids tapé dans l'analyse d'un repas est celui qui s'ajoute, même sans fermer le clavier.
    func testLePoidsTapeDansLAnalyse() {
        ouvrir("analyse", "Ingrédients de la recette")
        let champ = app.textFields.matching(NSPredicate(format: "label BEGINSWITH 'Quantité de'")).firstMatch
        amener(champ)
        vider(champ, puis: "321")
        XCTAssertEqual(champ.value as? String, "321")
        photo("analyse-poids")
        XCTAssertFalse(app.buttons["OK"].firstMatch.frame.intersects(app.buttons["Créer la recette et l'ajouter"].frame), "le « OK » du clavier ne couvre pas le gros bouton")
        // Le total suit la frappe (715 kcal avec 224 g de riz), et c'est lui qui part au repas.
        guard let total = (836...846).map(String.init).first(where: { app.staticTexts[$0].exists }) else { return XCTFail("le total ne suit pas le poids tapé") }
        app.buttons["Créer la recette et l'ajouter"].tap()
        attendre(2.5)
        let note = contenant(total)
        for _ in 0..<8 where !note.exists { app.swipeUp(velocity: .slow) }
        photo("analyse-ajoute")
        XCTAssertTrue(note.exists, "noté avec le poids tapé")
    }

    /// Un incrément tapé puis « Fermer » : gardé à la réouverture.
    func testUnReglageTapeEstGarde() {
        ouvrir("reglages-seance", "Réglages musculation")
        let champ = app.textFields.matching(NSPredicate(format: "label BEGINSWITH 'Incrément'")).firstMatch
        amener(champ)
        let nom = champ.label
        vider(champ, puis: "7,5")
        photo("reglage-tape")
        app.buttons["Fermer"].tap()
        attendre(1.5)
        app.buttons["Réglages musculation"].tap()
        attendre(1.5)
        let relu = app.textFields[nom]
        amener(relu)
        photo("reglage-relu")
        XCTAssertEqual(relu.value as? String, "7,5")
    }

    /// Un nom autour du corps : « Pectoraux : 6,5 séries en 7 jours, … ».
    private func muscle(_ nom: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", nom + " : ")).firstMatch
    }

    /// Le doigt posé sur le corps de « Ta semaine » : vers le haut, la page défile ; de côté, rien ne s'ouvre ; touché, il ouvre le
    /// détail dans Progrès.
    func testLeCorpsNeBloquePasLaPage() {
        ouvrir("seance", "Séance du jour")
        let corps = contenant("Corps vu de")
        XCTAssertTrue(corps.waitForExistence(timeout: 5))
        centrer(corps)
        photo("corps-au-milieu")
        XCTAssertLessThan(corps.frame.height, app.frame.height / 4, "il ne prend plus tout l'écran")
        let noms = app.buttons.matching(NSPredicate(format: "label CONTAINS 'en 7 jours, '")).allElementsBoundByIndex
        XCTAssertEqual(noms.filter { $0.frame.maxX < corps.frame.minX }.count, 3, "trois muscles à gauche")
        XCTAssertEqual(noms.filter { $0.frame.minX > corps.frame.maxX }.count, 3, "trois à droite")
        let avant = corps.frame.minY
        let doigt = corps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        doigt.press(forDuration: 0.05, thenDragTo: doigt.withOffset(CGVector(dx: 0, dy: -170)))
        attendre(1.5)
        photo("corps-defile")
        XCTAssertLessThan(corps.frame.minY, avant - 80, "la page défile")
        XCTAssertTrue(app.buttons["Séance"].firstMatch.isSelected, "sans rien ouvrir")
        centrer(corps)
        let cote = corps.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        cote.press(forDuration: 0.05, thenDragTo: cote.withOffset(CGVector(dx: -110, dy: 0)))
        attendre(1.5)
        XCTAssertTrue(app.buttons["Séance"].firstMatch.isSelected, "de côté non plus")
        corps.tap()
        XCTAssertTrue(app.navigationBars["Force"].waitForExistence(timeout: 8), "touché, il ouvre Progrès, sur la force")
        attendre(1.5)
        photo("corps-ouvre-progres")
        XCTAssertTrue(contenant("Tes muscles cette semaine").exists, "le même corps, dans son détail")
    }

    /// Le bonhomme à l'encre fait son geste, en séance comme dans la fiche de l'exercice : l'image change sans arrêt et ne disparaît jamais.
    func testLeBonhommeFaitSonGeste() {
        for ecran in ["encours-geste", "consignes-geste"] {
            ouvrir(ecran, "Le geste : ")
            let geste = contenant("Le geste : ")
            let images = (0..<8).map { _ -> [Double] in
                attendre(0.2)
                return gris(geste.screenshot().image)
            }
            photo("bonhomme-\(ecran)")
            for (i, image) in images.enumerated() {
                let moyenne: Double = image.reduce(0, +) / Double(image.count)
                let relief = ecartMoyen(image, [Double](repeating: moyenne, count: image.count))
                XCTAssertGreaterThan(relief, 8, "\(ecran) : rien à l'écran, image \(i)")
            }
            let ecarts: [Double] = (1..<images.count).map { ecartMoyen(images[$0 - 1], images[$0]) }
            XCTAssertGreaterThan(ecarts.filter { $0 > 0.3 }.count, 2, "\(ecran) : le bonhomme ne bouge pas (\(ecarts))")
        }
    }

    /// De combien deux images en tout petit diffèrent, en moyenne. (Une boucle : écrit d'un trait, Xcode 26 renonçait à compiler.)
    private func ecartMoyen(_ a: [Double], _ b: [Double]) -> Double {
        var total = 0.0
        for i in a.indices { total += abs(a[i] - b[i]) }
        return total / Double(a.count)
    }

    /// Une image en tout petit, en gris (0 à 255) : de quoi voir si elle change.
    private func gris(_ image: UIImage, cote: Int = 96) -> [Double] {
        var octets = [UInt8](repeating: 0, count: cote * cote)
        octets.withUnsafeMutableBytes { tampon in
            guard let dessin = image.cgImage, let toile = CGContext(data: tampon.baseAddress, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: cote,
                                                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            toile.interpolationQuality = .medium
            toile.draw(dessin, in: CGRect(x: 0, y: 0, width: cote, height: cote))
        }
        return octets.map(Double.init)
    }

    /// En séance, les muscles du programme ont leur nom autour du corps, chacun de son côté ; un nom touché ouvre la liste de tous.
    func testLesMusclesDeLaSeanceAutourDuCorps() {
        ouvrir("encours-tout", "Développé couché avec barre")
        let corps = contenant("Corps vu de")
        XCTAssertTrue(corps.waitForExistence(timeout: 5))
        // Sous la liste des exercices ; au milieu, loin du bouton « Terminer ».
        centrer(corps)
        attendre(2)
        photo("planche")
        for nom in ["Épaules", "Pectoraux", "Biceps"] { XCTAssertLessThan(muscle(nom).frame.maxX, corps.frame.minX, "\(nom) à gauche") }
        for nom in ["Triceps", "Dos"] { XCTAssertGreaterThan(muscle(nom).frame.minX, corps.frame.maxX, "\(nom) à droite") }
        XCTAssertLessThan(muscle("Épaules").frame.maxY, muscle("Biceps").frame.minY, "l'un sous l'autre")
        let liste = app.navigationBars["Tes muscles sur 7 jours"]
        for (nom, e) in [("un muscle", muscle("Pectoraux")), ("le corps", corps), ("les autres", bouton("autres muscles"))] {
            e.tap()
            XCTAssertTrue(liste.waitForExistence(timeout: 5), "toucher \(nom) n'ouvre pas la liste")
            attendre(1)
            if nom == "un muscle" { photo("planche-liste") }
            liste.buttons["Fermer"].tap()
            attendre(1)
            XCTAssertFalse(liste.exists)
        }
    }

    /// Pendant une séance, l'onglet n'en propose aucune autre : ni la prochaine, ni une séance vide.
    func testPasDAutreSeancePendantUneSeance() {
        seanceReduite()
        photo("onglet-pendant-la-seance")
        for titre in ["Séance du jour", "Prochaine séance", "Commencer Haut du corps"] { XCTAssertFalse(contenant(titre).exists, titre) }
        XCTAssertTrue(contenant("Ta semaine").exists)
        amener(bouton("Nouveau programme"))
        XCTAssertFalse(contenant("Séance vide").exists, "Séance vide")
        photo("onglet-pendant-la-seance-bas")
    }

    /// Le coach réécrit son message quand un chiffre change : les boutons du dessous ne bougent pas.
    func testLeCoachNeFaitRienBouger() {
        ouvrir("repas", "Hector")
        let plus = app.buttons["Ajouter 250 ml"]
        amener(plus)
        attendre(1.5)
        let avant = plus.frame.minY
        for _ in 0..<4 {
            plus.tap()
            attendre(0.6)
            XCTAssertEqual(plus.frame.minY, avant, accuracy: 3)
        }
        attendre(4)
        photo("coach-eau")
        XCTAssertEqual(plus.frame.minY, avant, accuracy: 3, "le bouton est resté sous le doigt")
        XCTAssertEqual(litres(contenant("Eau bue : ").label), 1, accuracy: 0.001)
    }

    /// La carte d'Hector reste basse ; toucher son message ouvre l'analyse entière, la bulle ronde ouvre la conversation.
    func testLaCarteDHectorResteBasse() {
        ouvrir("repas", "Hector")
        let message = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hector, ton coach du jour'")).firstMatch
        let discuter = app.buttons["Discuter avec Hector"]
        amener(discuter)
        attendre(2)
        photo("carte-hector")
        XCTAssertLessThan(message.frame.height, 80, "deux ou trois lignes, pas plus")
        XCTAssertGreaterThanOrEqual(min(discuter.frame.width, discuter.frame.height), 44, "assez grand pour le doigt")
        XCTAssertLessThan(message.frame.maxX, discuter.frame.minX, "le message ne passe pas sous la bulle")
        message.tap()
        XCTAssertTrue(app.navigationBars["L'analyse d'Hector"].waitForExistence(timeout: 5))
        attendre(1)
        photo("carte-hector-analyse")
        XCTAssertTrue(contenant("séries)").exists, "le texte entier est dans l'analyse")
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        discuter.tap()
        XCTAssertTrue(app.navigationBars["Hector"].waitForExistence(timeout: 5))
        attendre(1)
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        app.buttons["Voir la séance"].tap()
        XCTAssertTrue(contenant("Haut du corps").waitForExistence(timeout: 5))
        attendre(1)
        photo("carte-hector-seance")
    }

    /// Plusieurs aliments demandés à Hector : une carte chacun, qui se valide ou s'annule sans toucher aux autres.
    func testHectorGardeUneCarteParAliment() {
        ouvrir("olive-ajouts", "Hector")
        XCTAssertTrue(app.buttons["Ajouter Compote de pommes"].waitForExistence(timeout: 10))
        attendre(1.5)
        photo("cartes-trois")
        for nom in ["Frites", "Steak haché", "Compote de pommes"] { XCTAssertTrue(app.buttons["Ajouter " + nom].exists, nom) }
        XCTAssertTrue(app.buttons["Ajouter Frites"].isHittable, "la première se voit")
        XCTAssertTrue(app.buttons["Ajouter Steak haché"].isHittable, "la seconde aussi")
        app.buttons["Ajouter Frites"].tap()
        attendre(1.5)
        photo("cartes-deux")
        XCTAssertFalse(app.buttons["Ajouter Frites"].exists)
        XCTAssertTrue(contenant("C'est noté : Frites").exists)
        XCTAssertTrue(app.buttons["Ajouter Steak haché"].isHittable, "la suivante reste à l'écran")
        XCTAssertTrue(app.buttons["Ajouter Compote de pommes"].exists)
        app.buttons["Ajouter Steak haché"].tap()
        attendre(1.5)
        app.buttons["Annuler Compote de pommes"].tap()
        attendre(1.5)
        photo("cartes-finies")
        XCTAssertTrue(contenant("Ok, je n'ajoute pas « Compote de pommes »").exists)
        app.buttons["Fermer"].tap()
        attendre(1.5)
        // Le déjeuner, ouvert d'un toucher sur son rond.
        repas("Déjeuner").tap()
        XCTAssertTrue(contenant("Frites").waitForExistence(timeout: 5))
        attendre(1)
        photo("cartes-notees")
        XCTAssertTrue(contenant("Steak haché").exists, "les deux aliments ajoutés sont au déjeuner")
        XCTAssertFalse(contenant("Compote de pommes").exists, "celui qu'on a refusé n'y est pas")
    }

    /// En haut de Jour : toucher le palier range les trois défis de la semaine, le toucher encore les ressort ; chaque défi ouvre son
    /// détail, d'où l'on va aux badges. Séance ne les répète pas.
    func testLesDefisEnHautDeJour() {
        ouvrir("repas", "Défi de la semaine")
        photo("defis-sortis")
        let defis = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Défi de la semaine'"))
        let palier = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Palier'")).firstMatch
        let rond = app.buttons["Mon profil"]
        XCTAssertEqual(defis.count, 3)
        XCTAssertTrue(palier.isHittable && rond.isHittable)
        XCTAssertLessThan(palier.frame.maxX, defis.element(boundBy: 0).frame.minX + 1, "le palier, puis les défis…")
        XCTAssertLessThan(defis.element(boundBy: 2).frame.maxX, rond.frame.minX + 1, "… puis la photo, sans se chevaucher")
        XCTAssertLessThan(defis.element(boundBy: 0).frame.maxY, 150, "tout en haut")
        XCTAssertFalse(contenant("suivis d'affilée").exists, "plus de jours consécutifs")
        let place = palier.frame
        palier.tap()
        photo("defis-rentrent")
        attendre(1.2)
        photo("defis-ranges")
        XCTAssertEqual(defis.count, 0, "rangés dans le palier")
        XCTAssertEqual(palier.frame.midX, place.midX, accuracy: 1, "le palier reste à sa place")
        palier.tap()
        photo("defis-sortent")
        attendre(1.2)
        photo("defis-ressortis")
        XCTAssertEqual(defis.count, 3, "ressortis")
        defis.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars["Passe de saison"].waitForExistence(timeout: 5))
        attendre(1)
        photo("defi-detail")
        XCTAssertTrue(contenant("d'ici dimanche soir").isHittable, "le détail du défi touché se voit tout de suite")
        // La feuille s'ouvre à mi-hauteur : on la tire vers le haut pour lire la suite.
        app.navigationBars["Passe de saison"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)))
        attendre(1)
        let badges = app.buttons["Tes badges"]
        amener(badges)
        badges.tap()
        XCTAssertTrue(app.navigationBars["Palier et badges"].waitForExistence(timeout: 5))
        attendre(1)
        photo("defi-badges")
        app.navigationBars["Palier et badges"].buttons["Fermer"].tap()
        attendre(1.5)
        app.navigationBars["Passe de saison"].buttons["Fermer"].tap()
        attendre(1.5)
        app.buttons["Séance"].firstMatch.tap()
        attendre(1.5)
        XCTAssertEqual(defis.count, 0, "Séance ne les répète pas")
        photo("defis-seance")
    }

    /// Au lancement de l'app : les défis se montrent, rentrent d'eux-mêmes dans le palier, puis le mot d'accueil passe à leur place et
    /// s'efface.
    func testLesDefisRentrentAuLancement() {
        app = XCUIApplication()
        app.launchArguments = ["-demo", "lancement"]
        lancer(app)
        let defis = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Défi de la semaine'"))
        let accueil = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Bonjour' OR label BEGINSWITH 'Bonsoir'")).firstMatch
        XCTAssertTrue(defis.firstMatch.waitForExistence(timeout: 90), "les défis se montrent au lancement")
        photo("lancement-1")
        // Le mot d'accueil ne reste que quelques secondes : sur un Mac lent, il est déjà parti quand le test regarde de
        // nouveau. L'avoir vu une fois suffit.
        var salue = false
        for _ in 0..<45 {
            let mot = accueil.exists
            if defis.count == 0 { salue = mot; break }
            XCTAssertFalse(mot, "le mot d'accueil s'écrit par-dessus les défis")
            attendre(0.2)
        }
        XCTAssertEqual(defis.count, 0, "ils rentrent tout seuls dans le palier")
        XCTAssertTrue(salue || accueil.exists || accueil.waitForExistence(timeout: 5), "le mot d'accueil prend leur place")
        photo("lancement-2")
        for _ in 0..<30 where accueil.exists { attendre(0.4) }
        XCTAssertFalse(accueil.exists, "puis s'efface")
        photo("lancement-3")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Palier'")).firstMatch.tap()
        attendre(1.2)
        XCTAssertEqual(defis.count, 3, "toucher le palier les ressort")
        photo("lancement-4")
    }

    /// Le bouton qu'on peut toucher : le même texte est parfois aussi dans l'écran caché sous la feuille.
    private func touchable(_ texte: String) -> XCUIElement {
        let tous = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", texte))
        _ = tous.firstMatch.waitForExistence(timeout: 8)
        return tous.allElementsBoundByIndex.first { $0.isHittable } ?? tous.firstMatch
    }

    /// Le « + » de la barre, dans Séance › Musculation : un programme déjà créé (son aperçu, puis la séance), une séance vide, un
    /// nouveau programme ; dans Séance › Cardio, la fiche d'une séance cardio.
    func testLePlusDeSeance() {
        ouvrir("seance", "Séance du jour")
        app.buttons["Ajouter une séance"].tap()
        XCTAssertTrue(app.navigationBars["Ajouter une séance"].waitForExistence(timeout: 8))
        attendre(1)
        photo("plus-seance")
        for ligne in ["Séance vide", "Nouveau programme"] { XCTAssertTrue(touchable(ligne).isHittable, "\(ligne) se voit sans défiler") }
        touchable("Jambes").tap()
        XCTAssertTrue(app.buttons["Commencer la séance"].waitForExistence(timeout: 8), "l'aperçu du programme s'ouvre")
        attendre(1)
        app.buttons["Commencer la séance"].tap()
        XCTAssertTrue(app.buttons["Réduire la séance"].waitForExistence(timeout: 10), "la séance commence, les deux feuilles refermées")
        attendre(1)
        photo("plus-seance-commencee")
        app.buttons["Réduire la séance"].tap()
        XCTAssertTrue(contenant("Reprendre").waitForExistence(timeout: 5))
        attendre(1)
        app.buttons["Ajouter une séance"].tap()
        attendre(1.5)
        touchable("Séance vide").tap()
        XCTAssertTrue(app.alerts["Séance"].waitForExistence(timeout: 8), "une séance est déjà en cours : l'app demande")
        photo("plus-seance-deja")
        app.alerts["Séance"].buttons["Annuler"].tap()
        attendre(1.5)
        app.buttons["Ajouter une séance"].tap()
        attendre(1.5)
        touchable("Nouveau programme").tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 8), "l'éditeur s'ouvre")
        attendre(1)
        photo("plus-seance-programme")
    }

    func testLePlusDuCardio() {
        ouvrir("cardio", "Minutes actives")
        app.buttons["Ajouter une séance"].tap()
        XCTAssertTrue(app.navigationBars["Séance cardio"].waitForExistence(timeout: 8), "la fiche s'ouvre directement")
        attendre(1)
        photo("plus-cardio")
    }

    /// Le « + » de la barre, dans Progrès : la pesée, l'import de la balance, les mensurations. Dans Jour, un repas.
    func testLePlusDeProgres() {
        ouvrir("corps", "Période analysée")
        app.buttons["Ajouter une mesure ou un bilan"].tap()
        XCTAssertTrue(app.navigationBars["Mesure ou bilan"].waitForExistence(timeout: 8))
        attendre(1)
        photo("plus-progres")
        touchable("Pesée").tap()
        XCTAssertTrue(app.buttons["Enregistrer"].waitForExistence(timeout: 8), "la pesée s'ouvre")
        attendre(1)
        photo("plus-progres-pesee")
        app.buttons["Annuler"].tap()
        attendre(1.5)
        app.buttons["Ajouter une mesure ou un bilan"].tap()
        attendre(1.5)
        touchable("Mensurations").tap()
        XCTAssertTrue(app.navigationBars["Mesures"].waitForExistence(timeout: 8), "les mensurations s'ouvrent")
        attendre(1)
        photo("plus-progres-mensurations")
        let taille = app.textFields.element(boundBy: 0)
        XCTAssertTrue(contenant("Au mètre ruban").exists && taille.isHittable, "les mensurations d'abord")
        app.buttons["Annuler"].tap()
        attendre(1.5)
        app.buttons["Ajouter une mesure ou un bilan"].tap()
        attendre(1.5)
        touchable("Importer de Withings").tap()
        XCTAssertTrue(app.alerts["Balance Withings"].waitForExistence(timeout: 15), "l'import dit ce qu'il a trouvé")
        photo("plus-progres-withings")
        app.alerts["Balance Withings"].buttons["OK"].tap()
        attendre(1.5)
        XCTAssertFalse(app.navigationBars["Mesure ou bilan"].exists, "puis rend Progrès")
        app.buttons["Jour"].tap()
        attendre(1.5)
        app.buttons["Ajouter un repas"].tap()
        XCTAssertTrue(app.buttons["Terminé"].waitForExistence(timeout: 8), "dans Jour, un repas")
        photo("plus-jour")
    }

    /// « Analyser ma période », dans le + de Progrès : la conversation avec Hector s'ouvre, l'analyse y arrive, et on en reparle.
    func testLAnalyseDeLaPeriodeAvecHector() {
        ouvrir("ajout-mesure", "Mesure ou bilan")
        photo("bilan-plus")
        touchable("Analyser ma période").tap()
        XCTAssertTrue(app.navigationBars["Hector"].waitForExistence(timeout: 8), "la conversation s'ouvre")
        XCTAssertTrue(contenant("Analyse ma période : 9 nov. → 8 déc.").waitForExistence(timeout: 5), "la question est partie toute seule")
        XCTAssertTrue(contenant("Ton poids descend doucement").waitForExistence(timeout: 10), "Hector répond dans la conversation")
        attendre(1)
        photo("bilan-hector")
        let champ = app.textFields["Écris à Hector…"].exists ? app.textFields["Écris à Hector…"] : app.textViews.firstMatch
        champ.tap()
        champ.typeText("Et ce soir ?")
        app.buttons["Envoyer à Hector"].tap()
        XCTAssertTrue(contenant("J'ai jeté un œil à ta journée").waitForExistence(timeout: 10), "on en reparle dans le même fil")
        XCTAssertTrue(contenant("Ton poids descend doucement").exists)
        photo("bilan-hector-suite")
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        XCTAssertTrue(app.buttons["Progrès"].isSelected, "de retour sur Progrès")
        XCTAssertTrue(contenant("Où tu en es").isHittable, "à sa page")
        XCTAssertFalse(contenant("Bilan de la période").exists, "où il n'y a pas d'autre bouton pour l'analyse")
    }

    /// L'invitation d'un gymbro ne cache aucun bouton : la période se choisit toujours, et la fin de la page se lit.
    func testLInvitationNeCouvreRien() {
        ouvrir("corps", "t'invite à sa séance")
        photo("invitation")
        let invitation = contenant("t'invite à sa séance").frame
        // (Le bouton de retour du détail porte aussi le nom de l'onglet.)
        for nom in ["Jour", "Séance", "Ajouter une mesure ou un bilan", "Progrès"] {
            for b in app.buttons.matching(identifier: nom).allElementsBoundByIndex { XCTAssertFalse(b.frame.intersects(invitation), nom) }
        }
        bouton("Période analysée").tap()
        XCTAssertTrue(app.buttons["3 mois"].waitForExistence(timeout: 5), "le choix de la période s'ouvre")
        photo("invitation-periode")
    }

    /// Le point le plus sombre de ce qui se voit à cet endroit (0 : noir, 255 : blanc).
    private func plusSombre(_ cadre: CGRect) -> UInt8 {
        let image = XCUIScreen.main.screenshot().image
        guard let entiere = image.cgImage else { return 255 }
        let echelle = CGFloat(entiere.width) / app.frame.width
        guard let bout = entiere.cropping(to: CGRect(x: cadre.minX * echelle, y: cadre.minY * echelle, width: cadre.width * echelle, height: cadre.height * echelle)) else { return 255 }
        var gris = [UInt8](repeating: 255, count: bout.width * bout.height)
        gris.withUnsafeMutableBytes { place in
            let toile = CGContext(data: place.baseAddress, width: bout.width, height: bout.height, bitsPerComponent: 8, bytesPerRow: bout.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            toile?.draw(bout, in: CGRect(x: 0, y: 0, width: bout.width, height: bout.height))
        }
        return gris.min() ?? 255
    }

    /// Un menu ouvert pendant la séance ne se refait pas : le chrono et le repos avancent chaque seconde, et le menu pâlissait
    /// avec eux — un toucher tombé à ce moment-là ne faisait rien.
    func testUnMenuOuvertNeBougePas() {
        var bougent: [String] = []
        for (ecran, repere, menu, ligne) in [
            ("encours-tout", "Développé couché avec barre", "Options de la séance", "Abandonner la séance"),
            ("encours-tout", "Développé couché avec barre", "Options de l'exercice", "Remplacer"),
            ("encours", "Développé couché avec barre", "Options de l'exercice", "Remplacer"),
            ("encours", "Développé couché avec barre", "Série 3 : changer le type", "Normale"),
            ("exercices", "Filtrer par matériel", "Filtrer par matériel", "Créer un exercice personnalisé"),
        ] {
            ouvrir(ecran, repere)
            bouton(menu).tap()
            XCTAssertTrue(app.buttons[ligne].waitForExistence(timeout: 5), "\(menu) ne s'ouvre pas")
            attendre(1.5)
            let cadre = app.buttons[ligne].frame
            let vus = (0..<24).map { _ in attendre(0.05); return plusSombre(cadre) }
            print("MENU|\(menu)|\(vus)")
            photo("menu-\(ligne)")
            // Pâlir, c'est changer d'une image à l'autre : « Abandonner la séance », en rouge sur le verre, est moins sombre que les autres, mais fixe.
            let clair = Int(vus.max() ?? 255), sombre = Int(vus.min() ?? 0)
            if clair >= 60 || clair - sombre >= 12 { bougent.append(menu) }
        }
        XCTAssertEqual(bougent, [], "se refait pendant qu'il est ouvert")
    }

    /// Admin, exercices : le petit rond « … » répond aussi à côté de son dessin.
    func testLeMenuDUnExerciceAdmin() {
        ouvrir("admin-exercices", "Actions sur")
        photo("admin-exercices")
        let menu = bouton("Actions sur")
        XCTAssertGreaterThanOrEqual(min(menu.frame.width, menu.frame.height), 36)
        menu.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.15)).tap()
        XCTAssertTrue(bouton("Fusionner vers un autre exercice").waitForExistence(timeout: 5))
    }

    /// En séance, chaque fenêtre s'ouvre : l'invitation d'un gymbro (dans la liste), l'aide du tempo ; le geste de l'exercice se joue.
    func testLesFenetresDeLaSeance() {
        ouvrir("encours-tout", "Développé couché avec barre")
        // Le bandeau du record passe par-dessus le haut de la page pendant quelques secondes.
        attendre(4)
        let inviter = app.buttons["Avec un gymbro"].firstMatch
        amener(inviter)
        inviter.tap()
        XCTAssertTrue(contenant("Inviter un gymbro").waitForExistence(timeout: 6), "l'invitation")
        photo("fenetre-gymbro")
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        app.buttons["Revenir à l'exercice"].tap()
        attendre(1.5)
        bouton("Options de l'exercice").tap()
        attendre(1)
        photo("menu-exercice")
        app.buttons["Tempo : comment ça marche ?"].firstMatch.tap()
        XCTAssertTrue(contenant("Freinage de la charge").waitForExistence(timeout: 6), "l'aide du tempo")
        photo("fenetre-tempo")
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        // Le geste à l'encre se joue dans la séance même : il n'y a plus de vidéo à ouvrir en grand.
        XCTAssertTrue(contenant("Le geste : Développé couché").waitForExistence(timeout: 6), "le geste à l'encre")
        XCTAssertFalse(bouton("Voir la démonstration de Développé couché").exists, "plus de vidéo de démonstration")
        photo("geste-encre")
    }

    /// La portion du dernier aliment trouvé par la recherche s'ouvre là où on la voit, et se règle.
    func testLaPortionSOuvreALaVue() {
        ouvrir("recherche", "Riz au lait")
        let ligne = bouton("Riz au lait")
        // Sur un iPhone moins haut, la ligne est encore sous le bas de la feuille : le pouce la monte juste au-dessus.
        let pied = app.textFields["Chercher un aliment"].firstMatch.frame.minY - 25, cachee = ligne.frame.maxY - pied
        if cachee > 0 {
            // Un vrai geste : iOS ne fait pas défiler pour quelques points.
            let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.6))
            depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -max(60, cachee + 20))), withVelocity: .slow, thenHoldForDuration: 0.3)
            attendre(0.5)
        }
        XCTAssertTrue(ligne.isHittable && ligne.frame.maxY <= pied, "la ligne est au-dessus du bas de la feuille")
        photo("portion-avant")
        ligne.tap()
        attendre(1.5)
        photo("portion-ouverte")
        let ajouter = app.buttons.matching(NSPredicate(format: "label == 'Ajouter'")).firstMatch
        XCTAssertTrue(ajouter.exists && ajouter.isHittable && ajouter.frame.maxY <= pied, "le réglage est entièrement visible")
        app.buttons["200 g"].firstMatch.tap()
        attendre(1)
        XCTAssertTrue(contenant("236 kcal").exists, "la quantité suit")
        photo("portion-reglee")
    }

    /// Les conditions d'utilisation s'ouvrent dans le navigateur.
    func testLesLiensDesConditions() {
        ouvrir("creation", "conditions d'utilisation")
        let lien = app.links["conditions d'utilisation"].firstMatch
        amener(lien)
        lien.tap()
        let navigateur = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(navigateur.wait(for: .runningForeground, timeout: 20), "le lien n'ouvre rien")
    }

    /// Le repos par défaut se choisit d'un toucher, et reste choisi.
    func testLeReposParDefautSeChoisit() {
        ouvrir("reglages-seance", "Réglages musculation")
        photo("repos-avant")
        for nom in ["1 min", "3 min"] {
            let choix = app.buttons[nom].firstMatch
            amener(choix)
            choix.tap()
            attendre(1)
            photo("repos-" + nom)
            XCTAssertTrue(choix.isSelected, nom)
        }
        attendre(3)
        XCTAssertTrue(app.buttons["3 min"].firstMatch.isSelected, "toujours choisi après l'envoi")
    }

    /// Une petite croix répond même quand le doigt tombe à côté du dessin.
    func testUnePetiteCroixSeToucheSansViser() {
        ouvrir("encours", "Développé couché avec barre")
        let croix = app.buttons["Ne pas répondre"]
        for _ in 0..<4 where !croix.exists || croix.frame.maxY > app.frame.height - 120 { app.swipeUp(velocity: .slow) }
        // Quatorze points à côté du centre de la croix, qui en fait treize de large.
        croix.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: -12, dy: 7)).tap()
        attendre(1)
        photo("croix-rir")
        XCTAssertFalse(croix.exists)
    }

    /// Deux touches rapides sur « + » de l'eau : deux verres, et le total ne clignote pas en arrière.
    func testDeuxTouchesRapidesSurLEau() {
        ouvrir("suivi", "Eau bue")
        let plus = app.buttons["Ajouter 250 ml"]
        amener(plus)
        let eau = contenant("Eau bue : ")
        let avant = litres(eau.label)
        plus.tap()
        plus.tap()
        attendre(1.5)
        photo("eau-deux-touches")
        XCTAssertEqual(litres(eau.label), avant + 0.5, accuracy: 0.001, eau.label)
    }

    /// Des appuis de suite : l'eau continue de couler (photos à l'œil, le calcul est vérifié dans `VersementEauTests`), et tout est compté.
    func testAppuyerEncorePendantQueLEauCoule() {
        ouvrir("suivi", "Eau bue")
        let plus = app.buttons["Ajouter 250 ml"]
        amener(plus)
        let eau = contenant("Eau bue : ")
        let avant = litres(eau.label)
        for i in 1...4 {
            plus.tap()
            photo("eau-coule-\(i)")
        }
        attendre(3)
        photo("eau-calme")
        XCTAssertEqual(litres(eau.label), avant + 1, accuracy: 0.001, eau.label)
    }

    /// − pendant que l'eau coule : le filet disparaît aussitôt, le total compte tout ; − tout seul ne verse rien.
    func testRetirerCoupeLEau() {
        ouvrir("suivi", "Eau bue")
        let plus = app.buttons["Ajouter 250 ml"], moins = app.buttons["Retirer 250 ml"]
        amener(plus)
        let eau = contenant("Eau bue : ")
        // La démo part de zéro, où − est éteint : un verre d'abord, puis le calme.
        plus.tap()
        attendre(4)
        // Au-dessus du goulot, là où passe le filet : au bord du haut de la tuile.
        let filet = CGPoint(x: eau.frame.midX, y: eau.frame.minY + 2)
        let calme = couleur(filet.x, filet.y), avant = litres(eau.label)
        func ecart(_ c: [Int]) -> Int { zip(c, calme).map { abs($0 - $1) }.max() ?? 255 }
        moins.tap()
        var vus = (0..<4).map { _ in ecart(couleur(filet.x, filet.y)) }
        photo("moins-seul")
        XCTAssertLessThan(vus.max() ?? 255, 12, "− a versé de l'eau : \(vus)")
        attendre(1)
        XCTAssertEqual(litres(eau.label), avant - 0.25, accuracy: 0.001, eau.label)
        plus.press(forDuration: 1.4)
        let coule = ecart(couleur(filet.x, filet.y))
        moins.tap()
        vus = (0..<4).map { _ in ecart(couleur(filet.x, filet.y)) }
        photo("moins-apres-plus")
        print("EAU|coule \(coule)|après le − \(vus)")
        XCTAssertGreaterThan(coule, 12, "l'eau devait couler avant le −")
        XCTAssertLessThan(vus.dropFirst().max() ?? 255, 12, "l'eau coule encore : \(vus)")
    }

    /// Les 7 500 pas franchis : la chaussure reste à sa place (elle rebondit), le total ne dépasse jamais, et des ailes s'ouvrent à
    /// son talon ; repassé dessous, elles se replient.
    func testLesPasFranchissentLeRepere() {
        ouvrir("suivi", "Eau bue")
        let plus = app.buttons["Ajouter 500 pas"].firstMatch
        amener(plus)
        photo("pas-avant")
        let tuile = contenant("Pas du jour : ").frame
        // Le dessin et son compte (21 points dessous) sont centrés dans la tuile ; il fait 86 points au plus.
        let dessin = min(86, tuile.height - 37), haut = tuile.midY - (dessin + 21) / 2
        // La place de l'aile de droite : (305, 335), 90 × 95 dans le dessin de 300 × 562.
        let k = dessin / 562, aile = CGRect(x: tuile.midX + (305 - 150) * k, y: haut + 335 * k, width: 90 * k, height: 95 * k)
        XCTAssertGreaterThan(plusSombre(aile), 200, "pas d'aile avant le repère : la carte est vide à cet endroit")
        for i in 1...3 {
            plus.tap()
            photo("pas-\(i)")
        }
        photo("pas-calme")
        let pas = contenant("Pas du jour : ").label
        XCTAssertTrue(pas.filter(\.isNumber).hasPrefix("7700"), "les pas n'ont pas franchi 7 500 : \(pas)")
        attendre(1.5)
        photo("pas-ailes")
        XCTAssertLessThan(plusSombre(aile), 120, "l'aile est ouverte : son trait d'encre")
        app.buttons["Retirer 500 pas"].firstMatch.tap()
        attendre(1.5)
        photo("pas-dessous")
        XCTAssertGreaterThan(plusSombre(aile), 200, "sous le repère, l'aile est repliée")
    }

    /// Le profil s'ouvre par le rond, le même sur les trois onglets, et rend l'onglet d'où l'on vient. Il n'y a plus d'onglet Moi.
    func testLeRondDuProfilSurChaqueOnglet() {
        ouvrir("seance", "Séance du jour")
        XCTAssertFalse(app.buttons["Moi"].exists)
        var places: [CGRect] = []
        for (nom, repere) in [("Séance", "Séance du jour"), ("Progrès", "Où tu en es"), ("Jour", "Palier")] {
            app.buttons[nom].firstMatch.tap()
            attendre(1.5)
            let rond = app.buttons["Mon profil"]
            XCTAssertTrue(rond.waitForExistence(timeout: 5) && rond.isHittable, "pas de rond sur \(nom)")
            XCTAssertGreaterThan(rond.frame.minX, app.frame.width * 0.75, "en haut à droite : \(nom)")
            XCTAssertLessThan(rond.frame.maxY, 140, "en haut à droite : \(nom)")
            XCTAssertGreaterThanOrEqual(min(rond.frame.width, rond.frame.height), 42, "assez grand pour le doigt : \(nom)")
            photo("rond-\(nom)")
            places.append(rond.frame)
            rond.tap()
            XCTAssertTrue(contenant("Ma vitrine").waitForExistence(timeout: 5), "le profil ne s'ouvre pas depuis \(nom)")
            attendre(1)
            if nom == "Séance" { photo("profil-ouvert") }
            app.buttons["Fermer"].firstMatch.tap()
            attendre(1.5)
            XCTAssertFalse(contenant("Ma vitrine").exists, "refermé : \(nom)")
            XCTAssertTrue(app.buttons[nom].firstMatch.isSelected && contenant(repere).exists, "retour sur \(nom)")
        }
        XCTAssertEqual(places.count, 3)
        for p in places { XCTAssertEqual(p, places[0], "le même rond, à la même place, sur les trois onglets : \(places)") }
    }

    /// Le haut de Séance, aussi serré que celui de Jour : une seule rangée, sur la ligne du rond du profil et à sa gauche, qui reste sous le
    /// doigt quand la page défile ; le contenu commence juste dessous. Dans Progrès, c'est le titre de la page ; dans un détail, la période.
    func testLeHautDesOngletsEstSerre() {
        func surLaLigneDuRond(_ e: XCUIElement, _ nom: String) {
            let rond = app.buttons["Mon profil"].frame
            XCTAssertTrue(e.waitForExistence(timeout: 5) && e.isHittable, "\(nom) ne se touche pas")
            XCTAssertEqual(e.frame.midY, rond.midY, accuracy: 5, "\(nom) sur la ligne du rond")
            XCTAssertLessThanOrEqual(e.frame.maxX, rond.minX, "\(nom) à gauche du rond")
        }
        // Le choix Musculation / Cardio est gardé d'une ouverture à l'autre : si ce test s'arrête sur le cardio, il rend la
        // musculation à ceux d'après.
        addTeardownBlock { @MainActor in
            guard (self.testRun?.totalFailureCount ?? 0) > 0 else { return }
            self.app.terminate()
            self.app.launchArguments = ["-demo", "seance"]
            self.lancer(self.app)
            let muscu = self.app.buttons["Musculation"].firstMatch
            if muscu.waitForExistence(timeout: 60) { muscu.tap() }
        }
        ouvrir("seance", "Séance du jour")
        photo("haut-seance")
        XCTAssertFalse(app.navigationBars["Séance"].exists, "plus de grand titre")
        for nom in ["Musculation", "Cardio", "Réglages musculation"] { surLaLigneDuRond(app.buttons[nom].firstMatch, nom) }
        let titre = contenant("Séance du jour").frame, commencer = bouton("Commencer Haut du corps").frame
        XCTAssertLessThan(titre.minY, app.buttons["Mon profil"].frame.maxY + 150, "la séance du jour juste sous les gymbros")
        // La carte entière tient dans la moitié haute : Hector ne la pousse plus.
        XCTAssertLessThan(commencer.maxY - titre.minY, 200, "la carte de la séance du jour reste basse")
        app.swipeUp()
        app.swipeUp()
        attendre(1.5)
        photo("haut-seance-defile")
        surLaLigneDuRond(app.buttons["Cardio"].firstMatch, "Cardio, page défilée")
        app.buttons["Cardio"].firstMatch.tap()
        XCTAssertTrue(contenant("Minutes actives").waitForExistence(timeout: 5), "le cardio s'ouvre")
        attendre(1)
        photo("haut-cardio")
        XCTAssertTrue(app.buttons["Gymbros, 1 demande à accepter"].isHittable, "par son début, même demandé au bas de la page")
        app.swipeUp()
        attendre(1)
        app.buttons["Musculation"].firstMatch.tap()
        XCTAssertTrue(contenant("Séance du jour").waitForExistence(timeout: 5), "et la musculation aussi")
        app.buttons["Progrès"].firstMatch.tap()
        attendre(1.5)
        photo("haut-progres")
        XCTAssertFalse(app.navigationBars["Progrès"].exists, "pas de grand titre")
        let entete = contenant("Encore ").frame, rond = app.buttons["Mon profil"].frame
        XCTAssertLessThan(entete.minY, rond.midY, "le titre sur la ligne du rond")
        XCTAssertLessThanOrEqual(entete.maxX, rond.minX, "à sa gauche")
        XCTAssertLessThan(contenant("Où tu en es").frame.minY, rond.maxY + 230, "puis le chemin, et les lignes")
        for detail in ["Poids", "Repas", "Cardio", "Force"] {
            bouton(detail + ", ").tap()
            XCTAssertTrue(app.navigationBars[detail].waitForExistence(timeout: 6), detail)
            attendre(1)
            photo("haut-progres-\(detail)")
            XCTAssertLessThan(bouton("Période analysée").frame.maxY, 140, "la période tout en haut : \(detail)")
            if detail != "Force" { app.navigationBars.buttons.element(boundBy: 0).tap(); attendre(1) }
        }
        app.swipeUp()
        app.swipeUp()
        attendre(1.5)
        bouton("Période analysée").tap()
        XCTAssertTrue(app.buttons["7 jours"].waitForExistence(timeout: 5), "la période se change sans remonter la page")
        app.buttons["7 jours"].tap()
        attendre(1.5)
        photo("haut-progres-7-jours")
        amener(bouton("Tes séances"))
        bouton("Tes séances").tap()
        XCTAssertTrue(contenant("comparé aux 7 jours").waitForExistence(timeout: 6), "et ses chiffres disent à quoi elle est comparée")
    }

    /// Le rond d'un repas dans « Tes repas du jour » : « Déjeuner, 498 kcal » ou « Dîner, à ajouter ».
    private func repas(_ nom: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", nom + ", ")).firstMatch
    }

    /// Sa place, une fois la page posée : sur un Mac lent, elle bouge encore quelques secondes après l'ouverture.
    private func enPlace(_ e: XCUIElement) -> CGFloat {
        var y = e.frame.minY
        for _ in 0..<20 {
            attendre(0.6)
            let maintenant = e.frame.minY
            if maintenant == y { break }
            y = maintenant
        }
        return y
    }

    /// L'écran du jour, repas repliés, tient entier au-dessus de la barre : rien à faire défiler, plus de mois écrit. Un repas touché
    /// s'ouvre dessous avec ses aliments ; retouché, il se replie.
    func testLeJourTientSansDefiler() {
        ouvrir("repas", "Hector")
        photo("jour-entier")
        let barre = app.buttons["Jour"].firstMatch.frame.minY
        for nom in ["Petit-déjeuner", "Déjeuner", "Collation", "Dîner"] {
            XCTAssertTrue(repas(nom).waitForExistence(timeout: 5) && repas(nom).isHittable, "\(nom) ne se voit pas")
            XCTAssertLessThan(repas(nom).frame.maxY, barre, "\(nom) passe sous la barre")
        }
        XCTAssertFalse(contenant("Décembre 2026").exists)
        _ = enPlace(repas("Déjeuner"))
        let dejeuner = repas("Déjeuner"), place = dejeuner.frame, aliment = contenant("Riz basmati cuit")
        app.swipeUp(velocity: .slow)
        attendre(1)
        XCTAssertEqual(dejeuner.frame.minY, place.minY, accuracy: 1, "tout tient : la page ne défile pas")
        XCTAssertFalse(aliment.exists, "les repas sont repliés")
        dejeuner.tap()
        XCTAssertTrue(aliment.waitForExistence(timeout: 5), "le déjeuner ne s'ouvre pas")
        attendre(1.5)
        photo("jour-dejeuner-ouvert")
        XCTAssertTrue(aliment.isHittable && dejeuner.isHittable, "ses aliments et les ronds se voient ensemble")
        XCTAssertLessThan(dejeuner.frame.minY, place.minY - 80, "la page est montée")
        dejeuner.tap()
        attendre(1.5)
        photo("jour-replie")
        XCTAssertFalse(aliment.exists, "retouché, il se replie")
        XCTAssertEqual(dejeuner.frame.minY, place.minY, accuracy: 1, "et tout se revoit")
    }

    /// Repas repliés, la page tient entière : un doigt qui glisse dessus, vers le haut ou de côté, n'appuie sur rien.
    func testGlisserNAppuieSurRien() {
        ouvrir("repas", "Hector")
        let eau = contenant("Eau bue : "), pas = contenant("Pas du jour : "), aliment = contenant("Riz basmati cuit")
        let avant = [eau.label, pas.label], place = enPlace(repas("Déjeuner"))
        let depuis: [(String, XCUIElement)] = [
            ("le + de l'eau", app.buttons["Ajouter 250 ml"]), ("le − des pas", app.buttons["Retirer 500 pas"]), ("la chaussure", pas), ("la gourde", eau),
            ("les protéines", contenant("Protéines : ")), ("Hector", contenant("Hector, ton coach du jour")), ("le déjeuner", repas("Déjeuner"))
        ]
        for (nom, e) in depuis {
            for (sens, vers) in [("vers le haut", CGVector(dx: 0, dy: -70)), ("de côté", CGVector(dx: nom.hasPrefix("le +") ? -45 : 45, dy: 0))] {
                let doigt = e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                doigt.press(forDuration: 0.05, thenDragTo: doigt.withOffset(vers))
                attendre(0.9)
                if !app.buttons["Jour"].firstMatch.isHittable || aliment.exists || [eau.label, pas.label] != avant { photo("glisse-\(nom)-\(sens)") }
                XCTAssertTrue(app.buttons["Jour"].firstMatch.isHittable, "glisser \(sens) depuis \(nom) a ouvert une fenêtre")
                XCTAssertFalse(aliment.exists, "glisser \(sens) depuis \(nom) a ouvert un repas")
                XCTAssertEqual([eau.label, pas.label], avant, "glisser \(sens) depuis \(nom) a noté quelque chose")
            }
        }
        XCTAssertEqual(repas("Déjeuner").frame.minY, place, accuracy: 1, "la page revient à sa place")
        // Un vrai toucher répond toujours.
        app.buttons["Ajouter 250 ml"].tap()
        attendre(1.5)
        XCTAssertNotEqual(eau.label, avant[0], "le + ne répond plus")
    }

    /// Un autre jour : les défis se rangent, sa date et « Aujourd'hui » prennent leur place dans l'en-tête ; un toucher ramène.
    func testUnAutreJourDansLEnTete() {
        ouvrir("repas", "Défi de la semaine")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '6'")).firstMatch.tap()
        let retour = app.buttons["Aujourd'hui"]
        XCTAssertTrue(retour.waitForExistence(timeout: 6), "pas de retour à aujourd'hui")
        attendre(1)
        photo("autre-jour")
        XCTAssertTrue(contenant("Dim. 6 déc.").exists, "la date du jour affiché")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Défi de la semaine'")).count, 0, "les défis se rangent")
        XCTAssertLessThan(retour.frame.maxX, app.buttons["Mon profil"].frame.minX, "sans toucher le rond du profil")
        XCTAssertLessThan(retour.frame.maxY, 120, "dans l'en-tête")
        retour.tap()
        attendre(2)
        photo("autre-jour-retour")
        XCTAssertFalse(retour.exists, "de retour à aujourd'hui")
        XCTAssertFalse(contenant("Dim. 6 déc.").exists)
    }

    /// La semaine lancée d'un grand geste, deux fois : elle s'arrête pile sur un jour, dessiné comme ses voisins, et l'écran montre ce
    /// jour-là. « Aujourd'hui », de loin, la ramène à sa place.
    func testRoulerLaSemaine() {
        ouvrir("repas", "Défi de la semaine")
        let roue = app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0)).withOffset(CGVector(dx: 0, dy: 152))
        /// Les jours à l'écran, et celui du milieu ; la roulette seulement (le palier est un nombre, lui aussi).
        func jours() -> (tous: [XCUIElement], choisi: XCUIElement?) {
            let l = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "[0-9]{1,2}( : .*)?")).allElementsBoundByIndex
                .filter { $0.frame.midY > 125 && $0.frame.midY < 180 && $0.frame.midX > 8 && $0.frame.midX < app.frame.maxX - 8 }
            return (l, l.first { $0.isSelected })
        }
        for _ in 0..<2 {
            roue.press(forDuration: 0.02, thenDragTo: roue.withOffset(CGVector(dx: 240, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0)
            attendre(2)
        }
        photo("roulette-lancee")
        let (tous, choisi) = jours()
        XCTAssertGreaterThanOrEqual(tous.count, 7, "les jours à l'écran sont dessinés")
        XCTAssertEqual(choisi?.frame.midX ?? 0, app.frame.midX, accuracy: 4, "un jour pile au milieu")
        let numero = String((choisi?.label ?? "?").prefix { $0.isNumber })
        // « Dim. 29 nov. », et « Dim. 1er nov. » pour le premier du mois.
        XCTAssertTrue(contenant(". \(numero)\(numero == "1" ? "er" : "") ").exists, "l'en-tête montre le \(numero)")
        app.buttons["Aujourd'hui"].firstMatch.tap()
        attendre(1.5)
        photo("roulette-aujourd-hui")
        let retour = jours()
        XCTAssertEqual(retour.choisi?.label.prefix(1), "8", "de retour au 8 décembre")
        XCTAssertEqual(retour.choisi?.frame.midX ?? 0, app.frame.midX, accuracy: 4)
        XCTAssertGreaterThanOrEqual(retour.tous.count, 7)
    }

    /// Le geste d'un exercice est là tout de suite et bouge sans attendre : en passant d'un exercice à l'autre pendant la séance, et dans la
    /// fiche. L'app le mesure elle-même (`VueGeste.mesurer`) : en millisecondes, la première image posée, puis tout le geste lu.
    func testLeGesteEstLaToutDeSuite() {
        var mesures: [(String, [Int])] = []
        func mesurer(_ cas: String) {
            let geste = contenant("Le geste : ")
            guard geste.waitForExistence(timeout: 8) else { return XCTFail("\(cas) : pas de geste") }
            for _ in 0..<20 where (geste.value as? String ?? "").isEmpty { attendre(0.5) }
            let nombres = (geste.value as? String ?? "").split(separator: " ").compactMap { Int($0) }
            print("GESTE|\(cas)|\(geste.label)|\(geste.value as? String ?? "?")")
            guard nombres.count == 3 else { return XCTFail("\(cas) : pas de mesure") }
            mesures.append((cas, nombres))
        }
        ouvrir("encours", "Développé couché avec barre")
        mesurer("séance 1")
        for n in 2...4 {
            let suivant = bouton("Exercice suivant : ")
            guard suivant.exists else { break }
            suivant.tap()
            attendre(2.5)
            mesurer("séance \(n)")
        }
        ouvrir("consignes-geste", "Le geste : ")
        mesurer("fiche")
        photo("geste-fiche")
        // Le premier s'ouvre avec l'app, que le Mac de la chaîne met du temps à lancer : seuls les suivants se jugent au temps.
        for (cas, m) in mesures {
            XCTAssertGreaterThan(m[0], 0, "\(cas) : rien à l'écran deux secondes après")
            XCTAssertGreaterThan(m[1], 0, "\(cas) : le geste n'est pas lu deux secondes après")
        }
        for (cas, m) in mesures.dropFirst() where cas != "fiche" {
            XCTAssertLessThan(m[0], 400, "\(cas) : la première image se fait attendre")
            XCTAssertGreaterThan(m[2], 15, "\(cas) : le geste ne bouge pas à sa vitesse")
        }
    }

    /// La même barre pour tous : trois onglets de la même largeur dans leur capsule, le + à part, à droite, à la même hauteur.
    /// Le compte administrateur (« annonce ») n'a pas d'onglet de plus.
    func testLaMemeBarrePourTous() {
        var places: [[CGRect]] = []
        for (ecran, repere, ajout) in [("seance", "Séance du jour", "Ajouter une séance"), ("annonce", "Palier", "Ajouter un repas")] {
            ouvrir(ecran, repere)
            let onglets = ["Jour", "Séance", "Progrès"].map { app.buttons[$0].firstMatch }
            for o in onglets { XCTAssertTrue(o.waitForExistence(timeout: 5) && o.isHittable, "\(o)") }
            XCTAssertFalse(app.buttons["Admin"].exists)
            let cadres = onglets.map(\.frame), plus = app.buttons[ajout].frame
            XCTAssertLessThan((cadres.map(\.width).max() ?? 0) - (cadres.map(\.width).min() ?? 0), 1.5, "\(cadres)")
            XCTAssertGreaterThanOrEqual(cadres.map(\.width).min() ?? 0, 60)
            XCTAssertGreaterThan(plus.minX, cadres[2].maxX, "le + est à droite des onglets")
            XCTAssertLessThan(plus.maxX, app.frame.width - 8)
            XCTAssertEqual(plus.midY, cadres[0].midY, accuracy: 2, "à la même hauteur")
            photo("barre-\(ecran)")
            places.append(cadres + [plus])
        }
        XCTAssertEqual(places[0], places[1], "la même barre pour l'administrateur et pour les autres")
    }

    /// L'Administration est rangée dans « Mon profil », pour le compte administrateur seulement ; refermée, elle rend le profil.
    func testLAdministrationDansLeProfil() {
        ouvrir("annonce", "Palier")
        app.buttons["Mon profil"].tap()
        let admin = bouton("Comptes, contenu, erreurs, outils")
        XCTAssertTrue(admin.waitForExistence(timeout: 8), "pas de ligne Administration dans le profil")
        attendre(1)
        photo("profil-administration")
        admin.tap()
        XCTAssertTrue(app.navigationBars["Administration"].waitForExistence(timeout: 8), "l'Administration ne s'ouvre pas")
        attendre(1.5)
        photo("administration")
        bouton("Signalements").tap()
        XCTAssertTrue(app.navigationBars["Signalements"].waitForExistence(timeout: 8), "ses feuilles s'ouvrent")
        attendre(1)
        app.navigationBars["Signalements"].buttons["Fermer"].tap()
        attendre(1.5)
        app.navigationBars["Administration"].buttons["Fermer"].tap()
        attendre(1.5)
        XCTAssertTrue(contenant("Ma vitrine").exists && !app.navigationBars["Administration"].exists, "de retour sur le profil")
        ouvrir("profil", "Ma vitrine")
        XCTAssertFalse(bouton("Comptes, contenu, erreurs, outils").exists, "un autre compte n'a pas l'Administration")
    }

    /// Mes gymbros en haut de Séance, sous Musculation / Cardio : leur rangée ouvre l'activité ou les demandes, la séance en direct de
    /// celui qui s'entraîne, la fiche d'un autre, la recherche d'un nom. « Fermer » ramène à Séance d'où qu'on soit.
    func testLesGymbrosDansSeance() {
        ouvrir("seance", "Séance du jour")
        let gymbros = app.buttons["Gymbros, 1 demande à accepter"], lea = app.buttons["lea.muscu, en séance"], tom = app.buttons["tom_fit, dernière séance samedi"]
        XCTAssertTrue(lea.waitForExistence(timeout: 20) && tom.waitForExistence(timeout: 20), "mes gymbros ne sont pas dans Séance")
        attendre(1)
        photo("gymbros-seance")
        let pastilles = app.buttons["Cardio"].frame
        XCTAssertTrue(gymbros.isHittable && gymbros.frame.minY >= pastilles.maxY - 4 && abs(lea.frame.minY - gymbros.frame.minY) < 8, "la rangée est juste sous Musculation / Cardio")
        // « 1 demande » se lit en entier : le « 1 », au bout à gauche, disparaissait dans le coin arrondi de la section.
        let bas = CGRect(x: gymbros.frame.minX, y: gymbros.frame.maxY - 13, width: 7, height: 13)
        XCTAssertGreaterThan(points(bas, de: [0xBD, 0x3E, 0x1B]), 50, "le début de « 1 demande » est coupé")

        /// Touche un rond, attend l'écran, le referme par « Fermer » et retrouve Séance.
        func essayer(_ rond: XCUIElement, _ titre: String, _ quoi: String, puis verifier: () -> Void = {}) {
            rond.tap()
            let barre = app.navigationBars[titre]
            XCTAssertTrue(barre.waitForExistence(timeout: 10), quoi)
            attendre(1.5)
            verifier()
            barre.buttons["Fermer"].tap()
            attendre(1.5)
            XCTAssertTrue(gymbros.isHittable, "de retour sur Séance (\(quoi))")
        }
        essayer(lea, "@lea.muscu", "sa séance en direct") {
            photo("gymbros-direct")
            XCTAssertTrue(contenant("Développé militaire").exists, "l'exercice en cours")
        }
        essayer(tom, "@tom_fit", "sa fiche") { photo("gymbros-fiche") }
        essayer(gymbros, "Gymbro", "les demandes à accepter") {
            photo("gymbros-demandes")
            XCTAssertTrue(app.staticTexts["@sam.run"].exists && app.buttons["Accepter"].firstMatch.isHittable, "la demande de sam.run")
        }
        essayer(app.buttons["Ajouter un gymbro"], "Gymbro", "la recherche d'un nom") {
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15), "le clavier, prêt à écrire un nom")
            photo("gymbros-ajouter")
        }
        app.buttons["Cardio"].tap()
        attendre(1)
        XCTAssertTrue(gymbros.isHittable, "la rangée est aussi sur Cardio")
        photo("gymbros-cardio")
        // Le choix est gardé d'une ouverture à l'autre : le test suivant repartirait de Cardio.
        app.buttons["Musculation"].tap()
        attendre(1)
        XCTAssertTrue(gymbros.isHittable && contenant("Séance du jour").exists, "de retour sur Musculation")
    }

    /// Ce qui part du profil : plus de Gymbro (il est dans Séance), « Revoir les explications » relance la visite sur Jour, se déconnecter à la connexion.
    func testDepuisLeProfil() {
        ouvrir("resume", "Où tu en es")
        app.buttons["Mon profil"].tap()
        XCTAssertTrue(contenant("Ma vitrine").waitForExistence(timeout: 5))
        XCTAssertFalse(bouton("Tes amis, leur activité, le classement").exists, "Gymbro n'est plus dans le profil")
        let affichage = bouton("Affichage et aide")
        amener(affichage)
        affichage.tap()
        let premiers = bouton("Revoir les explications")
        XCTAssertTrue(premiers.waitForExistence(timeout: 5))
        attendre(0.7)
        premiers.tap()
        XCTAssertTrue(app.staticTexts["visite-titre"].waitForExistence(timeout: 10), "la visite guidée repart")
        photo("profil-premiers-pas")
        app.buttons["Passer"].tap()
        attendre(1)
        XCTAssertTrue(app.buttons["Jour"].firstMatch.isSelected && app.buttons["Jour"].firstMatch.isHittable, "le profil s'est refermé sur Jour")
        app.buttons["Mon profil"].tap()
        let compte = bouton("synchronisation, déconnexion")
        attendre(1)
        amener(compte)
        compte.tap()
        let sortir = app.buttons["Se déconnecter"].firstMatch
        attendre(1)
        amener(sortir)
        sortir.tap()
        attendre(1)
        app.sheets.buttons["Se déconnecter"].firstMatch.tap()
        attendre(3)
        photo("profil-deconnecte")
        let champ = app.textFields.firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 8) && champ.isHittable, "l'écran de connexion, sans rien par-dessus")
    }

    /// Sans compte : la présentation, page après page, mène à la création du compte ; elle se rouvre de là, et « J'ai déjà un compte » mène à la connexion.
    func testLaPresentationMeneAuCompte() {
        ouvrir("presentation", "Entraîne-toi mieux")
        app.buttons["Comment ça marche"].tap()
        for (titre, suite) in [("en dix secondes", "Suivant"), ("guidée", "Suivant"), ("en clair", "Créer mon compte")] {
            attendre(1)
            XCTAssertTrue(contenant(titre).isHittable, "la page « \(titre) »")
            photo("presentation-" + titre.replacingOccurrences(of: " ", with: "-"))
            let b = app.buttons[suite].firstMatch
            XCTAssertTrue(b.isHittable, "« \(suite) » sur la page « \(titre) »")
            b.tap()
        }
        XCTAssertTrue(contenant("Salut, moi c'est Hector").waitForExistence(timeout: 5), "le formulaire de création")
        let revoir = app.buttons["À quoi sert Askēsis ?"]
        amener(revoir)
        revoir.tap()
        attendre(1)
        // Le doigt fait aussi glisser les pages, dans les deux sens.
        app.swipeLeft()
        attendre(1)
        XCTAssertTrue(contenant("en dix secondes").isHittable, "la page suivante, au doigt")
        app.swipeRight()
        attendre(1)
        app.buttons["J'ai déjà un compte"].tap()
        XCTAssertTrue(app.buttons["Se connecter"].waitForExistence(timeout: 5), "la connexion")
    }

    /// Le profil d'un nouveau compte : chaque étape refuse de passer sans réponse, revient en arrière, et finit sur l'objectif expliqué.
    func testLeProfilDuNouveauCompte() {
        ouvrir("nouveau", "Étape 1 sur 4")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Prendre du muscle'")).firstMatch.tap()
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("Étape 2 sur 4").waitForExistence(timeout: 5))
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("Choisis une réponse pour le sexe").waitForExistence(timeout: 5), "le sexe manque")
        app.buttons["Femme"].tap()
        for (champ, valeur) in [("Âge, en ans", "28"), ("Taille, en cm", "166"), ("Poids actuel, en kg", "61"), ("Poids visé, en kg", "58")] {
            let c = app.textFields[champ]
            c.tap()
            // Ce que le compte savait déjà est remplacé.
            if let deja = c.value as? String, deja != "–" { c.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: deja.count)) }
            c.typeText(valeur)
        }
        XCTAssertTrue(contenant("environ 1").waitForExistence(timeout: 5), "ce que le corps brûle, calculé")
        // Elle veut prendre du muscle : viser moins se refuse, et se corrige.
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("vise plus que tes 61 kg").waitForExistence(timeout: 5), "un poids visé qui contredit le but")
        let vise = app.textFields["Poids visé, en kg"]
        vise.tap()
        vise.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2) + "63")
        photo("profil-nouveau-toi")
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("Étape 3 sur 4").waitForExistence(timeout: 5))
        app.buttons["Retour"].tap()
        XCTAssertTrue(contenant("Étape 2 sur 4").waitForExistence(timeout: 5), "le retour")
        app.buttons["Continuer"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Actif'")).firstMatch.tap()
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("Étape 4 sur 4").waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mon cardio'")).firstMatch.tap()
        app.buttons["Voir mon plan"].tap()
        XCTAssertTrue(contenant("Pour prendre environ").waitForExistence(timeout: 5), "l'objectif, expliqué")
        XCTAssertTrue(contenant("tu arrives à 63 kg").exists, "quand le poids visé est atteint")
        photo("profil-nouveau-pret")
        XCTAssertTrue(contenant("Choisir ton programme").exists && !contenant("Noter une séance de cardio").exists, "la première journée suit ce qu'on a choisi")
        // « Commencer » referme le questionnaire : Jour, avec la première journée guidée.
        app.buttons["Commencer"].tap()
        let jour = app.buttons["Jour"].firstMatch
        XCTAssertTrue(jour.waitForExistence(timeout: 8), "« Commencer » ne fait rien")
        // D'abord la visite de l'écran, puis, une fois passée, la première journée.
        let bulle = app.staticTexts["visite-titre"]
        XCTAssertTrue(bulle.waitForExistence(timeout: 12), "la visite guidée part toute seule")
        XCTAssertEqual(bulle.label, "Ton niveau")
        XCTAssertFalse(contenant("Ta première journée").exists, "une chose à la fois")
        photo("profil-nouveau-visite")
        app.buttons["Passer"].tap()
        attendre(2)
        photo("profil-nouveau-jour")
        XCTAssertTrue(jour.isHittable && !contenant("C'est prêt").exists, "le questionnaire est refermé")
        XCTAssertTrue(contenant("Ta première journée").exists, "la première journée guidée")
    }

    /// La synchro se met à tourner et l'iPhone passe au sombre au même instant : le rond continue de tourner, seul. Les couleurs changent une fois et s'arrêtent là
    /// (tout l'écran clignotait entre clair et sombre, sans fin).
    func testLeThemeNeClignotePas() {
        // La démonstration passe au sombre à l'instant où le rond se met à tourner.
        ouvrir("halo", "Tes repas du jour")
        let carte = app.staticTexts["Tes repas du jour"].firstMatch.frame, rond = app.buttons["Mon profil"].frame
        let blanc = [255, 255, 255], surface = Int(carte.width * carte.height)
        var clairs: [Int] = [], tours: [Int] = []
        for _ in 0..<12 {
            clairs.append(points(carte, de: blanc))
            tours.append(points(CGRect(x: rond.minX, y: rond.minY, width: rond.width, height: rond.height / 4), de: [0xA6, 0xBA, 0x55]))
            attendre(0.05)
        }
        photo("theme-sombre")
        XCTAssertLessThan(clairs.max() ?? .max, 3 * surface, "l'écran repasse au clair : \(clairs)")
        XCTAssertLessThan((clairs.max() ?? 0) - (clairs.min() ?? 0), surface, "les couleurs bougent encore : \(clairs)")
        XCTAssertGreaterThan((tours.max() ?? 0) - (tours.min() ?? 0), 20, "le rond de synchro ne tourne plus : \(tours)")
    }

    // MARK: La visite guidée

    /// Suit la visite d'un écran, de la première étape à la dernière : à chacune, le cadre entoure l'élément dont parle la bulle
    /// (`dedans` : des textes de cet élément) et rien de plus (`haut` : sa hauteur au plus), et aucune étape n'est sautée.
    private func visiter(_ ecran: String, _ attendus: [(titre: String, dedans: [String], haut: CGFloat)]) {
        let titre = app.staticTexts["visite-titre"], cadre = app.otherElements["visite-cadre"]
        var fautes: [String] = []
        guard titre.waitForExistence(timeout: 20) else { return XCTFail("la visite de « \(ecran) » ne part pas") }
        for (k, attendu) in attendus.enumerated() {
            let la = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", attendu.titre), object: titre)
            let arrive = XCTWaiter().wait(for: [la], timeout: 6) == .completed
            attendre(0.6)
            photo("visite-\(ecran)-\(k + 1)")
            guard arrive else { fautes.append("étape \(k + 1) : « \(titre.exists ? titre.label : "rien") » au lieu de « \(attendu.titre) »"); break }
            if !app.staticTexts["\(k + 1) sur \(attendus.count)"].exists { fautes.append("« \(attendu.titre) » n'est pas l'étape \(k + 1) sur \(attendus.count)") }
            let f = cadre.frame
            if f.height > attendu.haut || f.height < 20 { fautes.append("« \(attendu.titre) » : un cadre de \(Int(f.width)) × \(Int(f.height))") }
            if !app.frame.contains(f.insetBy(dx: 1, dy: 1)) { fautes.append("« \(attendu.titre) » : le cadre sort de l'écran") }
            for texte in attendu.dedans {
                // Le même mot peut être ailleurs dans la page : il en faut un dans le cadre.
                let tous = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR placeholderValue CONTAINS[c] %@", texte, texte)).allElementsBoundByIndex.map(\.frame)
                if !tous.contains(where: { f.insetBy(dx: -3, dy: -3).contains(CGPoint(x: $0.midX, y: $0.midY)) && $0.height <= f.height + 12 }) {
                    fautes.append("« \(attendu.titre) » n'entoure pas « \(texte) » : cadre \(f), textes \(tous.prefix(3))")
                }
            }
            app.buttons[k == attendus.count - 1 ? "Compris" : "Suivant"].tap()
        }
        attendre(1)
        if titre.exists { fautes.append("la visite ne se ferme pas") }
        photo("visite-\(ecran)-fin")
        XCTAssertEqual(fautes, [], "la visite de « \(ecran) »")
    }

    /// Jour : chaque bulle parle de ce qu'elle éclaire, et la visite ne revient pas.
    func testLaVisiteDeJour() {
        ouvrir("visite-jour", "Tes repas du jour")
        visiter("jour", [("Ton niveau", ["Palier "], 80), ("Ta semaine", ["% de l'objectif"], 110), ("Ce que tu as mangé", [], 160), ("Ce qu'il te reste", ["Protéines", "Glucides", "Lipides"], 190),
                         ("Moi, Hector", ["Hector"], 190), ("Tes pas et ton eau", ["pas", "eau"], 260), ("Tes quatre repas", ["Petit-déjeuner", "Dîner", "notés"], 260), ("Le bouton rouge", ["Ajouter un repas"], 100)])
        // Revenir sur Jour ne la relance pas.
        app.buttons["Progrès"].firstMatch.tap()
        attendre(2)
        if app.buttons["Passer"].exists { app.buttons["Passer"].tap() }
        app.buttons["Jour"].firstMatch.tap()
        attendre(3)
        XCTAssertFalse(app.staticTexts["visite-titre"].exists, "déjà vue")
    }

    func testLaVisiteDeLAjout() {
        ouvrir("visite-ajout", "Terminé")
        visiter("ajout", [("Tout un repas d'un coup", ["Reprendre le repas"], 170), ("Ce que tu manges souvent", ["Ajouter : "], 700), ("Chercher", ["Chercher un aliment"], 80),
                          ("Plus rapide encore", ["Lire un code-barres", "Photo ou description", "Choisir une recette"], 90), ("Où tu en es", ["Terminé"], 100)])
    }

    /// Séance : la page défile toute seule jusqu'à ce que dit la bulle, puis remonte.
    func testLaVisiteDeSeance() {
        ouvrir("visite-seance", "Musculation")
        visiter("seance", [("Muscu ou cardio", ["Musculation", "Cardio"], 80), ("Les réglages", ["Réglages musculation"], 70), ("Tes gymbros", [], 130), ("Ta séance du jour", ["Commencer "], 300),
                           ("Tes muscles cette semaine", [], 520), ("Tes programmes", ["Mes programmes", "Appui long sur un programme"], 330), ("Créer un programme", ["Nouveau programme"], 80),
                           ("Ou le faire faire", ["Programme par IA"], 110)])
        XCTAssertTrue(app.buttons["Musculation"].firstMatch.isHittable, "revenue en haut")
    }

    /// La question des répétitions en réserve, la première fois qu'elle se pose ; puis, une fois répondue, la série à faire.
    func testLaVisiteDeLaSeanceEnCours() {
        ouvrir("visite-encours", "Développé couché avec barre")
        visiter("rir", [("Il t'en restait combien ?", ["en réserve"], 230)])
        bouton("2 en réserve").tap()
        visiter("encours", [("Le mouvement", [], 520), ("Règle ta série", ["Série 3 : changer le type", "La dernière fois", "Poids de la barre"], 230), ("Valider", ["Valider la série"], 90), ("Tes séries", ["Ajouter une série"], 110),
                            ("Toute la séance", ["Toute la séance"], 70)])
        // Les lignes des réglages sont l'une sous l'autre (la visite les avait posées l'une sur l'autre).
        XCTAssertGreaterThan(bouton("Poids de la barre").frame.midY, app.buttons["Série 3 : changer le type"].frame.midY + 60)
        // Les deux sont vues : la série suivante se valide sans rien par-dessus.
        bouton("Valider la série").tap()
        attendre(3)
        photo("visite-encours-repos")
        XCTAssertGreaterThan(app.buttons["0 en réserve"].frame.minY, app.staticTexts["Il t'en restait combien ?"].firstMatch.frame.maxY - 1, "la question au-dessus des ronds")
        XCTAssertFalse(app.staticTexts["visite-titre"].exists, "déjà vues")
    }

    func testLaVisiteDeProgres() {
        ouvrir("visite-progres", "Où tu en es")
        visiter("progres", [("Ton chemin", [], 330), ("Ton poids", ["Poids, "], 110), ("Tes repas", ["Repas, "], 110), ("Ta force", ["Force, "], 110), ("Ton cardio", ["Cardio, "], 110), ("Un seul conseil", [], 220)])
    }

    /// La première journée guidée : son bouton mène à ce qu'elle propose, la croix la range.
    func testLaPremiereJourneeGuidee() {
        ouvrir("premiers-pas", "Ta première journée · 1 sur")
        photo("premiere-journee")
        XCTAssertTrue(contenant("sans lui, je ne peux pas te conseiller").exists, "à quoi sert ce qu'elle propose")
        app.buttons["On y va"].tap()
        XCTAssertTrue(app.buttons["Terminé"].waitForExistence(timeout: 8), "la fenêtre d'ajout")
        attendre(1)
        app.buttons["Terminé"].tap()
        attendre(1.5)
        let croix = app.buttons["Ranger la première journée"]
        XCTAssertTrue(croix.isHittable, "elle attend toujours")
        croix.tap()
        attendre(1)
        XCTAssertFalse(contenant("Ta première journée").exists, "rangée")
    }

    /// Les jours de séance et le programme de chacun se choisissent dans le profil ; l'onglet Séance suit. Le compte de démonstration
    /// s'entraîne le mardi (aujourd'hui), le jeudi et le samedi.
    func testLesJoursDeSeanceSeChoisissent() {
        ouvrir("seances-prevues", "Repérés sur tes")
        /// La ligne d'un jour, sous « Programme de chaque jour » (la roulette de Jour, dessous, écrit aussi la date).
        func ligne(_ jour: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label MATCHES '.*[0-9].*')", jour)).firstMatch
        }
        photo("jours-reperes")
        XCTAssertTrue(contenant("mardi (Haut du corps)").exists, "les jours repérés, avec leur programme")
        // Choisir ses jours : ceux repérés sont déjà cochés, on ajoute le lundi.
        app.buttons["Choisis"].firstMatch.tap()
        attendre(1)
        for (jour, coche) in [("lundi", false), ("mardi", true), ("jeudi", true), ("samedi", true), ("dimanche", false)] {
            XCTAssertEqual(app.buttons[jour].firstMatch.isSelected, coche, "\(jour) mal coché")
        }
        app.buttons["lundi"].firstMatch.tap()
        attendre(1)
        XCTAssertTrue(app.buttons["lundi"].firstMatch.isSelected, "le lundi est choisi")
        photo("jours-choisis")
        // Le programme du mardi : les jambes à la place du haut du corps.
        let mardi = ligne("Mardi")
        amener(mardi)
        XCTAssertTrue(ligne("Lundi").exists, "le lundi a sa ligne")
        mardi.tap()
        let jambes = app.buttons["Jambes"].firstMatch
        XCTAssertTrue(jambes.waitForExistence(timeout: 5), "le menu des programmes")
        photo("programme-du-mardi")
        jambes.tap()
        attendre(1.5)
        photo("programme-choisi")
        app.buttons["Fermer"].firstMatch.tap()
        attendre(1.5)
        XCTAssertTrue(bouton("Commencer Jambes").waitForExistence(timeout: 8), "la séance du jour suit le programme choisi")
        XCTAssertTrue(contenant("Séance du jour").exists)
        photo("seance-du-jour-suit")
        // Pas de séance aujourd'hui : l'onglet Séance passe à la prochaine, le jeudi. Et retour.
        for (geste, titre) in [("Pas de séance aujourd'hui", "Prochaine séance"), ("J'ai une séance aujourd'hui", "Séance du jour")] {
            app.buttons["Réglages musculation"].tap()
            app.buttons["Jours"].firstMatch.tap()
            let b = app.buttons[geste].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 8), "« \(geste) » dans les réglages de musculation")
            attendre(2)
            amener(b)
            b.tap()
            attendre(1)
            app.buttons["Fermer"].firstMatch.tap()
            attendre(1.5)
            XCTAssertTrue(contenant(titre).waitForExistence(timeout: 5), "« \(geste) » : \(titre)")
        }
        photo("seance-du-jour-remise")
    }

    /// Le halo de la photo de profil tient dans l'en-tête, sans être coupé.
    func testLeHaloDeLaPhotoEstEntier() {
        ouvrir("repas", "Mon profil")
        let photoProfil = app.buttons["Mon profil"]
        XCTAssertTrue(photoProfil.waitForExistence(timeout: 10))
        photo("en-tete-photo")
        // Le trait du halo passe entre 19 et 22 points du centre : la même teinte tout autour, jusqu'à son bord.
        let r = photoProfil.frame, bord: CGFloat = 21.5
        let gauche = couleur(r.midX - bord, r.midY)
        for (nom, dx, dy) in [("haut", 0, -bord), ("bas", 0, bord), ("droite", bord, 0)] {
            let c = couleur(r.midX + dx, r.midY + dy)
            let ecart = zip(c, gauche).map { abs($0 - $1) }.max() ?? 255
            XCTAssertLessThan(ecart, 40, "halo coupé (\(nom)) : \(c) au lieu de \(gauche)")
        }
        // … et ce n'est pas la couleur du fond.
        let fond = couleur(r.midX, r.midY - 60)
        XCTAssertGreaterThan(zip(fond, gauche).map { abs($0 - $1) }.max() ?? 0, 40, "pas de halo : \(gauche), fond \(fond)")
    }

    /// La couleur (rouge, vert, bleu) d'un point de l'écran.
    private func couleur(_ x: CGFloat, _ y: CGFloat) -> [Int] {
        guard let entiere = XCUIScreen.main.screenshot().image.cgImage else { return [0, 0, 0] }
        let echelle = CGFloat(entiere.width) / app.frame.width
        guard let point = entiere.cropping(to: CGRect(x: (x * echelle).rounded(), y: (y * echelle).rounded(), width: 1, height: 1)) else { return [0, 0, 0] }
        var octets = [UInt8](repeating: 0, count: 4)
        octets.withUnsafeMutableBytes { place in
            let toile = CGContext(data: place.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            toile?.draw(point, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return octets.prefix(3).map(Int.init)
    }

    /// Combien de points de cette zone de l'écran ont à peu près cette couleur.
    private func points(_ zone: CGRect, de teinte: [Int]) -> Int {
        guard let entiere = XCUIScreen.main.screenshot().image.cgImage else { return 0 }
        let echelle = CGFloat(entiere.width) / app.frame.width
        let cadre = CGRect(x: zone.minX * echelle, y: zone.minY * echelle, width: zone.width * echelle, height: zone.height * echelle).integral
        guard let bout = entiere.cropping(to: cadre) else { return 0 }
        var octets = [UInt8](repeating: 0, count: bout.width * bout.height * 4)
        octets.withUnsafeMutableBytes { place in
            let toile = CGContext(data: place.baseAddress, width: bout.width, height: bout.height, bitsPerComponent: 8, bytesPerRow: bout.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            toile?.draw(bout, in: CGRect(x: 0, y: 0, width: bout.width, height: bout.height))
        }
        return stride(from: 0, to: octets.count, by: 4).filter { i in teinte.indices.allSatisfy { abs(Int(octets[i + $0]) - teinte[$0]) <= 45 } }.count
    }

    private func litres(_ texte: String) -> Double {
        let t = texte.replacingOccurrences(of: "Eau bue : ", with: "").prefix { $0.isNumber || $0 == "," }
        return Double(t.replacingOccurrences(of: ",", with: ".")) ?? -1
    }
}
