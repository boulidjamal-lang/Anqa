import Foundation
import Observation

/// L'assistant « Programme par IA » à l'écran : sept étapes de questions, un récapitulatif, l'attente de l'IA, les programmes
/// proposés à cocher, l'ajout.
@MainActor
@Observable
public final class ModeleProgrammeIA {
    public enum Etat: Equatable, Sendable {
        case formulaire
        case enCours
        case resultats
    }

    public var reponses = ReponsesProgrammeIA()
    public private(set) var etape = 1
    public private(set) var etat = Etat.formulaire
    /// Ce qui manque, étape par étape (« Choisis un objectif. »).
    public private(set) var erreurs: [Int: String] = [:]
    /// Ce qui a mal tourné à l'envoi : à dire sous « Créer mon programme ».
    public private(set) var erreur: String?
    /// « L'IA n'est pas activée sur ton compte. » : à dire dans une alerte.
    public private(set) var alerteIA: String?
    /// Les charges ont été pré-remplies d'après les séances des 8 dernières semaines.
    public private(set) var chargesAuto = false
    public private(set) var propositions: [ProgrammeIA.Proposition] = []
    public private(set) var explication: [String] = []
    /// Les programmes cochés (par rang).
    public private(set) var retenus: Set<Int> = []
    public private(set) var ajoutes = false
    @ObservationIgnored private var seances = 1
    @ObservationIgnored private let application: Application

    public init(application: Application) {
        self.application = application
        if let depot = application.depot {
            let carnet = Carnet(coffre: depot.coffre)
            chargesAuto = ProgrammeIA.preremplir(&reponses.charges, carnet: carnet, aujourdHui: application.aujourdHui()) > 0
        }
    }

    public func oublierAlerteIA() { alerteIA = nil }

    // MARK: Étapes

    public var compteur: String { etape > ProgrammeIA.nbEtapes ? "Avant de lancer" : "Étape \(etape) / \(ProgrammeIA.nbEtapes)" }
    public var section: String { ProgrammeIA.sections[etape - 1] }
    public var avancement: Double { Double(Swift.min(etape, ProgrammeIA.nbEtapes)) / Double(ProgrammeIA.nbEtapes) }

    public func aller(_ n: Int) { etape = Swift.max(1, Swift.min(8, n)) }

    /// « Continuer » (`iaProgSuivant`) : les réponses obligatoires de l'étape qu'on quitte.
    public func suivant(_ cible: Int) {
        func exige(_ i: Int, _ texte: String) -> Bool {
            erreurs[i] = texte.isEmpty ? nil : texte
            return texte.isEmpty
        }
        let r = reponses
        if cible == 2 && !exige(1, r.objectif != nil ? "" : "Choisis un objectif.") { return }
        if cible == 3 && !exige(2, r.niveau != nil ? "" : "Choisis ton expérience.") { return }
        if cible == 4 && !exige(3, r.jours.isEmpty ? "Choisis au moins un jour d'entraînement." : r.split == nil ? "Choisis une répartition." : "") { return }
        aller(cible)
    }

    public var recapitulatif: [ProgrammeIA.BlocRecap] { ProgrammeIA.recapitulatif(reponses) }

    // MARK: Les choix

    public func choisirObjectif(_ cle: String) { reponses.objectif = cle }
    public func choisirNiveau(_ cle: String) { reponses.niveau = cle }
    public func choisirEcheance(_ e: String) { reponses.echeance = e }
    public func basculerJour(_ cle: String) {
        if reponses.jours.contains(cle) { reponses.jours.removeAll { $0 == cle } } else { reponses.jours = ProgrammeIA.jours.map(\.cle).filter { reponses.jours.contains($0) || $0 == cle } }
    }
    public func choisirSplit(_ cle: String) { reponses.split = cle }
    public func choisirDuree(_ minutes: Int) { reponses.duree = minutes }

    /// Un matériel coché ou décoché.
    public func basculerMateriel(_ cle: String) {
        if reponses.materiels.contains(cle) { reponses.materiels.removeAll { $0 == cle } } else { reponses.materiels = Bibliotheque.materiels.map(\.cle).filter { reponses.materiels.contains($0) || $0 == cle } }
    }
    /// « Salle complète » : tout le matériel, ou plus rien.
    public var salleComplete: Bool { reponses.materiels.count == Bibliotheque.materiels.count }
    public func basculerSalleComplete() { reponses.materiels = salleComplete ? [] : Bibliotheque.materiels.map(\.cle) }

