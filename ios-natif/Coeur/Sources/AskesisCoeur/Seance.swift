import Foundation

/// La séance en cours, telle que l'appli web la garde (`musculationSessionActive`) : un programme (ou aucun), l'heure
/// de début, les notes, et les exercices avec leurs séries. Elle reste sur l'appareil : seule la séance terminée part
/// au serveur.
public struct SeanceEnCours: Equatable, Sendable {
    public struct Exercice: Equatable, Sendable, Identifiable {
        /// Un repère propre à cet appareil, le temps de la séance : jamais écrit.
        public let id: Int
        /// `exerciceId`, `nom`, `supersetSuivant`, `replie`, `plage`, `tempo`, `repos`, `notes`…
        public var champs: [String: JSONValeur]
        /// `poids`, `reps`, `fait`, `technique`, et selon le cas `rir`, `record`, `chrono`, `paliers`.
        public var series: [[String: JSONValeur]]

        public var json: JSONValeur {
            var o = champs
            o["series"] = .liste(series.map { .objet($0) })
            return .objet(o)
        }

        public var exerciceId: JSONValeur? { champs["exerciceId"] }
        public var replie: Bool { MathJS.vrai(champs["replie"]) }
        public var lie: Bool { MathJS.vrai(champs["supersetSuivant"]) }
        public var faites: Int { series.filter { MathJS.vrai($0["fait"]) }.count }
        /// La série à faire : la première qui n'est pas cochée.
        public var courante: Int? { series.firstIndex { !MathJS.vrai($0["fait"]) } }
    }

    /// Un repère propre à cet appareil : une autre séance a un autre repère.
    public let id: Int
    /// `programmeId`, `programmeNom`, `debut`, `notes`, `tempsMort`, `derniereAction`.
    public var champs: [String: JSONValeur]
    public var exercices: [Exercice]

    public var json: JSONValeur {
        var o = champs
        o["exercices"] = .liste(exercices.map(\.json))
        return .objet(o)
    }

    public var nom: String { MathJS.vrai(champs["programmeNom"]) ? (champs["programmeNom"]?.chaineJS ?? "Séance libre") : "Séance libre" }
    public var seriesFaites: Int { exercices.reduce(0) { $0 + $1.faites } }
    public var seriesEnTout: Int { exercices.reduce(0) { $0 + $1.series.count } }

    static func exercice(_ v: JSONValeur, id: Int) -> Exercice {
        var o = v.objet ?? [:]
        let series = (o["series"]?.liste ?? []).compactMap(\.objet)
        o["series"] = nil
        return Exercice(id: id, champs: o, series: series)
    }

    init(id: Int, champs: [String: JSONValeur], exercices: [Exercice]) {
        self.id = id
        self.champs = champs
        self.exercices = exercices
    }

    /// Une séance relue de l'appareil (`assainirSessionActive`) : rien à en tirer sans liste d'exercices.
    init?(json: JSONValeur?, id: Int, maintenant: Double, jeton: () -> Int) {
        guard var o = json?.objet, o["exercices"]?.liste != nil else { return nil }
        let exercices = Assainir.exercicesSeance(o["exercices"]).map { SeanceEnCours.exercice($0, id: jeton()) }
        o["exercices"] = nil
        if !(MathJS.nombre(o["debut"]) > 0) { o["debut"] = .nombre(maintenant) }
        self.init(id: id, champs: o, exercices: exercices)
    }

    // MARK: Le temps d'entraînement

    public static let inactiviteMs = 30.0 * 60000, graceMs = 10.0 * 60000, dureeMaxMs = 3.0 * 3600000

    /// Le temps mort d'une séance oubliée (`tempsMortSeance`) : plus de 30 min sans rien toucher ne comptent pas comme
    /// de l'entraînement, sauf les 10 min qui suivent la dernière action.
    public func tempsMort(_ maintenant: Double) -> Double {
        let derniere = MathJS.nombre(champs["derniereAction"], ou: 0)
        return MathJS.nombre(champs["tempsMort"], ou: 0) + (derniere != 0 && maintenant - derniere > SeanceEnCours.inactiviteMs ? maintenant - derniere - SeanceEnCours.graceMs : 0)
    }

    /// Le temps d'entraînement, en millisecondes (`tempsActifSeance`) : le temps écoulé depuis le début, sans les temps
    /// morts. C'est ce qu'affiche le chrono.
    public func tempsActif(_ maintenant: Double) -> Double {
        MathJS.max(0, maintenant - MathJS.nombre(champs["debut"], ou: maintenant) - tempsMort(maintenant))
    }

    /// La durée retenue à la fin (`dureeSeanceEnCours`) : jamais plus de 3 h.
    public func duree(_ maintenant: Double) -> Double { MathJS.min(SeanceEnCours.dureeMaxMs, tempsActif(maintenant)) }

    /// Le chrono de la séance : « 12:05 », « 1:02:30 ».
    public static func chrono(_ ms: Double) -> String {
        let sec = Int((ms / 1000).rounded(.down))
        let h = sec / 3600, m = sec / 60 % 60, s = sec % 60
        func deux(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return h != 0 ? "\(h):\(deux(m)):\(deux(s))" : "\(m):\(deux(s))"
    }
}

extension Depot {
    /// Les exercices fusionnés de la bibliothèque (`appliquerRedirectionsExercices`) : les programmes, les séances
    /// passées et la séance en cours passent sur l'exercice gardé. Rien n'est supprimé : les séries, les charges et
    /// les dates restent les mêmes, seul l'exercice change — et ce qui a changé repart au serveur.
    @discardableResult
    public func appliquerRedirections(_ biblio: Bibliotheque) -> Bool {
        if biblio.redirections.isEmpty && biblio.supprimes.isEmpty { return false }
        let t = maintenant()
        /// Les exercices d'un programme ou d'une séance, réécrits ; `nil` si rien n'a changé.
        func rediriger(_ element: JSONValeur) -> [JSONValeur]? {
            guard let liste = element["exercices"]?.liste else { return nil }
            var change = false
            let neufs: [JSONValeur] = liste.map { e in
                guard var o = e.objet, let id = o["exerciceId"]?.texte, case let cible = biblio.cible(id), cible != id else { return e }
                o["exerciceId"] = .texte(cible)
                if o["nom"] != nil, let exo = biblio.exercices.first(where: { $0.id == cible }) { o["nom"] = .texte(exo.nom) }
                change = true
                return .objet(o)
            }
            return change ? neufs : nil
        }
        var touche = false
        for table in ["programmes_musculation", "seances_musculation"] {
            let liste = table == "programmes_musculation" ? coffre.programmes : coffre.seances
            let neufs: [JSONValeur] = liste.map { x in
                guard let exos = rediriger(x), var o = x.objet else { return x }
                o["exercices"] = .liste(exos)
                o["maj"] = .nombre(t)
                return .objet(o)
            }
            if neufs != liste {
                modifierCollection(table) { $0 = neufs }
                touche = true
            }
        }
        if let s = coffre.seanceEnCours, let exos = rediriger(s), var o = s.objet {
            o["exercices"] = .liste(exos)
            garderSeance(.objet(o), repos: coffre.reposEnCours)
            touche = true
        }
        if retirerDeLaBibliotheque(biblio.supprimes) { touche = true }
        return touche
    }
}

/// Les dates dites en français, comme l'appli web les écrit.
public enum DatesFr {
    static let joursCourts = ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
    static let moisCourts = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
    static let mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

    private static func parties(_ jour: String) -> (semaine: Int, j: Int, m: Int, a: Int)? {
        guard let n = Jours.numero(jour), let w = Calculs.jourSemaine(jour) else { return nil }
        let (a, m, j) = Jours.civil(n)
        return (w, j, m, a)
    }

