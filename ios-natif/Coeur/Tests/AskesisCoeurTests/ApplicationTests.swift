import XCTest
@testable import AskesisCoeur

/// L'app sans ses écrans, de bout en bout : compte, données sur le disque, synchronisation, écran Repas.
final class ApplicationTests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-app-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    /// Une app neuve sur l'appareil (même dossier, même trousseau d'un lancement à l'autre).
    @MainActor
    private func app(_ faux: FauxSupabase, _ garde: GardeEnMemoire) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: garde, maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        return a
    }

    private func serveurPret() async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.ajouterCompte("autre@exemple.test", "autre-mot-de-passe", id: "u2")
        await faux.poser("journees", [["utilisateur": "u1", "jour": "2026-12-08", "donnees": ["meals": ["breakfast": [["name": "Skyr", "grams": 150, "unite": "g", "kcal": 96, "p": 16.5, "c": 6, "f": 0.3]], "lunch": [], "snack": [], "dinner": []], "weight": 72, "maj": 50], "maj": 50]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        return faux
    }

    private func riz() -> Repas.Saisie {
        var s = Repas.Saisie()
        s.nom = "Riz basmati"
        s.quantite = "150"
        s.kcal100 = "352"
        s.proteines100 = "7,2"
        s.glucides100 = "78"
        s.lipides100 = "0,9"
        return s
    }

    private func dejeunerServeur(_ faux: FauxSupabase, _ utilisateur: String = "u1") async -> [String] {
        let ligne = await faux.lignes("journees").first { $0["utilisateur"] == .texte(utilisateur) && $0["jour"] == "2026-12-08" }
        return (ligne?["donnees"]?["meals"]?["lunch"]?.liste ?? []).compactMap { $0["name"]?.texte }
    }

    @MainActor
    func testDeLaConnexionAuRepasNote() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        let a = app(faux, garde)
        XCTAssertEqual(a.etat, .demarrage)
        await a.demarrer()
        XCTAssertEqual(a.etat, .deconnectee)
        XCTAssertNil(a.depot)

        let vide = await a.connecter(email: " ", motDePasse: "")
        XCTAssertEqual(vide, "Renseigne ton adresse email et ton mot de passe.")
        let refus = await a.connecter(email: Banc.email, motDePasse: "pas-le-bon")
        XCTAssertEqual(refus, "Email ou mot de passe incorrect.")
        XCTAssertEqual(a.etat, .deconnectee)
        let ok = await a.connecter(email: "  " + Banc.email + " ", motDePasse: Banc.motDePasse)
        XCTAssertNil(ok)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.email, Banc.email)
        XCTAssertEqual(a.synchro, .aJour)

        // L'écran montre ce que le serveur avait : le petit-déjeuner, et l'objectif calculé sur le profil du compte.
        let ecran = ModeleRepas(application: a)
        XCTAssertEqual(ecran.titre, "Aujourd'hui")
        XCTAssertEqual(ecran.sousTitre, "mardi 8 décembre")
        XCTAssertEqual(ecran.sections.map(\.titre), ["Petit-déjeuner", "Déjeuner", "Collation", "Dîner"])
        XCTAssertEqual(ecran.sections[0].aliments.map(\.nom), ["Skyr"])
        XCTAssertEqual(ecran.sections[0].aliments.first?.quantite, "150\u{a0}g")
        XCTAssertEqual(ecran.totaux.kcal, 96)
        let mifflin = 720.0 + 1125.0 - 150.0 + 5.0   // 10 × 72 kg + 6,25 × 180 cm − 5 × 30 ans + 5
        XCTAssertEqual(ecran.cibles.cible, MathJS.arrondi(mifflin * 1.2))
        XCTAssertEqual(ecran.reste, ecran.cibles.cible - 96)

        // Noter un déjeuner : il s'affiche tout de suite, il est gardé sur l'appareil, puis il part au serveur.
        let version = a.version
        XCTAssertEqual(ecran.noter(Repas.Saisie(), repas: "lunch"), "Renseigne un nom et une quantité.")
        XCTAssertNil(ecran.noter(riz(), repas: "lunch"))
        XCTAssertGreaterThan(a.version, version)
        XCTAssertEqual(ecran.sections[1].aliments.map(\.nom), ["Riz basmati"])
        XCTAssertEqual(ecran.sections[1].kcal, 528)
        XCTAssertEqual(ecran.totaux.kcal, 624)
        XCTAssertEqual(ecran.totaux.proteines, 27)   // 16,5 + 10,8
        let dossier = racine.appendingPathComponent("comptes/u1")
        XCTAssertEqual(Stockage.relire(dossier: dossier).journees[jour]?["meals"]?["lunch"]?.liste?.count, 1)
        try await Banc.jusqua("l'envoi du déjeuner") { await self.dejeunerServeur(faux) == ["Riz basmati"] }
        try await Banc.jusqua("la fin de la synchro") { await MainActor.run { a.synchro == .aJour && a.depot?.coffre.marques.isEmpty == true } }

        // Retirer, puis annuler.
        ecran.retirer(repas: "lunch", rang: 0)
        XCTAssertEqual(ecran.sections[1].aliments, [])
        XCTAssertEqual(ecran.annulation?.texte, "« Riz basmati » retiré")
        ecran.annuler()
        XCTAssertEqual(ecran.sections[1].aliments.map(\.nom), ["Riz basmati"])
        XCTAssertNil(ecran.annulation)

        // Un autre jour : rien n'y est créé tant qu'on n'y note rien.
        ecran.reculer()
        XCTAssertEqual(ecran.titre, "Hier")
        XCTAssertEqual(ecran.totaux.aliments, 0)
        XCTAssertNil(a.depot?.coffre.journees["2026-12-07"], "afficher une journée ne la crée pas")
        ecran.avancer()
        ecran.avancer()
        XCTAssertEqual(ecran.titre, "Demain")
        ecran.revenirAujourdHui()
        XCTAssertTrue(ecran.estAujourdHui)
    }

    /// L'app rouverte sans réseau : le compte est là, les repas aussi ; ce qui est noté part au retour du réseau.
    @MainActor
    func testLAppRouverteSansReseau() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        let premiere = app(faux, garde)
        _ = await premiere.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await premiere.enArrierePlan()

        await faux.couper(true)
        let a = app(faux, garde)
        await a.demarrer()
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.synchro, .enAttente)
        let ecran = ModeleRepas(application: a)
        XCTAssertEqual(ecran.sections[0].aliments.map(\.nom), ["Skyr"])
        XCTAssertNil(ecran.noter(riz(), repas: "lunch"))
        // L'envoi prévu échoue : pas de réseau. Sur un Mac chargé il peut mettre plus de 80 ms : on laisse jusqu'à 3 s.
        try await Task.sleep(nanoseconds: 80_000_000)
        for _ in 0..<150 where a.synchro == .enCours { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(a.synchro, .enAttente)
        XCTAssertEqual(a.etat, .connectee, "hors ligne, on reste connecté")
        let auServeur = await dejeunerServeur(faux)
        XCTAssertEqual(auServeur, [])

        await faux.couper(false)
        await a.auPremierPlan()
        // Le retour du réseau lance l'envoi : sur un Mac chargé il peut finir après le retour de `auPremierPlan` (on laisse jusqu'à 5 s).
        for _ in 0..<250 where a.synchro != .aJour { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(a.synchro, .aJour)
        let envoye = await dejeunerServeur(faux)
        XCTAssertEqual(envoye, ["Riz basmati"])
    }

    /// Passer en arrière-plan envoie tout de suite ce qui attendait encore son délai.
    @MainActor
    func testLArrierePlanEnvoieToutDeSuite() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .seconds(30)
        let a = Application(reglages: r, transport: faux, garde: garde, maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(ModeleRepas(application: a).noter(riz(), repas: "lunch"))
        let avant = await dejeunerServeur(faux)
        XCTAssertEqual(avant, [])

        await a.enArrierePlan()

        let apres = await dejeunerServeur(faux)
        XCTAssertEqual(apres, ["Riz basmati"])
    }

    /// Le serveur a fermé la session (mot de passe changé ailleurs) : retour à la connexion, en le disant. Ce qui
    /// était noté et pas encore parti reste sur l'appareil et part à la reconnexion.
    @MainActor
    func testUneSessionFermeeParLeServeurNePerdRien() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        let a = app(faux, garde)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await faux.revoquer()
        XCTAssertNil(ModeleRepas(application: a).noter(riz(), repas: "lunch"))
        try await Banc.jusqua("le retour à la connexion") { await MainActor.run { a.etat == .deconnectee } }

        XCTAssertEqual(a.avis, "Ta session a expiré : reconnecte-toi. Ce que tu avais noté est gardé sur cet appareil.")
        XCTAssertNil(a.depot)
        XCTAssertNil(garde.lire())
        let garde1 = Stockage.relire(dossier: racine.appendingPathComponent("comptes/u1"))
        XCTAssertEqual(garde1.journees[jour]?["meals"]?["lunch"]?.liste?.count, 1)
        XCTAssertNotNil(garde1.marques[jour], "la journée attend toujours son envoi")

        let ok = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(ok)
        XCTAssertNil(a.avis)
        XCTAssertEqual(ModeleRepas(application: a).sections[1].aliments.map(\.nom), ["Riz basmati"])
        let envoye = await dejeunerServeur(faux)
        XCTAssertEqual(envoye, ["Riz basmati"])
    }

    /// Sans l'accord donné pour ce compte (conditions, données de santé), rien n'est lu ni envoyé.
    @MainActor
    func testSansAccordRienNEstLu() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        await faux.ajouterCompte("nouveau@exemple.test", "un-mot-de-passe", id: "u3", accord: false)
        let a = app(faux, garde)
        let rendu = await a.connecter(email: "nouveau@exemple.test", motDePasse: "un-mot-de-passe")
        XCTAssertNil(rendu)
        XCTAssertEqual(a.etat, .accordRequis)
        XCTAssertNil(a.depot)
        let tables = await faux.compter("/rest/v1/")
        XCTAssertEqual(tables, 0, "aucune table n'est demandée sans l'accord")
        XCTAssertFalse(FileManager.default.fileExists(atPath: racine.appendingPathComponent("comptes/u3").path))
        let encore = await a.reverifierAccord()
        XCTAssertEqual(encore, "Les conditions ne sont pas encore acceptées pour ce compte.")

        await faux.donnerAccord("nouveau@exemple.test")
        let apres = await a.reverifierAccord()
        XCTAssertNil(apres)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertNotNil(a.depot)
        // L'app relancée avec un compte sans accord revient à la même porte.
        XCTAssertTrue(Application.accordValide(["user_metadata": ["consentement": ["conditions": 1, "sante": true]]]))
        XCTAssertTrue(Application.accordValide(["user_metadata": ["consentement": ["conditions": 2, "sante": true]]]))
        XCTAssertFalse(Application.accordValide(["user_metadata": ["consentement": ["conditions": 1, "sante": false]]]))
        XCTAssertFalse(Application.accordValide(["user_metadata": ["consentement": ["conditions": 0, "sante": true]]]))
        XCTAssertFalse(Application.accordValide(["user_metadata": [:]]))
        XCTAssertFalse(Application.accordValide(["id": "u1"]))
    }

    /// Se déconnecter ne perd rien et ne montre rien d'un compte à l'autre.
    @MainActor
    func testDeuxComptesSurLeMemeAppareil() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        await faux.couper(false)
        let a = app(faux, garde)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        // Noté hors ligne, puis déconnexion avant que ce soit parti.
        await faux.couper(true)
        XCTAssertNil(ModeleRepas(application: a).noter(riz(), repas: "lunch"))
        await a.deconnecter()
        XCTAssertEqual(a.etat, .deconnectee)
        XCTAssertNil(a.depot)
        XCTAssertNil(garde.lire())
        XCTAssertEqual(ModeleRepas(application: a).totaux.aliments, 0, "plus rien n'est montré")
        await faux.couper(false)

        let autre = await a.connecter(email: "autre@exemple.test", motDePasse: "autre-mot-de-passe")
        XCTAssertNil(autre)
        XCTAssertEqual(a.email, "autre@exemple.test")
        XCTAssertEqual(ModeleRepas(application: a).totaux.aliments, 0, "l'autre compte ne voit rien du premier")
        XCTAssertNil(ModeleRepas(application: a).noter(riz(), repas: "dinner"))
        await a.enArrierePlan()
        let chezLAutre = await faux.lignes("journees").filter { $0["utilisateur"] == "u2" }
        XCTAssertEqual(chezLAutre.count, 1)
        await a.deconnecter()

        // De retour sur le premier compte : le déjeuner noté hors ligne est toujours là, et il part.
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertEqual(ModeleRepas(application: a).sections.map { $0.aliments.map(\.nom) }, [["Skyr"], ["Riz basmati"], [], []])
        let envoye = await dejeunerServeur(faux)
        XCTAssertEqual(envoye, ["Riz basmati"])
        let u2 = await faux.lignes("journees").filter { $0["utilisateur"] == "u2" }
        XCTAssertEqual(u2.count, 1, "rien du premier compte n'est parti chez l'autre")
    }

    /// Un repas noté pendant qu'une synchronisation tourne part à la suivante, sans attendre un autre geste.
    @MainActor
    func testUnRepasNotePendantUneSynchro() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        let a = app(faux, garde)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await faux.retenir("GET /rest/v1/seances_musculation")
        let synchro = Task { await a.synchroniser(.manuel) }
        try await Banc.jusqua("la synchro en cours") { await faux.retenues == 1 }
        XCTAssertEqual(a.synchro, .enCours)

        XCTAssertNil(ModeleRepas(application: a).noter(riz(), repas: "lunch"))
        try await Task.sleep(nanoseconds: 60_000_000)   // l'envoi prévu tombe pendant la synchro : noté « à refaire »
        await faux.relacher()
        await synchro.value

        try await Banc.jusqua("l'envoi du déjeuner") { await self.dejeunerServeur(faux) == ["Riz basmati"] }
    }

    /// La bibliothèque partagée, de bout en bout : les corrections de l'administration (exercice renommé, fusionné,
    /// retiré) et les exercices des autres comptes sont lus à la synchronisation complète, gardés sur l'appareil — et le
    /// compte suit : son programme passe sur l'exercice gardé, son exercice supprimé quitte l'appareil.
    @MainActor
    func testLaBibliothequePartagee() async throws {
        let faux = await serveurPret(), garde = GardeEnMemoire()
        let exo: (String, String) -> JSONValeur = { id, nom in ["id": .texte(id), "nom": .texte(nom), "groupe": "dos", "secondaires": ["biceps"], "materiel": "poulie", "perso": true, "maj": 5] }
        await faux.poser("programmes_musculation", [["utilisateur": "u1", "id": "p1", "maj": 10,
                                                    "donnees": ["id": "p1", "nom": "Haut", "maj": 10, "exercices": [["exerciceId": "e2", "series": 3], ["exerciceId": "mien_2", "series": 3], ["exerciceId": "autre_1", "series": 2]]]]])
        await faux.poser("exercices_perso_musculation", [
            ["utilisateur": "u1", "id": "mien_1", "donnees": exo("mien_1", "Tirage maison"), "maj": 5],
            ["utilisateur": "u1", "id": "mien_2", "donnees": exo("mien_2", "Tirage en double"), "maj": 5],
            ["utilisateur": "u2", "id": "autre_1", "donnees": exo("autre_1", "Tirage des autres"), "maj": 6],
            ["utilisateur": "u2", "id": "autre_2", "donnees": ["id": "autre_2", "supprime": true, "nom": "(supprimé)", "groupe": "autres", "materiel": "autre", "perso": true], "maj": 7]])
        let a = app(faux, garde)
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let lues = await faux.compter("exercices_base_overrides"), deTous = await faux.compter("exercices_perso_musculation?select=id,utilisateur,donnees")
        XCTAssertEqual([lues, deTous], [1, 1], "les deux lectures de la bibliothèque partagée, une fois chacune")
        // L'appareil a tout le compte : ses deux exercices, son programme tel qu'il est sur le serveur.
        XCTAssertEqual(a.depot?.coffre.exercicesPerso.compactMap { $0["id"]?.texte }.sorted(), ["mien_1", "mien_2"])

        // L'administration décide ensuite : un exercice renommé, un fusionné, un retiré — et un des exercices du compte
        // fusionné dans l'autre. L'appareil l'apprend à sa synchronisation complète suivante.
        await faux.poser("exercices_base_overrides", [
            ["id": "e1", "donnees": ["nom": "Développé couché (corrigé)"], "maj": 1],
            ["id": "e2", "donnees": ["fusionneVers": "e1"], "maj": 2],
            ["id": "e39", "donnees": ["supprime": true], "maj": 3],
            ["id": "mien_2", "donnees": ["fusionneVers": "mien_1"], "maj": 4]])
        await a.synchroniser(.manuel)

        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let ecran = ModeleSeance(application: a, fuseau: utc)
        // L'exercice renommé, celui d'un autre compte ; l'exercice fusionné et l'exercice retiré ne sont plus proposés.
        XCTAssertEqual(ecran.choix(recherche: "corrigé").principaux.map(\.nom), ["Développé couché (corrigé)"])
        XCTAssertEqual(ecran.choix(recherche: "des autres").principaux.map(\.id), ["autre_1"])
        XCTAssertEqual(ecran.choix(recherche: "tirage en double").compte, "0 exercice")
        let tous = ecran.choix()
        XCTAssertFalse(tous.principaux.contains { ["e2", "e39", "mien_2", "autre_2"].contains($0.id) })
        XCTAssertEqual(tous.principaux.count, Bibliotheque.base.count - 2 + 2)
        // Sa fiche à lui se modifie ; celle d'un autre compte, non.
        XCTAssertEqual(ecran.fiche("mien_1")?.modifiable, true)
        XCTAssertEqual(ecran.fiche("autre_1").map { [$0.modifiable, $0.dUnAutre] }, [false, true])
        // Un exercice retiré reste connu : une séance qui l'utilise s'affiche encore.
        XCTAssertEqual(ecran.fiche("e39")?.nom, "Développé militaire")

        // Le programme du compte est passé sur les exercices gardés, et il est reparti au serveur ainsi.
        let depot = try XCTUnwrap(a.depot)
        XCTAssertEqual((depot.coffre.programmes.first?["exercices"]?.liste ?? []).compactMap { $0["exerciceId"]?.texte }, ["e1", "mien_1", "autre_1"])
        try await Banc.jusqua("le programme réécrit au serveur") {
            let p = await faux.lignes("programmes_musculation").first { $0["id"] == "p1" }
            return (p?["donnees"]?["exercices"]?.liste ?? []).compactMap { $0["exerciceId"]?.texte } == ["e1", "mien_1", "autre_1"]
        }
        // Son exercice fusionné par l'administration a quitté l'appareil, et sa ligne du serveur porte une marque de suppression.
        XCTAssertEqual(depot.coffre.exercicesPerso.compactMap { $0["id"]?.texte }, ["mien_1"])
        XCTAssertTrue(depot.coffre.exercicesSupprimes.isSuperset(of: ["e2", "e39", "mien_2"]))
        try await Banc.jusqua("la marque de suppression au serveur") {
            let l = await faux.lignes("exercices_perso_musculation").first { $0["id"] == "mien_2" && $0["utilisateur"] == "u1" }
            return l?["donnees"]?["supprime"] == true
        }

        // Au lancement suivant, hors ligne : la bibliothèque corrigée est toujours là, gardée sur l'appareil.
        await a.enArrierePlan()
        await faux.couper(true)
        let b = app(faux, garde)
        await b.demarrer()
        let hors = ModeleSeance(application: b, fuseau: utc)
        XCTAssertEqual(hors.choix(recherche: "corrigé").principaux.map(\.nom), ["Développé couché (corrigé)"])
        XCTAssertEqual(hors.choix(recherche: "des autres").principaux.map(\.id), ["autre_1"])
        XCTAssertFalse(hors.choix().principaux.contains { $0.id == "e39" })
        await faux.couper(false)

        // L'administration revient sur une décision : l'exercice retiré est restauré, à la synchronisation complète suivante.
        await faux.poser("exercices_base_overrides", [["id": "e1", "donnees": ["nom": "Développé couché (corrigé)"], "maj": 1], ["id": "e2", "donnees": ["fusionneVers": "e1"], "maj": 2]])
        await b.synchroniser(.manuel)
        XCTAssertTrue(ModeleSeance(application: b, fuseau: utc).choix().principaux.contains { $0.id == "e39" })
        // Une lecture qui échoue ne retire rien : les corrections d'avant restent.
        await faux.tablesEnErreur(500, "PGRST000")
        await b.synchroniser(.manuel)
        await faux.tablesEnErreur(nil)
        XCTAssertEqual(ModeleSeance(application: b, fuseau: utc).choix(recherche: "corrigé").principaux.map(\.nom), ["Développé couché (corrigé)"])
    }

    func testLesNombresEtLesJoursALaFrancaise() async {
        await MainActor.run {
            XCTAssertEqual(ModeleRepas.nombre(1234.5, decimales: 1), "1\u{a0}234,5")
            XCTAssertEqual(ModeleRepas.nombre(1234.56), "1\u{a0}235")
            XCTAssertEqual(ModeleRepas.nombre(82.5, decimales: 1), "82,5")
            XCTAssertEqual(ModeleRepas.nombre(150, decimales: 1), "150")
            XCTAssertEqual(ModeleRepas.nombre(0.04, decimales: 1), "0")
            XCTAssertEqual(ModeleRepas.nombre(-320), "−320")
            XCTAssertEqual(ModeleRepas.nombre(1_000_000), "1\u{a0}000\u{a0}000")
            XCTAssertEqual(ModeleRepas.nombre(9.96, decimales: 1), "10")
            XCTAssertEqual(ModeleRepas.nombre(.nan), "–")
            XCTAssertTrue(ModeleRepas.titres("2026-12-08", aujourdHui: "2026-12-08") == ("Aujourd'hui", "mardi 8 décembre"))
            XCTAssertTrue(ModeleRepas.titres("2026-12-07", aujourdHui: "2026-12-08") == ("Hier", "lundi 7 décembre"))
            XCTAssertTrue(ModeleRepas.titres("2026-12-09", aujourdHui: "2026-12-08") == ("Demain", "mercredi 9 décembre"))
            XCTAssertTrue(ModeleRepas.titres("2026-12-01", aujourdHui: "2026-12-08") == ("Mardi 1er décembre", ""))
            XCTAssertTrue(ModeleRepas.titres("2027-02-28", aujourdHui: "2026-12-08") == ("Dimanche 28 février", ""))
            XCTAssertEqual(ModeleRepas.enCourt("2026-12-07", aujourdHui: "2026-12-08"), "Hier")
            XCTAssertEqual(ModeleRepas.enCourt("2026-12-01", aujourdHui: "2026-12-08"), "Mar. 1er déc.")
            XCTAssertEqual(ModeleRepas.enCourt("2025-12-30", aujourdHui: "2026-01-02"), "Mar. 30 déc. 2025")
            XCTAssertEqual(ModeleRepas.quantite(["grams": 82.5, "unite": "g"]), "82,5\u{a0}g")
            XCTAssertEqual(ModeleRepas.quantite(["grams": 250, "unite": "ml"]), "250\u{a0}ml")
            XCTAssertEqual(ModeleRepas.quantite(["name": "sans quantité"]), "")
            XCTAssertEqual(Application.nomDeDossier("3f2c-AB_9/../x"), "3f2c-AB_9____x")
        }
    }
}

