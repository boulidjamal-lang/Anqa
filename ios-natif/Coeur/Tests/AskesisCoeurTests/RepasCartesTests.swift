import XCTest
@testable import AskesisCoeur

/// Les cartes des repas, rejouées contre l'appli web (`generer-repas-cartes.js`) : nombre d'aliments, invitation d'un repas vide,
/// barre d'équilibre, macros du repas, teinte de chaque aliment, apport conseillé d'un repas vide.
final class RepasCartesTests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "repas-cartes", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private static func teinte(_ m: ModeleRepas.Macro) -> String {
        switch m {
        case .proteines: return "var(--protein)"
        case .glucides: return "var(--carbs)"
        case .lipides: return "var(--fat)"
        }
    }

    func testLesCartesDesRepasCommeLAppliWeb() throws {
        let v = try vecteurs()
        var repasNotes = 0, aliments = 0
        for (i, c) in (v["cas"]?.liste ?? []).enumerated() {
            for repas in Repas.ordre {
                let ou = "journée \(i), \(repas)"
                let liste = c["meals"]?[repas]?.liste ?? []
                let section = ModeleRepas.Section(id: repas, titre: Repas.libelles[repas] ?? repas, kcal: 0, photo: nil,
                                                  aliments: liste.enumerated().map { ModeleRepas.aliment($0.element, repas: repas, rang: $0.offset) })
                let attendu = try XCTUnwrap(c["repas"]?[repas], ou)
                if attendu["vide"] == true {
                    XCTAssertTrue(section.aliments.isEmpty, ou)
                    XCTAssertEqual(section.invitation, attendu["titre"]?.texte, ou)
                    continue
                }
                repasNotes += 1
                XCTAssertEqual(section.nombre, attendu["nombre"]?.texte, ou)
                XCTAssertEqual(section.legende, (attendu["macros"]?.liste ?? []).compactMap(\.texte), ou)
                let e = section.equilibre, parts = (attendu["equilibre"]?.liste ?? []).map { $0.nombre ?? -1 }
                XCTAssertEqual(parts.count, 3, ou)
                for (calcule, web) in zip([e.proteines, e.glucides, e.lipides], parts) { XCTAssertEqual(calcule, web, accuracy: 1e-5, ou + " : l'équilibre") }
                XCTAssertEqual(section.aliments.map { Self.teinte($0.dominante) }, (attendu["teintes"]?.liste ?? []).compactMap(\.texte), ou + " : les teintes")
                aliments += section.aliments.count
            }
        }
        XCTAssertGreaterThan(repasNotes, 400)
        XCTAssertGreaterThan(aliments, 1000)
    }

    func testLApportConseilleDUnRepasVide() throws {
        let v = try vecteurs()
        for c in v["conseils"]?.liste ?? [] {
            let cible = try XCTUnwrap(c["cible"]?.nombre)
            XCTAssertEqual(Repas.ordre.map { ModeleRepas.conseil(cible: cible, repas: $0) }, (c["parts"]?.liste ?? []).compactMap(\.texte), "objectif \(cible)")
        }
    }
}
