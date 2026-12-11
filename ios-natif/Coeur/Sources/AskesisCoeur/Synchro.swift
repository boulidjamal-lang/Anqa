import Foundation

// MARK: Le serveur, vu de la synchronisation

/// Une ligne du serveur : sa clé (le jour d'une journée, l'identifiant d'un programme…), son contenu, sa version.
public struct Ligne: Equatable, Sendable {
    public var cle: String
    public var donnees: JSONValeur
    public var maj: Double
    public init(cle: String, donnees: JSONValeur, maj: Double) {
        self.cle = cle
        self.donnees = donnees
        self.maj = maj
    }
}

/// Ce que la synchronisation demande au serveur, pour le compte connecté. `apres` : seulement les lignes dont la
/// version dépasse cette valeur (`nil` : toutes). Pour les journées, `jours` : celles-là aussi, quelle que soit leur
/// version (`or=(maj.gt.…,jour.in.(…))`).
///
/// Les lectures rendent TOUTES les lignes demandées, dans l'ordre de leur clé (le jour, l'identifiant) : le serveur
/// n'en rend que 1 000 par demande, c'est à celui qui parle au serveur de lire par pages, chacune reprenant après la
/// dernière clé de la précédente (comme `lirePages` dans l'appli web).
public protocol ServeurSynchro: Sendable {
    func lireProfil() async throws -> Ligne?
    func ecrireProfil(_ donnees: JSONValeur, maj: Double) async throws
    func lireJournees(apres: Double?, jours: [String]) async throws -> [Ligne]
    func ecrireJournees(_ lignes: [Ligne]) async throws
    func lireCollection(_ table: String, apres: Double?) async throws -> [Ligne]
    func ecrireCollection(_ table: String, _ lignes: [Ligne]) async throws
    /// Les corrections de la bibliothèque d'exercices décidées dans Administration (`chargerBaseOverrides`) : des
    /// lignes `{ id, donnees, maj }`. `nil` : ce serveur ne les sert pas.
    func lireCorrectionsBibliotheque() async throws -> [JSONValeur]?
    /// Les exercices créés par les autres comptes, visibles par tous (`chargerExercicesCommunaute`), tels qu'on les
    /// garde (`Bibliotheque.communaute`). `nil` : ce serveur ne les sert pas.
    func lireExercicesDesAutres() async throws -> [JSONValeur]?
}

public extension ServeurSynchro {
    func lireCorrectionsBibliotheque() async throws -> [JSONValeur]? { nil }
    func lireExercicesDesAutres() async throws -> [JSONValeur]? { nil }
}

// MARK: Ce que l'appareil garde d'un compte

/// Tout ce que l'appareil garde d'un compte : les données, et ce qu'il faut pour les synchroniser sans rien perdre.
/// Les mêmes pièces que l'appli web garde dans son stockage (index.html, « Synchro fiable »).
public struct Coffre: Equatable, Sendable {
    /// Les journées, par jour (AAAA-MM-JJ).
    public var journees: [String: JSONValeur] = [:]
    public var profil: [String: JSONValeur] = Coffre.profilDeDepart
    /// Journées modifiées ici et pas encore envoyées : jour → compteur. Le compteur avance à chaque modification ;
    /// après un envoi, la marque n'est retirée que si la journée n'a pas rebougé pendant l'envoi.
    public var marques: [String: Double] = [:]
    /// La plus haute version vue, par table (« journees », « programmes_musculation »…).
    public var curseurs: [String: Double] = [:]
    /// La version du serveur connue pour chaque ligne, par table.
    public var connus: [String: [String: Double]] = [:]
    /// La dernière version commune avec le serveur : par jour pour les journées récentes, et « profil ».
    public var bases: [String: JSONValeur] = [:]
    public var programmes: [JSONValeur] = []
    public var seances: [JSONValeur] = []
    public var exercicesPerso: [JSONValeur] = []
    /// Suppressions faites ici et pas encore envoyées : table → identifiant → date.
    public var tombes: [String: [String: Double]] = [:]
    /// La dernière remise à zéro du compte déjà appliquée ici.
    public var dernierReset: Double = 0
    /// Exercices retirés par l'administration : jamais renvoyés, jamais repris.
    public var exercicesSupprimes: Set<String> = []
    /// Les corrections de la bibliothèque d'exercices, telles que le serveur les a rendues la dernière fois
    /// (`{ id, donnees, maj }`), et les exercices créés par les autres comptes. Lus, jamais envoyés.
    public var corrections: [JSONValeur] = []
    public var communaute: [JSONValeur] = []
    /// La séance de musculation en cours (`musculationSessionActive`) et ses minuteurs de repos. Elle reste sur
    /// l'appareil : seule la séance terminée part au serveur.
    public var seanceEnCours: JSONValeur?
    public var reposEnCours: [String: Double] = [:]
    /// Les défis entre gymbros gagnés (`askesis_defis_gagnes`) et le dernier rang vu dans chacun (`askesis_defis_rangs`) :
    /// comme dans l'appli web, ils restent sur l'appareil.
    public var defisGagnes: [JSONValeur] = []
    public var rangsDefis: [String: Double] = [:]

