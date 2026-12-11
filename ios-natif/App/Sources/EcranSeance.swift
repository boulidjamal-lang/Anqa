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
    @Environment(Application.self) private var application
    @Environment(\.scenePhase) private var phase
    @Environment(\.ecranDeDemonstration) private var demonstration
    @State private var modele: ModeleSeance?
    @State private var apercu: Carnet.ApercuProgramme?
    @State private var passee: SeancePassee?
    /// La séance en cours, en plein écran.
    @State private var enGrand = false
    @State private var bibliotheque = false
    @State private var fiche: ExerciceOuvert?
    @State private var perso: ModeleSeance.ExercicePerso?
    /// Musculation ou cardio : le choix est gardé d'une ouverture à l'autre.
    @AppStorage("seance_mode") private var mode = "muscu"
    /// Pour les captures : le mode montré, sans toucher au choix gardé.
    @State private var modeDeDemonstration: String?
    /// La séance cardio ouverte dans sa fenêtre.
    @State private var saisieCardio: SaisieCardio?
    /// Les réglages musculation ouverts sur une de leurs pages.
    @State private var reglages: FeuilleReglagesMuscu.Page?
    @State private var programmeIA = false
    @State private var aideRoutine = false
    /// Les séances passées : repliées à l'ouverture de l'app, dépliées d'un toucher.
    @State private var seancesDepliees = false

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
                    ProgressView()
                }
            }
            .navigationTitle("Séance")
        }
        .task {
            guard modele == nil else { return }
            let ecran = ModeleSeance(application: application)
            modele = ecran
            preparerDemonstration(ecran)
            ouvrirDemande(ecran)
            if demonstration == "reglages-seance" { reglages = .seance }
            if (demonstration ?? "").hasPrefix("programme-ia") { programmeIA = true }
        }
        .onChange(of: application.version) { _, _ in modele?.rafraichir() }
        .onChange(of: application.seanceDemandee) { _, _ in if let modele { ouvrirDemande(modele) } }
        .onChange(of: phase) { _, nouvelle in
            guard nouvelle == .active else { return }
            modele?.rafraichir()
            modele?.auRetour()
        }
    }

    /// Ce que le coach de Repas demande d'ouvrir ici : le programme à faire, ou la saisie du cardio.
    private func ouvrirDemande(_ ecran: ModeleSeance) {
        guard let demande = application.seanceDemandee else { return }
        application.seanceDemandee = nil
        if demande == "cardio" {
            mode = "cardio"
            saisieCardio = ecran.saisieCardio()
        } else if demande == "encours" {
            mode = "muscu"
            if ecran.enCours { enGrand = true }
        } else if demande == "muscu" || demande == "cardio-onglet" {
            mode = demande == "muscu" ? "muscu" : "cardio"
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
        case "fiche":
            fiche = ExerciceOuvert(id: "e1", onglet: .resume)
        case "consignes":
            fiche = ExerciceOuvert(id: "e1", onglet: .instructions)
        case "perso":
            var exemple = ModeleSeance.ExercicePerso()
            exemple.nom = "Tirage maison"
            exemple.groupe = "dos"
            exemple.secondaires = ["biceps"]
            exemple.materiel = "poulie"
            perso = exemple
        case "cardio":
            modeDeDemonstration = "cardio"
        case "saisiecardio":
            modeDeDemonstration = "cardio"
            if var exemple = ecran.saisieCardio() {
                exemple.duree = "45"
                exemple.distance = "8,2"
                exemple.note = "Sortie longue"
                saisieCardio = exemple
            }
        case "encours", "encours-duo", "exercices", "bilan", "astuces-encours":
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
            enGrand = true
        case "astuces-seance":
            application.relancerAstuces(groupe: "muscu", ouvrir: false)
        default:
            break
        }
    }

    @ViewBuilder
    private func contenu(_ modele: ModeleSeance) -> some View {
        // L'astuce de l'écran : le choix musculation / cardio, puis, en musculation, la semaine, les programmes, l'IA.
        let muscu = modeAffiche.wrappedValue != "cardio"
        let astuce = application.astuce(ecran: "seance", presentes: muscu
            ? Set(["seance-mode", "seance-programmes"] + (modele.corps != nil ? ["seance-corps"] : []) + (application.iaPrete ? ["seance-ia"] : []))
            : ["seance-mode"])
        ScrollViewReader { defilement in
        let defiler = { defilement.montrerAstuce() }
        List {
            SectionAstuce(affichee: astuce, id: "seance-mode", defiler: defiler)
            Section {
                Picker("Type de séance", selection: modeAffiche) {
                    Text("Musculation").tag("muscu")
                    Text("Cardio").tag("cardio")
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                BandeauSaison()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            if let vue = modele.vue {
                Section {
                    Button {
                        enGrand = true
                    } label: {
                        CarteSeanceEnCours(vue: vue)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            if modeAffiche.wrappedValue == "cardio", let cardio = modele.cardio {
                SectionsCardio(ecran: cardio) {
                    saisieCardio = modele.saisieCardio()
                } ouvrir: { ligne in
                    saisieCardio = modele.saisieCardio(jour: ligne.jour, index: ligne.index)
                }
            } else {
                musculation(modele, astuce: astuce, defiler: defiler)
            }
        }
        .animation(.snappy, value: astuce?.astuce.id)
        // « Astuces de la musculation » (Profil › Aide) : la première vient à l'écran.
        .onChange(of: application.astucesRelancees) { _, _ in defilement.montrerAstuce() }
        }
        .listStyle(.insetGrouped)
        .haloOnglet(Theme.seance)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { reglages = .seance } label: { Image(systemName: "slider.horizontal.3") }
                    .accessibilityLabel("Réglages musculation")
            }
            ToolbarItem(placement: .topBarTrailing) {
                TemoinSynchro(synchro: application.synchro)
            }
        }
        .sheet(item: $reglages) { page in FeuilleReglagesMuscu(page: page) }
        .sheet(isPresented: $programmeIA) { FeuilleProgrammeIA() }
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
        .sheet(item: $apercu) { programme in
            FeuilleProgramme(modele: modele, apercu: programme) {
                apercu = nil
                demarrer(programme.id, modele)
            } modifier: {
                apercu = nil
                modele.modifierProgramme(programme.id)
            }
        }
        .sheet(item: $passee) { seance in
            FeuilleSeancePassee(detail: seance.detail) {
                passee = nil
                if let id = seance.detail.id { modele.demanderSuppression(seance: id) }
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
        .fullScreenCover(isPresented: $enGrand) {
            EcranSeanceEnCours(modele: modele) { enGrand = false }
        }
        .questionDeSeance(modele, active: !enGrand) {
            if modele.enCours { enGrand = true }
        }
    }

    /// Séance › Musculation : la séance à faire, les programmes, la bibliothèque, les séances passées.
    @ViewBuilder
    private func musculation(_ modele: ModeleSeance, astuce: AstuceAffichee?, defiler: @escaping () -> Void) -> some View {
            // Une semaine commencée : « Ta semaine » d'abord ; sinon la séance à faire passe devant (`renderVitrineMuscu`).
            if let corps = modele.corps, corps.series > 0 {
                SectionAstuce(affichee: astuce, id: "seance-corps", defiler: defiler)
                heroSemaine(modele, corps)
            }
            Section {
                if let duJour = modele.duJour {
                    CarteSeanceDuJour(seance: duJour, femme: modele.femme) {
                        apercu = modele.apercu(duJour.programme.rang)
                    } demarrer: {
                        demarrer(duJour.programme.id, modele)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } else {
                    CartePremiereSeance { demarrer(nil, modele) }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            if let corps = modele.corps, corps.series == 0 {
                SectionAstuce(affichee: astuce, id: "seance-corps", defiler: defiler)
                heroSemaine(modele, corps)
            }
            SectionAstuce(affichee: astuce, id: "seance-programmes", defiler: defiler)
            Section {
                if modele.programmes.isEmpty {
                    Text("Aucun programme pour l’instant. Lance une séance vide : tu pourras en faire un programme à la fin.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
                        .padding(.horizontal, 16)
                        .padding(.vertical, 2)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            } header: {
                Text("Mes programmes")
            } footer: {
                if !modele.programmes.isEmpty { Text("Appui long sur un programme : le modifier, le dupliquer, le supprimer.") }
            }
            // Les actions dans leur propre bloc : collées sous les vignettes (fond transparent), leur fond gris commençait
            // sans coins arrondis, sous un trait.
            SectionAstuce(affichee: astuce, id: "seance-ia", defiler: defiler)
            Section {
                Button {
                    modele.creerProgramme()
                } label: {
                    LibelleReglage(symbole: "plus", couleurs: Degrade.teal, titre: "Nouveau programme")
                }
                if application.iaPrete {
                    Button {
                        programmeIA = true
                    } label: {
                        LibelleReglage(symbole: "sparkles", couleurs: Degrade.violet, titre: "Programme par IA", precision: "Construit d'après tes objectifs et ton emploi du temps")
                    }
                }
                Button {
                    demarrer(nil, modele)
                } label: {
                    LibelleReglage(symbole: "play.fill", couleurs: Degrade.vert, titre: "Séance vide", precision: "Tu ajoutes les exercices au fil de la séance")
                }
                Button {
                    aideRoutine = true
                } label: {
                    LigneVers(symbole: "lightbulb.fill", couleurs: Degrade.or, titre: "Comment construire une bonne routine ?")
                }
            }
            Section {
                Button {
                    bibliotheque = true
                } label: {
                    LigneVers(symbole: "books.vertical.fill", couleurs: Degrade.indigo, titre: "Bibliothèque d'exercices")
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
                        LibelleReglage(symbole: "clock.arrow.circlepath", couleurs: Degrade.teal, titre: "Séances passées",
                                       precision: modele.semaine.isEmpty
                                           ? (modele.seances.isEmpty ? "Aucune pour l'instant" : "\(modele.seances.count) séance\(modele.seances.count > 1 ? "s" : "")")
                                           : "Cette semaine : \(modele.semaine)")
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
                    if modele.seances.isEmpty {
                        Text("Tes séances terminées s'afficheront ici.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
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

    private func heroSemaine(_ modele: ModeleSeance, _ corps: Carnet.CorpsSemaine) -> some View {
        Section {
            HeroSemaineMuscu(corps: corps, femme: modele.femme) { application.progresDemande = "muscu" }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private func demarrer(_ programme: String?, _ modele: ModeleSeance) {
        modele.demarrer(programme: programme)
        if modele.question == nil && modele.enCours { enGrand = true }
    }
}

extension View {
    /// La question que la séance pose (« une séance est déjà en cours », « aucune série cochée »…), et sa réponse.
    func questionDeSeance(_ modele: ModeleSeance, active: Bool, apres: @escaping () -> Void = {}) -> some View {
        alert("Séance", isPresented: Binding(get: { active && modele.question != nil }, set: { _ in }), presenting: modele.question) { question in
            Button(question.ok, role: question.danger ? .destructive : nil) {
                modele.repondre(true)
                apres()
            }
            Button(question.refus, role: .cancel) {
                modele.repondre(false)
                apres()
            }
        } message: { question in
            Text(question.texte)
        }
    }
}

/// Les dégradés des cartes de programmes, ceux de l'appli web.
enum TeintesProgrammes {
    static let couleurs: [(UInt32, UInt32)] = [(0xBE185D, 0x7C3AED), (0x1D4ED8, 0x0891B2), (0xEA580C, 0xCA8A04), (0x047857, 0x0E7490), (0x6D28D9, 0xDB2777), (0x334155, 0x0F766E)]

    static func degrade(_ rang: Int) -> LinearGradient {
        let (a, b) = couleurs[((rang % couleurs.count) + couleurs.count) % couleurs.count]
        return LinearGradient(colors: [Color(uiColor: UIColor(hexa: a)), Color(uiColor: UIColor(hexa: b))], startPoint: .topLeading, endPoint: .bottomTrailing)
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
                Text("Séance en cours").font(.caption).foregroundStyle(.secondary)
                Text(vue.titre).font(.headline)
                Text(vue.progression.isEmpty ? vue.chrono : "\(vue.progression) · \(vue.chrono)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 8)
            Text("Reprendre")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .padding(16)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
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
        VStack(alignment: .leading, spacing: 10) {
            Text(seance.titre.uppercased())
                .font(.caption.weight(.semibold))
                .opacity(0.85)
            Text(seance.programme.nom)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .padding(.trailing, 70)
            if !seance.programme.groupes.isEmpty {
                Text(seance.programme.groupes.prefix(3).joined(separator: ", "))
                    .font(.subheadline)
                    .opacity(0.9)
                    .padding(.trailing, 70)
            }
            HStack(spacing: 8) {
                Puce(texte: seance.programme.exercices)
                Puce(texte: "\(seance.programme.series) séries")
                Puce(texte: seance.derniere)
                Spacer(minLength: 4)
                Button(action: demarrer) {
                    Image(systemName: "play.fill")
                        .font(.title3)
                        .foregroundStyle(Color.black)
                        .frame(width: 52, height: 52)
                        .background(Color.white, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Commencer \(seance.programme.nom) maintenant")
            }
        }
        .foregroundStyle(Color.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            // Les muscles du programme allumés sur le corps, derrière le texte.
            CorpsDesGroupes(poids: seance.programme.poids, femme: femme)
                .frame(width: 175, height: 230)
                .offset(x: 10, y: -4)
        }
        .background(TeintesProgrammes.degrade(seance.programme.rang), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: ouvrir)
        .accessibilityAddTraits(.isButton)
    }
}

struct CartePremiereSeance: View {
    let demarrer: () -> Void

    var body: some View {
        Button(action: demarrer) {
            VStack(alignment: .leading, spacing: 8) {
                Text("PREMIÈRE SÉANCE").font(.caption.weight(.semibold)).opacity(0.85)
                Text("C'est parti").font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Lance une séance vide et ajoute tes exercices au fil de l'eau.").font(.subheadline).opacity(0.9)
                HStack {
                    Puce(texte: "Séance vide")
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.title3)
                        .foregroundStyle(Color.black)
                        .frame(width: 52, height: 52)
                        .background(Color.white, in: Circle())
                }
            }
            .foregroundStyle(Color.white)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TeintesProgrammes.degrade(3), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct Puce: View {
    let texte: String

    var body: some View {
        Text(texte)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.2), in: Capsule())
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
                Text(seance.date).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(seance.meta).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
