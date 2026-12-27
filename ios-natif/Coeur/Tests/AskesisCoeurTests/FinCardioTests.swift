import XCTest
@testable import AskesisCoeur

/// Noter une séance de cardio avec les boutons : d'où elle part, les crans, et le bilan pendant qu'on règle.
@MainActor
final class FinCardioTests: XCTestCase {
    override func setUp() async throws { Regles.natives = true }
    override func tearDown() async throws { Regles.natives = false }

    private let auj = "2026-12-24"     // un jeudi
    private func depot(_ sorties: [(String, String, Double, Double?, Double)]) -> Depot {
        var c = Coffre()
        for (jour, type, minutes, km, intensite) in sorties {
            var w: [String: JSONValeur] = ["type": .texte(type), "time": .nombre(minutes), "intensite": .nombre(intensite)]
            if let km { w["distance"] = .nombre(km) }
            var j = c.journees[jour]?.objet ?? [:]
            j["workouts"] = .liste((j["workouts"]?.liste ?? []) + [.objet(w)])
            c.journees[jour] = .objet(j)
        }
        return Depot(coffre: c)
    }

    func testLaDerniereFois() async {
        let d = depot([("2026-12-19", "course", 45, 8.2, 2), ("2026-12-01", "natation", 40, 1.5, 1), ("2026-12-22", "hiit", 20, nil, 3), ("2026-12-05", "course", 30, 5, 2)])
        let course = d.derniereSortie("course", aujourdHui: auj)
        XCTAssertEqual(course?.quand, "samedi")
        XCTAssertEqual(course?.valeur, "8,2 km")
        XCTAssertEqual(course?.detail, "45 min · 5:29 /km")
        XCTAssertEqual(d.derniereSortie("natation", aujourdHui: auj)?.quand, "le 1er\u{a0}déc.")
        XCTAssertEqual(d.derniereSortie("hiit", aujourdHui: auj)?.valeur, "20 min")
        XCTAssertEqual(d.derniereSortie("hiit", aujourdHui: auj)?.detail, "")
        XCTAssertEqual(d.derniereSortie("hiit", aujourdHui: auj)?.quand, "mardi")
        XCTAssertNil(d.derniereSortie("rameur", aujourdHui: auj))
        XCTAssertEqual(d.dernierSport(aujourdHui: auj), "hiit")
        // La saisie part de là.
        var s = d.ouvrirCardio(aujourdHui: auj)
        s.partir(de: course)
        XCTAssertEqual([s.duree, s.distance], ["45", "8,2"])
        XCTAssertEqual(s.km ?? 0, 8.2, accuracy: 1e-9)
        s.choisir(type: "natation")
        s.partir(de: d.derniereSortie("natation", aujourdHui: auj))
        XCTAssertEqual([s.duree, s.distance], ["40", "1500"])
        XCTAssertEqual(s.intensite, 1)
        s.choisir(type: "rameur")
        s.partir(de: nil)
        XCTAssertEqual([s.duree, s.distance], ["", ""], "jamais fait : rien d'écrit à la place")
        XCTAssertEqual(s.intensite, 2)
        s.choisir(type: "hiit")
        s.partir(de: nil)
        XCTAssertEqual(s.intensite, 3)
    }

    func testLesCrans() async {
        var s = depot([]).ouvrirCardio(aujourdHui: auj)
        s.reglerDuree(1)
        XCTAssertEqual(s.duree, "5")
        s.duree = "47"; s.reglerDuree(1)
        XCTAssertEqual(s.duree, "50")
        s.duree = "47"; s.reglerDuree(-1)
        XCTAssertEqual(s.duree, "45")
        s.duree = "5"; s.reglerDuree(-1)
        XCTAssertEqual(s.duree, "", "zéro : plus de durée")
        s.distance = "8,2"
        for _ in 0..<3 { s.reglerDistance(1) }
        XCTAssertEqual(s.distance, "8,5")
        for _ in 0..<5 { s.reglerDistance(-1) }
        XCTAssertEqual(s.distance, "8")
        s.distance = "8,25"; s.reglerDistance(1)
        XCTAssertEqual(s.distance, "8,3")
        s.type = "cyclisme"; s.distance = "24,3"; s.reglerDistance(1)
        XCTAssertEqual(s.distance, "24,5")
        s.type = "natation"; s.distance = "1975"; s.reglerDistance(1)
        XCTAssertEqual(s.distance, "2000", "sans espace : elle se relit")
        XCTAssertEqual(s.km, 2)
    }

    func testLeBilanPendantQuOnRegle() async {
        let d = depot([("2026-12-22", "course", 60, 10, 2), ("2026-12-19", "course", 90, 12, 2)])
        var s = d.ouvrirCardio(aujourdHui: auj)
        s.duree = "45"; s.distance = "8,2"
        let f = d.finCardio(s, aujourdHui: auj)
        XCTAssertEqual(f.allure, "5:29")
        XCTAssertEqual(f.unite, "/km")
        XCTAssertEqual(f.actives, "+45")
        XCTAssertEqual(f.semaine, "Encore 45 min pour ton objectif de la semaine.", "150 − 60 − 45 ; samedi est la semaine d'avant")
        XCTAssertNotEqual(f.kcal, "—")
        XCTAssertFalse(f.kcal.contains("≈"))
        s.intensite = 3
        XCTAssertEqual(d.finCardio(s, aujourdHui: auj).actives, "+90")
        XCTAssertEqual(d.finCardio(s, aujourdHui: auj).semaine, "Ton objectif de la semaine est atteint.")
        s.duree = ""
        XCTAssertEqual(d.finCardio(s, aujourdHui: auj).kcal, "—")
        XCTAssertNil(d.finCardio(s, aujourdHui: auj).allure)
        // La semaine passée : rien à dire de celle-ci.
        s.duree = "45"; s.jour = "2026-12-18"
        XCTAssertNil(d.finCardio(s, aujourdHui: auj).semaine)
        // Modifiée, elle ne compte pas deux fois.
        let e = d.ouvrirCardio(jour: "2026-12-22", index: 0, aujourdHui: auj)
        XCTAssertEqual(d.finCardio(e, aujourdHui: auj).semaine, "Encore 90 min pour ton objectif de la semaine.")
        var velo = s; velo.type = "cyclisme"; velo.jour = auj; velo.duree = "60"; velo.distance = "24"
        XCTAssertEqual(d.finCardio(velo, aujourdHui: auj).allure, "24")
        XCTAssertEqual(d.finCardio(velo, aujourdHui: auj).unite, "km/h")
    }
}
