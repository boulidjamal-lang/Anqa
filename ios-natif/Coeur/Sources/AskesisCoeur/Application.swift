import Foundation
import Observation

/// Où l'app trouve son serveur, et où elle garde ses données.
public struct Reglages: Sendable {
    public var serveur: URL
    /// La clé publique du projet (celle de l'appli web : elle ne donne accès à rien sans un compte).
    public var clePublique: String
    /// Le dossier des données de l'app sur l'appareil ; chaque compte y a le sien.
    public var dossier: URL
    /// Le temps laissé après un geste avant d'envoyer (d'autres gestes suivent souvent) : 2,5 s, comme l'appli web.
    public var delaiEnvoi: Duration = .milliseconds(2500)
    /// Où mènent les liens reçus par email (confirmer son adresse, choisir un nouveau mot de passe) : le site d'Askēsis.
    /// L'adresse doit figurer parmi celles que le projet accepte.
    public var retourEmail = "https://boulidjamal-lang.github.io/mon-coach/"
    /// L'adresse qui rouvre l'app elle-même (`com.jambou.askesis://compte`) : les emails du compte y mènent quand elle est connue.
    /// Tant que le projet ne l'accepte pas, le serveur renvoie vers le site, comme avant.
    public var retourApp: String?

    public init(serveur: URL, clePublique: String, dossier: URL, retourApp: String? = nil) {
        self.retourApp = retourApp
        self.serveur = serveur
        self.clePublique = clePublique
        self.dossier = dossier
    }
}

/// L'app, sans ses écrans : le compte connecté, ses données sur l'appareil, leur synchronisation.
///
/// Les écrans lisent cet état et appellent ces gestes ; rien d'autre ne touche au compte ni aux données. Tout se
/// passe sur le fil principal.
@MainActor
@Observable
public final class Application {
    public enum Etat: Equatable, Sendable {
        /// L'app s'ouvre : on ne sait pas encore s'il y a un compte.
        case demarrage
        case deconnectee
        /// Connecté, mais les conditions et le traitement des données de santé n'ont pas été acceptés pour ce compte.
        case accordRequis
        case connectee
    }

    public enum Synchro: Equatable, Sendable {
        case aJour
        case enCours
        /// Pas de réseau : ce qui est noté reste sur l'appareil et partira au retour du réseau.
        case enAttente
        case erreur(String)
    }

    public private(set) var etat: Etat = .demarrage
    public private(set) var synchro: Synchro = .aJour
    /// Le profil du compte a été relu au serveur au moins une fois depuis la connexion : le bilan initial peut se proposer sans risquer de
    /// passer devant un compte qui a déjà son profil ailleurs.
    public private(set) var profilRelu = false
    /// L'adresse du compte connecté.
    public private(set) var email = ""
    /// Ce qu'il faut dire à la personne en revenant à l'écran de connexion (session fermée par le serveur…).
    public private(set) var avis: String?
    /// Le lien « mot de passe oublié » a rouvert l'app : le nouveau mot de passe est à choisir.
    public var nouveauMotDePasseDemande = false
    /// Ce qu'il faut dire d'un lien reçu par email qui n'a pas marché.
    public var messageLien: String?
    /// Monte d'un cran à chaque changement des données : les écrans se redessinent quand il bouge.
    public internal(set) var version = 0
    /// L'IA du compte est prête : ce qui mène à l'IA ne se montre que dans ce cas (`.ia-seulement`).
    public internal(set) var iaPrete = false
    /// Quand l'IA en ligne a été relue pour la dernière fois (`actualiserIA`), en secondes.
    @ObservationIgnored var iaRelueLe: Double?
    /// L'en-tête d'accueil de Repas (logo, « Bonjour », photo) se montre au démarrage de l'app, puis se replie : `false` ensuite.
    public var salutAffiche = true
    /// Les trois défis de la semaine sont sortis du palier, en haut de Jour : au lancement de l'app, puis quand on touche le palier.
    public var defisSortis = true
    /// Apple Intelligence est prête sur cet iPhone et c'est elle le moteur : le texte (coach, idées, bilan, analyse d'un repas
    /// décrit) se fait sur l'iPhone, sans réseau ni compte IA.
    public internal(set) var iaSurIphone = false
    /// Ce que sait faire l'iPhone (`etatIAIphone`) ; `nil` : pas encore lu, ou pas d'Apple Intelligence dans cette version.
    public internal(set) var etatIAIphone: EtatMoteurLocal?
    /// Apple Intelligence, branchée par l'app (FoundationModels) ; `nil` : seule l'IA en ligne répond.
    @ObservationIgnored public var moteurLocal: (any MoteurLocalIA)? {
        didSet { clientIA?.moteurLocal = moteurLocal }
    }
    /// Les vignettes des repas déjà lues sur le disque (`photoRepas`).
    var cachePhotosRepas: [String: Data] = [:]
    /// L'enregistrement sur l'appareil a échoué (plus de place) : ce qui est noté n'y est pas encore.
    public private(set) var erreurStockage: String?
    /// Le nom d'utilisateur du compte connecté ; `nil` tant qu'il n'en a pas (ou qu'on ne l'a pas encore lu).
    public private(set) var pseudo: String?
    /// Le compte n'a pas de nom d'utilisateur : l'écran le demande une fois (comme l'appli web à la connexion).
    public private(set) var pseudoAChoisir = false
    /// Le serveur n'a pas encore ce qu'il faut pour les noms d'utilisateur (le SQL n'est pas exécuté).
    public private(set) var pseudoIndisponible = false
    /// Si le compte partage ses séances avec ses gymbros (par défaut oui).
    public internal(set) var partageSeances = true
    /// Les recettes du compte, gardées sur l'appareil (lues à chaque connexion), et celles que l'administration a rendues
    /// accessibles à tous.
    public private(set) var recettesPerso: [JSONValeur] = []
    public private(set) var recettesPartagees: [JSONValeur] = []

    public let reglages: Reglages
    public let compte: Compte
    /// Les données du compte connecté ; `nil` sans compte.
    public private(set) var depot: Depot?
    /// Le jour de l'appareil (les tests le fixent).
    public var aujourdHui: @MainActor () -> String = { Jours.jour() }
    /// Le nom actuel d'un produit, par code-barres (`nomsParCode` de l'appli web, gardé sur l'appareil pour ce
    /// compte) : un aliment renommé dans la base s'affiche sous son nouveau nom dans « Déjà mangé ». Rempli par la
    /// recherche en ligne.
    public var nomsParCode: [(code: String, nom: String)] = []
    /// La recherche d'aliments en ligne du compte connecté ; `nil` sans compte.
    @ObservationIgnored public private(set) var recherche: RechercheEnLigne?
    /// Les aliments dont on a déjà vérifié s'ils sont dans la base commune (une fois par aliment et par session).
    @ObservationIgnored var alimentsVerifies: Set<String> = []
    /// L'IA du compte, par le serveur (l'analyse d'un repas) ; `nil` sans compte.
    @ObservationIgnored public internal(set) var clientIA: ClientIA?
    /// L'accord de la personne pour envoyer ses repas à Gemini est demandé : la question se montre.
    public internal(set) var accordIAEnAttente = false
    @ObservationIgnored var suiteAccordIA: CheckedContinuation<Bool, Never>?
    /// Une analyse restée au serveur est prête : « Ton analyse de repas est prête ».
    public internal(set) var analysePrete: AnalysePrete?
    /// Ce que l'IA dit à la personne hors d'une analyse (une analyse qui n'a pas abouti).
    public var infoIA: String?
    @ObservationIgnored var veilleIA: Task<Void, Never>?
    /// La musculation du compte connecté (séance en cours, programmes, séances passées) ; `nil` sans compte.
    @ObservationIgnored public private(set) var entrainement: Entrainement?

