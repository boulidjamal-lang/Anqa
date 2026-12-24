import Foundation
import OSLog
import UIKit
import UserNotifications
import AskesisCoeur

/// Les notifications de l'app par le centre de notifications de l'iPhone : programmées d'avance, elles sonnent même
/// écran verrouillé. App ouverte et active, seule la fin d'un repos se montre, et seulement hors de la séance (dedans, l'écran
/// sonne et vibre lui-même) ; un rappel du jour ne s'affiche pas.
///
/// Un seul pour toute l'app, créé dès le lancement (`AskesisApp.init`) : iOS donne la notification touchée à ce délégué-là, et
/// seulement s'il est en place avant la fin du lancement.
final class CentreNotifications: NSObject, CentreDeRappels, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let partage = CentreNotifications()

    private let centre = UNUserNotificationCenter.current()
    /// Dans le journal de l'iPhone : ce qui est programmé, retiré, refusé ou tu, par numéro (rien de personnel). C'est là
    /// qu'une notification manquante s'explique.
    private let journal = Logger(subsystem: "com.jambou.askesis", category: "notifications")
    /// La séance en cours occupe l'écran.
    @MainActor var seanceALEcran = false
    /// Appelée quand on touche une notification, avec ce qu'elle rappelle (« repos », « pause », « pesee »…). Un toucher qui
    /// lance l'app arrive avant que le compte ne soit prêt : il l'attend.
    @MainActor var reception: (@MainActor (String) -> Void)? {
        didSet {
            guard let reception, let rappel = toucheeEnAttente else { return }
            toucheeEnAttente = nil
            reception(rappel)
        }
    }
    @MainActor private var toucheeEnAttente: String?

    private override init() {
        super.init()
        centre.delegate = self
    }

    func autorisation() async -> Rappels.Autorisation {
        switch await centre.notificationSettings().authorizationStatus {
        case .notDetermined: return .inconnue
        case .denied: return .refusee
        default: return .accordee
        }
    }

    func demander() async -> Bool {
        let oui = (try? await centre.requestAuthorization(options: [.alert, .sound])) ?? false
        journal.notice("autorisation : \(oui)")
        return oui
    }

    /// Retire aussi celles déjà arrivées : une fin de repos passée ne traîne pas sur l'écran verrouillé.
    func annuler(_ ids: [Int]) async {
        let numeros = ids.map(String.init)
        centre.removePendingNotificationRequests(withIdentifiers: numeros)
        centre.removeDeliveredNotifications(withIdentifiers: numeros)
        journal.notice("retirées : \(numeros.joined(separator: " "), privacy: .public)")
    }

    func programmer(_ rappels: [Rappels.Prevu]) async {
        for r in rappels {
            let contenu = UNMutableNotificationContent()
            contenu.title = r.titre
            contenu.body = r.texte
            contenu.userInfo = r.extra
            contenu.sound = r.son.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
            if r.extra["rappel"] == nil {
                contenu.userInfo["rappel"] = Self.repos
                // Une minuterie : elle passe tout de suite, même en mode Concentration (« Notifications urgentes »), et n'attend
                // pas le résumé programmé.
                contenu.interruptionLevel = .timeSensitive
            }
            let date = Date(timeIntervalSince1970: r.quand / 1000)
            let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let demande = UNNotificationRequest(identifier: String(r.id), content: contenu, trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: false))
            do {
                try await centre.add(demande)
                journal.notice("programmée : \(r.id) dans \(date.timeIntervalSinceNow, format: .fixed(precision: 1)) s")
            } catch {
                journal.error("refusée : \(r.id), \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
            }
        }
    }

    /// Ce que porte la fin d'un repos (les autres ont chacune leur « rappel »).
    static let repos = "repos"

    private static func rappel(_ notification: UNNotification) -> String {
        notification.request.content.userInfo["rappel"] as? String ?? repos
    }

    // Les deux réponses à iOS se font sur le fil principal. Leur version « async » répondait d'un autre fil : iOS fermait l'app
    // à l'instant où l'on touchait une notification (« Call must be made on main thread »).

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let repos = Self.rappel(notification) == Self.repos, id = notification.request.identifier
        surLeFilPrincipal {
            // iOS demande aussi quand l'écran se verrouille juste comme le repos finit : l'app n'est plus active et ne sonnera
            // pas. Taire la notification parce que la séance était à l'écran, c'était un repos fini en silence.
            let etat = UIApplication.shared.applicationState
            let options: UNNotificationPresentationOptions = etat != .active ? [.banner, .list, .sound] : repos && !self.seanceALEcran ? [.banner, .sound] : []
            self.journal.notice("app ouverte : \(id, privacy: .public) \(options.isEmpty ? "tue" : "montrée", privacy: .public), état \(etat.rawValue)")
            completionHandler(options)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let rappel = Self.rappel(response.notification)
        surLeFilPrincipal {
            if let reception = self.reception { reception(rappel) } else { self.toucheeEnAttente = rappel }
            completionHandler()
        }
    }

    private func surLeFilPrincipal(_ faire: @escaping @MainActor () -> Void) {
        if Thread.isMainThread { MainActor.assumeIsolated { faire() } } else { Task { @MainActor in faire() } }
    }
}
