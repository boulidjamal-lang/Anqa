import XCTest
@testable import AskesisCoeur

/// Les icônes d'aliments du cœur Swift sont celles de l'appli web (Tests/generer-icones.js).
final class IconesAlimentsTests: XCTestCase {
    func testLesIconesSontCellesDeLAppliWeb() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "icones", withExtension: "json", subdirectory: "Vecteurs"))
        let v = try JSONValeur(donnees: Data(contentsOf: url))
        XCTAssertEqual(v["regles"]?.nombre, Double(IconesAlimentsTable.regles.count), "la table Swift est celle de ce relevé")
        let cas = v["cas"]?.liste ?? []
        var rendues = Set<String>()
        for (k, c) in cas.enumerated() {
            let t = c.liste ?? [], nom = t[0].texte ?? "", cle = t[1].texte ?? "", icone = t[2].texte ?? ""
            XCTAssertEqual(IconesAliments.cle(nom), cle, "nom \(k + 1) « \(nom) » : clé")
            XCTAssertEqual(IconesAliments.auto(nom), icone, "nom \(k + 1) « \(nom) » : icône")
            rendues.insert(icone)
        }
        print("Icônes d'aliments : \(cas.count) noms, \(rendues.count) icônes différentes")
        XCTAssertGreaterThan(cas.count, 5000)
        XCTAssertGreaterThan(rendues.count, 60)
    }

    func testLIconeChoisieALaMainPasseAvantTout() {
        let profil: [String: JSONValeur] = ["iconesAliments": ["pain au chocolat": "🍫"]]
        XCTAssertEqual(IconesAliments.de("Pain  au CHOCOLAT", profil: profil), "🍫")
        XCTAssertEqual(IconesAliments.de("Pain au chocolat", profil: [:]), "🥐")
        XCTAssertEqual(IconesAliments.de("", profil: [:]), "🍽️")
        XCTAssertEqual(IconesAliments.choix.last, "🍽️")
        XCTAssertEqual(Set(IconesAliments.choix).count, IconesAliments.choix.count, "chaque icône une seule fois")
    }

    @MainActor
    func testChoisirUneIcone() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-icones-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let depot = try XCTUnwrap(a.depot)
        depot.choisirIconeAliment("Skyr nature", "🍓")
        XCTAssertEqual(IconesAliments.de("skyr  nature", profil: depot.coffre.profil), "🍓")
        XCTAssertEqual(depot.coffre.profil["iconesAliments"]?["skyr nature"], .texte("🍓"))
        // Choisir l'icône automatique efface le choix, et la dernière efface la liste.
        depot.choisirIconeAliment("Skyr nature", IconesAliments.auto("Skyr nature"))
        XCTAssertNil(depot.coffre.profil["iconesAliments"])
        depot.choisirIconeAliment("   ", "🍓")
        XCTAssertNil(depot.coffre.profil["iconesAliments"], "un nom vide n'a pas d'icône")
    }
}
