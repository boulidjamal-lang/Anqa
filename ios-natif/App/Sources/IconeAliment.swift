import SwiftUI
import AskesisCoeur

/// L'icône d'un aliment (celle choisie pour ce nom, sinon celle que son nom suggère) dans une pastille.
struct PuceAliment: View {
    let nom: String
    var taille: CGFloat = 34
    /// La couleur de sa macro dominante, qui teinte le fond (`--teinte`) ; `nil` : un gris neutre.
    var teinte: Color? = nil
    @Environment(Application.self) private var application

    var body: some View {
        Text(IconesAliments.de(nom, profil: application.depot?.coffre.profil ?? [:]))
            .font(.system(size: taille * 0.52))
            .frame(width: taille, height: taille)
            .background(teinte.map { $0.opacity(0.16) } ?? Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: taille * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Un aliment dont on choisit l'icône.
struct IconeOuverte: Identifiable {
    let nom: String
    var id: String { nom }
}

/// Toutes les icônes, plus la proposition automatique : celle qu'on touche est retenue pour ce nom, partout dans l'appli.
struct FeuilleIconeAliment: View {
    let ouverte: IconeOuverte
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer

    var body: some View {
        let profil = application.depot?.coffre.profil ?? [:]
        let actuelle = IconesAliments.de(ouverte.nom, profil: profil)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("**\(ouverte.nom)** — retenue pour cet aliment, partout dans l'appli.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(IconesAliments.choix, id: \.self) { icone in
                            Button {
                                application.depot?.choisirIconeAliment(ouverte.nom, icone)
                                fermer()
                            } label: {
                                Text(icone)
                                    .font(.system(size: 28))
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .background(icone == actuelle ? Theme.accent.opacity(0.2) : Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(icone == actuelle ? Theme.accent : Color.clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(icone)
                            .accessibilityAddTraits(icone == actuelle ? .isSelected : [])
                        }
                    }
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Icône de l'aliment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
        }
        .presentationDetents([.medium, .large])
    }
}
