import XCTest
@testable import AskesisCoeur

/// L'analyse d'un repas de bout en bout face au faux serveur : l'accord demandé avant le premier envoi, l'attente, la
/// liste des aliments reconnus (avec leurs vraies valeurs cherchées dans la base), les quantités réglées, l'ajout au repas ou
/// la création de la recette, la question quand la photo donne trop de calories, les refus du serveur.
final class AnalyseIAAppTests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-analyse-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func app(_ faux: any Transport) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        return a
    }

    private func serveurPret() async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        await faux.poser("aliments_base", Demonstration.base())
        return faux
    }

    @MainActor
    private func connecte(_ faux: FauxSupabase) async -> Application {
        let a = app(faux)
        await a.demarrer()
        let r = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(r)
        // L'IA du compte a répondu (le client la lit au lancement).
        for _ in 0..<100 where a.clientIA?.etat == nil { try? await Task.sleep(for: .milliseconds(10)) }
        return a
    }

    /// Répond à la question de l'accord dès qu'elle est posée.
    @MainActor
    private func repondreALAccord(_ a: Application, _ accepte: Bool) -> Task<Void, Never> {
        Task { @MainActor in
            for _ in 0..<400 {
                if a.accordIAEnAttente { a.repondreAccordIA(accepte); return }
                try? await Task.sleep(for: .milliseconds(5))
            }
        }
    }

    private func reponse(_ texte: String) -> (Int, JSONValeur) {
        (200, ["candidates": [["content": ["parts": [["text": .texte(texte)]]]]], "pro": false, "restant": 2])
    }

    private func aliments(_ l: [(String, Double, Double, Double, Double, Double)], type: String = "aliment") -> String {
        let a: [JSONValeur] = l.map { ["name": .texte($0.0), "grams": .nombre($0.1), "marge": 0, "kcal100": .nombre($0.2), "p100": .nombre($0.3), "c100": .nombre($0.4), "f100": .nombre($0.5)] }
        return JSONValeur.objet(["type": .texte(type), "nom": "Mon plat", "aliments": .liste(a)]).json
    }

    @MainActor
    private func repasDuJour(_ a: Application, _ repas: String = "lunch") -> [JSONValeur] {
        a.depot?.coffre.journees[jour]?["meals"]?[repas]?.liste ?? []
    }

    @MainActor
    func testAnalyserUnRepasPuisLAjouter() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Pomme et riz basmati"
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertEqual(m.essais, "3 essais IA gratuits ce mois-ci")
        // L'accord est demandé avant le premier envoi.
        let accord = repondreALAccord(a, true)
        // « Pomme » est dans la base (même nom) ; « Riz basmati » n'y est que sous un autre nom (« Riz basmati, cru ») :
        // il prend les valeurs de CIQUAL (riz basmati cuit). Plus de second appel à l'IA pour choisir.
        await faux.scripterIA([reponse(aliments([("Pomme", 150, 52, 0.3, 14, 0.2), ("Riz basmati", 100, 130, 2.7, 28, 0.3)]))])
        await m.analyser()
        await accord.value
        XCTAssertNil(m.erreur)
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertNotNil(a.accordIADonne)
        XCTAssertEqual(m.detecte.aliments.count, 2)
        XCTAssertEqual(m.detecte.aliments[0].nom, "Pomme")
        XCTAssertEqual(m.detecte.aliments[0].source, "Ta base")
        XCTAssertEqual(m.detecte.aliments[0].kcal100, 54)
        XCTAssertEqual(m.detecte.aliments[1].nom, "Riz basmati")
        XCTAssertEqual(m.detecte.aliments[1].kcal100, 117)
        XCTAssertEqual(m.detecte.aliments[1].source, "CIQUAL (Anses)")
        XCTAssertTrue(m.detecte.aliments[1].propositions.contains { $0.nom == "Riz basmati, cru" })
        XCTAssertTrue(m.detecte.aliments.allSatisfy(\.cherche))
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 1)
        XCTAssertEqual(demandes[0]["tache"]?.texte, "photo")
        XCTAssertEqual(demandes[0]["candidats"]?.nombre, 3)
        XCTAssertNotNil(demandes[0]["suivi"]?.texte)
        XCTAssertTrue(demandes[0]["parts"]?.liste?.first?["text"]?.texte?.contains("Pomme et riz basmati") ?? false)

        // Les quantités se règlent, puis le repas s'ajoute.
        m.regler(0, "200")
        m.pas(1, sens: 1)
        XCTAssertEqual(m.detecte.aliments[0].grammes, 200)
        XCTAssertEqual(m.detecte.aliments[1].grammes, 110)   // les 100 g estimés (sans la marge), puis au multiple de 10 suivant
        XCTAssertEqual(m.bouton, "Ajouter au déjeuner")
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        let lunch = repasDuJour(a)
        XCTAssertEqual(lunch.count, 2)
        XCTAssertEqual(lunch[0]["name"]?.texte, "Pomme")
        XCTAssertEqual(lunch[0]["grams"]?.nombre, 200)
        XCTAssertEqual(lunch[0]["kcal"]?.nombre, 108)
    }

    @MainActor
    func testUnAlimentInconnuRejointLaBase() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "dinner")
        m.description = "un bol de mafé de Mamie"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Mafé de Mamie", 300, 40, 2, 6, 1)]))])
        await m.analyser()
        XCTAssertEqual(m.etat, .resultat)
        // Ni dans la base, ni dans CIQUAL : l'aliment est créé avec l'estimation de l'IA, si elle tient debout.
        XCTAssertTrue(m.detecte.aliments[0].nouveau)
        XCTAssertNil(m.detecte.aliments[0].source)
        let ligne = m.lignes[0]
        XCTAssertEqual(ligne.source, "valeurs estimées par l’IA")
        XCTAssertTrue(ligne.nouveau)
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        for _ in 0..<200 where (await faux.lignes("aliments_partages")).isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
        let partages = await faux.lignes("aliments_partages")
        XCTAssertEqual(partages.count, 1)
        XCTAssertEqual(partages.first?["nom"]?.texte, "Mafé de Mamie")
        XCTAssertEqual(partages.first?["source"]?.texte, "ia")
        XCTAssertEqual(partages.first?["kcal100"]?.nombre, 40)
        XCTAssertEqual(partages.first?["createur_id"]?.texte, "u1")
    }

    @MainActor
    func testUneRecetteDetectee() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Gratin dauphinois"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Pommes de terre", 300, 77, 2, 17, 0.1), ("Crème fraîche", 100, 292, 2.4, 2.8, 30)], type: "recette"))])
        await m.analyser()
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertTrue(m.detecte.estRecette)
        XCTAssertEqual(m.bouton, "Créer la recette et l'ajouter")
        m.nomRecette = "  Mon gratin "
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        XCTAssertEqual(a.recettesPerso.count, 1)
        XCTAssertEqual(Recettes.nom(a.recettesPerso[0]), "Mon gratin")
        XCTAssertEqual((a.recettesPerso[0]["ingredients"]?.liste ?? []).count, 2)
        // Une portion est notée au repas.
        XCTAssertEqual(repasDuJour(a).count, 1)
        XCTAssertEqual(repasDuJour(a)[0]["name"]?.texte, "Mon gratin")
    }

    @MainActor
    func testLaPhotoDonneTropDeCalories() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "un festin"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Pizza maison", 1200, 270, 11, 33, 10)]))])
        await m.analyser()
        let suite = await m.ajouter()
        guard case .question(let texte) = suite else { return XCTFail("une question était attendue : \(suite)") }
        // 1 200 g estimés (sans la marge) × 233 kcal pour 100 g (la pizza de CIQUAL).
        XCTAssertTrue(texte.hasPrefix("La photo donne 2\u{a0}796 kcal en tout"), texte)
        // C'est noté ; « Retirer » le défait.
        XCTAssertEqual(repasDuJour(a).count, 1)
        m.repondre(garder: false)
        XCTAssertEqual(repasDuJour(a).count, 0)
        XCTAssertNil(m.question)
        // « Garder » le laisse.
        _ = await m.ajouter()
        m.repondre(garder: true)
        XCTAssertEqual(repasDuJour(a).count, 1)
    }

    @MainActor
    func testLesRefusDuServeur() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        // Rien à analyser.
        await m.analyser()
        XCTAssertEqual(m.erreur, "Ajoute une photo, une description, ou les deux.")
        XCTAssertEqual(m.etat, .saisie)
        // L'accord refusé : rien n'est envoyé.
        m.description = "du riz"
        let refus = repondreALAccord(a, false)
        await m.analyser()
        await refus.value
        XCTAssertEqual(m.erreur, "Analyse annulée : rien n'a été envoyé.")
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertNil(a.accordIADonne)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
        // Les essais du mois utilisés.
        _ = repondreALAccord(a, true)
        await faux.scripterIA([(402, ["erreur": "Tes 3 essais IA du mois sont utilisés.", "code": "pro_requis", "restant": 0])])
        await m.analyser()
        XCTAssertEqual(m.erreur, "Tes 3 essais IA du mois sont utilisés : ils reviennent le mois prochain.")
        XCTAssertEqual(a.clientIA?.etat?.restant, 0)
        XCTAssertEqual(m.essais, "Essais IA du mois utilisés")
        // Rien de reconnu.
        await faux.scripterIA([reponse(aliments([]))])
        await m.analyser()
        XCTAssertEqual(m.erreur, "Aucun aliment détecté.")
        XCTAssertEqual(m.etat, .saisie)
    }

    @MainActor
    func testUnOubliSAjouteParSonNom() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "une pomme"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Pomme", 150, 52, 0.3, 14, 0.2)]))])
        await m.analyser()
        await m.ajouterParNom("Avocat")
        XCTAssertEqual(m.detecte.aliments.count, 2)
        XCTAssertEqual(m.detecte.aliments[1].nom, "Avocat")
        XCTAssertEqual(m.detecte.aliments[1].kcal100, 160)
        XCTAssertEqual(m.messageAjout, "")
        await m.ajouterParNom("Zzzxqw")
        XCTAssertEqual(m.detecte.aliments.count, 2)
        XCTAssertEqual(m.messageAjout, "Rien trouvé pour « Zzzxqw ». Essaie un autre nom.")
        m.retirer(0)
        XCTAssertEqual(m.detecte.aliments.map(\.nom), ["Avocat"])
        XCTAssertEqual(m.noteMarge, "")
    }

    @MainActor
    func testRetrouverUneAnalyseRestéeAuServeur() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let resultat: JSONValeur = ["candidates": [["content": ["parts": [["text": .texte(aliments([("Pomme", 150, 52, 0.3, 14, 0.2)]))]]]]]]
        let prete = AnalysePrete(suivi: SuiviIA(id: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", quand: 0, desc: "une pomme", repas: "snack", date: "2026-12-07"), resultat: resultat)
        let m = ModeleAnalyseIA.reprise(application: a, prete: prete)
        XCTAssertEqual(m.jour, "2026-12-07")
        XCTAssertEqual(m.repas, "snack")
        for _ in 0..<200 where m.etat != .resultat { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertEqual(m.detecte.aliments.map(\.nom), ["Pomme"])
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        XCTAssertEqual(a.depot?.coffre.journees["2026-12-07"]?["meals"]?["snack"]?.liste?.count, 1)
    }

    @MainActor
    func testRetirerLAccord() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        XCTAssertNil(a.accordIADonne)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "du riz"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Riz", 100, 130, 2.7, 28, 0.3)]))])
        await m.analyser()
        XCTAssertNotNil(a.accordIADonne)
        a.retirerAccordIA()
        XCTAssertNil(a.accordIADonne)
    }

    // MARK: Les bords du modèle de la fenêtre

    @MainActor
    func testLaDescriptionEstRognee() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        // Des espaces ne sont pas une description.
        m.description = "   "
        await m.analyser()
        XCTAssertEqual(m.erreur, "Ajoute une photo, une description, ou les deux.")
        XCTAssertEqual(m.etat, .saisie)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
        m.description = "  du riz  "
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Riz", 100, 130, 2.7, 28, 0.3)]))])
        await m.analyser()
        XCTAssertEqual(m.citation, "« du riz »")
        let demandes = await faux.demandesRecues()
        XCTAssertTrue(demandes[0]["parts"]?.liste?.first?["text"]?.texte?.contains("\"du riz\"") ?? false)
    }

    @MainActor
    func testL_IAPasPrete() async throws {
        let faux = await serveurPret()
        await faux.fixerEtatIA(["pret": false, "pro": false, "restant": 3, "suivi": true])
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "du riz"
        await m.analyser()
        XCTAssertEqual(m.erreur, "L'IA n'est pas activée sur ton compte.")
        XCTAssertEqual(m.etat, .saisie)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
    }

    /// « Arrêter » pendant l'attente d'une relance : dit simplement ; si la fenêtre s'est refermée entre-temps, rien à dire.
    @MainActor
    private func arreterPendantLaRelance(fermee: Bool) async throws -> ModeleAnalyseIA {
        let faux = await serveurPret()
        await faux.fixerEtatIA(["pret": true, "pro": false, "restant": 3, "suivi": false])
        let a = await connecte(faux)
        a.clientIA?.relances.delaisMs = [5000]
        _ = repondreALAccord(a, true)
        await faux.scripterIA([(500, ["erreur": "panne"]), (500, ["erreur": "panne"])])
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "du riz"
        let arret = Task { @MainActor in
            for _ in 0..<500 where m.noteRelance == nil { try? await Task.sleep(for: .milliseconds(10)) }
            if fermee { m.fermer() }
            m.arreter()
        }
        await m.analyser()
        await arret.value
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertNil(m.noteRelance)
        return m
    }

    @MainActor
    func testArreterPendantLesRelances() async throws {
        let m = try await arreterPendantLaRelance(fermee: false)
        XCTAssertEqual(m.erreur, "Analyse arrêtée.")
    }

    @MainActor
    func testArreterUneAnalyseDontLaFenetreEstFermee() async throws {
        let m = try await arreterPendantLaRelance(fermee: true)
        XCTAssertNil(m.erreur)
    }

    /// Une photo qui donne trop de calories : « Retirer » défait l'ajout, et seulement lui.
    @MainActor
    func testRetirerLesAlimentsAjoutesEnTropGardeLeReste() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        a.depot?.ajouterAliment(["name": "Pain", "grams": 50, "kcal": 120, "p": 4, "c": 24, "f": 1], jour: jour, repas: "lunch")
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "un festin"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Pizza maison", 1200, 270, 11, 33, 10), ("Frites maison", 500, 300, 4, 40, 14)]))])
        await m.analyser()
        let suite = await m.ajouter()
        guard case .question = suite else { return XCTFail("une question était attendue : \(suite)") }
        XCTAssertEqual(repasDuJour(a).compactMap { $0["name"]?.texte }, ["Pain", "Pizza maison", "Frites maison"])
        m.repondre(garder: false)
        XCTAssertEqual(repasDuJour(a).compactMap { $0["name"]?.texte }, ["Pain"])
    }

    /// Les ingrédients inconnus d'une recette rejoignent la base partagée, la recette elle-même non.
    @MainActor
    func testLesIngredientsInconnusDUneRecetteRejoignentLaBase() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "dinner")
        m.description = "ma soupe"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Soupe maison", 300, 40, 2, 6, 1), ("Croûtons maison", 30, 400, 10, 70, 8)], type: "recette"))])
        await m.analyser()
        XCTAssertTrue(m.detecte.estRecette)
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        for _ in 0..<300 where (await faux.lignes("aliments_partages")).count < 2 { try? await Task.sleep(for: .milliseconds(10)) }
        let partages = await faux.lignes("aliments_partages")
        XCTAssertEqual(Set(partages.compactMap { $0["nom"]?.texte }), ["Soupe maison", "Croûtons maison"])
        XCTAssertEqual(repasDuJour(a, "dinner").count, 1)
    }

    // MARK: Ce que l'application garde et partage

    @MainActor
    func testLeSuiviDUneAnalyseSeGardeSurLeDisque() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        XCTAssertNil(a.lireSuiviIA())
        a.garderSuiviIA(SuiviIA(id: "x1", quand: 5, desc: "du riz", repas: "lunch", date: jour))
        XCTAssertEqual(a.lireSuiviIA(), SuiviIA(id: "x1", quand: 5, desc: "du riz", repas: "lunch", date: jour))
        // On n'oublie que celle dont on parle.
        a.oublierSuiviIA("autre")
        XCTAssertEqual(a.lireSuiviIA()?.id, "x1")
        a.oublierSuiviIA("x1")
        XCTAssertNil(a.lireSuiviIA())
        a.garderSuiviIA(SuiviIA(id: "x2", quand: 6, desc: "", repas: "snack", date: jour))
        a.oublierSuiviIA(nil)
        XCTAssertNil(a.lireSuiviIA())
        // Une analyse retrouvée : « Voir » comme « × » ne la gardent plus.
        let prete = SuiviIA(id: "x3", quand: 7, desc: "une pomme", repas: "snack", date: jour)
        a.garderSuiviIA(prete)
        a.analysePrete = AnalysePrete(suivi: prete, resultat: .nul)
        XCTAssertEqual(a.prendreAnalysePrete()?.suivi.id, "x3")
        XCTAssertNil(a.analysePrete)
        XCTAssertNil(a.lireSuiviIA())
        a.garderSuiviIA(prete)
        a.analysePrete = AnalysePrete(suivi: prete, resultat: .nul)
        a.ignorerAnalysePrete()
        XCTAssertNil(a.analysePrete)
        XCTAssertNil(a.lireSuiviIA())
    }

    @MainActor
    func testUnAlimentNEstPartageQuUneFois() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        // Un plat en ingrédients n'est pas un aliment : il ne rejoint jamais la base.
        let gratin: JSONValeur = ["name": "Gratin", "grams": 300, "kcal": 500, "p": 20, "c": 40, "f": 25, "ingredients": [["nom": "Pomme de terre", "grammes": 200]]]
        await a.partagerAliment(gratin, source: "ia")
        let aucun = await faux.lignes("aliments_partages")
        XCTAssertEqual(aucun.count, 0)
        let soupe: JSONValeur = ["name": "Soupe maison", "grams": 300, "kcal": 120, "p": 6, "c": 18, "f": 3]
        await a.partagerAliment(soupe, source: "ia")
        let un = await faux.lignes("aliments_partages")
        XCTAssertEqual(un.count, 1)
        // Déjà vérifié : pas revu, même si la base l'a perdu depuis.
        await faux.poser("aliments_partages", [])
        await a.partagerAliment(soupe, source: "ia")
        let plus = await faux.lignes("aliments_partages")
        XCTAssertEqual(plus.count, 0)
    }
}

