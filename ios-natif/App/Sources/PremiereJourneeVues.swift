import SwiftUI
import AskesisCoeur

/// La première journée, guidée : sur Jour, Hector propose une seule chose à faire, dit à quoi elle sert, et y mène. Elle se range avec
/// la croix, et se reprend dans Mon profil › Affichage et aide.
struct CartePremiereJournee: View {
    let prochaine: PremiersPas.Prochaine?
    let faire: (String) -> Void
    let ranger: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 11) {
                Olive(humeur: .joyeuse, taille: 54, immobile: true).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(prochaine.map { "Ta première journée · \($0.rang) sur \($0.total)" } ?? "Ta première journée")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.gris)
                    Text(prochaine?.titre ?? "Bravo, c'est parti !")
                        .font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(Theme.encre)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Button(action: ranger) {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.gris).toucherLarge(10)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ranger la première journée")
            }
            Text(prochaine?.pourquoi ?? "Tu connais l'essentiel. Le reste est dans « Comment marche cet écran », en bas de chaque page.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.encre)
                .fixedSize(horizontal: false, vertical: true)
            Button { if let p = prochaine { faire(p.cle) } else { ranger() } } label: {
                Text(prochaine?.bouton ?? "Merci, Hector").frame(maxWidth: .infinity, minHeight: 24)
            }
            .buttonStyle(BoutonOlive())
            .padding(.bottom, 4)
        }
        .padding(16)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.encre.opacity(0.1), lineWidth: 1) }
        .shadow(color: .black.opacity(0.22), radius: 18, y: 6)
        .accessibilityElement(children: .contain)
    }
}
