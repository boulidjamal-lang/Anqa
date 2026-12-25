import SwiftUI
import UIKit
import AskesisCoeur

/// Une valeur en cours de saisie : la charge ou les répétitions d'une série, un palier, la plage visée, le tempo, une note.
struct ValeurASaisir: Identifiable {
    enum Cible {
        case serie(ei: Int, si: Int, champ: Entrainement.Champ)
        case palier(ei: Int, si: Int, pi: Int, champ: Entrainement.Champ)
        case plage(ei: Int)
        case tempo(ei: Int)
        case note(ei: Int)
        case notesSeance
        /// Dans l'éditeur de programme : une série, la plage visée, le tempo d'un exercice.
        case serieProgramme(i: Int, si: Int, champ: Entrainement.Champ)
        case plageProgramme(i: Int)
        case tempoProgramme(i: Int)
    }

    let id = UUID()
    let titre: String
    let depart: String
    /// Ce qu'on attend : « kg », « répétitions », « secondes, ou 1:30 »…
    let aide: String
    let clavier: UIKeyboardType
    var longue = false
    let cible: Cible
}

/// Le choix d'un exercice dans la bibliothèque : pour l'ajouter, ou pour en remplacer un.
struct ChoixDExercice: Identifiable {
    let id = UUID()
    /// Le rang de l'exercice à remplacer, et son identifiant dans la bibliothèque.
    let remplace: Int?
    var ancien: String?
}

/// Une fenêtre ouverte depuis la page de la séance. Elles se présentent toutes au niveau de l'écran : attachées dans la page
/// qui défile, elles ne s'ouvraient pas (le bouton semblait sans effet).
enum FeuilleDeSeance: Identifiable {
    case video(String, nom: String)
    case aideTempo(String)
    case inviter

    var id: String {
        switch self {
        case .video(let video, _): return "video-" + video
        case .aideTempo: return "tempo"
        case .inviter: return "inviter"
        }
    }
}

/// Des exercices à faire à la suite : un seul, ou plusieurs liés en superset.
struct GroupeDExercices: Identifiable {
    let exercices: [Entrainement.VueExercice]
    var id: Int { exercices.first?.id ?? -1 }
}