    /// Apple Santé : l'accès à HealthKit (donné par l'app), et si ce téléphone est relié à Santé.
    @ObservationIgnored public var sourceSante: (any SourceSante)?
    public private(set) var santeConnectee = false
    /// Santé est reliée, mais les séances de sport n'ont pas encore été demandées.
    public private(set) var seancesSanteAAutoriser = false
    @ObservationIgnored private var derniereLectureSante = 0.0

    /// Les notifications : le centre de notifications de l'iPhone (donné par l'app), les rappels choisis, et si les
    /// notifications sont coupées pour l'app dans les Réglages de l'iPhone.
    @ObservationIgnored public var centreRappels: (any CentreDeRappels)?
    /// L'IA en ligne (Gemini, par le serveur) coupée : rien ne part chez Google, tout passe par l'IA de l'iPhone. L'app la
    /// coupe pour l'instant ; à régler avant la connexion (le client de l'IA la lit à sa création).
    @ObservationIgnored public var iaEnLigneCoupee = false
    /// L'activité en direct de la séance (écran verrouillé, Dynamic Island) : reçoit l'état de la séance en cours à chaque
    /// changement et chaque seconde qu'elle est à l'écran (`nil` quand il n'y en a plus).
    @ObservationIgnored public var surSeance: ((Entrainement.EtatActivite?) -> Void)?
    public private(set) var reglagesRappels = ReglagesRappels()
    public private(set) var notificationsCoupees = false
    /// Ce que la personne a touché dans une notification (`pause`, `pesee`…) : l'écran qui convient s'ouvre, puis le oublie.
    public var rappelTouche: String?
    /// Le détail de Progrès qu'un autre écran demande d'ouvrir ; Progrès l'ouvre, puis l'oublie.
    public var progresDemande: Reperes.Sujet?
    /// Le jour que Progrès demande de montrer dans Jour (un repas à vérifier) ; Jour y va, puis l'oublie.
    public var jourDemande: String?
    /// Ce qu'un autre écran (le coach de Repas, Progrès) demande d'ouvrir dans Séance : `cardio`, `programme:` suivi de l'identifiant du
    /// programme, `passee:` suivi du rang d'une séance passée.
    public var seanceDemandee: String?
    /// Monte d'un cran quand les astuces sont relancées : l'écran où elles commencent revient à la première.
    public internal(set) var astucesRelancees = 0

    /// L'instant présent, à l'horloge de l'app (celle des captures est fixe).
    public var maintenant: Date { Date(timeIntervalSince1970: horloge()) }

    /// Le jour de la dernière lecture (`suivreLeJour`).
    @ObservationIgnored private var jourVu: String?

    /// Remet la carte « Premiers pas » en haut de Repas (`reafficherPremiersPas`).
    public func reafficherPremiersPas() {
        depot?.enregistrerPremiersPas(masque: false)
        version += 1
    }

    /// Retient les centres d'intérêt choisis (`validerInterets`) et ouvre l'écran du premier : Repas pour la nutrition, sinon Séance.
    public func choisirInterets(_ choix: [String]) {
        let retenus = choix.isEmpty ? PremiersPas.interets : PremiersPas.interets.filter { choix.contains($0) }
        // Nouveau compte : la visite guidée se fera au fil des écrans (et les astuces, sur le site).
        depot?.modifierProfil { Astuces.activerSiNouveau(profil: &$0) }
        depot?.enregistrerPremiersPas(interets: retenus, masque: false)
        noterVisites(Visite.aFaire(retenus), vue: false)
        version += 1
        if !retenus.contains("nutrition") { seanceDemandee = retenus.contains("muscu") ? "muscu" : "cardio-onglet" }
    }
    /// Le bilan initial vient d'écrire le profil : les écrans se relisent.
    public func profilModifieParLeBilan() { version += 1 }
    /// La séance a changé hors de son écran (un bouton de l'écran verrouillé) : les écrans se relisent.
    public func signalerChangementSeance() { version += 1 }

    /// Le serveur reconnaît ce compte comme administrateur (`est_admin`) : « Mon profil » ouvre l'Administration.
    public internal(set) var estAdmin = false
    /// Le message de l'administrateur à afficher en haut de Repas du jour (`annonceActuelle`).
    public internal(set) var annonce: Annonce?
    @ObservationIgnored var annonceChargeeLe: Double = 0
    @ObservationIgnored var appareilNoteLe: Double = 0
    /// L'heure de la dernière synchronisation réussie (secondes).
    @ObservationIgnored public internal(set) var derniereSynchroReussie: Double?

    /// Mes liens avec les autres comptes (gymbros, demandes), la photo de chacun et le jour de sa dernière séance partagée (par nom en
    /// minuscules) : la rangée de Séance (`rondsGymbros`).
    public internal(set) var gymbroLiens: [LienGymbro] = []
    public internal(set) var gymbroPhotos: [String: String] = [:]
    public internal(set) var gymbroDernieres: [String: String] = [:]
    @ObservationIgnored var gymbrosLusLe = -1e12
    @ObservationIgnored var gymbrosLus: Set<String> = []
    @ObservationIgnored var saisonPubliee = ""

    /// Ma photo et ma bio, visibles par mes gymbros (`monProfil`) ; `nil` tant qu'elles ne sont pas lues.
    public internal(set) var profilSocial: ProfilSocial?
    /// Le serveur n'a pas encore ce qu'il faut pour le profil (le SQL n'est pas exécuté).
    public internal(set) var profilSocialIndisponible = false

    /// Les séances en cours de mes gymbros, mes invitations à s'entraîner à deux, et ce qu'il faut dire à la personne (encouragement, partenaire, erreur).
    public internal(set) var directAmis: [DirectAmi] = []
    public internal(set) var duos: [DuoGymbro] = []
    public internal(set) var directActif = false
    public internal(set) var encouragesLe: [String: Double] = [:]
    public var annonceDirect: AnnonceDirect?
    /// Une fenêtre qui suit le direct est ouverte (séance à deux, Gymbro) : le serveur est interrogé plus souvent.
    public var directRapide = false
    @ObservationIgnored var directEnvoye = ""
    @ObservationIgnored var directPublie = false
    @ObservationIgnored var directBattement = 0.0
    @ObservationIgnored var directDernier = 0.0
    @ObservationIgnored var directIndispoJusqua = 0.0
    @ObservationIgnored var directChargement = false
    @ObservationIgnored var directTour = 0
    @ObservationIgnored var tacheEnvoiDirect: Task<Void, Never>?
    @ObservationIgnored var recordsDuoVus: Set<String>?
    @ObservationIgnored var duoIgnores: Set<String> = []
    @ObservationIgnored var encouragementsVus: [String] = []

