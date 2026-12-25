import SwiftUI
import AskesisCoeur

/// Créer son propre exercice, ou modifier le sien : son nom, ses muscles, son matériel, ce qu'on note pour ses séries,
/// et le lien d'une photo.
struct FeuilleExercicePerso: View {
    let modele: ModeleSeance
    @State var exercice: ModeleSeance.ExercicePerso
    @Environment(\.dismiss) private var fermer
    @State private var refus: String?
    @State private var depart: ModeleSeance.ExercicePerso?
    @FocusState private var nomActif: Bool

    private var nouveau: Bool { exercice.id == nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom de l'exercice") {
                    TextField("ex : Tirage maison", text: $exercice.nom)
                        .focused($nomActif)
                        .submitLabel(.done)
                }
                Section {
                    Picker("Muscle principal", selection: $exercice.groupe) {
                        ForEach(Bibliotheque.groupes.map { $0.cle }, id: \.self) { cle in
                            Text(Bibliotheque.nomGroupe(cle)).tag(cle)
                        }
                    }
                }
                Section {
                    Flux(espace: 8) {
                        ForEach(modele.secondairesProposes(exercice.groupe).map { $0.cle }, id: \.self) { cle in
                            secondaire(cle)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Muscles secondaires (facultatif)")
                } footer: {
                    Text("Ceux qui travaillent aussi : chacun compte pour une demi-série dans tes statistiques.")
                }
                Section {
                    Picker("Matériel", selection: $exercice.materiel) {
                        ForEach(Bibliotheque.materiels.map { $0.cle }, id: \.self) { cle in
                            Text(Bibliotheque.nomMateriel(cle)).tag(cle)
                        }
                    }
                    Picker("Chaque série se note en", selection: $exercice.auTemps) {
                        Text("Répétitions").tag(false)
                        Text("Temps (gainage, tenue, étirement, cardio)").tag(true)
                    }
                } footer: {
                    Text("Au poids du corps, aucune charge n'est demandée.")
                }
                Section("Lien d'une photo (facultatif)") {
                    TextField("https://…", text: $exercice.photo)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle(nouveau ? "Nouvel exercice" : "Modifier l'exercice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BoutonAnnuler()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(nouveau ? "Ajouter" : "Enregistrer") { enregistrer() }
                        .fontWeight(.semibold)
                }
            }
            .onChange(of: exercice.groupe) { _, principal in
                // Le nouveau muscle principal quitte les secondaires.
                exercice.secondaires.removeAll { $0 == principal }
            }
            .alert("Exercice", isPresented: Binding(get: { refus != nil }, set: { _ in refus = nil })) {
                Button("OK", role: .cancel) { refus = nil }
            } message: {
                Text(refus ?? "")
            }
        }
        .onAppear { if depart == nil { depart = exercice } }
        .gardeLaSaisie(depart.map { $0 != exercice } ?? false)
    }

    private func secondaire(_ cle: String) -> some View {
        let coche = exercice.secondaires.contains(cle)
        return Button {
            if coche { exercice.secondaires.removeAll { $0 == cle } } else { exercice.secondaires.append(cle) }
        } label: {
            Text(Bibliotheque.nomGroupe(cle))
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(coche ? Theme.surAccent : Theme.encre)
                .background(coche ? Theme.accent : Theme.creux, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(coche ? .isSelected : [])
    }

    private func enregistrer() {
        if let message = modele.enregistrer(exercice) {
            refus = message
        } else {
            fermer()
        }
    }
}
