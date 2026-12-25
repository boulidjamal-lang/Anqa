import XCTest
@testable import AskesisCoeur

/// Les analyses que l'IA fait des chiffres de la personne (sa période, sa journée, des idées de repas), face au faux serveur :
/// l'IA pas prête, rien à analyser, l'accord, la réponse, les refus. Les consignes elles-mêmes sont celles de l'appli web
/// (ProgresTests, JourneeIATests).
final class AnalysesIATests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-analyses-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func connecte(pret: Bool = true) async -> (Application, FauxSupabase) {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        await faux.poser("aliments_base", Demonstration.base())
        await faux.fixerEtatIA(["pret": .bool(pret), "pro": false, "restant": 3, "suivi": true])
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        await a.demarrer()
        let erreur = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(erreur)
        for _ in 0..<100 where a.clientIA?.etat == nil { try? await Task.sleep(for: .milliseconds(10)) }
        return (a, faux)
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

    /// Quelques jours bien remplis, pour qu'il y ait de quoi analyser.
    @MainActor
    private func remplir(_ a: Application, jours: Int = 4) throws {
        let depot = try XCTUnwrap(a.depot)
        for k in 1...jours {
            let d = Jours.decaler(jour, -k)
            depot.ajouterAliment(["name": "Riz", "grams": 300, "kcal": 800, "p": 20, "c": 160, "f": 4], jour: d, repas: "lunch")
            depot.ajouterAliment(["name": "Poulet", "grams": 200, "kcal": 1100, "p": 80, "c": 0, "f": 20], jour: d, repas: "dinner")
        }
    }

    // MARK: Analyser ma période, dans la conversation avec Hector

    /// La période demandée à Hector depuis Progrès (sans Apple Intelligence : par l'IA en ligne) ; rend la conversation.
    @MainActor
    private func analyserLaPeriode(_ a: Application, dans discussion: ModeleOlive? = nil) async throws -> ModeleOlive {
        let c = OliveParle.Contexte(pseudo: "moi.fit", heure: 18, kcalMange: 0, kcalCible: 2000, proteinesMange: 0, proteinesCible: 140, repasNotes: [],
                                    repasTotal: 4, pas: 0, eauBue: 0, eauBesoin: 2500, seancePrevue: nil, serie: 0)
        let hector = discussion ?? ModeleOlive(contexte: c) { try await a.reponseOlive($0) }
        let demande = try XCTUnwrap(ModeleProgres(application: a).demandeAnalyse())
        XCTAssertEqual(demande.question, "Analyse ma période : 9 nov. → 8 déc.")
        await hector.demander(demande.question, demande.preparation) { try await a.reponseOlive($0, tache: "periode") }
        XCTAssertFalse(hector.reflechit)
        return hector
    }

    @MainActor
    func testLIAPasPretePourLaPeriode() async throws {
        let (a, faux) = await connecte(pret: false)
        try remplir(a)
        let hector = try await analyserLaPeriode(a)
        XCTAssertEqual(hector.messages.last?.texte.hasPrefix("Pour discuter avec moi, active Apple Intelligence"), true)
        XCTAssertEqual(hector.messages.last?.erreur, true)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
    }

    @MainActor
    func testRienAAnalyserSurLaPeriode() async throws {
        let (a, faux) = await connecte()
        let hector = try await analyserLaPeriode(a)
        XCTAssertEqual(hector.messages.map(\.texte).suffix(2), ["Analyse ma période : 9 nov. → 8 déc.", AnalysePeriode.sansJournee])
        XCTAssertEqual(hector.messages.map(\.deMoi).suffix(2), [true, false])
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
    }