    public init() {}

    public static let profilDeDepart: [String: JSONValeur] = ["height": 175, "age": 25, "gender": "m", "weight": 70]

    /// Une journée telle qu'on l'ouvre pour la lire ou y noter (`getDay`) : neuve si elle n'existe pas, ses quatre
    /// repas et son sport toujours là — y compris quand le sport est écrit à l'ancienne (un seul par jour, à plat).
    public static func journeeOuverte(_ journee: JSONValeur?) -> [String: JSONValeur] {
        guard var j = Assainir.journee(journee)?.objet else { return journeeVide }
        if j["workouts"]?.liste == nil {
            var sport: [JSONValeur] = []
            if j["hasWorkout"] == .texte("oui"), let type = j["workoutType"], type.estVraiJS {
                sport.append(["type": type, "time": .nombre(j["workoutTime"]?.nombreOuZero ?? 0)])
            }
            j["workouts"] = .liste(sport)
        }
        return j
    }

    /// Une journée neuve (`getDay`).
    public static let journeeVide: [String: JSONValeur] = [
        "weight": .nul, "goal": .nul, "steps": 0, "workouts": [],
        "meals": ["breakfast": [], "lunch": [], "snack": [], "dinner": []]
    ]
}

public enum RaisonSynchro: String, Sendable {
    case auto, manuel, connexion
    case reglages = "réglages"
}

public struct BilanSynchro: Equatable, Sendable {
    public var complete = false
    /// Journées envoyées, lignes de journées reçues.
    public var envoyees = 0
    public var recues = 0
    public var changement = false
    public var remiseAZero = false
}

public enum ErreurSynchro: Error, Equatable {
    /// Le compte a changé pendant la synchronisation : la réponse arrivée après ne s'applique plus.
    case interrompue
}

// MARK: Le dépôt

/// Les données d'un compte sur l'appareil, et leur synchronisation — à l'identique de l'appli web (`synchroniser`,
/// `syncCollectionMusculation`) : fusion à trois versions, téléchargement incrémental, rien ne dépend de l'heure des
/// appareils.
///
/// Tout se passe sur le fil principal. Entre deux attentes du serveur, la personne peut continuer à noter : chaque
/// étape relit donc l'état tel qu'il est, et ce qui part au serveur est une copie (c'est ce qui est parti, pas ce
/// que les données sont devenues pendant l'envoi, qui sert de base à la fusion suivante).
@MainActor
public final class Depot {
    public static let margeMs: Double = 12 * 3600 * 1000
    public static let joursBases = 60
    public static let tailleLot = 200
    /// La lecture « seulement ce qui a changé » se fie aux versions, qui viennent de l'heure des appareils. Trois
    /// garde-fous pour que rien ne dépende de ces horloges : un appareil relit toujours la version du serveur des
    /// journées qu'il s'apprête à envoyer, et n'envoie que celles-là (au-delà de `relireMax`, il relit tout) ; le
    /// repère de lecture ne dépasse jamais l'heure de l'appareil ; une synchro complète a lieu toutes les 6 heures.
    public static let relireMax = 60
    public static let completeToutesMs: Double = 6 * 3600 * 1000
    public static let tables = ["programmes_musculation", "seances_musculation", "exercices_perso_musculation"]

    public private(set) var coffre: Coffre
    /// L'heure (millisecondes, comme `Date.now()`), le jour de l'appareil.
    public var maintenant: @MainActor () -> Double = { (Date().timeIntervalSince1970 * 1000).rounded(.down) }
    public var aujourdHui: @MainActor () -> String = { Jours.jour() }
    /// Appelé chaque fois que le coffre doit être gardé sur l'appareil (et l'affichage rafraîchi).
    public var garder: (@MainActor (Coffre) -> Void)?
    /// Appelé quand la personne vient de changer quelque chose sur cet appareil (pas quand une synchronisation
    /// apporte du nouveau) : c'est le moment de prévoir un envoi.
    public var auChangementLocal: (@MainActor () -> Void)?

