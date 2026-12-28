import SwiftUI
import AskesisCoeur

/// Le + de la barre, dans Progrès : se peser, importer les pesées de la balance Withings, noter ses mensurations, ou demander à
/// Hector d'analyser la période (dans sa conversation). L'import se fait ici, et dit ce qu'il a trouvé ; le reste s'ouvre une fois cette feuille refermée.
struct FeuilleAjoutMesure: View {
    let peser: () -> Void
    let mesurer: () -> Void
    let analyser: () -> Void
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @State private var importEnCours = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Une nouvelle mesure") {
                    Button(action: peser) {
                        LibelleReglage(symbole: "scalemass.fill", titre: "Pesée", precision: "Ton poids du jour, idéalement le matin à jeun")
                    }
                    if application.withingsVisible {
                        Button(action: importer) {
                            HStack(spacing: 8) {
                                LibelleReglage(symbole: "square.and.arrow.down.fill", titre: "Importer de Withings",
                                               precision: application.withingsConnecte ? "Les pesées des 90 derniers jours de ta balance" : "Ta balance n'est pas encore reliée")
                                Spacer(minLength: 8)
                                if importEnCours { ProgressView() }
                            }
                        }
                        .disabled(importEnCours)
                    }
                    Button(action: mesurer) {
                        LibelleReglage(symbole: "ruler.fill", titre: "Mensurations", precision: "Taille, bras, cuisses… au mètre ruban")
                    }
                }
                if application.iaPourTexte {
                    Section("Un bilan avec Hector") {
                        Button(action: analyser) {
                            LibelleReglage(symbole: "bubble.left.and.bubble.right.fill", titre: "Analyser ma période", precision: "Tes repas, ton poids et tes séances ; vous en parlez ensuite")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Mesure ou bilan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } } }
            .alert("Balance Withings", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                // Ce qui vient d'arriver se lit dans Progrès.
                Button("OK", role: .cancel) { fermer() }
            } message: {
                Text(message ?? "")
            }
        }
        .presentationDetents([.fraction(0.64), .large])
    }

    private func importer() {
        guard application.withingsConnecte else {
            message = "Relie ta balance une fois depuis le site (Réglages › Balance Withings) : elle se synchronise ensuite ici."
            return
        }
        importEnCours = true
        Task {
            message = await application.importerMaintenantWithings()
            importEnCours = false
        }
    }
}

/// La fenêtre « Mesures » à ouvrir, les mensurations en premier quand c'est elles qu'on vient noter.
struct MesuresOuvertes: Identifiable {
    let saisie: SaisieMesures
    let mensurationsDabord: Bool
    var id: String { saisie.id }

    init?(_ saisie: SaisieMesures?, mensurationsDabord: Bool = false) {
        guard let saisie else { return nil }
        self.saisie = saisie
        self.mensurationsDabord = mensurationsDabord
    }
}

/// La fenêtre « Mesures » : le poids, la composition du corps (ce que donne une balance à impédance), les
/// mensurations au mètre ruban. Un champ laissé vide n'est pas noté.
struct FeuilleMesures: View {
    @State var saisie: SaisieMesures
    var mensurationsDabord = false
    /// Enregistre les mesures (le second paramètre : elles viennent d'être confirmées) et dit ce qu'elles sont devenues.
    let valider: (SaisieMesures, Bool) -> Depot.SuiteSaisie
    @State private var depart: SaisieMesures?
    @State private var question: String?
    @State private var refus: String?
    @Environment(\.dismiss) private var fermer
    @FocusState private var champ: String?

    var body: some View {
        NavigationStack {
            Form {
                if mensurationsDabord { mensurations }
                Section(saisie.date) {
                    ligne("Poids total", unite: "kg", cle: "poids", texte: $saisie.poids, exemple: "70")
                }
                Section {
                    ForEach(SaisieMesures.composition) { c in
                        ligne(c.nom, unite: c.unite, cle: c.cle, texte: valeur(c.cle), exemple: "—")
                    }
                } header: {
                    Text("Composition (corps entier)")
                } footer: {
                    Text(SaisieMesures.noteComposition)
                }
                if !mensurationsDabord { mensurations }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Mesures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { BoutonAnnuler() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Enregistrer") {
                        champ = nil
                        enregistrer(verifie: false)
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { champ = nil }.fontWeight(.semibold)
                }
            }
            .alert("Tu confirmes ?", isPresented: Binding(get: { question != nil }, set: { _ in })) {
                Button("Garder") {
                    question = nil
                    enregistrer(verifie: true)
                }
                Button("Corriger", role: .cancel) { question = nil }
            } message: {
                Text(question ?? "")
            }
            .alert("Valeur impossible", isPresented: Binding(get: { refus != nil }, set: { _ in })) {
                Button("Corriger", role: .cancel) { refus = nil }
            } message: {
                Text(refus ?? "")
            }
        }
        .onAppear { if depart == nil { depart = saisie } }
        .gardeLaSaisie(depart.map { $0 != saisie } ?? false)
    }

    private func enregistrer(verifie: Bool) {
        switch valider(saisie, verifie) {
        case .faite, .invalide: fermer()
        case .refus(let texte): refus = texte
        case .question(let texte): question = texte
        }
    }

    private var mensurations: some View {
        Section {
            ForEach(SaisieMesures.mensurations) { c in
                ligne(c.nom, unite: c.unite, cle: c.cle, texte: valeur(c.cle), exemple: "—")
            }
        } header: {
            Text("Mensurations")
        } footer: {
            Text(SaisieMesures.noteMensurations)
        }
    }

    private func valeur(_ cle: String) -> Binding<String> {
        Binding(get: { saisie.champs[cle] ?? "" }, set: { saisie.champs[cle] = $0 })
    }

    private func ligne(_ nom: String, unite: String, cle: String, texte: Binding<String>, exemple: String) -> some View {
        LabeledContent(nom) {
            HStack(spacing: 6) {
                TextField(exemple, text: texte)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .focused($champ, equals: cle)
                Text(unite)
                    .foregroundStyle(Theme.gris)
                    .frame(minWidth: 26, alignment: .leading)
            }
        }
    }
}
