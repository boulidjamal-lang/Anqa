import XCTest
@testable import AskesisCoeur

/// La gourde qui se remplit : plusieurs appuis de suite font une seule montée, sans arrêt ni retour en arrière.
final class VersementEauTests: XCTestCase {
    private let quota = 2500.0
    private let image = 1000.0 / 60

    /// Appuie aux instants donnés (± 250 ml chacun) et rend le niveau et les filets à chaque image, jusqu'au calme.
    private func derouler(_ appuis: [(Double, Double)], de ml: Double = 250) -> (images: [(t: Double, part: Double, filets: Int, ouvert: Bool)], fin: VersementEau) {
        var v = VersementEau(part: VersementEau.part(ml, quota), ml: ml, quota: quota)
        var reste = appuis, bouchon = 0.0, images: [(t: Double, part: Double, filets: Int, ouvert: Bool)] = [], t = 0.0
        while t < 60_000 {
            while let a = reste.first, a.0 <= t { reste.removeFirst(); v.viser(ml: v.ml + a.1, quota: quota, now: a.0, bouchon: bouchon) }
            v.avancer(t)
            bouchon = v.ouvert ? min(1, bouchon + 0.09) : max(0, bouchon - 0.07)
            images.append((t, v.part, v.filets.count, v.ouvert))
            if reste.isEmpty && v.calme { break }
            t += image
        }
        return (images, v)
    }

    func testUnSeulAppui() {
        let (images, v) = derouler([(0, 250)])
        XCTAssertEqual(v.part, VersementEau.part(500, quota))
        XCTAssertLessThan(images.last!.t, 2000)
        XCTAssertEqual(images.map(\.filets).max(), 1)
        // L'eau tombe d'abord : le niveau ne bouge pas avant l'impact.
        XCTAssertTrue(images.filter { $0.t < 300 }.allSatisfy { $0.part == images[0].part })
        XCTAssertTrue(zip(images, images.dropFirst()).allSatisfy { $0.part <= $1.part + 1e-12 })
    }

    /// Le bug : à chaque appui, la montée repartait de l'arrêt.
    func testAppuyerEncoreNArretePasLEau() {
        for ecart in [70.0, 140, 240, 350, 500, 700, 900] {
            let appuis = (0..<8).map { (Double($0) * ecart, 250.0) }
            let (images, v) = derouler(appuis)
            XCTAssertEqual(v.part, VersementEau.part(2250, quota), "\(ecart)")
            XCTAssertEqual(images.map(\.filets).max(), 1, "un seul filet, jamais recoupé : \(ecart)")
            let dernier = appuis.last!.0
            XCTAssertLessThan(images.last!.t, max(dernier, 460) + 1500, "\(ecart)")
            // De l'eau qui a commencé à monter jusqu'au dernier appui : toujours en mouvement.
            let montee = images.filter { $0.t > 560 && $0.t < dernier }
            for (a, b) in zip(montee, montee.dropFirst()) {
                XCTAssertGreaterThan(b.part - a.part, 0.0002, "arrêtée à \(Int(b.t)) ms, appuis tous les \(ecart)")
            }
            // L'appui lui-même ne freine pas : juste après, l'eau monte presque aussi vite que juste avant.
            for appui in appuis where appui.0 > 600 {
                let i = images.firstIndex { $0.t >= appui.0 }!
                let avant = images[i - 1].part - images[i - 2].part, apres = images[i + 1].part - images[i].part
                XCTAssertGreaterThan(apres, avant * 0.5, "freinée par l'appui, tous les \(ecart)")
            }
        }
    }

    func testUnAppuiPendantLaFinDuFilet() {
        // Le robinet vient de se fermer : la queue finit de tomber pendant que le nouveau filet part.
        let (images, v) = derouler([(0, 250), (1560, 250)])
        XCTAssertEqual(v.part, VersementEau.part(750, quota))
        XCTAssertEqual(images.map(\.filets).max(), 2)
        XCTAssertTrue(images.dropLast().allSatisfy(\.ouvert), "le bouchon ne se revisse pas entre les deux")
        XCTAssertTrue(zip(images, images.dropFirst()).allSatisfy { $0.part <= $1.part + 1e-12 })
    }

