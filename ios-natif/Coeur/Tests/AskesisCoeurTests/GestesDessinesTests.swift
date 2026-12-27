import XCTest
@testable import AskesisCoeur

final class GestesDessinesTests: XCTestCase {
    func testLeGesteSuitLeNomAffiche() {
        let unBras = "sw-rowing-assis-a-un-bras-avec-poulie-basse"
        XCTAssertNotNil(Bibliotheque().trouver(unBras), "l'exercice existe")
        // Tel que la bibliothèque le nomme, il se fait à deux mains : il garde le sien.
        XCTAssertEqual(GestesDessines.exercice("e27", nom: Bibliotheque().trouver("e27")?.nom), "e27")
        // Renommé par l'administration, il se montre à une main.
        let corrigee = Bibliotheque(corrections: [["id": "e27", "donnees": ["nom": "Tirage horizontal à une main"]]])
        XCTAssertEqual(corrigee.trouver("e27")?.nom, "Tirage horizontal à une main")
        XCTAssertEqual(GestesDessines.exercice("e27", nom: corrigee.trouver("e27")?.nom), unBras)
        XCTAssertEqual(GestesDessines.exercice("e27", nom: "Rowing assis à un bras"), unBras)
        XCTAssertEqual(GestesDessines.exercice("e27", nom: nil), "e27")
        // Les autres ne sont pas concernés, et leur nom n'est même pas cherché.
        XCTAssertEqual(GestesDessines.exercice("e4", nom: { XCTFail("nom cherché pour rien"); return "à une main" }()), "e4")
    }
}
