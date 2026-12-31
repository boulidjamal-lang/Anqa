import SwiftUI
import AskesisCoeur

/// La saisie détaillée d'un aliment, par-dessus la feuille d'ajout : son nom, sa quantité, ses valeurs pour 100 g.
/// Elle s'ouvre vide (« Saisir à la main ») ou remplie d'un aliment connu (« Modifier les valeurs »).
struct AjoutManuel: View {
    /// Le repas visé, en toutes lettres (« Déjeuner »).
    let repas: String
    /// Note la saisie ; rend `nil` si c'est fait, sinon ce qui manque.
    let noter: (Repas.Saisie) -> String?
    @State private var saisie: Repas.Saisie
    @State private var erreur: String?
    @State private var details = false
    @State private var sansCalories = false
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @FocusState private var nomActif: Bool

    /// La saisie à l'ouverture : tant qu'elle n'a pas changé, il n'y a rien à perdre.
    private let depart: Repas.Saisie

    init(depart: Repas.Saisie, repas: String, noter: @escaping (Repas.Saisie) -> String?) {
        self.depart = depart
        self.repas = repas
        self.noter = noter
        _saisie = State(initialValue: depart)
    }

    /// Ce qui sera noté, calculé au fil de la saisie.
    private var apercu: String? {
        guard let aliment = Repas.alimentManuel(saisie) else { return nil }
        func valeur(_ cle: String) -> String { ModeleRepas.nombre(aliment[cle]?.nombreOuZero ?? 0) }
        return "\(valeur("kcal")) kcal · protéines\u{a0}\(valeur("p"))\u{a0}g · glucides\u{a0}\(valeur("c"))\u{a0}g · lipides\u{a0}\(valeur("f"))\u{a0}g"
    }

    var body: some View {
        Form {
            Section("Aliment") {
                TextField("Nom", text: $saisie.nom)
                    .focused($nomActif)
                HStack {
                    TextField("Quantité", text: $saisie.quantite)
                        .keyboardType(.decimalPad)
                    Picker("Unité", selection: $saisie.unite) {
                        Text("g").tag("g")
                        Text("ml").tag("ml")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 110)
                }
            }
            Section("Pour 100 g") {
                ChampNombre(nom: "Calories", unite: "kcal", texte: $saisie.kcal100)
                ChampNombre(nom: "Protéines", unite: "g", texte: $saisie.proteines100)
                ChampNombre(nom: "Glucides", unite: "g", texte: $saisie.glucides100)
                ChampNombre(nom: "Lipides", unite: "g", texte: $saisie.lipides100)
            }
            Section {
                DisclosureGroup("Fibres, sucres, sel, gras saturés", isExpanded: $details) {
                    ChampNombre(nom: "Fibres", unite: "g", texte: $saisie.fibres100)
                    ChampNombre(nom: "Sucres", unite: "g", texte: $saisie.sucres100)
                    ChampNombre(nom: "Sel", unite: "g", texte: $saisie.sel100)
                    ChampNombre(nom: "Gras saturés", unite: "g", texte: $saisie.grasSatures100)
                }
            } footer: {
                Text("Facultatif : seulement ce que tu connais.")
            }
            if let apercu {
                Section("Ce qui sera noté · \(repas)") {
                    Text(apercu).font(.subheadline).monospacedDigit()
                }
            }
            if saisie.code.estVraiJS {
                Section {
                    LabeledContent("Code-barres", value: saisie.code.chaineJS)
                    Button("Détacher le code-barres") { saisie.code = "" }
                }
            }
            if let erreur {
                Section {
                    Label(erreur, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.alerte)
                }
            }
        }
        .navigationTitle("Ajouter à la main")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Ajouter", action: valider).fontWeight(.semibold)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .confirmationDialog("Aucune calorie renseignée pour cet aliment. L'ajouter quand même à 0 kcal ?", isPresented: $sansCalories, titleVisibility: .visible) {
            Button("Ajouter à 0 kcal") { enregistrer() }
            Button("Annuler", role: .cancel) {}
        }
        // Une saisie vide : le nom d'abord, le clavier s'ouvre dessus.
        .onAppear {
            if saisie.nom.isEmpty && demonstration == nil { nomActif = true }
        }
        .gardeLaSaisie(saisie != depart)
    }

    private func valider() {
        guard Repas.alimentManuel(saisie) != nil else {
            erreur = "Renseigne un nom et une quantité."
            return
        }
        // Un aliment à 0 kcal est presque toujours une saisie ratée, pas une intention.
        if Repas.sansCalories(saisie) {
            sansCalories = true
            return
        }
        enregistrer()
    }

    private func enregistrer() {
        erreur = noter(saisie)
        if erreur == nil { fermer() }
    }
}

/// Un nombre à taper, avec son nom à gauche et son unité à droite.
struct ChampNombre: View {
    let nom: String
    let unite: String
    @Binding var texte: String

    var body: some View {
        HStack {
            Text(nom)
            Spacer()
            TextField("0", text: $texte)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 110)
                .accessibilityLabel(nom)
            Text(unite).foregroundStyle(Theme.gris).frame(width: 34, alignment: .leading)
        }
    }
}
