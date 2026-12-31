import SwiftUI
import AskesisCoeur

/// « D'où viennent les calculs » : l'étude ou la table derrière chaque chiffre de santé, et son lien.
struct PageSources: View {
    var body: some View {
        List {
            Section {
                Text(EtudesSante.avertissement).font(.subheadline)
            }
            ForEach(EtudesSante.sections, id: \.titre) { section in
                Section(section.titre) {
                    ForEach(section.etudes) { etude in ligne(etude) }
                }
            }
        }
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func ligne(_ etude: EtudeSante) -> some View {
        if let lien = URL(string: etude.lien) {
            Link(destination: lien) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(etude.sujet).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.encre)
                        Text(etude.usage).font(.footnote).foregroundStyle(Theme.gris)
                        Text(etude.reference).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).accessibilityHidden(true)
                }
            }
            .accessibilityHint("Ouvre la page de l'étude")
        }
    }
}