    @MainActor
    func testLIAAnalyseLaPeriode() async throws {
        let (a, faux) = await connecte()
        try remplir(a)
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse("  Belle régularité, continue.\n")])
        let hector = try await analyserLaPeriode(a)
        XCTAssertEqual(hector.messages.map(\.texte).suffix(2), ["Analyse ma période : 9 nov. → 8 déc.", "Belle régularité, continue."])
        var demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 1)
        XCTAssertEqual(demandes[0]["tache"]?.texte, "periode")
        XCTAssertNil(demandes[0]["candidats"])
        XCTAssertNil(demandes[0]["suivi"])
        XCTAssertTrue(demandes[0]["parts"]?.liste?.first?["text"]?.texte?.hasPrefix("Tu es un coach nutrition et préparateur physique.") ?? false)
        XCTAssertNotNil(a.accordIADonne)
        // On en reparle : la question suivante part avec ce qui vient d'être dit.
        await faux.scripterIA([reponse("Vise un skyr au goûter.")])
        await hector.envoyer("Et pour les protéines ?")
        demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.last?["tache"]?.texte, "journee")
        let suite = try XCTUnwrap(demandes.last?["parts"]?.liste?.first?["text"]?.texte)
        XCTAssertTrue(suite.contains("Hector : Belle régularité, continue."), suite)
        XCTAssertEqual(hector.messages.last?.texte, "Vise un skyr au goûter.")
    }

    @MainActor
    func testLesRefusDeLIAPourLaPeriode() async throws {
        let (a, faux) = await connecte()
        try remplir(a)
        // L'accord refusé : rien n'est envoyé.
        let refus = repondreALAccord(a, false)
        let hector = try await analyserLaPeriode(a)
        await refus.value
        XCTAssertEqual(hector.messages.last?.texte, "Analyse annulée : rien n'a été envoyé.")
        XCTAssertEqual(hector.messages.last?.erreur, true)
        var demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 0)
        // Les essais du mois utilisés.
        _ = repondreALAccord(a, true)
        await faux.scripterIA([(402, ["erreur": "Tes 3 essais IA du mois sont utilisés.", "code": "pro_requis", "restant": 0])])
        _ = try await analyserLaPeriode(a, dans: hector)
        XCTAssertEqual(hector.messages.last?.texte, "Tes 3 essais IA du mois sont utilisés : ils reviennent le mois prochain.")
        // Une panne : dite avec le préfixe de l'appli web.
        await faux.scripterIA([(500, ["erreur": "panne"])])
        _ = try await analyserLaPeriode(a, dans: hector)
        XCTAssertEqual(hector.messages.last?.texte, "Erreur Gemini : panne")
        demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 2)
    }

    // MARK: Analyser ma journée

    @MainActor
    func testLIAAnalyseLaJournee() async throws {
        let (a, faux) = await connecte()
        try remplir(a)
        let m = ModeleRepas(application: a)
        m.aller(Jours.decaler(jour, -1))
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse("\n Journée solide : continue.  ")])
        await m.analyserJour()
        XCTAssertEqual(m.analyseJour, .texte("Journée solide : continue."))
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 1)
        XCTAssertEqual(demandes[0]["tache"]?.texte, "journee")
        let consigne = try XCTUnwrap(demandes[0]["parts"]?.liste?.first?["text"]?.texte)
        XCTAssertTrue(consigne.hasPrefix("Tu es un coach nutrition & sport haut de gamme."), consigne)
        XCTAssertTrue(consigne.contains("Calories consommées: 1900 /"), consigne)
        XCTAssertTrue(consigne.contains("Sports: aucun."), consigne)
        // Une panne : dite avec le préfixe de l'appli web.
        await faux.scripterIA([(500, ["erreur": "panne"])])
        await m.analyserJour()
        XCTAssertEqual(m.analyseJour, .texte("Erreur Gemini : panne"))
    }

    @MainActor
    func testLIAPasPretePourLaJournee() async throws {
        let (a, faux) = await connecte(pret: false)
        let m = ModeleRepas(application: a)
        await m.analyserJour()
        XCTAssertEqual(m.alerteIA, "L'IA n'est pas activée sur ton compte.")
        XCTAssertEqual(m.analyseJour, .repos)
        let idees = ModeleIdeesRepas(application: a, jour: jour, repas: "lunch")
        await idees.chercher()
        XCTAssertEqual(idees.alerteIA, "L'IA n'est pas activée sur ton compte.")
        XCTAssertEqual(idees.etat, .repos)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
    }

    // MARK: Idées de repas

    @MainActor
    func testDesIdeesDeRepas() async throws {
        let (a, faux) = await connecte()
        let m = ModeleIdeesRepas(application: a, jour: jour, repas: "snack")
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse(#"Voici : [{"nom":"Skyr aux fruits","kcal":230.4,"p":24.6,"c":18.2,"f":4.4,"ingredients":["200 g de skyr","80 g de fruits rouges"]},{"nom":"Omelette","kcal":360,"p":22,"c":4,"f":28,"ingredients":["3 œufs"]}]"#)])
        await m.chercher()
        guard case .idees(let l) = m.etat else { return XCTFail("des idées étaient attendues : \(m.etat)") }
        XCTAssertEqual(l.map(\.nom), ["Skyr aux fruits", "Omelette"])
        XCTAssertEqual(l.map(\.meta), ["230 kcal · P 25g · G 18g · L 4g", "360 kcal · P 22g · G 4g · L 28g"])
        XCTAssertEqual(l.map(\.boutonIngredients), ["2 ingrédients", "1 ingrédient"])
        XCTAssertEqual(l[0].ingredients, ["200 g de skyr", "80 g de fruits rouges"])
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes[0]["tache"]?.texte, "recettes")
        XCTAssertTrue(demandes[0]["parts"]?.liste?.first?["text"]?.texte?.contains("Propose 2 idées de collation simples") ?? false)
        // Un toucher déplie, un autre replie.
        XCTAssertNil(m.ideeOuverte)
        m.basculer(1)
        XCTAssertEqual(m.ideeOuverte, 1)
        m.basculer(0)
        XCTAssertEqual(m.ideeOuverte, 0)
        m.basculer(0)
        XCTAssertNil(m.ideeOuverte)
        // Pas de JSON : la réponse telle quelle.
        await faux.scripterIA([reponse("  Je ne sais pas.\n")])
        let libre = ModeleIdeesRepas(application: a, jour: jour, repas: nil)
        await libre.chercher()
        XCTAssertEqual(libre.etat, .texte("Je ne sais pas."))
    }

    @MainActor
    func testPasDIdeesQuandLObjectifEstAtteint() async throws {
        let (a, faux) = await connecte()
        let depot = try XCTUnwrap(a.depot)
        depot.ajouterAliment(["name": "Festin", "grams": 1000, "kcal": 1400, "p": 50, "c": 100, "f": 50], jour: jour, repas: "lunch")
        depot.ajouterAliment(["name": "Dessert", "grams": 1000, "kcal": 1400, "p": 50, "c": 100, "f": 50], jour: jour, repas: "dinner")
        let m = ModeleIdeesRepas(application: a, jour: jour, repas: "dinner")
        await m.chercher()
        XCTAssertEqual(m.etat, .texte(IdeesRepas.objectifAtteint))
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
    }

    // MARK: Programme par IA

    @MainActor
    func testUnProgrammeParIADeBoutEnBout() async throws {
        let (a, faux) = await connecte()
        let m = ModeleProgrammeIA(application: a)
        // Les étapes obligatoires.
        m.suivant(2)
        XCTAssertEqual(m.etape, 1)
        XCTAssertEqual(m.erreurs[1], "Choisis un objectif.")
        m.choisirObjectif("muscle")
        m.suivant(2)
        XCTAssertEqual(m.etape, 2)
        XCTAssertNil(m.erreurs[1])
        m.suivant(3)
        XCTAssertEqual(m.erreurs[2], "Choisis ton expérience.")
        m.choisirNiveau("intermediaire")
        m.suivant(3)
        m.suivant(4)
        XCTAssertEqual(m.etape, 3)
        XCTAssertEqual(m.erreurs[3], "Choisis au moins un jour d'entraînement.")
        m.basculerJour("lu"); m.basculerJour("me"); m.basculerJour("ve")
        m.suivant(4)
        XCTAssertEqual(m.erreurs[3], "Choisis une répartition.")
        m.choisirSplit("haut_bas")
        m.suivant(4)
        XCTAssertEqual(m.etape, 4)
        m.basculerSalleComplete()
        XCTAssertTrue(m.salleComplete)
        m.basculerMateriel("elastique")
        XCTAssertFalse(m.salleComplete)
        m.choisirPriorite("pectoraux", "priorite")
        XCTAssertEqual(m.compteurPriorites, "1 / 2 priorités")
        m.basculerLimite("genou")
        m.basculerLimite("aucune")
        XCTAssertTrue(m.reponses.limites.isEmpty && m.aucuneGene, "« Aucune » exclut les autres")
        m.aller(8)
        XCTAssertEqual(m.recapitulatif.count, 7)
        XCTAssertEqual(m.compteur, "Avant de lancer")
        // L'accord, puis la réponse.
        _ = repondreALAccord(a, true)
        await faux.scripterIA([(200, ["candidates": [["content": ["parts": [["text": .texte(FauxSupabase.reponseIADemo(["tache": "programme"])["candidates"]?.liste?.first?["content"]?["parts"]?.liste?.first?["text"]?.texte ?? "")]]]]], "pro": false, "restant": 2])])
        await m.lancer()
        XCTAssertEqual(m.etat, .resultats, m.erreur ?? "")
        XCTAssertEqual(m.propositions.map(\.nom), ["Haut du corps", "Bas du corps"])
        XCTAssertEqual(m.retenus, [0, 1])
        XCTAssertEqual(m.explication.count, 3)
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.last?["tache"]?.texte, "programme")
        XCTAssertTrue(demandes.last?["parts"]?.liste?.first?["text"]?.texte?.contains("Compose 2 programmes") ?? false)
        let volume = try XCTUnwrap(m.volume)
        XCTAssertEqual(volume.titre, "Séries par semaine")
        XCTAssertFalse(volume.lignes.isEmpty)
        m.basculer(0)
        XCTAssertEqual(m.retenus, [1])
        let sans = try XCTUnwrap(m.volume)
        XCTAssertNotEqual(sans.total, volume.total, "le volume suit les programmes cochés")
        m.basculer(1)
        XCTAssertEqual(m.ajouter(), "Sélectionne au moins un programme.")
        m.basculer(0); m.basculer(1)
        let avant = a.depot?.coffre.programmes.count ?? 0
        XCTAssertNil(m.ajouter())
        XCTAssertEqual(a.depot?.coffre.programmes.count, avant + 2, "les deux programmes rejoignent le compte")
        let ajoute = try XCTUnwrap(a.depot?.coffre.programmes.last)
        XCTAssertEqual(ajoute["nom"], .texte("Bas du corps"))
        XCTAssertEqual(ajoute["exercices"]?.liste?.first?["series"]?.liste?.count, 4)
        // Revenir modifier ses réponses.
        m.retourAuRecap()
        XCTAssertEqual(m.etat, .formulaire)
        XCTAssertEqual(m.etape, 8)
    }

    @MainActor
    func testProgrammeParIAQuandLIAEstRefusee() async throws {
        let (a, faux) = await connecte(pret: false)
        let m = ModeleProgrammeIA(application: a)
        m.choisirObjectif("force"); m.choisirNiveau("debutant"); m.basculerJour("ma")
        await m.lancer()
        XCTAssertEqual(m.alerteIA, "L'IA n'est pas activée sur ton compte.")
        XCTAssertEqual(m.etat, .formulaire)
        let aucune = await faux.demandesRecues()
        XCTAssertEqual(aucune.count, 0)
        // Sans objectif : l'étape où le dire, rien ne part.
        let neuf = ModeleProgrammeIA(application: a)
        await neuf.lancer()
        XCTAssertEqual(neuf.etape, 1)
        XCTAssertEqual(neuf.erreurs[1], "Choisis un objectif.")
    }

    @MainActor
    func testProgrammeParIASansProgrammeExploitable() async throws {
        let (a, faux) = await connecte()
        let m = ModeleProgrammeIA(application: a)
        m.choisirObjectif("forme"); m.choisirNiveau("avance"); m.basculerJour("sa")
        _ = repondreALAccord(a, true)
        await faux.scripterIA([reponse("Désolé, je ne peux pas.")])
        await m.lancer()
        XCTAssertEqual(m.etat, .formulaire)
        XCTAssertEqual(m.erreur, "L'IA n'a pas renvoyé de programme exploitable. Réessaie, ou ajuste tes réponses.")
        XCTAssertTrue(m.propositions.isEmpty)
    }
}
