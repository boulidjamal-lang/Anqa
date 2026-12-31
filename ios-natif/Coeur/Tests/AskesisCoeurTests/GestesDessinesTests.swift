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

    /// La consigne dit la même poulie que le nom et le geste.
    func testLaConsigneDitLaBonnePoulie() throws {
        let exo = try XCTUnwrap(Bibliotheque().trouver("e306"))
        XCTAssertTrue(exo.nom.contains("poulie basse"))
        XCTAssertEqual(Bibliotheque.media(exo).consignes, Bibliotheque.consignesBase["e306"], "l'appli web garde son texte")
        Regles.natives = true
        defer { Regles.natives = false }
        let consignes = Bibliotheque.media(exo).consignes
        XCTAssertEqual(consignes.count, Bibliotheque.consignesBase["e306"]?.count)
        XCTAssertTrue(consignes[0].hasPrefix("Dos à la poulie basse"), consignes[0])
    }

    /// Un exercice en double prend le geste de l'autre ; les deux sont dans la bibliothèque, et l'on ne passe jamais par un troisième.
    func testLesExercicesEnDouble() {
        let bibliotheque = Bibliotheque()
        XCTAssertEqual(GestesDessines.memes.count, 35)
        for (double, garde) in GestesDessines.memes {
            XCTAssertNotNil(bibliotheque.trouver(double), double)
            XCTAssertNotNil(bibliotheque.trouver(garde), garde)
            XCTAssertNil(GestesDessines.memes[garde], garde)
            XCTAssertEqual(GestesDessines.exercice(double, nom: nil), garde)
        }
        XCTAssertEqual(GestesDessines.exercice("e265", nom: nil), "e265")
    }
}
