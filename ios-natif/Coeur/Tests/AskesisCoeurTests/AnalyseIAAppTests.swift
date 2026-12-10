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
        // « Pomme » est dans la base (même nom) ; « Riz basmati » aussi, sous un autre nom (« Riz basmati, cru »).
        await faux.scripterIA([reponse(aliments([("Pomme", 150, 52, 0.3, 14, 0.2), ("Riz basmati", 100, 130, 2.7, 28, 0.3)])),
                               (200, ["candidates": [["content": ["parts": [["text": "{\"choix\": [{\"aliment\": 1, \"entree\": 1}]}"]]]]]])])
        await m.analyser()
        await accord.value
        XCTAssertNil(m.erreur)
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertNotNil(a.accordIADonne)
        XCTAssertEqual(m.detecte.aliments.count, 2)
        XCTAssertEqual(m.detecte.aliments[0].nom, "Pomme")
        XCTAssertEqual(m.detecte.aliments[0].source, "Ta base")
        XCTAssertEqual(m.detecte.aliments[0].kcal100, 54)
        // Le choix de l'IA : « Riz basmati » devient l'entrée 1 de la base.
        XCTAssertEqual(m.detecte.aliments[1].nom, "Riz basmati, cru")
        XCTAssertEqual(m.detecte.aliments[1].kcal100, 352)
        XCTAssertTrue(m.detecte.aliments.allSatisfy(\.cherche))
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 2)
        XCTAssertEqual(demandes[0]["tache"]?.texte, "photo")
        XCTAssertEqual(demandes[0]["candidats"]?.nombre, 3)
        XCTAssertNotNil(demandes[0]["suivi"]?.texte)
        XCTAssertNil(demandes[1]["suivi"])
        XCTAssertTrue(demandes[0]["parts"]?.liste?.first?["text"]?.texte?.contains("Pomme et riz basmati") ?? false)

        // Les quantités se règlent, puis le repas s'ajoute.
        m.regler(0, "200")
        m.pas(1, sens: 1)
        XCTAssertEqual(m.detecte.aliments[0].grammes, 200)
        XCTAssertEqual(m.detecte.aliments[1].grammes, 130)   // 100 g + 20 % de marge, puis au multiple de 10 suivant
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
        m.description = "un bol de soupe maison"
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(aliments([("Soupe maison", 300, 40, 2, 6, 1)]))])
        await m.analyser()
        XCTAssertEqual(m.etat, .resultat)
        // Aucune entrée dans la base : l'aliment est créé avec l'estimation de l'IA, si elle tient debout.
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
        XCTAssertEqual(partages.first?["nom"]?.texte, "Soupe maison")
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
        XCTAssertTrue(texte.hasPrefix("La photo donne 3\u{a0}888 kcal en tout"), texte)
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
}