    /// « Aujourd'hui », « Hier », sinon « lun. 7 déc. » (`formatDateDisplay`).
    public static func proche(_ jour: String, aujourdHui: String) -> String {
        if jour == aujourdHui { return "Aujourd'hui" }
        if jour == Jours.decaler(aujourdHui, -1) { return "Hier" }
        guard let p = parties(jour) else { return "Invalid Date" }
        return "\(joursCourts[p.semaine]) \(p.j) \(moisCourts[p.m - 1])"
    }

    /// « lun. 7 décembre 2026 » (`dateLongueSeance`).
    public static func longue(_ jour: String) -> String {
        guard let p = parties(jour) else { return jour }
        return "\(joursCourts[p.semaine]) \(p.j) \(mois[p.m - 1]) \(p.a)"
    }

    /// « 7 déc. 2026 » ; rien pour un jour qui n'en est pas un.
    public static func courte(_ jour: String) -> String {
        guard let p = parties(jour) else { return "" }
        return "\(p.j) \(moisCourts[p.m - 1]) \(p.a)"
    }

    /// « 7 déc. ».
    public static func jourCourt(_ jour: String) -> String {
        guard let p = parties(jour) else { return "Invalid Date" }
        return "\(p.j) \(moisCourts[p.m - 1])"
    }

    /// « 7 décembre ».
    public static func jourEtMois(_ jour: String) -> String {
        guard let p = parties(jour) else { return jour }
        return "\(p.j) \(mois[p.m - 1])"
    }

    /// Une de ces dates après « le », dans une phrase : « le 1er févr. », d'un seul tenant. L'appli web écrit « le 1 févr. ».
    public static func apresLe(_ date: String) -> String {
        guard Regles.natives else { return date }
        var mots = date.components(separatedBy: " ")
        if let i = mots.prefix(2).firstIndex(of: "1") { mots[i] = "1er" }
        return mots.joined(separator: "\u{a0}")
    }

    /// L'heure d'un instant (millisecondes), au fuseau donné : « 17:30 » (`heureSeance`). Rien sans instant.
    public static func heure(_ ms: JSONValeur?, fuseau: TimeZone) -> String {
        guard MathJS.vrai(ms), let t = ms?.nombreJS, t.isFinite, abs(t) <= 8.64e15 else { return "" }
        return heure(t, fuseau: fuseau)
    }

    public static func heure(_ ms: Double, fuseau: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        let x = c.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms.rounded(.towardZero) / 1000))
        func deux(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return deux(x.hour ?? 0) + ":" + deux(x.minute ?? 0)
    }

    /// Le jour d'un instant (millisecondes), au fuseau donné (`dateEnChaine(new Date(ms))`).
    public static func jour(_ ms: Double, fuseau: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        return Jours.jour(Date(timeIntervalSince1970: ms.rounded(.towardZero) / 1000), calendrier: c)
    }
}

/// La séance de musculation en train de se faire, et tout ce qu'on peut y faire — geste pour geste comme dans
/// l'appli web : les mêmes séries, les mêmes records, la même séance rangée dans l'historique à la fin.
@MainActor
public final class Entrainement {
    public enum Champ: String, Sendable { case poids, reps }

    /// Ce qu'un toucher sur la coche d'une série a donné.
    public enum SuiteCoche: Equatable, Sendable {
        case rien
        /// Charge ou répétitions hors norme : à demander avant de cocher (« Valider la série » / « Corriger »).
        case question(String, exercice: Int)
        /// La série est cochée ou décochée ; le record à fêter ; l'exercice qui vient de s'ouvrir.
        case faite(record: Fete?, suivant: Int?)
    }

    public struct Fete: Equatable, Sendable {
        public let titre: String
        public let detail: String
    }

    /// Ce qu'on vient de retirer, et qu'on peut encore remettre.
    public struct Annulation: Equatable, Sendable {
        public let message: String
        let seance: Int
        let quoi: Quoi
        enum Quoi: Equatable, Sendable {
            case serie(exercice: Int, rang: Int, serie: [String: JSONValeur])
            case exercice(SeanceEnCours.Exercice, rang: Int, precedent: Int?, lien: JSONValeur?)
        }
        /// Les minuteurs de repos partis avec ce qu'on a retiré : le rang de la série → l'instant où elle a été cochée.
        var repos: [Int: Double] = [:]
    }

    /// La fin d'une séance.
    public enum SuiteFin: Equatable, Sendable {
        case rien
        /// Aucune série cochée : à demander avant de terminer (« Terminer »).
        case question(String)
        case terminee(Bilan)
    }

    /// Le récapitulatif de la séance qui vient de finir (`recapSeanceHTML`).
    public struct Bilan: Equatable, Sendable {
        public struct Record: Equatable, Sendable {
            public let nom: String
            public let texte: String
        }
        public let titre: String
        /// « 4 250 » et « kg soulevés », ou « 12,4 » et « t soulevés ».
        public let tonnage: String
        public let unite: String
        /// « ▲ 12 % vs la dernière fois », face à la dernière séance du même programme.
        public let ecart: String?
        public let hausse: Bool
        /// « 52 » (minutes), ou « < 1 ».
        public let duree: String
        public let series: Int
        public let records: [Record]
        /// Les groupes musculaires travaillés.
        public let groupes: [String]
        /// Une séance sans programme : on peut en faire un programme.
        public let libre: Bool
        /// La séance telle qu'elle est rangée dans l'historique.
        public let entree: JSONValeur

        public var libelleSeries: String { series > 1 ? "séries" : "série" }
        public var libelleRecords: String { records.count > 1 ? "records" : "record" }
        public var titreRecords: String { records.count > 1 ? "Battus" : "Battu" }
    }

    /// Une séance laissée en plan : ce qu'on demande au retour (`proposerFinSeanceOubliee`).
    public struct Oubli: Equatable, Sendable {
        public let question: String
        public let ok: String
        public let refus: String
        /// « Terminer » range la séance ; sinon « Abandonner » l'efface.
        public let termine: Bool
    }

    public static let chargeSerieMax = 400.0, repsSerieMax = 100.0, dureeSerieMax = 7200.0
    public static let reposApresFinSec = 120.0

    public let depot: Depot
    /// Le fuseau de l'appareil : pour ranger la séance au jour où elle a commencé.
    public var fuseau: TimeZone = .current

    public private(set) var seance: SeanceEnCours?
    /// Les minuteurs de repos en cours : « exercice_série » → l'instant où la série a été cochée.
    public private(set) var repos: [String: Double] = [:]
    /// Les séries en dégressif dont les paliers sont dépliés.
    public private(set) var paliersOuverts: Set<String> = []
    /// La série dont on demande les répétitions en réserve.
    public private(set) var rirDemande: (ei: Int, si: Int)?
    /// Le programme en cours de création ou de modification (voir Programmes.swift).
    public internal(set) var edition: EditionProgramme? {
        didSet { if oldValue?.jeton != edition?.jeton { editionDepart = edition?.json } }
    }
    private var editionDepart: JSONValeur?
    /// Le programme ouvert dans l'éditeur a changé depuis son ouverture (son nom, à part, est encore dans son champ).
    public var editionModifiee: Bool { edition?.json != editionDepart }
    var reposSignales: Set<String> = []
    /// L'app est prévenue quand la séance change (pour la publier à mes gymbros) et quand elle se termine ou est abandonnée.
    public var apresChangement: (() -> Void)?
    public var apresFin: ((_ terminee: Bool, _ seance: SeanceEnCours, _ repos: [String: Double]) -> Void)?
    private var oubliVu = 0.0
    private var compteur = 0
    private var ecrit: JSONValeur?
    private var biblioGardee: (perso: [JSONValeur], communaute: [JSONValeur], corrections: [JSONValeur], biblio: Bibliotheque)?

