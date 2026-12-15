import SwiftUI
import UIKit
import AskesisCoeur

@main
struct AskesisApp: App {
    @State private var demarrage = Demarrage()
    @Environment(\.scenePhase) private var phase
    @AppStorage(ThemeChoisi.cle) private var theme = "auto"

    init() {
        ApparenceOlive.installer()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let application = demarrage.application {
                    Racine()
                        .environment(application)
                        .environment(\.ecranDeDemonstration, demarrage.ecranDeDemonstration)
                } else {
                    EcranDeLancement()
                }
            }
            .tint(Theme.accent)
            // La police arrondie d'Olive, partout (feuilles comprises).
            .fontDesign(.rounded)
            .task { await demarrage.preparer() }
            .onAppear { ThemeChoisi.appliquer(theme) }
            .onChange(of: theme) { _, choix in ThemeChoisi.appliquer(choix) }
        }
        .onChange(of: phase) { _, nouvelle in demarrage.phase(nouvelle) }
    }
}

/// L'ouverture de l'app : le compte gardé sur l'iPhone est retrouvé sans attendre le réseau.
@MainActor
@Observable
final class Demarrage {
    private(set) var application: Application?
    private(set) var ecranDeDemonstration: String?

    func preparer() async {
        guard application == nil else { return }
        #if DEBUG
        if let demo = Demo.demandee() {
            ecranDeDemonstration = demo.ecran
            application = await demo.application()
            return
        }
        #endif
        // Ce que l'appareil dit de lui à l'Administration (`plateformeAppareil`).
        Application.plateformeAppareil = (UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone") + " · app native"
        let a = Application(reglages: .production, garde: TrousseauSession())
        a.sourceSante = SanteHealthKit()
        // Une réponse des serveurs d'Apple restée sans retour : l'app s'est fermée pendant l'attente, ils sont coupés.
        ServeurApple.verifierAuLancement()
        a.moteurLocal = MoteurApple()
        let centre = CentreNotifications()
        centre.reception = { [weak a] extra in a?.rappelTouche = extra["rappel"] }
        a.centreRappels = centre
        application = a
        await a.demarrer()
    }

    func phase(_ nouvelle: ScenePhase) {
        guard let application else { return }
        switch nouvelle {
        case .active:
            Task { await application.auPremierPlan() }
        case .background:
            // Une analyse IA en cours continue (`AnalyseDeFond`).
            AnalyseDeFond.partagee.enArrierePlan()
            // Le temps d'envoyer ce qui attend, avant que l'iPhone ne mette l'app en pause.
            let tache = UIApplication.shared.beginBackgroundTask(withName: "envoi")
            Task {
                await application.enArrierePlan()
                UIApplication.shared.endBackgroundTask(tache)
            }
        default:
            break
        }
    }
}

extension Reglages {
    /// Le vrai serveur (son adresse et sa clé publique sont dans le fichier d'informations de l'app) et le dossier
    /// des données sur l'iPhone.
    static var production: Reglages {
        let infos = Bundle.main.infoDictionary ?? [:]
        let serveur = (infos["AskesisServeur"] as? String).flatMap { URL(string: $0) } ?? URL(string: "https://serveur.invalid")!
        let dossier = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("Askesis", isDirectory: true)
        return Reglages(serveur: serveur, clePublique: infos["AskesisCle"] as? String ?? "", dossier: dossier)
    }
}

struct EcranDeLancement: View {
    var body: some View {
        ZStack {
            Theme.fond.ignoresSafeArea()
            VStack(spacing: 18) {
                Text("Askēsis").font(.system(size: 40, weight: .heavy, design: .rounded))
                ProgressView()
            }
        }
    }
}

/// L'écran qui convient à l'état de l'app : connexion, accord à donner, ou l'app elle-même.
struct Racine: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration

    var body: some View {
        Group {
            switch application.etat {
            case .demarrage: EcranDeLancement()
            case .deconnectee: EcranConnexion()
            case .accordRequis: EcranAccord()
            case .connectee: Onglets()
            }
        }
        .animation(.default, value: application.etat)
        .task {
            // La chaîne de compilation attend cette ligne pour photographier l'écran.
            guard let demonstration else { return }
            try? await Task.sleep(for: .seconds(2))
            print("CAPTURE:\(demonstration)")
        }
    }
}

