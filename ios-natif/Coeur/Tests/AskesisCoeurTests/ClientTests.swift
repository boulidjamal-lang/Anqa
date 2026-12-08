import XCTest
@testable import AskesisCoeur

/// La session gardée sur l'appareil, en mémoire (dans l'app : le trousseau de l'iPhone).
final class GardeEnMemoire: GardeSession, @unchecked Sendable {
    private let verrou = NSLock()
    private var valeur: JSONValeur?

    func lire() -> JSONValeur? { verrou.withLock { valeur } }
    func ecrire(_ session: JSONValeur?) { verrou.withLock { valeur = session } }
}

/// L'heure de l'appareil (secondes), que le test fait avancer.
final class Horloge: @unchecked Sendable {
    private let verrou = NSLock()
    private var t: Double

    init(_ t: Double) { self.t = t }
    var maintenant: Double { verrou.withLock { t } }
    func avancer(_ secondes: Double) { verrou.withLock { t += secondes } }
}

/// Un transport qui note les demandes et répond ce que le test lui dicte.
actor Enregistreur: Transport {
    private(set) var demandes: [Demande] = []
    private let repondre: @Sendable (Demande, Int) throws -> Reponse

    init(_ repondre: @escaping @Sendable (Demande, Int) throws -> Reponse) { self.repondre = repondre }

    func envoyer(_ demande: Demande) async throws -> Reponse {
        demandes.append(demande)
        return try repondre(demande, demandes.count)
    }
}

/// Un compte connecté face au faux serveur.
struct Banc {
    static let base = URL(string: "https://serveur.test")!
    static let email = "moi@exemple.test", motDePasse = "un-mot-de-passe", id = "u1"

    let faux = FauxSupabase()
    let garde = GardeEnMemoire()
    let horloge: Horloge
    let compte: Compte

    init(connecte: Bool = true) async throws {
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: Banc.id)
        await faux.ajouterCompte("autre@exemple.test", "autre-mot-de-passe", id: "u2")
        let h = Horloge(await faux.maintenant)
        horloge = h
        compte = Compte(base: Banc.base, cle: "cle-publique", transport: faux, garde: garde, maintenant: { h.maintenant })
        if connecte { try await compte.connecter(email: Banc.email, motDePasse: Banc.motDePasse) }
    }

    /// Un autre objet « compte » sur le même appareil (même session gardée) : l'app relancée.
    func relance() -> Compte {
        let h = horloge
        return Compte(base: Banc.base, cle: "cle-publique", transport: faux, garde: garde, maintenant: { h.maintenant })
    }

    /// Le temps passe, sur l'appareil comme sur le serveur.
    func avancer(_ secondes: Double) async {
        horloge.avancer(secondes)
        await faux.avancer(secondes)
    }

    /// Le k-ième jour depuis le 1er janvier 2019.
    static func jour(_ k: Int) -> String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return Jours.jour(Date(timeIntervalSince1970: 1_546_300_800 + Double(k) * 86_400), calendrier: utc)
    }

    static func journee(_ k: Int, de utilisateur: String = id) -> [String: JSONValeur] {
        ["utilisateur": .texte(utilisateur), "jour": .texte(jour(k)), "donnees": ["eauMl": .nombre(Double(k))], "maj": .nombre(Double(1000 + k))]
    }

    /// Attend qu'une condition devienne vraie (les demandes voyagent sur d'autres tâches).
    static func jusqua(_ quoi: String, _ condition: @Sendable () async -> Bool) async throws {
        for _ in 0..<2000 {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTFail("jamais arrivé : " + quoi)
    }

    static func erreur<T>(_ corps: () async throws -> T) async -> ErreurServeur? {
        do {
            _ = try await corps()
            return nil
        } catch { return error as? ErreurServeur ?? .illisible("autre erreur : \(error)") }
    }
}

// MARK: - Les tables

final class TablesTests: XCTestCase {

    /// Le serveur ne rend pas plus de 1 000 lignes par demande, sans le dire : un compte de plusieurs années doit
    /// être lu en entier, page après page, chacune reprenant après la dernière clé de la précédente.
    func testUnCompteDePlusDeMilleJourneesEstLuEnEntier() async throws {
        let b = try await Banc()
        // Rangées à l'envers, mêlées à celles d'un autre compte : l'ordre et le tri sont ceux que la demande impose.
        await b.faux.poser("journees", (0..<2345).reversed().map { Banc.journee($0) } + (0..<300).map { Banc.journee($0, de: "u2") })
        let serveur = try await b.compte.serveur()
        await b.faux.viderJournal()

        let lues = try await serveur.lireJournees(apres: nil, jours: [])

        XCTAssertEqual(lues.map(\.cle), (0..<2345).map { Banc.jour($0) })
        XCTAssertEqual(lues.first?.donnees, ["eauMl": 0])
        XCTAssertEqual(lues.last?.maj, 3344)
        let lectures = await b.faux.journal
        XCTAssertEqual(lectures.count, 3, "\(lectures)")
        XCTAssertFalse(lectures[0].contains("jour=gt."))
        XCTAssertTrue(lectures[1].hasSuffix("&jour=gt." + Banc.jour(999)), lectures[1])
        XCTAssertTrue(lectures[2].hasSuffix("&jour=gt." + Banc.jour(1999)), lectures[2])
    }

