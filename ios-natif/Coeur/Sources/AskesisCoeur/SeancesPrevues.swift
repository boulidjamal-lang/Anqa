import Foundation
import Observation

/// « Mes séances prévues » (Profil) : la séance d'aujourd'hui (avec de quoi la retirer ou en ajouter une), celles des six jours
/// suivants, et les jours de séance — repérés tout seuls, choisis, ou aucun —, avec le programme de chaque jour
/// (`renderSeancesPrevues`). Les réglages vivent dans le profil (`seancesPrevues`) : ils partent avec lui vers le serveur.
public struct EcranSeancesPrevues: Equatable, Sendable {
    /// Une séance prévue : « mer. 19 h » — Haut du corps — « ≈ 15 séries · 45 min » — « +267 kcal ».
    public struct Ligne: Equatable, Sendable, Identifiable {
        public var id: String { date }
        public let date: String
        /// « dem. », « mer. » (« Dem. » pour demain).
        public let jour: String
        /// « 19 h », « 10 h 30 », ou vide sans heure habituelle.
        public let heure: String
        public let nom: String
        /// « ≈ 15 séries · 45 min ».
        public let detail: String
        /// « +267 kcal ».
        public let kcal: String
    }

    public struct Programme: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
    }

    /// Le programme d'un jour de séance : « Auto · Pecs Triceps » ou « Automatique », ou celui fixé à la main.
    public struct ProgrammeJour: Equatable, Sendable, Identifiable {
        public var id: Int { jour }
        /// 0 (dimanche) à 6.
        public let jour: Int
        /// « Lundi ».
        public let nomJour: String
        public let libelleAuto: String
        /// L'identifiant du programme fixé à la main, ou `nil` : « Auto ».
        public let choisi: String?
    }

    /// « auto » (repérés), « jours » (choisis), « off » (aucun).
    public let mode: String
    /// La séance d'aujourd'hui, prévue et pas encore faite.
    public let aujourdHui: Ligne?
    /// Ce qui est dit d'aujourd'hui : séance faite, pas de séance prévue, ou d'où vient l'estimation et ce qu'elle ajoute à l'objectif.
    public let noteAujourdHui: String
    /// « Pas de séance aujourd'hui », « J'ai une séance aujourd'hui », ou `nil` (séance faite : rien à changer).
    public let actionAujourdHui: String?
    public let avenir: [Ligne]
    /// En mode « repérés » : les jours repérés. En mode « choisis » : ceux qu'on a choisis, de lundi à dimanche.
    public let jours: [Int]
    /// La phrase sous les jours repérés (mode « repérés »), ou celle du mode « aucun ».
    public let note: String
    public let programmes: [Programme]
    public let programmesJours: [ProgrammeJour]
    public static let notePrograms = "« Auto » : celui que tu fais d'habitude ce jour-là."
}

extension Calculs {
    static let lettresJours = ["D", "L", "M", "M", "J", "V", "S"]

    static func frLocal(_ n: Double) -> String { nombreLocal(MathJS.arrondi(n)) }

    /// 1 h 05, 45 min : la durée d'une séance (`duree`).
    static func texteDuree(_ m: Double) -> String {
        if m >= 60 {
            let h = (m / 60).rounded(.down), reste = m.truncatingRemainder(dividingBy: 60)
            return JSONValeur.chaineJS(h) + "\u{a0}h" + (reste != 0 ? "\u{a0}" + (reste < 10 ? "0" : "") + JSONValeur.chaineJS(reste) : "")
        }
        return JSONValeur.chaineJS(m) + "\u{a0}min"
    }

    /// « 19 h », « 10 h 30 » : l'heure habituelle d'une séance (`heureSeanceTexte`, sans « vers »).
    static func texteHeure(_ h: Double?) -> String {
        guard let h else { return "" }
        let q = MathJS.arrondi(h * 4) / 4, hh = Int(q.rounded(.down)) % 24, mm = Int(MathJS.arrondi((q - q.rounded(.down)) * 60))
        return "\(hh)\u{a0}h" + (mm != 0 ? "\u{a0}" + (mm < 10 ? "0" : "") + "\(mm)" : "")
    }