    public private(set) var syncEnCours = false
    /// Une synchronisation a été demandée pendant qu'une autre tournait : à relancer après.
    public private(set) var syncRedemandee = false
    private var syncCompleteFaite = false
    private var syncCompleteLe: Double = 0
    private var compte = 0

    public init(coffre: Coffre = Coffre()) {
        self.coffre = coffre
    }

    // MARK: Modifications locales

    /// Change de compte (connexion, déconnexion) : le coffre est remplacé, une synchronisation en vol ne s'applique plus.
    public func changerDeCompte(_ nouveau: Coffre = Coffre()) {
        compte += 1
        coffre = nouveau
        syncCompleteFaite = false
        garder?(coffre)
    }

    /// La journée telle qu'on l'ouvre pour y noter (`getDay`) : neuve si elle n'existe pas, ses quatre repas et son
    /// sport toujours là.
    private func journeeOuverte(_ jour: String) -> [String: JSONValeur] { Coffre.journeeOuverte(coffre.journees[jour]) }

    /// Ouvre une journée sans rien y changer. L'appli web la crée (vide) dès qu'on l'affiche, sans la marquer : elle
    /// partira au serveur comme une journée qu'il n'a pas encore.
    func ouvrirJournee(_ jour: String) {
        coffre.journees[jour] = .objet(journeeOuverte(jour))
        garder?(coffre)
    }

    /// L'app vient d'être rouverte : sa première synchronisation sera complète (le serveur fait foi).
    public func rouvrir() { syncCompleteFaite = false }

    /// Une synchronisation est demandée pendant qu'une autre tourne : elle sera refaite à la fin de celle-ci.
    public func redemanderSynchro() { if syncEnCours { syncRedemandee = true } }

    /// Modifie une journée (`saveData(jour)`) : elle prend la version de maintenant et sera envoyée.
    ///
    /// - Parameter telleQuelle: la journée est retouchée telle qu'elle est gardée, sans être d'abord « ouverte »
    ///   (ses quatre repas et son sport ajoutés s'ils manquent) : c'est ainsi que l'appli web renomme un produit dans
    ///   les repas passés.
    public func modifierJournee(_ jour: String, telleQuelle: Bool = false, _ changer: (inout [String: JSONValeur]) -> Void) {
        var j = telleQuelle ? (coffre.journees[jour]?.objet ?? journeeOuverte(jour)) : journeeOuverte(jour)
        changer(&j)
        j["maj"] = .nombre(maintenant())
        coffre.journees[jour] = .objet(j)
        marquer(jour)
        garder?(coffre)
        auChangementLocal?()
    }

    /// Modifie le profil (`saveData()`).
    public func modifierProfil(_ changer: (inout [String: JSONValeur]) -> Void) {
        changer(&coffre.profil)
        coffre.profil["maj"] = .nombre(maintenant())
        garder?(coffre)
        auChangementLocal?()
    }

    /// Modifie une collection de musculation (programmes, séances, exercices perso) sans passer par la synchro.
    public func modifierCollection(_ table: String, _ changer: (inout [JSONValeur]) -> Void) {
        var l = collection(table)
        changer(&l)
        poser(table, l)
        garder?(coffre)
        auChangementLocal?()
    }

    /// Garde la séance en cours sur l'appareil. Rien ne part au serveur.
    public func garderSeance(_ seance: JSONValeur?, repos: [String: Double]) {
        if coffre.seanceEnCours == seance && coffre.reposEnCours == repos { return }
        coffre.seanceEnCours = seance
        coffre.reposEnCours = repos
        garder?(coffre)
    }

    /// Garde les défis gagnés et les rangs vus. Rien ne part au serveur.
    public func garderDefis(gagnes: [JSONValeur], rangs: [String: Double]) {
        if coffre.defisGagnes == gagnes && coffre.rangsDefis == rangs { return }
        coffre.defisGagnes = gagnes
        coffre.rangsDefis = rangs
        garder?(coffre)
    }

    /// Supprime un élément de musculation : il est retiré ici, et une marque datée partira au serveur.
    public func supprimer(_ table: String, id: String) {
        var l = collection(table)
        l.removeAll { $0["id"] == .texte(id) }
        poser(table, l)
        coffre.tombes[table, default: [:]][id] = maintenant()
        garder?(coffre)
        auChangementLocal?()
    }