/// Le compte de démonstration (celui des captures d'écran) : ce que les écrans doivent montrer.
final class DemonstrationTests: XCTestCase {
    @MainActor
    /// L'onglet Séance sur le compte de démonstration : la séance du jour, une séance faite de bout en bout.
    func testLaSeanceDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        // Un mardi, après six semaines de séances : le haut du corps est la séance du jour.
        let duJour = try XCTUnwrap(ecran.duJour)
        XCTAssertEqual([duJour.titre, duJour.programme.nom, duJour.programme.exercices, duJour.derniere], ["Séance du jour", "Haut du corps", "5 exercices", "sam. 5 déc."])
        XCTAssertEqual(duJour.programme.groupes, ["Pectoraux", "Dos", "Épaules", "Biceps", "Triceps"])
        XCTAssertEqual(ecran.programmes.map(\.derniere), ["Dernière : sam. 5 déc.", "Dernière : jeu. 3 déc."])
        XCTAssertEqual(ecran.seances.count, 18)
        XCTAssertEqual(ecran.seances.first?.meta, "5 exercices · 15 séries · 62 min")
        XCTAssertEqual(ecran.semaine, "")   // mardi : pas encore de séance cette semaine
        let apercu = try XCTUnwrap(ecran.apercu(0))
        XCTAssertEqual(apercu.puces, ["5 exercices", "15 séries", "≈ 38 min"])
        XCTAssertEqual(apercu.lignes.first?.detail, "Pectoraux · 3 × 8–12 · 60 kg")
        let detail = try XCTUnwrap(ecran.detail(0))
        XCTAssertEqual([detail.titre, detail.date, detail.temps, detail.volume], ["Haut du corps", "sam. 5 décembre 2026 · 18:30–19:32", "62 min", "6\u{202f}420 kg"])
        XCTAssertEqual(detail.blocs.first?.exercices.first?.lignes.first?.cellules, ["1", "60 × 12", "84", "720"])