    /// Une page exactement pleine ne dit pas si c'est la dernière : il faut demander la suivante.
    func testUnePageExactementPleine() async throws {
        let b = try await Banc()
        await b.faux.poser("seances_musculation", (0..<2000).map { ["utilisateur": "u1", "id": .texte(String(format: "s-%05d", $0)), "donnees": ["id": .texte(String(format: "s-%05d", $0))], "maj": 5] })
        let serveur = try await b.compte.serveur()
        await b.faux.viderJournal()

        let lues = try await serveur.lireCollection("seances_musculation", apres: nil)

        XCTAssertEqual(lues.count, 2000)
        XCTAssertEqual(Set(lues.map(\.cle)).count, 2000)
        let n = await b.faux.journal.count
        XCTAssertEqual(n, 3)   // deux pages pleines, puis la page vide qui dit que c'est fini
    }

    /// La lecture d'après : « ce qui a changé depuis ce repère OU ces journées-là » (celles que l'appareil s'apprête
    /// à envoyer), elle aussi par pages.
    func testCeQuiAChangeOuCesJournees() async throws {
        let b = try await Banc()
        await b.faux.poser("journees", (0..<2345).map { Banc.journee($0) } + (2000..<2345).map { Banc.journee($0, de: "u2") })
        let serveur = try await b.compte.serveur()

        let recentes = try await serveur.lireJournees(apres: 1000 + 2300, jours: [])
        XCTAssertEqual(recentes.map(\.cle), (2301..<2345).map { Banc.jour($0) })

        let avecDeux = try await serveur.lireJournees(apres: 1000 + 2300, jours: [Banc.jour(7), Banc.jour(5)])
        XCTAssertEqual(avecDeux.map(\.cle), [Banc.jour(5), Banc.jour(7)] + (2301..<2345).map { Banc.jour($0) })

        await b.faux.viderJournal()
        let beaucoup = try await serveur.lireJournees(apres: 1000 + 499, jours: [Banc.jour(3)])
        XCTAssertEqual(beaucoup.map(\.cle), [Banc.jour(3)] + (500..<2345).map { Banc.jour($0) })
        let lectures = await b.faux.journal
        XCTAssertEqual(lectures.count, 2)
        XCTAssertTrue(lectures.allSatisfy { $0.contains("or=(maj.gt.1499,jour.in.(" + Banc.jour(3) + "))") }, "\(lectures)")

        let seances = try await serveur.lireCollection("seances_musculation", apres: 10)
        XCTAssertEqual(seances, [])
    }

    func testLeProfil() async throws {
        let b = try await Banc()
        let serveur = try await b.compte.serveur()
        let absent = try await serveur.lireProfil()
        XCTAssertNil(absent)

        try await serveur.ecrireProfil(["weight": 74.5, "prenom": "Zoé"], maj: 12)
        try await serveur.ecrireProfil(["weight": 75, "prenom": "Zoé"], maj: 13)

        let lu = try await serveur.lireProfil()
        XCTAssertEqual(lu?.donnees, ["weight": 75, "prenom": "Zoé"])
        XCTAssertEqual(lu?.maj, 13)
        let lignes = await b.faux.lignes("profil")
        XCTAssertEqual(lignes.count, 1)
    }