    @discardableResult
    private func marquer(_ jour: String) -> Double {
        let n = (coffre.marques[jour] ?? 0) + 1
        coffre.marques[jour] = n
        return n
    }

    private func collection(_ table: String) -> [JSONValeur] {
        switch table {
        case "programmes_musculation": return coffre.programmes
        case "seances_musculation": return coffre.seances
        default: return coffre.exercicesPerso
        }
    }

    private func poser(_ table: String, _ l: [JSONValeur]) {
        switch table {
        case "programmes_musculation": coffre.programmes = l
        case "seances_musculation": coffre.seances = l
        default: coffre.exercicesPerso = l
        }
    }

    /// Les bases des journées de plus de 60 jours ne servent plus (`enregistrerBasesSync`).
    private func elaguer(_ bases: [String: JSONValeur]) -> [String: JSONValeur] {
        let limite = Jours.decaler(aujourdHui(), -Depot.joursBases)
        return bases.filter { !(Assainir.estJour($0.key) && $0.key < limite) }
    }

    // MARK: Synchronisation

    /// Une passe de synchronisation. Rend `nil` si une autre tournait déjà (elle sera à relancer : `syncRedemandee`).
    /// Une erreur du serveur est relancée telle quelle : ce qui a déjà été reçu ou envoyé reste acquis.
    @discardableResult
    public func synchroniser(serveur: ServeurSynchro, raison: RaisonSynchro = .auto) async throws -> BilanSynchro? {
        if syncEnCours {
            syncRedemandee = true
            return nil
        }
        syncEnCours = true
        syncRedemandee = false
        // Quoi qu'il arrive (réussite, panne en route), ce que la synchronisation a changé en mémoire est gardé sur
        // l'appareil : le disque et la mémoire ne restent jamais désaccordés jusqu'au prochain geste.
        defer {
            syncEnCours = false
            garder?(coffre)
        }
        let jeton = compte
        func exiger() throws { if compte != jeton { throw ErreurSynchro.interrompue } }
        var bilan = BilanSynchro()

        // ---------- 0. Une remise à zéro a-t-elle été demandée pour ce compte ? ----------
        // L'appareil qui a encore l'ancienne copie la repousserait au serveur à sa prochaine synchro. Ce marqueur ne
        // dépend d'aucun minutage : l'appareil lui obéit dès qu'il le voit.
        let rp = try await serveur.lireProfil()
        try exiger()
        let resetLe = rp?.donnees.objet?["resetLe"]?.nombreOuZero ?? 0
        if resetLe != 0 && resetLe > coffre.dernierReset {
            coffre.journees = [:]
            coffre.profil = Coffre.profilDeDepart
            coffre.programmes = []
            coffre.seances = []
            coffre.exercicesPerso = []
            coffre.marques = [:]
            coffre.curseurs = [:]
            coffre.connus = [:]
            coffre.bases = [:]
            coffre.dernierReset = resetLe
            bilan.remiseAZero = true
            bilan.changement = true
            garder?(coffre)
        }

        // ---------- 1. Ce que le serveur a de plus récent ----------
        // Complète à la première synchro de l'ouverture, à la connexion et sur demande ; sinon seulement les journées
        // modifiées depuis la dernière (avec une marge).
        let complete = !syncCompleteFaite || raison != .auto || abs(maintenant() - syncCompleteLe) > Depot.completeToutesMs
        bilan.complete = complete
        var curseurs = coffre.curseurs, connus = coffre.connus, bases = coffre.bases
        var connusJ = connus["journees"] ?? [:]
        let connusAvant = connusJ
        if complete { connusJ = [:] }   // le serveur fait foi
        let curseurAvant = curseurs["journees"] ?? 0
        // Lecture incrémentale : ce qui a changé depuis le repère (avec une marge), ET les journées que cet appareil
        // s'apprête à envoyer, quelle que soit leur version : il n'écrase jamais ce qu'il n'a pas vu.
        // `relues` : les journées dont la version du serveur est lue par cette synchro (`nil` : toutes).
        var relues: Set<String>?
        var apres: Double?
        var aRelire: [String] = []
        if !complete && curseurAvant != 0 {
            let enAttente = coffre.journees.keys.filter { Assainir.estJour($0) && (coffre.marques[$0] != nil || connusJ[$0] == nil) }.sorted()
            if enAttente.count <= Depot.relireMax {
                relues = Set(enAttente)
                aRelire = enAttente
                apres = min(curseurAvant, maintenant()) - Depot.margeMs
            }
        }
        let recues = try await serveur.lireJournees(apres: apres, jours: aRelire)
        try exiger()
        bilan.recues = recues.count

        var changementLocal = false
        var curseur = curseurAvant
        let limiteBases = Jours.decaler(aujourdHui(), -Depot.joursBases)
        for r in recues {
            // Une journée illisible sur le serveur est ignorée, une journée mal formée est réparée avant toute comparaison.
            guard Assainir.estJour(r.cle), let distant = Assainir.journee(r.donnees) else { continue }
            let m = r.maj
            curseur = max(curseur, m)
            let local = coffre.journees[r.cle]
            // Version du serveur vue la dernière fois. Une journée qui n'est plus sur l'appareil est reprise du
            // serveur, quelle que soit la version déjà vue.
            let vu = local != nil ? (connusAvant[r.cle] ?? 0) : 0
            let mLocal = local?["maj"]?.nombreOuZero ?? 0
            if let l = local, Fusion.memeJournee(l, distant) {
                // Même contenu des deux côtés : rien à fusionner ni à renvoyer.
                coffre.marques[r.cle] = nil
            } else if m > vu {
                let base = Assainir.journee(bases[r.cle])
                // Journée jamais suivie ainsi et plus récente ici : elle repart.
                if vu == 0, local != nil, mLocal > m, coffre.marques[r.cle] == nil { marquer(r.cle) }
                var o: [String: JSONValeur]
                if local == nil || coffre.marques[r.cle] == nil {
                    o = distant.objet ?? [:]
                    o["maj"] = .nombre(m)
                } else if let b = base, vu != 0 {
                    // Modifiée des deux côtés depuis la base : fusion, puis envoi.
                    o = Fusion.fusionnerJournee(base: b, local: local, distant: distant).objet ?? [:]
                    o["maj"] = .nombre(max(maintenant(), m + 1, mLocal + 1))
                } else {
                    // Modifiée des deux côtés sans version commune : tout est gardé, puis envoi.
                    o = Fusion.fusionnerSansBase(local: local, distant: distant, localPlusRecent: mLocal >= m).objet ?? [:]
                    o["maj"] = .nombre(max(maintenant(), m + 1, mLocal + 1))
                }
                coffre.journees[r.cle] = .objet(o)
                changementLocal = true
            }
            connusJ[r.cle] = max(vu, m)
            if r.cle >= limiteBases { bases[r.cle] = distant }
        }
        // Ce qui vient d'être reçu (et fusionné) est gardé tout de suite, avec la version du serveur qui va avec,
        // avant l'envoi : si l'envoi échoue, la reprise ne refait pas la fusion (un aliment serait doublé).
        connus["journees"] = connusJ
        bases = elaguer(bases)
        coffre.bases = bases
        coffre.curseurs = curseurs
        coffre.connus = connus
        garder?(coffre)

        // ---------- 2. Ce que l'appareil a de nouveau ----------
        // Journées modifiées ici, et journées que le serveur n'a pas encore. Chaque envoi porte une version supérieure
        // à celle du serveur, quelle que soit l'heure de l'appareil.
        struct Envoi {
            let ligne: Ligne
            let compteur: Double?
        }
        // Seules partent les journées dont la version du serveur vient d'être lue : une journée modifiée pendant
        // l'attente, que cette lecture ne couvrait pas, part à la synchro suivante (redemandée).
        var aPousser: [Envoi] = []
        let enAttente = coffre.journees.keys.filter { Assainir.estJour($0) && (coffre.marques[$0] != nil || connusJ[$0] == nil) }.sorted()
        for jour in enAttente where relues?.contains(jour) ?? true {
            var o = coffre.journees[jour]?.objet ?? [:]
            let propre = o["maj"]?.nombreOuZero ?? 0
            let maj = max(propre != 0 ? propre : 1, (connusJ[jour] ?? 0) + 1)
            o["maj"] = .nombre(maj)
            coffre.journees[jour] = .objet(o)
            aPousser.append(Envoi(ligne: Ligne(cle: jour, donnees: .objet(o), maj: maj), compteur: coffre.marques[jour]))
        }
        var debut = 0
        while debut < aPousser.count {
            let lot = Array(aPousser[debut..<min(debut + Depot.tailleLot, aPousser.count)])
            debut += Depot.tailleLot
            try await serveur.ecrireJournees(lot.map(\.ligne))
            try exiger()
            for e in lot {
                connusJ[e.ligne.cle] = e.ligne.maj
                curseur = max(curseur, e.ligne.maj)
                if let c = e.compteur, coffre.marques[e.ligne.cle] == c { coffre.marques[e.ligne.cle] = nil }
                if e.ligne.cle >= limiteBases { bases[e.ligne.cle] = e.ligne.donnees }
            }
            // Chaque lot arrivé est noté tout de suite : si un lot suivant échoue, les journées déjà parties ne sont
            // pas fusionnées avec leur propre envoi à la reprise.
            curseurs["journees"] = curseur
            connus["journees"] = connusJ
            bases = elaguer(bases)
            coffre.bases = bases
            coffre.curseurs = curseurs
            coffre.connus = connus
            garder?(coffre)
        }
        bilan.envoyees = aPousser.count
        if aPousser.count < enAttente.count { syncRedemandee = true }
        curseurs["journees"] = curseur
        connus["journees"] = connusJ
        bases = elaguer(bases)
        coffre.bases = bases
        coffre.curseurs = curseurs
        coffre.connus = connus
        garder?(coffre)

        // ---------- 3. Le profil ----------
        // Deux appareils peuvent l'avoir changé chacun de leur côté : les deux versions sont fusionnées champ par
        // champ depuis la dernière version commune, puis le résultat repart au serveur s'il diffère de ce qu'il avait.
        let majLocal = coffre.profil["maj"]?.nombreOuZero ?? 0
        let majDistant = rp?.maj ?? 0
        let profilDistant = rp.flatMap { Assainir.profil($0.donnees) }
        var envoye: [String: JSONValeur]?
        if let pd = profilDistant, !Fusion.memeProfil(.objet(coffre.profil), pd) {
            let fusion = Fusion.fusionnerProfil(base: bases["profil"], local: .objet(coffre.profil), distant: pd, localPlusRecent: majLocal >= majDistant)
            let commeDistant = Fusion.memeProfil(fusion, pd)
            var o = fusion.objet ?? [:]
            let maj = commeDistant ? majDistant : max(maintenant(), majDistant + 1, majLocal + 1)
            o["maj"] = .nombre(maj)
            coffre.profil = o
            changementLocal = true
            if !commeDistant {
                envoye = o
                try await serveur.ecrireProfil(.objet(o), maj: maj)
                try exiger()
            }
        } else if profilDistant == nil {
            envoye = coffre.profil
            try await serveur.ecrireProfil(.objet(coffre.profil), maj: majLocal != 0 ? majLocal : 1)
            try exiger()
        } else if majLocal != majDistant {
            coffre.profil["maj"] = .nombre(max(majLocal, majDistant))
        }
        // Ce que les deux côtés partagent désormais. Après un envoi, c'est ce qui est parti — pas le profil d'après.
        var partage = envoye ?? coffre.profil
        partage["maj"] = nil
        bases["profil"] = .objet(partage)
        bases = elaguer(bases)
        coffre.bases = bases
        if changementLocal { bilan.changement = true }
        garder?(coffre)

        // ---------- 4. La musculation ----------
        // Les corrections de l'administration d'abord (suppressions, fusions) : la synchronisation qui suit doit déjà
        // savoir quels exercices ne plus jamais renvoyer. Relues à chaque synchronisation complète, pas après chaque
        // aliment noté ; une lecture qui échoue laisse celles d'avant.
        if complete, let lignes = try? await serveur.lireCorrectionsBibliotheque() {
            try exiger()
            if recevoirCorrections(lignes) { bilan.changement = true }
        }
        var changementMuscu = false
        var etatMuscu = (curseurs: coffre.curseurs, connus: coffre.connus)
        for table in Depot.tables {
            if try await synchroniserCollection(table, serveur: serveur, complete: complete, etat: &etatMuscu, exiger: exiger) { changementMuscu = true }
        }
        coffre.curseurs = etatMuscu.curseurs
        coffre.connus = etatMuscu.connus
        if changementMuscu {
            trierSeances()
            bilan.changement = true
        }
        garder?(coffre)

        if complete {
            syncCompleteFaite = true
            syncCompleteLe = maintenant()
            // Les exercices créés par les autres comptes : visibles ici comme les aliments partagés, en lecture seule.
            // Une lecture qui échoue ne retient rien : ceux d'avant restent.
            if let autres = try? await serveur.lireExercicesDesAutres() {
                try exiger()
                if recevoirCommunaute(autres) { bilan.changement = true }
            }
        }
        return bilan
    }