        // La bibliothèque : chercher sans accents, filtrer par muscle.
        let tous = ecran.choix()
        XCTAssertEqual(tous.principaux.count, Bibliotheque.base.count)
        XCTAssertEqual(tous.compte, "1\u{a0}043 exercices")
        // Sans recherche : les grands classiques d'abord (squat, développé couché, soulevé de terre…).
        XCTAssertEqual(tous.principaux.prefix(3).map(\.nom), ["Squat avec barre", "Développé couché avec barre", "Soulevé de terre"])
        XCTAssertEqual(tous.principaux[1].sousTitre, "Barre · dernière fois sam. 5 déc.")
        XCTAssertEqual(ecran.choix(recherche: "Développé couché").principaux.first?.id, "e1")
        XCTAssertTrue(ecran.choix(recherche: "bench press").principaux.contains { $0.id == "e1" })
        // Un muscle : ses exercices, puis ceux où il n'est que secondaire.
        let biceps = ecran.choix(groupe: "biceps")
        XCTAssertTrue(biceps.principaux.allSatisfy { $0.groupe == "biceps" })
        XCTAssertFalse(biceps.secondaires.isEmpty)
        XCTAssertEqual(biceps.titreSecondaires, "Travaillent aussi les biceps")
        XCTAssertEqual(ecran.choix(recherche: "zzzz").vide, "Aucun exercice ne correspond à ces filtres.")
        XCTAssertEqual(ecran.choix(onglet: .pratiques).principaux.count, 10)
        // L'onglet « Niveau » : les exercices pratiqués qui ont un repère de force, du plus fort au plus faible ; ailleurs,
        // le niveau atteint s'affiche à côté du nom.
        let niveaux = ecran.choix(onglet: .niveau).principaux
        XCTAssertGreaterThan(niveaux.count, 5)
        XCTAssertTrue(niveaux.allSatisfy { $0.jauge?.position != nil && ($0.jauge?.texte.contains("plus fort que ~") ?? false) })
        XCTAssertEqual(niveaux.compactMap { $0.jauge?.position }, niveaux.compactMap { $0.jauge?.position }.sorted(by: >))
        XCTAssertNotNil(ecran.choix(recherche: "Développé couché").principaux.first?.niveau)
        XCTAssertNil(ecran.choix(recherche: "Traction").principaux.first?.niveau)
        XCTAssertEqual(ecran.similaires("e1").count, 6)
        XCTAssertTrue(ecran.similaires("e1").allSatisfy { $0.groupe == "pectoraux" })

        // La séance : la dernière fois, le développé couché a atteint 12 répétitions partout — une charge est proposée.
        ecran.demarrer(programme: "p-haut")
        var vue = try XCTUnwrap(ecran.vue)
        XCTAssertEqual([vue.titre, vue.progression], ["Haut du corps", "0/15 séries · exo 1/5"])
        XCTAssertEqual(vue.exercices.map(\.replie), [false, true, true, true, true])
        XCTAssertEqual(vue.exercices[0].bandeau?.texte, "La dernière fois, toutes tes séries ont atteint 12 répétitions : monte de 2,5 kg.")
        var pave = try XCTUnwrap(vue.exercices[0].series[0].pave)
        XCTAssertEqual([pave.titre, pave.prec ?? "", pave.poids ?? "", pave.reps, pave.unite, pave.disques?.texte ?? ""], ["Série 1", "Préc. 60kg×12", "60", "12", "8–12", "Par côté :20"])
        ecran.appliquerSuggestion(0)
        vue = try XCTUnwrap(ecran.vue)
        pave = try XCTUnwrap(vue.exercices[0].series[0].pave)
        XCTAssertEqual([pave.poids ?? "", pave.disques?.texte ?? ""], ["62,5", "Par côté :201,25"])
        XCTAssertNil(vue.exercices[0].bandeau)
        // Une série validée à 62,5 kg : un record, le repos qui part, le RIR demandé.
        ecran.valider(0, 0)
        XCTAssertEqual(ecran.fete, Entrainement.Fete(titre: "Nouveau record !", detail: "Développé couché avec barre · 62,5 kg × 12"))
        vue = try XCTUnwrap(ecran.vue)
        let faite = vue.exercices[0].series[0]
        XCTAssertEqual(faite.record, "Nouveau record · 88 kg estimés sur 1 répétition")
        XCTAssertEqual(faite.repos?.libelle, "Repos")
        XCTAssertEqual(faite.choixRir?.count, 6)
        XCTAssertEqual(vue.progression, "1/15 séries · exo 1/5")
        ecran.choisirRir(0, 0, 2)
        XCTAssertEqual(ecran.vue?.exercices[0].series[0].rir, "R2")
        // Le corps de la séance : les pectoraux de la semaine, séance en cours comprise, un cadran par muscle travaillé par le programme.
        let corps = try XCTUnwrap(ecran.corpsEnCours)
        let pecs = try XCTUnwrap(corps.cadrans.first { $0.groupe == "pectoraux" })
        XCTAssertFalse(pecs.secondaire)
        XCTAssertEqual(pecs.fin, pecs.mrv + 4)
        XCTAssertGreaterThanOrEqual(pecs.aujourdHui, 1)
        XCTAssertGreaterThanOrEqual(pecs.semaine, pecs.aujourdHui)
        XCTAssertEqual(corps.zones["pectoraux"], pecs.zone)
        XCTAssertTrue(corps.semaine.contains { $0.groupe == "pectoraux" && $0.n == pecs.semaine })
        XCTAssertEqual(pecs.texteAujourdHui, "+" + ZonesVolume.formatSeries(pecs.aujourdHui) + " auj.")
        XCTAssertTrue(pecs.detail.hasPrefix("Pectoraux · "), pecs.detail)
        XCTAssertNil(corps.alerte)
        XCTAssertGreaterThanOrEqual(corps.cadrans.filter { !$0.secondaire }.count, 3)
        // Autour du corps, les muscles principaux du programme ; la liste a tous ceux de la semaine, une seule fois chacun.
        XCTAssertEqual(corps.planche.gauche.map(\.groupe), ["epaules", "pectoraux", "biceps"])
        XCTAssertEqual(corps.planche.droite.map(\.groupe), ["triceps", "dos"])
        XCTAssertEqual(corps.planche.gauche[1].series, pecs.texteSemaine)
        let liste = (corps.cadrans + corps.autres).map(\.groupe)
        XCTAssertEqual(Set(liste).count, liste.count)
        XCTAssertTrue(Set(corps.semaine.map(\.groupe)).isSubset(of: liste))
        XCTAssertEqual(corps.planche.autres, liste.count - 5)
        XCTAssertTrue(pecs.phrase.hasSuffix("."), pecs.phrase)
        // La séance est gardée sur l'appareil : un autre écran la retrouve.
        XCTAssertEqual(ModeleSeance(application: a).vue?.progression, "1/15 séries · exo 1/5")
        // Une seconde séance demandée pendant celle-ci : la question, et « Annuler » ne change rien.
        ecran.demarrer(programme: "p-jambes")
        XCTAssertEqual(ecran.question?.texte, "Une séance (Haut du corps) est déjà en cours. L’abandonner pour démarrer celle-ci ?")
        ecran.repondre(false)
        XCTAssertEqual(ecran.vue?.titre, "Haut du corps")

