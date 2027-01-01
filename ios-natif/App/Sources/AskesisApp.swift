import SwiftUI
import UIKit
import AskesisCoeur

@main
struct AskesisApp: App {
    @UIApplicationDelegateAdaptor(DelegueApp.self) private var delegue
    @State private var demarrage = Demarrage.partage
    @Environment(\.scenePhase) private var phase
    @AppStorage(ThemeChoisi.cle) private var theme = "auto"

    init() {
        // Les règles de l'app là où elles s'écartent de l'appli web, avant le premier calcul.
        Regles.natives = true
        ApparenceOlive.installer()
        ChiffresTouches.installer()
        MusiqueDeFond.laisserJouer()
        // Avant la fin du lancement : une notification touchée peut être ce qui ouvre l'app, et iOS la donne à ce moment-là.
        _ = CentreNotifications.partage
        // Les boutons de l'écran verrouillé (séance en cours) : branchés dès le lancement, même en arrière-plan.
        ActiviteEnDirect.partagee.brancher(Demarrage.partage)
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
            // Un doigt qui glisse n'appuie sur rien (`StylePose`).
            .background { Doigt.Pose() }
            .task {
                TelechargementGemma.effacerAnciens()
                await demarrage.preparer()
                #if DEBUG
                MesureFluidite.partagee.commencer()
                #endif
            }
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
    /// Le seul : l'app et les boutons de l'écran verrouillé (qui peuvent la lancer en arrière-plan) le partagent.
    static let partage = Demarrage()

    private(set) var application: Application?
    private(set) var ecranDeDemonstration: String?

    func preparer() async {
        guard application == nil else { return }
        #if DEBUG
        if let demo = Demo.demandee() {
            ecranDeDemonstration = demo.ecran
            let a = await demo.application()
            // « notification » : de vraies notifications, une vraie séance en direct ; les autres captures n'y touchent pas.
            if demo.notifications {
                brancherNotifications(a)
                ActiviteEnDirect.partagee.suivre(a)
            }
            application = a
            return
        }
        #endif
        // Ce que l'appareil dit de lui à l'Administration (`plateformeAppareil`).
        Application.plateformeAppareil = (UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone") + " · app native"
        let a = Application(reglages: .production, garde: TrousseauSession())
        // L'IA en ligne (Gemini) est coupée pour l'instant : seule l'IA de l'iPhone répond.
        a.iaEnLigneCoupee = true
        a.sourceSante = SanteHealthKit()
        // Une réponse des serveurs d'Apple restée sans retour : l'app s'est fermée pendant l'attente, ils sont coupés.
        ServeurApple.verifierAuLancement()
        // L'IA de l'iPhone : Apple Intelligence, sinon Gemma une fois téléchargé.
        a.moteurLocal = MoteurIPhone()
        brancherNotifications(a)
        ActiviteEnDirect.partagee.suivre(a)
        application = a
        Task { await SuiviNotifications.partage.relire() }
        await a.demarrer()
        noterLEauDuWidget()
        // L'activité en direct suit la séance gardée sur l'iPhone (ou s'efface si elle s'est finie ailleurs).
        ActiviteEnDirect.partagee.maj(a.entrainement?.etatActivite())
    }

    /// L'app relancée en arrière-plan (bouton de l'écran verrouillé, Siri) : le compte gardé sur l'iPhone, sans attendre le réseau.
    /// `nil` : personne n'est connecté.
    func compteLocal() async -> Application? {
        if application?.depot == nil { Task { await preparer() } }
        for _ in 0..<60 {
            if let application, application.depot != nil {
                noterLEauDuWidget()
                return application
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    /// L'eau bue depuis le widget pendant que l'app dormait.
    private func noterLEauDuWidget() {
        guard let depot = application?.depot else { return }
        for verre in EauEnAttente.prendre() { depot.ajouterEau(verre.ml, jour: verre.jour, verifie: true) }
    }

    /// Les notifications de l'iPhone, et ce qu'ouvre chacune quand on la touche.
    private func brancherNotifications(_ a: Application) {
        let centre = CentreNotifications.partage
        a.centreRappels = centre
        centre.reception = { [weak a] rappel in
            // La fin d'un repos : la séance en cours, en grand. Les autres : `Onglets` choisit l'écran.
            if rappel == CentreNotifications.repos { a?.seanceDemandee = "encours" } else { a?.rappelTouche = rappel }
        }
    }

    func phase(_ nouvelle: ScenePhase) {
        if nouvelle == .active { Task { await SuiviNotifications.partage.relire() } }
        guard let application else { return }
        switch nouvelle {
        case .active:
            finirEnvoi()
            noterLEauDuWidget()
            ActiviteEnDirect.partagee.auPremierPlan(application.entrainement?.etatActivite())
            Task { await application.auPremierPlan() }
        case .background:
            // Une analyse IA en cours continue (`AnalyseDeFond`).
            AnalyseDeFond.partagee.enArrierePlan()
            // Le temps d'envoyer ce qui attend, avant que l'iPhone ne mette l'app en pause. S'il s'épuise (réseau absent), l'app
            // rend la main d'elle-même : sans cela, l'iPhone la fermait.
            finirEnvoi()
            envoi = UIApplication.shared.beginBackgroundTask(withName: "envoi") { [weak self] in
                MainActor.assumeIsolated { self?.finirEnvoi() }
            }
            let celui = envoi
            Task {
                await application.enArrierePlan()
                if envoi == celui { finirEnvoi() }
            }
        default:
            break
        }
    }

    /// Le temps d'arrière-plan demandé à l'iPhone, tant qu'il court.
    @ObservationIgnored private var envoi = UIBackgroundTaskIdentifier.invalid

    private func finirEnvoi() {
        guard envoi != .invalid else { return }
        UIApplication.shared.endBackgroundTask(envoi)
        envoi = .invalid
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
        return Reglages(serveur: serveur, clePublique: infos["AskesisCle"] as? String ?? "", dossier: dossier, retourApp: Bundle.main.bundleIdentifier.map { $0 + "://compte" })
    }
}

struct EcranDeLancement: View {
    /// La taille du logo, et son milieu au milieu de l'écran : ceux de l'image qu'iOS montre avant que l'app ne démarre
    /// (`UILaunchScreen`, Dessins/logo). Rien ne bouge quand cet écran prend la suite.
    private static let logo = CGSize(width: 64, height: 80)

    var body: some View {
        Theme.fond
            .overlay {
                LogoAskesis()
                    .frame(width: Self.logo.width, height: Self.logo.height)
                    .overlay(alignment: .top) {
                        VStack(spacing: 18) {
                            Text("Askēsis").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(Theme.encre)
                            ProgressView()
                        }
                        .fixedSize()
                        .offset(y: Self.logo.height + 18)
                    }
            }
            .ignoresSafeArea()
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
        // Le lien d'un email du compte ramène ici (confirmer son adresse, choisir un nouveau mot de passe).
        .onOpenURL { url in Task { await application.ouvrirLien(url) } }
        .sheet(isPresented: Binding(get: { application.nouveauMotDePasseDemande }, set: { application.nouveauMotDePasseDemande = $0 })) { FeuilleMotDePasse() }
        .alert("Lien reçu par email", isPresented: Binding(get: { application.messageLien != nil }, set: { if !$0 { application.messageLien = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(application.messageLien ?? "")
        }
        .task {
            // La chaîne de compilation attend cette ligne pour photographier l'écran.
            guard let demonstration else { return }
            try? await Task.sleep(for: .seconds(2))
            print("MUSIQUE:\(MusiqueDeFond.reglage)")
            print("CAPTURE:\(demonstration)")
        }
    }
}

struct Onglets: View {
    @Environment(Application.self) private var application
    @Environment(\.ecranDeDemonstration) private var demonstration
    @Environment(\.scenePhase) private var phase
    @State private var onglet = "repas"
    /// Séance ou Progrès s'est montré : Jour, s'il ne l'a pas encore fait, s'ouvrira après lui.
    @State private var autreOngletVu = false
    /// Le compte n'a pas de nom d'utilisateur : une fois connecté, on le demande (comme le site), puis plus rien
    /// avant la prochaine connexion.
    @State private var demandeDuNom = false
    /// Une analyse de repas retrouvée au serveur, ouverte pour validation.
    @State private var reprise: AnalyseOuverte?
    /// La pesée ouverte par un appui long sur le +, l'icône de l'app ou Siri.
    @State private var pesee: SaisieRapide?
    /// Une invitation à s'entraîner à deux, ouverte pour la rejoindre.
    @State private var invitationOuverte: DuoGymbro?
    /// La hauteur des bandeaux posés au-dessus de la barre (0 : aucun).
    @State private var bandeaux: CGFloat = 0
    /// « Mon profil », ouvert par le rond en haut des onglets ; sur l'objectif quand Progrès propose d'en changer.
    @State private var profilOuvert = false
    @State private var profilSurObjectif = false
    /// Gymbro, ouvert par une alerte de défi.
    @State private var gymbro: OuvertureGymbro?
    /// Le + de la barre touché, compté par onglet : chaque écran ouvre ce qu'on y ajoute (un repas, une séance, une mesure ou un bilan).
    @State private var ajouts: [String: Int] = [:]
    /// Progrès : un détail est ouvert par-dessus la page ; « Progrès » retouché dans la barre (un compteur) y ramène.
    @State private var detailDeProgres = false
    @State private var retoursDeProgres = 0

    /// La conversation avec Hector, ouverte de Jour ou de Progrès.
    @State private var hector = DiscussionHector()

    /// Pour les captures : l'Administration, ouverte sans passer par le profil.
    @State private var adminOuvert = false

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
        avecAlertes(avecFeuilles(avecSuivi(ongletsEtBarre))).environment(hector)
    }

    /// Les onglets, sous la barre d'Olive.
    private var ongletsEtBarre: some View {
        TabView(selection: $onglet) {
            // La barre du système est cachée : celle d'Hector (Jour · Séance · Progrès, et le + à part) est posée par-dessus.
            EcranRepas(ajoutDemande: ajouts["repas", default: 0], apresUnAutre: autreOngletVu)
                .avecBarreOlive()
                .tag("repas")
            EcranSeance(ajoutDemande: ajouts["seance", default: 0])
                .avecBarreOlive()
                .onAppear { autreOngletVu = true }
                .tag("seance")
            EcranProgres(ajoutDemande: ajouts["progres", default: 0], retourDemande: retoursDeProgres, detailOuvert: $detailDeProgres)
                .avecBarreOlive()
                .onAppear { autreOngletVu = true }
                .tag("progres")
        }
        .overlay(alignment: .bottom) {
            BarreOnglets(onglet: ongletTouche, ouvrir: ouvrir) { ajouts[onglet, default: 0] += 1 }
            // Derrière la barre, le contenu qui défile s'efface dans le fond, de juste au-dessus d'elle jusqu'au bord de l'écran.
            // (Sans hauteur fixe : avec elle, le fondu s'arrêtait à la barre et le contenu réapparaissait dessous, coupé net.)
            .background {
                LinearGradient(stops: [.init(color: Theme.fond.opacity(0), location: 0), .init(color: Theme.fond.opacity(0.7), location: 0.24),
                                       .init(color: Theme.fond.opacity(0.96), location: 0.45), .init(color: Theme.fond, location: 0.62)],
                               startPoint: .top, endPoint: .bottom)
                    .padding(.top, -BarreOnglets.fondu)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
            // Le clavier passe par-dessus la barre (elle ne remonte pas avec lui).
            .ignoresSafeArea(.keyboard)
        }
        // Le rond du profil, un seul pour les trois onglets : la même taille et la même place partout. Un détail de Progrès a sa période là.
        .overlay(alignment: .topTrailing) {
            let cede = onglet == "progres" && detailDeProgres
            ZStack {
                if !cede { RondProfil().scenePadding(.trailing).transition(.opacity) }
            }
            .animation(.easeOut(duration: 0.2), value: cede)
        }
    }

    /// L'onglet choisi dans la barre. Celui où l'on est déjà, retouché, revient au début, comme partout sur iOS.
    private var ongletTouche: Binding<String> {
        Binding(get: { onglet }, set: { touche in
            if touche == onglet && touche == "progres" { retoursDeProgres += 1 }
            onglet = touche
        })
    }

    /// Une action demandée d'un geste, de n'importe quel onglet.
    private func ouvrir(_ action: ActionRapide) {
        switch action {
        case .peser:
            let auj = application.aujourdHui()
            var s = application.depot?.saisieRapide(.poids, jour: auj, aujourdHui: auj)
            if let kg = ActionsRapides.partage.poidsDit { s?.champ = SaisieDeQuantite.texte(kg) }
            ActionsRapides.partage.poidsDit = nil
            pesee = s
        case .repas, .scanner:
            ActionsRapides.partage.scanner = action == .scanner
            onglet = "repas"
            ajouts["repas", default: 0] += 1
        case .seance: application.seanceDemandee = application.entrainement?.seance != nil ? "encours" : "ajout"
        case .cardio: application.seanceDemandee = "cardio"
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
            if (demonstration ?? "").hasPrefix("admin") { adminOuvert = true }
        }
        .onChange(of: phase) { _, nouvelle in if nouvelle == .active { Task { await application.actualiserAdmin() } } }
        // Les séances en direct de mes gymbros et mes invitations : interrogées tant que l'app est au premier plan.
        .task(id: phase == .active) { if phase == .active { await application.boucleDirect() } }
        .onChange(of: phase) { _, nouvelle in if nouvelle == .active { Task { await application.actualiserGymbro() } } }
        // Minuit passe, l'app ouverte : les écrans qui montrent « aujourd'hui » suivent.
        .task { application.suivreLeJour() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in application.suivreLeJour() }
        .onChange(of: application.rappelTouche, initial: true) { _, type in
            // Toucher une notification ouvre ce qu'il faut : la séance (en pause, prévue, avant), sinon Repas du jour (les défis de la semaine y sont) ; le rond du
            // haut des onglets, le profil, par-dessus l'onglet où l'on est.
            guard let type else { return }
            profilSurObjectif = type == "objectif"
            profilOuvert = type == "profil" || type == "objectif"
            if !profilOuvert { onglet = ["pause", "seance", "avant"].contains(type) ? "seance" : "repas" }
            // Le rappel des défis de la semaine : ils ressortent du palier, en haut de Jour.
            if type == "defi" { application.defisSortis = true }
            application.rappelTouche = nil
        }
        .onChange(of: ActionsRapides.partage.demandee, initial: true) { _, action in
            // L'icône de l'app ou Siri : les feuilles de la racine se referment, puis l'action s'ouvre.
            guard let action else { return }
            ActionsRapides.partage.demandee = nil
            profilOuvert = false
            hector.ouverte = false
            gymbro = nil
            Task { await attendreLesFeuillesRefermees(); ouvrir(action) }
        }
        .onChange(of: application.seanceDemandee, initial: true) { _, demande in
            // Le coach de Repas ouvre un programme ou la saisie du cardio dans Séance (Gymbro, une séance à deux ;
            // la fin d'un repos touchée sur l'écran verrouillé, la séance en cours : elle peut avoir ouvert l'app).
            if demande != nil { profilOuvert = false; onglet = "seance" }
        }
        .onChange(of: application.progresDemande) { _, demande in
            // Un autre écran (la carte « Ta semaine », une macro) ouvre le détail dans Progrès.
            if demande != nil { onglet = "progres" }
        }
        .onChange(of: application.jourDemande) { _, jour in
            // Et Progrès, le jour d'un repas à vérifier.
            if jour != nil { onglet = "repas" }
        }
    }

    /// Les feuilles, bandeaux et alertes posés par-dessus les onglets.
    private func avecFeuilles<V: View>(_ base: V) -> some View {
        base
        .sheet(isPresented: $profilOuvert) { EcranProfil(surObjectif: profilSurObjectif) }
        .sheet(isPresented: $hector.ouverte) { if let modele = hector.modele { FeuilleOlive(modele: modele) } }
        .sheet(item: $gymbro) { EcranGymbro(ouvrir: $0) }
        .sheet(item: $pesee) { saisie in
            FeuilleSaisieRapide(saisie: saisie) { saisie, verifie in
                let auj = application.aujourdHui()
                return application.depot?.valider(saisie, jour: auj, aujourdHui: auj, verifie: verifie) ?? .invalide
            }
        }
        .fullScreenCover(isPresented: $adminOuvert) { EcranAdmin() }
        // La première connexion : le questionnaire (sexe, âge, taille, poids, activité, objectif), une fois le profil relu au serveur et le nom choisi.
        .fullScreenCover(isPresented: questionnaireOuvert) {
            FeuilleBilanInitial()
        }
        // Juste après le questionnaire : « Par où veux-tu commencer ? ».
        .sheet(isPresented: interetsOuverts) { FeuilleInterets() }
        .sheet(isPresented: $demandeDuNom, onDismiss: { application.remettreLeChoixDuPseudo() }) { FeuillePseudo() }
        .bilanDeSaisonEnAttente()
        .environment(\.hauteurBandeaux, bandeaux)
        // L'analyse prête et l'invitation d'un gymbro, au-dessus de la barre : en haut, elles cachaient les boutons de l'écran.
        .overlay(alignment: .bottom) {
            VStack(spacing: 8) {
                if application.analysePrete != nil {
                    AnnonceAnalysePrete {
                        if let prete = application.prendreAnalysePrete() {
                            reprise = AnalyseOuverte(modele: ModeleAnalyseIA.reprise(application: application, prete: prete))
                        }
                    } ignorer: {
                        application.ignorerAnalysePrete()
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                // (Les captures de Jour et de Progrès s'en passent, sauf « corps », où un test regarde qu'il ne couvre rien.)
                if !["salut", "repas", "repas-liste", "palier-badges", "profil", "premiers-pas", "astuces", "astuces-seance", "astuces-profil", "annonce"].contains(demonstration ?? "")
                    && !(demonstration ?? "").hasPrefix("admin") && (demonstration == "corps" || !EcranProgres.demonstration(demonstration ?? "")) {
                    BandeauInvitationDuo { invitationOuverte = $0 }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bandeaux = $0 > 1 ? $0 + 8 : 0 }
            .padding(.bottom, BarreOnglets.hauteur)
            .ignoresSafeArea(.keyboard)
        }
        .sheet(item: $invitationOuverte) { inv in
            FeuilleInvitationDuo(invitation: inv) { application.seanceDemandee = "encours" }
        }
    }

    /// Les alertes (gymbros, défis, analyse) et l'onglet ouvert pour une capture d'écran.
    private func avecAlertes<V: View>(_ base: V) -> some View {
        base
        .annoncesDesGymbros(racine: true)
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
            Button("Voir") {
                application.defiDepasse = nil
                // L'alerte se referme d'abord : iOS n'ouvre rien avant.
                Task { await attendreLesFeuillesRefermees(); gymbro = .classement }
            }
            Button("Plus tard", role: .cancel) { application.defiDepasse = nil }
        } message: { Text("@\(application.defiDepasse?.devant ?? "") t'a dépassé : \(application.defiDepasse?.exercice ?? "")") }
        .demandeDesPesees()
        .alert("Analyse de ton repas", isPresented: Binding(get: { application.infoIA != nil }, set: { _ in application.infoIA = nil })) {
            Button("OK") { application.infoIA = nil }
        } message: {
            Text(application.infoIA ?? "")
        }
        .onChange(of: application.pseudoAChoisir, initial: true) { _, besoin in
            demandeDuNom = besoin
        }
        .onAppear {
            if ["profil", "profil-bas", "profil-ia", "ia-serveur", "ia-absente", "profil-modif", "astuces-profil"].contains(demonstration ?? "") { profilOuvert = true }
            if EcranProgres.demonstration(demonstration ?? "") { onglet = "progres" }
            if ["seance", "seances-prevues", "gymbro", "gymbro-classement", "gymbro-amis", "gymbro-defi", "gymbro-fiche", "gymbro-direct", "programme", "edition", "passee", "encours", "exercices", "bilan", "fiche", "consignes", "perso", "cardio", "saisiecardio", "saisiecardio-fin", "seance-corps", "seance-femme", "reglages-seance", "programme-ia", "programme-ia-recap", "programme-ia-resultat", "encours-duo", "encours-repos", "encours-tout", "encours-geste", "consignes-geste", "astuces-seance", "astuces-encours", "verrou", "notification", "notifications-coupees", "ajout-seance", "correction", "seance-deja-faite"].contains(demonstration ?? "") { onglet = "seance" }
        }
    }
}

extension View {
    /// Un onglet sous la barre d'Olive : la barre du système cachée ; la `NavigationStack` de l'onglet laisse en bas de ses
    /// listes la place de la barre d'Olive (voir `margeBarreOlive`). Un `safeAreaInset` posé ici n'atteignait pas les listes
    /// de la `NavigationStack` : la fin de chaque onglet restait cachée sous la barre.
    func avecBarreOlive() -> some View {
        self.toolbar(.hidden, for: .tabBar)
            .environment(\.ongletSousBarreOlive, true)
    }
}