    /// La bibliothèque d'exercices telle que le compte la voit : celle de l'app, les corrections gardées, ses propres
    /// exercices et ceux des autres comptes.
    public var bibliotheque: Bibliotheque { Bibliotheque(perso: coffre.exercicesPerso, communaute: coffre.communaute, corrections: coffre.corrections) }

    /// Applique au compte la bibliothèque telle qu'elle est maintenant (`appliquerRedirectionsExercices`).
    @discardableResult
    public func appliquerBibliotheque() -> Bool { appliquerRedirections(bibliotheque) }

    /// Les corrections de l'administration viennent d'être lues (`chargerBaseOverrides`) : elles sont gardées, et le
    /// compte suit — programmes, séances et séance en cours passent sur les exercices gardés. Rend vrai si quelque
    /// chose a changé.
    @discardableResult
    func recevoirCorrections(_ lignes: [JSONValeur]) -> Bool {
        let neuves = coffre.corrections != lignes
        if neuves { coffre.corrections = lignes }
        let touche = appliquerBibliotheque()
        if neuves && !touche { garder?(coffre) }
        return neuves || touche
    }

    /// Les exercices des autres comptes viennent d'être lus (`chargerExercicesCommunaute`).
    @discardableResult
    func recevoirCommunaute(_ autres: [JSONValeur]) -> Bool {
        if coffre.communaute == autres { return false }
        coffre.communaute = autres
        garder?(coffre)
        return true
    }

