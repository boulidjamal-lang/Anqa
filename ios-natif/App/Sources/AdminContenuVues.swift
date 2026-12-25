import SwiftUI
import AskesisCoeur

// MARK: - Aliments

/// « Aliments » : à valider (créés par les utilisateurs), et la base commune.
struct FeuilleAlimentsAdmin: View {
    @State private var modele: ModeleAlimentsAdmin
    let titre: String
    @State private var onglet = "valider"
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    @State private var edition: EditionAlimentOuverte?

    init(modele: ModeleAlimentsAdmin, titre: String) {
        _modele = State(initialValue: modele)
        self.titre = titre
    }

    var body: some View {
        CadreFeuilleAdmin(titre: titre) {
            List {
                Section {
                    Picker("Aliments", selection: $onglet) {
                        Text("À valider").tag("valider")
                        Text("Base commune").tag("base")
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(onglet == "valider"
                         ? "Seulement les aliments à valider. Un aliment créé par un utilisateur reste visible par lui seul ; « Valider » l'ajoute à la base d'aliments commune et le retire d'ici. La corbeille le refuse."
                         : "La base d'aliments commune (modifiable ici) et USDA (consultation). Un aliment partagé que tu valides arrive ici, marqué « Ajouté par un utilisateur ».")
                }
                if onglet == "valider" { aValider } else { baseCommune }
            }
            .listStyle(.insetGrouped)
            .task { await modele.charger() }
            .task(id: modele.nom + "|" + modele.createur + "|" + modele.date) {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await modele.charger()
            }
            .task(id: modele.rechercheBase) {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await modele.chercherBase()
            }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
            .sheet(item: $edition) { e in
                EditeurAlimentAdmin(titre: e.base == nil ? "Modifier l'aliment" : "Modifier l'aliment de la base", edition: e.edition) { nouvelle in
                    if let b = e.base { return await modele.modifierBase(b, nouvelle) }
                    if let a = e.aValider { return await modele.modifier(a, nouvelle) }
                    return nil
                }
            }
        }
    }

    @ViewBuilder private var aValider: some View {
        Section {
            TextField("Nom", text: $modele.nom).autocorrectionDisabled()
            TextField("Créateur (email)", text: $modele.createur).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.emailAddress)
            TextField("Date (AAAA-MM-JJ)", text: $modele.date).keyboardType(.numbersAndPunctuation)
        } header: { Text("Filtres") }
        if let t = modele.texteAnciens {
            Button(t) { confirmation = DemandeConfirmation(question: modele.questionTransfert()) { message = await modele.transfererAnciens() } }
        }
        if let m = modele.message {
            Text(m).foregroundStyle(Theme.gris)
        } else {
            Section {
                ForEach(modele.aValider) { a in CarteAlimentAValider(modele: modele, aliment: a, confirmation: $confirmation, message: $message, edition: $edition) }
            } header: { Text(modele.compteur) }
        }
    }

    @ViewBuilder private var baseCommune: some View {
        Section {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.gris)
                TextField("Chercher dans la base (2 lettres au moins)", text: $modele.rechercheBase).autocorrectionDisabled()
            }
        }
        if let m = modele.messageBase { Text(m).foregroundStyle(Theme.gris) }
        if modele.rechercheBase.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 && modele.messageBase == nil {
            Section(modele.titreBase) {
                if modele.base.isEmpty { Text("Aucun aliment trouvé.").foregroundStyle(Theme.gris) }
                ForEach(modele.base) { a in
                    LigneAlimentBase(aliment: a) {
                        edition = EditionAlimentOuverte(edition: ModeleAlimentsAdmin.Edition(nom: a.nom, code: a.codeBarre, kcal: a.kcal100, p: a.p100, c: a.c100, f: a.f100), base: a, aValider: nil)
                    } supprimer: {
                        confirmation = DemandeConfirmation(question: modele.questionSupprimerBase(a), destructif: true) { message = await modele.supprimerBase(a) }
                    }
                }
            }
            Section(modele.titreUSDA) {
                ForEach(modele.usda) { a in LigneAlimentBase(aliment: a, modifier: nil, supprimer: nil) }
            }
        }
    }
}