    public init(depot: Depot) {
        self.depot = depot
        relire()
    }

    func jeton() -> Int {
        compteur += 1
        return compteur
    }

    private var maintenant: Double { depot.maintenant() }

    /// Le carnet du compte, tel qu'il est maintenant.
    public var carnet: Carnet {
        let c = depot.coffre
        if biblioGardee == nil || biblioGardee!.perso != c.exercicesPerso || biblioGardee!.communaute != c.communaute || biblioGardee!.corrections != c.corrections {
            biblioGardee = (c.exercicesPerso, c.communaute, c.corrections, Bibliotheque(perso: c.exercicesPerso, communaute: c.communaute, corrections: c.corrections))
        }
        return Carnet(coffre: c, biblio: biblioGardee!.biblio)
    }

    // MARK: Garder, relire

    /// Relit la séance gardée sur l'appareil si elle a changé sans passer par ici (autre compte, données relues).
    public func relire() {
        let gardee = depot.coffre.seanceEnCours
        if gardee == ecrit && (seance != nil) == (gardee != nil) { return }
        let t = maintenant
        seance = SeanceEnCours(json: gardee, id: jeton(), maintenant: t, jeton: jeton)
        ecrit = gardee
        paliersOuverts = []
        rirDemande = nil
        reposSignales = []
        // Les minuteurs de repos suivent la séance sur l'appareil (`reprendreRepos`) : seulement ceux d'une série cochée.
        repos = [:]
        guard let s = seance else { return }
        for (clef, debut) in depot.coffre.reposEnCours {
            guard let (ei, si) = Entrainement.position(clef), debut > 0, debut <= t, s.exercices.indices.contains(ei), s.exercices[ei].series.indices.contains(si),
                  MathJS.vrai(s.exercices[ei].series[si]["fait"]) else { continue }
            repos[clef] = debut
            // Repos déjà terminé pendant l'absence : affiché « Go ! », sans sonner au retour.
            if t - debut >= reposCible(ei) * 1000 { reposSignales.insert(clef) }
        }
    }

    static func position(_ clef: String) -> (Int, Int)? {
        let p = clef.split(separator: "_", omittingEmptySubsequences: false)
        guard p.count == 2, let e = Int(p[0]), let s = Int(p[1]), e >= 0, s >= 0, p[0].allSatisfy(\.isASCII), p[1].allSatisfy(\.isASCII) else { return nil }
        return (e, s)
    }

    /// Garde la séance (`sauvegarderSessionActive`) : l'action est notée, pour ne pas compter le temps passé sans
    /// rien toucher.
    private func garder(noter: Bool = true) {
        if noter, var s = seance {
            let t = maintenant
            s.champs["tempsMort"] = .nombre(s.tempsMort(t))
            s.champs["derniereAction"] = .nombre(t)
            seance = s
        }
        ecrire()
    }

    private func ecrire() {
        let json = seance?.json
        ecrit = json
        depot.garderSeance(json, repos: seance == nil ? [:] : repos)
        apresChangement?()
    }

    private func serie(_ ei: Int, _ si: Int) -> [String: JSONValeur]? {
        guard let s = seance, s.exercices.indices.contains(ei), s.exercices[ei].series.indices.contains(si) else { return nil }
        return s.exercices[ei].series[si]
    }

    private func exercice(_ ei: Int) -> SeanceEnCours.Exercice? {
        guard let s = seance, s.exercices.indices.contains(ei) else { return nil }
        return s.exercices[ei]
    }

    // MARK: Démarrer

    /// La question à poser avant de démarrer une séance quand une autre est en cours.
    public var questionDejaEnCours: String? {
        guard let s = seance else { return nil }
        return "Une séance (" + (MathJS.vrai(s.champs["programmeNom"]) ? s.champs["programmeNom"]!.chaineJS : "séance libre") + ") est déjà en cours. L’abandonner pour démarrer celle-ci ?"
    }

    /// Démarre la séance d'un programme (`demarrerSeance`). Faux si le programme n'existe pas.
    @discardableResult
    public func demarrer(programme id: String) -> Bool {
        let c = carnet
        guard let programme = c.programmes.first(where: { $0["id"] == .texte(id) }) else { return false }
        var champs: [String: JSONValeur] = ["debut": .nombre(maintenant), "notes": ""]
        if let pid = programme["id"] { champs["programmeId"] = pid }
        if let nom = programme["nom"] { champs["programmeNom"] = nom }
        poser(SeanceEnCours(id: jeton(), champs: champs, exercices: c.exercicesDeSeance(programme).map { SeanceEnCours.exercice($0, id: jeton()) }))
        return true
    }

    /// Démarre la séance d'un gymbro qu'on rejoint (`rejoindreDuo`) : mêmes exercices, même ordre, même nombre de séries ; les charges
    /// sont les miennes (la dernière fois sur chaque exercice, comme un programme).
    public func demarrerDuo(nom: String, exercices: [ExoDuo], duo: DuoEnCours) {
        let c = carnet
        let programme: JSONValeur = ["exercices": .liste(exercices.map { e in
            ["exerciceId": .texte(e.id), "series": .liste((0..<e.n).map { _ in ["poids": .nul, "reps": .nul] }), "supersetSuivant": .bool(e.ss)]
        })]
        let faits = c.exercicesDeSeance(programme).enumerated().map { i, v -> SeanceEnCours.Exercice in
            var x = SeanceEnCours.exercice(v, id: jeton())
            if i < exercices.count {
                if c.trouver(x.exerciceId) == nil { x.champs["nom"] = .texte(exercices[i].nom) }
                if x.series.count > exercices[i].n { x.series = Array(x.series.prefix(exercices[i].n)) }
            }
            return x
        }
        poser(SeanceEnCours(id: jeton(), champs: ["programmeId": .nul, "programmeNom": .texte(nom), "debut": .nombre(maintenant), "notes": "", "duo": duo.json], exercices: faits))
    }

    /// Le duo de la séance en cours (invitation envoyée, séance à deux, refusée…), ou rien : gardé dans la séance, sur l'appareil.
    public func definirDuo(_ duo: DuoEnCours?) {
        guard seance != nil else { return }
        if let duo { seance!.champs["duo"] = duo.json } else { seance!.champs["duo"] = nil }
        garder(noter: false)
    }

    /// Le duo de la séance en cours.
    public var duo: DuoEnCours? { DuoEnCours(json: seance?.champs["duo"]) }

    /// Démarre une séance vide (`demarrerSeanceLibre`).
    public func demarrerLibre() {
        poser(SeanceEnCours(id: jeton(), champs: ["programmeId": .nul, "programmeNom": .nul, "debut": .nombre(maintenant), "notes": ""], exercices: []))
    }

    private func poser(_ s: SeanceEnCours?) {
        seance = s
        repos = [:]
        paliersOuverts = []
        rirDemande = nil
        garder()
    }

    // MARK: Les séries

    /// La valeur dont part la saisie d'une série (`valeurDepartSerie`) : la sienne, sinon celle de la série d'avant,
    /// sinon celle de la dernière séance, sinon le bas de la plage visée (30 s pour une tenue jamais faite).
    public func depart(_ ei: Int, _ si: Int, _ champ: Champ) -> Double {
        guard let exo = exercice(ei), exo.series.indices.contains(si) else { return 0 }
        let c = champ.rawValue
        if !Series.vide(exo.series[si][c]) { return MathJS.nombre(exo.series[si][c]) }
        if let avant = exo.series[..<si].reversed().first(where: { !Series.vide($0[c]) }) { return MathJS.nombre(avant[c]) }
        let carnet = carnet
        if let prec = carnet.dernierePerf(exo.exerciceId), let ref = si < prec.series.count ? prec.series[si] : prec.series.last, let v = ref[c], !v.estNul { return v.nombreJS }
        if champ == .reps {
            if let plage = Series.plage(exo.champs["plage"]) { return plage.min }
            // Une tenue jamais faite : 30 secondes pour commencer.
            if Mesure(carnet.trouver(exo.exerciceId)).temps { return 30 }
        }
        return 0
    }

