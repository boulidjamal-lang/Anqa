import XCTest

/// L'app lancée par un test. Sur un Mac de la chaîne à court de mémoire, iOS met parfois plus d'une minute à préparer ce qui sert aux
/// tests (« has not loaded accessibility ») alors que l'app, elle, est prête : rien n'a encore été touché, on relance, trois fois au plus.
class TestAvecLApp: XCTestCase {
    private var enLancement = false
    private var pasPrete = false

    override func record(_ issue: XCTIssue) {
        if enLancement, issue.compactDescription.contains("has not loaded accessibility") {
            pasPrete = true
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
}
