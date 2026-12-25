import SwiftUI
import AskesisCoeur

/// La liste des recettes ouverte dans la feuille « Ajouter ».
struct RecettesOuvertes: Identifiable, Hashable {
    let id = UUID()
    let modele: ModeleRecettes
    static func == (a: RecettesOuvertes, b: RecettesOuvertes) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Une recette en cours de création ou de modification.
struct EditionOuverte: Identifiable {
    let id = UUID()
    let modele: ModeleEditionRecette
}

/// « Choisir une recette » : les siennes (un toucher en ajoute une portion au repas), puis celles d'Askēsis — par
/// catégorie, avec des affinages et un tri ; une recherche porte sur le nom et les ingrédients. Même liste que le site.
struct FeuilleRecettes: View {
    let modele: ModeleRecettes
    /// Referme toute la feuille « Ajouter » : la portion est notée.
    let termine: () -> Void
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var edition: EditionOuverte?
    @State private var touches = 0
    @State private var idees: ModeleIdeesRepas?

    private var recherche: Binding<String> {
        Binding(get: { modele.recherche }, set: { modele.chercher($0) })
    }

    var body: some View {
        List {
            if application.iaPourTexte, let idees {
                SectionIdeesIA(modele: idees)
            }
            Section {
                if modele.siennes.isEmpty {
                    Text("Aucune recette enregistrée pour l'instant.").font(.callout).foregroundStyle(Theme.gris)
                }
                ForEach(modele.siennes) { ligne in
                    LigneRecettePerso(ligne: ligne, deroulee: Binding(get: { modele.deroulee == ligne.id }, set: { modele.deroulee = $0 ? ligne.id : nil })) {
                        if modele.ajouterUnePortion(ligne.id) {
                            touches += 1
                            termine()
                        }
                    } modifier: {
                        edition = EditionOuverte(modele: modele.edition(ligne.id))
                    }
                }
                Button {
                    edition = EditionOuverte(modele: modele.edition())
                } label: {
                    Label("Nouvelle recette", systemImage: "plus")
                }
            } header: {
                Text("Tes recettes")
            }

            Section {
                categories
                affinages
            } header: {
                Text("Recettes Askēsis")
            }
            // À part des filtres : dans la même section, la carte n'avait pas de coins arrondis en haut.
            Section {
                HStack {
                    Text(modele.compte).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
                    Spacer()
                    Picker("Trier", selection: Binding(get: { modele.tri }, set: { modele.choisir(tri: $0) })) {
                        Text("A–Z").tag(BibliothequeRecettes.Tri.nom)
                        Text("Protéines").tag(BibliothequeRecettes.Tri.proteines)
                        Text("kcal").tag(BibliothequeRecettes.Tri.kcal)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 230)
                }
                .listRowSeparator(.hidden)
                if let vide = modele.vide {
                    Text(vide).font(.callout).foregroundStyle(Theme.gris)
                }
                ForEach(modele.askesis) { ligne in
                    Button {
                        modele.ouvrirFiche(ligne.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ligne.titre).foregroundStyle(Theme.encre)
                            Text(ligne.meta).font(.caption).foregroundStyle(Theme.gris)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .listSectionSpacing(12)
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Choisir une recette")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Une recette, un ingrédient…")
        .scrollDismissesKeyboard(.immediately)
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .task {
            if idees == nil { idees = ModeleIdeesRepas(application: application, jour: modele.jour, repas: modele.repas) }
            await modele.charger()
        }
        .onChange(of: application.version) { _, _ in modele.rafraichir() }
        .sheet(item: $edition, onDismiss: { modele.rafraichir() }) { e in
            EditeurRecette(modele: e.modele)
        }
        .sheet(isPresented: Binding(get: { modele.fiche != nil }, set: { if !$0 { modele.fermerFiche() } })) {
            FicheRecette(modele: modele) { termine() }
        }
        .onAppear {
            // Pour les captures : la fiche d'une recette, ou l'éditeur.
            #if DEBUG
            switch demonstration ?? "" {
            case "recettes": break
            case "fiche-recette":
                if let premiere = modele.askesis.first { modele.ouvrirFiche(premiere.id) }
            case "editeur-recette":
                edition = EditionOuverte(modele: modele.edition(modele.siennes.first?.id))
            default: break
            }
            #endif
        }
    }

    /// Les catégories : une à la fois, « Toutes » comprise.
    private var categories: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(modele.categories) { c in
                    PuceFiltre(texte: c.nom, active: c.choisie, grise: false) { modele.choisir(categorie: c.cle) }
                }
            }
            .padding(.horizontal, 16)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    /// Les affinages, cumulables : leur critère exact est dans leur libellé.
    private var affinages: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(modele.libellesAffinages) { a in
                    PuceFiltre(texte: a.libelle, active: a.actif, grise: a.grise, coche: true) { modele.basculer(affinage: a.cle) }
                }
            }
            .padding(.horizontal, 16)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

/// Un bouton rond de filtre.
private struct PuceFiltre: View {
    let texte: String
    let active: Bool
    let grise: Bool
    var coche = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if active && coche { Image(systemName: "checkmark").font(.caption.bold()) }
                Text(texte).font(.subheadline.weight(active ? .semibold : .regular))
            }
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(active ? Theme.surAccent : (grise ? Theme.gris : Theme.encre))
            .background(active ? Theme.accent : Theme.carte, in: Capsule())
            .opacity(grise ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(grise)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// Une de ses recettes dans la liste : un toucher en ajoute une portion ; ses ingrédients se déplient.
private struct LigneRecettePerso: View {
    let ligne: ModeleRecettes.Ligne
    @Binding var deroulee: Bool
    let ajouter: () -> Void
    let modifier: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: ajouter) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ligne.titre).foregroundStyle(Theme.encre)
                        Text(ligne.meta).font(.caption).foregroundStyle(Theme.gris)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(Theme.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Ajoute une portion au repas")

            Button {
                withAnimation { deroulee.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right").font(.caption.bold()).rotationEffect(.degrees(deroulee ? 90 : 0))
                    Text("\(ligne.ingredients.count) ingrédient\(ligne.ingredients.count > 1 ? "s" : "")").font(.caption)
                }
                .foregroundStyle(Theme.gris)
                .toucherLarge(10)
            }
            .buttonStyle(.plain)

            if deroulee {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(ligne.ingredients.enumerated()), id: \.offset) { _, l in
                        Text(l).font(.caption).foregroundStyle(Theme.gris)
                    }
                }
                .padding(.leading, 16)
            }
        }
        .swipeActions(edge: .trailing) {
            if ligne.modifiable {
                Button(action: modifier) { Label("Modifier", systemImage: "pencil") }.tint(Theme.accent)
            }
        }
        .contextMenu {
            if ligne.modifiable { Button(action: modifier) { Label("Modifier", systemImage: "pencil") } }
        }
    }
}

