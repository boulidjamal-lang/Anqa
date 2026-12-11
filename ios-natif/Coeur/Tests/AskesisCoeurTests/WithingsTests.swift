import XCTest
@testable import AskesisCoeur

/// La balance Withings du cœur Swift range les pesées comme l'appli web (Tests/generer-withings.js).
final class WithingsTests: XCTestCase {
    @MainActor
    func testLesPeseesSontRangeesCommeSurLeSite() async throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "withings", withExtension: "json", subdirectory: "Vecteurs"))
        let v = try JSONValeur(donnees: Data(contentsOf: url))
        var completees = 0
        for (k, m) in (v["mondes"]?.liste ?? []).enumerated() {
            var journees: [String: JSONValeur] = [:]
            for (jour, j) in m["avant"]?["jours"]?.objet ?? [:] {
                if let w = j["weight"], !w.estNul { journees[jour] = ["weight": w] }
            }
            var profil: [String: JSONValeur] = [:]
            if let mesures = m["avant"]?["mesures"], !mesures.estNul { profil["mesures"] = mesures }
            var coffre = Coffre()
            coffre.journees = journees
            coffre.profil = profil
            let depot = Depot(coffre: coffre)
            let ou = "monde \(k + 1)"
            let n = depot.importerWithings(groupes: m["groupes"]?.liste ?? [], fuseau: TimeZone(identifier: "UTC")!)
            XCTAssertEqual(n, Int(m["n"]?.nombre ?? -1), ou)
            completees += n
            for (jour, attendu) in m["apres"]?["jours"]?.objet ?? [:] {
                XCTAssertEqual(depot.coffre.journees[jour]?["weight"] ?? .nul, attendu["weight"] ?? .nul, "\(ou), poids du \(jour)")
            }
            let apres = m["apres"]?["mesures"] ?? .nul
            let mesures = depot.coffre.profil["mesures"] ?? .nul
            // Le site pose un objet vide là où il n'y avait pas de mesures : sans mesure, « rien » et « vide » sont la même chose.
            if apres == .nul || apres == [:] { XCTAssertTrue(mesures == .nul || mesures == [:], ou) } else { XCTAssertEqual(mesures.canonique, apres.canonique, "\(ou), mesures") }
        }
        print("Withings : \(v["mondes"]?.liste?.count ?? 0) mondes, \(completees) journées complétées")
        XCTAssertGreaterThan(completees, 400)
    }

    func testLaValeurEstLaMesureAvecSonUnite() {
        XCTAssertEqual(Withings.valeur(["value": 80450, "unit": -3]), 80.45, accuracy: 1e-9)
        XCTAssertEqual(Withings.valeur(["value": 25, "unit": 0]), 25)
    }

    /// De l'état de la balance aux pesées rangées, par la fonction du serveur.
    @MainActor
    func testLaBalanceRelieeArriveSeule() async throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-withings-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.repondre("withings:etat", ["connecte": true, "autorise": true])
        await faux.repondre("withings:mesures", ["status": 0, "body": ["measuregrps": [["grpid": 1, "date": .nombre(1_796_724_000 - 3600), "measures": [["value": 75300, "unit": -3, "type": 1], ["value": 1850, "unit": -2, "type": 6]]]]]])
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        _ = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertFalse(a.withingsVisible, "tant que le serveur n'a rien dit")
        await a.rafraichirWithings()
        XCTAssertTrue(a.withingsConnecte)
        XCTAssertTrue(a.withingsVisible)
        let jour = a.depot?.coffre.journees["2026-12-08"]
        XCTAssertEqual(jour?["weight"], 75.3)
        XCTAssertEqual(a.depot?.coffre.profil["mesures"]?["2026-12-08"]?["grassePct"], 18.5)
        // Une seconde lecture tout de suite : rien de neuf (au plus toutes les 30 minutes).
        let n = await a.lireWithings()
        XCTAssertEqual(n, 0)
        // Importer maintenant : tout est déjà à jour.
        let dit = await a.importerMaintenantWithings()
        XCTAssertEqual(dit, "Tout est déjà à jour : aucune pesée nouvelle.")
    }
}
