import XCTest
@testable import AskesisCoeur

/// Les comptes des captures de Progrès : chacun montre bien le cas dont il porte le nom.
final class DemonstrationProgresTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    private func net(_ t: String) -> String { t.replacingOccurrences(of: "\u{a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ") }

    private func page(_ nom: String) -> Reperes {
        let v = Demonstration.vie(nom)
        var coffre = Coffre()
        coffre.profil = v.profil
        coffre.journees = v.journees
        coffre.seances = v.seances
        let c = Calculs(coffre: coffre, aujourdHui: Demonstration.aujourdHui)
        return c.reperes(c.seriesProgres(), carnet: Carnet(coffre: coffre))
    }

    func testChaqueCompteMontreSonCas() {
        for (nom, cas) in Demonstration.casDeProgres { XCTAssertEqual(page(nom).haut.cas, cas, nom) }
        XCTAssertEqual(Set(Demonstration.casDeProgres.map(\.cas)).count + 3, Demonstration.casDeProgres.count, "un compte par cas du chemin")
    }

    /// Les deux repas impossibles des tests de gestes, proche et lointain : « Vérifier » mène à leur jour.
    func testLesRepasAVerifier() {
        XCTAssertEqual(page("enorme").conseil.action, .jour("2026-12-05"))
        XCTAssertEqual(page("lointain").conseil.action, .jour("2026-11-25"))
        XCTAssertEqual(net(page("lointain").conseil.sous), "25 000 kcal le 25 nov.")
    }

    /// Le compte passe par le serveur de démonstration, comme les vrais : la page qu'il ouvre dit la même chose.
    @MainActor func testLeCompteSOuvreDansLApp() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("progres-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier, progres: "vite")
        let m = ModeleProgres(application: a)
        XCTAssertEqual(m.reperes?.haut.cas, .route)
        XCTAssertEqual(m.reperes?.ligne(.poids).mot, "Trop vite")
        XCTAssertFalse(try XCTUnwrap(m.detailForce).palmares.isEmpty)
        XCTAssertGreaterThan(try XCTUnwrap(m.repas).aliments.count, 8)
        XCTAssertNotNil(m.regularite())
    }
}