/// La séance en train de se faire, en plein écran : les exercices, la série à faire en grand, le repos, puis le bilan.
struct EcranSeanceEnCours: View {
    let modele: ModeleSeance
    let fermer: () -> Void
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(Application.self) private var application
    @State private var valeur: ValeurASaisir?
    @State private var choix: ChoixDExercice?
    @State private var fiche: ExerciceOuvert?
    @State private var feuille: FeuilleDeSeance?
    @State private var touches = 0
    @State private var reordre = Reordre()
    /// Le dernier battement du chrono (dans un objet : le changer ne redessine pas la séance chaque seconde).
    private final class Battement {
        var dernier = Date.distantPast
        /// La dernière fois qu'on a touché à la séance : l'écran reste allumé quelques minutes après.
        var touchee = Date()
    }
    @State private var battement = Battement()
    @AppStorage(EcranAllume.cle) private var garderAllume = true
    @Environment(\.scenePhase) private var phase
    private let horloge = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            Group {
                if let bilan = modele.bilan {
                    VueBilan(bilan: bilan) {
                        // Pour une séance sans programme, la proposition « en faire un programme » suit le bilan.
                        modele.fermerBilan()
                        fermer()
                    }
                } else if let vue = modele.ecran {
                    seance(vue)
                } else {
                    Color.clear.onAppear(perform: fermer)
                }
            }
        }
        .onReceive(horloge) { _ in battre() }
        // La séance à l'écran sonne elle-même à la fin d'un repos ; ailleurs, c'est la notification.
        .onAppear { CentreNotifications.partage.seanceALEcran = true }
        .onDisappear {
            CentreNotifications.partage.seanceALEcran = false
            EcranAllume.garder(false)
        }
        // Une série cochée, une charge changée, le retour dans l'app : l'écran repart pour quelques minutes.
        .onChange(of: modele.ecran) { _, _ in battement.touchee = Date() }
        .onChange(of: phase) { _, nouvelle in if nouvelle == .active { battement.touchee = Date() } }
        .questionDeSeance(modele, active: true)
        .alert("Séance", isPresented: Binding(get: { modele.message != nil }, set: { _ in modele.message = nil })) {
            Button("OK", role: .cancel) { modele.message = nil }
        } message: {
            Text(modele.message ?? "")
        }
        .sensoryFeedback(.success, trigger: modele.sonneries)
        .sensoryFeedback(.impact(weight: .light), trigger: touches)
        .ficheExercice(modele, $fiche)
        .sheet(item: $valeur) { saisie in
            FeuilleValeur(valeur: saisie) { texte in appliquer(saisie, texte) }
        }
        .sheet(item: $choix) { demande in
            ChoixExercice(modele: modele, remplace: demande.ancien) { id in
                if let rang = demande.remplace { modele.remplacerExercice(rang, par: id) } else { modele.ajouterExercice(id) }
            }
        }
        .sheet(item: $feuille) { f in
            switch f {
            case .video(let video, let nom): VideoZoom(video: video, nom: nom)
            case .aideTempo(let tempo): FeuilleAideTempo(tempo: tempo).presentationDetents([.medium, .large])
            case .inviter: FeuilleInviterDuo()
            }
        }
        .task {
            // Pour les captures : la bibliothèque ouverte.
            if demonstration == "exercices" { choix = ChoixDExercice(remplace: nil) }
        }
    }

    /// Chaque seconde : le chrono, les repos. Celui qui finit sonne et vibre ; fini pendant l'absence (au retour dans l'app), il a
    /// déjà sonné par sa notification.
    private func battre() {
        let avant = modele.sonneries
        modele.tic()
        if modele.sonneries != avant, Date().timeIntervalSince(battement.dernier) < 3 { SonFinDeRepos.jouer() }
        battement.dernier = Date()
        EcranAllume.garder(garderAllume && modele.bilan == nil && Date().timeIntervalSince(battement.touchee) < EcranAllume.duree)
    }

    private func appliquer(_ saisie: ValeurASaisir, _ texte: String) -> String? {
        switch saisie.cible {
        case .serie(let ei, let si, let champ): modele.saisir(ei, si, champ, texte)
        case .palier(let ei, let si, let pi, let champ): modele.modifierPalier(ei, si, pi, champ, texte)
        case .plage(let ei): modele.changerPlage(ei, texte)
        case .tempo(let ei): modele.changerTempo(ei, texte)
        case .note(let ei): modele.noter(ei, texte)
        case .notesSeance: modele.noterSeance(texte)
        case .serieProgramme, .plageProgramme, .tempoProgramme: break
        }
        return modele.prendreMessage()
    }

    private func groupes(_ vue: Entrainement.Vue) -> [GroupeDExercices] {
        var sortie: [GroupeDExercices] = []
        var i = 0
        for taille in vue.blocs {
            let fin = min(i + taille, vue.exercices.count)
            if i < fin { sortie.append(GroupeDExercices(exercices: Array(vue.exercices[i..<fin]))) }
            i = fin
        }
        return sortie
    }

    @ViewBuilder
    private func seance(_ vue: Entrainement.Vue) -> some View {
        // L'astuce de la séance en cours : le volume de la semaine, les séries, retirer ou remplacer, terminer.
        let astuce = application.astuce(ecran: "seance", partie: "session", presentes: Set(
            (modele.corpsEnCours != nil ? ["session-volume"] : []) + (vue.exercices.isEmpty ? [] : ["session-series", "session-glisser"]) + ["session-terminer"]))
        ScrollViewReader { defilement in
            let defiler = { defilement.montrerAstuce() }
            ScrollView {
                VStack(spacing: 14) {
                    EnTeteSeance(vue: vue)
                    BandeauNotifications()
                    ZoneDuo { feuille = .inviter }
                    if let corps = modele.corpsEnCours {
                        EmplacementAstuce(affichee: astuce, id: "session-volume", defiler: defiler)
                        CarteCorpsSeance(corps: corps, femme: modele.femme)
                    }
                    if vue.exercices.isEmpty {
                        Text("Ajoute un premier exercice pour commencer.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.gris)
                            .padding(.vertical, 24)
                    }
                    EmplacementAstuce(affichee: astuce, id: "session-series", defiler: defiler)
                    EmplacementAstuce(affichee: astuce, id: "session-glisser", defiler: defiler)
                    ForEach(groupes(vue)) { groupe in
                        if groupe.exercices.count > 1 {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Superset — enchaîne les exercices sans repos entre eux", systemImage: "link")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.gris)
                                ForEach(groupe.exercices) { exercice in
                                    bloc(exercice, vue, defilement)
                                }
                            }
                            .padding(10)
                            .background(Theme.brun.opacity(0.16), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        } else {
                            ForEach(groupe.exercices) { exercice in
                                bloc(exercice, vue, defilement)
                            }
                        }
                    }
                    Button {
                        choix = ChoixDExercice(remplace: nil)
                    } label: {
                        Label("Ajouter un exercice", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.bordered)
                    Button {
                        valeur = ValeurASaisir(titre: "Note de séance", depart: vue.notes, aide: "Sensations, forme du jour…", clavier: .default, longue: true, cible: .notesSeance)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "note.text")
                            Text(vue.notes.isEmpty ? "Note de séance" : vue.notes)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .font(.subheadline)
                        .foregroundStyle(vue.notes.isEmpty ? Theme.gris : Theme.encre)
                        .padding(14)
                        .carteOlive(16)
                    }
                    .buttonStyle(.plain)
                    EmplacementAstuce(affichee: astuce, id: "session-terminer", defiler: defiler)
                    Button {
                        modele.terminer()
                    } label: {
                        Label("Terminer la séance", systemImage: "flag.checkered")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(BoutonOlive())
                    .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollDisabled(reordre.actif)
            .onChange(of: modele.aMontrer) { _, rang in
                guard let rang else { return }
                if let exercice = modele.vue?.exercices.first(where: { $0.rang == rang }) {
                    withAnimation { defilement.scrollTo("exercice-\(exercice.id)", anchor: .top) }
                }
                modele.oublierAMontrer()
            }
            .animation(.snappy, value: astuce?.astuce.id)
        }
        .overlay { VoileDeplacement(reordre: reordre) }
        .background(Theme.fond.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: fermer) {
                    Image(systemName: "chevron.down")
                }
                .accessibilityLabel("Réduire la séance")
            }
            ToolbarItem(placement: .principal) {
                TitreDeSeance(modele: modele)
            }
            ToolbarItem(placement: .topBarTrailing) {
                OptionsDeSeance(modele: modele, plusieurs: vue.exercices.count > 1)
            }
        }
        .overlay(alignment: .top) {
            if let fete = modele.fete {
                BandeauDuHaut(symbole: "trophy.fill", titre: fete.titre, detail: fete.detail)
                    .task(id: fete) {
                        try? await Task.sleep(for: .seconds(4))
                        if !Task.isCancelled { withAnimation { modele.oublierFete() } }
                    }
            }
        }
        // Un encouragement, le partenaire qui arrive, son record : ils se lisent sans quitter la séance.
        .annoncesDesGymbros()
        .safeAreaInset(edge: .bottom) {
            if let annulation = modele.annulation {
                HStack(spacing: 12) {
                    Text(annulation.message).font(.subheadline).lineLimit(2)
                    Spacer()
                    Button("Annuler") {
                        withAnimation { modele.annuler() }
                    }
                    .fontWeight(.semibold)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.regularMaterial, in: Capsule())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: annulation) {
                    try? await Task.sleep(for: .seconds(6))
                    if !Task.isCancelled { withAnimation { modele.oublierAnnulation() } }
                }
            }
        }
        .animation(.default, value: modele.annulation)
        .animation(.default, value: modele.fete)
    }

    /// Les exercices de la séance, réduits à leur nom : ce qui s'affiche pendant qu'on en déplace un.
    private func lignesADeplacer() -> [LigneADeplacer] {
        guard let vue = modele.vue else { return [] }
        return groupes(vue).flatMap { groupe in
            groupe.exercices.map { x in
                LigneADeplacer(id: x.id, exerciceId: x.exerciceId, groupe: x.groupe, nom: x.nom, detail: (groupe.exercices.count > 1 ? "Superset · " : "") + x.progression)
            }
        }
    }

    /// Pose un exercice à sa nouvelle place et l'amène à l'écran.
    private func poser(_ id: Int, _ delta: Int, _ defilement: ScrollViewProxy) {
        withAnimation { modele.deplacer(exercice: id, de: delta) }
        let deplie = modele.vue?.exercices.first { $0.id == id }?.replie == false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            withAnimation { defilement.scrollTo("exercice-\(id)", anchor: deplie ? .top : .center) }
        }
    }

    private func bloc(_ exercice: Entrainement.VueExercice, _ vue: Entrainement.Vue, _ defilement: ScrollViewProxy) -> some View {
        BlocExercice(modele: modele, exercice: exercice, dernier: exercice.rang == vue.exercices.count - 1,
                     reordre: reordre, lignes: lignesADeplacer, poser: { id, delta in poser(id, delta, defilement) }, montrer: { feuille = $0 }, fiche: {
            if let id = exercice.exerciceId { fiche = ExerciceOuvert(id: id) }
        }) { saisie in
            valeur = saisie
        } remplacer: {
            choix = ChoixDExercice(remplace: exercice.rang, ancien: exercice.exerciceId)
        } touche: {
            touches += 1
        }
        .equatable()
        // Le repère de l'exercice, jamais son rang : quand un exercice part, le suivant prend son rang, et l'écran gardait
        // alors le bloc parti en effaçant celui d'après.
        .id("exercice-\(exercice.id)")
        .transition(Effacement())
    }
}