    /// Une ligne envoyée remplace celle de même clé du même compte, et seulement celle-là. Ce qui est écrit revient
    /// tel quel : accents, guillemets, nombres à virgule, champs que l'app ne connaît pas.
    func testLesEnvoisRemplacentLaLigneDeMemeCle() async throws {
        let b = try await Banc()
        await b.faux.poser("journees", [Banc.journee(1, de: "u2")])
        let serveur = try await b.compte.serveur()
        let donnees: JSONValeur = [
            "meals": ["lunch": [["name": "Pâtes « al dente » + \"sauce\" \\ 100 % 🍝", "kcal": 352.5, "p": 0.1, "grams": 1e21]]],
            "champ_inconnu": ["a": .nul, "b": [true, false], "c": -0.000001], "weight": 0
        ]

        try await serveur.ecrireJournees([Ligne(cle: Banc.jour(1), donnees: ["eauMl": 1], maj: 10), Ligne(cle: Banc.jour(2), donnees: ["eauMl": 2], maj: 10)])
        try await serveur.ecrireJournees([Ligne(cle: Banc.jour(1), donnees: donnees, maj: 11)])
        await b.faux.viderJournal()
        try await serveur.ecrireJournees([])
        let rien = await b.faux.journal
        XCTAssertEqual(rien, [], "rien à envoyer : aucune demande")

        let lues = try await serveur.lireJournees(apres: nil, jours: [])
        XCTAssertEqual(lues, [Ligne(cle: Banc.jour(1), donnees: donnees, maj: 11), Ligne(cle: Banc.jour(2), donnees: ["eauMl": 2], maj: 10)])
        let autre = await b.faux.lignes("journees").filter { $0["utilisateur"] == "u2" }
        XCTAssertEqual(autre, [Banc.journee(1, de: "u2")], "la journée d'un autre compte n'est pas touchée")

        try await serveur.ecrireCollection("programmes_musculation", [Ligne(cle: "p1", donnees: ["id": "p1", "nom": "Haut"], maj: 5)])
        try await serveur.ecrireCollection("programmes_musculation", [Ligne(cle: "p1", donnees: ["id": "p1", "nom": "Haut du corps"], maj: 6), Ligne(cle: "p2", donnees: ["id": "p2"], maj: 6)])
        let programmes = try await serveur.lireCollection("programmes_musculation", apres: nil)
        XCTAssertEqual(programmes, [Ligne(cle: "p1", donnees: ["id": "p1", "nom": "Haut du corps"], maj: 6), Ligne(cle: "p2", donnees: ["id": "p2"], maj: 6)])
    }

    /// Le jeton d'accès a expiré entre deux demandes (il vaut une heure) : la demande refusée repart avec un jeton
    /// neuf, sans que la synchronisation s'en aperçoive.
    func testUnJetonPerimeEstRenouveleEnRoute() async throws {
        let b = try await Banc()
        await b.faux.poser("programmes_musculation", [["utilisateur": "u1", "id": "p1", "donnees": ["id": "p1"], "maj": 5]])
        let serveur = try await b.compte.serveur()
        let ancien = try await b.compte.jeton()
        await b.faux.perimerLesJetons()
        await b.faux.viderJournal()

        let lues = try await serveur.lireCollection("programmes_musculation", apres: nil)

        XCTAssertEqual(lues.map(\.cle), ["p1"])
        let journal = await b.faux.journal
        XCTAssertEqual(journal.map { String($0.prefix(24)) }, ["GET /rest/v1/programmes_", "POST /auth/v1/token?gran", "GET /rest/v1/programmes_"], "\(journal)")
        let neuf = try await b.compte.jeton()
        XCTAssertNotEqual(neuf, ancien)
        XCTAssertEqual(b.garde.lire()?["acces"]?.texte, neuf, "le jeton neuf est gardé sur l'appareil")
        // Les demandes suivantes passent du premier coup.
        try await serveur.ecrireCollection("programmes_musculation", [Ligne(cle: "p2", donnees: ["id": "p2"], maj: 6)])
        let renouvellements = await b.faux.compter("grant_type=refresh_token")
        XCTAssertEqual(renouvellements, 1)
    }

    /// La session a été révoquée (mot de passe changé ailleurs, compte supprimé) : le serveur refuse de la
    /// renouveler. La session est fermée ; les demandes suivantes ne partent même plus.
    func testUneSessionRevoqueeEstFermee() async throws {
        let b = try await Banc()
        let serveur = try await b.compte.serveur()
        await b.faux.revoquer()

        let e = await Banc.erreur { try await serveur.lireProfil() }

        XCTAssertEqual(e, .refus(statut: 400, code: "refresh_token_not_found", message: "Invalid Refresh Token: Refresh Token Not Found"))
        let session = await b.compte.session
        XCTAssertNil(session)
        XCTAssertNil(b.garde.lire())
        await b.faux.viderJournal()
        let ensuite = await Banc.erreur { try await serveur.lireJournees(apres: nil, jours: []) }
        XCTAssertEqual(ensuite, Compte.sansSession)
        let journal = await b.faux.journal
        XCTAssertEqual(journal, [])
    }

