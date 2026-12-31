import Foundation
import Observation

/// L'écran Gymbro : le fil des séances de mes amis, le classement, mes amis et leurs demandes (`renderFilGymbros`,
/// `renderClassementGymbros`, `renderGymbrosMes`).
@MainActor
@Observable
public final class ModeleGymbro {
    public enum Onglet: String, CaseIterable, Identifiable, Sendable {
        case activite, classement, amis
        public var id: String { rawValue }
        public var libelle: String { self == .activite ? "Activité" : self == .classement ? "Classement" : "Mes gymbros" }
    }

    public enum Mesure: String, CaseIterable, Identifiable, Sendable {
        case volume, seances, regularite, saison
        public var id: String { rawValue }
        public var libelle: String { self == .volume ? "Volume" : self == .seances ? "Séances" : self == .regularite ? "Régularité" : "Saison" }
    }

    public var onglet: Onglet = .activite
    public var mesure: Mesure = .volume
    public private(set) var liens: [LienGymbro] = []
    /// Les séances de mes amis (14 jours) ; `nil` tant que le serveur n'a pas répondu, ou s'il ne répond pas.
    public private(set) var fil: [SeanceAmi]?
    public private(set) var respectsRecus: [RespectRecu] = []
    public private(set) var profils: [String: ProfilAmi] = [:]
    public private(set) var saisons: [SaisonAmie] = []
    /// Les séances de chaque ami sur 90 jours (pour la régularité), par nom en minuscules.
    public internal(set) var seancesAmis: [String: [JSONValeur]] = [:]
    public private(set) var enChargement = false
    public private(set) var charge = false
    public private(set) var recherche = ""
    public private(set) var resultats: [String] = []
    public private(set) var rechercheEnCours = false
    /// Ce qu'on dit après un geste, ou une erreur.
    public var message: String?
    public private(set) var monPseudo: String
    public private(set) var visibles = 8

    /// Les gymbros dont les séances n'ont pas pu être lues (leur fiche dit « indisponible »).
    var ficheEnEchec: Set<String> = []
    /// Le formulaire « Lancer un défi » quand il est ouvert.
    public var brouillon: BrouillonDefi?
    @ObservationIgnored let application: Application
    @ObservationIgnored private var biblio: (perso: [JSONValeur], communaute: [JSONValeur], corrections: [JSONValeur], biblio: Bibliotheque)?

    public init(application: Application, ouvrir: OuvertureGymbro = .activite) {
        self.application = application
        monPseudo = application.pseudo ?? "toi"
        switch ouvrir {
        case .activite, .direct: onglet = .activite
        case .classement: onglet = .classement
        case .amis, .ajouter, .fiche: onglet = .amis
        }
    }

    // MARK: Ce qu'on lit

    public var demandesRecues: [LienGymbro] { liens.filter { $0.recue && !$0.acceptee } }
    public var envoyees: [LienGymbro] { liens.filter { !$0.recue && !$0.acceptee } }
    public var amis: [LienGymbro] { liens.filter(\.acceptee).sorted { $0.pseudo.localizedCompare($1.pseudo) == .orderedAscending } }

    public func lien(_ pseudo: String) -> LienGymbro? { liens.first { $0.pseudo.lowercased() == pseudo.lowercased() } }

    public var aujourdHui: String { application.aujourdHui() }

    private var calculs: Calculs { Calculs(coffre: application.depot?.coffre ?? Coffre(), aujourdHui: application.aujourdHui()) }

    var carnet: Carnet {
        let c = application.depot?.coffre ?? Coffre()
        if biblio == nil || biblio!.perso != c.exercicesPerso || biblio!.communaute != c.communaute || biblio!.corrections != c.corrections {
            biblio = (c.exercicesPerso, c.communaute, c.corrections, Bibliotheque(perso: c.exercicesPerso, communaute: c.communaute, corrections: c.corrections))
        }
        return Carnet(coffre: c, biblio: biblio!.biblio)
    }

    public func resume(_ s: SeanceAmi) -> Gymbro.ResumeSeance { Gymbro.resume(s.donnees, carnet: carnet) }
    public func date(_ s: SeanceAmi) -> String { Gymbro.dateRelative(s.donnees["date"]?.texte ?? "", aujourdHui: aujourdHui) }