    private func ecrireValeur(_ v: Double) -> JSONValeur { v.isNaN ? .nul : .nombre(v) }

    /// Change la charge ou les répétitions d'une série (`modifierSerieSession`) ; `nil` vide le champ.
    public func modifier(_ ei: Int, _ si: Int, _ champ: Champ, _ valeur: Double?) {
        guard serie(ei, si) != nil else { return }
        seance!.exercices[ei].series[si][champ.rawValue] = valeur.map(ecrireValeur) ?? .nul
        garder()
    }

    /// Une valeur tapée dans le pavé (`saisirPaveSerie`) : virgule ou point ; vide ou illisible, le champ est vidé (la
    /// saisie repart de la série d'avant, de la dernière séance). Une tenue se tape aussi « 1:30 ».
    public func saisir(_ ei: Int, _ si: Int, _ champ: Champ, _ texte: String) {
        guard let exo = exercice(ei) else { return }
        let rogne = Repas.rogner(texte)
        let duree = champ == .reps && Mesure(carnet.trouver(exo.exerciceId)).temps ? Series.lireDuree(texte) : nil
        var v = duree ?? .nan
        if duree == nil {
            var t = rogne
            if let virgule = t.firstIndex(of: ",") { t.replaceSubrange(virgule...virgule, with: ".") }
            v = JSONValeur.nombreDepuisTexte(t)
        }
        modifier(ei, si, champ, rogne.isEmpty || !v.isFinite ? nil : MathJS.max(0, v))
    }

    /// Les boutons − et + du pavé (`ajusterSerieSession`).
    public func ajuster(_ ei: Int, _ si: Int, _ champ: Champ, _ delta: Double) {
        guard serie(ei, si) != nil else { return }
        let v = MathJS.max(0, MathJS.arrondi((depart(ei, si, champ) + delta) * 100) / 100)
        seance!.exercices[ei].series[si][champ.rawValue] = ecrireValeur(v)
        garder()
    }

    /// « Valider la série » (`validerPaveSerie`) : les valeurs affichées deviennent celles de la série, puis elle est cochée.
    @discardableResult
    public func valider(_ ei: Int, _ si: Int) -> SuiteCoche {
        guard serie(ei, si) != nil else { return .rien }
        arreterChrono(ei, si)
        for champ in [Champ.poids, .reps] where Series.vide(seance!.exercices[ei].series[si][champ.rawValue]) {
            seance!.exercices[ei].series[si][champ.rawValue] = ecrireValeur(depart(ei, si, champ))
        }
        return basculer(ei, si)
    }

    /// Coche ou décoche une série (`basculerSerieSession`).
    /// - Parameter verifie: la question « c'est inhabituel » a déjà été posée et acceptée.
    @discardableResult
    public func basculer(_ ei: Int, _ si: Int, verifie: Bool = false) -> SuiteCoche {
        guard var set = serie(ei, si), let exo = exercice(ei) else { return .rien }
        let carnet = carnet
        let complet = carnet.trouver(exo.exerciceId), mesure = Mesure(complet)
        // Charge ou répétitions hors norme (zéro de trop) : on demande avant de cocher, une seule fois par exercice et par séance.
        if !MathJS.vrai(set["fait"]) && !verifie && !MathJS.vrai(exo.champs["horsNormeOk"]) {
            let p = MathJS.nombre(set["poids"], ou: 0), r = MathJS.nombre(set["reps"], ou: 0)
            if p > Entrainement.chargeSerieMax || r > (mesure.temps ? Entrainement.dureeSerieMax : Entrainement.repsSerieMax) {
                let quoi = p > Entrainement.chargeSerieMax ? JSONValeur.nombreFr(p) + " kg" : mesure.temps ? Series.texteDuree(r) : JSONValeur.nombreFr(r, decimales: 0) + " répétitions"
                ecrire()
                return .question(quoi + " sur cette série, c'est inhabituel. Faute de frappe ?", exercice: exo.id)
            }
        }
        let fait = !MathJS.vrai(set["fait"])
        set["fait"] = .bool(fait)
        // L'instant où elle a été cochée : la suite de la séance part de la dernière (`serieAFaire`). Jamais gardé une fois finie.
        if Regles.natives { set["faitA"] = fait ? .nombre(maintenant) : nil }
        set["chrono"] = nil
        let clef = "\(ei)_\(si)"
        // RIR : demandé pour une série de travail tout juste cochée ; la demande précédente (sans réponse) disparaît.
        if fait && set["technique"] != .texte("echauffement") && !mesure.temps && carnet.rirDemande { rirDemande = (ei, si) } else if let d = rirDemande, d.ei == ei, d.si == si { rirDemande = nil }
        // Record : meilleure valeur de la série, comparée à tout l'historique et aux autres séries de la séance.
        set["record"] = nil
        var fete: Fete?
        if fait && set["technique"] != .texte("echauffement") {
            let v = Series.valeur(complet, poids: set["poids"], reps: set["reps"])
            let avant = carnet.meilleur(exo.exerciceId)
            let dejaAujourdHui = seance!.exercices.enumerated().contains { x, autre in
                autre.exerciceId == exo.exerciceId && autre.series.enumerated().contains { z, s in
                    !(x == ei && z == si) && MathJS.vrai(s["fait"]) && Series.valeur(complet, poids: s["poids"], reps: s["reps"]) >= v
                }
            }
            if let avant, v > avant.valeur, !dejaAujourdHui {
                set["record"] = true
                let nomExo = complet.map { $0.nom.isEmpty ? nil : $0.nom } ?? "Exercice"
                let nom = nomExo ?? (exo.champs["nom"]?.chaineJS ?? "undefined")
                let detail = mesure.aPart ? Series.texte(complet, poids: set["poids"], reps: set["reps"])
                    : "\(JSONValeur.nombreFr(MathJS.nombre(set["poids"]))) kg × \(MathJS.cle(set["reps"]))"
                fete = Fete(titre: "Nouveau record !", detail: "\(nom) · \(detail)")
            }
        }
        seance!.exercices[ei].series[si] = set
        if fait {
            reposSignales.remove(clef)
            if Regles.natives {
                // On ne se repose que d'une série à la fois, la dernière ; et rien entre deux exercices d'un superset.
                reposSignales = []
                repos = enchaineSansRepos(ei, si) ? [:] : [clef: maintenant]
            } else {
                repos[clef] = maintenant
                // Cocher une série vaut « je commence cette série » : le repos qui la précédait est fini.
                repos["\(ei)_\(si - 1)"] = nil
            }
        } else {
            repos[clef] = nil
        }
        let suivant = fait ? enchainer(ei) : nil
        garder()
        return .faite(record: fete, suivant: suivant)
    }

    /// La réponse à la question « c'est inhabituel » : « Valider la série » coche la série, si l'exercice est toujours là.
    @discardableResult
    public func confirmerInhabituel(_ ei: Int, _ si: Int, exercice: Int) -> SuiteCoche {
        guard let exo = self.exercice(ei), exo.id == exercice else { return .rien }
        seance!.exercices[ei].champs["horsNormeOk"] = true
        return basculer(ei, si, verifie: true)
    }