/// La fiche d'une recette : valeurs pour le nombre de portions choisi (de ½ à 4) ou pour sa part pesée, ingrédients, préparation,
/// source.
struct FicheRecette: View {
    let modele: ModeleRecettes
    let termine: () -> Void
    private enum Champ { case part, plat }
    @FocusState private var champ: Champ?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            if let f = modele.fiche {
                List {
                    // Son nom en entier : dans la barre du haut, un nom long se coupait.
                    Section {
                        Text(f.titre)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                            .accessibilityAddTraits(.isHeader)
                    }
                    Section {
                        HStack {
                            ForEach(Array(f.macros.enumerated()), id: \.offset) { _, m in
                                VStack(spacing: 2) {
                                    Text(m.valeur).font(.headline).monospacedDigit().foregroundStyle(Theme.encre)
                                    Text(m.libelle).font(.caption2).foregroundStyle(Theme.gris)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.vertical, 4)
                        Text(f.note).font(.footnote).foregroundStyle(Theme.gris)
                    }
                    .listSectionSpacing(12)
                    Section("Ingrédients") {
                        ForEach(Array(f.lignes.enumerated()), id: \.offset) { _, l in Text(l) }
                    }
                    if !f.etapes.isEmpty {
                        Section("Préparation") {
                            ForEach(Array(f.etapes.enumerated()), id: \.offset) { i, e in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text("\(i + 1)").font(.footnote.bold()).foregroundStyle(Theme.gris).frame(width: 18)
                                    Text(e)
                                }
                            }
                        }
                    }
                    Section {
                        Text(f.source.texte).font(.footnote).foregroundStyle(Theme.gris)
                        if let lien = f.source.lien, let url = URL(string: lien) {
                            Link("Voir la recette d'origine", destination: url).font(.footnote)
                        }
                    }
                }
                .navigationTitle("Recette")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Fermer") { fermer() } }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("OK") { champ = nil }.fontWeight(.semibold)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) { pied(f) }
            }
        }
    }

    private func pied(_ f: ModeleRecettes.Fiche) -> some View {
        VStack(spacing: 12) {
            Picker("Compter ma part", selection: Binding(get: { f.auPoids }, set: { modele.mesurerAuPoids($0); if $0 { champ = .part } })) {
                Text("En portions").tag(false)
                Text("Au poids").tag(true)
            }
            .pickerStyle(.segmented)
            if f.auPoids { auPoids(f) } else { enPortions(f) }
            Button {
                if modele.ajouterLaFiche() {
                    fermer()
                    termine()
                }
            } label: {
                Text(f.bouton)
            }
            .buttonStyle(BoutonOlive())
            .disabled(f.portions == nil)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .animation(.snappy(duration: 0.2), value: f.auPoids)
    }

    /// « 350 g sur 1 200 g » : ce que pèse la part, ce que pèse le plat fini.
    private func auPoids(_ f: ModeleRecettes.Fiche) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            poids("Ma part", f.part, .part) { modele.peser(part: $0) }
            // À la hauteur des chiffres, entre les deux cases.
            Text("sur").foregroundStyle(Theme.gris).frame(minHeight: 46)
            poids("Le plat fini", f.plat, .plat) { modele.peser(plat: $0) }
        }
    }

    private func poids(_ nom: String, _ texte: String, _ id: Champ, _ changer: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nom).font(.caption.weight(.semibold)).foregroundStyle(Theme.gris)
            HStack(spacing: 4) {
                TextField("0", text: Binding(get: { texte }, set: changer))
                    .keyboardType(.decimalPad)
                    .focused($champ, equals: id)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .accessibilityLabel(nom + ", en grammes")
                Text("g").foregroundStyle(Theme.gris)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .carteOlive(14, fond: Theme.champ)
        }
    }

    private func enPortions(_ f: ModeleRecettes.Fiche) -> some View {
            HStack(spacing: 20) {
                Button { modele.changerPortions(-0.5) } label: { Image(systemName: "minus.circle.fill").font(.title) }
                    .buttonRepeatBehavior(.enabled)
                    .disabled(!f.peutDiminuer)
                    .accessibilityLabel("Une demi-portion de moins")
                Text(f.nbTexte).font(.headline).monospacedDigit().frame(minWidth: 110)
                Button { modele.changerPortions(0.5) } label: { Image(systemName: "plus.circle.fill").font(.title) }
                    .buttonRepeatBehavior(.enabled)
                    .disabled(!f.peutAugmenter)
                    .accessibilityLabel("Une demi-portion de plus")
            }
    }
}

