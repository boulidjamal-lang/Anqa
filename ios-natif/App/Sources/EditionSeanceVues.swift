import SwiftUI
import AskesisCoeur

/// Corriger une séance finie, ou noter une séance déjà faite : sa date, sa durée, ses exercices et leurs séries. Rien ne change avant
/// « Enregistrer » ; les calories du jour, les records et les courbes suivent.
struct FeuilleEditionSeance: View {
    let modele: ModeleSeance
    @State var edition: EditionSeance
    @State private var depart: EditionSeance?
    @State private var choix = false
    @State private var refus: String?
    @Environment(Application.self) private var application
    @Environment(\.dismiss) private var fermer
    @FocusState private var noteActive: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if edition.nouvelle {
                        LabeledContent("Séance") {
                            TextField("Séance libre", text: $edition.nom).multilineTextAlignment(.trailing)
                        }
                    }
                    DatePicker("Jour", selection: jour, in: ...(JourCivil.date(application.aujourdHui()) ?? Date()), displayedComponents: .date)
                    LabeledContent("Durée") {
                        HStack(spacing: 6) {
                            TextField("60", text: $edition.duree)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                                .frame(maxWidth: 80)
                                .accessibilityLabel("Durée en minutes")
                            Text("min").foregroundStyle(Theme.gris)
                        }
                    }
                }
                ForEach($edition.exercices) { $exercice in
                    Section {
                        entetes(exercice)
                        ForEach($exercice.series) { $serie in
                            ligne(exercice, $serie, numero: (exercice.series.firstIndex { $0.id == serie.id } ?? 0) + 1)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) { withAnimation { edition.retirerSerie(serie.id, de: exercice.id) } } label: { Label("Retirer", systemImage: "trash") }
                                }
                        }
                        Button { withAnimation { edition.ajouterSerie(exercice.id) } } label: { Label("Ajouter une série", systemImage: "plus") }
                    } header: {
                        HStack {
                            Text(exercice.nom)
                            Spacer(minLength: 8)
                            Menu {
                                Button(role: .destructive) { withAnimation { edition.retirerExercice(exercice.id) } } label: { Label("Retirer l'exercice", systemImage: "trash") }
                            } label: {
                                Image(systemName: "ellipsis").font(.body.weight(.bold)).frame(width: 34, height: 28).toucherLarge(6)
                            }
                            .accessibilityLabel("Options de \(exercice.nom)")
                        }
                        .textCase(nil)
                    }
                }
                Section {
                    Button { choix = true } label: { Label("Ajouter un exercice", systemImage: "plus") }
                } footer: {
                    if edition.exercices.isEmpty { Text("Ajoute les exercices que tu as faits, avec leurs séries.") }
                }
                Section("Note de séance") {
                    TextField("Sensations, forme du jour…", text: $edition.notes, axis: .vertical)
                        .lineLimit(1...6)
                        .focused($noteActive)
                }
            }
            // Les séries se suivent de près : un exercice tient d'un coup d'œil.
            .environment(\.defaultMinListRowHeight, 30)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(edition.nouvelle ? "Séance passée" : "Corriger")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BoutonAnnuler() }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: enregistrer).fontWeight(.semibold) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { fermerLeClavier() }.fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $choix) {
                ChoixExercice(modele: modele, remplace: nil) { id in withAnimation { modele.ajouter(exercice: id, a: &edition) } }
            }
            .alert("Séance", isPresented: Binding(get: { refus != nil }, set: { if !$0 { refus = nil } })) {
                Button("OK", role: .cancel) { refus = nil }
            } message: {
                Text(refus ?? "")
            }
        }
        .onAppear { if depart == nil { depart = edition } }
        .gardeLaSaisie(depart.map { $0 != edition } ?? false, detail: edition.nouvelle ? "La séance ne sera pas notée." : "La séance restera comme avant.")
    }

    private var jour: Binding<Date> {
        Binding(get: { JourCivil.date(edition.jour) ?? Date() }, set: { edition.jour = Jours.jour($0) })
    }

    private func enregistrer() {
        fermerLeClavier()
        refus = modele.enregistrer(edition)
        if refus == nil { fermer() }
    }

    private static let colonne: CGFloat = 78

    private func entetes(_ e: EditionSeance.Exercice) -> some View {
        HStack(spacing: 10) {
            Text("Série").lineLimit(1).minimumScaleFactor(0.6).frame(width: 40, alignment: .leading)
            Spacer(minLength: 0)
            if let charge = e.charge { Text(charge == "kg" ? "Kg" : "Lest").frame(width: Self.colonne) }
            Text(e.auTemps ? "Durée" : "Reps").frame(width: Self.colonne)
            Text("Faite").frame(width: 44)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Theme.gris)
        .listRowSeparator(.hidden, edges: .bottom)
        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 2, trailing: 16))
        .accessibilityHidden(true)
    }

    private func ligne(_ e: EditionSeance.Exercice, _ s: Binding<EditionSeance.Serie>, numero: Int) -> some View {
        HStack(spacing: 10) {
            Text(s.wrappedValue.lettre ?? "\(numero)")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .frame(width: 28, height: 28)
                .background(Theme.creux, in: Circle())
                .frame(width: 40, alignment: .leading)
            Spacer(minLength: 0)
            if e.charge != nil {
                champ(s.poids, clavier: .decimalPad, nom: "Charge de la série \(numero), en kilos")
            }
            champ(s.reps, clavier: e.auTemps ? .numbersAndPunctuation : .numberPad, nom: e.auTemps ? "Durée de la série \(numero)" : "Répétitions de la série \(numero)")
            Button { s.wrappedValue.faite.toggle() } label: {
                Image(systemName: s.wrappedValue.faite ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(s.wrappedValue.faite ? Theme.olive : Theme.gris.opacity(0.6))
                    .frame(width: 44, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Série \(numero) faite")
            .accessibilityAddTraits(s.wrappedValue.faite ? .isSelected : [])
        }
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }

    private func champ(_ texte: Binding<String>, clavier: UIKeyboardType, nom: String) -> some View {
        TextField("—", text: texte)
            .keyboardType(clavier)
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .font(.body.weight(.semibold))
            .frame(width: Self.colonne, height: 38)
            .background(Theme.creux, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .accessibilityLabel(nom)
    }
}

/// « Une séance déjà faite » : laquelle ? Un programme (ses exercices et ses dernières charges sont remplis), ou une séance vide.
struct ChoixSeancePassee: View {
    let modele: ModeleSeance
    let choisir: (EditionSeance) -> Void

    var body: some View {
        List {
            if !modele.programmes.isEmpty {
                Section("Un de tes programmes") {
                    ForEach(modele.programmes) { programme in
                        Button { ouvrir(programme.id) } label: { LigneVers(symbole: "dumbbell.fill", titre: programme.nom) }
                    }
                }
            }
            Section {
                Button { ouvrir(nil) } label: { LigneVers(symbole: "square.dashed", titre: "Séance vide", precision: "Tu ajoutes les exercices un à un") }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Séance déjà faite")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ouvrir(_ programme: String?) { if let e = modele.seancePassee(programme: programme) { choisir(e) } }
}
