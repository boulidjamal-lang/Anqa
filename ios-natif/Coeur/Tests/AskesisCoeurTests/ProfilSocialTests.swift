import XCTest
@testable import AskesisCoeur

/// La bio et la photo du profil suivent les règles de l'appli web (Tests/generer-bio.js).
final class ProfilSocialTests: XCTestCase {
    func testLesTextesRefusesEtLesPhotosValidesSontCeuxDeLAppliWeb() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "bio", withExtension: "json", subdirectory: "Vecteurs"))
        let v = try JSONValeur(donnees: Data(contentsOf: url))
        var refuses = 0
        for p in v["textes"]?.liste ?? [] {
            let l = p.liste ?? [], texte = l[0].texte ?? "", attendu = l[1] == .bool(true)
            XCTAssertEqual(Pseudo.texteInterdit(texte), attendu, "texte « \(texte) »")
            if attendu { refuses += 1 }
        }
        var valides = 0
        for p in v["photos"]?.liste ?? [] {
            let l = p.liste ?? [], photo = l[0].texte ?? "", attendu = l[1] == .bool(true)
            XCTAssertEqual(Gymbro.avatarValide(.texte(photo)) != nil, attendu, "photo « \(photo.prefix(40)) »")
            if attendu { valides += 1 }
        }
        print("Profil : \(refuses) textes refusés, \(valides) photos valides")
        XCTAssertGreaterThan(refuses, 60)
        XCTAssertGreaterThan(valides, 10)
    }
}
