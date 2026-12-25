import XCTest
@testable import AskesisCoeur

/// Le direct et les séances à deux, de l'app entière : ce que le serveur rend, l'invitation, la séance rejointe, ce qui part chez les gymbros.
final class DirectAppTests: XCTestCase {
    private var racine: URL!

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-direct-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: racine) }

    @MainActor
    private func app(_ faux: FauxSupabase) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        return a
    }

    private func serveur() async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        await faux.repondre("gymbro_mes_liens", [["pseudo": "lea.muscu", "sens": "envoyee", "statut": "acceptee"]])
        await faux.repondre("gymbro_direct", ["direct": [["pseudo": "lea.muscu", "maj": "2026-12-08T09:59:30Z", "donnees": ["nom": "Push", "debut": 1_796_723_000_000, "ex": [
            ["id": "e1", "nom": "Développé couché", "n": 3, "s": [[80, 8, 0], [82.5, 6, 1]]], ["id": "e39", "nom": "Élévations", "n": 3, "s": []]]]]],
            "duos": [["id": "duo-1", "pseudo": "lea.muscu", "statut": "attente", "hote": false, "cree_le": "2026-12-08T09:50:00Z",
                      "programme": ["nom": "Push", "ex": [["id": "e1", "nom": "Développé couché", "n": 3], ["id": "e39", "nom": "Élévations", "n": 3, "ss": 1]]]]]])
        await faux.repondre("duo_repondre", ["nom": "Push", "ex": [["id": "e1", "nom": "Développé couché", "n": 3], ["id": "e39", "nom": "Élévations", "n": 3]]])
        await faux.repondre("direct_publier", [])
        return faux
    }

    @MainActor
    func testLInvitationRejointeEtLaSeanceAPublier() async throws {
        let faux = await serveur()
        let a = app(faux)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await a.actualiserGymbro()
        XCTAssertEqual(a.gymbroAmis, 1)
        await a.chargerDirect(force: true)
        XCTAssertTrue(a.directActif)
        XCTAssertEqual(a.directVisibles.map(\.pseudo), ["lea.muscu"])
        let lea = try XCTUnwrap(a.directDe("LEA.muscu"))
        let r = Direct.resume(lea, maintenant: 1_796_724_000_000)
        XCTAssertEqual(r.series, 2); XCTAssertEqual(r.records, 1); XCTAssertEqual(r.courant, 0); XCTAssertEqual(r.minutes, 17)

        // L'invitation : reçue, récente, avec ses exercices.
        let inv = try XCTUnwrap(a.invitationDuo())
        XCTAssertEqual(inv.pseudo, "lea.muscu")
        XCTAssertEqual(inv.programme?.ex.map(\.id), ["e1", "e39"])
        XCTAssertEqual(inv.programme?.ex.map(\.ss), [false, true])
        guard case .acceptee(let programme, _) = await a.repondreInvitationDuo(inv, accepter: true) else { return XCTFail("l'invitation devait être acceptée") }
        let appels1 = await faux.compter("rpc/duo_repondre")
        XCTAssertEqual(appels1, 1)
        XCTAssertNil(a.invitationDuo(), "une invitation répondue n'est plus proposée")

        // Je rejoins : mêmes exercices, ma séance, le duo gardé dans la séance.
        a.rejoindreDuo(inv, programme: programme, remplacer: true)
        let e = try XCTUnwrap(a.entrainement)
        let s = try XCTUnwrap(e.seance)
        XCTAssertEqual(s.nom, "Push")
        XCTAssertEqual(s.exercices.compactMap { $0.exerciceId?.texte }, ["e1", "e39"])
        XCTAssertTrue(s.exercices.allSatisfy { $0.series.count == 3 }, "même nombre de séries que le gymbro")
        XCTAssertEqual(a.duoAccepte?.pseudo, "lea.muscu")
        XCTAssertEqual(a.duoAccepte?.hote, false)
        // Ses exercices que je n'ai pas : rien de manquant, ce sont les mêmes.
        XCTAssertEqual(a.exercicesManquantsDuo().count, 0)

        // Ma séance part chez mes gymbros (le duo accepté suffit, même sans nom d'utilisateur).
        await a.publierDirect(battement: false)
        let appels2 = await faux.compter("rpc/direct_publier")
        XCTAssertEqual(appels2, 1)
        await a.publierDirect(battement: false)
        let appels3 = await faux.compter("rpc/direct_publier")
        XCTAssertEqual(appels3, 1, "rien n'a changé : rien n'est renvoyé")

        // Abandonnée : elle disparaît et le duo est clos.
        e.abandonner()
        for _ in 0..<100 { if await faux.compter("rpc/duo_quitter") > 0 { break }; try await Task.sleep(nanoseconds: 20_000_000) }
        let appels4 = await faux.compter("rpc/direct_terminer")
        XCTAssertEqual(appels4, 1)
        let appels5 = await faux.compter("rpc/duo_quitter")
        XCTAssertEqual(appels5, 1)
    }

    @MainActor
    func testInviterUnGymbroEtLeFaireAvancer() async throws {
        let faux = await serveur()
        await faux.repondre("duo_inviter", "duo-9")
        let a = app(faux)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await a.actualiserGymbro()
        await a.chargerDirect(force: true)
        let e = try XCTUnwrap(a.entrainement)
        e.demarrerLibre()
        e.ajouterExercice("e1")
        let erreur = await a.inviterDuo("lea.muscu")
        XCTAssertNil(erreur)
        XCTAssertEqual(a.duoEnCours, DuoEnCours(id: "duo-9", pseudo: "lea.muscu", hote: true, statut: .attente))
        XCTAssertNil(a.duoAccepte)
        // Le serveur dit que c'est accepté : le duo avance, et l'app le fait savoir.
        await faux.repondre("gymbro_direct", ["direct": [], "duos": [["id": "duo-9", "pseudo": "lea.muscu", "statut": "acceptee", "hote": true, "cree_le": "2026-12-08T09:59:00Z"]]])
        // (Une lecture lancée par l'invitation peut encore courir : on relit jusqu'à voir la réponse.)
        for _ in 0..<50 where a.duoAccepte == nil { await a.chargerDirect(force: true); try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(a.duoAccepte?.statut, .acceptee)
        XCTAssertEqual(a.annonceDirect?.titre, "@lea.muscu te rejoint 💪")
        // Il refuse ensuite : le statut n'avance que dans un sens, mais « terminée » passe.
        await faux.repondre("gymbro_direct", ["direct": [], "duos": [["id": "duo-9", "pseudo": "lea.muscu", "statut": "terminee", "hote": true, "cree_le": "2026-12-08T09:59:00Z"]]])
        for _ in 0..<50 where a.duoEnCours?.statut != .terminee { await a.chargerDirect(force: true); try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(a.duoEnCours?.statut, .terminee)
        a.oublierDuo()
        XCTAssertNil(a.duoEnCours)
    }

    @MainActor
    func testEncouragerGriseLeBouton() async throws {
        let faux = await serveur()
        let a = app(faux)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertFalse(a.encourage("lea.muscu"))
        await a.encourager("Lea.Muscu")
        XCTAssertTrue(a.encourage("lea.muscu"))
        let appels6 = await faux.compter("rpc/gymbro_encourager")
        XCTAssertEqual(appels6, 1)
    }

    /// Les ronds de Séance, de l'app entière : lus une fois, relus quand un gymbro arrive, oubliés avec le compte.
    @MainActor
    func testLesRondsDeSeance() async throws {
        let faux = await serveur()
        let seance: (String, String) -> JSONValeur = { pseudo, jour in
            ["pseudo": .texte(pseudo), "seance_id": .texte(pseudo + jour), "respects": 0, "mon_respect": false, "donnees": ["id": "s", "date": .texte(jour), "exercices": []]]
        }
        await faux.repondre("gymbro_mes_liens", [["pseudo": "lea.muscu", "sens": "envoyee", "statut": "acceptee"], ["pseudo": "tom_fit", "sens": "recue", "statut": "acceptee"],
                                                  ["pseudo": "sam.run", "sens": "recue", "statut": "attente"]])
        await faux.repondre("gymbro_profils", [["pseudo": "Tom_Fit", "bio": "", "avatar": "data:image/jpeg;base64,AAAA"]])
        await faux.repondre("gymbro_fil", [seance("tom_fit", "2026-12-02"), seance("tom_fit", "2026-12-05"), seance("lea.muscu", "2026-12-07")])
        let a = app(faux)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await a.actualiserGymbro()
        XCTAssertEqual(a.gymbroDemandes, 1)
        XCTAssertEqual(a.rondsGymbros.map(\.quand), ["en séance", ""], "le direct est déjà là, les séances pas encore")
        await a.chargerRondsGymbros()
        XCTAssertEqual(a.rondsGymbros.map(\.pseudo), ["lea.muscu", "tom_fit"])
        XCTAssertEqual(a.rondsGymbros.map(\.quand), ["en séance", "samedi"], "la plus récente des séances de tom")
        XCTAssertEqual(a.rondsGymbros[1].photo, "data:image/jpeg;base64,AAAA")

        // Aussitôt après : rien à relire. Un gymbro de plus : tout de suite.
        await a.chargerRondsGymbros()
        let lectures = await faux.compter("rpc/gymbro_fil")
        XCTAssertEqual(lectures, 1)
        await faux.repondre("gymbro_mes_liens", [["pseudo": "lea.muscu", "sens": "envoyee", "statut": "acceptee"], ["pseudo": "sam.run", "sens": "recue", "statut": "acceptee"]])
        await a.actualiserGymbro()
        await a.chargerRondsGymbros()
        let relectures = await faux.compter("rpc/gymbro_fil")
        XCTAssertEqual(relectures, 2)
        XCTAssertEqual(a.rondsGymbros.map(\.pseudo), ["lea.muscu", "sam.run"])

        await a.deconnecter()
        XCTAssertTrue(a.rondsGymbros.isEmpty && a.gymbroDemandes == 0 && a.directAmis.isEmpty, "rien ne reste pour le compte suivant")
    }
}
