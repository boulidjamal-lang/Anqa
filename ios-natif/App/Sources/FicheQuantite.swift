import SwiftUI
import AskesisCoeur

/// La quantité d'un aliment déjà noté, à modifier : le nombre, l'unité (g ou ml), et ce que l'aliment vaudra — ses
/// calories et ses macros suivent ce qui est tapé. Une quantité hors de l'ordinaire (2 000 g de flocons) est
/// enregistrée, puis la question est posée ici même : la garder, ou revenir à celle d'avant et corriger.
struct FicheQuantite: View {
    let modele: ModeleRepas
    @State private var fiche: EditionQuantite
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @FocusState private var actif: Bool

    init(fiche: EditionQuantite, modele: ModeleRepas) {
        self.modele = modele
        _fiche = State(initialValue: fiche)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Quantité") {
                    HStack {
                        TextField("Quantité", text: $fiche.champ)
                            .keyboardType(.decimalPad)
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                            .focused($actif)
                        Picker("Unité", selection: Binding(get: { fiche.unite }, set: { fiche.choisirUnite($0) })) {
                            Text("g").tag("g")
                            Text("ml").tag("ml")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 110)
                    }
                }
                Section {
                    valeur("Calories", fiche.apercu?.kcal, "kcal", Theme.accent)
                    valeur("Protéines", fiche.apercu?.p, "g", Theme.proteines)
                    valeur("Glucides", fiche.apercu?.c, "g", Theme.glucides)
                    valeur("Lipides", fiche.apercu?.f, "g", Theme.lipides)
                }
            }
            .navigationTitle(fiche.nom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { fermer() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        // Hors de l'ordinaire : la fiche reste ouverte le temps de la question.
                        if modele.changerQuantite(fiche), modele.question == nil { fermer() }
                    }
                    .fontWeight(.semibold)
                    .disabled(fiche.quantite == nil)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .alert("Valeur inhabituelle", isPresented: Binding(get: { modele.question != nil }, set: { _ in })) {
                Button("Garder") {
                    modele.repondre(garder: true)
                    fermer()
                }
                Button(modele.question?.refus ?? "Annuler", role: .cancel) { modele.repondre(garder: false) }
            } message: {
                Text(modele.question?.texte ?? "")
            }
            .onAppear {
                if demonstration == nil { actif = true }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func valeur(_ nom: String, _ x: Double?, _ unite: String, _ couleur: Color) -> some View {
        HStack(spacing: 10) {
            Circle().fill(couleur).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(nom)
            Spacer()
            Text(x.map { ModeleRepas.nombre($0) + "\u{a0}" + unite } ?? "—")
                .fontWeight(.semibold)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
    }
}