/// Un aliment à modifier : un aliment à valider, ou un de la base commune.
struct EditionAlimentOuverte: Identifiable {
    let id = UUID()
    let edition: ModeleAlimentsAdmin.Edition
    let base: AlimentBase?
    let aValider: AlimentAValider?
}

private struct CarteAlimentAValider: View {
    let modele: ModeleAlimentsAdmin
    let aliment: AlimentAValider
    @Binding var confirmation: DemandeConfirmation?
    @Binding var message: String?
    @Binding var edition: EditionAlimentOuverte?

    var body: some View {
        // En trois morceaux (en-tête, valeurs, bouton) : le compilateur les vérifie chacun à part.
        VStack(alignment: .leading, spacing: 8) {
            entete
            valeurs
            boutonValider
        }
        .padding(.vertical, 4)
    }

    private var entete: some View {
        let a = aliment
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(a.nom.isEmpty ? "Sans nom" : a.nom).font(.subheadline.weight(.semibold))
                Text(sousTitre).font(.caption).foregroundStyle(Theme.gris)
                Text("En attente : visible par son créateur seulement").font(.caption.weight(.bold)).foregroundStyle(Theme.attention)
            }
            Spacer()
            Button {
                edition = EditionAlimentOuverte(edition: ModeleAlimentsAdmin.Edition(nom: a.nom, code: a.codeBarre, kcal: a.kcal100, p: a.p100, c: a.c100, f: a.f100), base: nil, aValider: a)
            } label: { Image(systemName: "pencil") }
                .buttonStyle(.bordered)
                .accessibilityLabel("Modifier")
            Button(role: .destructive) {
                confirmation = DemandeConfirmation(question: modele.questionSupprimer(a), destructif: true) { message = await modele.supprimer(a) }
            } label: { Image(systemName: "trash") }
                .buttonStyle(.bordered)
                .accessibilityLabel("Supprimer")
        }
    }

    private var sousTitre: String {
        let a = aliment
        let code = a.codeBarre.isEmpty ? "" : " · " + a.codeBarre
        return (a.createur ?? "inconnu") + " · " + dateCreation + code
    }

    private var valeurs: some View {
        let a = aliment
        return HStack(spacing: 6) {
            CaseValeurAliment(libelle: "Kcal", valeur: a.kcal100)
            CaseValeurAliment(libelle: "Prot.", valeur: a.p100)
            CaseValeurAliment(libelle: "Gluc.", valeur: a.c100)
            CaseValeurAliment(libelle: "Lip.", valeur: a.f100)
        }
    }

    private var boutonValider: some View {
        Button {
            confirmation = DemandeConfirmation(question: modele.questionValider(aliment)) { message = await modele.valider(aliment) }
        } label: { Text("Valider et ajouter à la base").font(.footnote.weight(.semibold)).frame(maxWidth: .infinity) }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
    }

    private var dateCreation: String {
        let ms = Admin.millisecondes(aliment.brut["cree_le"])
        guard aliment.brut["cree_le"]?.estVraiJS == true, !ms.isNaN else { return "—" }
        let d = Date(timeIntervalSince1970: ms / 1000)
        let c = Calendar.current.dateComponents([.day, .month, .year], from: d)
        return String(format: "%02d/%02d/%d", c.day ?? 1, c.month ?? 1, c.year ?? 1970)
    }
}

private struct CaseValeurAliment: View {
    let libelle: String
    let valeur: Double

    var body: some View {
        VStack(spacing: 2) {
            Text(libelle).font(.caption2).foregroundStyle(Theme.gris)
            Text(JSONValeur.chaineJS(valeur)).font(.footnote.weight(.bold)).foregroundStyle(Theme.encre).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Theme.creux, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct LigneAlimentBase: View {
    let aliment: AlimentBase
    let modifier: (() -> Void)?
    let supprimer: (() -> Void)?

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(aliment.nom.isEmpty ? "Sans nom" : aliment.nom).font(.subheadline.weight(.semibold))
                Text(ModeleAlimentsAdmin.metaBase(aliment)).font(.caption).foregroundStyle(Theme.gris)
                if aliment.perso { Text("Ajouté par un utilisateur").font(.caption.weight(.bold)).foregroundStyle(Theme.gris) }
            }
            Spacer()
            if let modifier { Button(action: modifier) { Image(systemName: "pencil") }.buttonStyle(.bordered).accessibilityLabel("Modifier") }
            if let supprimer { Button(role: .destructive, action: supprimer) { Image(systemName: "trash") }.buttonStyle(.bordered).accessibilityLabel("Supprimer") }
        }
    }
}

