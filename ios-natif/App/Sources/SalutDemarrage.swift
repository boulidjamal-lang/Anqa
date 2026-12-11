import SwiftUI
import AskesisCoeur

/// L'en-tête de Repas : le logo, la date et la photo de profil à droite (elle ouvre le profil), toujours là. « Bonjour » ou
/// « Bonsoir » et le nom d'utilisateur ne s'y lisent qu'au démarrage de l'app (`majSalut`), puis s'effacent.
struct SalutDemarrage: View {
    @Environment(Application.self) private var application
    @Environment(\.colorScheme) private var apparence
    /// Le salut est encore affiché (quelques secondes après le démarrage).
    let bonjour: Bool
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
                Text(Salut.date(maintenant))
                    .font(bonjour ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if bonjour {
                    Text(Salut.bonjour(maintenant, pseudo: application.pseudo))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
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