    /// Hors ligne : l'erreur dit « réseau », rien n'est fermé ni perdu, et tout repart au retour du réseau.
    func testSansReseauRienNEstFerme() async throws {
        let b = try await Banc()
        let serveur = try await b.compte.serveur()
        let avant = await b.compte.session
        await b.faux.couper(true)

        let lecture = await Banc.erreur { try await serveur.lireProfil() }
        let envoi = await Banc.erreur { try await serveur.ecrireJournees([Ligne(cle: Banc.jour(1), donnees: [:], maj: 1)]) }

        XCTAssertEqual(lecture, .reseau("réseau coupé"))
        XCTAssertEqual(envoi, .reseau("réseau coupé"))
        let apres = await b.compte.session
        XCTAssertEqual(apres, avant)
        await b.faux.couper(false)
        try await serveur.ecrireJournees([Ligne(cle: Banc.jour(1), donnees: [:], maj: 1)])
        let lues = try await serveur.lireJournees(apres: nil, jours: [])
        XCTAssertEqual(lues.count, 1)
    }

    /// Le serveur est en panne (500), ou refuse tous les jetons : la demande échoue avec ce qu'il a dit, sans boucle
    /// de renouvellement, et la session reste.
    func testLesRefusDuServeurSontRendusTelsQuels() async throws {
        let b = try await Banc()
        let serveur = try await b.compte.serveur()
        await b.faux.tablesEnErreur(500, "XX000")
        await b.faux.viderJournal()

        let panne = await Banc.erreur { try await serveur.lireProfil() }

        XCTAssertEqual(panne, .refus(statut: 500, code: "XX000", message: "erreur du faux serveur"))
        var journal = await b.faux.journal
        XCTAssertEqual(journal.count, 1, "une erreur du serveur n'est pas un jeton périmé : pas de renouvellement")

        await b.faux.tablesEnErreur(nil)
        await b.faux.refuserTout(true)
        await b.faux.viderJournal()
        let refus = await Banc.erreur { try await serveur.lireProfil() }
        XCTAssertEqual(refus, .refus(statut: 401, code: "PGRST301", message: "JWT expired"))
        journal = await b.faux.journal
        XCTAssertEqual(journal.count, 3, "un seul renouvellement, une seule nouvelle tentative : \(journal)")
        let session = await b.compte.session
        XCTAssertNotNil(session)
    }

    /// Un intermédiaire qui ressert la même page pleine à chaque demande ne fait pas tourner la lecture en rond :
    /// elle s'arrête par une erreur, à la deuxième page.
    func testUnePageResservieNeFaitPasTournerEnRond() async throws {
        let page = JSONValeur.liste((0..<ServeurSupabase.page).map { ["jour": .texte(Banc.jour($0)), "donnees": [:], "maj": 1] })
        let transport = Enregistreur { _, _ in Reponse(statut: 200, corps: Data(page.json.utf8)) }
        let serveur = ServeurSupabase(base: Banc.base, cle: "cle-publique", utilisateur: "u1", transport: transport) { _ in "jeton" }

        let e = await Banc.erreur { try await serveur.lireJournees(apres: nil, jours: []) }

        XCTAssertEqual(e, .illisible("journees : la page suivante reprend la précédente"))
        let demandes = await transport.demandes.count
        XCTAssertEqual(demandes, 2)
    }

    /// Le faux serveur refuse un filtre qu'il ne connaît pas, comme le vrai : une demande mal écrite ne passe pas
    /// pour une lecture sans filtre.
    func testLeFauxServeurRefuseUnFiltreInconnu() async throws {
        let b = try await Banc()
        let jeton = try await b.compte.jeton()
        for filtre in [("jour", "gte.2026-01-01"), ("maj", "5"), ("or", "maj.gt.5,jour.in.(2026-01-01)"), ("or", "(maj.plusque.5)")] {
            let url = try Adresse.url(Banc.base, "/rest/v1/journees", [("select", "jour"), filtre])
            let r = try await b.faux.envoyer(Demande(methode: "GET", url: url, entetes: ["Authorization": "Bearer " + jeton]))
            XCTAssertEqual(r.statut, 400, "\(filtre)")
        }
    }

    /// Une réponse qui n'a pas la forme attendue n'est pas prise pour « aucune ligne ».
    func testUneReponseIllisibleNEstPasUneListeVide() async throws {
        let transport = Enregistreur { _, _ in Reponse(statut: 200, corps: Data("<html>portail de l'hôtel</html>".utf8)) }
        let serveur = ServeurSupabase(base: Banc.base, cle: "cle-publique", utilisateur: "u1", transport: transport) { _ in "jeton" }

        let profil = await Banc.erreur { try await serveur.lireProfil() }
        let journees = await Banc.erreur { try await serveur.lireJournees(apres: nil, jours: []) }

        XCTAssertEqual(profil, .illisible("profil"))
        XCTAssertEqual(journees, .illisible("journees"))
    }
}

// MARK: - Le compte

final class CompteTests: XCTestCase {