/// Le nom de la séance et son chrono, dans la barre : à part, pour que la barre ne se refasse pas chaque seconde.
private struct TitreDeSeance: View {
    let modele: ModeleSeance

    var body: some View {
        VStack(spacing: 1) {
            Text(modele.vue?.titre ?? "").font(.headline).lineLimit(1)
            Text(modele.vue?.chrono ?? "").font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Le « … » de la séance : tout replier, tout déplier, abandonner.
private struct OptionsDeSeance: View {
    let modele: ModeleSeance
    let plusieurs: Bool

    var body: some View {
        MenuFixe(cle: ["\(plusieurs)"]) {
            if plusieurs {
                Button { modele.replierTous(true) } label: { Label("Tout replier", systemImage: "rectangle.compress.vertical") }
                Button { modele.replierTous(false) } label: { Label("Tout déplier", systemImage: "rectangle.expand.vertical") }
            }
            Button(role: .destructive) { modele.demanderAbandon() } label: { Label("Abandonner la séance", systemImage: "trash") }
        } bouton: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Options de la séance")
    }
}

/// Le haut de l'écran : où en est la séance.
struct EnTeteSeance: View {
    let vue: Entrainement.Vue

    var body: some View {
        if !vue.progression.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(vue.progression).font(.subheadline.weight(.semibold)).monospacedDigit()
                GeometryReader { geometrie in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.ombreCarte)
                        Capsule().fill(Theme.olive).frame(width: max(8, geometrie.size.width * vue.avancement))
                    }
                }
                .frame(height: 10)
                .animation(.easeOut(duration: 0.3), value: vue.avancement)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Une valeur à taper : un champ, « OK ».
struct FeuilleValeur: View {
    let valeur: ValeurASaisir
    /// Applique la valeur ; rend ce qu'il faut dire quand elle ne se lit pas (la feuille reste ouverte pour la corriger).
    let valider: (String) -> String?
    @Environment(\.dismiss) private var fermer
    @State private var texte = ""
    @State private var refus: String?
    @FocusState private var actif: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if valeur.longue {
                        TextField(valeur.aide, text: $texte, axis: .vertical)
                            .lineLimit(3...8)
                            .focused($actif)
                    } else {
                        TextField(valeur.aide, text: $texte)
                            .keyboardType(valeur.clavier)
                            .font(.title2)
                            .monospacedDigit()
                            .focused($actif)
                            .onSubmit(terminer)
                    }
                } footer: {
                    if let refus {
                        Text(refus).foregroundStyle(Theme.alerte)
                    } else if !valeur.longue {
                        Text(valeur.aide)
                    }
                }
            }
            .navigationTitle(valeur.titre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { BoutonAnnuler() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("OK", action: terminer).fontWeight(.semibold)
                }
            }
        }
        // Une note écrite ; un simple nombre, lui, se retape.
        .gardeLaSaisie(valeur.longue && texte != valeur.depart && actif)
        // Plus haute quand elle a quelque chose à dire : la phrase tient sous le champ.
        .presentationDetents(valeur.longue ? [.medium] : [.height(refus == nil ? 230 : 290)])
        .onAppear {
            texte = valeur.depart
            actif = true
        }
    }

    private func terminer() {
        refus = valider(texte)
        if refus == nil { fermer() }
    }
}

