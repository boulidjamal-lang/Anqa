import XCTest
@testable import AskesisCoeur

/// La carte « Premiers pas » du cœur Swift est celle de l'appli web (Tests/generer-premiers-pas.js).
final class PremiersPasTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesPremiersPasSontCeuxDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("premiers-pas")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var affichees = 0, finies = 0
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""))"
            let etat = a["etat"] ?? .nul
            var profil = m["profil"]?.objet ?? [:]
            if etat["onboarding"]?.bool == true { profil["onboarding"] = "2026-11-01T09:00:00.000Z" } else { profil["onboarding"] = nil }
            if let pp = etat["premiersPas"], pp != .nul { profil["premiersPas"] = pp } else { profil["premiersPas"] = nil }
            let programmes = etat["sansProgramme"]?.bool == true ? [] : (m["programmes"]?.liste ?? [])
            let seances = etat["sansSeance"]?.bool == true ? [] : (m["seances"]?.liste ?? [])
            let c = Calculs(journees: m["journees"]?.objet ?? [:], profil: profil, programmes: programmes, seances: seances, aujourdHui: m["aujourdHui"]?.texte ?? "2026-12-08",
                            accesPro: m["accesPro"]?.bool ?? true, fuseau: TimeZone(identifier: m["fuseau"]?.texte ?? "UTC") ?? .gmt)
            let pp = c.premiersPas()
            XCTAssertEqual(pp != nil, a["affichee"]?.bool, "\(ou) : carte affichée")
            guard let pp else { continue }
            affichees += 1
            XCTAssertEqual(pp.titre, a["titre"]?.texte, "\(ou) : titre")
            XCTAssertEqual(pp.sousTitre, a["sousTitre"]?.texte, "\(ou) : sous-titre")
            XCTAssertEqual(pp.boutonMasquer, a["bouton"]?.texte, "\(ou) : bouton")
            let attendues = a["etapes"]?.liste ?? []
            XCTAssertEqual(pp.etapes.count, attendues.count, "\(ou) : nombre d'étapes")
            for (x, y) in zip(pp.etapes, attendues) {
                XCTAssertEqual(x.titre, y["titre"]?.texte, "\(ou) : titre d'étape")
                XCTAssertEqual(x.sous, y["sous"]?.texte, "\(ou) : sous-titre d'étape")
                XCTAssertEqual(x.fait, y["fait"]?.bool, "\(ou) : étape « \(x.titre) » faite")
            }
            if pp.reste == 0 { finies += 1 }
        }
        print("Premiers pas : \(cas.count) cas, \(affichees) cartes, \(finies) toutes faites")
        XCTAssertGreaterThan(affichees, 100)
        XCTAssertGreaterThan(finies, 10)
    }

    func testLeRepasQueProposeLHeure() {
        XCTAssertEqual(Calculs.repasDuMoment(heure: 7), "breakfast")
        XCTAssertEqual(Calculs.repasDuMoment(heure: 12), "lunch")
        XCTAssertEqual(Calculs.repasDuMoment(heure: 16), "snack")
        XCTAssertEqual(Calculs.repasDuMoment(heure: 21), "dinner")
    }
}