    func testLaConnexionRefuseeDitPourquoi() async throws {
        let b = try await Banc(connecte: false)
        await b.faux.ajouterCompte("attente@exemple.test", "un-mot-de-passe", id: "u3", confirme: false)

        let mauvais = await Banc.erreur { try await b.compte.connecter(email: Banc.email, motDePasse: "pas-le-bon") }
        let inconnu = await Banc.erreur { try await b.compte.connecter(email: "personne@exemple.test", motDePasse: "x") }
        let attente = await Banc.erreur { try await b.compte.connecter(email: "attente@exemple.test", motDePasse: "un-mot-de-passe") }
        await b.faux.couper(true)
        let horsLigne = await Banc.erreur { try await b.compte.connecter(email: Banc.email, motDePasse: Banc.motDePasse) }

        XCTAssertEqual(mauvais, .refus(statut: 400, code: "invalid_credentials", message: "Invalid login credentials"))
        XCTAssertEqual(inconnu, mauvais, "le serveur ne dit pas si l'adresse existe")
        XCTAssertEqual(attente, .refus(statut: 400, code: "email_not_confirmed", message: "Email not confirmed"))
        XCTAssertEqual(horsLigne, .reseau("réseau coupé"))
        let session = await b.compte.session
        XCTAssertNil(session)
        XCTAssertNil(b.garde.lire())
    }

    /// La session est gardée sur l'appareil : l'app relancée est connectée sans rien demander au serveur.
    func testLaSessionEstGardeeSurLAppareil() async throws {
        let b = try await Banc()
        let session = await b.compte.session
        XCTAssertEqual(session?.id, "u1")
        XCTAssertEqual(session?.email, Banc.email)
        XCTAssertEqual(Session(json: b.garde.lire()), session)
        let jeton = try await b.compte.jeton()
        await b.faux.viderJournal()

        let relance = b.relance()
        let retrouvee = await relance.session
        let memeJeton = try await relance.jeton()

        XCTAssertEqual(retrouvee, session)
        XCTAssertEqual(memeJeton, jeton)
        let journal = await b.faux.journal
        XCTAssertEqual(journal, [])
    }

    /// Un jeton qui va expirer est renouvelé avant de servir, pas après un refus.
    func testLeJetonEstRenouveleAvantDExpirer() async throws {
        let b = try await Banc()
        let premier = try await b.compte.jeton()
        await b.faux.viderJournal()

        await b.avancer(3000)
        let encoreBon = try await b.compte.jeton()
        var journal = await b.faux.journal
        XCTAssertEqual(encoreBon, premier)
        XCTAssertEqual(journal, [])

        await b.avancer(550)   // il lui reste 50 secondes
        let neuf = try await b.compte.jeton()
        journal = await b.faux.journal
        XCTAssertNotEqual(neuf, premier)
        XCTAssertEqual(journal, ["POST /auth/v1/token?grant_type=refresh_token"])
        let session = await b.compte.session
        let heure = b.horloge.maintenant
        XCTAssertEqual(session?.expireLe, heure + 3600)
        XCTAssertEqual(Session(json: b.garde.lire()), session)
    }

    /// Plusieurs demandes refusées au même moment ne demandent qu'un seul jeton neuf : le serveur ne reprend pas
    /// deux fois le même jeton de renouvellement.
    func testDesRenouvellementsSimultanesNEnFontQuUn() async throws {
        let b = try await Banc()
        let ancien = try await b.compte.jeton()
        await b.faux.perimerLesJetons()
        await b.faux.retenir("grant_type=refresh_token")
        await b.faux.viderJournal()

        let taches = (0..<8).map { _ in Task { try await b.compte.jeton(refuse: ancien) } }
        try await Banc.jusqua("la demande de renouvellement") { await b.faux.retenues == 1 }
        try await Task.sleep(nanoseconds: 20_000_000)   // le temps que les sept autres arrivent
        let retenues = await b.faux.retenues
        XCTAssertEqual(retenues, 1)
        await b.faux.relacher()
        var jetons: [String] = []
        for t in taches { jetons.append(try await t.value) }

        XCTAssertEqual(Set(jetons).count, 1)
        XCTAssertNotEqual(jetons[0], ancien)
        // Une demande partie avec l'ancien jeton et refusée après coup reçoit le jeton déjà obtenu.
        let tardif = try await b.compte.jeton(refuse: ancien)
        XCTAssertEqual(tardif, jetons[0])
        let renouvellements = await b.faux.compter("grant_type=refresh_token")
        XCTAssertEqual(renouvellements, 1)
    }

