import Foundation
import UserNotifications
import AskesisCoeur

/// Les notifications de l'app par le centre de notifications de l'iPhone : programmées d'avance, elles sonnent même
/// écran verrouillé. App ouverte, elles ne s'affichent pas (le bip et la vibration de l'écran suffisent).
final class CentreNotifications: NSObject, CentreDeRappels, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let centre = UNUserNotificationCenter.current()
    /// Appelée quand on touche une notification : ce qu'elle porte (`rappel`, `date`).
    var reception: (@MainActor @Sendable ([String: String]) -> Void)?

    override init() {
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
        (try? await centre.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func annuler(_ ids: [Int]) async {
        centre.removePendingNotificationRequests(withIdentifiers: ids.map(String.init))
    }

    func programmer(_ rappels: [Rappels.Prevu]) async {
        for r in rappels {
            let contenu = UNMutableNotificationContent()
            contenu.title = r.titre
            contenu.body = r.texte
            contenu.userInfo = r.extra
            contenu.sound = r.son.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
            let date = Date(timeIntervalSince1970: r.quand / 1000)
            let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let demande = UNNotificationRequest(identifier: String(r.id), content: contenu, trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: false))
            try? await centre.add(demande)
        }
    }

    // App ouverte : rien ne s'affiche.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [] }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo.reduce(into: [String: String]()) { if let k = $1.key as? String, let v = $1.value as? String { $0[k] = v } }
        let suite = reception
        await MainActor.run { suite?(info) }
    }
}
