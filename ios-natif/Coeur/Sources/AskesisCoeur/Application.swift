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

    public init(serveur: URL, clePublique: String, dossier: URL) {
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
    /// L'adresse du compte connecté.
    public private(set) var email = ""
    /// Ce qu'il faut dire à la personne en revenant à l'écran de connexion (session fermée par le serveur…).
    public private(set) var avis: String?
    /// Monte d'un cran à chaque changement des données : les écrans se redessinent quand il bouge.
    public private(set) var version = 0
    /// L'enregistrement sur l'appareil a échoué (plus de place) : ce qui est noté n'y est pas encore.
    public private(set) var erreurStockage: String?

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
    /// La musculation du compte connecté (séance en cours, programmes, séances passées) ; `nil` sans compte.
    @ObservationIgnored public private(set) var entrainement: Entrainement?

    @ObservationIgnored private let transport: any Transport
    @ObservationIgnored private var dossierDuCompte: URL?
    @ObservationIgnored private var stockage: Stockage?
    @ObservationIgnored private var envoiPrevu: Task<Void, Never>?
    @ObservationIgnored private var utilisateur = ""

    public init(reglages: Reglages, transport: any Transport = TransportURLSession(), garde: (any GardeSession)? = nil,
                maintenant: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 }) {
        self.reglages = reglages
        self.transport = transport
        compte = Compte(base: reglages.serveur, cle: reglages.clePublique, transport: transport, garde: garde, maintenant: maintenant)
    }

    // MARK: Le compte

    /// À l'ouverture de l'app : retrouve le compte gardé sur l'appareil, sans attendre le réseau.
    public func demarrer() async {
        guard etat == .demarrage else { return }
        if let s = await compte.session {
            ouvrir(s)
            await synchroniser(.connexion)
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
            if etat == .connectee { await synchroniser(.connexion) }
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
        }
        d.auChangementLocal = { [weak self] in self?.prevoirEnvoi() }
        depot = d
        let e = Entrainement(depot: d)
        entrainement = e
        // Les exercices fusionnés dans la bibliothèque depuis la dernière ouverture : les programmes et les séances
        // gardés ici passent sur l'exercice gardé.
        d.appliquerRedirections(e.carnet.biblio)
        dossierDuCompte = dossier
        nomsParCode = Application.lireNoms(dossier)
        recherche = RechercheEnLigne(application: self, transport: transport)
        version += 1
        etat = .connectee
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
        nomsParCode = []
        dossierDuCompte = nil
        stockage = nil
        utilisateur = ""
        synchro = .aJour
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
            synchro = .aJour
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
        depot?.rouvrir()
        await synchroniser(.auto)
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