    /// Ouvrir l'app dans le métro avec un jeton expiré ne renvoie pas à la fenêtre de connexion : la session reste,
    /// le jeton sera renouvelé quand le serveur répondra.
    func testUneSessionExpireeHorsLigneResteUneSession() async throws {
        let b = try await Banc()
        let session = await b.compte.session
        await b.avancer(2 * 86_400)
        await b.faux.couper(true)

        let relance = b.relance()
        let e = await Banc.erreur { try await relance.jeton() }
        let encore = await Banc.erreur { try await relance.renouveler() }

        XCTAssertEqual(e, .reseau("réseau coupé"))
        XCTAssertEqual(encore, .reseau("réseau coupé"))
        var gardee = await relance.session
        XCTAssertEqual(gardee, session)
        XCTAssertEqual(Session(json: b.garde.lire()), session)

        await b.faux.couper(false)
        let neuf = try await relance.jeton()
        gardee = await relance.session
        XCTAssertNotEqual(neuf, session?.acces)
        XCTAssertEqual(gardee?.acces, neuf)
        XCTAssertEqual(gardee?.id, "u1")
    }

    /// Un serveur débordé (trop de demandes, délai dépassé, panne) n'a pas dit non : la session reste.
    func testUnServeurDebordeNeFermePasLaSession() async throws {
        let b = try await Banc()
        let session = await b.compte.session
        for (statut, code) in [(429, "over_request_rate_limit"), (408, "request_timeout"), (500, "unexpected_failure"), (503, "")] {
            await b.faux.refuserLeRenouvellement(statut, code)
            let e = await Banc.erreur { try await b.compte.renouveler() }
            XCTAssertEqual(e, .refus(statut: statut, code: code, message: "refus du faux serveur"))
            let gardee = await b.compte.session
            XCTAssertEqual(gardee, session, "statut \(statut)")
            XCTAssertEqual(Session(json: b.garde.lire()), session, "statut \(statut)")
        }
        await b.faux.refuserLeRenouvellement(nil)
        let neuve = try await b.compte.renouveler()
        XCTAssertNotEqual(neuve.acces, session?.acces)

        // Un vrai refus, lui, ferme la session.
        await b.faux.refuserLeRenouvellement(403, "user_banned")
        let refus = await Banc.erreur { try await b.compte.renouveler() }
        XCTAssertEqual(refus, .refus(statut: 403, code: "user_banned", message: "refus du faux serveur"))
        let fermee = await b.compte.session
        XCTAssertNil(fermee)
        XCTAssertNil(b.garde.lire())
    }

    /// Se déconnecter oublie la session sur cet appareil tout de suite, réseau ou pas, et ne déconnecte pas les
    /// autres appareils du compte.
    func testLaDeconnexion() async throws {
        let b = try await Banc()
        let tablette = Compte(base: Banc.base, cle: "cle-publique", transport: b.faux, maintenant: { 1_796_724_000 })
        try await tablette.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let serveur = try await b.compte.serveur()
        let jeton = try await b.compte.jeton()
        await b.faux.viderJournal()

        await b.compte.deconnecter()

        var session = await b.compte.session
        XCTAssertNil(session)
        XCTAssertNil(b.garde.lire())
        var journal = await b.faux.journal
        XCTAssertEqual(journal, ["POST /auth/v1/logout?scope=local"])
        let e = await Banc.erreur { try await serveur.lireProfil() }
        XCTAssertEqual(e, Compte.sansSession)
        // Le jeton de cet appareil ne vaut plus rien ; la tablette, elle, est toujours connectée.
        let ancien = ServeurSupabase(base: Banc.base, cle: "cle-publique", utilisateur: "u1", transport: b.faux) { _ in jeton }
        let refus = await Banc.erreur { try await ancien.lireProfil() }
        XCTAssertEqual(refus, .refus(statut: 401, code: "PGRST301", message: "JWT expired"))
        let surTablette = try await tablette.serveur().lireProfil()
        XCTAssertNil(surTablette)

        // Un serveur lent à répondre ne retient pas la personne : la session est oubliée avant sa réponse.
        try await b.compte.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await b.faux.retenir("/auth/v1/logout")
        let enCours = Task { await b.compte.deconnecter() }
        try await Banc.jusqua("la demande de déconnexion") { await b.faux.retenues == 1 }
        session = await b.compte.session
        XCTAssertNil(session, "la session est oubliée sans attendre le serveur")
        XCTAssertNil(b.garde.lire())
        await b.faux.relacher()
        await enCours.value

        // Hors ligne : la session est oubliée quand même. Sans session : rien à faire, rien n'est demandé.
        try await b.compte.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        await b.faux.couper(true)
        await b.compte.deconnecter()
        session = await b.compte.session
        XCTAssertNil(session)
        XCTAssertNil(b.garde.lire())
        await b.faux.couper(false)
        await b.faux.viderJournal()
        await b.compte.deconnecter()
        journal = await b.faux.journal
        XCTAssertEqual(journal, [])
    }

