import SwiftUI
import AskesisCoeur

/// L'éditeur d'un programme : son nom, ses exercices, et pour chacun ses séries (charge et répétitions visées).
/// Rien n'est enregistré avant « Enregistrer ».
struct EcranProgramme: View {
    let modele: ModeleSeance
    @State private var nom = ""
    @State private var valeur: ValeurASaisir?
    @State private var choix: ChoixDExercice?
    @State private var fiche: ExerciceOuvert?
    @State private var reordre = Reordre()
    @State private var abandon = false

    var body: some View {
        NavigationStack {
            Group {
                if let edition = modele.edition {
                    contenu(edition)
                } else {
                    Color.clear
                }
            }
        }
        .interactiveDismissDisabled()
        .onAppear { nom = modele.edition?.nomSaisi ?? "" }
        .alert("Programme", isPresented: Binding(get: { modele.message != nil }, set: { _ in modele.message = nil })) {
            Button("OK", role: .cancel) { modele.message = nil }
        } message: {
            Text(modele.message ?? "")
        }
        .ficheExercice(modele, $fiche)
        .sheet(item: $valeur) { saisie in
            FeuilleValeur(valeur: saisie) { texte in appliquer(saisie, texte) }
        }
        .sheet(item: $choix) { demande in
            ChoixExercice(modele: modele, remplace: demande.ancien) { id in
                if let rang = demande.remplace { modele.remplacerDansProgramme(rang, par: id) } else { modele.ajouterAuProgramme(id) }
            }
        }
    }

    private func appliquer(_ saisie: ValeurASaisir, _ texte: String) -> String? {
        switch saisie.cible {
        case .serieProgramme(let i, let si, let champ): modele.modifierSerieDuProgramme(i, si, champ, texte)
        case .plageProgramme(let i): modele.changerPlageDuProgramme(i, texte)
        case .tempoProgramme(let i): modele.changerTempoDuProgramme(i, texte)
        default: break
        }
        return modele.prendreMessage()
    }

    /// Les exercices du programme, réduits à leur nom : ce qui s'affiche pendant qu'on en déplace un.
    private func lignesADeplacer() -> [LigneADeplacer] {
        (modele.edition?.exercices ?? []).map { x in
            let n = x.series.count
            return LigneADeplacer(id: x.id, exerciceId: x.exerciceId, groupe: x.exerciceId.flatMap { modele.groupe(exercice: $0) } ?? "", nom: x.nom,
                                  detail: "\(n) série\(n > 1 ? "s" : "")" + (x.superset == true ? " · superset avec le suivant" : ""))
        }
    }

    private func contenu(_ edition: Entrainement.VueEdition) -> some View {
        ScrollViewReader { defilement in
            liste(edition) { id, delta in
                withAnimation { modele.deplacerDansProgramme(exercice: id, de: delta) }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(80))
                    withAnimation { defilement.scrollTo("programme-\(id)", anchor: .top) }
                }
            }
        }
    }

    @ViewBuilder
    private func liste(_ edition: Entrainement.VueEdition, poser: @escaping (Int, Int) -> Void) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(edition.surtitre.uppercased()).font(.caption.weight(.semibold)).opacity(0.85)
                    Text(edition.nom).font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(edition.groupes).font(.subheadline).opacity(0.9)
                    HStack(spacing: 8) {
                        ForEach(edition.puces, id: \.self) { Puce(texte: $0) }
                    }
                }
                .foregroundStyle(Color.white)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(TeintesProgrammes.degrade(1), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section("Nom") {
                TextField("ex : Push, Pull, Legs, Full body…", text: $nom)
                    .onChange(of: nom) { _, nouveau in modele.nommerProgramme(nouveau) }
            }
            if edition.exercices.isEmpty {
                Section {
                    Text("Aucun exercice ajouté pour l'instant.").foregroundStyle(Theme.gris)
                }
            }
            ForEach(edition.exercices) { exercice in
                Section {
                    ExerciceDeProgramme(modele: modele, exercice: exercice, dernier: exercice.rang == edition.exercices.count - 1,
                                        reordre: reordre, lignes: lignesADeplacer, poser: poser, fiche: {
                        if let id = exercice.exerciceId { fiche = ExerciceOuvert(id: id) }
                    }) { saisie in
                        valeur = saisie
                    } remplacer: {
                        choix = ChoixDExercice(remplace: exercice.rang, ancien: exercice.exerciceId)
                    }
                }
            }
            Section {
                Button {
                    choix = ChoixDExercice(remplace: nil)
                } label: {
                    Label("Ajouter un exercice", systemImage: "plus")
                }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.defaultMinListRowHeight, 30)
        .scrollDisabled(reordre.actif)
        .overlay { VoileDeplacement(reordre: reordre) }
        .navigationTitle(edition.nouveau ? "Nouveau" : "Programme")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Annuler") {
                    if modele.editionModifiee || nom.trimmingCharacters(in: .whitespaces) != edition.nomSaisi.trimmingCharacters(in: .whitespaces) { abandon = true } else { modele.fermerEdition() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Enregistrer") { modele.enregistrerProgramme() }
                    .fontWeight(.semibold)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let annulation = modele.annulationProgramme {
                HStack(spacing: 12) {
                    Text(annulation.message).font(.subheadline).lineLimit(2)
                    Spacer()
                    Button("Annuler") {
                        withAnimation { modele.annulerDansProgramme() }
                    }
                    .fontWeight(.semibold)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.regularMaterial, in: Capsule())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .auDessusDeLaBarreOlive()
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: annulation) {
                    try? await Task.sleep(for: .seconds(6))
                    if !Task.isCancelled { withAnimation { modele.oublierAnnulationProgramme() } }
                }
            }
        }
        .animation(.default, value: modele.annulationProgramme)
        .alert("Abandonner tes changements ?", isPresented: $abandon) {
            Button("Abandonner", role: .destructive) { modele.fermerEdition() }
            Button("Continuer", role: .cancel) {}
        } message: {
            Text("Le programme restera comme avant.")
        }
    }
}