    /// Les exercices fusionnés ou retirés de la bibliothèque : un exercice personnalisé supprimé ou fusionné par
    /// l'administration quitte aussi l'appareil de son créateur, et sa ligne du serveur est (re)supprimée au cas où
    /// une vieille copie l'aurait renvoyée ; ceux des autres comptes disparaissent de même. Rend vrai si les
    /// exercices de la personne ont changé.
    func retirerDeLaBibliotheque(_ supprimes: Set<String>) -> Bool {
        let t = maintenant()
        var touche = false, change = false
        for id in coffre.exercicesPerso.compactMap({ $0["id"]?.texte }) where supprimes.contains(id) {
            coffre.tombes["exercices_perso_musculation", default: [:]][id] = t
            touche = true
        }
        if touche { coffre.exercicesPerso.removeAll { ($0["id"]?.texte).map(supprimes.contains) ?? false } }
        let autres = coffre.communaute.filter { !(($0["id"]?.texte).map(supprimes.contains) ?? false) }
        if autres != coffre.communaute {
            coffre.communaute = autres
            change = true
        }
        if coffre.exercicesSupprimes != supprimes {
            coffre.exercicesSupprimes = supprimes
            change = true
        }
        if touche || change { garder?(coffre) }
        if touche { auChangementLocal?() }
        return touche
    }

