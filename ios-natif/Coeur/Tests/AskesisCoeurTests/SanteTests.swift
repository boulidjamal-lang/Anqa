import XCTest
@testable import AskesisCoeur

/// Apple Santé du cœur Swift rend ce que rend celui de l'appli web (Tests/generer-sante.js) : mêmes pas, mêmes pesées,
/// même masse grasse dans les mêmes jours, même nombre de journées complétées.
final class SanteTests: XCTestCase {
    /// Un compte avec ces journées et ce profil, sans rien d'autre.
    private static func coffre(_ journees: [String: JSONValeur], _ profil: [String: JSONValeur]) -> Coffre {
        var c = Coffre()
        c.journees = journees
        c.profil = profil
        return c
    }

    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "sante", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    /// Les valeurs d'une réponse de Santé telles que JavaScript les lit (`Number(valeur)`), rangées par jour.
    private func echantillons(_ l: JSONValeur?) -> [Sante.Echantillon] {
        (l?.liste ?? []).map { Sante.Echantillon(jour: String(($0["startDate"]?.texte ?? "").prefix(10)), valeur: $0["value"]?.nombreJS ?? .nan) }
    }

    @MainActor
    func testLesMondesDeSante() async throws {
        let v = try vecteurs()
        var completees = 0, mesuresPosees = 0
        for (k, m) in (v["mondes"]?.liste ?? []).enumerated() {
            // Le compte avant : ses journées (pas et poids tels qu'ils étaient), ses mesures.
            var journees: [String: JSONValeur] = [:]
            for (jour, j) in m["avant"]?["jours"]?.objet ?? [:] {
                var o: [String: JSONValeur] = [:]
                if let s = j["steps"], !s.estNul { o["steps"] = s }
                if let w = j["weight"], !w.estNul { o["weight"] = w }
                journees[jour] = .objet(o)
            }
            var profil: [String: JSONValeur] = [:]
            if let mesures = m["avant"]?["mesures"], !mesures.estNul { profil["mesures"] = mesures }
            let depot = Depot(coffre: Self.coffre(journees, profil))
            let ou = "monde \(k + 1)"

            let n = depot.importerSante(pas: echantillons(m["pas"]), poids: echantillons(m["poids"]), gras: echantillons(m["gras"]))
            XCTAssertEqual(n, Int(m["n"]?.nombre ?? -1), ou)
            completees += n

            for (jour, attendu) in m["apres"]?["jours"]?.objet ?? [:] {
                let j = depot.coffre.journees[jour]
                XCTAssertEqual(j?["steps"] ?? .nul, attendu["steps"] ?? .nul, "\(ou), pas du \(jour)")
                XCTAssertEqual(j?["weight"] ?? .nul, attendu["weight"] ?? .nul, "\(ou), poids du \(jour)")
            }
            let apres = m["apres"]?["mesures"] ?? .nul
            let mesures = depot.coffre.profil["mesures"] ?? .nul
            if apres == .nul { XCTAssertTrue(mesures == .nul || mesures == [:], ou) } else { XCTAssertEqual(mesures.canonique, apres.canonique, "\(ou), mesures") }
            mesuresPosees += (m["pas"]?.liste?.count ?? 0) > 0 ? 1 : 0
        }
        print("Santé : \(v["mondes"]?.liste?.count ?? 0) mondes, \(completees) journées complétées")
        XCTAssertGreaterThan(completees, 1500)
    }

    @MainActor
    func testSansRienARecevoirRienNeChange() async {
        let depot = Depot(coffre: Self.coffre([:], [:]))
        XCTAssertEqual(depot.importerSante(pas: [], poids: [], gras: []), 0)
        XCTAssertTrue(depot.coffre.journees.isEmpty)
        XCTAssertNil(depot.coffre.profil["maj"], "le profil n'est pas retouché")
    }

    @MainActor
    func testLesPasLaPlusGrandeValeurLaPesee() async {
        let depot = Depot(coffre: Self.coffre(["2026-12-08": ["steps": 5000, "weight": 82], "2026-12-07": ["steps": 9000]], [:]))
        let n = depot.importerSante(
            pas: [.init(jour: "2026-12-08", valeur: 12000.4), .init(jour: "2026-12-07", valeur: 3000)],
            poids: [.init(jour: "2026-12-08", valeur: 80.43), .init(jour: "2026-12-07", valeur: 81.04)],
            gras: [.init(jour: "2026-12-08", valeur: 0.183), .init(jour: "2026-12-07", valeur: 0.19)])
        XCTAssertEqual(n, 2)
        XCTAssertEqual(depot.coffre.journees["2026-12-08"]?["steps"], 12000)
        XCTAssertEqual(depot.coffre.journees["2026-12-08"]?["weight"], 82, "une pesée déjà notée n'est jamais écrasée")
        XCTAssertEqual(depot.coffre.journees["2026-12-07"]?["steps"], 9000, "une saisie plus haute reste")
        XCTAssertEqual(depot.coffre.journees["2026-12-07"]?["weight"], 81)
        XCTAssertEqual(depot.coffre.profil["mesures"]?["2026-12-07"]?["poids"], 81)
        XCTAssertEqual(depot.coffre.profil["mesures"]?["2026-12-08"]?["grassePct"], 18.3)
        XCTAssertNil(depot.coffre.profil["mesures"]?["2026-12-08"]?["poids"], "le poids du jour déjà pesé n'entre pas dans les mesures")
    }
}