/// Un exercice du programme en édition : son nom, son objectif, ses séries.
struct ExerciceDeProgramme: View {
    let modele: ModeleSeance
    let exercice: Entrainement.VueEdition.Exercice
    let dernier: Bool
    let reordre: Reordre
    let lignes: () -> [LigneADeplacer]
    let poser: (Int, Int) -> Void
    let fiche: () -> Void
    let saisir: (ValeurASaisir) -> Void
    let remplacer: () -> Void

    private var i: Int { exercice.rang }
    @State private var aideTempo = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Text("\(i + 1)")
                    .font(.footnote.weight(.bold))
                    .frame(width: 26, height: 26)
                    .background(Theme.creux, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercice.nom).font(.headline)
                    Text([exercice.groupe ?? "", exercice.materiel].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Theme.gris)
                }
                Spacer(minLength: 8)
            }
            // Un appui long prend l'exercice pour le déplacer.
            .deplacable(reordre, id: exercice.id, lignes: lignes, poser: poser)
            Menu {
                if exercice.exerciceId != nil {
                    Button(action: fiche) { Label("Voir la fiche", systemImage: "info.circle") }
                }
                Button(action: remplacer) { Label("Remplacer", systemImage: "arrow.triangle.2.circlepath") }
                if i > 0 {
                    Button { poser(exercice.id, -1) } label: { Label("Monter", systemImage: "arrow.up") }
                }
                if !dernier {
                    Button { poser(exercice.id, 1) } label: { Label("Descendre", systemImage: "arrow.down") }
                }
                Button(role: .destructive) { withAnimation { modele.retirerDuProgramme(exercice: exercice.id) } } label: { Label("Retirer du programme", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").frame(width: 36, height: 36).contentShape(Rectangle())
            }
            .accessibilityLabel("Options de l'exercice")
        }
        .id("programme-\(exercice.id)")
        HStack(spacing: 8) {
            Button {
                saisir(ValeurASaisir(titre: exercice.auTemps ? "Durée visée (secondes)" : "Répétitions visées", depart: exercice.objectif, aide: "Par exemple \(exercice.exempleObjectif)", clavier: .numbersAndPunctuation,
                                     cible: .plageProgramme(i: i)))
            } label: {
                Pastille(icone: "target", texte: exercice.objectif.isEmpty ? "Objectif" : exercice.objectif.replacingOccurrences(of: "-", with: "–"), vide: exercice.objectif.isEmpty)
            }
            .buttonStyle(.plain)
            if let tempo = exercice.tempo {
                Button {
                    saisir(ValeurASaisir(titre: "Tempo", depart: tempo, aide: "4 caractères : 3010, 20X0…", clavier: .numbersAndPunctuation, cible: .tempoProgramme(i: i)))
                } label: {
                    Pastille(icone: "metronome", texte: tempo.isEmpty ? "Tempo" : tempo, vide: tempo.isEmpty)
                }
                .buttonStyle(.plain)
                Button { aideTempo = true } label: { Image(systemName: "questionmark.circle").foregroundStyle(Theme.gris).toucherLarge() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tempo : comment ça marche ?")
            }
            Spacer(minLength: 0)
        }
        .sheet(isPresented: $aideTempo) { FeuilleAideTempo(tempo: exercice.tempo ?? "").presentationDetents([.medium, .large]) }
        if !exercice.resumeTempo.isEmpty {
            Text(exercice.resumeTempo).font(.caption).foregroundStyle(Theme.gris)
        }
        if let superset = exercice.superset {
            Toggle("Superset avec le suivant", isOn: Binding(get: { superset }, set: { _ in modele.basculerSuperset(i) }))
                .font(.subheadline)
        }
        HStack(spacing: 8) {
            Text("Série").frame(width: 46, alignment: .leading)
            Spacer(minLength: 0)
            if exercice.avecCharge { Text(exercice.colonnes[1]).frame(width: 96) }
            Text(exercice.colonnes.last ?? "").frame(width: 96)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .font(.caption.weight(.semibold))
        .foregroundStyle(Theme.gris)
        .listRowSeparator(.hidden, edges: .bottom)
        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 2, trailing: 16))
        ForEach(exercice.series) { serie in
            HStack(spacing: 8) {
                Menu {
                    Button { modele.choisirTechniqueDuProgramme(i, serie.rang, nil) } label: {
                        if serie.technique == nil { Label("Normale", systemImage: "checkmark") } else { Text("Normale") }
                    }
                    ForEach(Series.techniques.map { $0.cle }, id: \.self) { cle in
                        Button { modele.choisirTechniqueDuProgramme(i, serie.rang, cle) } label: {
                            if serie.technique == cle { Label(Series.nomTechnique(cle) ?? cle, systemImage: "checkmark") } else { Text(Series.nomTechnique(cle) ?? cle) }
                        }
                    }
                    Divider()
                    Button(role: .destructive) { withAnimation { modele.retirerSerieDuProgramme(i, serie.rang) } } label: { Label("Supprimer la série", systemImage: "trash") }
                } label: {
                    Text(serie.numero)
                        .font(.subheadline.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(serie.technique == nil ? Theme.creux : Theme.brun.opacity(0.34), in: Circle())
                        .frame(width: 46, alignment: .leading)
                }
                .foregroundStyle(Theme.encre)
                .accessibilityLabel("Série \(serie.rang + 1) : changer le type")
                Spacer(minLength: 0)
                if let poids = serie.poids {
                    Button {
                        saisir(ValeurASaisir(titre: "Charge — série \(serie.rang + 1)", depart: poids.replacingOccurrences(of: ".", with: ","), aide: "kg", clavier: .decimalPad,
                                             cible: .serieProgramme(i: i, si: serie.rang, champ: .poids)))
                    } label: {
                        Case(texte: poids.isEmpty ? "—" : poids.replacingOccurrences(of: ".", with: ","), vide: poids.isEmpty).frame(width: 96)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    saisir(ValeurASaisir(titre: (exercice.auTemps ? "Durée" : "Répétitions") + " — série \(serie.rang + 1)", depart: serie.reps, aide: exercice.auTemps ? "secondes" : "répétitions", clavier: .numberPad,
                                         cible: .serieProgramme(i: i, si: serie.rang, champ: .reps)))
                } label: {
                    Case(texte: serie.reps.isEmpty ? "—" : serie.reps, vide: serie.reps.isEmpty).frame(width: 96)
                }
                .buttonStyle(.plain)
            }
            // Les séries se suivent de près, comme dans une séance qu'on corrige.
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
        }
        Button {
            withAnimation { modele.ajouterSerieAuProgramme(i) }
        } label: {
            Label("Ajouter une série", systemImage: "plus").font(.subheadline)
        }
        if exercice.lest {
            Button {
                modele.ajouterLestAuProgramme(i)
            } label: {
                Label("Ajouter un lest", systemImage: "scalemass").font(.subheadline)
            }
        }
    }
}

/// Un réglage d'un exercice, en pastille : la plage visée, le tempo.
struct Pastille: View {
    let icone: String
    let texte: String
    let vide: Bool

    var body: some View {
        // Pas un `Label` : dans une liste, il range son symbole dans une colonne et l'écarte du mot.
        HStack(spacing: 6) {
            Image(systemName: icone).accessibilityHidden(true)
            Text(texte)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(vide ? Theme.gris : Theme.encre)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.creux, in: Capsule())
        .toucherLarge(8, cotes: 3)
    }
}

/// La case d'une charge ou d'un nombre de répétitions.
struct Case: View {
    let texte: String
    let vide: Bool

    var body: some View {
        Text(texte)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(vide ? Theme.gris : Theme.encre)
            .frame(width: 64, height: 36)
            .background(Theme.fond, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