    /// Le programme d'un jour de la semaine (`programmeDuJourSemaine`) : celui fixé à la main, sinon celui appris des séances.
    func programmeDuJourSemaine(_ w: Int, _ r: Reglage, _ habP: HabitudesProgrammes?) -> Int? {
        if let id = r.programmes[String(w)], id.estVraiJS, let i = programmes.firstIndex(where: { $0["id"] == id }) { return i }
        if let habP, let appris = habP.jour[w] { return appris }
        return nil
    }

    func ecranSeancesPrevues() -> EcranSeancesPrevues {
        let auj = aujourdHui
        let r = reglageSeancesPrevues()
        let liste = prochainesSeances(7)
        func ligne(_ s: SeancePrevue) -> EcranSeancesPrevues.Ligne {
            let jour = s.date == Jours.decaler(auj, 1) ? "Dem." : (Calculs.jourSemaine(s.date).map { DatesFr.joursCourts[$0] } ?? "")
            return EcranSeancesPrevues.Ligne(date: s.date, jour: jour, heure: Calculs.texteHeure(s.heure), nom: s.aProgramme ? MathJS.cle(s.programmeNom) : "Séance",
                                             detail: "≈\u{a0}\(JSONValeur.chaineJS(s.series))\u{a0}séries · \(Calculs.texteDuree(s.duree))", kcal: "+\(Calculs.frLocal(s.kcal))\u{a0}kcal")
        }
        let duJour = liste.first { $0.date == auj }
        let avenir = liste.filter { $0.date != auj }.map(ligne)
        var note = "", action: String?
        if seanceMuscuFaite(auj) {
            note = "Séance du jour faite : sa vraie dépense est comptée."
        } else if let s = duJour {
            let nom = s.aProgramme ? MathJS.cle(s.programmeNom) : "Séance"
            let origine = s.origine == "historique"
                ? "d'après \(s.nbBase > 1 ? "tes \(s.nbBase) dernières séances" : "ta dernière séance")\(s.aProgramme ? " " + nom : "")"
                : s.origine == "programme" ? "d'après les séries de \(nom)" : "sur une séance type"
            // Ce que la séance ajoute à l'objectif n'est pas toujours sa dépense : en sèche, l'objectif est la dépense −20 % au plus (en masse +15 %),
            // et jamais sous le métabolisme de base.
            let t = cibles(jour: auj), ajout = t.prevueObjectif, dep = s.kcal
            let objectif = t.objectif.texte ?? ""
            let facteur = objectif == "seche" ? 1 - t.deficit : objectif == "masse" ? 1.15 : 1
            let effet: String
            if ajout == dep {
                effet = "Déjà comptée dans ton objectif."
            } else if ajout < MathJS.arrondi(dep * facteur) - 1 {
                let plancher = Regles.natives && t.plancherRaison == "minimum" ? "le minimum conseillé" : "ton métabolisme de base" + (t.plancher != MathJS.arrondi(t.metabolisme) ? " ajusté" : "")
                effet = "\(ajout > 0 ? "Objectif +\(Calculs.frLocal(ajout))\u{a0}kcal seulement" : "Objectif inchangé") : en sèche, il ne descend jamais sous \(plancher)"
                    + " (\(Calculs.frLocal(t.plancher))\u{a0}kcal), et il y serait déjà sans séance."
            } else {
                effet = "Objectif +\(Calculs.frLocal(ajout))\u{a0}kcal (\(objectif == "seche" ? "sèche\u{a0}: dépense −\(Int(MathJS.arrondi(t.deficit * 100)))\u{a0}%" : "masse\u{a0}: dépense +15\u{a0}%"))."
            }
            note = "\(effet) Estimée \(origine), puis remplacée par la vraie dépense."
            action = "Pas de séance aujourd'hui"
        } else {
            note = "Pas de séance prévue aujourd'hui."
            action = "J'ai une séance aujourd'hui"
        }
        let progs = programmes.map { EcranSeancesPrevues.Programme(id: $0["id"]?.chaineJS ?? "", nom: MathJS.cle($0["nom"])) }
        var joursAffiches: [Int] = []
        var phrase = ""
        let habP: HabitudesProgrammes? = programmes.isEmpty ? nil : habitudesProgrammes()
        if r.mode == "auto" {
            let hab = habitudesSeance()
            joursAffiches = hab.jours
            let noms = hab.jours.map { w -> String in
                let p = programmeDuJourSemaine(w, r, habP)
                return Calculs.nomsJours[w] + (p.map { " (" + MathJS.cle(programmes[$0]["nom"]) + ")" } ?? "")
            }
            let enTexte = noms.count > 1 ? noms.dropLast().joined(separator: ", ") + " et " + noms[noms.count - 1] : noms.joined()
            phrase = hab.pause ? "Pas de séance depuis 10 jours : rien n'est prévu avant ta reprise."
                : !noms.isEmpty ? "Repérés sur tes \(Swift.min(hab.semaines, Calculs.prevuesSemaines)) dernières semaines : \(enTexte)."
                : hab.semaines >= 2 ? "Pas encore de jour régulier : choisis tes jours si tu en as."
                : "Tes jours seront repérés après deux semaines de séances. Tu peux aussi les choisir."
            if hab.pause { joursAffiches = [] }
        } else if r.mode == "jours" {
            joursAffiches = Calculs.ordreJours.filter { r.jours.contains(Double($0)) }
        } else {
            phrase = "Rien n'est compté à l'avance : une séance compte quand tu la termines."
        }
        // « Programme de chaque jour » : pour chaque jour de séance, un menu (Automatique, ou un programme de la liste).
        var parJour: [EcranSeancesPrevues.ProgrammeJour] = []
        let pauseAuto = r.mode == "auto" && habitudesSeance().pause
        if r.mode != "off", !programmes.isEmpty, !joursAffiches.isEmpty, !pauseAuto {
            let appris = habitudesProgrammes()
            for w in Calculs.ordreJours where joursAffiches.contains(w) {
                let nomAppris: String? = appris.jour[w].flatMap { $0 }.map { MathJS.cle(programmes[$0]["nom"]) }
                let fixe = r.programmes[String(w)]
                let choisi = fixe.flatMap { id -> String? in id.estVraiJS && programmes.contains { $0["id"] == id } ? id.chaineJS : nil }
                parJour.append(EcranSeancesPrevues.ProgrammeJour(jour: w, nomJour: Calculs.nomsJours[w].prefix(1).uppercased() + Calculs.nomsJours[w].dropFirst(),
                                                                 libelleAuto: nomAppris.map { "Auto · " + $0 } ?? "Automatique", choisi: choisi))
            }
        }
        return EcranSeancesPrevues(mode: r.mode, aujourdHui: duJour.map(ligne), noteAujourdHui: note, actionAujourdHui: action, avenir: avenir, jours: joursAffiches,
                                   note: phrase, programmes: progs, programmesJours: parJour)
    }

