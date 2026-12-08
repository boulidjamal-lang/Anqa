import SwiftUI
import AskesisCoeur

/// « Ta journée » : d'où vient l'objectif du jour — la dépense estimée ligne par ligne, l'objectif qui en découle,
/// l'eau à boire, ce que la balance y a changé, et ce que chaque ligne veut dire.
struct FeuilleJournee: View {
    let modele: ModeleRepas
    @State private var explications = false
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(modele.detail.lignes) { ligne in
                        HStack(alignment: .firstTextBaseline) {
                            Text(ligne.libelle)
                            Spacer(minLength: 12)
                            Text(ligne.valeur).monospacedDigit().foregroundStyle(ligne.total ? Color.primary : Color.secondary)
                        }
                        .fontWeight(ligne.total ? .semibold : .regular)
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Dépense estimée · \(modele.titre.lowercased())")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        if let note = modele.detail.note { Text(note) }
                        if !modele.detail.notePoids.isEmpty { Text(modele.detail.notePoids) }
                    }
                }
                Section {
                    HStack {
                        Label(modele.detail.eau.libelle, systemImage: "drop")
                        Spacer(minLength: 12)
                        Text(modele.detail.eau.valeur).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Section {
                    DisclosureGroup("D'où viennent ces chiffres ?", isExpanded: $explications) {
                        ForEach(DetailDepense.explications, id: \.titre) { explication in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(explication.titre).font(.subheadline.weight(.semibold))
                                Text(explication.texte).font(.footnote).foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("Ta journée")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { fermer() }.fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
    }
}
