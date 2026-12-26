import XCTest
@testable import AskesisCoeur

/// L'écran du jour tient sans défiler, repas repliés : la place de chaque carte, iPhone par iPhone.
final class DispositionJourTests: XCTestCase {
    /// La hauteur prise en tout : les cartes, les tuiles, les repas et les écarts entre elles.
    private func hauteur(_ d: DispositionJour, _ cartes: [Double]) -> Double {
        cartes.reduce(0, +) + d.tuile + DispositionJour.ombre + (d.titreDesRepas ? DispositionJour.repas : DispositionJour.repasSansTitre) + d.ecart * Double(cartes.count + 1)
    }

    /// La place entre l'en-tête (44) et la barre (68) d'un iPhone, un peu d'air au-dessus et au-dessous.
    private func place(ecran: Double, haut: Double, bas: Double = 34) -> Double { ecran - haut - bas - 44 - 68 - 10 }

    func testToutTientSurLesIPhone() {
        // La semaine, le résumé et Hector, tels qu'ils sont d'habitude ; puis un jour bavard (fibres et sucres, trois lignes d'Hector).
        let habituel = [80.0, 147, 82], bavard = [80.0, 169, 98]
        for (nom, p, titre) in [("Pro Max 956", place(ecran: 956, haut: 62), true), ("Pro 874", place(ecran: 874, haut: 62), true),
                                ("Plus 932", place(ecran: 932, haut: 59), true), ("Plus 926", place(ecran: 926, haut: 47), true),
                                ("852", place(ecran: 852, haut: 59), true), ("844", place(ecran: 844, haut: 47), true),
                                ("mini 812", place(ecran: 812, haut: 50), true)] {
            let d = DispositionJour(place: p, cartes: habituel)
            XCTAssertTrue(d.tient, nom)
            XCTAssertEqual(d.titreDesRepas, titre, nom)
            XCTAssertLessThanOrEqual(hauteur(d, habituel), p + 0.001, nom)
            XCTAssertTrue(DispositionJour.ecarts.contains(d.ecart) && DispositionJour.tuiles.contains(d.tuile), nom)
            // Un jour bavard tient aussi : sur un mini, en perdant le titre des repas.
            let b = DispositionJour(place: p, cartes: bavard)
            XCTAssertTrue(b.tient, "\(nom), un jour bavard")
            XCTAssertEqual(b.titreDesRepas, !nom.hasPrefix("mini"), "\(nom), un jour bavard")
            XCTAssertLessThanOrEqual(hauteur(b, bavard), p + 0.001, nom)
        }
    }

    /// Plus l'écran est grand, plus les cartes respirent ; tout ce qui reste est rempli tant qu'il y a de quoi.
    func testLaPlaceSePartage() {
        var avant = DispositionJour(place: 560, cartes: [80, 147, 82])
        for p in stride(from: 562.0, through: 900, by: 2) {
            let d = DispositionJour(place: p, cartes: [80, 147, 82])
            if d.titreDesRepas == avant.titreDesRepas {
                XCTAssertGreaterThanOrEqual(d.ecart, avant.ecart - 0.001)
                XCTAssertGreaterThanOrEqual(d.tuile, avant.tuile - 0.001)
            }
            if d.tient && d.tuile < DispositionJour.tuiles.upperBound { XCTAssertEqual(hauteur(d, [80, 147, 82]), p, accuracy: 0.001) }
            avant = d
        }
    }

    /// Un iPhone trop court (SE) : au plus serré, et le reste se fait défiler.
    func testUnIPhoneTropCourt() {
        let d = DispositionJour(place: place(ecran: 667, haut: 20, bas: 0), cartes: [80, 147, 82])
        XCTAssertFalse(d.tient)
        XCTAssertFalse(d.titreDesRepas)
        XCTAssertEqual(d.ecart, DispositionJour.ecarts.lowerBound)
        XCTAssertEqual(d.tuile, DispositionJour.tuiles.lowerBound)
    }

    /// Sans Hector (pas d'IA, rien à dire), sa place va aux autres.
    func testSansHector() {
        let avec = DispositionJour(place: 654, cartes: [80, 147, 82]), sans = DispositionJour(place: 654, cartes: [80, 147])
        XCTAssertGreaterThan(sans.tuile, avec.tuile)
        XCTAssertTrue(sans.tient)
    }
}