    // MARK: Les gestes (`modifierReglageSeances` et ses suites)

    /// Applique un geste au réglage des séances prévues du profil : les exceptions des jours passés ne servent plus, et une
    /// exception vide disparaît (`modifierReglageSeances`).
    static func modifierReglageSeances(_ profil: inout [String: JSONValeur], aujourdHui: String, _ f: (inout [String: JSONValeur]) -> Void) {
        var r = profil["seancesPrevues"]?.objet ?? [:]
        var exceptions = r["exceptions"]?.objet ?? [:]
        // Les exceptions des jours passés ne servent plus.
        for d in exceptions.keys where MathJS.avant(d, aujourdHui) { exceptions[d] = nil }
        r["exceptions"] = .objet(exceptions)
        f(&r)
        if r["exceptions"]?.objet?.isEmpty ?? true { r["exceptions"] = nil }
        profil["seancesPrevues"] = .objet(r)
    }

    /// Les trois choix du mode : repérés (« auto »), choisis (« jours »), aucun (« off »). Entrer dans « choisis » sans jour copie
    /// ceux déjà repérés (`choisirModeSeances`).
    func choisirModeSeances(_ mode: String, profil: inout [String: JSONValeur]) {
        let reperes = habitudesSeance().jours
        Calculs.modifierReglageSeances(&profil, aujourdHui: aujourdHui) { r in
            r["mode"] = .texte(mode)
            if mode == "jours" && (r["jours"]?.liste ?? []).isEmpty { r["jours"] = .liste(reperes.map { .nombre(Double($0)) }) }
        }
    }