    public func choisirPriorite(_ groupe: String, _ valeur: String) { reponses.choisirPriorite(groupe, valeur) }
    public var compteurPriorites: String { "\(reponses.priorites.count) / 2 priorités" }
    /// Les muscles dont le volume est suivi : ceux qu'on peut mettre en avant.
    public static var muscles: [(cle: String, nom: String)] { Bibliotheque.groupes.filter { ZonesVolume.defauts[$0.cle] != nil } }

    public func choisirSommeil(_ s: String) { reponses.sommeil = s }
    public func choisirStress(_ s: String) { reponses.stress = s }

    /// Une zone qui gêne : « Aucune » exclut les autres.
    public func basculerLimite(_ l: String) {
        if l == "aucune" {
            reponses.limites = []
            aucuneGene.toggle()
        } else {
            aucuneGene = false
            if reponses.limites.contains(l) { reponses.limites.removeAll { $0 == l } } else { reponses.limites = ProgrammeIA.limitesProposees.filter { reponses.limites.contains($0) || $0 == l } }
        }
    }
    public private(set) var aucuneGene = false

    // MARK: L'IA

    public func retourAuRecap() {
        etat = .formulaire
        propositions = []
        retenus = []
        erreur = nil
        etape = 8
    }

    /// « Créer mon programme » (`genererProgrammesIA`).
    public func lancer() async {
        guard let depot = application.depot, let client = application.clientIA else { return }
        erreur = nil
        let calculs = Calculs(coffre: depot.coffre, aujourdHui: application.aujourdHui())
        let carnet = Carnet(coffre: depot.coffre)
        switch ProgrammeIA.preparer(reponses, calculs: calculs, carnet: carnet) {
        case .failure(.manque(let n, let message)):
            erreurs[n] = message
            aller(n)
        case .failure(.aucunExercice):
            erreur = "Aucun exercice ne correspond au matériel sélectionné."
        case .success(let p):
            if client.enLigne {
                if client.etat?.pret != true { await client.verifierEtat() }
                guard client.etat?.pret == true else {
                    alerteIA = "L'IA n'est pas activée sur ton compte."
                    return
                }
            } else {
                // L'IA en ligne coupée : celle de l'iPhone (Apple Intelligence, ses serveurs privés, ou Gemma) compose le programme.
                await client.rafraichirMoteurLocal()
                guard client.appleIntelligencePrete else {
                    alerteIA = (client.etatLocal.map { $0.raison + ". " } ?? "") + "L'IA de ton iPhone doit répondre pour composer un programme."
                    return
                }
            }
            etat = .enCours
            do {
                let texte = try await client.generer(p.consigne, tache: "programme")
                guard let lecture = ProgrammeIA.lire(texte, idsValides: p.idsValides) else {
                    etat = .formulaire
                    erreur = "L'IA n'a pas renvoyé de programme exploitable. Réessaie, ou ajuste tes réponses."
                    return
                }
                propositions = lecture.propositions
                explication = lecture.explication
                retenus = Set(propositions.indices)
                seances = p.seances
                etat = .resultats
            } catch let e as ErreurIA {
                etat = .formulaire
                erreur = e.affiche
            } catch {
                etat = .formulaire
                erreur = "Erreur Gemini : \(error)"
            }
        }
    }

    // MARK: Les programmes proposés

    public func basculer(_ rang: Int) {
        if retenus.contains(rang) { retenus.remove(rang) } else { retenus.insert(rang) }
    }

    public var volume: ProgrammeIA.Volume? {
        guard let depot = application.depot else { return nil }
        return ProgrammeIA.resumeVolume(propositions.filter { retenus.contains($0.id) }, seances: seances, carnet: Carnet(coffre: depot.coffre))
    }

    /// Les lignes d'un programme proposé : « Développé couché — 4×8–12 · 60 kg ».
    public func lignes(_ p: ProgrammeIA.Proposition) -> [String] {
        guard let depot = application.depot else { return [] }
        let carnet = Carnet(coffre: depot.coffre)
        return p.exercices.map { ProgrammeIA.ligne($0, carnet: carnet) }
    }

    /// « Ajouter » : les programmes cochés rejoignent ceux du compte, modifiables ensuite. Rend le message à dire s'il n'y en a aucun.
    @discardableResult
    public func ajouter() -> String? {
        guard let depot = application.depot else { return nil }
        let choisis = propositions.filter { retenus.contains($0.id) }
        if choisis.isEmpty { return "Sélectionne au moins un programme." }
        let t = depot.maintenant()
        depot.modifierCollection("programmes_musculation") { liste in
            for p in choisis { liste.append(ProgrammeIA.programme(p, id: Entrainement.idUnique("prog", t), maintenant: t)) }
        }
        ajoutes = true
        return nil
    }
}
