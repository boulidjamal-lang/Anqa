import XCTest
@testable import AskesisCoeur

/// Les noms d'utilisateur : même forme, mêmes refus, mêmes phrases que l'appli web (Tests/generer-pseudos.js).
final class PseudosTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "pseudos", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesNomsSontJugesCommeLAppliWeb() throws {
        let releve = try releve()
        let noms = try XCTUnwrap(releve["noms"]?.liste)
        XCTAssertEqual(Pseudo.partiel.count, Int(releve["longueurs"]?["partiel"]?.nombre ?? 0))
        XCTAssertEqual(Pseudo.exact.count, Int(releve["longueurs"]?["exact"]?.nombre ?? 0))
        var refuses = 0, mauvaiseForme = 0, acceptes = 0
        for n in noms {
            let brut = n["brut"]?.texte ?? "", ou = "« \(brut) »"
            let normalise = Pseudo.normaliser(brut)
            XCTAssertEqual(normalise, n["normalise"]?.texte, ou)
            XCTAssertEqual(Pseudo.forme(brut), n["forme"]?.texte, ou)
            XCTAssertEqual(Pseudo.interdit(normalise), n["interdit"] == .bool(true), ou)
            XCTAssertEqual(Pseudo.erreurFormat(normalise), n["erreur"]?.texte, ou)
            if n["interdit"] == .bool(true) { refuses += 1 } else if n["erreur"]?.texte != "" { mauvaiseForme += 1 } else { acceptes += 1 }
        }
        XCTAssertGreaterThan(refuses, 300)
        XCTAssertGreaterThan(mauvaiseForme, 300)
        XCTAssertGreaterThan(acceptes, 300)
    }

    func testQuelquesNomsParLeurNom() {
        XCTAssertEqual(Pseudo.normaliser("  @@Jean.Dupont "), "jean.dupont")
        XCTAssertEqual(Pseudo.erreurFormat("jean.dupont"), "")
        XCTAssertEqual(Pseudo.erreurFormat(""), Pseudo.erreurVide)
        XCTAssertEqual(Pseudo.erreurFormat("ab"), Pseudo.erreurLongueur)
        XCTAssertEqual(Pseudo.erreurFormat("Jean"), Pseudo.erreurLongueur, "la forme se juge après la mise en minuscules, pas avant")
        XCTAssertEqual(Pseudo.erreurFormat("admin"), Pseudo.erreurInterdit, "un nom réservé")
        XCTAssertEqual(Pseudo.erreurFormat("c0nn4rd"), Pseudo.erreurInterdit, "un mot refusé, déguisé en chiffres")
        XCTAssertEqual(Pseudo.erreurFormat("constant"), "", "un mot refusé qui vit dans un mot innocent")
        XCTAssertEqual(Pseudo.erreurFormat("a_d_m_i_n"), Pseudo.erreurInterdit)
    }
}