/// Un Santé factice : ce qu'il répond, et ce qu'on lui a demandé.
actor SanteFactice: SourceSante {
    var present = true
    var accesDemandes = 0
    var demandes: [String] = []
    var pasRepondus: [Sante.Echantillon] = []
    var poidsRepondus: [Sante.Echantillon] = []
    var grasRepondus: [Sante.Echantillon] = []

    func regler(present: Bool = true, pas: [Sante.Echantillon] = [], poids: [Sante.Echantillon] = [], gras: [Sante.Echantillon] = []) {
        self.present = present
        pasRepondus = pas
        poidsRepondus = poids
        grasRepondus = gras
    }
    func disponible() async -> Bool { present }
    func demanderAcces() async { accesDemandes += 1 }
    func pas(depuis jour: String) async -> [Sante.Echantillon] { demandes.append("pas \(jour)"); return pasRepondus }
    func pesees(depuis jour: String, limite: Int) async -> [Sante.Echantillon] { demandes.append("poids \(jour) \(limite)"); return poidsRepondus }
    func masseGrasse(depuis jour: String, limite: Int) async -> [Sante.Echantillon] { demandes.append("gras \(jour) \(limite)"); return grasRepondus }
}

final class SanteAppTests: XCTestCase {
    private var racine: URL!

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-sante-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func app(_ faux: FauxSupabase, _ garde: GardeEnMemoire, _ source: SanteFactice, _ heure: @escaping @Sendable () -> Double = { 1_796_724_000 }) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: garde, maintenant: heure)
        a.aujourdHui = { "2026-12-08" }
        a.sourceSante = source
        return a
    }

    @MainActor
    func testRelierSanteLireEtDeconnecter() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        let garde = GardeEnMemoire(), source = SanteFactice()
        let a = app(faux, garde, source)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertFalse(a.santeConnectee)
        let sans = await a.lireSante()
        XCTAssertEqual(sans, 0, "rien n'est lu tant que le téléphone n'est pas relié")
        let rien = await source.demandes
        XCTAssertEqual(rien, [])

        // Santé n'est pas là (iPad, simulateur…).
        await source.regler(present: false)
        let absent = await a.activerSante()
        XCTAssertEqual(absent, "Apple Santé n'est pas disponible sur cet appareil.")
        XCTAssertFalse(a.santeConnectee)

        // Relié : l'accès est demandé, tout est lu tout de suite, aux fenêtres de l'appli web.
        await source.regler(pas: [.init(jour: "2026-12-08", valeur: 12000.4), .init(jour: "2026-12-07", valeur: 8000)],
                            poids: [.init(jour: "2026-12-08", valeur: 80.43)], gras: [.init(jour: "2026-12-08", valeur: 0.183)])
        let message = await a.activerSante()
        XCTAssertEqual(message, "Apple Santé est connecté : 2 journées complétées.")
        XCTAssertTrue(a.santeConnectee)
        let acces = await source.accesDemandes
        XCTAssertEqual(acces, 1)
        let demandes = await source.demandes
        XCTAssertEqual(demandes, ["pas 2026-12-02", "poids 2026-09-09 500", "gras 2026-09-09 500"])
        XCTAssertEqual(a.depot?.coffre.journees["2026-12-08"]?["steps"], 12000)
        XCTAssertEqual(a.depot?.coffre.journees["2026-12-08"]?["weight"], 80.4)
        XCTAssertEqual(a.depot?.coffre.profil["mesures"]?["2026-12-08"]?["grassePct"], 18.3)

        // Une minute au plus entre deux lectures, sauf demande expresse.
        let trop = await a.lireSante()
        XCTAssertEqual(trop, 0)
        let encore = await source.demandes.count
        XCTAssertEqual(encore, 3)

        // Ce qui est lu part au serveur avec le reste.
        await a.synchroniser(.manuel)
        let ligne = await faux.lignes("journees").first { $0["jour"] == "2026-12-08" }
        XCTAssertEqual(ligne?["donnees"]?["steps"], 12000)

        // Le réglage est celui du téléphone : il survit à la fermeture de l'app, pas à « Déconnecter ».
        let b = app(faux, garde, source)
        XCTAssertTrue(b.santeConnectee)
        b.desactiverSante()
        XCTAssertFalse(b.santeConnectee)
        let c = app(faux, garde, source)
        XCTAssertFalse(c.santeConnectee)
    }

    @MainActor
    func testSanteSansRienARapporter() async throws {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        let source = SanteFactice()
        let a = app(faux, GardeEnMemoire(), source)
        await a.demarrer()
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        let message = await a.activerSante()
        XCTAssertEqual(message, "Apple Santé est connecté. Si rien n'arrive, vérifie l'accès dans Santé › Partage › Apps › Askēsis.")
    }
}
