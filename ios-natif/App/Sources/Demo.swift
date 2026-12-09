#if DEBUG
import Foundation
import AskesisCoeur

/// L'app lancée par la chaîne de compilation pour ses captures d'écran (« -demo repas ») : un compte de
/// démonstration, sans réseau ni vrai compte. N'existe pas dans l'app distribuée.
struct Demo {
    let ecran: String

    static func demandee() -> Demo? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-demo"), i + 1 < arguments.count else { return nil }
        return Demo(ecran: arguments[i + 1])
    }

    @MainActor
    func application() async -> Application {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("demonstration-\(UUID().uuidString)", isDirectory: true)
        switch ecran {
        case "connexion", "creation", "oubli": return await Demonstration.application(dossier: dossier, connectee: false)
        case "accord": return await Demonstration.application(dossier: dossier, accord: false)
        default: return await Demonstration.application(dossier: dossier)
        }
    }
}
#endif
