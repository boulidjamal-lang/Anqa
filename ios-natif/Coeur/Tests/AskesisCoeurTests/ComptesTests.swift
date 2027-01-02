import XCTest
@testable import AskesisCoeur

/// Créer un compte, choisir son nom d'utilisateur, changer de mot de passe : de bout en bout, face au faux serveur.
/// Les vérifications, leur ordre et leurs phrases sont ceux de l'appli web (`creerCompte`, `motDePasseOublie`,
/// `enregistrerPseudo`) ; les demandes envoyées, ceux du relevé de DemandesTests.
final class ComptesTests: XCTestCase {
    private var racine: URL!

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-comptes-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func app(_ faux: any Transport, _ garde: GardeEnMemoire = GardeEnMemoire(), retourApp: String? = nil) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        r.retourEmail = "https://site.test/"
        r.retourApp = retourApp
        let a = Application(reglages: r, transport: faux, garde: garde, maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        return a
    }

    private let nouveau = "nouveau@exemple.test"

    /// Le lien d'un email rouvre l'app : l'adresse confirmée, le compte est ouvert sans rien retaper.
    @MainActor
    func testLeLienDeConfirmationRouvreLAppConnectee() async throws {
        let faux = FauxSupabase()
        let a = app(faux, retourApp: "com.test.app://compte")
        await a.demarrer()
        let suite = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
        XCTAssertEqual(suite, .aConfirmer("Compte créé : ouvre sur cet iPhone le lien reçu par email, il te ramène ici. Sinon, reviens toucher « Se connecter »."))
        let journal = await faux.journal
        XCTAssertTrue(journal.contains { $0.contains("signup") && $0.contains("redirect_to=com.test.app://compte") }, "\(journal)")
        let lien = "com.test.app://compte" + (await faux.toucherLeLien(nouveau, "signup"))
        await a.ouvrirLien(try XCTUnwrap(URL(string: lien)))
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.email, nouveau)
        XCTAssertFalse(a.nouveauMotDePasseDemande)
        XCTAssertNil(a.messageLien)
    }

    /// L'app réveillée par le lien n'a pas encore de réseau : elle insiste, sans déranger. S'il ne vient pas, elle dit que l'adresse est
    /// confirmée et quoi toucher.
    @MainActor
    func testLeLienInsisteQuandLeReseauSeReveille() async throws {
        for (echecs, reussit) in [(3, true), (99, false)] {
            let faux = FauxSupabase()
            let a = app(faux, retourApp: "com.test.app://compte")
            await a.demarrer()
            _ = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
            let lien = "com.test.app://compte" + (await faux.toucherLeLien(nouveau, "signup"))
            await faux.couper(true)
            var attentes = 0
            a.patienter = { _ in
                attentes += 1
                if attentes == echecs { await faux.couper(false) }
            }
            await a.ouvrirLien(try XCTUnwrap(URL(string: lien)))
            XCTAssertEqual(a.etat, reussit ? .connectee : .deconnectee)
            XCTAssertEqual(a.messageLien, reussit ? nil : "Ton adresse est confirmée, mais le réseau n'a pas répondu. Touche « Se connecter ».")
            XCTAssertNil(a.avis)
        }
    }

    /// « Mot de passe oublié ? » : le lien ouvre le compte et demande le nouveau mot de passe, dans l'app.
    @MainActor
    func testLeLienDuMotDePasseOublieDemandeLeNouveauDansLApp() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux, retourApp: "com.test.app://compte")
        await a.demarrer()
        _ = await a.motDePasseOublie(email: Banc.email) { _ in true }
        let envoyes = await faux.reinitialisations
        XCTAssertEqual(envoyes.map(\.retour), ["com.test.app://compte"])
        let lien = "com.test.app://compte" + (await faux.toucherLeLien(Banc.email, "recovery"))
        await a.ouvrirLien(try XCTUnwrap(URL(string: lien)))
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertTrue(a.nouveauMotDePasseDemande)
        let erreur = await a.changerMotDePasse("un-tout-nouveau")
        XCTAssertNil(erreur)
        let change = await faux.comptes[Banc.email]?.motDePasse
        XCTAssertEqual(change, "un-tout-nouveau")
        // Touché une seconde fois : le lien ne sert plus, et on le dit ; le compte reste ouvert.
        await a.ouvrirLien(try XCTUnwrap(URL(string: "com.test.app://compte#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid")))
        XCTAssertEqual(a.messageLien, "Ce lien a expiré ou a déjà servi. Connecte-toi, ou touche « Mot de passe oublié ? » pour en recevoir un autre.")
        XCTAssertEqual(a.etat, .connectee)
    }

    /// Le lien d'un autre compte que le compte ouvert ne le remplace pas ; une adresse quelconque ne fait rien.
    @MainActor
    func testUnLienDUnAutreCompteNeRemplacePasCeluiQuiEstOuvert() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.ajouterCompte("autre@exemple.test", "secret-autre", id: "u2")
        let a = app(faux, retourApp: "com.test.app://compte")
        await a.demarrer()
        let erreur = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(erreur)
        let lien = "com.test.app://compte" + (await faux.toucherLeLien("autre@exemple.test", "recovery"))
        await a.ouvrirLien(try XCTUnwrap(URL(string: lien)))
        XCTAssertEqual(a.email, Banc.email)
        XCTAssertFalse(a.nouveauMotDePasseDemande)
        XCTAssertEqual(a.messageLien?.contains(Banc.email), true)
        a.messageLien = nil
        await a.ouvrirLien(try XCTUnwrap(URL(string: "com.test.app://autre?x=1")))
        XCTAssertNil(a.messageLien)
    }

    @MainActor
    func testLesVerificationsDeLaCreationSontCellesDeLAppliWeb() async throws {
        let faux = FauxSupabase()
        let a = app(faux)
        func creer(_ email: String = "a@b.test", _ mdp: String = "secret", _ pseudo: String = "bon.nom", _ c: Bool = true, _ s: Bool = true) async -> Application.SuiteCreation {
            await a.creerCompte(email: email, motDePasse: mdp, pseudo: pseudo, conditions: c, sante: s)
        }
        let refus = Application.SuiteCreation.refus
        let vide = await creer(" ", "secret")
        XCTAssertEqual(vide, refus("Renseigne une adresse email et un mot de passe."))
        let sansMdp = await creer("a@b.test", "")
        XCTAssertEqual(sansMdp, refus("Renseigne une adresse email et un mot de passe."))
        let court = await creer("a@b.test", "12345")
        XCTAssertEqual(court, refus("Mot de passe trop court (6 caractères minimum)."))
        // L'ordre : le mot de passe d'abord, puis le nom, puis les cases.
        let courtEtSansNom = await creer("a@b.test", "123", "")
        XCTAssertEqual(courtEtSansNom, refus("Mot de passe trop court (6 caractères minimum)."))
        let sansNom = await creer("a@b.test", "secret", "  ")
        XCTAssertEqual(sansNom, refus("Choisis un nom d'utilisateur."))
        // Un email tombé dans le champ du nom (remplissage automatique) est ignoré.
        let emailDansLeNom = await creer("a@b.test", "secret", "moi@exemple.test")
        XCTAssertEqual(emailDansLeNom, refus("Choisis un nom d'utilisateur."))
        // Même « @nom » : sur le site, une arobase dans ce champ le vide (c'est un email qui s'y est glissé).
        let arobase = await creer("a@b.test", "secret", "@alex.fit")
        XCTAssertEqual(arobase, refus("Choisis un nom d'utilisateur."))
        let accents = await creer("a@b.test", "secret", "Éloïse")
        XCTAssertEqual(accents, refus("3 à 20 caractères : lettres minuscules, chiffres, point ou tiret bas (sans espace ni accent)."))
        let trop = await creer("a@b.test", "secret", "ab")
        XCTAssertEqual(trop, refus(Pseudo.erreurLongueur))
        let interdit = await creer("a@b.test", "secret", "hitler")
        XCTAssertEqual(interdit, refus(Pseudo.erreurInterdit))
        let sansCases = await creer("a@b.test", "secret", "bon.nom", true, false)
        XCTAssertEqual(sansCases, refus("Coche les deux cases pour créer ton compte."))
        let uneCase = await creer("a@b.test", "secret", "bon.nom", false, true)
        XCTAssertEqual(uneCase, refus("Coche les deux cases pour créer ton compte."))
        // Rien de tout cela n'a atteint le serveur.
        let journal = await faux.journal
        XCTAssertEqual(journal, [])
    }

    @MainActor
    func testCreerUnCompteConfirmerSonAdressePuisSeConnecter() async throws {
        let faux = FauxSupabase()
        let garde = GardeEnMemoire()
        let a = app(faux, garde)

        // « Nouveau.Compte » est écrit comme le serveur le garde.
        let suite = await a.creerCompte(email: "  " + nouveau + " ", motDePasse: "mot-de-passe-neuf", pseudo: "  Nouveau.Compte ", conditions: true, sante: true)
        XCTAssertEqual(suite, .aConfirmer("Compte créé : ouvre le lien reçu par email pour confirmer ton adresse, puis reviens ici toucher « Se connecter »."))
        XCTAssertEqual(a.etat, .demarrage)
        let compteCree = await faux.comptes[nouveau]
        XCTAssertNotNil(compteCree)
        // L'accord donné est dans le compte : conditions version 1, santé, et le jour.
        let accord = try XCTUnwrap(compteCree?.meta["consentement"])
        XCTAssertEqual(accord["conditions"], 1)
        XCTAssertEqual(accord["sante"], .bool(true))
        XCTAssertEqual(accord["le"]?.texte, "2026-12-08T10:00:00.000Z")
        let demandes = await faux.journal
        XCTAssertEqual(demandes, ["POST /rest/v1/rpc/pseudo_disponible", "POST /auth/v1/signup?redirect_to=https://site.test/"])

        // Tant que l'adresse n'est pas confirmée, la connexion dit quoi faire.
        await a.demarrer()
        let avant = await a.connecter(email: nouveau, motDePasse: "mot-de-passe-neuf")
        XCTAssertEqual(avant, "Ton adresse n'est pas encore confirmée : ouvre le lien reçu par email (regarde aussi dans les indésirables), puis reviens te connecter.")
        XCTAssertNil(a.pseudo)

        // Le lien ouvert, la connexion marche, et le nom choisi à la création est enregistré sans rien redemander.
        await faux.confirmer(nouveau)
        let apres = await a.connecter(email: nouveau, motDePasse: "mot-de-passe-neuf")
        XCTAssertNil(apres)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.pseudo, "nouveau.compte")
        XCTAssertFalse(a.pseudoAChoisir)
        let lignes = await faux.lignes("pseudos")
        XCTAssertEqual(lignes.count, 1)
        XCTAssertEqual(lignes.first?["pseudo"], "nouveau.compte")
        XCTAssertEqual(lignes.first?["partage_seances"], .bool(true))
        XCTAssertEqual(lignes.first?["utilisateur"]?.texte, compteCree?.id)

        // Il est relu à la connexion suivante, sans être réécrit.
        await a.deconnecter()
        XCTAssertNil(a.pseudo)
        await faux.viderJournal()
        _ = await a.connecter(email: nouveau, motDePasse: "mot-de-passe-neuf")
        XCTAssertEqual(a.pseudo, "nouveau.compte")
        let ecritures = await faux.compter("POST /rest/v1/pseudos")
        XCTAssertEqual(ecritures, 0)
    }

    @MainActor
    func testLeServeurQuiOuvreLeCompteTouteDeSuite() async throws {
        let faux = FauxSupabase()
        await faux.confirmationParEmail(false)
        let a = app(faux)
        await a.demarrer()
        let suite = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
        XCTAssertEqual(suite, .connecte)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertEqual(a.email, nouveau)
        XCTAssertEqual(a.pseudo, "nouveau.compte")
        XCTAssertNotNil(a.depot)
    }

    @MainActor
    func testUneAdresseDejaPriseNeCreeRien() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux)
        let suite = await a.creerCompte(email: Banc.email, motDePasse: "autre-mot-de-passe", pseudo: "libre.nom", conditions: true, sante: true)
        XCTAssertEqual(suite, .existeDeja("Un compte existe déjà avec cette adresse : connecte-toi, ou touche « Mot de passe oublié ? »."))
        let mdp = await faux.motDePasse(Banc.email)
        XCTAssertEqual(mdp, Banc.motDePasse)
        // Le nom choisi n'est pas gardé pour ce compte-là.
        await a.demarrer()
        let ok = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(ok)
        XCTAssertTrue(a.pseudoAChoisir)
        XCTAssertNil(a.pseudo)
    }

    @MainActor
    func testUnNomDejaPrisEstRefuseAvantDeCreerLeCompte() async throws {
        let faux = FauxSupabase()
        await faux.poser("pseudos", [["utilisateur": "u9", "pseudo": "gym_bro", "partage_seances": true]])
        let a = app(faux)
        // « à un point ou tiret bas près » : gym.bro est le même nom que gym_bro.
        for nom in ["gym_bro", "Gym.Bro", "gymbro"] {
            let suite = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: nom, conditions: true, sante: true)
            XCTAssertEqual(suite, .refus("Ce nom d'utilisateur est déjà pris : choisis-en un autre."), nom)
        }
        let cree = await faux.comptes[nouveau]
        XCTAssertNil(cree)
        let serveurs = await faux.compter("/auth/v1/signup")
        XCTAssertEqual(serveurs, 0)
    }

    @MainActor
    func testLeServeurSansLaFonctionDeNomLaisseCreerLeCompte() async throws {
        // `pseudo_disponible` n'est pas installée : la création continue, le nom sera enregistré plus tard.
        let a = app(FauxSansFonction(FauxSupabase()))
        let suite = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
        guard case .aConfirmer = suite else { return XCTFail("\(suite)") }
    }

    @MainActor
    func testUnNomPrisEntreTempsEstRedemandeALaConnexion() async throws {
        let faux = FauxSupabase()
        let a = app(faux)
        _ = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
        // Quelqu'un d'autre prend le nom avant la première connexion.
        await faux.poser("pseudos", [["utilisateur": "u9", "pseudo": "nouveau_compte", "partage_seances": true]])
        await faux.confirmer(nouveau)
        let ok = await a.connecter(email: nouveau, motDePasse: "mot-de-passe-neuf")
        XCTAssertNil(ok)
        XCTAssertEqual(a.etat, .connectee)
        XCTAssertNil(a.pseudo)
        XCTAssertTrue(a.pseudoAChoisir)

        let pris = await a.enregistrerPseudo("nouveau.compte")
        XCTAssertEqual(pris, "Ce nom d'utilisateur est déjà pris (ou un nom presque identique, à un point ou tiret bas près).")
        let interdit = await a.enregistrerPseudo("hitler")
        XCTAssertEqual(interdit, Pseudo.erreurInterdit)
        let forme = await a.enregistrerPseudo("a")
        XCTAssertEqual(forme, Pseudo.erreurLongueur)
        XCTAssertTrue(a.pseudoAChoisir)

        let bon = await a.enregistrerPseudo("  @Autre.Nom ")
        XCTAssertEqual(bon, "")
        XCTAssertEqual(a.pseudo, "autre.nom")
        XCTAssertFalse(a.pseudoAChoisir)
        // Changer de nom remplace la ligne du compte.
        let change = await a.enregistrerPseudo("encore.un.nom")
        XCTAssertEqual(change, "")
        let lignes = await faux.lignes("pseudos").filter { $0["utilisateur"] != "u9" }
        XCTAssertEqual(lignes.count, 1)
        XCTAssertEqual(lignes.first?["pseudo"], "encore.un.nom")
        // Redonner son propre nom, à un point près, n'est pas « pris ».
        let sien = await a.enregistrerPseudo("encore_un_nom")
        XCTAssertEqual(sien, "")
    }

    @MainActor
    func testLeNomDeLaCreationNeVaPasAUnAutreCompteDeLAppareil() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux)
        _ = await a.creerCompte(email: nouveau, motDePasse: "mot-de-passe-neuf", pseudo: "nouveau.compte", conditions: true, sante: true)
        // Avant que l'adresse soit confirmée, une autre personne se connecte sur cet appareil : le nom ne lui est pas donné.
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(a.pseudo)
        XCTAssertTrue(a.pseudoAChoisir)
        let lignes = await faux.lignes("pseudos")
        XCTAssertEqual(lignes.count, 0)
        // Le sien est choisi à l'écran ; la fermeture de la demande ne la remet pas avant la prochaine connexion.
        a.remettreLeChoixDuPseudo()
        XCTAssertFalse(a.pseudoAChoisir)
    }

    @MainActor
    func testLesNomsNeSontPasPossiblesSansLeSql() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertTrue(a.pseudoAChoisir)
        // La table n'existe pas encore sur le serveur (le SQL n'a pas été exécuté).
        await faux.tablesEnErreur(404, "42P01")
        let r = await a.enregistrerPseudo("un.nom")
        XCTAssertEqual(r, Messages.sqlAbsent)
        XCTAssertTrue(a.pseudoIndisponible)
        await a.deconnecter()
        XCTAssertFalse(a.pseudoIndisponible)
        XCTAssertFalse(a.pseudoAChoisir)
    }

    @MainActor
    func testMotDePasseOublie() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux)
        var question: String?
        // Sans adresse : on le dit, sans rien demander ni envoyer.
        let sansAdresse = await a.motDePasseOublie(email: "  ") { _ in XCTFail("pas de question sans adresse"); return true }
        XCTAssertEqual(sansAdresse, "Tape d'abord ton adresse email, puis touche « Mot de passe oublié ? ».")
        // La personne renonce à la question : rien n'est envoyé, rien n'est dit.
        let renonce = await a.motDePasseOublie(email: Banc.email) { adresse in question = adresse; return false }
        XCTAssertNil(renonce)
        XCTAssertEqual(question, Banc.email)
        let aucune = await faux.reinitialisations
        XCTAssertEqual(aucune.count, 0)
        // Elle confirme.
        let ok = await a.motDePasseOublie(email: " " + Banc.email + " ") { _ in true }
        XCTAssertEqual(ok, "Email envoyé à \(Banc.email) : suis le lien pour choisir un nouveau mot de passe.")
        let envoyes = await faux.reinitialisations
        XCTAssertEqual(envoyes.map(\.email), [Banc.email])
        XCTAssertEqual(envoyes.map(\.retour), ["https://site.test/"])
        // Trop de demandes : la phrase du serveur, en clair.
        let limite = Enregistreur { _, _ in Reponse(statut: 429, corps: Data(#"{"code":429,"error_code":"over_email_send_rate_limit","msg":"email rate limit exceeded"}"#.utf8)) }
        let b = app(limite)
        let trop = await b.motDePasseOublie(email: Banc.email) { _ in true }
        XCTAssertEqual(trop, "Trop d'emails demandés à la suite : patiente quelques minutes, puis réessaie.")
        let reseau = Enregistreur { _, _ in throw ErreurServeur.reseau("coupé") }
        let c = app(reseau)
        let coupe = await c.motDePasseOublie(email: Banc.email) { _ in true }
        XCTAssertEqual(coupe, "Connexion impossible : " + Messages.panneReseau)
    }

    @MainActor
    func testChangerDeMotDePasse() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(faux)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)

        let court = await a.changerMotDePasse("12345")
        XCTAssertEqual(court, "Mot de passe trop court (6 caractères minimum).")
        let memeQue = await a.changerMotDePasse(Banc.motDePasse)
        XCTAssertEqual(memeQue, "Ce mot de passe est déjà le tien : choisis-en un autre.")
        let ok = await a.changerMotDePasse("un-autre-mot-de-passe")
        XCTAssertNil(ok)
        let mdp = await faux.motDePasse(Banc.email)
        XCTAssertEqual(mdp, "un-autre-mot-de-passe")
        XCTAssertEqual(a.etat, .connectee)

        // L'ancien ne marche plus, le nouveau oui.
        await a.deconnecter()
        let ancien = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertEqual(ancien, "Email ou mot de passe incorrect.")
        let nouveauMdp = await a.connecter(email: Banc.email, motDePasse: "un-autre-mot-de-passe")
        XCTAssertNil(nouveauMdp)

        // Session révoquée entre-temps : retour à l'écran de connexion, avec la phrase qui l'explique.
        await faux.revoquer()
        let revoque = await a.changerMotDePasse("encore-un-autre")
        XCTAssertNotNil(revoque)
        XCTAssertEqual(a.etat, .deconnectee)
    }
}