    /// La réponse d'un renouvellement arrive après la déconnexion : elle ne doit pas reconnecter le compte.
    func testUnRenouvellementTardifNeReconnectePas() async throws {
        let b = try await Banc()
        await b.faux.retenir("grant_type=refresh_token")
        let renouvellement = Task { try await b.compte.renouveler() }
        try await Banc.jusqua("la demande de renouvellement") { await b.faux.retenues == 1 }

        await b.compte.deconnecter()
        await b.faux.relacher()
        let e = await Banc.erreur { try await renouvellement.value }

        XCTAssertEqual(e, Compte.sansSession)
        let session = await b.compte.session
        XCTAssertNil(session)
        XCTAssertNil(b.garde.lire())
    }

    /// Même chose si la personne s'est connectée à un autre compte entre-temps : la réponse tardive ne remet pas
    /// l'ancien compte à la place du nouveau.
    func testUnRenouvellementTardifNeRemetPasLAncienCompte() async throws {
        let b = try await Banc()
        await b.faux.retenir("grant_type=refresh_token")
        let renouvellement = Task { try await b.compte.renouveler() }
        try await Banc.jusqua("la demande de renouvellement") { await b.faux.retenues == 1 }

        try await b.compte.connecter(email: "autre@exemple.test", motDePasse: "autre-mot-de-passe")
        await b.faux.relacher()
        let e = await Banc.erreur { try await renouvellement.value }

        XCTAssertEqual(e, Compte.sansSession)
        let session = await b.compte.session
        XCTAssertEqual(session?.id, "u2")
        XCTAssertEqual(Session(json: b.garde.lire())?.id, "u2")
        let jeton = try await b.compte.jeton()
        XCTAssertEqual(jeton, session?.acces)
    }

    /// Une réponse « 200 » qui n'est pas une session (portail d'un réseau public…) n'en devient pas une.
    func testUneReponseQuiNEstPasUneSession() async throws {
        for corps in ["<html>portail</html>", "{}", "{\"access_token\":\"a\",\"refresh_token\":\"\",\"user\":{\"id\":\"u1\"}}", "{\"access_token\":\"a\",\"refresh_token\":\"r\",\"user\":{}}"] {
            let transport = Enregistreur { _, _ in Reponse(statut: 200, corps: Data(corps.utf8)) }
            let garde = GardeEnMemoire()
            let compte = Compte(base: Banc.base, cle: "cle-publique", transport: transport, garde: garde)
            let e = await Banc.erreur { try await compte.connecter(email: "a@b.c", motDePasse: "x") }
            XCTAssertEqual(e, .illisible("session"), corps)
            let session = await compte.session
            XCTAssertNil(session, corps)
            XCTAssertNil(garde.lire(), corps)
        }
    }

    func testLaSessionRendueParLeServeur() throws {
        let utilisateur: JSONValeur = ["id": "u1", "email": "moi@exemple.test", "user_metadata": ["consentement": ["conditions": 1]]]
        // `expires_at` quand le serveur le donne, sinon l'heure de l'appareil plus `expires_in`, sinon une heure.
        let datee = try XCTUnwrap(Session(reponse: ["access_token": "a", "refresh_token": "r", "expires_in": 3600, "expires_at": 5000, "user": utilisateur], maintenant: 100))
        XCTAssertEqual(datee.expireLe, 5000)
        let duree = try XCTUnwrap(Session(reponse: ["access_token": "a", "refresh_token": "r", "expires_in": 600, "user": utilisateur], maintenant: 100))
        XCTAssertEqual(duree.expireLe, 700)
        let nue = try XCTUnwrap(Session(reponse: ["access_token": "a", "refresh_token": "r", "user": utilisateur], maintenant: 100))
        XCTAssertEqual(nue.expireLe, 3700)
        XCTAssertEqual(datee.utilisateur["user_metadata"]?["consentement"]?["conditions"], 1, "ce que le serveur dit du compte est gardé tel quel")
        XCTAssertEqual(Session(json: datee.json), datee)
        // Ce qui est gardé sur l'appareil et ne ressemble pas à une session n'en est pas une.
        XCTAssertNil(Session(json: nil))
        XCTAssertNil(Session(json: "session"))
        XCTAssertNil(Session(json: ["acces": "a", "renouvellement": "", "utilisateur": utilisateur]))
        XCTAssertNil(Session(json: ["acces": "a", "renouvellement": "r", "utilisateur": [:]]))
    }

