import SwiftUI
import UIKit
import ActivityKit
import AudioToolbox
import UserNotifications
import AskesisCoeur

/// Ce que les Réglages de l'iPhone laissent passer pour Askēsis, relu à chaque retour dans l'app : notifications, écran
/// verrouillé, son, résumé programmé, activités en direct. L'app dit ce qui est coupé là où on l'attend, au lieu de se taire.
@MainActor
@Observable
final class SuiviNotifications {
    static let partage = SuiviNotifications()

    private(set) var etat = EtatNotifications()
    /// Pourquoi l'iPhone a refusé d'afficher la séance sur l'écran verrouillé, la dernière fois ; `nil` si elle s'affiche.
    var refusActivite: String?
    /// Pour les captures : un état choisi, que rien ne relit.
    @ObservationIgnored private var fige = false

    func figer(_ etat: EtatNotifications) {
        fige = true
        self.etat = etat
    }

    func relire() async {
        guard !fige else { return }
        let centre = UNUserNotificationCenter.current()
        let r = await centre.notificationSettings()
        let autorisation: Rappels.Autorisation = r.authorizationStatus == .notDetermined ? .inconnue : (r.authorizationStatus == .denied ? .refusee : .accordee)
        let nouveau = EtatNotifications(autorisation: autorisation, ecranVerrouille: r.lockScreenSetting != .disabled, son: r.soundSetting != .disabled,
                                        resume: r.scheduledDeliverySetting == .enabled && r.timeSensitiveSetting != .enabled,
                                        activites: ActivityAuthorizationInfo().areActivitiesEnabled)
        if nouveau != etat { etat = nouveau }
        // Tout passe : si quelque chose est coupé plus tard, l'avertissement de la séance se remontre, même fermé d'une croix.
        if nouveau.alerteSeance == nil { UserDefaults.standard.removeObject(forKey: BandeauNotifications.cleVu) }
    }

    /// Les réglages d'Askēsis dans l'app Réglages : la page de ses notifications, ou la page entière (les activités en direct y sont).
    func ouvrirReglages() {
        let adresse = etat.reposOK ? UIApplication.openSettingsURLString : UIApplication.openNotificationSettingsURLString
        if let url = URL(string: adresse) { UIApplication.shared.open(url) }
    }
}

/// Le son de la fin d'un repos quand la séance est à l'écran : le même que celui de la notification. Il suit le bouton
/// silencieux et se pose par-dessus la musique sans la couper.
@MainActor
enum SonFinDeRepos {
    private static let numero: SystemSoundID = {
        var numero: SystemSoundID = 0
        if let url = Bundle.main.url(forResource: "fin-repos", withExtension: "wav") { AudioServicesCreateSystemSoundID(url as CFURL, &numero) }
        return numero
    }()

    /// App en arrière-plan, ou recouverte (écran qui se verrouille, centre de contrôle) : la notification sonne déjà, sauf si
    /// l'iPhone la coupe.
    static func jouer() {
        let etat = UIApplication.shared.applicationState
        guard numero != 0, etat == .active || (etat == .inactive && !SuiviNotifications.partage.etat.reposOK) else { return }
        AudioServicesPlaySystemSound(numero)
    }
}

/// En haut de la séance : ce que l'iPhone coupe (fin des repos, séance sur l'écran verrouillé), le bouton qui ouvre ses
/// réglages, et une croix. Fermé, il ne revient que si autre chose est coupé.
struct BandeauNotifications: View {
    static let cleVu = "notifications_coupees_vu"
    @AppStorage(BandeauNotifications.cleVu) private var vu = ""
    private var suivi: SuiviNotifications { .partage }

    var body: some View {
        if let alerte = suivi.etat.alerteSeance, alerte != vu {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.attention)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 8) {
                    Text(alerte)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.encre)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Ouvrir les réglages de l'iPhone") { suivi.ouvrirReglages() }
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.accent)
                        .toucherLarge(8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button { withAnimation(.snappy) { vu = alerte } } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Theme.gris).toucherLarge()
                }
                .accessibilityLabel("Fermer cet avertissement")
            }
            .buttonStyle(.plain)
            .padding(14)
            .carteOlive()
        }
    }
}

/// « Écran verrouillé » dans les réglages musculation : la fin des repos et la séance en direct passent-elles ? Et un essai.
struct SectionEcranVerrouille: View {
    @State private var essai = false
    private var suivi: SuiviNotifications { .partage }

    var body: some View {
        let etat = suivi.etat
        Section {
            ligne("bell.fill", "Fins de repos", etat.texteRepos, ok: etat.reposOK)
            ligne("lock.iphone", "Séance en direct", suivi.refusActivite ?? etat.texteActivites, ok: etat.activites && suivi.refusActivite == nil)
            if etat.autorisation == .inconnue {
                Button("Autoriser les notifications") {
                    Task {
                        _ = await CentreNotifications.partage.demander()
                        await suivi.relire()
                    }
                }
            } else if !etat.reposOK || !etat.activites {
                Button("Ouvrir les réglages de l'iPhone") { suivi.ouvrirReglages() }
            }
            if etat.autorisation == .accordee {
                Button(essai ? "Verrouille ton iPhone, elle arrive…" : "Essayer une fin de repos") {
                    essai = true
                    Task {
                        let quand = Date().addingTimeInterval(6).timeIntervalSince1970 * 1000
                        await CentreNotifications.partage.programmer([Rappels.Prevu(id: Rappels.idEssai, titre: "Repos terminé", texte: "C'est un essai : à la fin de tes repos, ça sonnera comme ça.",
                                                                                    quand: quand, son: Rappels.sonFinDeRepos)])
                        try? await Task.sleep(for: .seconds(7))
                        essai = false
                    }
                }
                .disabled(essai)
            }
        } header: {
            Text("Écran verrouillé")
        } footer: {
            Text("L'iPhone sonne à la fin de chaque repos, et ta séance reste affichée sur l'écran verrouillé avec ses boutons.")
        }
        .task { await suivi.relire() }
    }

    private func ligne(_ symbole: String, _ titre: String, _ precision: String, ok: Bool) -> some View {
        HStack {
            LibelleReglage(symbole: symbole, titre: titre, precision: precision)
            Spacer(minLength: 8)
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(ok ? Theme.olive : Theme.attention)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