    func testRetirerPendantQueCaCoule() {
        for t in [50.0, 200, 480, 700, 1200, 1700] {
            let (images, v) = derouler([(0, 250), (100, 250), (t, -250), (t + 100, -250)])
            XCTAssertEqual(v.part, VersementEau.part(250, quota), "\(t)")
            XCTAssertTrue(images.allSatisfy { $0.part >= VersementEau.part(250, quota) - 1e-9 && $0.part <= VersementEau.part(750, quota) + 1e-9 }, "\(t)")
            XCTAssertTrue(v.calme)
        }
    }

    /// Le bug : après un −, le filet finissait de tomber et éclaboussait.
    func testRetirerCoupeLEau() {
        for t in [50.0, 200, 480, 700, 1200, 1700] {
            var v = VersementEau(part: VersementEau.part(250, quota), ml: 250, quota: quota)
            v.viser(ml: 500, quota: quota, now: 0, bouchon: 0)
            v.viser(ml: 750, quota: quota, now: 10, bouchon: 0)
            var temps = 20.0
            while temps < t { v.avancer(temps); temps += image }
            v.avancer(t)
            v.viser(ml: 500, quota: quota, now: t, bouchon: 1)
            let depart = v.part, but = VersementEau.part(500, quota)
            XCTAssertFalse(v.ouvert, "le bouchon revient tout de suite : \(t)")
            var avant = depart
            for i in 1...80 {
                let now = t + Double(i) * image
                XCTAssertEqual(v.avancer(now), 0, "aucune éclaboussure après le retrait : \(t)")
                XCTAssertFalse(v.ouvert || v.filets.contains(where: \.verse), "\(t)")
                if now > t + 130 { XCTAssertTrue(v.filets.isEmpty, "le filet s'est effacé : \(t)") }
                // Droit au but, sans détour.
                XCTAssertGreaterThanOrEqual((v.part - avant) * (but - depart), -1e-9, "\(t)")
                avant = v.part
            }
            XCTAssertEqual(v.part, but, "\(t)")
            XCTAssertTrue(v.calme)
        }
    }

    func testRetirerSeulNeVerseRien() {
        for appuis in [[(0.0, -250.0)], [(0, -250), (90, -250), (300, -250)], (0..<7).map { (Double($0) * 70, -250.0) }] {
            let (images, v) = derouler(appuis, de: 2000)
            XCTAssertEqual(v.part, VersementEau.part(2000 - 250 * Double(appuis.count), quota))
            XCTAssertTrue(images.allSatisfy { $0.filets == 0 && !$0.ouvert })
            // Une seule descente, sans arrêt entre les appuis.
            let descente = images.filter { $0.t > 60 && $0.t < appuis.last!.0 }
            for (a, b) in zip(descente, descente.dropFirst()) { XCTAssertLessThan(b.part, a.part) }
        }
    }

    func testRemettreDeLEauJusteApresUnRetrait() {
        let (images, v) = derouler([(0, 250), (700, -250), (740, 250)])
        XCTAssertEqual(v.part, VersementEau.part(500, quota))
        XCTAssertTrue(images.contains { $0.t > 900 && $0.ouvert }, "le + suivant verse bien")
    }

    func testAuDelaDuBesoinEtSansBesoin() {
        XCTAssertEqual(derouler([(0, 250), (300, 250), (600, 250)], de: 2250).fin.part, 1)
        XCTAssertEqual(VersementEau.part(500, 0), 0.04)
        XCTAssertEqual(VersementEau.part(0, quota), 0.04)
    }

    func testUnTotalChangeAilleurs() {
        // Une saisie ailleurs pendant que l'eau coule : le niveau finit quand même au bon total.
        var v = VersementEau(part: VersementEau.part(0, quota), ml: 0, quota: quota)
        v.viser(ml: 250, quota: quota, now: 0, bouchon: 0)
        v.avancer(700)
        v.viser(ml: 1000, quota: 3000, now: 700, bouchon: 1, filet: false)
        v.avancer(900)
        // L'app a dormi : au retour, tout est fini.
        v.avancer(600_000)
        v.avancer(600_016)
        XCTAssertTrue(v.calme)
        XCTAssertEqual(v.part, VersementEau.part(1000, 3000))
    }
}