struct Onglets: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.scenePhase) private var phase
    @State private var onglet = "repas"
    /// Le compte n'a pas de nom d'utilisateur : une fois connecté, on le demande (comme le site), puis plus rien
    /// avant la prochaine connexion.
    @State private var demandeDuNom = false
    /// Une analyse de repas retrouvée au serveur, ouverte pour validation.
    @State private var reprise: AnalyseOuverte?
    /// Une invitation à s'entraîner à deux, ouverte pour la rejoindre.
    @State private var invitationOuverte: DuoGymbro?
    /// Le + de la barre touché : l'écran du jour ouvre l'ajout du repas du moment.
    @State private var ajoutDemande = 0

    private var afficherAdmin: Bool { application.estAdmin || (demonstration ?? "").hasPrefix("admin") }

    /// Le questionnaire de la première connexion, une fois le nom choisi.
    private var questionnaireOuvert: Binding<Bool> {
        Binding(get: { (application.bilanInitialAFaire && !demandeDuNom) || demonstration == "bienvenue" }, set: { _ in })
    }

    /// « Par où veux-tu commencer ? », juste après le questionnaire (une liaison à part : le compilateur la vérifie plus vite).
    private var interetsOuverts: Binding<Bool> {
        Binding(get: {
            let apresQuestionnaire = application.interetsAChoisir && !application.bilanInitialAFaire && !demandeDuNom
            return apresQuestionnaire || demonstration == "interets"
        }, set: { ouvert in
            if !ouvert && application.interetsAChoisir { application.choisirInterets([]) }
        })
    }

    var body: some View {
        // Découpé en quatre (onglets, suivi, feuilles, alertes) : le compilateur vérifie chaque morceau à part, bien plus vite.
        avecAlertes(avecFeuilles(avecSuivi(ongletsEtBarre)))
    }

    /// Les onglets, sous la barre d'Olive.
    private var ongletsEtBarre: some View {
        TabView(selection: $onglet) {
            // La barre du système est cachée : celle d'Olive (Jour · Séance · + · Progrès · Moi) est posée par-dessus.
            EcranRepas(ajoutDemande: ajoutDemande)
                .avecBarreOlive()
                .tag("repas")
            EcranSeance()
                .avecBarreOlive()
                .tag("seance")
            EcranProgres()
                .avecBarreOlive()
                .tag("progres")
            EcranProfil()
                .avecBarreOlive()
                .tag("profil")
            // L'Administration : seulement pour le compte que le serveur reconnaît comme administrateur.
            if afficherAdmin {
                EcranAdmin()
                    .avecBarreOlive()
                    .tag("admin")
            }
        }
        .overlay(alignment: .bottom) {
            BarreOnglets(onglet: $onglet, admin: afficherAdmin) {
                // Le + : le repas du moment, sur l'écran du jour.
                onglet = "repas"
                ajoutDemande += 1
            }
            // Sous la barre, un fondu crème jusqu'au bas de l'écran : le contenu qui défile s'y efface.
            .background(alignment: .bottom) {
                LinearGradient(colors: [Theme.fond.opacity(0), Theme.fond, Theme.fond], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
            // Le clavier passe par-dessus la barre (elle ne remonte pas avec lui).
            .ignoresSafeArea(.keyboard)
        }
    }

    /// Ce qui suit l'app pendant qu'elle est ouverte : gymbros, administration, séances en direct, notifications touchées.
    private func avecSuivi<V: View>(_ base: V) -> some View {
        base
        .tint(Theme.accent)
        // Mes gymbros (demandes à accepter, amis) et ma saison publiée : au lancement et à chaque retour dans l'app.
        .task { await application.actualiserGymbro() }
        // L'administrateur reconnu par le serveur, le message à tous, l'appareil noté : au lancement et au retour.
        .task {
            await application.actualiserAdmin()
            if (demonstration ?? "").hasPrefix("admin") { onglet = "admin" }
        }
        .onChange(of: phase) { _, nouvelle in if nouvelle == .active { Task { await application.actualiserAdmin() } } }
        // Les séances en direct de mes gymbros et mes invitations : interrogées tant que l'app est au premier plan.
        .task(id: phase == .active) { if phase == .active { await application.boucleDirect() } }
        .onChange(of: phase) { _, nouvelle in if nouvelle == .active { Task { await application.actualiserGymbro() } } }
        .onChange(of: application.rappelTouche, initial: true) { _, type in
            // Toucher une notification ouvre ce qu'il faut : la séance (en pause, prévue, avant), sinon Repas du jour.
            guard let type else { return }
            onglet = ["pause", "seance", "avant", "defi"].contains(type) ? "seance" : (type == "profil" ? "profil" : "repas")
            application.rappelTouche = nil
        }
        .onChange(of: application.seanceDemandee) { _, demande in
            // Le coach de Repas ouvre un programme ou la saisie du cardio dans Séance.
            if demande != nil { onglet = "seance" }
        }
        .onChange(of: application.progresDemande) { _, demande in
            // Un autre écran (la carte « Ta semaine », une macro) ouvre le détail dans Progrès.
            if demande != nil { onglet = "progres" }
        }
    }

    /// Les feuilles, bandeaux et alertes posés par-dessus les onglets.
    private func avecFeuilles<V: View>(_ base: V) -> some View {
        base
        // La première connexion : le questionnaire (sexe, âge, taille, poids, activité, objectif), une fois le profil relu au serveur et le nom choisi.
        .fullScreenCover(isPresented: questionnaireOuvert) {
            FeuilleBilanInitial()
        }
        // Juste après le questionnaire : « Par où veux-tu commencer ? ».
        .sheet(isPresented: interetsOuverts) { FeuilleInterets() }
        .sheet(isPresented: $demandeDuNom, onDismiss: { application.remettreLeChoixDuPseudo() }) { FeuillePseudo() }
        .bilanDeSaisonEnAttente()
        .overlay(alignment: .top) {
            if application.analysePrete != nil {
                AnnonceAnalysePrete {
                    if let prete = application.prendreAnalysePrete() {
                        reprise = AnalyseOuverte(modele: ModeleAnalyseIA.reprise(application: application, prete: prete))
                    }
                } ignorer: {
                    application.ignorerAnalysePrete()
                }
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            // (Les captures de Repas et du salut s'en passent : l'invitation de démonstration cacherait le haut de l'écran.)
            if !["salut", "repas", "repas-liste", "premiers-pas", "astuces", "astuces-seance", "astuces-progres", "astuces-profil", "annonce"].contains(demonstration ?? "") && !(demonstration ?? "").hasPrefix("admin") {
                BandeauInvitationDuo { invitationOuverte = $0 }
                    .padding(.top, application.analysePrete != nil ? 70 : 6)
            }
        }
        .sheet(item: $invitationOuverte) { inv in
            FeuilleInvitationDuo(invitation: inv) { application.seanceDemandee = "encours" }
        }
    }

    /// Les alertes (gymbros, défis, analyse) et l'onglet ouvert pour une capture d'écran.
    private func avecAlertes<V: View>(_ base: V) -> some View {
        base
        .alert(application.annonceDirect?.titre ?? "", isPresented: Binding(get: { application.annonceDirect != nil }, set: { if !$0 { application.annonceDirect = nil } })) {
            Button("OK") { application.annonceDirect = nil }
        } message: { Text(application.annonceDirect?.sous ?? "") }
        .alert("Gymbro", isPresented: Binding(get: { application.infoDirect != nil }, set: { if !$0 { application.infoDirect = nil } })) {
            Button("OK", role: .cancel) { application.infoDirect = nil }
        } message: { Text(application.infoDirect ?? "") }
        .animation(.default, value: application.analysePrete != nil)
        .sheet(item: $reprise) { ouverte in
            NavigationStack {
                FeuilleAnalyseIA(modele: ouverte.modele) { reprise = nil }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { reprise = nil } } }
            }
        }
        // Un défi entre gymbros gagné, ou un gymbro qui passe devant moi.
        .alert("Défi gagné !", isPresented: Binding(get: { application.defiGagne != nil }, set: { if !$0 { application.defiGagne = nil } })) {
            Button("Super !") { application.defiGagne = nil }
        } message: { Text("\(application.defiGagne?.exercice ?? "") · badge Vainqueur et +\(Defis.xpVictoire) XP de saison") }
        .alert("Tu t'es fait dépasser", isPresented: Binding(get: { application.defiDepasse != nil && application.defiGagne == nil }, set: { if !$0 { application.defiDepasse = nil } })) {
            Button("Voir") { application.defiDepasse = nil; onglet = "profil"; application.ouvrirGymbro = "classement" }
            Button("Plus tard", role: .cancel) { application.defiDepasse = nil }
        } message: { Text("@\(application.defiDepasse?.devant ?? "") t'a dépassé : \(application.defiDepasse?.exercice ?? "")") }
        .alert("Analyse de ton repas", isPresented: Binding(get: { application.infoIA != nil }, set: { _ in application.infoIA = nil })) {
            Button("OK") { application.infoIA = nil }
        } message: {
            Text(application.infoIA ?? "")
        }
        .onChange(of: application.pseudoAChoisir, initial: true) { _, besoin in
            demandeDuNom = besoin
        }
        .onAppear {
            if ["profil", "profil-bas", "profil-ia", "ia-serveur", "seances-prevues", "gymbro", "gymbro-classement", "gymbro-amis", "gymbro-defi", "gymbro-fiche", "gymbro-direct", "profil-modif", "astuces-profil"].contains(demonstration ?? "") { onglet = "profil" }
            if ["corps", "compo", "mesures", "photos", "nutrition", "nutrition2", "activite", "activite2", "muscu", "muscu2", "muscu3", "resume", "resume2", "analyse-periode", "programme-progres", "reglages-zones", "maintenance", "astuces-progres"].contains(demonstration ?? "") { onglet = "progres" }
            if ["seance", "programme", "edition", "passee", "encours", "exercices", "bilan", "fiche", "consignes", "perso", "cardio", "saisiecardio", "seance-dos", "saison", "bilan-saison", "reglages-seance", "programme-ia", "programme-ia-recap", "programme-ia-resultat", "encours-duo", "astuces-seance", "astuces-encours"].contains(demonstration ?? "") { onglet = "seance" }
        }
    }
}

