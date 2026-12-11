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
        case "profil-ia", "analyse-apple":
            // Apple Intelligence est « là » : un faux moteur répond à sa place (un simulateur n'en a pas).
            let a = await Demonstration.application(dossier: dossier)
            a.moteurLocal = MoteurDemo()
            await a.majMoteurIA()
            return a
        case let e where e.hasPrefix("admin") || e == "annonce":
            // Le compte est administrateur : l'onglet Administration, ses comptes, ses chiffres, un message à tous.
            return await Demonstration.application(dossier: dossier, admin: true)
        default: return await Demonstration.application(dossier: dossier)
        }
    }
}

/// Un faux Apple Intelligence pour les captures : des réponses toutes faites, sans modèle.
struct MoteurDemo: MoteurLocalIA {
    func etat() async -> EtatMoteurLocal { EtatMoteurLocal(appareil: true, vision: false) }
    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
        "{\"type\": \"recette\", \"nom\": \"Bol de riz poulet curry\", \"aliments\": [{\"name\": \"Riz basmati\", \"grams\": 200, \"marge\": 10, \"kcal100\": 130, \"p100\": 2.7, \"c100\": 28, \"f100\": 0.3, \"x\": -1, \"y\": -1}, {\"name\": \"Poulet\", \"grams\": 150, \"marge\": 15, \"kcal100\": 165, \"p100\": 31, \"c100\": 0, \"f100\": 3.6, \"x\": -1, \"y\": -1}, {\"name\": \"Sauce curry\", \"grams\": 50, \"marge\": 25, \"kcal100\": 110, \"p100\": 2, \"c100\": 8, \"f100\": 7, \"x\": -1, \"y\": -1}]}"
    }
    func choisir(consigne: String) async throws -> String { "{\"choix\": []}" }
    func repondre(consigne: String) async throws -> String { "Journée bien tenue : tu es dans ta cible." }
}
#endif