/// Ce que la liste des aliments reconnus montre de chacun : d'où viennent ses valeurs, comment son poids a été trouvé,
/// les autres entrées proposées ; et la note sous la liste.
final class LignesAnalyseIATests: XCTestCase {
    private func aliment(_ nom: String, marge: Double = 20, calcul: String = "", nb: Int = 1) -> AlimentDetecte {
        AlimentDetecte(nom: nom, grammes: 120, estime: 100, marge: marge, calcul: calcul, nbEstimations: nb, fourchette: nil, kcal100: 150, p100: 5, c100: 20, f100: 4)
    }

    private func entree(_ nom: String, _ kcal: Double) -> EntreeIA {
        EntreeIA(nom: nom, kcal100: kcal, p100: 1, c100: 1, f100: 1, source: "Ta base", enLigne: false, dansTaBase: true)
    }

    private func lignes(_ a: [AlimentDetecte]) -> [LigneAlimentIA] {
        var r = RepasDetecte()
        r.aliments = a
        return r.lignes
    }

    func testLeDetailDuPoids() {
        let l = lignes([aliment("A", calcul: "2 × 60 g", nb: 3), aliment("B"), aliment("C", marge: 0, calcul: "2 × 60 g", nb: 3), aliment("D", calcul: "2 × 60 g", nb: 2)])
        XCTAssertEqual(l[0].detail, "2 × 60 g → 100 g · +20 % · médiane de 3")
        XCTAssertEqual(l[1].detail, "100 g · +20 %")
        XCTAssertEqual(l[2].detail, "")
        XCTAssertEqual(l[3].detail, "2 × 60 g → 100 g · +20 % · médiane de 2")
        XCTAssertEqual(l[1].kcal, 180)
        XCTAssertEqual(l[1].grammes, 120)
    }