/// Créer ou modifier une de ses recettes.
struct EditeurRecette: View {
    let modele: ModeleEditionRecette
    @Environment(\.dismiss) private var fermer
    @State private var recherche = ""
    @State private var erreur: String?
    @State private var enCours = false
    @State private var suppression = false
    @FocusState private var champ: Bool

    var body: some View {
        @Bindable var modele = modele
        NavigationStack {
            Form {
                Section {
                    TextField("ex : Porridge protéiné", text: $modele.nom)
                        .autocorrectionDisabled()
                    HStack {
                        Text("Portions")
                        Spacer()
                        TextField("1", text: $modele.portions)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 80)
                            .focused($champ)
                    }
                } header: {
                    Text("Nom de la recette")
                }

                Section {
                    if modele.lignes.isEmpty {
                        Text("Aucun ingrédient pour l'instant — cherche-en un ci-dessous.").font(.callout).foregroundStyle(Theme.gris)
                    }
                    ForEach(modele.lignes) { l in
                        LigneIngredientRecette(ligne: l, modele: modele)
                    }
                    .onDelete { indices in indices.sorted(by: >).forEach { modele.retirer($0) } }
                } header: {
                    Text("Ingrédients")
                }

                Section {
                    TextField("ex : flocons d'avoine", text: $recherche)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: recherche) { _, nouveau in
                            Task { await modele.chercher(nouveau) }
                        }
                    if modele.enCours {
                        HStack(spacing: 8) { ProgressView(); Text("Recherche…").font(.callout).foregroundStyle(Theme.gris) }
                    }
                    ForEach(modele.suggestions) { s in
                        Button {
                            modele.ajouter(s)
                            recherche = ""
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.nom).foregroundStyle(Theme.encre)
                                Text(s.meta).font(.caption).foregroundStyle(Theme.gris)
                            }
                        }
                    }
                } header: {
                    Text("Ajouter un ingrédient")
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(modele.total.kcal).font(.title3.bold()).monospacedDigit()
                        Text(modele.total.macros).font(.footnote).foregroundStyle(Theme.gris)
                    }
                } header: {
                    Text("Total — par portion")
                }

                if let erreur {
                    Section { Text(erreur).font(.callout).foregroundStyle(Theme.alerte) }
                }

                if modele.existante {
                    Section {
                        Button("Supprimer la recette", role: .destructive) { suppression = true }
                    }
                }
            }
            // Court exprès : il tient entre « Annuler » et « Enregistrer ».
            .navigationTitle(modele.existante ? "Ta recette" : "Recette")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BoutonAnnuler() }
                ToolbarItem(placement: .confirmationAction) {
                    if enCours { ProgressView() } else { Button("Enregistrer") { enregistrer() }.fontWeight(.semibold) }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") {
                        champ = false
                        fermerLeClavier()
                    }
                }
            }
            .confirmationDialog("Supprimer la recette « \(modele.nom) » ?", isPresented: $suppression, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { supprimer() }
                Button("Annuler", role: .cancel) {}
            }
        }
        .gardeLaSaisie(modele.modifiee, question: "Abandonner tes changements ?", detail: "La recette restera comme avant.")
    }

    private func enregistrer() {
        guard !enCours else { return }
        enCours = true
        erreur = nil
        Task {
            erreur = await modele.enregistrer()
            enCours = false
            if erreur == nil { fermer() }
        }
    }

    private func supprimer() {
        guard !enCours else { return }
        enCours = true
        Task {
            erreur = await modele.supprimer()
            enCours = false
            if erreur == nil { fermer() }
        }
    }
}

