import XCTest
@testable import AskesisCoeur

/// Un code-barres tapé dans la recherche : la clé de contrôle (`codeBarreComplet` de l'appli web, résultats relevés dans
/// le navigateur), ce qui ressemble à un code, et ce qui se cherche tout de suite (`majRechercheAjout`).
final class CodeBarreTests: XCTestCase {
    func testLaCleDeControleEstCelleDuSite() {
        let releve: [(String, String?)] = [
            ("3017620422003", "3017620422003"), ("3033490004743", "3033490004743"), ("3017620422004", nil),
            ("96385074", "96385074"), ("96385075", nil), ("036000291452", "036000291452"), ("036000291453", nil),
            ("12345678901231", "12345678901231"), ("1234567890123", nil), ("00012345678905", "00012345678905"),
            (" 3017 6204 22003 ", "3017620422003"), ("301762042200", nil), ("abc3017620422003", "3017620422003"),
            ("40084107", "40084107"), ("4008410", nil), ("1234567", nil),
        ]
        for (texte, attendu) in releve { XCTAssertEqual(CodeBarre.complet(texte), attendu, texte) }
    }

    func testCeQuiRessembleAUnCode() {
        XCTAssertEqual(CodeBarre.ressemble("3017 6204 22003"), "3017620422003")
        XCTAssertEqual(CodeBarre.ressemble("12345678"), "12345678")
        XCTAssertNil(CodeBarre.ressemble("1234567"))
        XCTAssertNil(CodeBarre.ressemble("123456789012345"))
        XCTAssertNil(CodeBarre.ressemble("riz 12345678"))
    }

    func testCeQuiSeChercheToutDeSuite() {
        XCTAssertEqual(CodeBarre.aChercherToutDeSuite("3017620422003"), "3017620422003")
        XCTAssertEqual(CodeBarre.aChercherToutDeSuite(" 3017 6204 22003 "), "3017620422003")
        XCTAssertNil(CodeBarre.aChercherToutDeSuite("3017620422004"), "clé fausse : la ligne « Chercher le code-barres » seulement")
        XCTAssertNil(CodeBarre.aChercherToutDeSuite("abc3017620422003"), "des lettres : pas un code tapé")
    }
}
