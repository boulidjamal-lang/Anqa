import XCTest

/// L'app lancée par un test. Sur un Mac de la chaîne à court de mémoire, iOS met parfois plus d'une minute à préparer ce qui sert aux
/// tests (« has not loaded accessibility ») alors que l'app, elle, est prête : rien n'a encore été touché, on relance, trois fois au plus.
class TestAvecLApp: XCTestCase {
    private var enLancement = false
    private var pasPrete = false
    private var peutPartir = false
    private var parti = false

    override func record(_ issue: XCTIssue) {
        if enLancement, issue.compactDescription.contains("has not loaded accessibility") {
            pasPrete = true
            return
        }
        if peutPartir, issue.compactDescription.contains("No matches found") {
            parti = true
            return
        }
        super.record(issue)
    }

    func lancer(_ app: XCUIApplication) {
        let continuer = continueAfterFailure
        continueAfterFailure = true
        for essai in 1...3 {
            pasPrete = false
            enLancement = essai < 3
            app.launch()
            if !pasPrete { break }
            print("Lancement \(essai) : le simulateur n'a pas préparé l'accessibilité de l'app, on relance.")
        }
        enLancement = false
        continueAfterFailure = continuer
    }

    /// Touche un bouton qui peut s'en aller tout seul entre le regard et le doigt (« Passer le repos », quand le repos finit à cet instant) :
    /// faux s'il n'était plus là. Toute autre erreur compte comme d'habitude.
    @discardableResult
    func toucherSIlEstLa(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let continuer = continueAfterFailure
        continueAfterFailure = true
        (peutPartir, parti) = (true, false)
        element.tap()
        peutPartir = false
        continueAfterFailure = continuer
        return !parti
    }

    /// Des photos prises pendant un geste : il occupe le fil principal, elles viennent d'un autre.
    func photosPendant(_ geste: () -> Void) -> [XCUIScreenshot] {
        final class Pellicule: @unchecked Sendable {
            var photos: [XCUIScreenshot] = []
            var arret = false, finie = false
        }
        let p = Pellicule(), ecran = XCUIScreen.main as NSObject
        DispatchQueue.global(qos: .userInitiated).async {
            while !p.arret && p.photos.count < 40 {
                if let vue = ecran.perform(NSSelectorFromString("screenshot"))?.takeUnretainedValue() as? XCUIScreenshot { p.photos.append(vue) }
                usleep(120_000)
            }
            p.finie = true
        }
        geste()
        p.arret = true
        for _ in 0..<100 where !p.finie { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
        return p.photos
    }

    /// La couleur d'un point de l'écran (large de `largeur` points) sur une photo.
    func couleur(_ vue: XCUIScreenshot, _ point: CGPoint, _ largeur: CGFloat) -> [Int] {
        guard let entiere = vue.image.cgImage else { return [0, 0, 0] }
        let echelle = CGFloat(entiere.width) / largeur
        guard let bout = entiere.cropping(to: CGRect(x: (point.x * echelle).rounded(), y: (point.y * echelle).rounded(), width: 1, height: 1)) else { return [0, 0, 0] }
        var octets = [UInt8](repeating: 0, count: 4)
        octets.withUnsafeMutableBytes { place in
            let toile = CGContext(data: place.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            toile?.draw(bout, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return octets.prefix(3).map(Int.init)
    }
}