/// Modifier un aliment : nom, code-barres, valeurs pour 100 g (`editerAliment`).
private struct EditeurAlimentAdmin: View {
    let titre: String
    @State var edition: ModeleAlimentsAdmin.Edition
    let enregistrer: (ModeleAlimentsAdmin.Edition) async -> String?
    @Environment(\.dismiss) private var fermer
    @State private var erreur: String?
    @State private var enCours = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom") { TextField("Nom", text: $edition.nom) }
                Section("Code-barres") { TextField("Code-barres", text: $edition.code).keyboardType(.numberPad) }
                Section("Pour 100 g") {
                    champ("Kcal", $edition.kcal)
                    champ("Protéines (g)", $edition.p)
                    champ("Glucides (g)", $edition.c)
                    champ("Lipides (g)", $edition.f)
                }
                if let erreur { Section { Text(erreur).foregroundStyle(Theme.alerte) } }
            }
            .navigationTitle(titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        Task {
                            enCours = true
                            if let e = await enregistrer(edition) { erreur = e; enCours = false } else { fermer() }
                        }
                    }
                    .disabled(enCours)
                }
            }
        }
    }

    private func champ(_ libelle: String, _ valeur: Binding<String>) -> some View {
        HStack {
            Text(libelle)
            Spacer()
            TextField("0", text: valeur).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 110)
        }
    }
}

// MARK: - Recettes

/// « Recettes » : toutes celles des comptes ; les rendre accessibles à tous, les modifier, les supprimer.
struct FeuilleRecettesAdmin: View {
    @State private var modele: ModeleRecettesAdmin
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    @State private var deroulee: String?
    @State private var edition: EditionOuverte?
    @Environment(Application.self) private var application