extension ComptesTests {
    @MainActor
    func testSupprimerSonCompte() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.ajouterCompte("autre@exemple.test", "autre-mot-de-passe", id: "u2")
        await faux.poser("journees", [["utilisateur": "u1", "jour": "2026-12-08", "donnees": ["weight": 72, "maj": 50], "maj": 50], ["utilisateur": "u2", "jour": "2026-12-08", "donnees": ["weight": 80, "maj": 50], "maj": 50]])
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true], ["utilisateur": "u2", "pseudo": "autre", "partage_seances": true]])
        await faux.poserPhotos(["u1/avant.jpg", "u1/apres.jpg", "u2/avant.jpg"])
        let garde = GardeEnMemoire()
        let a = app(faux, garde)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertEqual(a.etat, .connectee)
        let dossier = try XCTUnwrap(a.reglages.dossier.appendingPathComponent("comptes").appendingPathComponent("u1") as URL?)
        XCTAssertTrue(FileManager.default.fileExists(atPath: dossier.path))

        let r = await a.supprimerMonCompte()
        XCTAssertNil(r)
        XCTAssertEqual(a.etat, .deconnectee)
        XCTAssertEqual(a.avis, "Ton compte et toutes tes données ont été supprimés.")
        XCTAssertNil(a.depot)
        XCTAssertFalse(FileManager.default.fileExists(atPath: dossier.path))
        XCTAssertNil(garde.lire(), "la session n'est plus gardée")
        // Chez le serveur : le compte, ses lignes et ses photos ont disparu ; ceux de l'autre compte non.
        let lignes = await faux.lignes("journees")
        XCTAssertEqual(lignes.map { $0["utilisateur"]?.texte }, ["u2"])
        let pseudos = await faux.lignes("pseudos")
        XCTAssertEqual(pseudos.map { $0["utilisateur"]?.texte }, ["u2"])
        let photos = await faux.photos
        XCTAssertEqual(photos, ["u2/avant.jpg"])
        let reconnexion = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertEqual(reconnexion, "Email ou mot de passe incorrect.")
        let ordre = await faux.journal.filter { $0.contains("storage") || $0.contains("supprimer_mon_compte") }
        XCTAssertEqual(ordre, ["POST /storage/v1/object/list/photos-progression", "DELETE /storage/v1/object/photos-progression", "POST /rest/v1/rpc/supprimer_mon_compte"])
    }

    @MainActor
    func testUnAbonnementEnCoursEmpecheLaSuppression() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.abonnement(true)
        let a = app(faux)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let r = await a.supprimerMonCompte()
        XCTAssertEqual(r, "Résilie d'abord ton abonnement Askēsis Pro (Profil › Askēsis Pro › Gérer mon abonnement, sur le site), puis recommence.")
        XCTAssertEqual(a.etat, .connectee, "rien n'est supprimé, l'app reste ouverte")
        XCTAssertNotNil(a.depot)
        let compte = await faux.comptes[Banc.email]
        XCTAssertNotNil(compte)
    }

    @MainActor
    func testSupprimerSonCompteSansLeSqlOuSansReseau() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        let a = app(SansSuppression(faux, reponse: .statut(404, #"{"code":"PGRST202","message":"Could not find the function public.supprimer_mon_compte"}"#)))
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let sql = await a.supprimerMonCompte()
        XCTAssertEqual(sql, "La suppression du compte n'est pas encore activée sur le serveur : l'administrateur doit exécuter le SQL « App iOS et App Store ».")
        XCTAssertEqual(a.etat, .connectee)

        let b = app(SansSuppression(faux, reponse: .statut(500, #"{"message":"boum"}"#)))
        await b.demarrer()
        _ = await b.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let autre = await b.supprimerMonCompte()
        XCTAssertEqual(autre, "Suppression impossible : boum")
        XCTAssertEqual(b.etat, .connectee)

        let c = app(SansSuppression(faux, reponse: .coupure))
        await c.demarrer()
        _ = await c.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let coupe = await c.supprimerMonCompte()
        XCTAssertEqual(coupe, "Suppression impossible : Connexion impossible : " + Messages.panneReseau)
        XCTAssertEqual(c.etat, .connectee)
    }
}

/// Un faux serveur dont la fonction de suppression répond autre chose.
struct SansSuppression: Transport {
    enum Reponse_ { case statut(Int, String), coupure }
    let faux: FauxSupabase
    let reponse: Reponse_
    init(_ faux: FauxSupabase, reponse: Reponse_) { self.faux = faux; self.reponse = reponse }
    func envoyer(_ d: Demande) async throws -> Reponse {
        if d.url.path == "/rest/v1/rpc/supprimer_mon_compte" {
            switch reponse {
            case .statut(let s, let corps): return Reponse(statut: s, corps: Data(corps.utf8))
            case .coupure: throw ErreurServeur.reseau("coupé")
            }
        }
        return try await faux.envoyer(d)
    }
}

/// Un faux serveur dont la fonction `pseudo_disponible` n'est pas installée.
struct FauxSansFonction: Transport {
    let faux: FauxSupabase
    init(_ faux: FauxSupabase) { self.faux = faux }
    func envoyer(_ d: Demande) async throws -> Reponse {
        if d.url.path == "/rest/v1/rpc/pseudo_disponible" {
            return Reponse(statut: 404, corps: Data(#"{"code":"PGRST202","message":"Could not find the function public.pseudo_disponible"}"#.utf8))
        }
        return try await faux.envoyer(d)
    }
}
