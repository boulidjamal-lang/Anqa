import SwiftUI
import Combine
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
    /// Les paliers d'une série dégressive : l'exercice, la série.
    case paliers(Int, Int)

    var id: String {
        switch self {
        case .video(let video, _): return "video-" + video
        case .aideTempo: return "tempo"
        case .inviter: return "inviter"
        case .paliers(let ei, let si): return "paliers-\(ei)-\(si)"
        }
    }
}

/// La séance en train de se faire, en plein écran : un exercice à la fois et le repos (`PageDeLaSerie`), toute la séance derrière
/// « 3/5 » (`PageDeToutLaSeance`), puis le bilan.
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
    /// Toute la séance à l'écran, au lieu d'un seul exercice.
    @State private var tout = false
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

    /// Une série à faire, avec ses réglages : ce que la visite explique.
    private var serieALEcran: Bool {
        guard !tout, modele.bilan == nil, let s = modele.scene, s.pave != nil, !s.faite else { return false }
        if case .enGrand = s.repos { return false }
        return true
    }

    /// « Il t'en restait combien ? » est à l'écran.
    private var rirDemande: Bool {
        guard !tout, modele.bilan == nil, let s = modele.scene else { return false }
        if case .enGrand(let r) = s.repos { return r.rir != nil }
        return s.rir != nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let bilan = modele.bilan {
                    VueBilan(bilan: bilan) {
                        // Pour une séance sans programme, la proposition « en faire un programme » suit le bilan.
                        modele.fermerBilan()
                        fermer()
                    }
                } else if let scene = modele.scene {
                    seance(scene)
                } else {
                    Color.clear.onAppear(perform: fermer)
                }
            }
        }
        .visiteGuidee("encours", prete: serieALEcran && !rirDemande) {
            Visite.encours(derniere: modele.scene?.derniereFois != nil, voisins: modele.scene?.avant != nil || modele.scene?.apres != nil)
        }
        .visiteGuidee("rir", prete: rirDemande) { Visite.rir }
        .overlay { VoileVisite(ecrans: ["encours", "rir"]) }
        .onReceive(horloge) { _ in battre() }
        // La séance à l'écran sonne elle-même à la fin d'un repos ; ailleurs, c'est la notification.
        .onAppear {
            CentreNotifications.partage.seanceALEcran = true
            application.directRapide = application.duoEnCours != nil
        }
        // À deux, les séries du partenaire arrivent plus vite tant que la séance est à l'écran.
        .onChange(of: application.duoEnCours?.id) { _, id in application.directRapide = id != nil }
        .onDisappear {
            CentreNotifications.partage.seanceALEcran = false
            application.directRapide = false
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
            case .paliers(let ei, let si): FeuillePaliers(modele: modele, ei: ei, si: si)
            }
        }
        .task {
            // Pour les captures : la bibliothèque ouverte.
            if demonstration == "exercices" { choix = ChoixDExercice(remplace: nil) }
            // Et toute la séance.
            if demonstration == "encours-tout" { tout = true }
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

    /// Le repos en grand est à l'écran, avec le record de la série.
    private func recordEcrit(_ scene: Entrainement.Scene) -> Bool {
        if !tout, case .enGrand(let r) = scene.repos { return r.record != nil }
        return false
    }

    private func seance(_ scene: Entrainement.Scene) -> some View {
        ZStack {
            if tout {
                PageDeToutLaSeance(modele: modele, retour: { withAnimation(.snappy(duration: 0.3)) { tout = false } }, montrer: { feuille = $0 }, fiche: { fiche = ExerciceOuvert(id: $0) },
                                   saisir: { valeur = $0 }, choisir: { choix = $0 })
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                PageDeLaSerie(modele: modele, scene: scene, fermer: fermer, toutVoir: { withAnimation(.snappy(duration: 0.3)) { tout = true } }, montrer: { feuille = $0 },
                              fiche: { fiche = ExerciceOuvert(id: $0) }, saisir: { valeur = $0 }, choisir: { choix = $0 }, touche: { touches += 1 })
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            if let fete = modele.fete, recordEcrit(scene) {
                // Le repos en grand l'écrit déjà, sous la série qui vient d'être faite.
                Color.clear.frame(width: 0, height: 0).task(id: fete) { modele.oublierFete() }
            } else if let fete = modele.fete {
                BandeauDuHaut(symbole: "trophy.fill", titre: fete.titre, detail: fete.detail)
                    .task(id: fete) {
                        try? await Task.sleep(for: .seconds(4))
                        if !Task.isCancelled { withAnimation { modele.oublierFete() } }
                    }
            }
        }
        // Un encouragement, le partenaire qui arrive, son record : ils se lisent sans quitter la séance.
        .annoncesDesGymbros()
        .animation(.default, value: modele.annulation)
        .animation(.default, value: modele.fete)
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
    /// Ce qu'on tape, puis ce qui est cherché, une fois les doigts posés un instant : la liste ne se refait pas à chaque lettre.
    @State private var recherche = ""
    @State private var cherche = ""
    @State private var groupe = ""
    @State private var materiel = ""
    @State private var onglet: Carnet.ChoixExercices.Onglet = .tous
    /// Combien de lignes la liste porte : elle s'allonge en défilant. Les mille d'un coup la rendaient longue à ouvrir et à chercher.
    @State private var portees = Self.depart
    private static let depart = 60
    @State private var fiche: ExerciceOuvert?
    @State private var perso: ModeleSeance.ExercicePerso?
    /// Monte quand un exercice vient d'être créé ou modifié : la liste se relit.
    @State private var version = 0
    /// La liste déjà faite, et ce qui l'a faite : ouvrir une fiche ne la recalcule pas (mille exercices, et tout l'historique relu).
    @State private var memoire = Memoire()
    @Environment(Application.self) private var application

    private final class Memoire {
        var cle: [String] = []
        var liste: Carnet.ChoixExercices?
        var proches: [Carnet.ChoixExercices.Ligne]?
    }

    /// Ceux qui peuvent remplacer l'exercice, tant qu'on ne cherche rien.
    private var proches: [Carnet.ChoixExercices.Ligne] {
        guard let remplace, cherche.isEmpty && groupe.isEmpty && materiel.isEmpty && onglet == .tous else { return [] }
        if let proches = memoire.proches { return proches }
        let proches = modele.similaires(remplace)
        memoire.proches = proches
        return proches
    }

    private var resultats: Carnet.ChoixExercices {
        let cle = [cherche, groupe, materiel, onglet.rawValue, "\(version)", "\(application.version)"]
        if let liste = memoire.liste, memoire.cle == cle { return liste }
        let liste = modele.choix(recherche: cherche, groupe: groupe, materiel: materiel, onglet: onglet)
        (memoire.cle, memoire.liste) = (cle, liste)
        return liste
    }

    var body: some View {
        NavigationStack {
            let resultats = self.resultats
            let proches = self.proches, principaux = resultats.principaux.prefix(portees)
            let secondaires = resultats.secondaires.prefix(max(0, portees - resultats.principaux.count))
            ScrollViewReader { defilement in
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
                // Les titres défilent avec la liste : épinglés, ils s'écrivaient par-dessus les noms des exercices.
                if !proches.isEmpty {
                    Section {
                        titre("Exercices similaires")
                        ForEach(proches) { ligne($0) }
                    }
                }
                Section {
                    titre(proches.isEmpty ? resultats.compte : "Toute la bibliothèque").id("resultats")
                    if let vide = resultats.vide {
                        Text(vide).foregroundStyle(Theme.gris)
                    }
                    ForEach(principaux) { ligne($0) }
                }
                if !secondaires.isEmpty {
                    Section {
                        titre(resultats.titreSecondaires)
                        ForEach(secondaires) { ligne($0) }
                    }
                }
                Section {
                    if principaux.count + secondaires.count < resultats.principaux.count + resultats.secondaires.count {
                        // Le bas de ce que la liste porte : la suite.
                        ProgressView().frame(maxWidth: .infinity).listRowSeparator(.hidden).id("suite-\(portees)").onAppear { portees += 2 * Self.depart }
                    } else {
                        Button {
                            perso = ModeleSeance.ExercicePerso()
                        } label: {
                            Label("Créer un exercice personnalisé", systemImage: "plus")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .task(id: recherche) {
                guard cherche != recherche else { return }
                if !recherche.isEmpty { try? await Task.sleep(for: .milliseconds(180)) }
                guard !Task.isCancelled else { return }
                cherche = recherche
            }
            // Une recherche ou un filtre repart de ses premiers résultats, où qu'on en était dans la liste.
            .onChange(of: [cherche, groupe, materiel, onglet.rawValue]) { avant, apres in
                portees = Self.depart
                if avant[0] != apres[0] || avant[2] != apres[2] { defilement.scrollTo("resultats", anchor: .top) }
            }
            }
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
                            ForEach(Bibliotheque.choixDeMateriel, id: \.cle) { Text($0.nom).tag($0.cle) }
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

    private func titre(_ texte: String) -> some View {
        Text(texte)
            .font(.headline)
            .foregroundStyle(Theme.encre)
            .padding(.top, 6)
            .listRowSeparator(.hidden)
            .accessibilityAddTraits(.isHeader)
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