    init(modele: ModeleRecettesAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: "Recettes") {
            List {
                Section("Filtres") {
                    TextField("Nom de la recette", text: $modele.nom).autocorrectionDisabled()
                    TextField("Créateur (email)", text: $modele.createur).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                if let m = modele.message {
                    Text(m).foregroundStyle(Theme.gris)
                } else if modele.affichees.isEmpty {
                    Text("Aucune recette ne correspond.").foregroundStyle(Theme.gris)
                } else {
                    Section(Admin.accord(modele.affichees.count, "recette")) {
                        ForEach(modele.affichees) { r in carte(r) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .task { await modele.charger() }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
            .sheet(item: $edition) { EditeurRecette(modele: $0.modele) }
        }
    }

    @ViewBuilder private func carte(_ r: RecetteAdmin) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(r.nom.isEmpty ? "Sans nom" : r.nom).font(.subheadline.weight(.semibold))
                        if r.partagee { Text("· partagée").font(.caption).foregroundStyle(Theme.oliveTexte) }
                    }
                    Text(modele.meta(r)).font(.caption).foregroundStyle(Theme.gris)
                }
                Spacer()
                Button {
                    var copie = r.donnees.objet ?? [:]
                    copie["email"] = nil; copie["maj"] = nil; copie["partageePar"] = nil
                    edition = EditionOuverte(modele: ModeleEditionRecette(application: application, recette: .objet(copie), enregistrer: { recette in
                        await modele.enregistrer(r, recette: recette)
                    }, supprimer: {
                        await modele.supprimer(r)
                    }))
                } label: { Image(systemName: "pencil") }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Modifier la recette")
                Button(role: .destructive) {
                    confirmation = DemandeConfirmation(question: modele.questionSupprimer(r), destructif: true) { message = await modele.supprimer(r) }
                } label: { Image(systemName: "trash") }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Supprimer la recette")
            }
            Button {
                confirmation = DemandeConfirmation(question: modele.questionPartage(r)) { message = await modele.basculerPartage(r) }
            } label: { Text(r.partagee ? "Retirer du partage" : "Rendre accessible à tous").font(.footnote.weight(.semibold)).frame(maxWidth: .infinity) }
                .buttonStyle(.bordered)
                .tint(r.partagee ? Theme.gris : Theme.accent)
                .controlSize(.small)
            Button {
                withAnimation(.snappy) { deroulee = deroulee == r.id ? nil : r.id }
            } label: {
                Label("\(r.ingredients.count) ingrédient" + (r.ingredients.count > 1 ? "s" : ""), systemImage: deroulee == r.id ? "chevron.down" : "chevron.right").font(.caption)
            }
            .buttonStyle(.plain)
            if deroulee == r.id {
                ForEach(Array(r.lignesIngredients.enumerated()), id: \.offset) { _, ligne in
                    Text(ligne).font(.caption).foregroundStyle(Theme.gris)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Exercices

/// « Exercices » : la bibliothèque, ceux des comptes, les anciens retirés.
struct FeuilleExercicesAdmin: View {
    @State private var modele: ModeleExercicesAdmin
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    /// Le résultat d'une fusion, dit une fois sa feuille refermée.
    @State private var aDire: String?
    @State private var edition: ExerciceAdmin?
    @State private var fusion: ExerciceAdmin?

    init(modele: ModeleExercicesAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: "Exercices") {
            List {
                Section("Filtres") {
                    TextField("Nom de l'exercice", text: $modele.nom).autocorrectionDisabled()
                    TextField("Créateur (email)", text: $modele.createur).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Picker("Groupe", selection: $modele.groupe) {
                        Text("Tous les groupes").tag("")
                        ForEach(Bibliotheque.groupes, id: \.cle) { Text($0.nom).tag($0.cle) }
                    }
                    Picker("Matériel", selection: $modele.materiel) {
                        Text("Tout le matériel").tag("")
                        ForEach(Bibliotheque.materiels, id: \.cle) { Text($0.nom).tag($0.cle) }
                    }
                    Picker("Sorte", selection: $modele.sorte) {
                        ForEach(ModeleExercicesAdmin.Sorte.allCases) { Text($0.nom).tag($0) }
                    }
                    Picker("Vidéo", selection: $modele.video) {
                        Text("Avec ou sans vidéo").tag("")
                        Text("Avec vidéo").tag("avec")
                        Text("Sans vidéo").tag("sans")
                    }
                }
                if let m = modele.message {
                    Text(m).foregroundStyle(Theme.gris)
                } else {
                    let a = modele.affiches
                    if a.liste.isEmpty {
                        Text("Aucun exercice ne correspond.").foregroundStyle(Theme.gris)
                    } else {
                        Section(modele.compteur(a)) {
                            ForEach(a.liste) { e in LigneExerciceAdmin(modele: modele, exercice: e, confirmation: $confirmation, message: $message, edition: $edition, fusion: $fusion) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .task { await modele.charger() }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
            .sheet(item: $edition) { e in EditeurExerciceAdmin(modele: modele, exercice: e) }
            // Le résultat de la fusion se dit une fois la feuille refermée.
            .sheet(item: $fusion, onDismiss: {
                if let aDire { message = aDire }
                aDire = nil
            }) { e in FusionExerciceAdmin(modele: modele, source: e) { aDire = $0 } }
        }
    }
}

private struct LigneExerciceAdmin: View {
    let modele: ModeleExercicesAdmin
    let exercice: ExerciceAdmin
    @Binding var confirmation: DemandeConfirmation?
    @Binding var message: String?
    @Binding var edition: ExerciceAdmin?
    @Binding var fusion: ExerciceAdmin?

    var body: some View {
        let e = exercice
        HStack(alignment: .top, spacing: 10) {
            VignetteExercice(exerciceId: e.id, groupe: e.exercice.groupe, taille: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.exercice.nom.isEmpty ? "Sans nom" : e.exercice.nom).font(.subheadline.weight(.semibold))
                Text(modele.meta(e)).font(.caption).foregroundStyle(Theme.gris)
                if e.usages > 0 { Text("Utilisé \(e.usages) fois dans tes programmes et séances").font(.caption).foregroundStyle(Theme.gris) }
                if !e.estRetire {
                    if let v = e.videoAdmin, ModeleExercicesAdmin.estLienImage(v), modele.lienVideo(e) == nil {
                        Text("Lien d'image, pas de vidéo : remplace-le par le lien de la vidéo (il finit par .mp4)").font(.caption).foregroundStyle(Theme.alerte)
                    } else if let v = modele.lienVideo(e) {
                        Text("Vidéo : " + v).font(.caption2).foregroundStyle(Theme.gris).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                    } else if modele.videoBibliotheque(e) {
                        Text("Vidéo de démonstration de la bibliothèque").font(.caption).foregroundStyle(Theme.gris)
                    } else {
                        Text("Pas de vidéo").font(.caption).foregroundStyle(Theme.gris)
                    }
                }
            }
            Spacer(minLength: 4)
            Menu {
                if !e.estRetire { Button("Modifier", systemImage: "pencil") { edition = e } }
                Button("Fusionner vers un autre exercice", systemImage: "arrow.triangle.merge") { fusion = e }
                if e.estBaseSupprime {
                    Button("Restaurer dans la bibliothèque", systemImage: "arrow.uturn.backward") { Task { message = await modele.restaurer(e) } }
                } else if !e.estRetire {
                    Button("Supprimer", systemImage: "trash", role: .destructive) {
                        confirmation = DemandeConfirmation(question: modele.questionSupprimer(e), destructif: true) { message = await modele.supprimer(e) }
                    }
                }
            } label: {
                // Une vraie place pour le doigt, à hauteur de la vignette.
                Image(systemName: "ellipsis.circle").font(.title3).frame(width: 40, height: 46, alignment: .trailing).contentShape(Rectangle())
            }
            .accessibilityLabel("Actions sur " + e.exercice.nom)
        }
    }
}

/// Modifier un exercice : nom, groupe, secondaires, matériel, image, vidéo, faisceaux (`editerExerciceAdmin`).
private struct EditeurExerciceAdmin: View {
    let modele: ModeleExercicesAdmin
    let exercice: ExerciceAdmin
    @State private var edition: ModeleExercicesAdmin.Edition
    @State private var erreur: String?
    @State private var enCours = false
    @Environment(\.dismiss) private var fermer

    init(modele: ModeleExercicesAdmin, exercice: ExerciceAdmin) {
        self.modele = modele
        self.exercice = exercice
        _edition = State(initialValue: modele.edition(exercice))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom") { TextField("Nom", text: $edition.nom) }
                Section("Muscles") {
                    Picker("Groupe principal", selection: $edition.groupe) {
                        ForEach(Bibliotheque.groupes, id: \.cle) { Text($0.nom).tag($0.cle) }
                    }
                    ForEach(Bibliotheque.groupes.filter { $0.cle != edition.groupe }, id: \.cle) { g in
                        Toggle(g.nom, isOn: Binding(get: { edition.secondaires.contains(g.cle) }, set: { oui in
                            if oui { edition.secondaires.append(g.cle) } else { edition.secondaires.removeAll { $0 == g.cle } }
                        }))
                    }
                }
                Section("Matériel") {
                    Picker("Matériel", selection: $edition.materiel) {
                        ForEach(Bibliotheque.materiels, id: \.cle) { Text($0.nom).tag($0.cle) }
                    }
                }
                SectionFaisceauxAdmin(modele: modele, exercice: exercice, edition: $edition)
                Section {
                    TextField("https://…mp4", text: $edition.video).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: { Text("Vidéo") } footer: { Text("Le lien de la vidéo (il finit par .mp4).") }
                Section("Image d'aperçu") {
                    TextField("https://…", text: $edition.image).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                if let erreur { Section { Text(erreur).foregroundStyle(Theme.alerte) } }
            }
            .navigationTitle("Modifier l'exercice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        Task {
                            enCours = true
                            var e = edition
                            let r = await modele.enregistrer(exercice, &e)
                            edition = e
                            if let r { erreur = r; enCours = false } else { fermer() }
                        }
                    }
                    .disabled(enCours)
                }
            }
        }
    }
}

/// Les faisceaux de chaque groupe concerné : un toucher fait passer de non sollicité à principal, puis un peu.
private struct SectionFaisceauxAdmin: View {
    let modele: ModeleExercicesAdmin
    let exercice: ExerciceAdmin
    @Binding var edition: ModeleExercicesAdmin.Edition

    var body: some View {
        let groupes = Faisceaux.groupes(modele.apercu(exercice, edition))
        if !groupes.isEmpty {
            Section {
                ForEach(groupes, id: \.self) { g in
                    let n = modele.niveaux(exercice, edition, groupe: g)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(Bibliotheque.nomGroupe(g)).font(.subheadline.weight(.semibold))
                            Spacer()
                            if n.manuel {
                                Button("Revenir à l'estimation") { edition.faisceaux[g] = nil }.font(.caption).buttonStyle(.borderless)
                            } else {
                                Text("Estimation automatique").font(.caption).foregroundStyle(Theme.gris)
                            }
                        }
                        FlowFaisceaux(faisceaux: Faisceaux.table[g] ?? [], niveaux: n.niveaux) { cle in
                            var e = edition
                            modele.basculer(exercice, &e, groupe: g, faisceau: cle)
                            edition = e
                        }
                    }
                }
            } header: { Text("Faisceaux") } footer: { Text("Principal, un peu, ou non sollicité : un toucher change le niveau.") }
        }
    }
}

private struct FlowFaisceaux: View {
    let faisceaux: [Faisceaux.Faisceau]
    let niveaux: [String: Int]
    let toucher: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 6) {
            ForEach(faisceaux, id: \.cle) { f in
                let n = niveaux[f.cle] ?? 0
                Button { toucher(f.cle) } label: {
                    Text(f.court)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(n == 2 ? Theme.surAccent : n == 1 ? Theme.accent : Theme.gris)
                        .background(Capsule().fill(n == 2 ? Theme.accent : n == 1 ? Theme.accent.opacity(0.15) : Theme.creux))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(f.court + " : " + ["non sollicité", "un peu", "principal"][n])
            }
        }
    }
}

/// « Fusionner » : l'exercice qui remplacera la source partout (`ouvrirFusionExercice`).
private struct FusionExerciceAdmin: View {
    let modele: ModeleExercicesAdmin
    let source: ExerciceAdmin
    let message: (String) -> Void
    @State private var recherche = ""
    @State private var confirmation: DemandeConfirmation?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            List {
                Section { Text(modele.phraseFusion(source)).font(.footnote) }
                Section {
                    TextField("Chercher l'exercice cible", text: $recherche).autocorrectionDisabled()
                }
                let cibles = modele.ciblesFusion(source, recherche: recherche)
                if cibles.isEmpty { Text("Aucun exercice ne correspond : raccourcis la recherche.").foregroundStyle(Theme.gris) }
                ForEach(cibles) { e in
                    Button {
                        confirmation = DemandeConfirmation(question: modele.questionFusion(source, vers: e), bouton: "Fusionner") {
                            let r = await modele.fusionner(source, vers: e)
                            message(r)
                            fermer()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            VignetteExercice(exerciceId: e.id, groupe: e.groupe, taille: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.nom).font(.subheadline).foregroundStyle(Theme.encre)
                                Text(Bibliotheque.nomGroupe(e.groupe) + " · " + Bibliotheque.nomMateriel(e.materiel)).font(.caption).foregroundStyle(Theme.gris)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Fusionner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } } }
            .onAppear { if recherche.isEmpty { recherche = modele.rechercheFusion(source) } }
            .confirmationAdmin($confirmation)
        }
    }
}

