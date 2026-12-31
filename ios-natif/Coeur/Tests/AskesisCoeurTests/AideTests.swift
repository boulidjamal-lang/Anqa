import XCTest
@testable import AskesisCoeur

/// Moi : « Signaler un problème » arrive dans les erreurs de l'administration ; « Exporter mes données » rend tout le
/// compte en JSON.
final class AideTests: XCTestCase {
    @MainActor
    func testSignalerEtExporter() async throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-aide-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-17" }
        await a.demarrer()
        let echec = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(echec)

        let vide = await a.signalerProbleme("   ")
        XCTAssertEqual(vide, "Décris le problème en quelques mots.")
        let envoi = await a.signalerProbleme("Le bouton + ne répond pas", ecran: "repas")
        XCTAssertNil(envoi)
        let lignes = await faux.lignes("erreurs_appli")
        XCTAssertEqual(lignes.count, 1)
        XCTAssertEqual(lignes.first?["type"], "signalement")
        XCTAssertEqual(lignes.first?["message"], "Le bouton + ne répond pas")
        XCTAssertEqual(lignes.first?["ecran"], "repas")
        XCTAssertEqual(lignes.first?["utilisateur"], "u1")

        guard let donnees = a.exportDonnees(), let export = try? JSONValeur(donnees: donnees) else { return XCTFail("pas d'export") }
        XCTAssertEqual(export["application"], "Askēsis")
        XCTAssertEqual(export["profil"]?["height"], 180)
        XCTAssertNotNil(export["journees"]?.objet)
        XCTAssertEqual(a.nomExport, "askesis-2026-12-17.json")
    }
}
