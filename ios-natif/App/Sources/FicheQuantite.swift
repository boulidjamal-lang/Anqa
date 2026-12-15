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
                            .font(.system(size: 34, weight: .black, design: .rounded))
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
                    // Les quatre tuiles pastel d'Olive : elles suivent ce qui est tapé.
                    HStack(spacing: 8) {
                        valeur("kcal", fiche.apercu?.kcal, "", .beurre)
                        valeur("protéines", fiche.apercu?.p, "g", .peche)
                        valeur("glucides", fiche.apercu?.c, "g", .ciel)
                        valeur("lipides", fiche.apercu?.f, "g", .lavande)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                    .listRowBackground(Color.clear)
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

    private func valeur(_ nom: String, _ x: Double?, _ unite: String, _ pastel: Pastel) -> some View {
        VStack(spacing: 2) {
            Text(x.map { ModeleRepas.nombre($0) + (unite.isEmpty ? "" : "\u{a0}" + unite) } ?? "—")
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundStyle(Theme.encre)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(nom)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(pastel.texte)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .tuilePastel(pastel, rayon: 18)
        .accessibilityElement(children: .combine)
    }
}