    /// Ajoute ou retire un jour de séance (`basculerJourSeance`).
    func basculerJourSeance(_ w: Int, profil: inout [String: JSONValeur]) {
        Calculs.modifierReglageSeances(&profil, aujourdHui: aujourdHui) { r in
            var jours = Set((r["jours"]?.liste ?? []).map(\.nombreJS))
            if jours.contains(Double(w)) { jours.remove(Double(w)) } else { jours.insert(Double(w)) }
            r["jours"] = .liste(Calculs.ordreJours.filter { jours.contains(Double($0)) }.map { .nombre(Double($0)) })
        }
    }

    /// Fixe le programme d'un jour de la semaine, ou le laisse à l'appris (`choisirProgrammeJour`).
    func choisirProgrammeJour(_ w: Int, _ id: String, profil: inout [String: JSONValeur]) {
        let existe = programmes.contains { $0["id"]?.chaineJS == id }
        Calculs.modifierReglageSeances(&profil, aujourdHui: aujourdHui) { r in
            var p = r["programmes"]?.objet ?? [:]
            if !id.isEmpty && existe {
                // Le programme garde la forme de l'identifiant tel qu'il est dans la liste.
                p[String(w)] = programmes.first { $0["id"]?.chaineJS == id }?["id"] ?? .texte(id)
            } else { p[String(w)] = nil }
            r["programmes"] = p.isEmpty ? nil : .objet(p)
        }
    }

    /// Aujourd'hui : séance (oui) ou pas (non), même si ce n'est pas l'habitude. L'exception disparaît quand elle redit la même chose
    /// que la règle (`definirSeanceDuJour`). `recalculer` donne les calculs pour un profil donné.
    static func definirSeanceDuJour(_ oui: Bool, profil: inout [String: JSONValeur], aujourdHui: String, recalculer: ([String: JSONValeur]) -> Calculs) {
        let base = profil
        modifierReglageSeances(&profil, aujourdHui: aujourdHui) { r in
            var exceptions = r["exceptions"]?.objet ?? [:]
            exceptions[aujourdHui] = nil
            r["exceptions"] = .objet(exceptions)
            var essai = base
            essai["seancesPrevues"] = .objet(r)
            let parDefaut = recalculer(essai).prochainesSeances(1).contains { $0.date == aujourdHui }
            if parDefaut != oui { exceptions[aujourdHui] = .bool(oui) }
            r["exceptions"] = .objet(exceptions)
        }
    }
}

/// Les gestes de « Mes séances prévues », sur le profil du compte.
@MainActor
@Observable
public final class ModeleSeancesPrevues {
    @ObservationIgnored private let application: Application
    public private(set) var ecran = EcranSeancesPrevues(mode: "auto", aujourdHui: nil, noteAujourdHui: "", actionAujourdHui: nil, avenir: [], jours: [], note: "", programmes: [], programmesJours: [])

    public init(application: Application) {
        self.application = application
        relire()
    }

    private func calculs(_ profil: [String: JSONValeur]? = nil) -> Calculs? {
        guard let c = application.depot?.coffre else { return nil }
        return Calculs(journees: c.journees, profil: profil ?? c.profil, programmes: c.programmes, seances: c.seances, aujourdHui: application.aujourdHui())
    }

    public func relire() {
        if let c = calculs() { ecran = c.ecranSeancesPrevues() }
    }

    private func geste(_ f: (Calculs, inout [String: JSONValeur]) -> Void) {
        guard let depot = application.depot, let c = calculs() else { return }
        depot.modifierProfil { profil in f(c, &profil) }
        relire()
    }

    public func choisirMode(_ mode: String) { geste { c, p in c.choisirModeSeances(mode, profil: &p) } }
    public func basculerJour(_ w: Int) { geste { c, p in c.basculerJourSeance(w, profil: &p) } }
    public func choisirProgramme(jour w: Int, id: String) { geste { c, p in c.choisirProgrammeJour(w, id, profil: &p) } }
    public func definirSeanceDuJour(_ oui: Bool) {
        let auj = application.aujourdHui()
        geste { c, p in
            Calculs.definirSeanceDuJour(oui, profil: &p, aujourdHui: auj) { essai in
                Calculs(journees: c.journees, profil: essai, programmes: c.programmes, seances: c.seances, aujourdHui: auj)
            }
        }
    }
}
