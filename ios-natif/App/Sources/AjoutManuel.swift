import SwiftUI
import AskesisCoeur

/// Noter un aliment à la main : son nom, sa quantité, ses valeurs pour 100 g.
struct AjoutManuel: View {
    let modele: ModeleRepas
    @State var repas: String
    @State private var saisie = Repas.Saisie()
    @State private var erreur: String?
    @State private var details = false
    @Environment(\.dismiss) private var fermer
    @Environment(\.ecranDeDemonstration) private var demonstration
    @FocusState private var nomActif: Bool

    /// Ce qui sera noté, calculé au fil de la saisie.
    private var apercu: String? {
        guard let aliment = Repas.alimentManuel(saisie) else { return nil }
        func valeur(_ cle: String) -> String { ModeleRepas.nombre(aliment[cle]?.nombreOuZero ?? 0) }
        return "\(valeur("kcal")) kcal · protéines \(valeur("p")) g · glucides \(valeur("c")) g · lipides \(valeur("f")) g"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Repas", selection: $repas) {
                        ForEach(Repas.ordre, id: \.self) { id in
                            Text(Repas.libelles[id] ?? id).tag(id)
                        }
                    }
                }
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
                    Section("Ce qui sera noté") {
                        Text(apercu).font(.subheadline).monospacedDigit()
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
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { fermer() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        erreur = modele.noter(saisie, repas: repas)
                        if erreur == nil { fermer() }
                    }
                    .fontWeight(.semibold)
                }
            }
            // Le nom d'abord : le clavier s'ouvre dessus (sauf pour les captures, où il cacherait la feuille).
            .onAppear {
                if demonstration == nil { nomActif = true } else {
                    saisie.nom = "Yaourt à la grecque"
                    saisie.quantite = "150"
                    saisie.kcal100 = "97"
                    saisie.proteines100 = "9"
                    saisie.glucides100 = "3,9"
                    saisie.lipides100 = "5"
                }
            }
        }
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
            Text(unite).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
        }
    }
}