    func testD_OuViennentLesValeurs() {
        var nouveau = aliment("Nouveau"); nouveau.nouveau = true
        var enLigne = aliment("En ligne"); enLigne.nouveau = true; enLigne.source = "Open Food Facts"
        var base = aliment("Base"); base.source = "Ta base"
        var internet = aliment("Internet"); internet.source = "Open Food Facts"; internet.enLigne = true
        let attente = aliment("Attente")
        var cherche = aliment("Cherché"); cherche.cherche = true
        let l = lignes([nouveau, enLigne, base, internet, attente, cherche])
        XCTAssertEqual(l[0].source, "valeurs estimées par l’IA")
        XCTAssertFalse(l[0].enLigne)
        XCTAssertEqual(l[0].verification, "")
        XCTAssertTrue(l[0].nouveau)
        XCTAssertEqual(l[1].source, "Open Food Facts")
        XCTAssertTrue(l[1].enLigne)
        XCTAssertEqual(l[2].source, "Ta base")
        XCTAssertFalse(l[2].enLigne)
        XCTAssertEqual(l[2].verification, "")
        XCTAssertTrue(l[3].enLigne)
        XCTAssertEqual(l[4].source, "")
        XCTAssertEqual(l[4].verification, "recherche…")
        XCTAssertEqual(l[5].verification, "À vérifier · estimé")
    }

