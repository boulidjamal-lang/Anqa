import XCTest
@testable import AskesisCoeur

/// Les cartes du haut de l'écran Repas du cœur Swift sont celles de l'appli web (Tests/generer-cartes-repas.js).
final class CartesRepasTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesCartesDeRepasSontCellesDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("cartes-repas")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var anneaux = 0, avecPas = 0, avecRythme = 0, depasses = 0
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let jour = a["aujourdHui"]?.texte ?? "", affiche = a["jour"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(jour), jour affiché \(affiche))"
            var journees = m["journees"]?.objet ?? [:]
            // Les pas que le relevé a posés sur des jours existants.
            for (d, n) in a["pasInjectes"]?.objet ?? [:] {
                var j = journees[d]?.objet ?? [:]
                j["steps"] = n
                journees[d] = .objet(j)
            }
            let c = Calculs(journees: journees, profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                            aujourdHui: jour, accesPro: m["accesPro"]?.bool ?? true, fuseau: TimeZone(identifier: m["fuseau"]?.texte ?? "UTC") ?? .gmt)
            // L'anneau de chaque jour ; un jour au-delà de son objectif (plus de 2 %) a son anneau plein.
            for p in a["parts"]?.liste ?? [] {
                let t = p.liste ?? [], d = t[0].texte ?? ""
                XCTAssertEqual(c.partDuJour(d), t[1].nombre ?? -1, accuracy: 1e-9, "\(ou) : anneau du \(d)")
                if c.depasseLeJour(d) {
                    XCTAssertEqual(c.partDuJour(d), 1, "\(ou) : un jour dépassé a son anneau plein (\(d))")
                    depasses += 1
                }
                anneaux += 1
            }
            // Les pas.
            let pas = c.tuilePas(jour: affiche), p = a["pas"]
            XCTAssertEqual(pas.valeur, p?["valeur"]?.texte, "\(ou) : pas")
            XCTAssertEqual(pas.unite, p?["unite"]?.texte, "\(ou) : unité des pas")
            XCTAssertEqual(pas.ligne, p?["ligne"]?.texte, "\(ou) : ligne des pas")
            XCTAssertEqual(pas.serie.compactMap { $0 }, (p?["barres"]?.liste ?? []).compactMap { $0.nombre }, "\(ou) : barres des pas")
            if pas.valeur != "—" { avecPas += 1 }
            // Le poids.
            let poids = c.tuilePoids(), q = a["poids"]
            XCTAssertEqual(poids.valeur, q?["valeur"]?.texte, "\(ou) : poids")
            XCTAssertEqual(poids.unite, q?["unite"]?.texte, "\(ou) : unité du poids")
            XCTAssertEqual(poids.ligne, q?["ligne"]?.texte, "\(ou) : ligne du poids")
            XCTAssertEqual(poids.titre, q?["titre"]?.texte, "\(ou) : titre")
            let courbe = q?["courbe"]?.liste ?? []
            XCTAssertEqual(poids.serie.count, courbe.count, "\(ou) : longueur de la courbe")
            for (x, y) in zip(poids.serie, courbe) {
                XCTAssertEqual(x == nil, y == .nul, "\(ou) : trous de la courbe")
                if let x, y != .nul { XCTAssertEqual(x, y.nombre ?? .nan, accuracy: 1e-9, "\(ou) : courbe") }
            }
            if poids.ligne.contains("kg/sem") { avecRythme += 1 }
        }
        XCTAssertGreaterThan(depasses, 0, "des jours dépassés sont vérifiés")
        print("Cartes de Repas : \(cas.count) cas, \(anneaux) anneaux (\(depasses) dépassés), \(avecPas) avec des pas, \(avecRythme) avec un rythme de poids")
        XCTAssertGreaterThan(cas.count, 200)
        XCTAssertGreaterThan(avecPas, 20)
        XCTAssertGreaterThan(avecRythme, 50)
    }
}