        // Terminer : la séance est rangée, comptée dans le sport du jour, et partira au serveur.
        ecran.valider(0, 1)
        ecran.terminer()
        let bilan = try XCTUnwrap(ecran.bilan)
        XCTAssertEqual([bilan.titre, bilan.tonnage, bilan.unite, bilan.duree], ["Haut du corps", "1\u{a0}500", "kg soulevés", "< 1"])
        XCTAssertEqual(bilan.series, 2)
        XCTAssertEqual(bilan.records, [Entrainement.Bilan.Record(nom: "Développé couché avec barre", texte: "62,5 kg × 12")])
        XCTAssertNil(ecran.vue)
        XCTAssertEqual(ecran.seances.count, 19)
        XCTAssertEqual(ecran.seances.first?.nom, "Haut du corps")
        let coffre = try XCTUnwrap(a.depot?.coffre)
        XCTAssertNil(coffre.seanceEnCours)
        let rangee = try XCTUnwrap(coffre.seances.first)
        let sport = try XCTUnwrap(coffre.journees[rangee["date"]?.texte ?? ""]?["workouts"]?.liste?.last)
        XCTAssertEqual([sport["type"], sport["source"], sport["nom"], sport["seriesFaites"]], ["musculation", "seance", "Haut du corps", 2])
        await a.synchroniser()
        XCTAssertEqual(a.synchro, .aJour)
        // Une séance passée se supprime, après confirmation.
        ecran.demanderSuppression(seance: rangee["id"]?.texte ?? "")
        XCTAssertEqual(ecran.question?.ok, "Supprimer")
        ecran.repondre(true)
        XCTAssertEqual(ecran.seances.count, 18)
    }

    /// L'onglet Séance › Cardio sur le compte de démonstration : la semaine, les dernières séances, une séance notée,
    /// modifiée, supprimée puis remise.
    @MainActor
    func testLeCardioDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        var cardio = try XCTUnwrap(ecran.cardio)
        // Mardi : une natation facile ce matin, une course modérée hier.
        XCTAssertEqual([cardio.surtitre, cardio.conseil], ["7 – 13 déc. · Cardio", "sur 150 à 300 min conseillées"])
        XCTAssertEqual(cardio.minutes, 85)
        XCTAssertEqual(cardio.puces.map { $0.nom + " " + $0.minutes }, ["Facile 40", "Modérée 45", "Intense 0"])
        XCTAssertEqual(cardio.phrase, "Encore 65 min pour l'objectif de la semaine. Recommandé : 150 à 300 min par semaine, 1 min intense compte double.")
        XCTAssertEqual(cardio.lignes.count, 10)
        XCTAssertEqual(cardio.lignes.compactMap(\.mois), ["décembre", "novembre"])
        XCTAssertEqual(cardio.lignes.compactMap(\.totalMois), ["4 séances · 180 min", "6 séances · 317 min"])
        XCTAssertEqual(cardio.lignes.prefix(2).map { [$0.titre, $0.resume, $0.date, $0.valeur, $0.intensite] },
                       [["Natation", "40 min · 2:40 /100 m", "Aujourd'hui", "1\u{a0}500 m", "Facile"], ["Course — Sortie longue", "45 min · 5:29 /km", "Hier", "8,2 km", "Modérée"]])
        XCTAssertEqual(cardio.tuiles.map { [$0.titre, $0.valeur + " " + $0.unite, $0.detail] }, [["Plus longue sortie", "32,5 km", "Vélo · sam. 5 déc."], ["Meilleure allure", "5:12 /km", "Course · 10 km"]])
        XCTAssertEqual(cardio.barres.map(\.minutes), [45, 40, 0, 0, 0, 0, 0])

        // Une nouvelle séance : la course par défaut, la dépense et l'allure en direct.
        var s = try XCTUnwrap(ecran.saisieCardio())
        XCTAssertEqual([s.titre, s.type, s.jour], ["Séance cardio", "course", Demonstration.aujourdHui])
        XCTAssertEqual(ecran.heros(s)?.detail, "Indique la durée")
        XCTAssertEqual(ecran.enregistrer(s), .refus("Indique la durée de la séance, en minutes."))
        s.duree = "30"
        s.distance = "6,5"
        let heros = try XCTUnwrap(ecran.heros(s))
        XCTAssertEqual([heros.surtitre, heros.titre, heros.detail, heros.intensite ?? "?"], ["Nouvelle séance", "Course", "30 min · 6,5 km · 4:37 /km", "Modérée"])
        XCTAssertTrue(heros.depense.hasPrefix("≈ "), heros.depense)
        // Une distance impossible : la question est posée, rien n'est noté tant qu'on n'a pas répondu.
        s.distance = "65"
        guard case .question(let question) = ecran.enregistrer(s) else { return XCTFail("une question était attendue") }
        XCTAssertEqual(question, "65 km en 30 min, soit 130 km/h : c'est trop rapide pour cette activité. Vérifie la distance et la durée.")
        XCTAssertEqual(ecran.cardio?.lignes.count, 10)
        s.distance = "6,5"
        s.note = "  Tempo  "
        XCTAssertEqual(ecran.enregistrer(s), .faite)
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual(cardio.minutes, 115)
        XCTAssertEqual(cardio.lignes.first.map { [$0.titre, $0.resume, $0.valeur] }, ["Course — Tempo", "30 min · 4:37 /km", "6,5 km"])
        XCTAssertEqual(a.depot?.coffre.journees[Demonstration.aujourdHui]?["workouts"]?.liste?.last, ["type": "course", "time": 30, "intensite": 2, "distance": 6.5, "note": "Tempo"])

        // La modifier : elle passe à hier et devient intense ; les minutes intenses comptent double.
        let ligne = try XCTUnwrap(cardio.lignes.first)
        var m = try XCTUnwrap(ecran.saisieCardio(jour: ligne.jour, index: ligne.index))
        XCTAssertEqual([m.titre, m.duree, m.distance, m.note], ["Modifier la séance", "30", "6.5", "Tempo"])
        m.intensite = 3
        m.jour = Jours.decaler(Demonstration.aujourdHui, -1)
        ecran.preparer(m)
        XCTAssertEqual(ecran.enregistrer(m), .faite)
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual(cardio.minutes, 145)
        XCTAssertEqual(cardio.barres.map(\.minutes), [75, 40, 0, 0, 0, 0, 0])
        XCTAssertEqual(cardio.phrase, "Encore 5 min pour l'objectif de la semaine. Recommandé : 150 à 300 min par semaine, 1 min intense compte double.")

        // La supprimer, puis la remettre.
        let hier = try XCTUnwrap(cardio.lignes.first { $0.titre == "Course — Tempo" })
        XCTAssertEqual(hier.date, "Hier")
        ecran.supprimer(try XCTUnwrap(ecran.saisieCardio(jour: hier.jour, index: hier.index)))
        XCTAssertEqual(ecran.annulationCardio?.texte, "Séance cardio supprimée")
        XCTAssertEqual(ecran.cardio?.minutes, 85)
        ecran.annulerCardio()
        XCTAssertNil(ecran.annulationCardio)
        XCTAssertEqual(ecran.cardio?.minutes, 145)
        XCTAssertEqual(ecran.cardio?.lignes.count, 11)
    }

    /// Progrès › Résumé sur le compte de démonstration : la phrase, la courbe, les quatre tuiles, la maintenance, ce qui a
    /// bougé, la régularité.
    @MainActor
    func testProgresResumeDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleProgres(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(ModeleProgres.Onglet.allCases.map(\.nom), ["Résumé", "Corps", "Repas", "Cardio", "Muscu"])
        XCTAssertEqual(ecran.onglet, .resume, "Résumé est l'onglet d'abord montré, comme dans l'appli web")
        var r = try XCTUnwrap(ecran.synthese)
        XCTAssertEqual(r.titre, "Ta période en une phrase")
        XCTAssertEqual(r.phrase, "Tu perds 0,3 kg par semaine sans perdre de force.")
        XCTAssertEqual([r.sous, r.texteAction], ["À ce rythme, objectif 72 kg vers le 29 janv. 2027.", ""])
        XCTAssertNil(r.action)
        XCTAssertEqual([r.force, r.joursDansLaCible], ["+9 %", "6 / 20"])
        // La courbe : huit pesées, une projection de deux semaines au rythme actuel (le poids visé est trop loin).
        let courbe = try XCTUnwrap(r.courbe)
        XCTAssertEqual(courbe.pesees.count, 8)
        XCTAssertNotNil(courbe.projection)
        XCTAssertEqual([courbe.valeurProjection, courbe.dateProjection, courbe.debut, courbe.fin], ["73,6 kg", "dans 15\u{a0}j", "9 nov.", "aujourd'hui"])
        XCTAssertEqual(r.tuiles.map { [$0.titre, $0.valeur, $0.unite, $0.evolution, $0.sens, $0.onglet] }, [
            ["Poids", "74,3", "kg", "↘ −0,8 kg", "bon", "poids"],
            ["Calories / jour", "1\u{a0}559", "kcal", "objectif moyen 1\u{a0}892 · −18\u{a0}%", "", "nutrition"],
            ["Volume muscu", "93", "t", "↗ +112 %", "bon", "muscu"],
            ["Cardio / semaine", "128", "min", "objectif 150 min", "mauvais", "activite"],
        ])
        XCTAssertTrue(r.maintenance.calculee)
        XCTAssertEqual([r.maintenance.valeur, r.maintenance.anneau], ["1\u{a0}890 kcal", "82 %"])
        XCTAssertEqual(r.maintenance.texte, "Calculée sur tes 3 derniers mois (pesées, repas notés), pas sur une formule. Sur ces 30 jours, tu manges 82\u{a0}% de ta maintenance → −0,3 kg par semaine.")
        XCTAssertEqual(r.faits.map { [$0.icone, $0.gras + $0.suite] }, [["🏆", "10 records sur la période"], ["⚠️", "Dos et Ischio-jambiers en retrait"], ["🥩", "Protéines : 1,5 g/kg en moyenne"]])
        XCTAssertEqual(r.faits.first?.sous, "Presse à cuisses 140 kg × 12 · Squat avec barre 80 kg × 10 · Presse à mollets 60 kg × 15")
        XCTAssertEqual([r.serie, r.serieSuite], ["🔥 22 jours", "de suite avec tes repas notés · record 22"])
        XCTAssertEqual(r.calendrier.count, 30)
        XCTAssertEqual([r.legendeRepas, r.legendeSeance, r.noteCalendrier], ["Repas notés · 22 j", "Séance · 17", ""])
        // Sept jours : la période d'avant fait remonter un fait de plus, et le calendrier se resserre.
        ecran.choisir(.jours7)
        r = try XCTUnwrap(ecran.synthese)
        XCTAssertEqual(r.faits.last.map { [$0.gras, $0.sous] }, ["3 jours dans ta cible", "3 de plus que la période d'avant."])
        XCTAssertEqual(r.calendrier.count, 7)
        // « Tout » : pas de période d'avant, la force n'a rien à comparer.
        ecran.choisir(.tout)
        r = try XCTUnwrap(ecran.synthese)
        XCTAssertEqual([r.force, r.tuiles[2].evolution], ["—", "18 séances"])
        // Sans rien à dire : la phrase le dit, aucune courbe, une invitation à se peser.
        ecran.choisir(.perso(debut: 0, fin: 6))
        r = try XCTUnwrap(ecran.synthese)
        XCTAssertEqual(r.phrase, "Note tes repas, tes pesées et tes séances : ta période se résumera ici.")
        XCTAssertNil(r.courbe)
        XCTAssertEqual([r.texteAction, r.action?.rawValue ?? ""], ["Pèse-toi", "poids"])
        XCTAssertEqual(r.sous, " au moins deux fois sur la période pour voir ta tendance.")
        XCTAssertFalse(r.maintenance.calculee == false && r.maintenance.valeur != "Bientôt")
    }

    /// Progrès › Muscu sur le compte de démonstration : les chiffres, la force, les records, les mois, les programmes.
    @MainActor
    func testProgresMuscuDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleProgres(application: a, fuseau: TimeZone(identifier: "UTC")!)
        var muscu = try XCTUnwrap(ecran.muscu)
        XCTAssertEqual(muscu.cles.map { [$0.titre, $0.valeur, $0.evolution, $0.sens] },
                       [["Séances", "12", "↗ +6", "hausse"], ["Volume", "93 t", "↗ +112 %", "hausse"], ["Force", "+9 %", "1RM est. moyen", "hausse"]])
        // Les quatre exercices les plus pratiqués, avec leur courbe de 1RM estimé et ce qu'ils ont gagné.
        XCTAssertEqual(muscu.force.map { [$0.nom, $0.serie, $0.valeur, $0.evolution, $0.sens] }, [
            ["Développé couché avec barre", "meilleure série 60 kg × 12", "84 kg", "↗ +9 %", "bon"],
            ["Tirage vertical à la poulie", "meilleure série 50 kg × 12", "70 kg", "↗ +11 %", "bon"],
            ["Développé militaire", "meilleure série 35 kg × 10", "47 kg", "↗ +6 %", "bon"],
            ["Curl biceps à la barre EZ", "meilleure série 25 kg × 12", "35 kg", "↗ +9 %", "bon"],
        ])
        XCTAssertEqual(muscu.force.first?.courbe.count, 8)
        XCTAssertEqual(muscu.records.count, 10)
        XCTAssertEqual(muscu.records.first.map { [$0.nom, $0.valeur] }, ["Développé couché avec barre", "60 kg × 12"])
        XCTAssertEqual(muscu.mois.map { "\($0.etiquette) : \($0.n)" }, ["nov. 26 : 9", "déc. 26 : 3"])
        XCTAssertEqual(muscu.groupes.map { "\($0.etiquette) : \($0.n)" },
                       ["Pectoraux : 8", "Dos : 8", "Épaules : 8", "Biceps : 8", "Triceps : 8", "Quadriceps : 4", "Ischio-jambiers : 4", "Mollets : 4"])
        XCTAssertEqual(muscu.programmes.map { [$0.nom, $0.fois] }, [["Haut du corps", "8 fois"], ["Jambes", "4 fois"]])
        XCTAssertEqual(muscu.programmes.first?.meta, "Dernière fois sam. 5 déc. · volume moyen 6\u{202f}062 kg · durée moyenne 62 min")
        // La progression : le premier exercice de la liste (alphabétique), puis celui qu'on choisit — le choix tient.
        XCTAssertEqual(muscu.exercices.count, 10)
        XCTAssertEqual([muscu.exercice ?? "", muscu.mesure], ["e56", "Meilleure série (kg)"])
        XCTAssertEqual(muscu.progression.first.map { [$0.etiquette, String($0.valeur)] }, ["mar. 10 nov.", "23.0"])
        ecran.choisir(exercice: "e1")
        muscu = try XCTUnwrap(ecran.muscu)
        XCTAssertEqual(muscu.exercice, "e1")
        XCTAssertEqual(muscu.progression.count, 8)
        // Les grands mouvements ont leur niveau, du plus haut au plus bas.
        XCTAssertEqual(muscu.niveaux.first.map { [$0.nom, $0.jauge.titre ?? ""] }, ["Développé couché avec barre", "Intermédiaire · plus fort que ~58 % des pratiquants"])
        XCTAssertNil(muscu.niveauxVide)
        // Sept jours : deux séances, un volume en baisse, la force à égalité.
        ecran.choisir(.jours7)
        muscu = try XCTUnwrap(ecran.muscu)
        XCTAssertEqual(muscu.cles.map { [$0.valeur, $0.evolution, $0.sens] }, [["2", "↘ −1", "baisse"], ["17,7 t", "↘ −25 %", "baisse"], ["0 %", "1RM est. moyen", "hausse"]])
        XCTAssertEqual(muscu.force.first?.evolution, "= 0 %")
        XCTAssertEqual(muscu.force.first?.sens, "")
        XCTAssertEqual(muscu.exercice, "e1", "l'exercice choisi reste suivi quand il a des séances sur la période")
        // Un seul jour sans séance : tout est dit vide.
        ecran.choisir(.perso(debut: 0, fin: 0))
        muscu = try XCTUnwrap(ecran.muscu)
        XCTAssertEqual(muscu.cles.map(\.valeur), ["0", "0 kg", "—"])
        XCTAssertEqual(muscu.forceVide, "Aucune séance de musculation sur la période. Ta force exercice par exercice apparaîtra ici.")
        XCTAssertEqual(muscu.programmesVide, "Pas encore de séance enregistrée.")
        XCTAssertEqual(muscu.progressionVide, ProgresMuscu.progressionAucun)
        XCTAssertTrue(muscu.exercices.isEmpty)
        XCTAssertNil(muscu.exercice)
        XCTAssertEqual(muscu.recordsVide, "Pas encore de record enregistré.")
    }

    /// Progrès › Cardio sur le compte de démonstration : la semaine, la période, l'allure en course puis à vélo.
    @MainActor
    func testProgresCardioDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleProgres(application: a, fuseau: TimeZone(identifier: "UTC")!)
        var cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual([cardio.semaine.pourcent, cardio.semaine.minutes, cardio.semaine.sur], ["57 %", "85", "/ 150 min"])
        XCTAssertEqual(cardio.semaine.part, 85.0 / 150, accuracy: 1e-9)
        XCTAssertEqual(cardio.semaine.conseil, "Encore 65 min : par exemple 2 sorties de 40 min, ou moitié moins en intense (une minute intense compte double).")
        XCTAssertEqual(cardio.tuiles.map { [$0.titre, $0.valeur, $0.unite, $0.evolution, $0.sens] },
                       [["Total période", "547", "min", "↗ +547 min", "bon"], ["Moyenne", "128", "min / sem", "objectif 150", "mauvais"]])
        XCTAssertEqual(cardio.barres.map { "\($0.etiquette) : \(Int($0.facile)) + \(Int($0.moderee)) + \(Int($0.intense))" },
                       ["9 nov. : 0 + 0 + 0", "16 nov. : 60 + 90 + 0", "23 nov. : 60 + 77 + 0", "30 nov. : 75 + 0 + 100", "7 déc. : 40 + 45 + 0"])
        XCTAssertEqual(cardio.objectif, 150)
        XCTAssertEqual(cardio.noteSemaines, "Objectif de 150 min atteint 2 semaines sur 5. Une minute intense compte double.")
        // L'allure : la course d'abord (le premier sport qui a des distances), une courbe dès trois sorties.
        XCTAssertEqual(cardio.sports.map(\.nom), ["Course", "Vélo", "Natation", "Marche", "Rameur"])
        XCTAssertEqual([cardio.sport ?? "", cardio.nomAllure], ["course", "Allure"])
        XCTAssertTrue(cardio.allureEnMinutes)
        XCTAssertFalse(cardio.allureRepliee)
        XCTAssertEqual(cardio.allure.map { $0.etiquette + " — " + $0.texte }, ["23 nov. — 5:12 /km · 10 km · 52 min", "30 nov. — 5:21 /km · 5,6 km · 30 min", "7 déc. — 5:29 /km · 8,2 km · 45 min"])
        XCTAssertEqual(cardio.noteAllure, "Plus lent de 17 s /km entre le début et la fin de la période. Plus la courbe monte, plus tu vas vite.")
        XCTAssertEqual(cardio.records.map { [$0.valeur, $0.titre, $0.sous] },
                       [["5:12", "Meilleure allure", "/km · 23 nov."], ["10 km", "Plus longue sortie", "23 nov."], ["175 min", "Meilleure semaine", "du 30 nov."]])
        XCTAssertEqual(ProgresCardio.ecrire(5.2, enMinutes: true), "5:12")
        XCTAssertEqual(ProgresCardio.ecrire(24.56, enMinutes: false), "24,6")
        // Les pas : rien de noté sur les 30 jours d'avant, pas d'écart à montrer.
        XCTAssertEqual([cardio.pas ?? "", cardio.evolutionPas, cardio.sensPas], ["8\u{a0}758", "", ""])
        XCTAssertNil(cardio.pasVide)
        XCTAssertEqual(cardio.pasParJour.count, 30)

        // À vélo : une vitesse, pas encore assez de sorties pour une courbe. Le choix tient d'une période à l'autre.
        ecran.choisir(sport: "cyclisme")
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual([cardio.sport ?? "", cardio.nomAllure], ["cyclisme", "Vitesse"])
        XCTAssertFalse(cardio.allureEnMinutes)
        XCTAssertTrue(cardio.allureRepliee)
        XCTAssertEqual(cardio.noteAllure, "Encore 1 sortie avec la distance pour voir ta courbe de vitesse (dernière : 26 km/h).")
        XCTAssertEqual(cardio.records.prefix(2).map { [$0.valeur, $0.titre, $0.sous] }, [["26 km/h", "Meilleure vitesse", "5 déc."], ["32,5 km", "Plus longue sortie", "5 déc."]])
        ecran.choisir(.tout)
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual(cardio.sport, "cyclisme")
        // « Tout » : rien à quoi comparer, et les semaines partent de la première séance.
        XCTAssertEqual(cardio.tuiles.map { [$0.valeur, $0.evolution, $0.sens] }, [["547", "", ""], ["174", "objectif 150", "bon"]])
        XCTAssertEqual(cardio.barres.map(\.etiquette), ["16 nov.", "23 nov.", "30 nov.", "7 déc."])
        // Un sport sans sortie sur la période : le premier qui en a le remplace.
        ecran.choisir(sport: "yoga")
        XCTAssertEqual(ecran.cardio?.sport, "course")
        // Aujourd'hui seul : une nage, et rien à vélo — le choix passe à la natation.
        ecran.choisir(sport: "cyclisme")
        ecran.choisir(.perso(debut: 364, fin: 364))
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertEqual(cardio.sport, "natation")
        XCTAssertEqual(cardio.noteAllure, "Encore 2 sorties avec la distance pour voir ta courbe d'allure (dernière : 2:40 /100 m).")
        XCTAssertEqual(cardio.noteSemaines, "Objectif de 150 min atteint 0 semaine sur 1. Une minute intense compte double.")
        XCTAssertEqual(cardio.records.first.map { [$0.valeur, $0.titre, $0.sous] }, ["2:40", "Meilleure allure", "/100 m · 8 déc."])
        // Il y a un an : rien du tout. Les records, eux, restent ceux de tout l'historique.
        ecran.choisir(.perso(debut: 0, fin: 6))
        cardio = try XCTUnwrap(ecran.cardio)
        XCTAssertNil(cardio.sport)
        XCTAssertTrue(cardio.sports.isEmpty)
        XCTAssertEqual(cardio.noteAllure, "Indique la distance de tes séances (course, vélo, natation, marche, rameur) pour suivre ton allure.")
        XCTAssertEqual(cardio.noteSemaines, "Aucune séance cardio sur cette période. Ajoute-en depuis Séance › Cardio.")
        XCTAssertEqual(cardio.tuiles.map { [$0.valeur, $0.evolution, $0.sens] }, [["0", "", ""], ["0", "objectif 150", "mauvais"]])
        XCTAssertEqual(cardio.records.map { [$0.valeur, $0.titre, $0.sous] }, [["90 min", "Plus longue séance", "21 nov."], ["10", "Séances au total", ""], ["175 min", "Meilleure semaine", "du 30 nov."]])
        XCTAssertEqual(cardio.pasVide, "Aucun pas noté sur la période.")
    }

    /// Progrès › Repas sur le compte de démonstration : ce que l'écran affiche, valeur par valeur.
    @MainActor
    func testProgresRepasDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleProgres(application: a, fuseau: TimeZone(identifier: "UTC")!)
        let repas = try XCTUnwrap(ecran.repas)
        XCTAssertNil(repas.vide)
        XCTAssertEqual(repas.cles.map { [$0.titre, $0.valeur, $0.sous] }, [
            ["Moyenne / jour", "1\u{a0}559 kcal", "Objectif moyen 1\u{a0}892 · déficit de 333 kcal"],
            ["Dans la cible", "6 / 20 j", "à ± 10 % de l’objectif"],
            ["Protéines", "1,5 g/kg", "Vise au moins 1,6 g/kg"],
            ["Eau / jour", "0 L", "Objectif 2,8 L"],
        ])
        XCTAssertEqual(repas.cles.map(\.ton), [.neutre, .mauvais, .attention, .neutre])
        // Rien de noté sur les 30 jours d'avant : aucune évolution à montrer.
        XCTAssertTrue(repas.cles.allSatisfy { $0.evolution == nil && !$0.large })
        XCTAssertNil(repas.constat)
        XCTAssertEqual(repas.courbes.map { [$0.cle, $0.onglet, $0.nom, $0.unite] }, [
            ["kcal", "Calories", "Consommées", "kcal"], ["p", "Prot.", "Protéines (g)", "g"], ["c", "Gluc.", "Glucides (g)", "g"],
            ["f", "Lip.", "Lipides (g)", "g"], ["eau", "Eau", "Eau bue", "ml"],
        ])
        XCTAssertEqual(repas.courbes.map { $0.valeurs.count }, [30, 30, 30, 30, 30])
        XCTAssertEqual(repas.courbes.map { $0.valeurs.compactMap { $0 }.count }, [22, 22, 22, 22, 22])
        XCTAssertEqual(repas.weekEnds.filter { $0 }.count, 8)
        XCTAssertEqual(repas.repartition.map(\.texte), ["Protéines 29 % · 110 g", "Glucides 46 % · 178 g", "Lipides 25 % · 43 g"])
        XCTAssertEqual(repas.aliments.map { "\($0.nom) · \($0.fois) · \($0.part)" }, [
            "Skyr nature · 22 · 15 % de tes protéines", "Flocons d'avoine · 22 · 20 % de tes glucides", "Banane · 22 · 14 % de tes glucides",
        ])

        // Sept jours : la période d'avant est notée elle aussi, l'évolution s'affiche.
        ecran.choisir(.jours7)
        let semaine = try XCTUnwrap(ecran.repas)
        XCTAssertEqual(semaine.etiquettes.count, 7)
        XCTAssertEqual(semaine.cles.map { $0.evolution?.texte ?? "" }, ["▲ +3 % vs période préc.", "▲ +60 pts vs période préc.", "▲ +1 % vs période préc.", ""])
        XCTAssertEqual(semaine.cles.map { $0.evolution?.sens ?? "" }, ["hausse", "hausse", "hausse", ""])
        // Un compte sans rien : l'onglet le dit.
        ecran.choisirPerso()
        ecran.regler(debut: "2026-11-09")
        ecran.regler(fin: "2026-11-10")
        XCTAssertEqual(ecran.repas?.vide, "Aucune journée renseignée sur cette période. Élargis la sélection ou commence à noter tes repas.")
    }

    /// L'onglet Progrès sur le compte de démonstration : la période, la tendance du poids, la projection vers le poids
    /// visé, la composition, les mensurations — puis un poids visé changé et des mesures notées.
    @MainActor
    func testProgresDuCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleProgres(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(ecran.periode, .jours30)
        XCTAssertEqual(ecran.resume, "9 nov. → 8 déc. · comparé aux 30 jours d’avant")
        XCTAssertEqual([ecran.debut, ecran.fin], ["2026-11-09", "2026-12-08"])
        var corps = try XCTUnwrap(ecran.corps)
        // Trois semaines de pesées qui descendent doucement : 0,3 kg par semaine, un rythme durable.
        XCTAssertNil(corps.vide)
        XCTAssertEqual(corps.cles.map { [$0.titre, $0.valeur, $0.sous] }, [["Tendance", "74,3 kg", "−0,8 kg sur la période"], ["Rythme", "−0,3 kg/sem.", "0,4 % du poids par semaine — rythme durable"]])
        XCTAssertEqual(corps.cles.last?.ton, .bon)
        XCTAssertEqual(corps.pesees.compactMap { $0 }.count, 8)
        XCTAssertEqual(corps.etiquettes.count, 30)
        XCTAssertEqual([corps.projection, corps.actionProjection ?? ""], ["À ce rythme, objectif 72 kg vers le 29 janv. 2027.", "Modifier"])
        XCTAssertEqual(corps.compo.map { [$0.nom, $0.texte, $0.ecart ?? ""] }, [["Masse grasse", "18 %", "−0,9 pt"], ["Muscle", "77,8 %", "+1,6 pt"]])
        XCTAssertFalse(corps.sansCompo)
        XCTAssertEqual(corps.mensurations.map { [$0.nom, $0.valeur, $0.ecart, $0.sens] }, [["Tour de taille", "84,5 cm", "−1,5 cm", "bon"], ["Poitrine", "101,5 cm", "+0,5 cm", "bon"], ["Bras", "36 cm", "+0,5 cm", "bon"]])

        // Sept jours : deux pesées seulement, pas encore de tendance sur la période.
        ecran.choisir(.jours7)
        XCTAssertEqual(ecran.resume, "2 déc. → 8 déc. · comparé aux 7 jours d’avant")
        XCTAssertEqual(ecran.corps?.etiquettes.count, 7)
        // Tout : depuis le premier jour noté.
        ecran.choisir(.tout)
        XCTAssertEqual(ecran.resume, "17 nov. → 8 déc. · tout l’historique")
        // Une plage choisie à la main : le début poussé après la fin emmène la fin avec lui.
        ecran.choisirPerso()
        ecran.regler(fin: "2026-11-30")
        XCTAssertEqual([ecran.debut, ecran.fin, ecran.duree], ["2026-11-17", "2026-11-30", "14 jours"])
        ecran.regler(debut: "2026-12-04")
        XCTAssertEqual([ecran.debut, ecran.fin, ecran.duree], ["2026-12-04", "2026-12-04", "1 jour"])
        XCTAssertEqual(ecran.resume, "4 déc. → 4 déc. · comparé à la veille")
        ecran.choisir(.jours30)

        // Le poids visé : un poids de maigreur pose la question, 0 l'efface.
        var vise = try XCTUnwrap(ecran.saisiePoidsVise())
        XCTAssertEqual([vise.titre, vise.champ, vise.unite], ["Poids visé", "72", "kg"])
        vise.champ = "55"
        guard case .question(let question) = ecran.valider(vise) else { return XCTFail("une question était attendue") }
        XCTAssertEqual(question, "Avec 1,78 m, 55 kg donnerait un IMC de 17,4 : en dessous de 18,5, c'est de la maigreur, déconseillé pour la santé. Tu gardes cet objectif ?")
        XCTAssertEqual(a.depot?.coffre.profil["poidsVise"], 72)
        vise.champ = "76"
        XCTAssertEqual(ecran.valider(vise), .faite)
        XCTAssertEqual(ecran.corps?.projection, "Attention : à ce rythme, tu t'éloignes de ton objectif de 76 kg.")
        vise.champ = "0"
        XCTAssertEqual(ecran.valider(vise), .faite)
        XCTAssertEqual(a.depot?.coffre.profil["poidsVise"], JSONValeur.nul)
        XCTAssertEqual([ecran.corps?.projection ?? "?", ecran.corps?.actionProjection ?? "?", ecran.corps?.suiteProjection ?? "?"], ["", "Fixer un poids visé", "pour voir quand tu l'atteins à ce rythme."])

        // Les mesures d'aujourd'hui : le poids de la journée, un tour de taille.
        var mesures = try XCTUnwrap(ecran.mesures())
        XCTAssertEqual([mesures.titre, mesures.poids, mesures.champs["tailleCm"] ?? "?"], ["Mesures — Aujourd'hui", "74,1", ""])
        mesures.champs["tailleCm"] = "83,5"
        mesures.champs["grassePct"] = "17,8"
        ecran.enregistrer(mesures)
        corps = try XCTUnwrap(ecran.corps)
        XCTAssertEqual(corps.mensurations.first.map { [$0.nom, $0.valeur, $0.ecart] }, ["Tour de taille", "83,5 cm", "−2,5 cm"])
        XCTAssertEqual(corps.compo.first?.texte, "17,8 %")
        XCTAssertEqual(a.depot?.coffre.profil["mesures"]?[Demonstration.aujourdHui], ["poids": 74.1, "grassePct": 17.8, "muscleKg": .nul, "osKg": .nul, "eauPct": .nul, "tailleCm": 83.5])
    }

    @MainActor
    func testLeCompteDeDemonstration() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-demo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.synchro, .aJour)
        let ecran = ModeleRepas(application: a)
        XCTAssertEqual(ecran.titre, "Aujourd'hui")
        XCTAssertEqual(ecran.sousTitre, "mardi 8 décembre")
        XCTAssertEqual(ecran.sections.map { $0.aliments.count }, [3, 3, 1, 0])
        XCTAssertEqual(ecran.sections[0].aliments.map(\.nom), ["Skyr nature", "Flocons d'avoine", "Banane"])
        XCTAssertEqual(ecran.totaux.kcal, 1068)
        XCTAssertEqual(ecran.cibles.objectif, "seche")
        XCTAssertEqual(ecran.cibles.cible, 1948)   // en sèche : la dépense du jour (natation du matin et séance prévue comprises) moins 20 %
        XCTAssertEqual(ecran.reste, 880)
        // Un mardi, après six semaines de séances le mardi : une séance est prévue ce soir, et elle compte déjà.
        let prevue = try XCTUnwrap(ecran.cibles.seancePrevue)
        XCTAssertEqual(prevue.programmeNom, "Haut du corps")
        XCTAssertEqual(prevue.source, "habitude")
        XCTAssertEqual(prevue.heure, 18.5)
        XCTAssertGreaterThan(ecran.cibles.prevueObjectif, 100)
        XCTAssertEqual(ecran.cibles.poids, 74.1)

        // « Ta journée » : d'où vient l'objectif, ligne par ligne. La balance du compte mesure la masse grasse : le
        // métabolisme de base se calcule sur la masse maigre (370 + 21,6 × 60,8 kg).
        XCTAssertEqual(ecran.depense, "Dépense estimée : 2\u{a0}435 kcal")
        XCTAssertEqual(ecran.detail.lignes.map(\.libelle), ["Métabolisme de base", "Vie courante (× 1,2)", "Pas au-delà de 4 000", "Séances de sport (dont Haut du corps, prévue)",
                                                           "Ajustement d'après ta balance", "Dépense totale estimée", "Objectif (sèche −20 %)"])
        XCTAssertEqual(ecran.detail.lignes.map(\.valeur), ["1\u{a0}682 kcal", "336 kcal", "+ 70 kcal", "+ 446 kcal", "− 100 kcal", "2\u{a0}435 kcal", "1\u{a0}948 kcal"])
        XCTAssertEqual(ecran.detail.note, "D'après tes repas et ta balance des 4 dernières semaines, tu dépenses environ 1\u{202f}920\u{a0}kcal par jour ; la formule en prévoyait 2\u{202f}352. "
            + "Recalculé chaque lundi, 100\u{a0}kcal d'écart au plus d'une semaine à l'autre.")
        XCTAssertEqual(ecran.detail.lignes.map(\.total), [false, false, false, false, false, true, true])
        XCTAssertEqual(ecran.detail.eau.valeur, "3\u{202f}000 ml")
        XCTAssertEqual(ecran.detail.notePoids, "")
        XCTAssertEqual(DetailDepense.explications.map(\.titre), ["Métabolisme de base", "Vie courante", "Séances", "Ajustement", "Objectif"])

        // La feuille d'ajout du dîner : le repas d'hier à reprendre, les habitués, et une recherche en ligne.
        let feuille = ModeleAjout(application: a, jour: ecran.jour, repas: "dinner")
        feuille.rechercheAutomatique = false
        XCTAssertEqual(feuille.titre, "Souvent au dîner")
        XCTAssertEqual(feuille.reprises.map(\.titre), ["Hier"])
        XCTAssertEqual(Set(feuille.lignes.map(\.nom)), ["Pâtes complètes cuites", "Saumon", "Courgettes"])
        feuille.chercher("riz")
        XCTAssertEqual(feuille.lignes.map(\.nom), ["Riz basmati cuit"])
        XCTAssertEqual(feuille.enLigne, .enCours)
        await feuille.chercherEnLigne()
        XCTAssertEqual(feuille.enLigne, .faite)
        XCTAssertNil(feuille.probleme)
        XCTAssertEqual(feuille.groupes.map(\.titre), ["Créés par les utilisateurs", "Base d’aliments"])
        XCTAssertEqual(feuille.groupes[0].lignes.map(\.meta), ["142 kcal/100 g · créé par un utilisateur"])
        XCTAssertEqual(feuille.groupes[1].lignes.map(\.nom), ["Riz basmati, cru", "Riz complet, cru", "Riz thaï, cru", "Riz au lait"])
        // Un aliment trouvé, pesé cuit : 150 g de riz cuit comptés comme 54 g de riz cru.
        var riz = try XCTUnwrap(feuille.portion(feuille.groupes[1].lignes[0].id))
        XCTAssertEqual(riz.noteCuit?.texte, "Valeurs pour le riz cru. Pesé cuit ?")
        riz.choisir(150)
        riz.basculerCuit()
        XCTAssertEqual(riz.noteCuit?.texte, "150 g cuit comptés comme 54 g cru.")
        XCTAssertEqual(riz.kcal, "190")
        feuille.ajouter(riz)
        XCTAssertEqual(feuille.pied.titre, "Dîner · 190 kcal")
        let note = try XCTUnwrap(a.depot?.coffre.journees[ecran.jour]?["meals"]?["dinner"]?.liste?.first)
        XCTAssertEqual(note["grams"], 54)
        XCTAssertEqual(note["cuit"], 150)
        XCTAssertEqual(note["fib"], 0.76)
        feuille.annulerDernier()
        XCTAssertEqual(feuille.pied.titre, "Dîner · 0 kcal")

        // Un aliment noté : sa quantité se modifie et ses valeurs suivent ; il se duplique ; une quantité hors de
        // l'ordinaire pose la question, et « Annuler » revient à la quantité d'avant.
        var flocons = try XCTUnwrap(ecran.edition(repas: "breakfast", rang: 1))
        XCTAssertEqual(flocons.nom, "Flocons d'avoine")
        XCTAssertEqual(flocons.champ, "60")
        XCTAssertEqual(flocons.unite, "g")
        XCTAssertEqual(flocons.apercu?.kcal, 222)
        flocons.champ = "abc"
        XCTAssertNil(flocons.apercu)
        XCTAssertFalse(ecran.changerQuantite(flocons))
        flocons.champ = "80"
        XCTAssertEqual(flocons.apercu?.kcal, 296)
        XCTAssertEqual(flocons.apercu?.p, 11)
        XCTAssertTrue(ecran.changerQuantite(flocons))
        XCTAssertNil(ecran.question)
        XCTAssertEqual(ecran.sections[0].aliments[1].quantite, "80\u{a0}g")
        XCTAssertEqual(ecran.totaux.kcal, 1142)
        ecran.dupliquer(repas: "breakfast", rang: 1)
        XCTAssertEqual(ecran.sections[0].aliments.map(\.nom), ["Skyr nature", "Flocons d'avoine", "Flocons d'avoine", "Banane"])
        XCTAssertEqual(ecran.totaux.kcal, 1438)
        var copie = try XCTUnwrap(ecran.edition(repas: "breakfast", rang: 2))
        copie.champ = "2000"
        XCTAssertTrue(ecran.changerQuantite(copie))
        XCTAssertEqual(ecran.question?.texte, "7\u{a0}400 kcal pour « Flocons d'avoine » : c'est beaucoup pour un seul aliment. Faute de frappe ?")
        XCTAssertEqual(ecran.question?.refus, "Annuler")
        XCTAssertEqual(ecran.totaux.kcal, 1142 + 7400)
        ecran.repondre(garder: false)
        XCTAssertNil(ecran.question)
        XCTAssertEqual(ecran.sections[0].aliments[2].quantite, "80\u{a0}g")
        XCTAssertEqual(ecran.totaux.kcal, 1438)
        // Gardée : elle reste, et la question ne revient pas tant que la quantité ne bouge plus.
        XCTAssertTrue(ecran.changerQuantite(copie))
        ecran.repondre(garder: true)
        XCTAssertEqual(ecran.sections[0].aliments[2].quantite, "2\u{a0}000\u{a0}g")
        var gardee = try XCTUnwrap(ecran.edition(repas: "breakfast", rang: 2))
        XCTAssertTrue(ecran.changerQuantite(gardee))
        XCTAssertNil(ecran.question)
        // Une boisson passée en ml compte dans l'eau bue ; retirée, elle n'y compte plus.
        gardee.champ = "250"
        gardee.choisirUnite("ml")
        XCTAssertTrue(ecran.changerQuantite(gardee))
        XCTAssertEqual(a.depot?.coffre.journees[ecran.jour]?["eauMl"], 250)
        ecran.retirer(repas: "breakfast", rang: 2)
        XCTAssertEqual(a.depot?.coffre.journees[ecran.jour]?["eauMl"], 0)
        XCTAssertEqual(ecran.totaux.kcal, 1142)
        ecran.oublierAnnulation()
        // L'écran de la capture « quantite » : le premier aliment du déjeuner.
        XCTAssertEqual(ecran.edition(repas: "lunch", rang: 0)?.nom, "Riz basmati cuit")
        XCTAssertNil(ecran.edition(repas: "dinner", rang: 0))

        // L'eau du jour : le besoin (74,1 kg, 28 ans, 40 minutes de natation), les boutons, le message des 6 litres, une autre quantité.
        XCTAssertEqual(ecran.eau.texte, "0 / 3\u{a0}L")
        XCTAssertEqual(ecran.eau.part, 0)
        ecran.ajouterEau(500)
        ecran.ajouterEau(1000)
        ecran.retirerEau()
        XCTAssertEqual(ecran.eau.texte, "1,25 / 3\u{a0}L")
        XCTAssertEqual(ecran.eau.part, 1250 / 3000, accuracy: 0.0001)
        XCTAssertFalse(ecran.eau.atteint)
        XCTAssertNil(ecran.message)
        var autre = try XCTUnwrap(ecran.saisie(.eau))
        XCTAssertEqual([autre.titre, autre.champ, autre.unite], ["Eau bue", "330", "ml"])
        autre.moins()
        XCTAssertEqual(autre.champ, "280")
        autre.champ = "2500"
        XCTAssertEqual(ecran.valider(autre), .question("2\u{a0}500 ml d'un coup, c'est beaucoup. Faute de frappe ?"))
        XCTAssertEqual(ecran.eau.bu, 1250)
        XCTAssertEqual(ecran.valider(autre, verifie: true), .faite)
        XCTAssertEqual(ecran.eau.bu, 3750)
        XCTAssertTrue(ecran.eau.atteint)
        XCTAssertEqual(ecran.eau.part, 1)
        for _ in 0..<3 { ecran.ajouterEau(1000) }
        XCTAssertEqual(ecran.message, "Plus de 6 L d'eau aujourd'hui. Au-delà, boire trop peut devenir dangereux (le sel du sang se dilue) : bois selon ta soif.")
        ecran.oublierMessage()
        XCTAssertNil(ecran.message)
        // Le bouton − de la gourde, tenu : le total retiré en une fois, jamais sous zéro, sans message.
        ecran.ajouterEau(-750)
        XCTAssertEqual(ecran.eau.bu, 6000)
        ecran.ajouterEau(-10_000)
        XCTAssertEqual(ecran.eau.bu, 0)
        XCTAssertNil(ecran.message)
        // La pesée du jour : elle part de celle d'aujourd'hui ; 30 kg de moins que la veille n'est pas gardé sans question.
        XCTAssertEqual(ecran.pesee, 74.1)
        var pesee = try XCTUnwrap(ecran.saisie(.poids))
        XCTAssertEqual([pesee.titre, pesee.champ, pesee.unite, pesee.note], ["Pesée du jour", "74,1", "kg", "Idéalement le matin, à jeun."])
        pesee.moins()
        pesee.moins()
        XCTAssertEqual(pesee.champ, "73,9")
        XCTAssertEqual(ecran.valider(pesee), .faite)
        XCTAssertEqual(ecran.pesee, 73.9)
        XCTAssertEqual(a.depot?.coffre.profil["mesures"]?[ecran.jour]?["poids"], 73.9)
        XCTAssertEqual(ecran.cibles.poids, 73.9)
        pesee.champ = "20"
        XCTAssertEqual(ecran.valider(pesee), .refus("20 kg, ce n'est pas possible : vérifie la saisie (le poids est en kg)."))
        pesee.champ = "abc"
        XCTAssertEqual(ecran.valider(pesee), .invalide)
        XCTAssertEqual(ecran.pesee, 73.9)
        // Les pas du jour affiché.
        XCTAssertEqual(ecran.pas.nombre, 6200)
        XCTAssertEqual(ecran.pas.zone, "Peu actif")
        XCTAssertEqual(ecran.pas.phrase, "Encore 1\u{a0}300 pas pour 7\u{a0}500, le repère santé.")
        var pas = try XCTUnwrap(ecran.saisie(.pas))
        XCTAssertEqual(pas.champ, "6200")
        pas.plus()
        pas.plus()
        pas.plus()
        XCTAssertEqual(ecran.valider(pas), .faite)
        XCTAssertEqual(ecran.pas.nombre, 7700)
        XCTAssertEqual([ecran.pas.zone, ecran.pas.phrase], ["Actif", "Repère santé atteint."])
        // Les boutons + et − de la carte des pas : le total d'un appui rendu en une fois, entre 0 et 100 000 pas.
        ecran.ajouterPas(-1500)
        XCTAssertEqual(ecran.pas.nombre, 6200)
        XCTAssertEqual(a.depot?.coffre.journees[ecran.jour]?["steps"], 6200)
        ecran.ajouterPas(-10_000)
        XCTAssertEqual(ecran.pas.nombre, 0)
        ecran.ajouterPas(250_000)
        XCTAssertEqual(ecran.pas.nombre, 100_000)
        ecran.ajouterPas(-92_300)
        XCTAssertEqual(ecran.pas.nombre, 7700)

        // Le profil : l'objectif vaut à partir d'aujourd'hui (les repas du jour le suivent), l'ajustement d'après la
        // balance se coupe et se remet, un âge impossible est refusé, la taille et le sexe s'enregistrent.
        let profil = ModeleProfil(application: a)
        XCTAssertEqual(profil.fiche.objectif, "seche")
        XCTAssertEqual([profil.fiche.sexe, profil.age, profil.taille], ["m", "29", "178"])
        XCTAssertTrue(profil.fiche.suitLaBalance)
        XCTAssertTrue(profil.fiche.balanceReglable)
        let enSeche = ecran.cibles.cible
        profil.choisirObjectif("masse")
        XCTAssertEqual(profil.fiche.objectif, "masse")
        XCTAssertEqual(a.depot?.coffre.journees[ecran.jour]?["goal"], "masse")
        ecran.rafraichir()
        XCTAssertEqual(ecran.cibles.objectif, "masse")
        XCTAssertGreaterThan(ecran.cibles.cible, enSeche + 400)
        profil.choisirObjectif("n'importe quoi")
        XCTAssertEqual(profil.fiche.objectif, "masse")
        profil.suivreLaBalance(false)
        XCTAssertFalse(profil.fiche.suitLaBalance)
        XCTAssertEqual(profil.fiche.noteBalance, "Désactivé : ton objectif suit la formule seule.")
        XCTAssertEqual(a.depot?.coffre.profil["ajustementBalance"], false)
        profil.suivreLaBalance(true)
        XCTAssertNil(a.depot?.coffre.profil["ajustementBalance"])
        XCTAssertTrue(profil.fiche.noteBalance.hasPrefix("Cette semaine") || profil.fiche.noteBalance.hasPrefix("Chaque lundi"), profil.fiche.noteBalance)
        profil.age = "9"
        profil.enregistrerCorps()
        XCTAssertEqual(profil.age, "29")
        XCTAssertEqual(a.depot?.coffre.profil["age"], 29)
        profil.age = "30"
        profil.taille = "181,5"
        profil.enregistrerCorps()
        XCTAssertEqual([profil.age, profil.taille], ["30", "181,5"])
        XCTAssertEqual(a.depot?.coffre.profil["height"], 181.5)
        profil.choisirSexe("f")
        XCTAssertEqual(profil.fiche.sexe, "f")
        XCTAssertEqual(a.depot?.coffre.profil["gender"], "f")
        XCTAssertEqual(a.depot?.coffre.profil["age"], 30)
        // Le besoin en eau suit : 33 ml par kg à 30 ans, 5 % de moins pour une femme, 10 ml par minute de sport.
        ecran.rafraichir()
        XCTAssertEqual(ecran.eau.besoin, 2700)
        // Un âge tapé mais pas encore validé part avec le changement de sexe (comme dans l'appli web).
        profil.age = "31"
        profil.choisirSexe("m")
        XCTAssertEqual(a.depot?.coffre.profil["age"], 31)
        XCTAssertEqual([profil.fiche.sexe, profil.age], ["m", "31"])

        // Le code-barres : le yaourt de la base, trouvé sous son nom, ajouté au dîner ; un code que personne ne
        // connaît propose la saisie à la main.
        switch await feuille.chercherCode(" " + Demonstration.codeBarresDuYaourt + " ") {
        case .trouve(let yaourt):
            XCTAssertEqual([yaourt.titre, yaourt.provenance, yaourt.uniteMontree], ["Yaourt nature", "Trouvé dans : ta base perso", "g"])
            XCTAssertEqual(yaourt.kcal100, 61)
            XCTAssertEqual(feuille.ajouter(yaourt, quantite: "125"), .ajoute)
            let note = try XCTUnwrap(a.depot?.coffre.journees[ecran.jour]?["meals"]?["dinner"]?.liste?.last)
            XCTAssertEqual([note["name"], note["grams"], note["code"], note["kcal"]], ["Yaourt nature", 125, .texte(Demonstration.codeBarresDuYaourt), 76.25])
            feuille.annulerDernier()
        case .introuvable(let question):
            XCTFail("le yaourt de la base n'a pas été trouvé : " + question)
        }
        switch await feuille.chercherCode("0000000000000") {
        case .trouve(let p): XCTFail("un produit inconnu a été trouvé : " + p.titre)
        case .introuvable(let question): XCTAssertEqual(question, "Produit introuvable (OpenFoodFacts et tes aliments déjà enregistrés). Le saisir à la main, avec ce code-barres ?")
        }
        XCTAssertEqual(feuille.saisieAvecCode(" 0000000000000 ").code, "0000000000000")

        // Sans accord, la porte ; sans compte, l'écran de connexion.
        let sansAccord = await Demonstration.application(dossier: dossier.appendingPathComponent("b"), accord: false)
        XCTAssertEqual(sansAccord.etat, .accordRequis)
        let deconnectee = await Demonstration.application(dossier: dossier.appendingPathComponent("c"), connectee: false)
        XCTAssertEqual(deconnectee.etat, .deconnectee)
    }
}