    /// Une collection (une ligne par programme, par séance, par exercice personnalisé) : le conflit est tranché ligne
    /// par ligne par la version la plus récente. Une suppression laisse sur le serveur une marque datée
    /// `{ supprime: true }` : chaque copie qui la reçoit retire l'élément et ne le renvoie plus.
    private func synchroniserCollection(_ table: String, serveur: ServeurSynchro, complete: Bool, etat: inout (curseurs: [String: Double], connus: [String: [String: Double]]), exiger: () throws -> Void) async throws -> Bool {
        var connus: [String: Double] = complete ? [:] : (etat.connus[table] ?? [:])
        etat.connus[table] = connus
        let curseurAvant = etat.curseurs[table] ?? 0
        // Le repère de lecture ne dépasse pas l'heure de l'appareil (une ligne datée dans le futur par un appareil dont
        // l'horloge avance ne doit pas masquer ce que les autres écrivent ensuite).
        let recues = try await serveur.lireCollection(table, apres: !complete && curseurAvant != 0 ? min(curseurAvant, maintenant()) - Depot.margeMs : nil)
        try exiger()
        // La collection telle qu'elle est maintenant, pas telle qu'elle était avant l'attente.
        var locale = collection(table)
        var curseur = curseurAvant
        for r in recues { curseur = max(curseur, r.maj) }
        var distants = connus
        var changement = false
        let bloque: (String) -> Bool = { [supprimes = coffre.exercicesSupprimes] id in table == "exercices_perso_musculation" && supprimes.contains(id) }
        let tombes = coffre.tombes[table] ?? [:]
        var tombesDistantes: [String: Double] = [:]
        let versionDe: (JSONValeur) -> Double = { $0["maj"]?.nombreOuZero ?? 0 }

        for r in recues {
            if bloque(r.cle) { continue }
            let m = r.maj
            distants[r.cle] = m
            connus[r.cle] = m
            let supprime = r.donnees.objet?["supprime"]?.estVraiJS ?? false
            let donnees: JSONValeur? = supprime ? r.donnees : Depot.reparer(table, r.donnees)
            let i = locale.firstIndex { $0["id"] == .texte(r.cle) }
            // Marque de suppression venue du serveur : la copie locale est retirée (sauf modifiée ici après).
            if supprime {
                tombesDistantes[r.cle] = m
                if let i = i, versionDe(locale[i]) <= m {
                    locale.remove(at: i)
                    changement = true
                }
                continue
            }
            // Supprimé ici après cette version distante : la marque part plus bas.
            if let t = tombes[r.cle], t != 0, t >= m {
                if let i = i {
                    locale.remove(at: i)
                    changement = true
                }
                continue
            }
            let mLocal = i.map { versionDe(locale[$0]) } ?? -1
            if let d = donnees, m > mLocal {
                var o = d.objet ?? [:]
                o["id"] = .texte(r.cle)
                o["maj"] = .nombre(m)
                if let i = i { locale[i] = .objet(o) } else { locale.append(.objet(o)) }
                changement = true
            }
        }
        poser(table, locale)

        var aPousser: [Ligne] = []
        for x in locale {
            guard let id = x["id"]?.texte else { continue }
            let m = versionDe(x)
            if bloque(id) { continue }
            if let t = tombes[id], t != 0, t >= m { continue }
            if let d = distants[id], !(m > d) { continue }
            aPousser.append(Ligne(cle: id, donnees: x, maj: m != 0 ? m : 1))
        }
        // Marques locales à envoyer (sauf si le serveur a déjà la même ou plus récente).
        for id in tombes.keys.sorted() {
            guard let t = tombes[id] else { continue }
            if let d = tombesDistantes[id], d >= t { continue }
            aPousser.append(Ligne(cle: id, donnees: Depot.marqueDeSuppression(table, id), maj: t))
        }
        var debut = 0
        while debut < aPousser.count {
            let lot = Array(aPousser[debut..<min(debut + Depot.tailleLot, aPousser.count)])
            debut += Depot.tailleLot
            try await serveur.ecrireCollection(table, lot)
            try exiger()
            for l in lot {
                connus[l.cle] = l.maj
                curseur = max(curseur, l.maj)
            }
        }
        etat.curseurs[table] = curseur
        etat.connus[table] = connus
        // Seules les marques parties sont retirées, de celles qui restent maintenant : une suppression faite pendant
        // l'envoi reste en attente.
        var restantes = coffre.tombes[table] ?? [:]
        for (id, t) in tombes where restantes[id] == t { restantes[id] = nil }
        coffre.tombes[table] = restantes
        return changement
    }