/// Un ingrédient de la recette en cours d'édition : son nom, ses calories, son poids à régler.
private struct LigneIngredientRecette: View {
    let ligne: ModeleEditionRecette.LigneIngredient
    let modele: ModeleEditionRecette
    @State private var grammes = ""

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ligne.nom)
                Text(ligne.meta).font(.caption).foregroundStyle(Theme.gris)
            }
            Spacer(minLength: 8)
            TextField("0", text: $grammes)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 64)
                .onChange(of: grammes) { _, nouveau in if nouveau != ligne.grammes { modele.changerGrammes(ligne.rang, nouveau) } }
            Text("g").font(.footnote).foregroundStyle(Theme.gris)
        }
        .onAppear { grammes = ligne.grammes }
    }
}

/// Le poids de chaque ingrédient d'un aliment venu d'une recette : son poids total et ses valeurs en découlent.
struct FicheIngredients: View {
    let repas: String
    let rang: Int
    let modele: ModeleRepas
    @Environment(\.dismiss) private var fermer

    private var aliment: ModeleRepas.Aliment? {
        modele.sections.first { $0.id == repas }?.aliments.first { $0.rang == rang }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let a = aliment {
                    Section {
                        ForEach(a.ingredients) { ing in
                            LigneIngredientNote(ingredient: ing) { texte in
                                modele.changerIngredient(repas: repas, rang: rang, ingredient: ing.id, texte: texte)
                            }
                        }
                    } header: {
                        Text("\(a.ingredients.count) ingrédient\(a.ingredients.count > 1 ? "s" : "")")
                    } footer: {
                        Text("Le poids de l'aliment découle de ses ingrédients : ajuste\u{2011}les, jamais le total.")
                    }
                    Section {
                        LabeledContent("Poids", value: a.quantite)
                        LabeledContent("Calories", value: "\(ModeleRepas.nombre(a.kcal)) kcal")
                    }
                }
            }
            .navigationTitle(aliment?.nom ?? "Recette")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Terminé") { fermer() }.fontWeight(.semibold) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct LigneIngredientNote: View {
    let ingredient: ModeleRepas.Aliment.Ingredient
    let change: (String) -> Void
    @State private var grammes = ""

    var body: some View {
        HStack {
            Text(ingredient.nom)
            Spacer(minLength: 8)
            TextField("0", text: $grammes)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
                .onChange(of: grammes) { _, nouveau in if nouveau != ingredient.grammes { change(nouveau) } }
            Text("g").font(.footnote).foregroundStyle(Theme.gris)
        }
        .onAppear { grammes = ingredient.grammes }
    }
}
