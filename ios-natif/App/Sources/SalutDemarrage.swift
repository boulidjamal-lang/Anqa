import SwiftUI
import AskesisCoeur

/// L'en-tête d'accueil de Repas, seulement au démarrage de l'app (`majSalut`) : le logo, la date, « Bonjour » ou « Bonsoir » et le nom
/// d'utilisateur, la photo de profil à droite (elle ouvre le profil). Il se replie tout seul après quelques secondes.
struct SalutDemarrage: View {
    @Environment(Application.self) private var application
    @Environment(\.colorScheme) private var apparence
    let profil: () -> Void

    var body: some View {
        let maintenant = application.maintenant
        HStack(spacing: 12) {
            Image("LogoT")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 32)
                .foregroundStyle(.primary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(Salut.date(maintenant)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(Salut.bonjour(maintenant, pseudo: application.pseudo))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            Button(action: profil) {
                BulleGymbro(pseudo: application.pseudo ?? "?", taille: 44, avatar: application.profilSocial?.avatar, cadre: application.cadreChoisi())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mon profil")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }
}