    /// Mes respects reçus que je n'ai pas encore vus (`nouveauxRespects`).
    public var nouveauxRespects: [RespectRecu] {
        let vus = MathJS.nombre(application.depot?.coffre.profil["respectsVus"], ou: 0)
        return respectsRecus.filter { $0.quand > vus }
    }

    /// Les respects du fil sont vus (`respectsVus`).
    public func marquerRespectsVus() {
        let nouveaux = nouveauxRespects
        guard let plus = nouveaux.map(\.quand).max() else { return }
        application.depot?.modifierProfil { $0["respectsVus"] = .nombre(plus) }
        application.version += 1
    }

    /// Cette séance bat-elle un record de son auteur ? (voir `Gymbro.record`)
    public func record(_ s: SeanceAmi) -> (nom: String, poids: Double, reps: Int)? {
        guard let histo = seancesAmis[s.pseudo.lowercased()] else { return nil }
        return Gymbro.record(s.donnees, historique: histo, carnet: carnet)
    }

    // MARK: Charger

    /// Lit tout : mes liens, les profils, le fil, les saisons ; publie ma saison.
    public func charger(force: Bool = false) async {
        if enChargement || (charge && !force) { return }
        enChargement = true
        defer { enChargement = false }
        guard let serveur = try? await application.compte.serveur() else { fil = nil; return }
        await application.publierMaSaison(serveur)
        do {
            liens = try await serveur.gymbroLiens()
            application.gymbroLiens = liens
        } catch { message = Gymbro.message(error) }
        await application.chargerDefis(force: true)
        if let lus = try? await serveur.gymbroProfils() {
            profils = Dictionary(lus.map { ($0.pseudo.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
            application.noterPhotos(lus)
        }
        if let lues = try? await serveur.gymbroSaisons() { saisons = lues }
        do {
            let r = try await serveur.gymbroFil()
            fil = r.fil
            application.noterDernieres(r.fil)
            respectsRecus = r.respects
        } catch { fil = nil }
        charge = true
    }

    /// Les séances sur 90 jours de chaque ami accepté, pour la régularité et les records (`chargerSeancesGymbros`).
    public func chargerSeancesAmis() async {
        guard let serveur = try? await application.compte.serveur() else { return }
        for ami in amis where seancesAmis[ami.pseudo.lowercased()] == nil {
            if let lues = try? await serveur.gymbroSeances(ami.pseudo) { seancesAmis[ami.pseudo.lowercased()] = lues }
        }
    }

    public func plusDeSeances() { visibles += 8 }
    public var seancesVisibles: [SeanceAmi] { Array((fil ?? []).prefix(visibles)) }

    // MARK: Les gestes

    private func faire(_ geste: (ServeurSupabase) async throws -> Void) async -> Bool {
        do {
            let serveur = try await application.compte.serveur()
            try await geste(serveur)
            return true
        } catch {
            message = Gymbro.message(error)
            return false
        }
    }

    public func demander(_ pseudo: String) async {
        _ = await faire { try await $0.gymbroDemander(pseudo) }
        await charger(force: true)
        await rechercher(recherche)
    }

    public func repondre(_ pseudo: String, accepter: Bool) async {
        _ = await faire { try await $0.gymbroRepondre(pseudo, accepter: accepter) }
        await charger(force: true)
    }

    /// Annule une demande envoyée, ou retire un gymbro.
    public func retirer(_ pseudo: String) async {
        if await faire({ try await $0.gymbroRetirer(pseudo) }) { seancesAmis[pseudo.lowercased()] = nil }
        await charger(force: true)
    }

    public func bloquer(_ pseudo: String) async {
        if await faire({ try await $0.gymbroBloquer(pseudo) }) { seancesAmis[pseudo.lowercased()] = nil }
        await charger(force: true)
    }

    public func signaler(_ pseudo: String, motif: String) async {
        if await faire({ try await $0.gymbroSignaler(pseudo, motif: motif) }) { message = "Merci, le signalement est envoyé. Tu peux aussi bloquer cette personne." }
    }

    /// Donne ou reprend un respect sur une séance du fil (`basculerRespectFil`).
    public func basculerRespect(_ s: SeanceAmi) async {
        guard let i = fil?.firstIndex(where: { $0.id == s.id }) else { return }
        let actif = !s.monRespect
        // Tout de suite à l'écran ; le serveur dit le vrai nombre ensuite.
        fil?[i].monRespect = actif
        fil?[i].respects = max(0, s.respects + (actif ? 1 : -1))
        do {
            let serveur = try await application.compte.serveur()
            let n = try await serveur.gymbroRespect(s.pseudo, seance: s.seance, actif: actif)
            if let j = fil?.firstIndex(where: { $0.id == s.id }) { fil?[j].respects = n }
        } catch {
            if let j = fil?.firstIndex(where: { $0.id == s.id }) { fil?[j].monRespect = s.monRespect; fil?[j].respects = s.respects }
            message = Gymbro.message(error)
        }
    }

    /// Ce qui est tapé dans la recherche : gardé tout de suite (une lettre ne se perd pas), cherché un instant après la dernière.
    public func taper(_ texte: String) {
        guard texte != recherche else { return }
        recherche = texte
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            if recherche == texte { await rechercher(texte) }
        }
    }

    /// Cherche un nom d'utilisateur (`lancerRechercheGymbro`), à partir de deux lettres.
    public func rechercher(_ texte: String) async {
        let q = Pseudo.normaliser(texte)
        recherche = texte
        guard q.count >= 2 else { resultats = []; return }
        rechercheEnCours = true
        defer { rechercheEnCours = false }
        do {
            let serveur = try await application.compte.serveur()
            let trouves = try await serveur.chercherPseudos(commencantPar: q)
            if Pseudo.normaliser(recherche) == q { resultats = trouves }
        } catch {
            resultats = []
            message = Gymbro.message(error)
        }
    }

    public func etatRecherche(_ pseudo: String) -> String {
        guard let l = lien(pseudo) else { return "Pas encore gymbro" }
        return l.acceptee ? "Gymbro" : l.recue ? "T'a envoyé une demande" : "Demande envoyée"
    }

    // MARK: Le classement

    /// La période du classement, sous la phrase du défi.
    public var periodeClassement: String {
        switch mesure {
        case .saison: return "Saison \(Saison.de(aujourdHui).nom)"
        case .regularite: return "Semaines d'affilée avec au moins une séance"
        default:
            let lundi = Calculs.lundiDe(aujourdHui)
            return "Semaine du lundi \(Int(lundi.suffix(2)) ?? 0) au dimanche \(Int(Jours.decaler(lundi, 6).suffix(2)) ?? 0)"
        }
    }

    public var nomDeLaSaison: String { Saison.de(aujourdHui).nom }

    /// Moi et mes gymbros, du premier au dernier (`participantsClassement`).
    public func participants() -> [ParticipantClassement] {
        let c = calculs
        if mesure == .saison {
            let p = c.passeSaison()
            return Gymbro.classementSaison(moi: monPseudo, xp: p.xp, cadre: application.monCadre(c, palierMax: c.palierMax(p)), saisonId: p.saison.id, amies: saisons, liens: liens)
        }
        let lundi = Calculs.lundiDe(aujourdHui)
        let k = carnet
        func valeur(_ histo: [JSONValeur]) -> Double {
            let semaine = histo.filter { !MathJS.avant($0["date"]?.texte ?? "", lundi) }
            switch mesure {
            case .volume: return semaine.reduce(0.0) { $0 + Double(Gymbro.resume($1, carnet: k).volume) }
            case .seances: return Double(semaine.count)
            default: return Double(Gymbro.semainesDAffilee(histo, aujourdHui: aujourdHui))
            }
        }
        var liste = [ParticipantClassement(pseudo: monPseudo, moi: true, v: valeur(c.seances), cadre: nil)]
        for l in amis {
            let cle = l.pseudo.lowercased()
            let histo = seancesAmis[cle] ?? (fil ?? []).filter { $0.pseudo.lowercased() == cle }.map(\.donnees)
            liste.append(ParticipantClassement(pseudo: l.pseudo, moi: false, v: valeur(histo), cadre: nil))
        }
        return Gymbro.trier(liste)
    }
}
