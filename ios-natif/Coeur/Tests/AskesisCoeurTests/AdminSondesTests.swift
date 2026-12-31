import XCTest
@testable import AskesisCoeur

/// « Serveur et SQL » : les sondes lisent une ligne, toutes colonnes. En demandant la colonne `id`, elles prenaient pour
/// absentes les tables qui n'en ont pas (pseudos, abonnements, aliments_base, withings_jetons).
final class AdminSondesTests: XCTestCase {
    @MainActor
    func testLesSondesNeDemandentPasDeColonneId() async throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-sondes-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit"]])
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        await a.demarrer()
        let erreur = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(erreur)
        let s = try await a.serveurAdmin()
        for table in ["pseudos", "abonnements", "aliments_base"] {
            let etat = await s.sonderTable(table)
            XCTAssertEqual(etat, "ok", table)
            let lues = await faux.compter("GET /rest/v1/\(table)?select=*&limit=1")
            XCTAssertEqual(lues, 1, table)
        }
        // La table des jetons Withings est là et reste fermée à l'appli : « ok ».
        let jetons = await s.sonderJetonsWithings()
        XCTAssertEqual(jetons, "ok")
        let lues = await faux.compter("GET /rest/v1/withings_jetons?select=*&limit=1")
        XCTAssertEqual(lues, 1)
    }
}
