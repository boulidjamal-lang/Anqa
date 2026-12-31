import XCTest
@testable import AskesisCoeur

/// La vitrine du profil du cœur Swift est celle de l'appli web : chiffres, régularité, badges (Tests/generer-vitrine.js).
final class VitrineTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLaVitrineEstCelleDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("vitrine")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var gagnes: [String: Int] = [:], cases = 0
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let auj = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj))"
            let scenario = a["scenario"] ?? .nul
            var journees = m["journees"]?.objet ?? [:]
            for (d, ajout) in scenario["injections"]?.objet ?? [:] {
                var j = journees[d]?.objet ?? ["weight": .nul, "goal": .nul, "steps": 0, "workouts": [], "meals": ["breakfast": [], "lunch": [], "snack": [], "dinner": []]]
                for (cle, valeur) in ajout.objet ?? [:] { j[cle] = valeur }
                journees[d] = .objet(j)
            }
            // Les repas remis à l'échelle par le relevé.
            for (d, repas) in a["repasFinaux"]?.objet ?? [:] {
                var j = journees[d]?.objet ?? [:]
                j["meals"] = repas
                journees[d] = .objet(j)
            }
            let profil = m["profil"]?.objet ?? [:]
            let programmes = m["programmes"]?.liste ?? [], seances = (scenario["clones"]?.liste ?? []) + (m["seances"]?.liste ?? [])
            let c = Calculs(journees: journees, profil: profil, programmes: programmes, seances: seances, aujourdHui: auj, accesPro: m["accesPro"]?.bool ?? true,
                            fuseau: TimeZone(identifier: m["fuseau"]?.texte ?? "UTC") ?? .gmt)
            let carnet = Carnet(programmes: programmes, historique: seances, profil: profil, biblio: Bibliotheque())
            // Les chiffres.
            let ch = c.chiffresVitrine(), q = a["chiffres"]
            XCTAssertEqual(ch.seances, Int(q?["seances"]?.nombre ?? -1), "\(ou) : séances")
            XCTAssertEqual(ch.joursSuivis, Int(q?["joursSuivis"]?.nombre ?? -1), "\(ou) : jours suivis")
            XCTAssertEqual(ch.dAffilee, Int(q?["dAffilee"]?.nombre ?? -1), "\(ou) : d'affilée")
            // La régularité.
            let r = c.regularite(), attendue = a["regularite"]
            XCTAssertEqual(r.resume, attendue?["resume"]?.texte, "\(ou) : résumé de la régularité")
            XCTAssertEqual(r.mois, (attendue?["mois"]?.liste ?? []).compactMap(\.texte), "\(ou) : mois")
            let attCases = attendue?["cases"]?.liste ?? []
            XCTAssertEqual(r.cases.count, attCases.count, "\(ou) : cases")
            for (x, y) in zip(r.cases, attCases) {
                XCTAssertEqual(x.vide, y["vide"]?.bool, "\(ou) : case vide")
                XCTAssertEqual(x.niveau, Int(y["niveau"]?.nombre ?? -1), "\(ou) : niveau du \(x.jour)")
                XCTAssertEqual(x.aujourdHui, y["auj"]?.bool, "\(ou) : aujourd'hui")
                if !x.vide { XCTAssertEqual(x.jour, y["jour"]?.texte, "\(ou) : jour de la case") }
                cases += 1
            }
            // Les badges.
            let badges = c.badges(carnet: carnet, gymbros: Int(scenario["gymbros"]?.nombre ?? 0)), attB = a["badges"]?.liste ?? []
            XCTAssertEqual(badges.map(\.cle), attB.compactMap { $0["cle"]?.texte }, "\(ou) : badges")
            for (x, y) in zip(badges, attB) {
                let nom = "\(ou), \(x.cle)"
                XCTAssertEqual(x.nom, y["nom"]?.texte, "\(nom) : nom")
                XCTAssertEqual(x.detail, y["detail"]?.texte, "\(nom) : détail")
                XCTAssertEqual(x.ok, y["ok"]?.bool, "\(nom) : gagné")
                XCTAssertEqual(x.valeur, y["valeur"]?.texte, "\(nom) : valeur")
                XCTAssertEqual(x.explication, y["explication"]?.texte, "\(nom) : explication")
                XCTAssertEqual(x.niveau, Int(y["niveau"]?.nombre ?? -1), "\(nom) : niveau")
                XCTAssertEqual(x.seuils, (y["seuils"]?.liste ?? []).compactMap { $0.nombre.map { Int($0) } }, "\(nom) : seuils")
                XCTAssertEqual(x.unite, y["unite"]?.texte, "\(nom) : unité")
                let p = y["progres"]?.liste
                XCTAssertEqual(x.progres != nil, p != nil, "\(nom) : progrès présent")
                if let xp = x.progres, let p { XCTAssertEqual(xp.v, p[0].nombre ?? .nan, "\(nom) : progrès"); XCTAssertEqual(xp.but, p[1].nombre ?? .nan, "\(nom) : but") }
                if x.ok { gagnes[x.cle, default: 0] += 1 }
            }
        }
        print("Vitrine : \(cas.count) cas, \(cases) cases de régularité, badges gagnés : " + gagnes.keys.sorted().map { "\($0) \(gagnes[$0]!)" }.joined(separator: ", "))
        XCTAssertGreaterThan(cas.count, 250)
        for badge in ["serie", "seances", "cible", "record", "eau", "marathon", "gymbro"] { XCTAssertGreaterThan(gagnes[badge] ?? 0, 5, "le badge « \(badge) » n'est pas assez couvert") }
    }
}