extension View {
    /// Un onglet sous la barre d'Olive : la barre du système cachée, la place de celle d'Olive gardée en bas.
    func avecBarreOlive() -> some View {
        modifier(PlaceBarreOlive())
    }
}

/// La place de la barre d'Olive sous le contenu d'un onglet. Un `safeAreaInset` posé autour de la `NavigationStack` n'atteint
/// pas les listes qu'elle contient (la fin de chaque onglet restait sous la barre) : la marge est ajoutée à la zone sûre du
/// contrôleur de l'onglet, comme le fait la vraie barre d'onglets, donc aussi aux écrans poussés. Si ce contrôleur n'est pas
/// trouvé, le `safeAreaInset` reste en secours.
private struct PlaceBarreOlive: ViewModifier {
    @State private var parLaZoneSure = false

    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .tabBar)
            .background(SondeOnglet(hauteur: BarreOnglets.hauteur) { ok in if parLaZoneSure != ok { parLaZoneSure = ok } })
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: parLaZoneSure ? 0 : BarreOnglets.hauteur) }
    }
}

/// Un contrôleur invisible posé dans l'onglet : il remonte jusqu'au contrôleur de l'onglet (celui dont le parent est la barre
/// d'onglets) et agrandit sa zone sûre du bas de la hauteur de la barre d'Olive.
private struct SondeOnglet: UIViewControllerRepresentable {
    let hauteur: CGFloat
    let resultat: (Bool) -> Void

    func makeUIViewController(context: Context) -> Sonde { Sonde(hauteur: hauteur, resultat: resultat) }

    func updateUIViewController(_ sonde: Sonde, context: Context) {
        sonde.hauteur = hauteur
        sonde.resultat = resultat
        sonde.appliquer()
    }

    final class Sonde: UIViewController {
        var hauteur: CGFloat
        var resultat: (Bool) -> Void

        init(hauteur: CGFloat, resultat: @escaping (Bool) -> Void) {
            self.hauteur = hauteur
            self.resultat = resultat
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { nil }

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            appliquer()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            appliquer()
        }

        func appliquer() {
            var c: UIViewController? = parent
            while let courant = c, !(courant.parent is UITabBarController) { c = courant.parent }
            guard let onglet = c else { return }
            if onglet.additionalSafeAreaInsets.bottom != hauteur { onglet.additionalSafeAreaInsets.bottom = hauteur }
            let rappel = resultat
            DispatchQueue.main.async { rappel(true) }
        }
    }
}
