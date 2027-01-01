import SwiftUI
import UIKit
import AskesisCoeur

/// Une séance passée ouverte en détail.
struct SeancePassee: Identifiable {
    let rang: Int
    let detail: Carnet.DetailSeance
    var id: Int { rang }
}

/// L'onglet « Séance » : la séance à faire, les programmes, les séances passées — et la séance en cours.
struct EcranSeance: View {
    /// Le + de la barre d'onglets touché ici (un compteur) : la séance à ajouter s'ouvre, musculation ou cardio selon ce qu'on regarde.
    var ajoutDemande = 0
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleSeance?
    @State private var apercu: Carnet.ApercuProgramme?
    @State private var passee: SeancePassee?
    /// La séance en cours, en plein écran.
    @State private var enGrand = false
    /// La séance en grand couvre encore l'écran (elle met un instant à se refermer) : une question attend qu'elle soit partie.
    @State private var couverte = false
    /// Ce qui suit une feuille, une fois refermée : iOS n'ouvre rien tant qu'elle se referme.
    @State private var suite: (() -> Void)?
    @State private var bibliotheque = false
    @State private var fiche: ExerciceOuvert?
    @State private var perso: ModeleSeance.ExercicePerso?
    /// Musculation ou cardio : le choix est gardé d'une ouverture à l'autre.
    @AppStorage("seance_mode") private var mode = "muscu"
    /// Pour les captures : le mode montré, sans toucher au choix gardé.
    @State private var modeDeDemonstration: String?
    /// La séance cardio ouverte dans sa fenêtre.
    @State private var saisieCardio: SaisieCardio?
    /// « Ajouter une séance » : un programme déjà créé, ou une nouvelle séance.
    @State private var ajoutOuvert = false
    /// Une séance déjà faite, à noter après coup ; et le choix du programme dont elle vient.
    @State private var dejaFaite: EditionSeance?
    @State private var choixPassee = false
    /// Les réglages musculation ouverts sur une de leurs pages.
    @State private var reglages: FeuilleReglagesMuscu.Page?
    /// Gymbro, ouvert par la rangée du haut (l'activité, un ami, ou l'ajout d'un nom).
    @State private var gymbro: OuvertureGymbro?
    @State private var programmeIA = false
    @State private var aideRoutine = false
    /// Les séances passées : repliées à l'ouverture de l'app, dépliées d'un toucher.
    @State private var seancesDepliees = false
    /// Pour les captures : l'écran verrouillé de la séance en cours (l'activité en direct).
    @State private var apercuVerrou = false

