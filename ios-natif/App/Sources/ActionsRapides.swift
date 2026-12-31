import AppIntents
import AskesisCoeur
import SwiftUI
import UIKit

/// Ce qu'on ouvre d'un geste, sans chercher l'écran : l'appui long sur le + de la barre, l'icône de l'app, Siri.
enum ActionRapide: String, CaseIterable, Identifiable {
    case peser, repas, scanner, seance, cardio

    var id: String { rawValue }

    var titre: String {
        switch self {
        case .peser: return "Me peser"
        case .repas: return "Ajouter un repas"
        case .scanner: return "Scanner un produit"
        case .seance: return "Faire une séance"
        case .cardio: return "Noter du cardio"
        }
    }

    var symbole: String {
        switch self {
        case .peser: return "scalemass"
        case .repas: return "fork.knife"
        case .scanner: return "barcode.viewfinder"
        case .seance: return "dumbbell"
        case .cardio: return "figure.run"
        }
    }
}

/// L'action demandée, jusqu'à ce que les onglets l'ouvrent : l'app peut être en train de se lancer.
@MainActor
@Observable
final class ActionsRapides {
    static let partage = ActionsRapides()
    var demandee: ActionRapide?
    /// Le poids dit à Siri, déjà écrit dans la feuille qui s'ouvre.
    @ObservationIgnored var poidsDit: Double?
    /// La feuille d'ajout s'ouvre sur le lecteur de codes-barres.
    @ObservationIgnored var scanner = false
}

/// Les actions de l'icône (appui long sur l'écran d'accueil) : iOS les donne à la scène, au lancement ou à la reprise.
final class DelegueApp: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let action = options.shortcutItem { ActionsRapides.partage.demandee = ActionRapide(rawValue: action.type) }
        let configuration = UISceneConfiguration(name: session.configuration.name, sessionRole: session.role)
        configuration.delegateClass = DelegueScene.self
        return configuration
    }
}

final class DelegueScene: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        let action = ActionRapide(rawValue: shortcutItem.type)
        ActionsRapides.partage.demandee = action
        completionHandler(action != nil)
    }
}

// MARK: Siri et Raccourcis

/// « Ajoute de l'eau dans Askēsis » : noté sans ouvrir l'app.
struct NoterEauIntent: AppIntent {
    static let title: LocalizedStringResource = "Noter de l'eau"
    static let description = IntentDescription("Ajoute de l'eau bue à ta journée.")
    @Parameter(title: "Quantité en ml", default: 250) var ml: Int
    static var parameterSummary: some ParameterSummary { Summary("Noter \(\.$ml) ml d'eau") }
    init() {}

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let a = await Demarrage.partage.compteLocal(), let depot = a.depot else { return .result(dialog: "Ouvre Askēsis et connecte-toi d'abord.") }
        let q = Double(min(2000, max(50, ml)))
        depot.ajouterEau(q, jour: a.aujourdHui())
        let jour = ModeleRepas(application: a)
        ResumeWidget.publier(jour)
        return .result(dialog: "C'est noté, \(Int(q)) millilitres. Tu en es à \(ResumeWidget.litres(jour.eau.bu)) litres sur \(ResumeWidget.litres(jour.eau.besoin)).")
    }
}

/// « Qu'est-ce qu'il me reste à manger dans Askēsis ? »
struct ResteIntent: AppIntent {
    static let title: LocalizedStringResource = "Ce qu'il me reste à manger"
    static let description = IntentDescription("Les calories et les protéines qui te restent aujourd'hui.")
    init() {}

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let a = await Demarrage.partage.compteLocal(), a.depot != nil else { return .result(dialog: "Ouvre Askēsis et connecte-toi d'abord.") }
        let jour = ModeleRepas(application: a)
        guard jour.cibles.cible > 0 else { return .result(dialog: "Ton objectif n'est pas encore calculé : ouvre Askēsis.") }
        let kcal = jour.cibles.cible - jour.totaux.kcal, proteines = jour.cibles.proteines - jour.totaux.proteines
        let calories = jour.etat == .reste ? "Il te reste \(ResumeWidget.nombre(kcal)) calories" : jour.etat == .atteint ? "Ton objectif du jour est atteint" : "Tu as dépassé de \(ResumeWidget.nombre(-kcal)) calories"
        return .result(dialog: "\(calories)\(proteines > 1 ? " et \(ResumeWidget.nombre(proteines)) grammes de protéines à prendre." : ". Tes protéines sont faites.")")
    }
}

/// « Me peser dans Askēsis » : l'app s'ouvre sur la pesée, avec le poids s'il est dit.
struct MePeserIntent: AppIntent {
    static let title: LocalizedStringResource = "Me peser"
    static let description = IntentDescription("Ouvre la pesée du jour.")
    static let openAppWhenRun = true
    @Parameter(title: "Poids en kg") var kg: Double?
    static var parameterSummary: some ParameterSummary { Summary("Noter ma pesée") { \.$kg } }
    init() {}

    @MainActor func perform() async throws -> some IntentResult {
        ActionsRapides.partage.poidsDit = kg
        ActionsRapides.partage.demandee = .peser
        return .result()
    }
}

/// « Démarre ma séance dans Askēsis » : la séance en cours, sinon le choix de la séance.
struct FaireSeanceIntent: AppIntent {
    static let title: LocalizedStringResource = "Faire ma séance"
    static let description = IntentDescription("Ouvre ta séance en cours, ou le choix de ta prochaine séance.")
    static let openAppWhenRun = true
    init() {}

    @MainActor func perform() async throws -> some IntentResult {
        ActionsRapides.partage.demandee = .seance
        return .result()
    }
}

struct RaccourcisAskesis: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NoterEauIntent(), phrases: ["Ajoute de l'eau dans \(.applicationName)", "Note de l'eau dans \(.applicationName)", "J'ai bu un verre d'eau \(.applicationName)"],
                    shortTitle: "Boire 250 ml", systemImageName: "drop.fill")
        AppShortcut(intent: ResteIntent(), phrases: ["Qu'est-ce qu'il me reste à manger dans \(.applicationName)", "Combien de calories il me reste dans \(.applicationName)"],
                    shortTitle: "Ce qu'il me reste", systemImageName: "fork.knife")
        AppShortcut(intent: MePeserIntent(), phrases: ["Me peser dans \(.applicationName)", "Note mon poids dans \(.applicationName)"],
                    shortTitle: "Me peser", systemImageName: "scalemass")
        AppShortcut(intent: FaireSeanceIntent(), phrases: ["Démarre ma séance dans \(.applicationName)", "Lance ma séance dans \(.applicationName)"],
                    shortTitle: "Ma séance", systemImageName: "dumbbell")
    }
}
