import XCTest
#if canImport(CryptoKit)
import CryptoKit
#endif
@testable import AskesisCoeur

/// Les gestes à l'encre se relisent-ils ? `Vecteurs/essai.geste` est un petit geste connu d'avance (ia-entrainement/videos/essai_geste.py) : un disque
/// corail bordé d'encre, sans fond, qui va de gauche à droite en six images (14, 21, 28… sur 64 points de large) ; sa vignette est un carré brun.
final class LecteurGesteTests: XCTestCase {
    private func essai() throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle.module.url(forResource: "essai", withExtension: "geste", subdirectory: "Vecteurs")))
    }

    private func images(_ lecteur: LecteurGeste) -> [[UInt8]] {
        var toutes: [[UInt8]] = []
        while true {
            var octets = [UInt8](repeating: 0, count: lecteur.taille)
            guard octets.withUnsafeMutableBytes({ lecteur.suivante($0.baseAddress!) }) else { return toutes }
            toutes.append(octets)
        }
    }

    /// Le point, en RVBA.
    private func point(_ image: [UInt8], _ lecteur: LecteurGeste, _ x: Int, _ y: Int) -> [Int] {
        let p = y * lecteur.ligne + x * 4
        return [Int(image[p + 2]), Int(image[p + 1]), Int(image[p]), Int(image[p + 3])]
    }

    private func proche(_ a: [Int], _ b: [Int], _ ecart: Int, _ message: String, ligne: UInt = #line) {
        for (x, y) in zip(a, b) { XCTAssertLessThanOrEqual(abs(x - y), ecart, "\(message) : \(a) au lieu de \(b)", line: ligne) }
    }

    func testEnTete() throws {
        let e = try XCTUnwrap(LecteurGeste.Entete(essai()))
        XCTAssertEqual([e.largeur, e.hauteur, e.images, e.cadence, e.vignette], [64, 48, 6, 20, 32])
        XCTAssertFalse(e.tour)
    }

    /// Un pédalage : le même fichier, marqué « tour complet ». Une autre marque est un fichier abîmé.
    func testTourComplet() throws {
        var octets = try essai()
        octets[octets.startIndex + 11] = 1
        XCTAssertEqual(LecteurGeste.Entete(octets)?.tour, true)
        XCTAssertEqual(images(try XCTUnwrap(LecteurGeste(octets))).count, 6)
        octets[octets.startIndex + 11] = 2
        XCTAssertNil(LecteurGeste.Entete(octets))
    }

    /// Les images viennent de la fin du geste à son début, avec leurs couleurs et sans fond.
    func testImages() throws {
        let lecteur = try XCTUnwrap(LecteurGeste(essai()))
        let toutes = images(lecteur)
        XCTAssertEqual(toutes.count, 6)
        for (i, image) in toutes.enumerated() {
            let centre = 14 + 7 * (5 - i)
            proche(point(image, lecteur, centre, 24), [236, 103, 66, 255], 6, "le corail, image \(i)")
            proche(point(image, lecteur, centre - 10, 24), [23, 18, 31, 255], 40, "l'encre du bord, image \(i)")
            XCTAssertEqual(point(image, lecteur, centre > 32 ? 2 : 61, 24), [0, 0, 0, 0], "rien autour, image \(i)")
        }
        XCTAssertTrue(images(lecteur).isEmpty, "après la dernière, plus rien")
    }

    func testVignette() throws {
        let lecteur = try XCTUnwrap(LecteurGeste(essai(), vignette: true))
        XCTAssertEqual([lecteur.largeur, lecteur.hauteur], [32, 32])
        let toutes = images(lecteur)
        XCTAssertEqual(toutes.count, 1)
        proche(point(toutes[0], lecteur, 16, 16), [92, 58, 40, 255], 6, "le brun")
        XCTAssertEqual(point(toutes[0], lecteur, 1, 1), [0, 0, 0, 0])
    }

    /// Un fichier coupé ou abîmé ne fait jamais tomber l'app : pas de lecteur, ou moins d'images.
    func testFichierAbime() throws {
        let bon = try essai()
        XCTAssertNil(LecteurGeste(Data()))
        XCTAssertNil(LecteurGeste(Data("GST1".utf8)))
        for n in stride(from: 0, to: bon.count, by: 13) { XCTAssertNil(LecteurGeste(bon.prefix(n)), "coupé à \(n)") }
        var hasard = HasardRegle(7)
        for _ in 0..<300 {
            var abime = bon
            for _ in 0..<Int.random(in: 1...4, using: &hasard) { abime[abime.startIndex + Int.random(in: 0..<abime.count, using: &hasard)] = UInt8.random(in: 0...255, using: &hasard) }
            for vignette in [false, true] {
                guard let lecteur = LecteurGeste(abime, vignette: vignette), lecteur.taille < 1 << 24 else { continue }
                XCTAssertLessThanOrEqual(images(lecteur).count, lecteur.entete.images)
            }
        }
    }

    #if canImport(CryptoKit)
    /// Un vrai geste de l'app, gardé ici (`Vecteurs/vrai.geste`) pour que ce test ne dépende pas d'une vidéo refaite : l'assembleur des puces ARM
    /// rend les mêmes images, au bit près, que le C (l'empreinte vient d'un processeur Intel), et il les lit bien plus vite qu'elles ne passent.
    func testUnVraiGesteBienLuEtVite() throws {
        let fichier = try XCTUnwrap(Bundle.module.url(forResource: "vrai", withExtension: "geste", subdirectory: "Vecteurs"))
        let lecteur = try XCTUnwrap(LecteurGeste(Data(contentsOf: fichier)))
        var octets = [UInt8](repeating: 0, count: lecteur.taille), empreinte = SHA256(), durees: [Double] = []
        while true {
            let debut = Date()
            guard octets.withUnsafeMutableBytes({ lecteur.suivante($0.baseAddress!) }) else { break }
            durees.append(Date().timeIntervalSince(debut) * 1000)
            octets.withUnsafeBytes { empreinte.update(bufferPointer: $0) }
        }
        XCTAssertEqual(durees.count, lecteur.entete.images)
        XCTAssertEqual(empreinte.finalize().map { String(format: "%02x", $0) }.joined(), "9b714885927535b14f8ca8dcf8f66acf1fc7b8d261db65a86cbac013b0dc2871")
        let moyenne = durees.reduce(0, +) / Double(max(1, durees.count))
        print("GESTE|première \(Int(durees.first ?? 0)) ms|moyenne \((moyenne * 10).rounded() / 10) ms|pire \(Int(durees.max() ?? 0)) ms")
        XCTAssertLessThan(moyenne, 1000 / Double(lecteur.entete.cadence) / 2, "trop lent : \(durees)")
    }
    #endif

    /// La boucle : la fin tenue un instant, le retour, le début tenu un instant, l'aller ; aucune image deux fois de trop.
    func testBoucle() {
        XCTAssertEqual(LecteurGeste.boucle(5), [0, 0, 0, 1, 2, 3, 4, 4, 4, 3, 2, 1])
        XCTAssertEqual(LecteurGeste.boucle(2, tenue: 0), [0, 1])
        XCTAssertEqual(LecteurGeste.boucle(1), [0])
        XCTAssertEqual(LecteurGeste.boucle(0), [])
        XCTAssertEqual(LecteurGeste.boucle(5, tour: true), [0, 1, 2, 3, 4], "un tour complet recommence, sans revenir en arrière")
        XCTAssertEqual(LecteurGeste.boucle(1, tour: true), [0])
        XCTAssertEqual(LecteurGeste.boucle(0, tour: true), [])
    }
}

/// Un hasard qui se répète d'un essai à l'autre.
private struct HasardRegle: RandomNumberGenerator {
    private var etat: UInt64
    init(_ graine: UInt64) { etat = graine }
    mutating func next() -> UInt64 {
        etat &+= 0x9E3779B97F4A7C15
        var z = etat
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