    func testLesAutresEntreesProposees() {
        var a = aliment("Riz"); a.cherche = true; a.choisi = "B"
        a.propositions = ["A", "B", "C", "D", "E", "F"].enumerated().map { entree($0.element, Double($0.offset)) }
        a.nomIA = "Riz cuit"
        var attente = a; attente.cherche = false; attente.choisi = nil; attente.nomIA = nil
        let l = lignes([a, attente])
        // Trois au plus, sans celle qui est déjà choisie, et leur rang parmi les propositions.
        XCTAssertEqual(l[0].autres.map(\.rang), [0, 2, 3])
        XCTAssertEqual(l[0].autres.map(\.nom), ["A", "C", "D"])
        XCTAssertEqual(l[0].autres.map(\.kcal), [0, 2, 3])
        XCTAssertEqual(l[0].creer, "Créer « Riz cuit »")
        XCTAssertEqual(l[1].autres, [])
        XCTAssertNil(l[1].creer)
    }

    func testLaNoteSousLaListe() {
        var r = RepasDetecte()
        XCTAssertEqual(r.noteMarge, "Aucun aliment : ajoute-en un ci-dessus.")
        r.aliments = [aliment("A", marge: 0)]
        XCTAssertEqual(r.noteMarge, "")
        r.aliments = [aliment("A", marge: 0), aliment("B", marge: 20)]
        XCTAssertEqual(r.noteMarge, "Poids comptés au haut de la marge d'erreur de l'IA, pour ne pas sous-estimer tes calories. Corrige-les si tu les connais.")
        var ramene = aliment("C", marge: 0); ramene.ramene = true
        r.aliments = [aliment("A", marge: 20), ramene]
        XCTAssertEqual(r.noteMarge, "Poids ramenés au total que tu as donné, dans les proportions vues par l'IA.")
    }
}