    /// Une ligne mal formée est réparée avant d'entrer ; `nil` quand il n'y a rien à en tirer.
    static func reparer(_ table: String, _ v: JSONValeur) -> JSONValeur? {
        switch table {
        case "programmes_musculation": return Assainir.programme(v)
        case "seances_musculation": return Assainir.seance(v)
        default: return v.estObjetSimple ? v : nil
        }
    }

    /// Le contenu d'une marque de suppression : lisible par une ancienne version de l'appli (un élément vide).
    static func marqueDeSuppression(_ table: String, _ id: String) -> JSONValeur {
        switch table {
        case "seances_musculation": return ["id": .texte(id), "supprime": true, "date": "1970-01-01", "exercices": []]
        case "exercices_perso_musculation": return ["id": .texte(id), "supprime": true, "nom": "(supprimé)", "groupe": "autres", "materiel": "autre", "perso": true]
        default: return ["id": .texte(id), "supprime": true, "nom": "(supprimé)", "exercices": []]
        }
    }

    /// L'historique retrié par date de séance (puis heure de fin), la plus récente en tête. Le tri garde l'ordre des
    /// séances à égalité.
    private func trierSeances() {
        func date(_ s: JSONValeur) -> String {
            guard let d = s["date"], d.estVraiJS else { return "" }
            return d.chaineJS
        }
        func fin(_ s: JSONValeur) -> Double {
            let f = s["fin"]?.nombreOuZero ?? 0
            return f != 0 ? f : (s["maj"]?.nombreOuZero ?? 0)
        }
        coffre.seances = coffre.seances.enumerated().sorted { a, b in
            let da = date(a.element), db = date(b.element)
            if da != db { return db.utf16.lexicographicallyPrecedes(da.utf16) }
            let fa = fin(a.element), fb = fin(b.element)
            if fa != fb { return fa > fb }
            return a.offset < b.offset
        }.map(\.element)
    }
}