    /// Le bloc (exercice seul ou superset) de l'exercice vient d'être terminé : il se replie et le prochain bloc pas
    /// encore fini s'ouvre (`enchainerExerciceSession`). Rend le rang du premier exercice ouvert.
    private func enchainer(_ ei: Int) -> Int? {
        guard let s = seance else { return nil }
        let blocs = Carnet.blocs(s.exercices.map(\.lie))
        guard let k = blocs.firstIndex(where: { $0.contains(ei) }) else { return nil }
        func fini(_ b: [Int]) -> Bool { b.allSatisfy { !s.exercices[$0].series.isEmpty && s.exercices[$0].series.allSatisfy { MathJS.vrai($0["fait"]) } } }
        if !fini(blocs[k]) { return nil }
        for i in blocs[k] { seance!.exercices[i].champs["replie"] = true }
        guard let suite = (blocs[(k + 1)...] + blocs[..<k]).first(where: { !fini($0) }) else { return nil }
        for i in suite { seance!.exercices[i].champs["replie"] = false }
        return suite.first
    }

    /// Ajoute une série, sur le modèle de la dernière (`ajouterSerieSession`).
    public func ajouterSerie(_ ei: Int) {
        guard let exo = exercice(ei) else { return }
        let derniere = exo.series.last
        var s: [String: JSONValeur] = ["fait": false, "technique": .nul]
        if let d = derniere {
            if let p = d["poids"] { s["poids"] = p }
            if let r = d["reps"] { s["reps"] = r }
        } else {
            s["poids"] = .nul
            s["reps"] = .nul
        }
        seance!.exercices[ei].series.append(s)
        garder()
    }

    /// Supprime une série (`retirerSerieSession`) — jamais la dernière qui reste. Rend de quoi la remettre.
    @discardableResult
    public func retirerSerie(_ ei: Int, _ si: Int) -> Annulation? {
        rirDemande = nil
        guard let s = seance, let exo = exercice(ei), exo.series.count > 1, exo.series.indices.contains(si) else { return nil }
        let partis = reposDe(ei).filter { $0.key == si }
        let retiree = seance!.exercices[ei].series.remove(at: si)
        reindexerApresSerie(ei, si)
        garder()
        return Annulation(message: "Série supprimée", seance: s.id, quoi: .serie(exercice: exo.id, rang: si, serie: retiree), repos: partis)
    }

