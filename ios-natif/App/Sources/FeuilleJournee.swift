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
                        HStack(alignment: .center, spacing: 8) {
                            TuileIcone(symbole: FeuilleJournee.icone(ligne.libelle), taille: 28)
                                .padding(.trailing, 4)
                            Text(ligne.libelle.replacingOccurrences(of: " %", with: "\u{a0}%"))
                            Spacer(minLength: 0)
                            Text(ligne.valeur).monospacedDigit().foregroundStyle(ligne.total ? Theme.encre : Theme.gris)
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
                // Une séance supprimée avant que ses calories ne partent avec elle : à retirer d'un toucher.
                if !modele.sportsOrphelins.isEmpty {
                    Section {
                        ForEach(modele.sportsOrphelins) { sport in
                            HStack(spacing: 12) {
                                TuileIcone(symbole: "dumbbell.fill", taille: 28)
                                Text(sport.nom)
                                Spacer(minLength: 12)
                                Button("Ne plus compter") { withAnimation(.snappy) { modele.retirer(sport) } }
                                    .buttonStyle(.borderless)
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    } footer: {
                        Text("Séance supprimée de ton historique, mais encore comptée dans la dépense de ce jour.")
                    }
                }
                Section {
                    HStack(spacing: 12) {
                        TuileIcone(symbole: "drop.fill", ton: .eau, taille: 28)
                        Text(modele.detail.eau.libelle)
                        Spacer(minLength: 12)
                        Text(modele.detail.eau.valeur).monospacedDigit().foregroundStyle(Theme.gris)
                    }
                    .accessibilityElement(children: .combine)
                }
                // Fibres, sucres et sel du jour, chacun avec son repère, et d'où viennent ces chiffres.
                if let nutri = modele.detailNutri {
                    Section {
                        ForEach(nutri.lignes) { ligne in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ligne.libelle)
                                    Text(ligne.repere.prefix(1).uppercased() + ligne.repere.dropFirst()).font(.caption).foregroundStyle(Theme.gris)
                                }
                                Spacer(minLength: 12)
                                Text(ligne.valeur)
                                    .monospacedDigit()
                                    .foregroundStyle(ligne.etat == "depasse" ? Theme.alerte : ligne.etat == "manque" ? Theme.attention : Theme.gris)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Fibres, sucres et sel")
                    } footer: {
                        Text(nutri.source.prefix(1).uppercased() + nutri.source.dropFirst() + ".")
                    }
                }
                if application.iaPourTexte {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Un bilan de ta nutrition et de ton activité ce jour-là, séance comprise.")
                                .font(.footnote)
                                .foregroundStyle(Theme.gris)
                            Button {
                                Task { await modele.analyserJour() }
                            } label: {
                                Label("Analyser ma journée", systemImage: "sparkles")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(BoutonOlive())
                            .disabled(modele.analyseJour == .enCours)
                            switch modele.analyseJour {
                            case .repos:
                                EmptyView()
                            case .enCours:
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("Analyse en cours…").font(.footnote).foregroundStyle(Theme.gris)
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
                                Text(explication.texte).font(.footnote).foregroundStyle(Theme.gris)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    NavigationLink("Les études derrière ces calculs") { PageSources() }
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
    /// L'icône de chaque ligne de la dépense, d'après son libellé.
    static func icone(_ libelle: String) -> String {
        if libelle.hasPrefix("Métabolisme") || libelle.hasPrefix("Ramené") { return "flame.fill" }
        if libelle.hasPrefix("Vie courante") { return "figure.stand" }
        if libelle.hasPrefix("Pas") { return "figure.walk" }
        if libelle.hasPrefix("Séance") { return "dumbbell.fill" }
        if libelle.hasPrefix("Ajustement") { return "scalemass.fill" }
        if libelle.hasPrefix("Dépense") { return "bolt.fill" }
        if libelle.hasPrefix("Objectif") { return "target" }
        return "circle.fill"
    }
}
