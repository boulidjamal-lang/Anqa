import XCTest

/// Ce qu'on tape, ce qu'on corrige et ce qu'on atteint d'un geste, touchés par un doigt simulé sur le compte de démonstration : une
/// saisie ne se perd pas, une pesée s'efface, un aliment change de repas, une séance finie se corrige, l'appui long ouvre ses raccourcis.
final class SaisiesTests: TestAvecLApp {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func ouvrir(_ ecran: String, _ repere: String, avec reglages: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-demo", ecran] + reglages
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

    /// « 185 » pour 18,5 % de masse grasse : refusé, la feuille reste ouverte ; une valeur loin de la dernière demande ; corrigée, elle passe.
    func testUneMesureImpossibleEstRefusee() {
        ouvrir("mesures", "Composition (corps entier)")
        let feuille = app.navigationBars["Mesures"], gras = app.textFields.element(boundBy: 1)
        taper("185", dans: gras)
        app.buttons["Enregistrer"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Valeur impossible"].waitForExistence(timeout: 5), "la valeur impossible n'est pas arrêtée")
        photo("mesure-impossible")
        app.alerts.buttons["Corriger"].tap()
        attendre(1)
        XCTAssertTrue(feuille.exists)
        XCTAssertEqual(gras.value as? String, "185", "ce qui était tapé est toujours là")
        taper("45", dans: gras)
        app.buttons["Enregistrer"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Tu confirmes ?"].waitForExistence(timeout: 5), "la valeur étonnante passe sans question")
        photo("mesure-etonnante")
        app.alerts.buttons["Corriger"].tap()
        attendre(1)
        taper("18", dans: gras)
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(1.5)
        XCTAssertFalse(app.alerts.firstMatch.exists, "aucune question pour une valeur ordinaire")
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

    /// Les valeurs d'un aliment, d'après son étiquette : le champ vidé attend le nouveau nombre, il ne reprend pas l'ancien.
    func testCorrigerLesValeursDUnAliment() {
        ouvrir("quantite", "Enregistrer")
        let volet = contenant("Corriger les valeurs")
        amener(volet)
        volet.tap()
        attendre(1)
        let calories = champ("Calories pour 100")
        amener(calories)
        calories.tap()
        attendre(1)
        calories.typeText(XCUIKeyboardKey.delete.rawValue)
        attendre(0.6)
        photo("valeur-videe")
        calories.typeText("145")
        attendre(0.6)
        photo("valeur-corrigee")
        XCTAssertEqual(calories.value as? String, "145", "l'ancien nombre est revenu dans le champ vidé")
        XCTAssertTrue(contenant("261").exists, "les calories de la portion suivent")
    }

    /// La recherche d'un gymbro garde chaque lettre, même tapée vite.
    func testChercherUnGymbroGardeChaqueLettre() {
        ouvrir("gymbro-amis", "Mes gymbros")
        let nom = app.textFields.firstMatch
        amener(nom)
        taper("lea.muscu.paris", dans: nom)
        XCTAssertEqual(nom.value as? String, "lea.muscu.paris")
        photo("gymbro-cherche")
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
        XCTAssertTrue(app.navigationBars["Pesée"].waitForExistence(timeout: 5), "la correction ne s'ouvre pas")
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
        XCTAssertTrue(app.navigationBars["Corriger"].waitForExistence(timeout: 8), "la correction ne s'ouvre pas")
        attendre(1)
        let reps = champ("Répétitions de la série 1")
        amener(reps)
        taper("15", dans: reps)
        XCTAssertEqual(reps.value as? String, "15")
        photo("correction-tapee")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(2)
        photo("correction-faite")
        XCTAssertFalse(app.navigationBars["Corriger"].exists)
        XCTAssertNotEqual(contenant("Volume total").label, volume, "le volume suit la correction")
    }

    /// Une séance oubliée, notée après coup, avec les dernières charges de son programme : elle rejoint l'historique.
    func testNoterUneSeanceDejaFaite() {
        ouvrir("seance", "Séance du jour")
        amener(bouton("Séances passées"))
        let avant = bouton("Séances passées").label
        ouvrir("seance-deja-faite", "Séance passée")
        photo("deja-faite")
        app.buttons["Enregistrer"].firstMatch.tap()
        attendre(2)
        XCTAssertFalse(app.navigationBars["Séance passée"].exists, "la séance n'est pas enregistrée")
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

    /// Noter du cardio : le sport, qui part de la dernière fois ; la durée et la distance au pouce ou au clavier ; le ressenti ; la séance
    /// est notée, puis se rouvre sur ses valeurs.
    func testNoterDuCardio() {
        ouvrir("saisiecardio", "Tu as fait quoi")
        photo("cardio-1-sport")
        // Les mêmes noms sont dans la page, sous la feuille : le sien est celui qui se touche.
        func sport(_ nom: String) -> XCUIElement { app.buttons.matching(identifier: nom).allElementsBoundByIndex.last { $0.isHittable } ?? app.buttons[nom].firstMatch }
        sport("Rameur").tap()
        attendre(0.5)
        XCTAssertTrue(sport("Rameur").isSelected, "le sport choisi s'annonce")
        XCTAssertTrue(contenant("25 min · 2:30").exists, "la dernière fois au rameur")
        sport("Course").tap()
        attendre(0.5)
        XCTAssertTrue(contenant("La dernière fois").exists)
        app.buttons["Continuer"].tap()
        XCTAssertTrue(contenant("Bien joué").waitForExistence(timeout: 5))
        attendre(0.8)
        photo("cardio-2-seance")
        let duree = app.textFields["Durée"], distance = app.textFields["Distance"]
        let avant = Double((duree.value as? String) ?? "") ?? -1
        XCTAssertGreaterThan(avant, 0, "la durée part de la dernière fois")
        app.buttons["Durée : plus"].tap()
        attendre(0.4)
        XCTAssertGreaterThan(Double((duree.value as? String) ?? "") ?? -1, avant)
        // Au bout du nombre, sans toucher le « + » : la touche d'effacement le vide en entier.
        distance.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).tap()
        attendre(0.8)
        distance.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "9,4")
        photo("cardio-3-clavier")
        let ok = app.buttons["OK"].firstMatch
        XCTAssertFalse(ok.frame.intersects(app.buttons["Enregistrer"].frame), "le « OK » du clavier ne couvre pas « Enregistrer »")
        ok.tap()
        attendre(0.8)
        let intense = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Intense'")).firstMatch
        intense.tap()
        attendre(0.4)
        XCTAssertTrue(intense.isSelected, "le ressenti choisi s'annonce")
        photo("cardio-4-pret")
        app.buttons["Enregistrer"].tap()
        attendre(2)
        photo("cardio-5-note")
        let ligne = app.buttons.matching(NSPredicate(format: "label CONTAINS '9,4 km'")).firstMatch
        for _ in 0..<6 where !ligne.exists || !ligne.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(ligne.exists, "la séance est dans la liste")
        ligne.tap()
        XCTAssertTrue(contenant("Modifier la séance").waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Distance"].value as? String, "9,4")
        photo("cardio-6-modifier")
        app.buttons["Options de la séance"].tap()
        attendre(0.8)
        app.buttons["Supprimer la séance"].tap()
        attendre(1.5)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS '9,4 km'")).firstMatch.exists)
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

    /// Une ligne touchée se teinte sous le doigt, en clair et en sombre : son fond est celui de l'app (`FondDeLigne`), il doit suivre.
    func testUneLigneToucheeSeTeinte() {
        for theme in ["clair", "sombre"] {
            // Sa ligne est tout en bas du profil : la liste ne la crée qu'une fois la page défilée.
            ouvrir("profil", "Ma vitrine", avec: ["-mc_theme", theme])
            let ligne = bouton("Affichage et aide")
            amener(ligne)
            attendre(1)
            // Dans la marge de gauche de la ligne : rien que son fond.
            let point = CGPoint(x: 24, y: ligne.frame.midY)
            let largeur = app.frame.width
            let avant = couleur(XCUIScreen.main.screenshot(), point, largeur)
            let vues = photosPendant { ligne.press(forDuration: 1.5) }.map { couleur($0, point, largeur) }
            let ecart = vues.map { zip($0, avant).map { abs($0 - $1) }.max() ?? 0 }.max() ?? 0
            print("LIGNE|\(theme)|avant \(avant)|pendant \(vues)")
            photo("ligne-\(theme)")
            XCTAssertGreaterThan(ecart, 6, "en \(theme), la ligne ne montre pas qu'on la touche : \(avant), \(vues)")
        }
    }

    /// L'historique d'un exercice passe sur un autre, choisi dans la bibliothèque : la fiche montre aussitôt ses séances là-bas.
    func testTransfererLHistorique() {
        ouvrir("seance", "Séance du jour")
        let ligne = bouton("Bibliothèque d'exercices")
        amener(ligne)
        ligne.tap()
        XCTAssertTrue(app.navigationBars["Bibliothèque"].waitForExistence(timeout: 8))
        // Parmi ceux qu'elle a déjà faits.
        app.segmentedControls.buttons["Pratiqués"].tap()
        attendre(1)
        amener(bouton("Tirage vertical à la poulie"))
        bouton("Tirage vertical à la poulie").tap()
        XCTAssertTrue(app.navigationBars["Tirage vertical à la poulie"].waitForExistence(timeout: 8))
        app.segmentedControls.buttons["Historique"].tap()
        let transferer = bouton("Transférer vers un autre exercice")
        XCTAssertTrue(transferer.waitForExistence(timeout: 5))
        photo("transfert-historique")
        transferer.tap()
        XCTAssertTrue(app.navigationBars["Exercices"].waitForExistence(timeout: 8))
        // La bibliothèque est encore dessous : le champ de recherche qu'on peut toucher est celui du choix.
        let champ = app.searchFields.allElementsBoundByIndex.first { $0.isHittable } ?? app.searchFields.firstMatch
        champ.tap()
        attendre(1)
        champ.typeText("tirage vertical divergent")
        attendre(1.5)
        bouton("Tirage vertical divergent à la machine").tap()
        let question = app.alerts["Transférer l'historique ?"]
        XCTAssertTrue(question.waitForExistence(timeout: 8))
        photo("transfert-question")
        question.buttons["Transférer, et dans mon programme aussi"].tap()
        XCTAssertTrue(app.navigationBars["Tirage vertical divergent à la machine"].waitForExistence(timeout: 8), "la fiche montre l'exercice d'arrivée")
        XCTAssertTrue(contenant("kg × rép.").waitForExistence(timeout: 5), "avec ses séances")
        photo("transfert-fait")
    }

    /// La bibliothèque des exercices s'ouvre, défile et se cherche sans accroc, et la fiche d'un exercice montre son geste sans attendre.
    /// L'app mesure elle-même ce que l'écran a perdu (`MesureFluidite`) et le temps que met le geste (`VueGeste.mesurer`).
    func testLaBibliothequeEstFluide() {
        ouvrir("seance", "Séance du jour", avec: ["-mesurer", "oui"])
        var maintenant = 0
        /// Ce que l'écran est resté figé depuis la dernière lecture, en tout et au plus long, en millisecondes.
        func lire(_ cas: String) -> (perdu: Int, pire: Int) {
            attendre(0.6)
            let mots = contenant("FLUIDITE ").label.split(separator: " ").dropFirst().map(String.init)
            let trous = mots.dropFirst().compactMap { mot -> Int? in
                let p = mot.split(separator: ":").compactMap { Int($0) }
                return p.count == 2 && p[0] > maintenant ? p[1] : nil
            }
            maintenant = Int(mots.first ?? "") ?? maintenant
            let resultat = (perdu: trous.reduce(0, +), pire: trous.max() ?? 0)
            print("BIBLIOTHEQUE|\(cas)|perdu \(resultat.perdu)|pire \(resultat.pire)|\(trous)")
            return resultat
        }
        let ligne = bouton("Bibliothèque d'exercices")
        amener(ligne)
        _ = lire("avant")
        print("BIBLIOTHEQUE|vingt lignes|\(contenant("FLUIDITE ").value as? String ?? "?")")
        ligne.tap()
        XCTAssertTrue(app.navigationBars["Bibliothèque"].waitForExistence(timeout: 8))
        attendre(1)
        _ = lire("ouverture")
        for _ in 0..<8 { app.swipeUp(velocity: .fast) }
        photo("bibliotheque-defilee")
        _ = lire("défilement")
        app.searchFields.firstMatch.tap()
        attendre(1)
        app.searchFields.firstMatch.typeText("curl marteau")
        attendre(1)
        photo("bibliotheque-cherchee")
        _ = lire("recherche")
        // La recherche ramène à ses premiers résultats, même du milieu de la liste.
        let premier = bouton("Curl marteau")
        XCTAssertGreaterThan(premier.frame.minY, app.searchFields.firstMatch.frame.maxY, "le premier résultat est sous la barre de recherche")
        premier.tap()
        let geste = contenant("Le geste : ")
        XCTAssertTrue(geste.waitForExistence(timeout: 8), "la fiche s'ouvre sur le geste")
        attendre(3)
        photo("bibliotheque-fiche")
        _ = lire("fiche")
        print("BIBLIOTHEQUE|geste|\(geste.label)|\(geste.value as? String ?? "?")")
    }
}