    /// La balance Withings : reliée (au serveur), ouverte à ce compte, et à quand remonte la dernière lecture.
    public internal(set) var withingsConnecte = false
    public internal(set) var withingsAutorise = false
    public internal(set) var withingsConnu = false
    /// Les pesées lues trop loin du poids habituel, par source : la question est posée (`questionPesees`).
    public internal(set) var peseesDouteuses: [String: [Pesees.Douteuse]] = [:]
    @ObservationIgnored var derniereLectureWithings = -1e12

    /// Mes défis entre gymbros (lus du serveur), le dernier dépassement à signaler et le dernier défi gagné à fêter.
    public internal(set) var defis: [DefiGymbro] = []
    public var defiDepasse: DefiDepasse?
    public var defiGagne: DefiGagne?
    /// Le serveur n'a pas encore le SQL des défis.
    public internal(set) var defisIndisponibles = false
    @ObservationIgnored var defisChargesA: Double = 0
    @ObservationIgnored var tacheScoresDefis: Task<Void, Never>?

    /// Le questionnaire de la première connexion (le bilan initial) est à faire : le profil du compte n'a pas son marqueur `onboarding`
    /// (synchronisé : un compte qui se reconnecte depuis un autre téléphone ne le repasse pas).
    public var bilanInitialAFaire: Bool {
        // Les données ne préviennent pas l'écran d'elles-mêmes : sans cette lecture, « Commencer » laissait le questionnaire affiché.
        _ = version
        guard etat == .connectee, profilRelu, let profil = depot?.coffre.profil else { return false }
        return !MathJS.vrai(profil["onboarding"])
    }
    /// Le profil est celui d'une femme : le mannequin de la musculation est alors le mannequin féminin.
    public var sexeFeminin: Bool { depot?.coffre.profil["gender"] == .texte("f") }
    @ObservationIgnored private var autorisationRappels: Bool?
    @ObservationIgnored private var signatureRappels = ""
    @ObservationIgnored private var signatureRepos = ""
    /// « ? » et `true` au lancement : une « Séance en pause » programmée avant que l'app ne se ferme attend peut-être encore.
    @ObservationIgnored private var signaturePause = "?"
    @ObservationIgnored private var idsRepos: [Int] = []
    @ObservationIgnored private var pauseProgrammee = true
    @ObservationIgnored private var minuteurRappels: Task<Void, Never>?
    @ObservationIgnored private var chaineRappels: Task<Void, Never> = Task {}

    @ObservationIgnored let transport: any Transport
    @ObservationIgnored let horloge: @Sendable () -> Double
    @ObservationIgnored var dossierDuCompte: URL?
    @ObservationIgnored private var stockage: Stockage?
    @ObservationIgnored private var envoiPrevu: Task<Void, Never>?
    @ObservationIgnored var utilisateur = ""