/// La bibliothèque d'exercices : chercher, filtrer par muscle et par matériel, choisir. L'ordre est celui de
/// l'appli web : les noms qui commencent par la recherche, les grands classiques, puis l'alphabet.
struct ChoixExercice: View {
    let modele: ModeleSeance
    /// L'exercice qu'on remplace (ses proches sont proposés d'abord), ou rien.
    var remplace: String?
    /// Ce qu'on fait de l'exercice choisi ; rien : on feuillette la bibliothèque, un toucher ouvre la fiche.
    let choisir: ((String) -> Void)?
    @Environment(\.dismiss) private var fermer
    @State private var recherche = ""
    @State private var groupe = ""
    @State private var materiel = ""
    @State private var onglet: Carnet.ChoixExercices.Onglet = .tous
    @State private var fiche: ExerciceOuvert?
    @State private var perso: ModeleSeance.ExercicePerso?
    /// Monte quand un exercice vient d'être créé ou modifié : la liste se relit.
    @State private var version = 0

    var body: some View {
        NavigationStack {
            let _ = version
            let resultats = modele.choix(recherche: recherche, groupe: groupe, materiel: materiel, onglet: onglet)
            let proches = remplace != nil && recherche.isEmpty && groupe.isEmpty && materiel.isEmpty && onglet == .tous ? modele.similaires(remplace ?? "") : []
            List {
                Section {
                    Picker("Afficher", selection: $onglet) {
                        ForEach(Carnet.ChoixExercices.Onglet.allCases) { Text($0.nom).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            puce("Tous", active: groupe.isEmpty) { groupe = "" }
                            ForEach(Bibliotheque.groupes.map { $0.cle }, id: \.self) { cle in
                                puce(Bibliotheque.nomGroupe(cle), active: groupe == cle) { groupe = cle }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                }
                if !proches.isEmpty {
                    Section("Exercices similaires") {
                        ForEach(proches) { ligne($0) }
                    }
                }
                Section {
                    if let vide = resultats.vide {
                        Text(vide).foregroundStyle(Theme.gris)
                    }
                    ForEach(resultats.principaux) { ligne($0) }
                } header: {
                    Text(proches.isEmpty ? resultats.compte : "Toute la bibliothèque")
                }
                if !resultats.secondaires.isEmpty {
                    Section(resultats.titreSecondaires) {
                        ForEach(resultats.secondaires) { ligne($0) }
                    }
                }
                Section {
                    Button {
                        perso = ModeleSeance.ExercicePerso()
                    } label: {
                        Label("Créer un exercice personnalisé", systemImage: "plus")
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher un exercice")
            .navigationTitle(choisir == nil ? "Bibliothèque" : "Exercices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Fermer") { fermer() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Matériel", selection: $materiel) {
                            Text("Tout matériel").tag("")
                            ForEach(Bibliotheque.materiels.map { $0.cle }, id: \.self) { cle in
                                Text(Bibliotheque.nomMateriel(cle)).tag(cle)
                            }
                        }
                        Divider()
                        Button {
                            perso = ModeleSeance.ExercicePerso()
                        } label: {
                            Label("Créer un exercice personnalisé", systemImage: "plus")
                        }
                    } label: {
                        Image(systemName: materiel.isEmpty ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                    .accessibilityLabel("Filtrer par matériel ; créer un exercice")
                }
            }
            .sheet(item: $fiche, onDismiss: { version += 1 }) { ouvert in
                FeuilleExercice(modele: modele, exercice: ouvert.id, onglet: ouvert.onglet)
            }
            .sheet(item: $perso, onDismiss: { version += 1 }) { exercice in
                FeuilleExercicePerso(modele: modele, exercice: exercice)
            }
        }
    }

    private func puce(_ nom: String, active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(nom)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(active ? Theme.surAccent : Theme.encre)
                .background(active ? Theme.accent : Theme.creux, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func ligne(_ exercice: Carnet.ChoixExercices.Ligne) -> some View {
        HStack(spacing: 10) {
            VignetteExercice(exerciceId: exercice.id, groupe: exercice.groupe, taille: 50)
            Button {
                if let choisir {
                    choisir(exercice.id)
                    fermer()
                } else {
                    fiche = ExerciceOuvert(id: exercice.id)
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(exercice.nom)
                        if let niveau = exercice.niveau {
                            Text(niveau.nom)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .foregroundStyle(Theme.surOlive)
                                .background(JaugeForce.couleur(niveau.rang), in: Capsule())
                                .accessibilityLabel("Niveau \(niveau.nom)")
                        }
                    }
                    muscles(exercice)
                    Text(exercice.sousTitre).font(.footnote).foregroundStyle(Theme.gris)
                    if let jauge = exercice.jauge {
                        HStack(spacing: 8) {
                            if let position = jauge.position {
                                ProgressView(value: min(max(position, 0), 100), total: 100)
                                    .tint(JaugeForce.couleur(jauge.rang))
                                    .frame(width: 64)
                                    .accessibilityHidden(true)
                            }
                            Text(jauge.texte).font(.footnote).foregroundStyle(Theme.gris)
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if choisir != nil {
                Button {
                    fiche = ExerciceOuvert(id: exercice.id)
                } label: {
                    Image(systemName: "info.circle").font(.title3).foregroundStyle(Theme.accent).frame(width: 36, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fiche de \(exercice.nom)")
            } else {
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
    }

    /// Le muscle principal, puis ceux qui travaillent aussi.
    private func muscles(_ exercice: Carnet.ChoixExercices.Ligne) -> some View {
        let suite = exercice.secondaires.isEmpty ? "" : " · " + exercice.secondaires
        return (Text(exercice.principal).fontWeight(.semibold).foregroundStyle(Theme.encre.opacity(0.8)) + Text(suite).foregroundStyle(Theme.gris))
            .font(.footnote)
    }
}

/// L'écran qui reste allumé pendant la séance : les mains prises ou en sueur, on ne déverrouille pas entre deux séries. Huit
/// minutes sans rien toucher (séance oubliée), il s'éteint comme d'habitude.
@MainActor
enum EcranAllume {
    static let cle = "ecran_allume_seance"
    static let duree: TimeInterval = 8 * 60

    static func garder(_ oui: Bool) {
        if UIApplication.shared.isIdleTimerDisabled != oui { UIApplication.shared.isIdleTimerDisabled = oui }
    }
}