    /// Les trois façons dont le serveur dit non : ses comptes (ancienne et nouvelle forme) et ses tables.
    func testLesRefusDuServeurSontLus() {
        func refus(_ statut: Int, _ corps: String) -> ErreurServeur { ErreurServeur.deReponse(Reponse(statut: statut, corps: Data(corps.utf8))) }
        XCTAssertEqual(refus(400, #"{"code":400,"error_code":"invalid_credentials","msg":"Invalid login credentials"}"#), .refus(statut: 400, code: "invalid_credentials", message: "Invalid login credentials"))
        XCTAssertEqual(refus(400, #"{"code":"invalid_credentials","message":"Invalid login credentials"}"#), .refus(statut: 400, code: "invalid_credentials", message: "Invalid login credentials"))
        XCTAssertEqual(refus(400, #"{"error":"invalid_grant","error_description":"Invalid Refresh Token"}"#), .refus(statut: 400, code: "invalid_grant", message: "Invalid Refresh Token"))
        XCTAssertEqual(refus(401, #"{"code":"PGRST301","details":null,"hint":null,"message":"JWT expired"}"#), .refus(statut: 401, code: "PGRST301", message: "JWT expired"))
        XCTAssertEqual(refus(502, "<html>Bad Gateway</html>"), .refus(statut: 502, code: "", message: ""))
        XCTAssertEqual(refus(500, ""), .refus(statut: 500, code: "", message: ""))
    }

    /// Dans une adresse, aucune valeur ne garde de caractère à double sens : le serveur relit exactement ce qui a
    /// été écrit, « + » compris (qui deviendrait une espace).
    func testLesAdresses() throws {
        let url = try Adresse.url(URL(string: "https://serveur.test/")!, "/rest/v1/journees", [
            ("select", "jour,donnees,maj"), ("or", "(maj.gt.1499,jour.in.(2026-12-07,2026-12-08))"), ("columns", "\"utilisateur\",\"jour\""), ("q", "a+b c&d=é/?#%")
        ])
        XCTAssertEqual(url.absoluteString, "https://serveur.test/rest/v1/journees?select=jour%2Cdonnees%2Cmaj&or=%28maj.gt.1499%2Cjour.in.%282026-12-07%2C2026-12-08%29%29"
            + "&columns=%22utilisateur%22%2C%22jour%22&q=a%2Bb%20c%26d%3D%C3%A9%2F%3F%23%25")
        let relus = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map { [$0.name, $0.value ?? ""] }
        XCTAssertEqual(relus, [["select", "jour,donnees,maj"], ["or", "(maj.gt.1499,jour.in.(2026-12-07,2026-12-08))"], ["columns", "\"utilisateur\",\"jour\""], ["q", "a+b c&d=é/?#%"]])
        XCTAssertEqual(try Adresse.url(URL(string: "https://serveur.test")!, "/auth/v1/logout").absoluteString, "https://serveur.test/auth/v1/logout")
    }
}

#if canImport(Security)
import Security

/// Le trousseau de l'appareil (seulement là où il existe : pas sous Linux).
final class TrousseauTests: XCTestCase {
    func testLaSessionVaEtVientDuTrousseau() throws {
        let trousseau = TrousseauSession(service: "app.askesis.tests-\(UUID().uuidString)")
        defer { trousseau.poser(nil) }
        let session = Session(acces: "a", renouvellement: "r", expireLe: 1_796_727_600, utilisateur: ["id": "u1", "email": "moi@exemple.test", "user_metadata": ["prenom": "Zoé"]])
        let statut = trousseau.poser(session.json)
        // Une machine de tests peut ne pas donner de trousseau à un programme sans signature : le test le dit, il ne
        // fait pas semblant de passer.
        if [errSecInteractionNotAllowed, errSecNotAvailable, errSecMissingEntitlement, errSecAuthFailed].contains(statut) {
            throw XCTSkip("pas de trousseau utilisable sur cette machine (statut \(statut))")
        }
        XCTAssertEqual(statut, errSecSuccess)
        XCTAssertEqual(Session(json: trousseau.lire()), session)
        // Remplacée sur place, puis oubliée.
        let neuve = Session(acces: "a2", renouvellement: "r2", expireLe: 1_796_731_200, utilisateur: session.utilisateur)
        XCTAssertEqual(trousseau.poser(neuve.json), errSecSuccess)
        XCTAssertEqual(Session(json: trousseau.lire()), neuve)
        XCTAssertEqual(trousseau.poser(nil), errSecSuccess)
        XCTAssertNil(trousseau.lire())
        XCTAssertEqual(trousseau.poser(nil), errSecSuccess, "oublier une session déjà oubliée n'est pas une erreur")
    }
}
#endif