    public init(reglages: Reglages, transport: any Transport = TransportURLSession(), garde: (any GardeSession)? = nil,
                maintenant: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 }) {
        self.reglages = reglages
        self.transport = transport
        horloge = maintenant
        santeConnectee = FileManager.default.fileExists(atPath: reglages.dossier.appendingPathComponent("sante-apple").path)
        reglagesRappels = ReglagesRappels(json: (try? Data(contentsOf: reglages.dossier.appendingPathComponent("rappels.json"))).flatMap { try? JSONValeur(donnees: $0) })
        compte = Compte(base: reglages.serveur, cle: reglages.clePublique, transport: transport, garde: garde, maintenant: maintenant)
    }

    // MARK: Le compte

    /// À l'ouverture de l'app : retrouve le compte gardé sur l'appareil, sans attendre le réseau.
    public func demarrer() async {
        guard etat == .demarrage else { return }
        if let s = await compte.session {
            ouvrir(s)
            await relireAutorisationRappels()
            await synchroniser(.connexion)
            await chargerPseudo()
            await chargerRecettes()
            await lireSante()
            majRappels()
        } else {
            etat = .deconnectee
        }
    }

    /// Connexion par adresse et mot de passe. Rend `nil` si tout va bien, sinon la phrase à afficher.
    public func connecter(email: String, motDePasse: String) async -> String? {
        let adresse = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if adresse.isEmpty || motDePasse.isEmpty { return "Renseigne ton adresse email et ton mot de passe." }
        do {
            let s = try await compte.connecter(email: adresse, motDePasse: motDePasse)
            avis = nil
            ouvrir(s)
            await synchroniser(.connexion)
            await chargerPseudo()
            await chargerRecettes()
            return nil
        } catch {
            return Messages.compte(error)
        }
    }

    /// Les conditions ont été acceptées ailleurs (sur le site) : on redemande le compte au serveur.
    public func reverifierAccord() async -> String? {
        do {
            let s = try await compte.renouveler()
            ouvrir(s)
            if etat == .connectee {
                await synchroniser(.connexion)
                await chargerPseudo()
                await chargerRecettes()
            }
            return etat == .connectee ? nil : "Les conditions ne sont pas encore acceptées pour ce compte."
        } catch {
            await constaterSession()
            return Messages.compte(error)
        }
    }

    /// Se déconnecter : ce qui est noté reste gardé sur l'appareil pour ce compte (rien n'est perdu si tout n'était
    /// pas parti), et n'est plus montré tant qu'on ne s'y reconnecte pas.
    public func deconnecter() async {
        fermer()
        etat = .deconnectee
        await compte.deconnecter()
    }

    /// L'accord donné pour ce compte (`accordValide`) : les conditions (version 1 au moins) et les données de santé.
    static func accordValide(_ utilisateur: JSONValeur) -> Bool {
        let c = utilisateur["user_metadata"]?["consentement"]
        return MathJS.nombre(c?["conditions"]) >= 1 && MathJS.vrai(c?["sante"])
    }

    private func ouvrir(_ session: Session) {
        email = session.email
        guard Application.accordValide(session.utilisateur) else {
            fermer()
            etat = .accordRequis
            return
        }
        if depot != nil && utilisateur == session.id {
            etat = .connectee
            return
        }
        fermer()
        utilisateur = session.id
        let dossier = reglages.dossier.appendingPathComponent("comptes").appendingPathComponent(Application.nomDeDossier(session.id))
        let coffre: Coffre
        do {
            let s = try Stockage(dossier: dossier)
            stockage = s
            coffre = s.coffre
        } catch {
            // Le dossier ne s'ouvre pas : l'app marche quand même, sur ce que le serveur rendra.
            erreurStockage = "\(error)"
            coffre = Coffre()
        }
        let d = Depot(coffre: coffre)
        d.aujourdHui = { [weak self] in self?.aujourdHui() ?? Jours.jour() }
        d.garder = { [weak self] coffre in
            guard let self else { return }
            self.stockage?.garder(coffre)
            self.erreurStockage = self.stockage?.erreur
            self.version += 1
            self.majRappels()
        }
        d.auChangementLocal = { [weak self] in self?.prevoirEnvoi() }
        depot = d
        let e = Entrainement(depot: d)
        entrainement = e
        e.apresChangement = { [weak self] in self?.majDirectSession() }
        e.apresFin = { [weak self, weak e] terminee, seance, repos in
            guard let self, let e else { return }
            self.finDirect(seance: seance, repos: repos, terminee: terminee, reposCible: e.reposCible)
        }
        // Les exercices fusionnés dans la bibliothèque depuis la dernière ouverture : les programmes et les séances
        // gardés ici passent sur l'exercice gardé.
        d.appliquerRedirections(e.carnet.biblio)
        dossierDuCompte = dossier
        nomsParCode = Application.lireNoms(dossier)
        recettesPerso = Application.lireRecettes(dossier)
        recherche = RechercheEnLigne(application: self, transport: transport)
        clientIA = creerClientIA()
        version += 1
        etat = .connectee
        Task { [weak self] in
            await self?.clientIA?.verifierEtat()
            self?.iaPrete = self?.clientIA?.etat?.pret == true
            await self?.majMoteurIA()
            await self?.verifierSuiviIA()
        }
    }

    // MARK: Créer un compte, mot de passe

    /// Ce qui suit une demande de création de compte.
    public enum SuiteCreation: Equatable, Sendable {
        /// Rien n'a été créé : la phrase dit pourquoi, le formulaire reste.
        case refus(String)
        /// Le compte est actif tout de suite : l'app est ouverte dessus.
        case connecte
        /// Le compte attend la confirmation de l'adresse : retour à « Se connecter », adresse et mot de passe gardés.
        case aConfirmer(String)
        /// Cette adresse a déjà un compte : retour à « Se connecter », mot de passe vidé.
        case existeDeja(String)
    }

    /// Crée un compte (`creerCompte` de l'appli web, mêmes vérifications dans le même ordre, mêmes phrases). Le nom
    /// d'utilisateur choisi est gardé sur l'appareil et enregistré à la première connexion.
    public func creerCompte(email: String, motDePasse: String, pseudo brut: String, conditions: Bool, sante: Bool) async -> SuiteCreation {
        let adresse = email.trimmingCharacters(in: .whitespacesAndNewlines)
        // Le remplissage automatique de Safari mettait parfois l'email dans le nom.
        let pseudoSaisi = Pseudo.normaliser(brut.contains("@") ? "" : brut)
        if adresse.isEmpty || motDePasse.isEmpty { return .refus("Renseigne une adresse email et un mot de passe.") }
        if motDePasse.utf16.count < 6 { return .refus(Application.motDePasseCourt) }
        let erreur = Pseudo.erreurFormat(pseudoSaisi)
        if !erreur.isEmpty { return .refus(erreur) }
        if !(conditions && sante) { return .refus("Coche les deux cases pour créer ton compte.") }
        if await compte.pseudoDisponible(pseudoSaisi) == false { return .refus("Ce nom d'utilisateur est déjà pris : choisis-en un autre.") }
        let accord: JSONValeur = ["conditions": 1, "sante": true, "le": .texte(Application.instantISO(horloge()))]
        do {
            switch try await compte.creerCompte(email: adresse, motDePasse: motDePasse, consentement: accord, retour: reglages.retourApp ?? reglages.retourEmail) {
            case .existeDeja:
                return .existeDeja("Un compte existe déjà avec cette adresse : connecte-toi, ou touche « Mot de passe oublié ? ».")
            case .connecte(let s):
                gardePseudoEnAttente(pseudoSaisi, pour: adresse)
                avis = nil
                ouvrir(s)
                await synchroniser(.connexion)
                await chargerPseudo()
                await chargerRecettes()
                return .connecte
            case .aConfirmer:
                gardePseudoEnAttente(pseudoSaisi, pour: adresse)
                return .aConfirmer(reglages.retourApp == nil
                    ? "Compte créé : ouvre le lien reçu par email pour confirmer ton adresse, puis reviens ici toucher « Se connecter »."
                    : "Compte créé : ouvre sur cet iPhone le lien reçu par email, il te ramène ici. Sinon, reviens toucher « Se connecter ».")
            }
        } catch {
            return .refus(Messages.compte(error))
        }
    }

    public static let motDePasseCourt = "Mot de passe trop court (6 caractères minimum)."
    public static let motDePasseMisAJour = "Mot de passe mis à jour : ton compte utilise maintenant ce nouveau mot de passe."

    /// « Mot de passe oublié ? » : demande l'email qui permet d'en choisir un nouveau, après avoir fait confirmer
    /// l'adresse (`confirmer`). Rend la phrase à afficher, ou `nil` si la personne a renoncé.
    public func motDePasseOublie(email: String, confirmer: @MainActor (String) async -> Bool) async -> String? {
        let adresse = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if adresse.isEmpty { return "Tape d'abord ton adresse email, puis touche « Mot de passe oublié ? »." }
        guard await confirmer(adresse) else { return nil }
        do {
            try await compte.motDePasseOublie(email: adresse, retour: reglages.retourApp ?? reglages.retourEmail)
            return "Email envoyé à \(adresse) : suis le lien pour choisir un nouveau mot de passe."
        } catch {
            return Messages.compte(error)
        }
    }

    /// Le lien d'un email du compte a rouvert l'app : la session qu'il porte s'ouvre ; pour un mot de passe oublié, le nouveau est
    /// demandé aussitôt (`nouveauMotDePasseDemande`). Un lien périmé, ou celui d'un autre compte que le compte ouvert : `messageLien`.
    public func ouvrirLien(_ url: URL) async {
        guard let lien = LienCompte(url: url) else { return }
        switch lien {
        case .refuse:
            messageLien = "Ce lien a expiré ou a déjà servi. Connecte-toi, ou touche « Mot de passe oublié ? » pour en recevoir un autre."
        case .session(let renouvellement, let motDePasse):
            do {
                let s = try await ouvrirEnInsistant(renouvellement)
                avis = nil
                ouvrir(s)
                if etat == .connectee, motDePasse { nouveauMotDePasseDemande = true }
                guard etat == .connectee else { return }
                await synchroniser(.connexion)
                await chargerPseudo()
                await chargerRecettes()
            } catch Compte.AutreCompte.ouvert(let email) {
                messageLien = "Ce lien est celui d'un autre compte. Ici, tu es connecté avec \(email) : déconnecte-toi d'abord, puis demande un nouvel email."
            } catch {
                avis = nil
                if case ErreurServeur.reseau = error, !motDePasse, etat == .deconnectee {
                    messageLien = "Ton adresse est confirmée, mais le réseau n'a pas répondu. Touche « Se connecter »."
                } else { messageLien = Messages.compte(error) }
            }
        }
    }

    /// Attendre, en secondes (les tests n'attendent pas).
    @ObservationIgnored var patienter: @MainActor (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }

    /// L'app vient d'être réveillée par le lien : ses anciennes connexions sont mortes, et la première demande échoue souvent tout de suite.
    /// Elle est refaite quelques fois avant d'en parler (le serveur accepte le même jeton dans les secondes qui suivent).
    private func ouvrirEnInsistant(_ renouvellement: String) async throws -> Session {
        for delai in [0.4, 1, 2, 3] {
            do { return try await compte.ouvrirLien(renouvellement) } catch ErreurServeur.reseau {
                if etat == .deconnectee { avis = "Je te connecte…" }
                await patienter(delai)
            }
        }
        return try await compte.ouvrirLien(renouvellement)
    }

    /// Choisir un nouveau mot de passe depuis le compte connecté. Rend `nil` si c'est fait, sinon la phrase à afficher.
    public func changerMotDePasse(_ motDePasse: String) async -> String? {
        if motDePasse.utf16.count < 6 { return Application.motDePasseCourt }
        do {
            try await compte.changerMotDePasse(motDePasse)
            return nil
        } catch {
            await constaterSession()
            return Messages.compte(error)
        }
    }

    /// Ce que la personne lit avant de supprimer son compte (celui du site).
    public static let avertissementSuppression = "Supprimer ton compte efface pour de bon tes repas, pesées, séances, programmes, recettes, photos et ton nom d'utilisateur, sur tous tes appareils. Impossible de revenir en arrière.\n\nUn abonnement payé via Apple se résilie à part : Réglages de l'iPhone › ton nom › Abonnements."

    /// Supprime le compte et toutes ses données, sur le serveur puis sur cet appareil (`supprimerMonCompte`). À n'appeler
    /// qu'après la confirmation de la personne. Rend `nil` si c'est fait (l'app revient à la connexion), sinon la phrase
    /// qui dit pourquoi rien n'a été supprimé.
    public func supprimerMonCompte() async -> String? {
        guard etat == .connectee else { return "Connecte-toi d'abord." }
        let moi = utilisateur
        do {
            let serveur = try await compte.serveur()
            // Les photos de progression d'abord (le stockage ne se vide pas en SQL) : un échec ici ne bloque pas.
            if let chemins = try? await serveur.listerPhotos(), !chemins.isEmpty { try? await serveur.supprimerPhotos(chemins) }
            try await serveur.supprimerLeCompte()
        } catch {
            guard utilisateur == moi else { return "Suppression impossible." }
            if case .refus(_, _, let message)? = error as? ErreurServeur {
                if message.range(of: "abonnement_actif") != nil {
                    return "Résilie d'abord ton abonnement Askēsis Pro (Profil › Askēsis Pro › Gérer mon abonnement, sur le site), puis recommence."
                }
                if Messages.sqlManquant(error) {
                    return "La suppression du compte n'est pas encore activée sur le serveur : l'administrateur doit exécuter le SQL « App iOS et App Store »."
                }
                return "Suppression impossible : " + message
            }
            return "Suppression impossible : " + Messages.compte(error)
        }
        // Le compte n'existe plus : la session est fermée, et rien de cette personne ne reste sur l'appareil.
        let dossier = dossierDuCompte
        fermer()
        etat = .deconnectee
        if let dossier { try? FileManager.default.removeItem(at: dossier) }
        await compte.deconnecter()
        avis = "Ton compte et toutes tes données ont été supprimés."
        return nil
    }

    /// Un instant dans la forme de `toISOString` : « 2026-12-09T20:57:16.718Z ».
    static func instantISO(_ secondes: Double) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date(timeIntervalSince1970: secondes))
    }

    // MARK: Le nom d'utilisateur

    /// Lit le nom d'utilisateur du compte (`chargerMonPseudo`). Sans nom sur le serveur : celui choisi à la création du
    /// compte, gardé sur l'appareil, est enregistré ; s'il manque ou est refusé, l'écran le demande.
    func chargerPseudo() async {
        guard etat == .connectee else { return }
        let moi = utilisateur
        do {
            let ligne = try await compte.serveur().lirePseudo()
            guard etat == .connectee, utilisateur == moi else { return }
            pseudoIndisponible = false
            if let l = ligne {
                pseudo = l.pseudo
                partageSeances = l.partageSeances
                pseudoAChoisir = false
                return
            }
            pseudo = nil
            if let attente = lirePseudoEnAttente(), attente.email == email.lowercased(), await enregistrerPseudo(attente.pseudo).isEmpty { return }
            guard etat == .connectee, utilisateur == moi, !pseudoIndisponible else { return }
            pseudoAChoisir = true
        } catch {
            guard utilisateur == moi else { return }
            // Hors ligne ou serveur en peine : on ne sait pas, on ne demande rien.
            if Messages.sqlManquant(error) { pseudoIndisponible = true }
        }
    }

    /// Enregistre le nom d'utilisateur. Rend « » si c'est fait, sinon la phrase qui dit pourquoi (`enregistrerPseudo`).
    public func enregistrerPseudo(_ brut: String) async -> String {
        let p = Pseudo.normaliser(brut)
        let erreur = Pseudo.erreurFormat(p)
        if !erreur.isEmpty { return erreur }
        guard etat == .connectee else { return "Connecte-toi d'abord." }
        let moi = utilisateur
        do {
            try await compte.serveur().ecrirePseudo(p, partageSeances: partageSeances)
            guard utilisateur == moi else { return "" }
            pseudo = p
            pseudoAChoisir = false
            effacerPseudoEnAttente()
            version += 1
            return ""
        } catch {
            if case .refus(_, let code, let message)? = error as? ErreurServeur {
                if message.range(of: "pseudo_interdit") != nil { return Pseudo.erreurInterdit }
                if code == "23505" || message.range(of: "duplicate|unique", options: [.regularExpression, .caseInsensitive]) != nil {
                    return "Ce nom d'utilisateur est déjà pris (ou un nom presque identique, à un point ou tiret bas près)."
                }
            }
            if Messages.sqlManquant(error) {
                pseudoIndisponible = true
                return Messages.sqlAbsent
            }
            if case .reseau? = error as? ErreurServeur { return Messages.compte(error) }
            if case .refus(_, _, let message)? = error as? ErreurServeur { return "Erreur : " + message }
            return "Erreur : \(error)"
        }
    }

    /// La personne ferme la demande de nom d'utilisateur sans en choisir : elle ne revient qu'à la prochaine connexion.
    public func remettreLeChoixDuPseudo() { pseudoAChoisir = false }

    private struct PseudoEnAttente { var email: String; var pseudo: String }

    private var fichierPseudoEnAttente: URL { reglages.dossier.appendingPathComponent("pseudo-en-attente.json") }

    /// Le nom choisi à la création du compte, avec l'adresse du compte (pour ne pas le donner à un autre compte
    /// connecté plus tard sur cet appareil).
    private func gardePseudoEnAttente(_ pseudo: String, pour email: String) {
        try? FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true)
        let j: JSONValeur = ["email": .texte(email.lowercased()), "pseudo": .texte(pseudo)]
        try? Data(j.json.utf8).write(to: fichierPseudoEnAttente, options: .atomic)
    }

    private func lirePseudoEnAttente() -> PseudoEnAttente? {
        guard let d = try? Data(contentsOf: fichierPseudoEnAttente), let j = try? JSONValeur(donnees: d),
              let e = j["email"]?.texte, let p = j["pseudo"]?.texte, !p.isEmpty else { return nil }
        return PseudoEnAttente(email: e, pseudo: p)
    }

    private func effacerPseudoEnAttente() {
        try? FileManager.default.removeItem(at: fichierPseudoEnAttente)
    }

    // MARK: Les notifications

    private func fichier(_ nom: String) -> URL { reglages.dossier.appendingPathComponent(nom) }

    private func lireTexte(_ nom: String) -> String? { (try? String(contentsOf: fichier(nom), encoding: .utf8)).flatMap { $0.isEmpty ? nil : $0 } }

    private func ecrireTexte(_ texte: String?, _ nom: String) {
        try? FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true)
        if let texte { try? Data(texte.utf8).write(to: fichier(nom), options: .atomic) } else { try? FileManager.default.removeItem(at: fichier(nom)) }
    }

    /// L'autorisation des notifications (`permissionNotifications`) ; `demander` pose la question si elle n'a pas été posée.
    private func permissionRappels(demander: Bool) async -> Bool {
        guard let centre = centreRappels else { return false }
        var a = await centre.autorisation()
        if demander && a == .inconnue {
            _ = await centre.demander()
            a = await centre.autorisation()
        }
        autorisationRappels = a == .accordee
        return a == .accordee
    }

    /// Allume ou éteint un rappel, ou change son heure (`changerRappel`). Allumer le premier demande l'autorisation ; si
    /// les notifications sont coupées, il reste éteint et on dit où les rallumer. Rend `nil` si tout va bien.
    public func changerRappel(_ sorte: ReglagesRappels.Sorte, on: Bool, heure: String? = nil) async -> String? {
        var r = reglagesRappels
        if let heure, heure.count == 5 { r[sorte].heure = heure }
        if on && !r[sorte].on, !(await permissionRappels(demander: true)) {
            return "Les notifications sont coupées pour Askēsis. Active-les dans Réglages › Askēsis › Notifications, puis réessaie."
        }
        r[sorte].on = on
        reglagesRappels = r
        ecrireTexte(r.json.json, "rappels.json")
        signatureRappels = ""
        majRappels()
        return nil
    }

    /// Les rappels sont refaits (800 ms après le dernier changement : un repas ajouté reprogramme tout, un rappel devenu
    /// inutile disparaît).
    public func majRappels() {
        guard centreRappels != nil else { return }
        minuteurRappels?.cancel()
        minuteurRappels = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            if Task.isCancelled { return }
            self?.enchainerRappels { await $0.majRappelsMaintenant() }
        }
    }

    /// Les notifications s'allument et se coupent dans les Réglages de l'iPhone sans que l'app se ferme : l'autorisation est
    /// relue à chaque retour (sans jamais poser la question). Si elle a changé, tout se reprogramme : le repos qui court, la
    /// séance en pause, les rappels du jour.
    func relireAutorisationRappels() async {
        guard let centre = centreRappels else { return }
        let a = await centre.autorisation()
        let accordee: Bool? = a == .inconnue ? nil : a == .accordee
        guard accordee != autorisationRappels else { return }
        autorisationRappels = accordee
        signatureRappels = ""; signatureRepos = ""; signaturePause = "?"
        suivreLaSeance()
        majRappels()
    }

    /// Les appels au centre de notifications passent l'un après l'autre (annuler, puis reprogrammer).
    private func enchainerRappels(_ travail: @escaping @MainActor (Application) async -> Void) {
        let avant = chaineRappels
        chaineRappels = Task { [weak self] in
            await avant.value
            guard let self else { return }
            await travail(self)
        }
    }

    private func majRappelsMaintenant() async {
        guard let centre = centreRappels, etat == .connectee, let depot else { return }
        let r = reglagesRappels
        if r.unAllume { notificationsCoupees = !(await permissionRappels(demander: false)) } else { notificationsCoupees = false }
        var prevus: [Rappels.Prevu] = []
        var ancre = lireTexte("rappel-pesee")
        if r.unAllume {
            let calculs = Calculs(coffre: depot.coffre, aujourdHui: aujourdHui())
            let plan = calculs.rappelsPrevus(maintenant: horloge() * 1000, reglages: r, ancrePesee: ancre, enSeance: entrainement?.seance != nil)
            prevus = plan.rappels
            ancre = plan.ancrePesee
            if let ancre { ecrireTexte(ancre, "rappel-pesee") }
        }
        let signature = aujourdHui() + "#" + prevus.map { "\($0.id)@\($0.quand):\($0.texte)" }.joined(separator: "|")
        if signature == signatureRappels { return }
        signatureRappels = signature
        // Tous les numéros des rappels du jour, d'un coup : ceux d'hier ou d'un réglage coupé partent aussi. Seulement s'il y
        // en a eu : sans rappel activé, l'app ne touche pas aux notifications.
        if lireTexte("rappels-programmes") != nil {
            await centre.annuler(ReglagesRappels.Sorte.allCases.flatMap { s in (0..<ReglagesRappels.jours).map { s.base + $0 } })
            ecrireTexte(nil, "rappels-programmes")
        }
        if prevus.isEmpty || autorisationRappels != true { return }
        await centre.programmer(prevus)
        ecrireTexte("1", "rappels-programmes")
    }

    /// La séance en cours : une fin de repos programmée par repos qui court, et un rappel si elle reste en plan
    /// (`majRappelsRepos`, `majRappelSeancePause`). Appelée à chaque geste et chaque seconde d'écran de séance : seul un
    /// changement fait travailler le centre de notifications.
    public func suivreLaSeance() {
        surSeance?(entrainement?.etatActivite())
        guard centreRappels != nil, let e = entrainement else { return }
        let t = horloge() * 1000
        let repos = e.rappelsDeRepos(maintenant: t), pause = e.rappelDePause(maintenant: t)
        let sigRepos = repos.map { "\($0.id):\($0.quand)" }.joined(separator: ",")
        let sigPause = pause.map { "\($0.texte)@\($0.quand)" } ?? ""
        if sigRepos == signatureRepos && (sigPause == signaturePause || autorisationRappels != true) { return }
        enchainerRappels { await $0.appliquerRappelsDeSeance(repos: repos, pause: pause) }
    }

    private func appliquerRappelsDeSeance(repos: [Rappels.Prevu], pause: Rappels.Prevu?) async {
        guard let centre = centreRappels else { return }
        let sigRepos = repos.map { "\($0.id):\($0.quand)" }.joined(separator: ",")
        if sigRepos != signatureRepos {
            signatureRepos = sigRepos
            // Un repos qui finit à l'instant garde sa notification : c'est elle qui sonne (l'app est fermée, ou ailleurs). Les
            // autres partent : repos arrêté, ajusté, séance finie.
            let finissent = entrainement?.reposQuiFinissent(maintenant: horloge() * 1000) ?? []
            let gardes = idsRepos.filter(finissent.contains)
            let partent = idsRepos.filter { !finissent.contains($0) }
            idsRepos = gardes
            if !partent.isEmpty { await centre.annuler(partent) }
            if !repos.isEmpty {
                var repos = repos
                // L'autorisation n'est demandée qu'au premier repos (le temps de répondre à l'iPhone, il a avancé).
                if autorisationRappels == nil {
                    _ = await permissionRappels(demander: true)
                    repos = entrainement?.rappelsDeRepos(maintenant: horloge() * 1000) ?? []
                }
                if autorisationRappels == true, !repos.isEmpty {
                    idsRepos = gardes.filter { id in !repos.contains { $0.id == id } } + repos.map(\.id)
                    await centre.programmer(repos)
                }
            }
        }
        // La séance laissée en plan : seulement si l'autorisation est déjà connue, jamais demandée ici.
        let sigPause = autorisationRappels == true ? (pause.map { "\($0.texte)@\($0.quand)" } ?? "") : ""
        if sigPause != signaturePause {
            signaturePause = sigPause
            if pauseProgrammee {
                await centre.annuler([Rappels.idPause])
                pauseProgrammee = false
            }
            if !sigPause.isEmpty, let pause {
                await centre.programmer([pause])
                pauseProgrammee = true
            }
        }
    }

    /// Les notifications d'un compte qui se ferme ne sonnent plus.
    private func oublierLesRappels() {
        guard let centre = centreRappels else { return }
        let ids = idsRepos + (pauseProgrammee ? [Rappels.idPause] : []) + (lireTexte("rappels-programmes") != nil ? ReglagesRappels.Sorte.allCases.flatMap { s in (0..<ReglagesRappels.jours).map { s.base + $0 } } : [])
        signatureRappels = ""; signatureRepos = ""; signaturePause = ""; idsRepos = []; pauseProgrammee = false
        ecrireTexte(nil, "rappels-programmes")
        if !ids.isEmpty { enchainerRappels { _ in await centre.annuler(ids) } }
    }

    // MARK: Apple Santé

    private var fichierSante: URL { reglages.dossier.appendingPathComponent("sante-apple") }

    /// Relie ce téléphone à Apple Santé (`activerSante`) : demande l'accès, puis lit tout de suite. Rend ce qu'il faut dire.
    public func activerSante() async -> String {
        guard let s = sourceSante, await s.disponible() else { return "Apple Santé n'est pas disponible sur cet appareil." }
        await s.demanderAcces()
        try? FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true)
        try? Data("1".utf8).write(to: fichierSante, options: .atomic)
        santeConnectee = true
        let n = await lireSante(forcer: true)
        return n > 0 ? "Apple Santé est connecté : \(n) journée\(n > 1 ? "s" : "") complétée\(n > 1 ? "s" : "")."
                     : "Apple Santé est connecté. Si rien n'arrive, vérifie l'accès dans Santé › Partage › Apps › Askēsis."
    }

    public func desactiverSante() {
        try? FileManager.default.removeItem(at: fichierSante)
        santeConnectee = false
        seancesSanteAAutoriser = false
    }

    /// Lit les pas des 7 derniers jours, les pesées et la masse grasse des 90 derniers, et les fusionne dans les journées
    /// (`lireSante`). Pas plus d'une fois par minute, sauf demande expresse. Rend le nombre de journées complétées.
    @discardableResult
    public func lireSante(forcer: Bool = false) async -> Int {
        guard santeConnectee, let s = sourceSante, let depot, etat == .connectee else { return 0 }
        if !forcer && horloge() - derniereLectureSante < Sante.delaiEntreLectures { return 0 }
        derniereLectureSante = horloge()
        let auj = aujourdHui()
        let pas = await s.pas(depuis: Jours.decaler(auj, 1 - Sante.joursDePas))
        let depuis = Jours.decaler(auj, -Sante.joursDePesees)
        let poids = await s.pesees(depuis: depuis, limite: Sante.limite)
        let gras = await s.masseGrasse(depuis: depuis, limite: Sante.limite)
        // Le compte a changé pendant la lecture : ce que Santé a répondu n'est plus pour lui.
        guard self.depot === depot else { return 0 }
        guard Regles.natives else { return depot.importerSante(pas: pas, poids: poids, gras: gras) }
        let r = depot.rangerSante(pas: pas, poids: poids, gras: gras)
        noterDouteuses(r.douteuses, de: "sante")
        let seances = await s.seances(depuis: Jours.decaler(auj, 1 - Sante.joursDeSeances)), tout = await s.toutDemande()
        guard self.depot === depot else { return r.completes }
        if seancesSanteAAutoriser == tout { seancesSanteAAutoriser = !tout }
        return r.completes + depot.rangerSeances(seances, aujourdHui: auj).count
    }

    /// Demande à Santé ce qui n'a pas encore été autorisé (les séances de sport, pour un compte relié avant elles), puis relit.
    public func autoriserSeancesSante() async {
        guard santeConnectee, let s = sourceSante else { return }
        await s.demanderAcces()
        await lireSante(forcer: true)
    }

    // MARK: Les recettes

    private static func lireRecettes(_ dossier: URL) -> [JSONValeur] {
        guard let d = try? Data(contentsOf: dossier.appendingPathComponent("recettes-perso.json")), let liste = (try? JSONValeur(donnees: d))?.liste else { return [] }
        return liste.filter { $0.estObjetSimple }
    }

    private func garderRecettes() {
        guard let dossier = dossierDuCompte else { return }
        try? Data(JSONValeur.liste(recettesPerso).json.utf8).write(to: dossier.appendingPathComponent("recettes-perso.json"), options: .atomic)
    }

    /// Une recette par son identifiant : les siennes, celles partagées, puis celles d'Askēsis (`trouverRecette`).
    public func recette(_ id: String) -> JSONValeur? {
        recettesPerso.first { Recettes.id($0) == id } ?? recettesPartagees.first { Recettes.id($0) == id } ?? Recettes.askesis.first { Recettes.id($0) == id }
    }

    /// Relit les recettes du compte, puis celles qui sont partagées (`chargerRecettesPerso`). Sans réseau, celles gardées
    /// sur l'appareil restent.
    func chargerRecettes() async {
        guard etat == .connectee else { return }
        let moi = utilisateur
        if let siennes = try? await compte.serveur().lireRecettes(), etat == .connectee, utilisateur == moi {
            recettesPerso = siennes
            garderRecettes()
            version += 1
        }
        await chargerRecettesPartagees()
    }

    /// Relit les recettes que l'administration a rendues accessibles à tous (à chaque ouverture de la liste : une recette
    /// qui vient d'être partagée apparaît tout de suite).
    public func chargerRecettesPartagees() async {
        guard etat == .connectee else { return }
        let moi = utilisateur
        if let l = try? await compte.serveur().lireRecettesPartagees(), etat == .connectee, utilisateur == moi { recettesPartagees = l }
    }

    /// Enregistre une recette du compte (`enregistrerRecettePersoDistant`) : sur le serveur d'abord, puis sur l'appareil.
    /// Rend `nil` si c'est fait, sinon la phrase qui dit pourquoi.
    public func enregistrerRecette(_ recette: JSONValeur) async -> String? {
        guard etat == .connectee else { return "Connecte-toi pour enregistrer une recette." }
        let moi = utilisateur
        do {
            try await compte.serveur().ecrireRecette(recette, maj: MathJS.arrondi(horloge() * 1000))
        } catch {
            return "Enregistrement de la recette impossible : " + Application.phrase(error)
        }
        guard utilisateur == moi else { return nil }
        if let i = recettesPerso.firstIndex(where: { Recettes.id($0) == Recettes.id(recette) }) { recettesPerso[i] = recette } else { recettesPerso.append(recette) }
        garderRecettes()
        version += 1
        return nil
    }

    /// Supprime une recette du compte (`supprimerRecettePersoDistant`) : sur le serveur d'abord, puis sur l'appareil.
    public func supprimerRecette(id: String) async -> String? {
        guard etat == .connectee else { return "Connecte-toi d'abord." }
        let moi = utilisateur
        do {
            try await compte.serveur().supprimerRecette(id: id)
        } catch {
            return "Suppression de la recette impossible : " + Application.phrase(error)
        }
        guard utilisateur == moi else { return nil }
        recettesPerso.removeAll { Recettes.id($0) == id }
        garderRecettes()
        version += 1
        return nil
    }

    /// Ce que dit le serveur d'une erreur, en une phrase.
    static func phrase(_ erreur: Error) -> String {
        switch erreur as? ErreurServeur {
        case .refus(_, _, let message)?: return message.isEmpty ? "le serveur a refusé" : message
        case .reseau?: return Messages.panneReseau
        default: return "\(erreur)"
        }
    }

    /// Mange `nb` portions d'une recette : l'aliment est noté dans le repas du jour affiché (`loguerPortionRecettePerso`).
    @discardableResult
    public func noterPortion(recette id: String, jour: String, repas: String, nb: Double? = nil) -> Bool {
        guard let depot, let r = recette(id) else { return false }
        depot.ajouterAliment(Recettes.portion(r, nb: nb), jour: jour, repas: repas)
        return true
    }

    // MARK: Les noms retenus par code-barres

    /// Retient le nom actuel d'un produit (`retenirNomParCode`) ; gardé sur l'appareil, dans le dossier du compte.
    public func retenirNom(code: String, nom: String) {
        if let i = nomsParCode.firstIndex(where: { $0.code == code }) {
            if nomsParCode[i].nom == nom { return }
            nomsParCode[i].nom = nom
        } else {
            nomsParCode.append((code, nom))
        }
        guard let dossier = dossierDuCompte else { return }
        let texte = JSONValeur.liste(nomsParCode.map { [.texte($0.code), .texte($0.nom)] }).json
        try? Data(texte.utf8).write(to: dossier.appendingPathComponent("noms-par-code.json"), options: .atomic)
    }

    private static func lireNoms(_ dossier: URL) -> [(code: String, nom: String)] {
        guard let donnees = try? Data(contentsOf: dossier.appendingPathComponent("noms-par-code.json")), let liste = (try? JSONValeur(donnees: donnees))?.liste else { return [] }
        return liste.compactMap { paire in
            guard let l = paire.liste, l.count == 2, let code = l[0].texte, let nom = l[1].texte else { return nil }
            return (code, nom)
        }
    }

    /// Un identifiant de compte comme nom de dossier (lettres, chiffres, tirets ; le reste est remplacé).
    static func nomDeDossier(_ id: String) -> String {
        let propre = String(id.unicodeScalars.map { u in
            (u.value >= 0x30 && u.value <= 0x39) || (u.value >= 0x41 && u.value <= 0x5A) || (u.value >= 0x61 && u.value <= 0x7A) || u == "-" ? Character(u) : "_"
        })
        return propre.isEmpty ? "_" : propre
    }

    private func fermer() {
        oublierLesRappels()
        envoiPrevu?.cancel()
        envoiPrevu = nil
        stockage?.vider()
        // Une synchronisation en vol ne s'applique plus (le dépôt change de compte).
        depot?.garder = nil
        depot?.auChangementLocal = nil
        depot?.changerDeCompte()
        depot = nil
        entrainement = nil
        recherche = nil
        oublierIA()
        alimentsVerifies = []
        nomsParCode = []
        recettesPerso = []
        recettesPartagees = []
        peseesDouteuses = [:]
        dossierDuCompte = nil
        stockage = nil
        utilisateur = ""
        estAdmin = false
        annonce = nil
        annonceChargeeLe = 0
        appareilNoteLe = 0
        oublierLesGymbros()
        pseudo = nil
        pseudoAChoisir = false
        pseudoIndisponible = false
        partageSeances = true
        synchro = .aJour
        profilRelu = false
        version += 1
    }

    /// Le serveur a-t-il fermé la session (mot de passe changé ailleurs, compte supprimé) ? On revient à l'écran de
    /// connexion en le disant ; les données restent sur l'appareil pour ce compte.
    private func constaterSession() async {
        guard etat != .deconnectee, await compte.session == nil else { return }
        fermer()
        etat = .deconnectee
        avis = "Ta session a expiré : reconnecte-toi. Ce que tu avais noté est gardé sur cet appareil."
    }

    // MARK: La synchronisation

    /// Prévoit un envoi dans un instant (les gestes se suivent souvent : un seul envoi pour tous).
    public func prevoirEnvoi() {
        envoiPrevu?.cancel()
        let delai = reglages.delaiEnvoi
        envoiPrevu = Task { [weak self] in
            try? await Task.sleep(for: delai)
            if Task.isCancelled { return }
            await self?.synchroniser(.auto)
        }
    }

    /// Synchronise maintenant. Sans réseau, ce qui est noté reste en attente ; rien n'est perdu.
    public func synchroniser(_ raison: RaisonSynchro = .auto) async {
        guard etat == .connectee, let depot else { return }
        if depot.syncEnCours {
            depot.redemanderSynchro()
            return
        }
        synchro = .enCours
        do {
            let serveur = try await compte.serveur()
            let bilan = try await depot.synchroniser(serveur: serveur, raison: raison)
            guard self.depot === depot else { return }
            // Une synchronisation complète a pu rapporter d'un autre appareil des exercices fusionnés depuis.
            if bilan?.complete == true, let e = entrainement { depot.appliquerRedirections(e.carnet.biblio) }
            depot.oterLesPeseesRetirees()
            synchro = .aJour
            profilRelu = true
            derniereSynchroReussie = horloge()
            if depot.syncRedemandee { prevoirEnvoi() }
        } catch {
            guard self.depot === depot else { return }
            if case .reseau? = error as? ErreurServeur {
                synchro = .enAttente
            } else if error as? ErreurSynchro == .interrompue {
                synchro = .aJour
            } else {
                synchro = .erreur(Messages.compte(error))
                await constaterSession()
            }
        }
    }

    /// L'app revient au premier plan : on resynchronise (un autre appareil a pu noter entre-temps).
    public func auPremierPlan() async {
        guard etat == .connectee else { return }
        suivreLeJour()
        depot?.rouvrir()
        await relireAutorisationRappels()
        await synchroniser(.auto)
        await lireSante()
        signatureRappels = ""   // le jour a pu changer pendant l'absence
        majRappels()
        await verifierSuiviIA()
        await actualiserIA()
    }

    /// Le jour a peut-être changé (minuit, ou l'app rouverte le lendemain) : les écrans se relisent, et ceux qui montraient
    /// « aujourd'hui » passent au nouveau jour. À appeler au retour dans l'app, à minuit, et de temps en temps.
    public func suivreLeJour() {
        let jour = aujourdHui()
        guard jour != jourVu else { return }
        let premier = jourVu == nil
        jourVu = jour
        if !premier { version += 1 }
    }

    /// L'app passe en arrière-plan : ce qui est en mémoire descend sur le disque, et ce qui attend part tout de suite.
    public func enArrierePlan() async {
        stockage?.vider()
        if envoiPrevu != nil {
            envoiPrevu?.cancel()
            envoiPrevu = nil
            await synchroniser(.auto)
        }
        stockage?.vider()
    }
}