    private var modeAffiche: Binding<String> {
        Binding(get: { modeDeDemonstration ?? mode }, set: { choix in
            if modeDeDemonstration != nil { modeDeDemonstration = choix } else { mode = choix }
        })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let modele {
                    contenu(modele)
                } else {
                    AttenteDePage()
                }
            }
            .navigationTitle("Séance")
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            guard modele == nil else { return }
            let ecran = ModeleSeance(application: application)
            modele = ecran
            preparerDemonstration(ecran)
            ouvrirDemande(ecran)
            // Une séance laissée en plan depuis plus de 30 min : l'app a pu s'ouvrir pour elle (« Séance en pause »).
            ecran.auRetour()
            if demonstration == "reglages-seance" { reglages = .seance }
            if demonstration == "seances-prevues" { reglages = .jours }
            if (demonstration ?? "").hasPrefix("programme-ia") { programmeIA = true }
        }
        // Pour les captures : l'écran Gymbro ouvert.
        .task { if (demonstration ?? "").hasPrefix("gymbro") { try? await Task.sleep(for: .milliseconds(900)); gymbro = .activite } }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: application.seanceDemandee) { _, _ in if let modele { ouvrirDemande(modele) } }
        .auPlusDeLaBarre(ajoutDemande, pret: modele != nil, ouvrir: ajouterUneSeance)
        .onChange(of: phase) { _, nouvelle in
            guard nouvelle == .active else { return }
            modele?.rafraichir()
            modele?.auRetour()
        }
    }

    /// La fiche d'une séance cardio quand on regarde le cardio, sinon le choix de la séance de musculation.
    private func ajouterUneSeance() {
        if modeAffiche.wrappedValue == "cardio" { saisieCardio = modele?.nouvelleSortie() } else { ajoutOuvert = true }
    }

    /// Ce que le coach de Repas demande d'ouvrir ici : le programme à faire, ou la saisie du cardio.
    private func ouvrirDemande(_ ecran: ModeleSeance) {
        guard let demande = application.seanceDemandee else { return }
        application.seanceDemandee = nil
        // La demande vient souvent d'une feuille qui se referme (invitation, Gymbro) : ce qu'elle ouvre attend qu'elle soit partie.
        Task { @MainActor in
            await attendreLesFeuillesRefermees()
            ouvrir(demande, ecran)
        }
    }

    private func ouvrir(_ demande: String, _ ecran: ModeleSeance) {
        if demande == "cardio" {
            mode = "cardio"
            saisieCardio = ecran.nouvelleSortie()
        } else if demande == "encours" {
            mode = "muscu"
            ecran.rafraichir()
            if ecran.enCours { enGrand = true }
        } else if demande == "ajout" {
            mode = "muscu"
            ajoutOuvert = true
        } else if demande == "muscu" || demande == "cardio-onglet" {
            mode = demande == "muscu" ? "muscu" : "cardio"
        } else if demande.hasPrefix("passee:"), let rang = Int(demande.dropFirst("passee:".count)) {
            // Une charge à vérifier, demandée par Progrès.
            mode = "muscu"
            ecran.rafraichir()
            if let d = ecran.detail(rang) { passee = SeancePassee(rang: rang, detail: d) }
        } else if demande.hasPrefix("programme:") {
            let id = String(demande.dropFirst("programme:".count))
            mode = "muscu"
            if let rang = ecran.programmes.first(where: { $0.id == id })?.rang { apercu = ecran.apercu(rang) }
        }
    }

    /// Pour les captures : un programme ouvert, une séance en cours, son bilan, une séance passée.
    private func preparerDemonstration(_ ecran: ModeleSeance) {
        switch demonstration {
        case "programme":
            apercu = ecran.apercu(0)
        case "edition":
            ecran.modifierProgramme("p-haut")
        case "passee":
            if let d = ecran.detail(0) { passee = SeancePassee(rang: 0, detail: d) }
        case "correction":
            dejaFaite = ecran.correction(seance: 0)
        case "seance-deja-faite":
            dejaFaite = ecran.seancePassee(programme: "p-haut")
        case "fiche":
            fiche = ExerciceOuvert(id: "e1", onglet: .resume)
        case "consignes":
            fiche = ExerciceOuvert(id: "e1", onglet: .instructions)
        case "consignes-geste":
            // Un exercice qui a son geste à l'encre.
            fiche = ExerciceOuvert(id: "e295", onglet: .instructions)
        case "perso":
            var exemple = ModeleSeance.ExercicePerso()
            exemple.nom = "Tirage maison"
            exemple.groupe = "dos"
            exemple.secondaires = ["biceps"]
            exemple.materiel = "poulie"
            perso = exemple
        case "cardio":
            modeDeDemonstration = "cardio"
        case "saisiecardio", "saisiecardio-fin":
            modeDeDemonstration = "cardio"
            saisieCardio = ecran.nouvelleSortie()
        case "notification":
            // Des repos de quinze secondes (le plus court) aux deux premiers exercices : le test attend leur notification.
            ecran.demarrer(programme: "p-haut")
            ecran.appliquerSuggestion(0)
            for ei in 0...1 { ecran.ajusterRepos(ei, -600) }
            enGrand = true
        case "encours", "encours-repos", "encours-tout", "encours-geste", "encours-duo", "exercices", "bilan", "astuces-encours", "verrou", "notifications-coupees":
            ecran.demarrer(programme: "p-haut")
            // Pour les captures : les astuces de la séance en cours, relancées.
            if demonstration == "astuces-encours" { application.relancerAstuces(groupe: "muscu", ouvrir: false) }
            // Pour les captures : une séance à deux avec @lea.muscu, déjà acceptée.
            if demonstration == "encours-duo" { application.entrainement?.definirDuo(DuoEnCours(id: "duo-demo-2", pseudo: "lea.muscu", hote: true, statut: .acceptee)) }
            ecran.appliquerSuggestion(0)
            ecran.valider(0, 0)
            ecran.choisirRir(0, 0, 2)
            ecran.valider(0, 1)
            if demonstration == "bilan" {
                for ei in 0..<5 {
                    for si in 0..<3 where !(ei == 0 && si < 2) { ecran.valider(ei, si) }
                }
                ecran.terminer()
            }
            if demonstration == "verrou" { apercuVerrou = true; return }
            // Le repos qui vient de partir : à part, pour sa propre photo.
            if demonstration != "encours-repos" {
                ecran.passerRepos()
                ecran.oublierFete()
            }
            // Le dernier exercice du programme a son geste à l'encre (l'extension des triceps à la corde).
            if demonstration == "encours-geste", let dernier = ecran.scene?.segments.last { ecran.allerA(exercice: dernier.id) }
            enGrand = true
        case "astuces-seance":
            application.relancerAstuces(groupe: "muscu", ouvrir: false)
        case "ajout-seance":
            ajoutOuvert = true
        default:
            break
        }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleSeance) -> some View {
        // L'astuce de l'écran : le choix musculation / cardio, puis, en musculation, la semaine, les programmes, l'IA.
        let muscu = modeAffiche.wrappedValue != "cardio"
        let astuce = application.astuce(ecran: "seance", presentes: muscu
            ? Set(["seance-mode", "seance-programmes"] + (modele.corps != nil ? ["seance-corps"] : []) + (application.iaPourProgramme ? ["seance-ia"] : []))
            : ["seance-mode"])
        ScrollViewReader { defilement in
        let defiler = { defilement.montrerAstuce() }
        List {
            SectionAstuce(affichee: astuce, id: "seance-mode", defiler: defiler)
            Section {
                RangeeGymbros { gymbro = $0 }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .id("haut")
            }
            // L'écart avec la suite est au bas de la rangée des gymbros.
            .listSectionSpacing(0)
            // Son chrono change chaque seconde : à part, sinon l'écran entier se referait, et la séance ouverte par-dessus avec lui.
            MorceauVivant {
                if let vue = modele.vue {
                    Section {
                        Button {
                            enGrand = true
                        } label: {
                            CarteSeanceEnCours(vue: vue)
                        }
                        .buttonStyle(.plain)
                        .ligneDeCartes()
                    }
                }
            }
            if modeAffiche.wrappedValue == "cardio", let cardio = modele.cardio {
                SectionsCardio(ecran: cardio) {
                    saisieCardio = modele.nouvelleSortie()
                } ouvrir: { ligne in
                    saisieCardio = modele.saisieCardio(jour: ligne.jour, index: ligne.index)
                }
            } else {
                musculation(modele, astuce: astuce, defiler: defiler)
            }
        }
        .animation(.snappy, value: astuce?.astuce.id)
        // Musculation / Cardio se change même au bas de la page : l'autre commence par son début.
        .onChange(of: modeAffiche.wrappedValue) { _, _ in defilement.scrollTo("haut", anchor: .top) }
        // « Astuces de la musculation » (Profil › Aide) : la première vient à l'écran.
        .onChange(of: application.astucesRelancees) { _, _ in defilement.montrerAstuce() }
        .task {
            // Pour les captures : le corps de la semaine, entier.
            guard ["seance-corps", "seance-femme"].contains(demonstration ?? "") else { return }
            try? await Task.sleep(for: .milliseconds(800))
            defilement.scrollTo("semaine", anchor: .center)
        }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(EcartOnglet.cartes)
        .contentMargins(.top, 2, for: .scrollContent)
        .fondOlive()
        // Musculation ou cardio, puis les réglages : toujours là, même au bas de la page.
        .rangeeDuHaut {
            // La place de l'ombre sous les pastilles, reprise : elles se centrent sur la ligne du rond du profil.
            Pastilles(choix: [("muscu", "Musculation"), ("cardio", "Cardio")], selection: modeAffiche, libelle: "Type de séance")
                .padding(.bottom, -3)
            Button { reglages = .seance } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.carte, in: Circle())
                    .background(Circle().fill(Theme.ombreCarte).offset(y: 3))
                    .toucherLarge(2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Réglages musculation")
        }
        .sheet(item: $gymbro) { EcranGymbro(ouvrir: $0) }
        .sheet(item: $reglages) { page in FeuilleReglagesMuscu(page: page) }
        .sheet(isPresented: $programmeIA) { FeuilleProgrammeIA() }
        .sheet(isPresented: $apercuVerrou) { ApercuVerrou(etat: modele.etatActivite()) }
        .sheet(isPresented: $aideRoutine) { FeuilleAideRoutine() }
        .safeAreaInset(edge: .bottom) {
            if let annulation = modele.annulationCardio {
                HStack(spacing: 12) {
                    Text(annulation.texte).font(.subheadline).lineLimit(1)
                    Spacer()
                    Button("Annuler") {
                        withAnimation { modele.annulerCardio() }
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
                    // L'annulation reste proposée quelques secondes, puis s'efface.
                    try? await Task.sleep(for: .seconds(6))
                    if !Task.isCancelled { withAnimation { modele.oublierAnnulationCardio() } }
                }
            }
        }
        .animation(.default, value: modele.annulationCardio)
        .sheet(item: $saisieCardio) { saisie in
            FeuilleCardio(modele: modele, saisie: saisie)
        }
        .sheet(isPresented: $ajoutOuvert, onDismiss: passerALaSuite) {
            FeuilleAjoutSeance(modele: modele) { programme in
                refermerLAjout { demarrer(programme, modele) }
            } modifier: { programme in
                refermerLAjout { modele.modifierProgramme(programme) }
            } creer: {
                refermerLAjout { modele.creerProgramme() }
            } parIA: {
                refermerLAjout { programmeIA = true }
            } dejaFaite: { seance in
                refermerLAjout { dejaFaite = seance }
            }
        }
        .sheet(item: $dejaFaite) { FeuilleEditionSeance(modele: modele, edition: $0) }
        .sheet(isPresented: $choixPassee, onDismiss: passerALaSuite) {
            NavigationStack {
                ChoixSeancePassee(modele: modele) { seance in
                    suite = { dejaFaite = seance }
                    choixPassee = false
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { choixPassee = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $apercu, onDismiss: passerALaSuite) { programme in
            FeuilleProgramme(modele: modele, apercu: programme) {
                suite = { demarrer(programme.id, modele) }
                apercu = nil
            } modifier: {
                suite = { modele.modifierProgramme(programme.id) }
                apercu = nil
            }
        }
        .sheet(item: $passee, onDismiss: passerALaSuite) { seance in
            FeuilleSeancePassee(detail: seance.detail, modele: modele) {
                suite = { if let id = seance.detail.id { modele.demanderSuppression(seance: id) } }
                passee = nil
            }
        }
        .sheet(isPresented: Binding(get: { modele.edition != nil && !enGrand }, set: { ouvert in if !ouvert { modele.fermerEdition() } })) {
            EcranProgramme(modele: modele)
        }
        .sheet(isPresented: $bibliotheque) {
            ChoixExercice(modele: modele, choisir: nil)
        }
        .ficheExercice(modele, $fiche)
        .sheet(item: $perso) { exercice in
            FeuilleExercicePerso(modele: modele, exercice: exercice)
        }
        .fullScreenCover(isPresented: $enGrand, onDismiss: { couverte = false }) {
            EcranSeanceEnCours(modele: modele) { enGrand = false }
                .onAppear { couverte = true }
        }
        .questionDeSeance(modele, active: !enGrand && !couverte) { montrer in
            if montrer { enGrand = true }
        }
    }

    /// Séance › Musculation : la séance à faire, les programmes, la bibliothèque, les séances passées.
    @ViewBuilder
    private func musculation(_ modele: ModeleSeance, astuce: AstuceAffichee?, defiler: @escaping () -> Void) -> some View {
            // Une semaine commencée, ou une séance en cours : « Ta semaine » d'abord ; sinon la séance à faire passe devant
            // (`renderVitrineMuscu`).
            if let corps = modele.corps, corps.commencee || modele.enSeance {
                SectionAstuce(affichee: astuce, id: "seance-corps", defiler: defiler)
                // Sans séance en cours, elle suit la rangée des gymbros, qui a déjà son écart en bas.
                semaine(modele, corps, suite: !modele.enSeance && astuce?.astuce.id != "seance-corps")
            }
            // Pendant une séance, aucune autre n'est proposée.
            if !modele.enSeance {
                Section {
                    if let duJour = modele.duJour {
                        CarteSeanceDuJour(seance: duJour, femme: modele.femme) {
                            apercu = modele.apercu(duJour.programme.rang)
                        } demarrer: {
                            demarrer(duJour.programme.id, modele)
                        }
                        .ligneDeCartes()
                    } else {
                        CartePremiereSeance { demarrer(nil, modele) }
                            .ligneDeCartes()
                    }
                }
            }
            if let corps = modele.corps, !corps.commencee, !modele.enSeance {
                SectionAstuce(affichee: astuce, id: "seance-corps", defiler: defiler)
                semaine(modele, corps)
            }
            SectionAstuce(affichee: astuce, id: "seance-programmes", defiler: defiler)
            // Juste sous « Ta semaine », qui a déjà son écart en bas.
            let sousLaSemaine = modele.corps.map { modele.enSeance || !$0.commencee } ?? false
            SurLeFond(id: "programmes", ecart: EcartOnglet.cartes, suite: sousLaSemaine && astuce?.astuce.id != "seance-programmes") {
                VStack(alignment: .leading, spacing: 10) {
                    TitreSurFond(texte: "Mes programmes").padding(.bottom, 2)
                    if modele.programmes.isEmpty {
                        Text(modele.enSeance ? "Aucun programme pour l’instant. À la fin de ta séance, tu pourras en faire un."
                             : "Aucun programme pour l’instant. Lance une séance vide : tu pourras en faire un programme à la fin.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.gris)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(modele.programmes) { programme in
                                    Button {
                                        apercu = modele.apercu(programme.rang)
                                    } label: {
                                        VignetteProgramme(programme: programme, femme: modele.femme)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button { modele.modifierProgramme(programme.id) } label: { Label("Modifier", systemImage: "pencil") }
                                        Button { modele.dupliquerProgramme(programme.id) } label: { Label("Dupliquer", systemImage: "plus.square.on.square") }
                                        Button(role: .destructive) { modele.demanderSuppression(programme: programme.id) } label: { Label("Supprimer", systemImage: "trash") }
                                    }
                                }
                            }
                        }
                        // La rangée file jusqu'au bord de l'écran : le programme suivant y dépasse.
                        .scrollClipDisabled()
                        Text("Appui long sur un programme : le modifier, le dupliquer, le supprimer.")
                            .font(.footnote)
                            .foregroundStyle(Theme.gris)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
            // Les actions dans leur propre bloc : collées sous les vignettes (fond transparent), leur fond gris commençait
            // sans coins arrondis, sous un trait.
            SectionAstuce(affichee: astuce, id: "seance-ia", defiler: defiler)
            Section {
                Button {
                    modele.creerProgramme()
                } label: {
                    LibelleReglage(symbole: "plus", titre: "Nouveau programme")
                }
                if application.iaPourProgramme {
                    Button {
                        programmeIA = true
                    } label: {
                        LibelleReglage(symbole: "sparkles", titre: "Programme par IA", precision: "Construit d'après tes objectifs et ton emploi du temps")
                    }
                }
                if !modele.enSeance {
                    Button {
                        demarrer(nil, modele)
                    } label: {
                        LibelleReglage(symbole: "play.fill", titre: "Séance vide", precision: "Tu ajoutes les exercices au fil de la séance")
                    }
                }
                Button {
                    aideRoutine = true
                } label: {
                    LigneVers(symbole: "lightbulb.fill", titre: "Comment construire une bonne routine ?")
                }
            }
            Section {
                Button {
                    bibliotheque = true
                } label: {
                    LigneVers(symbole: "books.vertical.fill", titre: "Bibliothèque d'exercices")
                }
            } footer: {
                Text("La fiche de chaque exercice : comment le faire, tes records, ta progression.")
            }
            // Les séances passées : une ligne qui se déplie, repliée au départ.
            Section {
                Button {
                    withAnimation(.snappy) { seancesDepliees.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        LibelleReglage(symbole: "clock.arrow.circlepath", titre: "Séances passées",
                                       precision: modele.semaine.isEmpty
                                           ? (modele.seances.isEmpty ? "Aucune pour l'instant" : "\(modele.seances.count) séance\(modele.seances.count > 1 ? "s" : "")")
                                           : "7 derniers jours : \(modele.semaine)")
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color(uiColor: .tertiaryLabel))
                            .rotationEffect(.degrees(seancesDepliees ? 0 : -90))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(seancesDepliees ? "Replie la liste" : "Déplie la liste")
                if seancesDepliees {
                    Button { choixPassee = true } label: { Label("Noter une séance déjà faite", systemImage: "plus") }
                    if modele.seances.isEmpty {
                        Text("Tes séances terminées s'afficheront ici.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.gris)
                    }
                    ForEach(modele.seances) { seance in
                        Button {
                            if let d = modele.detail(seance.rang) { passee = SeancePassee(rang: seance.rang, detail: d) }
                        } label: {
                            LigneSeancePassee(seance: seance)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
    }

    private func semaine(_ modele: ModeleSeance, _ corps: Carnet.CorpsSemaine, suite: Bool = false) -> some View {
        SurLeFond(id: "semaine", ecart: EcartOnglet.cartes, suite: suite) {
            SemaineMuscu(corps: corps, femme: modele.femme) { application.progresDemande = .force }
        }
    }

    /// « Ajouter une séance » se referme, puis ce qu'on y a choisi s'ouvre.
    private func refermerLAjout(puis faire: @escaping () -> Void) {
        suite = faire
        ajoutOuvert = false
    }

    /// Ce qui attend qu'une feuille se referme.
    private func passerALaSuite() {
        let faire = suite
        suite = nil
        faire?()
    }

    private func demarrer(_ programme: String?, _ modele: ModeleSeance) {
        modele.demarrer(programme: programme)
        if modele.question == nil && modele.enCours { enGrand = true }
    }
}

/// Le titre d'une partie posée sur le fond de l'onglet (« Ta semaine », « Mes programmes »), au bord des cartes : iOS met les siens en
/// retrait, d'une distance qui change avec sa version.
struct TitreSurFond: View {
    let texte: String
    /// Un compte, à droite (« 58 séries · 2 séances »).
    var compte = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(texte)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
            Spacer(minLength: 0)
            if !compte.isEmpty {
                Text(compte)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.gris)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// La question que la séance pose (« une séance est déjà en cours », « aucune série cochée »…), et sa réponse.
    func questionDeSeance(_ modele: ModeleSeance, active: Bool, apres: @escaping (Bool) -> Void = { _ in }) -> some View {
        alert("Séance", isPresented: Binding(get: { active && modele.question != nil }, set: { _ in }), presenting: modele.question) { question in
            Button(question.ok, role: question.danger ? .destructive : nil) {
                apres(modele.repondre(true))
            }
            Button(question.refus, role: .cancel) {
                apres(modele.repondre(false))
            }
        } message: { question in
            Text(question.texte)
        }
    }
}

/// Les cartes de programmes : l'encre, le brun et la pierre à tour de rôle, le muscle visé y ressort en corail.
enum TeintesProgrammes {
    private static let encres = [Degrade.encre, Degrade.brun, Degrade.pierre]

    static func degrade(_ rang: Int) -> LinearGradient {
        LinearGradient(colors: encres[((rang % encres.count) + encres.count) % encres.count], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct CarteSeanceEnCours: View {
    let vue: Entrainement.Vue

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.title2)
                .foregroundStyle(Theme.surAccent)
                .frame(width: 48, height: 48)
                .background(Theme.accent, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text("Séance en cours").font(.caption).foregroundStyle(Theme.gris)
                Text(vue.titre).font(.headline)
                Text(vue.progression.isEmpty ? vue.chrono : "\(vue.progression) · \(vue.chrono)")
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                    .monospacedDigit()
                    // Sur une ligne : le chrono passait seul dessous.
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 8)
            Text("Reprendre")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .padding(16)
        .carteOlive(22)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Rouvre la séance en cours")
    }
}

struct CarteSeanceDuJour: View {
    let seance: ModeleSeance.SeanceDuJour
    let femme: Bool
    let ouvrir: () -> Void
    let demarrer: () -> Void

    var body: some View {
        // Le style Olive, sans prendre l'écran : Hector et son haltère à droite, à la hauteur du texte, le bouton corail en bas.
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(seance.titre)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.gris)
                    Text(seance.programme.nom)
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    if !seance.programme.groupes.isEmpty {
                        Text(seance.programme.groupes.prefix(3).joined(separator: ", "))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.encre.opacity(0.75))
                    }
                }
                Spacer(minLength: 0)
                Olive(humeur: .concentree, pose: .haltere, taille: CadreSeanceAFaire.hector)
            }
            Flux(espace: 6) {
                Puce(texte: seance.programme.exercices, surCarte: true)
                Puce(texte: "\(seance.programme.series) séries", surCarte: true)
                Puce(texte: seance.derniere, surCarte: true)
            }
            Button(action: demarrer) {
                Label("C'est parti !", systemImage: "play.fill")
            }
            .buttonStyle(BoutonOlive(hauteur: CadreSeanceAFaire.bouton))
            .padding(.top, 2)
            .accessibilityLabel("Commencer \(seance.programme.nom) maintenant")
        }
        .modifier(CadreSeanceAFaire())
        .contentShape(Rectangle())
        .auToucher(ouvrir)
        .accessibilityAddTraits(.isButton)
    }
}

/// La carte de la séance à faire et celle de la toute première : les mêmes marges, le même Hector, le même bouton.
private struct CadreSeanceAFaire: ViewModifier {
    static let hector: CGFloat = 76, bouton: CGFloat = 50

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 18)
            .padding(.top, 14)
            // L'ombre du bouton dépasse de 5 points.
            .padding(.bottom, 14 + 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .carteOlive(26)
    }
}

struct CartePremiereSeance: View {
    let demarrer: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Première séance")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.gris)
                    Text("On s'y met ?")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.encre)
                    Text("Lance une séance vide et ajoute tes exercices au fil de l'eau.")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.encre.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Olive(humeur: .joyeuse, pose: .haltere, salue: true, taille: CadreSeanceAFaire.hector)
            }
            Button(action: demarrer) {
                Label("C'est parti !", systemImage: "play.fill")
            }
            .buttonStyle(BoutonOlive(hauteur: CadreSeanceAFaire.bouton))
            .padding(.top, 2)
        }
        .modifier(CadreSeanceAFaire())
    }
}

struct Puce: View {
    let texte: String
    /// Sur une carte : une pastille sable (sinon, un voile blanc sur un fond sombre).
    var surCarte = false

    var body: some View {
        if surCarte {
            Text(texte)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.encre)
                .lineLimit(1)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Theme.creux, in: Capsule())
        } else {
            Text(texte)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.22), in: Capsule())
        }
    }
}

struct VignetteProgramme: View {
    let programme: Carnet.CarteProgramme
    let femme: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Puce(texte: programme.exercices)
            Spacer(minLength: 18)
            Text(programme.nom)
                .font(.headline)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(programme.derniere)
                .font(.caption)
                .opacity(0.9)
                .lineLimit(1)
        }
        .foregroundStyle(Color.white)
        .padding(14)
        .frame(width: 168, height: 150, alignment: .leading)
        .background(alignment: .topTrailing) {
            CorpsDesGroupes(poids: programme.poids, femme: femme, haut: .torse)
                .frame(width: 100, height: 130)
                .offset(x: 8, y: 20)
                .opacity(0.95)
        }
        .background(TeintesProgrammes.degrade(programme.rang), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Voir et démarrer")
    }
}

struct LigneSeancePassee: View {
    let seance: Carnet.CarteSeance

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(seance.nom).font(.body.weight(.medium))
                Spacer(minLength: 8)
                Text(seance.date).font(.subheadline).foregroundStyle(Theme.gris)
            }
            Text(seance.meta).font(.footnote).foregroundStyle(Theme.gris).monospacedDigit()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