    /// Retire un exercice de la séance (`retirerExerciceSession`). Rend de quoi le remettre.
    @discardableResult
    public func retirerExercice(_ ei: Int) -> Annulation? {
        guard let s = seance, let exo = exercice(ei) else { return nil }
        let carnet = carnet
        let nom = carnet.trouver(exo.exerciceId)?.nom ?? (exo.champs["nom"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "")
        rirDemande = nil
        let partis = reposDe(ei)
        seance!.exercices.remove(at: ei)
        reindexerApresExercice(ei)
        // C'est l'exercice qui précédait celui qu'on retire qui perd son lien de superset.
        var precedent: Int?, lien: JSONValeur?
        if ei >= 1 {
            precedent = seance!.exercices[ei - 1].id
            lien = seance!.exercices[ei - 1].champs["supersetSuivant"]
            seance!.exercices[ei - 1].champs["supersetSuivant"] = false
        }
        garder()
        return Annulation(message: (nom.isEmpty ? "Exercice" : nom) + " retiré de la séance", seance: s.id, quoi: .exercice(exo, rang: ei, precedent: precedent, lien: lien), repos: partis)
    }

    /// Remet ce qui vient d'être retiré — si c'est toujours la même séance.
    /// - Parameter recaler: les minuteurs de repos, les paliers dépliés et la demande de RIR reculent d'un cran avec leur
    ///   série, et le repos parti avec elle revient. L'appli web ne le fait pas (le repos d'un exercice passait alors au
    ///   suivant) : l'app le demande, les tests de comparaison avec le site non.
    public func annuler(_ a: Annulation, recaler: Bool = false) {
        guard let s = seance, s.id == a.seance else { return }
        switch a.quoi {
        case .serie(let exercice, let rang, let serie):
            if let ei = s.exercices.firstIndex(where: { $0.id == exercice }) {
                let si = min(rang, seance!.exercices[ei].series.count)
                seance!.exercices[ei].series.insert(serie, at: si)
                if recaler {
                    glisserPositions { e, s in e == ei && s >= si ? (e, s + 1) : (e, s) }
                    for debut in a.repos.values { repos["\(ei)_\(si)"] = debut }
                }
            }
        case .exercice(let exo, let rang, let precedent, let lien):
            let ei = min(rang, seance!.exercices.count)
            seance!.exercices.insert(exo, at: ei)
            if recaler {
                glisserPositions { e, s in e >= ei ? (e + 1, s) : (e, s) }
                for (si, debut) in a.repos { repos["\(ei)_\(si)"] = debut }
            }
            if let precedent, let i = seance!.exercices.firstIndex(where: { $0.id == precedent }) { seance!.exercices[i].champs["supersetSuivant"] = lien }
        }
        garder()
    }

    /// Les minuteurs de repos, les repos déjà sonnés, les paliers dépliés et la demande de RIR sont rangés par position
    /// (exercice, série) : quand la séance change, chacun suit sa série. `nil` : la série n'est plus là.
    private func glisserPositions(_ glisser: (Int, Int) -> (Int, Int)?) {
        func clef(_ c: String) -> String? { Entrainement.position(c).flatMap { glisser($0.0, $0.1) }.map { "\($0.0)_\($0.1)" } }
        repos = repos.reduce(into: [:]) { if let c = clef($1.key) { $0[c] = $1.value } }
        paliersOuverts = Set(paliersOuverts.compactMap(clef))
        reposSignales = Set(reposSignales.compactMap(clef))
        if let d = rirDemande { rirDemande = glisser(d.ei, d.si).map { (ei: $0.0, si: $0.1) } }
    }

    private func reindexerApresSerie(_ ei: Int, _ si: Int) {
        glisserPositions { e, s in e != ei ? (e, s) : s == si ? nil : (e, s > si ? s - 1 : s) }
    }

    private func reindexerApresExercice(_ ei: Int) {
        glisserPositions { e, s in e == ei ? nil : (e > ei ? e - 1 : e, s) }
    }

    /// Les minuteurs de repos d'un exercice : le rang de la série → l'instant où elle a été cochée.
    private func reposDe(_ ei: Int) -> [Int: Double] {
        repos.reduce(into: [:]) { if let (e, s) = Entrainement.position($1.key), e == ei { $0[s] = $1.value } }
    }

    /// Un toucher sur la performance précédente la recopie dans la série (`reprendrePrecedenteSession`).
    public func reprendrePrecedente(_ ei: Int, _ si: Int) {
        guard let exo = exercice(ei), exo.series.indices.contains(si), let prec = carnet.dernierePerf(exo.exerciceId), si < prec.series.count else { return }
        let ref = prec.series[si]
        seance!.exercices[ei].series[si]["poids"] = ref["poids"]
        seance!.exercices[ei].series[si]["reps"] = ref["reps"]
        garder()
    }

    /// Le type d'une série : `nil` (normale), « echauffement », « degressif », « pyramidal », « echec ».
    public func choisirTechnique(_ ei: Int, _ si: Int, _ technique: String?) {
        guard serie(ei, si) != nil else { return }
        seance!.exercices[ei].series[si]["technique"] = technique.map { .texte($0) } ?? .nul
        garder()
    }

    // MARK: Répétitions en réserve

    public func choisirRir(_ ei: Int, _ si: Int, _ valeur: Double?) {
        guard serie(ei, si) != nil else { return }
        seance!.exercices[ei].series[si]["rir"] = valeur.map { .nombre($0) }
        rirDemande = nil
        garder()
    }

    public func ouvrirRir(_ ei: Int, _ si: Int) { rirDemande = (ei, si) }
    public func fermerRir() { rirDemande = nil }

    // MARK: Paliers d'un dégressif

    public func basculerPaliers(_ ei: Int, _ si: Int) {
        let clef = "\(ei)_\(si)"
        if paliersOuverts.contains(clef) { paliersOuverts.remove(clef) } else { paliersOuverts.insert(clef) }
    }

    /// Ajoute un palier (`ajouterPalierSession`) : le poids repart du palier d'avant, ou de la série.
    public func ajouterPalier(_ ei: Int, _ si: Int) {
        guard let set = serie(ei, si) else { return }
        var paliers = MathJS.vrai(set["paliers"]) ? (set["paliers"]?.liste ?? []) : []
        var p: [String: JSONValeur] = ["reps": .nul]
        if let poids = paliers.isEmpty ? set["poids"] : paliers[paliers.count - 1]["poids"] { p["poids"] = poids }
        paliers.append(.objet(p))
        seance!.exercices[ei].series[si]["paliers"] = .liste(paliers)
        paliersOuverts.insert("\(ei)_\(si)")
        garder()
    }

    public func modifierPalier(_ ei: Int, _ si: Int, _ pi: Int, _ champ: Champ, _ valeur: Double?) {
        guard let set = serie(ei, si), var paliers = set["paliers"]?.liste, paliers.indices.contains(pi), var p = paliers[pi].objet else { return }
        p[champ.rawValue] = valeur.map(ecrireValeur) ?? .nul
        paliers[pi] = .objet(p)
        seance!.exercices[ei].series[si]["paliers"] = .liste(paliers)
        garder()
    }

    public func retirerPalier(_ ei: Int, _ si: Int, _ pi: Int) {
        guard let set = serie(ei, si), var paliers = set["paliers"]?.liste else { return }
        if paliers.indices.contains(pi) { paliers.remove(at: pi) }
        seance!.exercices[ei].series[si]["paliers"] = .liste(paliers)
        garder()
    }

    // MARK: Tenues

    /// Lance ou arrête le chronomètre d'une tenue (`basculerChronoTenue`). Un seul à la fois ; partir, c'est la fin
    /// du repos qui précédait.
    public func basculerChrono(_ ei: Int, _ si: Int) {
        guard let set = serie(ei, si) else { return }
        if MathJS.vrai(set["chrono"]) { arreterChrono(ei, si) } else {
            for x in seance!.exercices.indices { for z in seance!.exercices[x].series.indices { seance!.exercices[x].series[z]["chrono"] = nil } }
            seance!.exercices[ei].series[si]["chrono"] = .nombre(maintenant)
            if Regles.natives { repos = [:] } else { repos["\(ei)_\(si - 1)"] = nil }
        }
        garder()
    }

    /// À l'arrêt, la durée écoulée devient celle de la série, au moins 1 s (`arreterChronoTenue`).
    private func arreterChrono(_ ei: Int, _ si: Int) {
        guard let set = serie(ei, si), MathJS.vrai(set["chrono"]) else { return }
        seance!.exercices[ei].series[si]["reps"] = .nombre(MathJS.max(1, MathJS.arrondi((maintenant - MathJS.nombre(set["chrono"])) / 1000)))
        seance!.exercices[ei].series[si]["chrono"] = nil
    }

    /// « Ajouter un lest » : la charge devient visible pour cet exercice au poids du corps.
    public func ajouterLest(_ ei: Int) {
        guard exercice(ei) != nil else { return }
        seance!.exercices[ei].champs["lest"] = true
        garder()
    }

    // MARK: Repos

    /// Le repos visé pour un exercice, en secondes (`reposCibleExo`) : le sien, sinon celui du profil, sinon 90 s.
    public func reposCible(_ ei: Int) -> Double {
        let propre = MathJS.nombre(exercice(ei)?.champs["repos"], ou: 0)
        return propre != 0 ? propre : MathJS.nombre(depot.coffre.profil["reposDefaut"], ou: 90)
    }

    public func arreterRepos(_ ei: Int, _ si: Int) {
        repos["\(ei)_\(si)"] = nil
        ecrire()
    }

    /// ±15 s sur le repos d'un exercice (`ajusterReposExo`), entre 15 s et 10 min ; retenu dans le programme d'origine.
    /// Rend les minuteurs qui sonnent du coup (un repos raccourci peut être déjà fini).
    @discardableResult
    public func ajusterRepos(_ ei: Int, _ delta: Double) -> [String] {
        guard let s = seance, let exo = exercice(ei) else { return [] }
        let valeur = MathJS.max(15, MathJS.min(600, reposCible(ei) + delta))
        seance!.exercices[ei].champs["repos"] = .nombre(valeur)
        let programmes = depot.coffre.programmes
        if let p = programmes.firstIndex(where: { $0["id"] == s.champs["programmeId"] }),
           let x = Carnet.exercices(programmes[p]).firstIndex(where: { $0["exerciceId"] == exo.exerciceId }) {
            let t = maintenant
            depot.modifierCollection("programmes_musculation") { liste in
                guard var prog = liste[p].objet, var exos = prog["exercices"]?.liste, var pe = exos[x].objet else { return }
                pe["repos"] = .nombre(valeur)
                pe["maj"] = .nombre(t)
                exos[x] = .objet(pe)
                prog["exercices"] = .liste(exos)
                prog["maj"] = .nombre(t)
                liste[p] = .objet(prog)
            }
        }
        reposSignales = reposSignales.filter { Entrainement.position($0)?.0 != ei }
        garder()
        return tic()
    }

    /// Le temps passe (`majReposActifs`) : un repos fini depuis plus de 2 min disparaît ; un repos qui vient de finir
    /// est à signaler (bip, vibration) — rend les minuteurs qui viennent de sonner.
    @discardableResult
    public func tic() -> [String] {
        guard seance != nil else { return [] }
        var sonnent: [String] = [], expire = false
        let t = maintenant
        for clef in repos.keys.sorted() {
            guard let debut = repos[clef] else { continue }
            let sec = MathJS.max(0, ((t - debut) / 1000).rounded(.down))
            let cible = reposCible(Entrainement.position(clef)?.0 ?? -1)
            if sec >= cible + Entrainement.reposApresFinSec {
                repos[clef] = nil
                reposSignales.remove(clef)
                expire = true
                continue
            }
            if sec >= cible && !reposSignales.contains(clef) {
                reposSignales.insert(clef)
                sonnent.append(clef)
            }
        }
        if expire { ecrire() }
        return sonnent
    }

    /// Où en est le repos qui suit une série : les secondes écoulées, la cible, et s'il est fini. Seulement entre une
    /// série et la suivante (rien après la dernière de l'exercice) ; dans l'app, aussi avant l'exercice suivant.
    public func reposEnCours(_ ei: Int, _ si: Int) -> (sec: Double, cible: Double, fini: Bool)? {
        guard let exo = exercice(ei), si < exo.series.count - 1 || (Regles.natives && serieAFaire() != nil), let debut = repos["\(ei)_\(si)"] else { return nil }
        let sec = MathJS.max(0, ((maintenant - debut) / 1000).rounded(.down)), cible = reposCible(ei)
        return (sec, cible, sec >= cible)
    }

    // MARK: Exercices

    public func basculerRepli(_ ei: Int) {
        guard let exo = exercice(ei) else { return }
        seance!.exercices[ei].champs["replie"] = .bool(!exo.replie)
        garder()
    }

    public func replierTous(_ replier: Bool) {
        guard let s = seance else { return }
        for i in s.exercices.indices { seance!.exercices[i].champs["replie"] = .bool(replier) }
        garder()
    }

    public func basculerNote(_ ei: Int) {
        guard let exo = exercice(ei) else { return }
        seance!.exercices[ei].champs["noteOuverte"] = .bool(!MathJS.vrai(exo.champs["noteOuverte"]))
        garder()
    }

    public func noter(_ ei: Int, _ texte: String) {
        guard exercice(ei) != nil else { return }
        seance!.exercices[ei].champs["notes"] = .texte(texte)
        garder()
    }

    public func noterSeance(_ texte: String) {
        guard seance != nil else { return }
        seance!.champs["notes"] = .texte(texte)
        garder()
    }

    /// Le tempo de l'exercice pour cette séance (`modifierTempoSession`). Rend le message à dire s'il ne se lit pas.
    @discardableResult
    public func changerTempo(_ ei: Int, _ texte: String) -> String? {
        guard exercice(ei) != nil else { return nil }
        guard let t = Series.normaliserTempo(.texte(texte)) else {
            return "Le tempo s'écrit avec 4 caractères : des chiffres de 0 à 9, ou X pour « explosif ». Exemples : 3010, 2110, 20X0."
        }
        seance!.exercices[ei].champs["tempo"] = t.isEmpty ? nil : .texte(t)
        garder()
        return nil
    }

    /// La plage de répétitions visée (`modifierPlageSession`). Rend le message à dire si elle ne se lit pas.
    @discardableResult
    public func changerPlage(_ ei: Int, _ texte: String) -> String? {
        guard exercice(ei) != nil else { return nil }
        guard let t = Series.normaliserPlage(.texte(texte)) else {
            return "La plage de répétitions s'écrit « 8-12 » (de 8 à 12) ou avec une seule valeur, par exemple « 10 »."
        }
        seance!.exercices[ei].champs["plage"] = t.isEmpty ? nil : .texte(t)
        garder()
        return nil
    }

    /// « Appliquer » la charge proposée (`appliquerSuggestionCharge`) : toutes les séries de travail pas encore faites montent.
    public func appliquerSuggestion(_ ei: Int) {
        guard let exo = exercice(ei), let sug = carnet.suggestion(exo.json) else { return }
        for z in exo.series.indices where !MathJS.vrai(exo.series[z]["fait"]) && exo.series[z]["technique"] != .texte("echauffement") {
            seance!.exercices[ei].series[z]["poids"] = .nombre(MathJS.arrondi((MathJS.nombre(exo.series[z]["poids"], ou: 0) + sug.increment) * 100) / 100)
        }
        seance!.exercices[ei].champs["suggestionVue"] = true
        garder()
    }

    public func ignorerSuggestion(_ ei: Int) {
        guard exercice(ei) != nil else { return }
        seance!.exercices[ei].champs["suggestionVue"] = true
        garder()
    }

    /// Ajoute un exercice à la séance (`ajouterExerciceASession`) : ses séries de la dernière fois, sinon trois séries vides.
    public func ajouterExercice(_ id: String) {
        let carnet = carnet
        guard seance != nil, let exo = carnet.biblio.trouver(id) else { return }
        let (series, derniere) = carnet.seriesDeDepart(.texte(id))
        var champs: [String: JSONValeur] = ["exerciceId": .texte(id), "nom": .texte(exo.nom), "supersetSuivant": false]
        if let d = derniere, MathJS.vrai(d.plage) { champs["plage"] = d.plage }
        seance!.exercices.append(SeanceEnCours.Exercice(id: jeton(), champs: champs, series: series.compactMap(\.objet)))
        garder()
    }

    /// Change d'exercice en pleine séance (`remplacerExerciceSessionConfirme`) : même place, même lien de superset ;
    /// les séries repartent de la dernière fois sur le nouvel exercice. Le programme enregistré n'est pas touché.
    public func remplacerExercice(_ ei: Int, par id: String) {
        let carnet = carnet
        guard let ancien = exercice(ei), let exo = carnet.biblio.trouver(id) else { return }
        let (series, _) = carnet.seriesDeDepart(.texte(id))
        var champs: [String: JSONValeur] = ["exerciceId": .texte(id), "nom": .texte(exo.nom)]
        if let lien = ancien.champs["supersetSuivant"] { champs["supersetSuivant"] = lien }
        seance!.exercices[ei] = SeanceEnCours.Exercice(id: jeton(), champs: champs, series: series.compactMap(\.objet))
        garder()
    }

    /// Déplace un exercice (`deplacerExerciceSession`). Il quitte son superset ; posé au milieu d'un superset, il le
    /// rejoint. Les minuteurs de repos et les paliers ouverts suivent chacun leur exercice.
    public func deplacerExercice(_ i: Int, _ delta: Int) {
        guard let s = seance else { return }
        let j = i + delta
        guard j != i, s.exercices.indices.contains(i), s.exercices.indices.contains(j) else { return }
        var liste = s.exercices
        if i >= 1 { liste[i - 1].champs["supersetSuivant"] = false }
        var x = liste.remove(at: i)
        x.champs["supersetSuivant"] = false
        liste.insert(x, at: j)
        if j >= 1, liste[j - 1].lie, j + 1 < liste.count { liste[j].champs["supersetSuivant"] = true }
        liste[liste.count - 1].champs["supersetSuivant"] = false
        seance!.exercices = liste
        glisserPositions { e, s in (e == i ? j : i < j && e > i && e <= j ? e - 1 : j < i && e >= j && e < i ? e + 1 : e, s) }
        garder()
    }

    // MARK: Finir

    /// Termine la séance (`terminerSeance`) : elle est rangée en tête de l'historique, au jour où elle a commencé, et
    /// comptée dans le sport de ce jour-là.
    /// - Parameter verifie: la question « aucune série cochée » a déjà été posée et acceptée.
    public func terminer(verifie: Bool = false) -> SuiteFin {
        guard let s = seance else { return .rien }
        let seriesFaites = s.seriesFaites
        if seriesFaites == 0 && !verifie { return .question("Aucune série n'est cochée comme faite. Terminer quand même la séance ?") }
        let t = maintenant
        // Une séance oubliée ne dure pas la nuit : les temps morts sont retirés de sa durée, et elle ne dépasse jamais 3 h.
        let duree = s.duree(t)
        let debut = MathJS.nombre(s.champs["debut"])
        let fin = debut + duree
        let dureeMin = MathJS.max(1, MathJS.arrondi(duree / 60000))
        let nom: JSONValeur = MathJS.vrai(s.champs["programmeNom"]) ? s.champs["programmeNom"]! : "Séance libre"
        let exercices: [JSONValeur] = s.exercices.compactMap { e in
            let series = e.series.filter { MathJS.vrai($0["fait"]) || MathJS.vrai($0["poids"]) || MathJS.vrai($0["reps"]) }.map { x -> JSONValeur in
                var x = x
                x["chrono"] = nil
                x["faitA"] = nil
                return .objet(x)
            }
            if series.isEmpty { return nil }
            var o: [String: JSONValeur] = ["series": .liste(series), "supersetSuivant": .bool(e.lie)]
            if let id = e.exerciceId { o["exerciceId"] = id }
            if let n = e.champs["nom"] { o["nom"] = n }
            if MathJS.vrai(e.champs["notes"]), case let notes = Repas.rogner(e.champs["notes"]!.chaineJS), !notes.isEmpty { o["notes"] = .texte(notes) }
            if MathJS.vrai(e.champs["tempo"]) { o["tempo"] = e.champs["tempo"] }
            if MathJS.vrai(e.champs["plage"]) { o["plage"] = e.champs["plage"] }
            return .objet(o)
        }
        var entree: [String: JSONValeur] = [
            "id": .texte(Entrainement.idUnique("hist", t)), "programmeNom": nom, "date": .texte(DatesFr.jour(debut, fuseau: fuseau)), "fin": .nombre(fin),
            "dureeMin": .nombre(dureeMin), "notes": MathJS.vrai(s.champs["notes"]) ? s.champs["notes"]! : "", "maj": .nombre(t), "exercices": .liste(exercices)
        ]
        if let pid = s.champs["programmeId"] { entree["programmeId"] = pid }
        if let d = s.champs["debut"] { entree["debut"] = d }
        // Le bilan se bâtit avant d'ajouter la séance à l'historique : sinon elle serait comparée à elle-même.
        let bilan = self.bilan(.objet(entree), dureeMin: dureeMin, libre: !MathJS.vrai(s.champs["programmeId"]) && !exercices.isEmpty)
        depot.modifierCollection("seances_musculation") { $0.insert(.objet(entree), at: 0) }
        // La séance compte dans la dépense du jour, comme un sport saisi à la main — marquée « seance » pour que
        // personne ne la ressaisisse en double.
        depot.modifierJournee(entree["date"]?.texte ?? depot.aujourdHui()) { j in
            var sport = j["workouts"]?.liste ?? []
            var effort: [String: JSONValeur] = ["type": "musculation", "time": .nombre(dureeMin), "seriesFaites": .nombre(Double(seriesFaites)), "source": "seance", "nom": nom]
            // Dans l'app, l'entrée sait de quelle séance elle vient : corrigée ou supprimée, elle suit.
            if Regles.natives { effort["seance"] = entree["id"] }
            sport.append(.objet(effort))
            j["workouts"] = .liste(sport)
        }
        apresFin?(true, s, repos)
        seance = nil
        repos = [:]
        paliersOuverts = []
        rirDemande = nil
        garder()
        return .terminee(bilan)
    }

    /// Un identifiant neuf, à la façon de l'appli web (`idUnique`) : le préfixe, l'heure en base 36, six caractères au hasard.
    static func idUnique(_ prefixe: String, _ maintenant: Double) -> String {
        let lettres = Array("0123456789abcdefghijklmnopqrstuvwxyz")
        return prefixe + "_" + String(Int(maintenant), radix: 36) + String((0..<6).map { _ in lettres[Int.random(in: 0..<36)] })
    }

    private func bilan(_ entree: JSONValeur, dureeMin: Double, libre: Bool) -> Bilan {
        let carnet = carnet
        func faites(_ e: JSONValeur) -> [JSONValeur] { Carnet.series(e).filter(Carnet.fait) }
        let exercices = Carnet.exercices(entree)
        let tonnage = exercices.reduce(0.0) { v, e in v + faites(e).reduce(0.0) { $0 + MathJS.nombre($1["poids"], ou: 0) * MathJS.nombre($1["reps"], ou: 0) } }
        let nbSeries = exercices.reduce(0) { $0 + faites($1).count }
        var records: [Bilan.Record] = [], groupes: [String] = []
        for e in exercices {
            let exo = carnet.trouver(e["exerciceId"])
            if let exo, !faites(e).isEmpty, !groupes.contains(exo.groupe) { groupes.append(exo.groupe) }
            var meilleur: (v: Double, s: JSONValeur)?
            for s in faites(e) {
                let v = Series.valeur(exo, poids: s["poids"], reps: s["reps"])
                if v > (meilleur?.v ?? 0) { meilleur = (v, s) }
            }
            if let m = meilleur, let avant = carnet.meilleur(e["exerciceId"]), m.v > avant.valeur {
                let texte = Mesure(exo).aPart ? Series.texte(exo, poids: m.s["poids"], reps: m.s["reps"]) : "\(JSONValeur.nombreFr(MathJS.nombre(m.s["poids"]))) kg × \(MathJS.cle(m.s["reps"]))"
                records.append(Bilan.Record(nom: exo?.nom ?? MathJS.cle(e["nom"]), texte: texte))
            }
        }
        let prec = MathJS.vrai(entree["programmeId"]) ? carnet.derniereSeance(programme: entree["programmeId"]) : nil
        let tonPrec = prec.map(Carnet.volume) ?? 0
        let ecart: Double? = tonPrec > 0 ? MathJS.arrondi((tonnage - tonPrec) / tonPrec * 100) : nil
        let enTonnes = tonnage >= 10000
        let debut = MathJS.nombre(entree["debut"]), fin = MathJS.nombre(entree["fin"])
        return Bilan(titre: MathJS.vrai(entree["programmeNom"]) ? entree["programmeNom"]!.chaineJS : "Séance libre",
                     tonnage: enTonnes ? JSONValeur.nombreFr(MathJS.arrondi(tonnage / 100) / 10, decimales: 1) : JSONValeur.nombreFr(MathJS.arrondi(tonnage), decimales: 0),
                     unite: (enTonnes ? "t" : "kg") + " soulevés",
                     ecart: ecart.map { "\($0 >= 0 ? "▲" : "▼") \(JSONValeur.chaineJS(abs($0))) % vs la dernière fois" }, hausse: (ecart ?? -1) >= 0,
                     duree: fin - debut < 60000 ? "< 1" : JSONValeur.nombreFr(dureeMin, decimales: 0), series: nbSeries, records: records, groupes: groupes, libre: libre, entree: entree)
    }

    /// Abandonne la séance : rien n'est rangé dans l'historique (`abandonnerSeanceMaintenant`).
    public func abandonner() {
        if let s = seance { apresFin?(false, s, repos) }
        seance = nil
        repos = [:]
        paliersOuverts = []
        rirDemande = nil
        garder()
    }

    public static let questionAbandon = "Abandonner cette séance ? Rien ne sera enregistré dans ton historique."

    /// Au retour dans l'app après plus de 30 min sans rien toucher : quoi faire de la séance (`proposerFinSeanceOubliee`).
    /// Demandé une seule fois par pause.
    public func seanceOubliee() -> Oubli? {
        guard let s = seance else { return nil }
        let t = maintenant
        let action = MathJS.nombre(s.champs["derniereAction"], ou: 0)
        let derniere = action != 0 ? action : MathJS.nombre(s.champs["debut"], ou: 0)
        if derniere == 0 || t - derniere <= SeanceEnCours.inactiviteMs || oubliVu == derniere { return nil }
        oubliVu = derniere
        let jour = DatesFr.jour(derniere, fuseau: fuseau), auj = depot.aujourdHui(), heure = DatesFr.heure(derniere, fuseau: fuseau)
        let quand = jour == auj ? heure : jour == Jours.decaler(auj, -1) ? "hier " + heure : "le \(DatesFr.apresLe(DatesFr.jourEtMois(jour))) à \(heure)"
        if s.seriesFaites > 0 {
            let min = MathJS.max(1, MathJS.arrondi(s.duree(t) / 60000))
            return Oubli(question: "Ta séance « \(s.nom) » est en pause depuis \(quand).\n\nLa terminer ? Elle comptera \(JSONValeur.nombreFr(min)) \(abs(min) >= 2 ? "minutes" : "minute") : le temps passé sans rien toucher n'est pas compté.",
                         ok: "Terminer", refus: "Reprendre", termine: true)
        }
        return Oubli(question: "Ta séance « \(s.nom) » est restée ouverte depuis \(quand), sans série cochée.\n\nL'abandonner ? Rien ne sera enregistré.",
                     ok: "Abandonner", refus: "Reprendre", termine: false)
    }

    /// « Reprendre » : le temps mort est mis de côté, le chrono repart d'où il en était.
    public func reprendre() {
        guard seance != nil else { return }
        garder()
    }
}
