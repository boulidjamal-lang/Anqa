import SwiftUI
import AskesisCoeur

/// « Ta journée » : d'où vient l'objectif du jour — la dépense estimée ligne par ligne, l'objectif qui en découle,
/// l'eau à boire, ce que la balance y a changé, et ce que chaque ligne veut dire.
struct FeuilleJournee: View {
    let modele: ModeleRepas
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var explications = false
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Section {
                    ForEach(modele.detail.lignes) { ligne in
                        HStack(alignment: .center, spacing: 12) {
                            let i = FeuilleJournee.icone(ligne.libelle)
                            TuileIcone(symbole: i.symbole, couleurs: i.couleurs, taille: 28)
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
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "drop.fill", couleurs: Degrade.cyan, taille: 28)
                        Text(modele.detail.eau.libelle)
                        Spacer(minLength: 12)
                        Text(modele.detail.eau.valeur).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                if application.iaPourTexte {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Un bilan de ta nutrition et de ton activité ce jour-là, séance comprise.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Button {
                                Task { await modele.analyserJour() }
                            } label: {
                                Label("Analyser ma journée", systemImage: "sparkles")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(modele.analyseJour == .enCours)
                            switch modele.analyseJour {
                            case .repos:
                                EmptyView()
                            case .enCours:
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("Analyse en cours…").font(.footnote).foregroundStyle(.secondary)
                                }
                            case .texte(let t):
                                SortieIA(texte: t)
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("Bilan de la journée")
                    }
                    .id("bilan-jour")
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
            .accordIA()
            .alerteIA(modele.alerteIA) { modele.oublierAlerteIA() }
            .task {
                // Pour les captures : l'analyse est lancée d'elle-même.
                guard demonstration == "analyse-journee" else { return }
                proxy.scrollTo("bilan-jour", anchor: .top)
                await modele.analyserJour()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { fermer() }.fontWeight(.semibold)
                }
            }
            }
        }
        .presentationDetents([.large])
    }
}

extension FeuilleJournee {
    /// La tuile de chaque ligne de la dépense, d'après son libellé.
    static func icone(_ libelle: String) -> (symbole: String, couleurs: [Color]) {
        if libelle.hasPrefix("Métabolisme") || libelle.hasPrefix("Ramené") { return ("flame.fill", Degrade.orange) }
        if libelle.hasPrefix("Vie courante") { return ("figure.stand", Degrade.cyan) }
        if libelle.hasPrefix("Pas") { return ("figure.walk", Degrade.vert) }
        if libelle.hasPrefix("Séance") { return ("dumbbell.fill", Degrade.teal) }
        if libelle.hasPrefix("Ajustement") { return ("scalemass.fill", Degrade.bleu) }
        if libelle.hasPrefix("Dépense") { return ("bolt.fill", Degrade.rose) }
        if libelle.hasPrefix("Objectif") { return ("target", Degrade.vert) }
        return ("circle.fill", Degrade.gris)
    }
}