// MARK: - Message à tous

/// « Message à tous » : un bandeau en haut de Repas du jour, chez chacun ; un seul à la fois.
struct FeuilleMessageAdmin: View {
    @State private var modele: ModeleMessageAdmin
    @State private var confirmation: DemandeConfirmation?
    @State private var message: String?
    @State private var fin = Date()
    @State private var avecFin = true

    init(modele: ModeleMessageAdmin) { _modele = State(initialValue: modele) }

    var body: some View {
        CadreFeuilleAdmin(titre: "Message à tous") {
            Form {
                Section {
                    TextField("Ex. : Nouvelle version : touche « Mettre à jour ».", text: Binding(get: { modele.texte }, set: { modele.texte = String($0.prefix(300)) }), axis: .vertical)
                        .lineLimit(3...6)
                } header: { Text("Message") } footer: { Text(modele.compteur) }
                Section("Ton") {
                    Picker("Ton", selection: $modele.important) {
                        Text("Info").tag(false)
                        Text("Important").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Bouton") {
                    Picker("Bouton", selection: $modele.bouton) {
                        Text("Aucun").tag("")
                        Text("Mettre à jour").tag("maj")
                        Text("Lien").tag("lien")
                    }
                    .pickerStyle(.segmented)
                    if modele.bouton == "lien" {
                        TextField("https://…", text: $modele.lien).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                }
                Section("Pour") {
                    Picker("Pour", selection: $modele.pourPro) {
                        Text("Tout le monde").tag(false)
                        Text("Comptes Pro").tag(true)
                    }
                    Toggle("Date de fin", isOn: $avecFin)
                    if avecFin { DatePicker("Jusqu'au", selection: $fin, displayedComponents: .date) }
                }
                Section("Aperçu") { BandeauAnnonce(annonce: modele.apercu, fermer: nil).ligneDeCartes() }
                Section {
                    Button(modele.titrePublier) {
                        if let e = modele.empechement { message = e; return }
                        modele.jusqua = avecFin ? Jours.jour(fin) : ""
                        confirmation = DemandeConfirmation(question: modele.question, bouton: "Publier") { message = await modele.publier() }
                    }
                    .disabled(!modele.publiable)
                }
                Section("En ce moment") {
                    if let a = modele.actuel {
                        Text(modele.enLigne).font(.caption).foregroundStyle(Theme.gris)
                        BandeauAnnonce(annonce: a, carte: false, fermer: nil)
                        Button("Retirer ce message", role: .destructive) { Task { message = await modele.retirer() } }
                    } else if let m = modele.message {
                        Text(m).foregroundStyle(Theme.gris)
                    }
                }
            }
            .task {
                fin = JourCivil.date(modele.jusqua) ?? Date()
                await modele.charger()
            }
            .confirmationAdmin($confirmation)
            .messageAdmin($message)
        }
    }
}

/// Le message de l'administrateur en haut de Repas du jour (`annonceHTML`) : « Important · Askēsis », le texte, son
/// bouton, et la croix qui le ferme pour de bon sur cet appareil.
struct BandeauAnnonce: View {
    let annonce: Annonce
    /// Sans sa carte, dans une ligne de liste déjà blanche.
    var carte = true
    let fermer: (() -> Void)?
    @Environment(\.openURL) private var ouvrir

    var body: some View {
        if carte {
            contenu
                .padding(14)
                .carteOlive(22)
                .overlay { if annonce.important { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.alerte.opacity(0.45), lineWidth: 1.5) } }
        } else {
            contenu
        }
    }

    private var contenu: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "megaphone.fill")
                .font(.subheadline)
                .foregroundStyle(annonce.important ? Theme.alerte : Theme.encre)
                .frame(width: 30, height: 30)
                .background(Circle().fill((annonce.important ? Theme.alerte : Theme.encre).opacity(0.14)))
            VStack(alignment: .leading, spacing: 4) {
                Text((annonce.important ? "Important · " : "") + "Askēsis").font(.caption2.weight(.bold)).foregroundStyle(Theme.gris)
                Text(annonce.texte).font(.subheadline)
                if let l = annonce.lien, let url = URL(string: l) {
                    Button("Ouvrir le lien") { ouvrir(url) }.font(.footnote.weight(.semibold))
                }
            }
            Spacer(minLength: 4)
            if let fermer {
                Button(action: fermer) { Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(Theme.gris).toucherLarge(14) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fermer le message")
            }
        }
    }
}
