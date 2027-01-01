import Foundation
import Observation

/// La première connexion, le bilan initial (`modal-bienvenue`) : sexe, âge, taille, poids, activité habituelle, objectif. Sans ces
/// informations, l'objectif de calories est celui de personne (175 cm, 25 ans, homme, 70 kg). Le marqueur `onboarding` vit dans le
/// profil : il est synchronisé avec le compte.
public enum BilanInitial {
    /// Le niveau d'activité : les pas par jour qui servent les jours où les pas ne sont pas notés.
    public static let activites: [(pas: Int, titre: String, sous: String)] = [
        (3000, "Sédentaire", "Bureau, peu de déplacements"), (6000, "Légèrement actif", "Quelques marches dans la journée"),
        (10000, "Actif", "Beaucoup debout ou en déplacement"), (14000, "Très actif", "Métier physique")
    ]

    public static let objectifs: [(cle: String, titre: String, sous: String)] = [
        ("seche", "Sèche", "Perdre du gras · environ 20 % sous tes besoins"), ("maintien", "Maintien", "Garder ton poids · à l'équilibre"),
        ("masse", "Prise de masse", "Prendre du muscle · environ 15 % au-dessus"), ("recomposition", "Recomposition", "Moins de gras, plus de muscle · à l'équilibre, protéines hautes")
    ]

    /// Les mêmes objectifs, dits comme on les pense : la première question du profil.
    public static let buts: [(cle: String, titre: String, sous: String)] = [
        ("seche", "Perdre du gras", "Sèche : manger un peu moins que tu ne dépenses"), ("masse", "Prendre du muscle", "Prise de masse : manger un peu plus, et soulever plus lourd"),
        ("maintien", "Garder mon poids", "Maintien : manger autant que tu dépenses"), ("recomposition", "Les deux à la fois", "Recomposition : moins de gras, plus de muscle, plus lentement")
    ]

    /// Le centre d'intérêt de « Premiers pas » : tous, tant que la personne n'a pas choisi.
    public static let interets = ["nutrition", "muscu", "cardio"]

    /// Ce que le formulaire de la première étape reproche à ce qui est saisi, ou `nil` (`onbSuivant(2)`).
    public static func erreurIdentite(genre: String?, age: String, taille: String, poids: String) -> String? {
        let a = nombre(age), t = nombre(taille), p = nombre(poids)
        if genre == nil { return "Choisis une réponse pour le sexe." }
        if !(a >= 14 && a <= 100) { return "Renseigne un âge entre 14 et 100 ans." }
        if !(t >= 120 && t <= 230) { return "Renseigne une taille entre 120 et 230 cm." }
        if !(p >= 30 && p <= 300) { return "Renseigne un poids entre 30 et 300 kg." }
        return nil
    }

    /// Le poids visé se demande quand on veut en changer.
    public static func poidsSeVise(_ objectif: String?) -> Bool { objectif != nil && objectif != "maintien" }

    /// Ce que le poids visé a d'impossible, ou `nil` ; vide : on n'en veut pas.
    public static func erreurPoidsVise(_ vise: String, objectif: String?, taille: String, poids: String) -> String? {
        guard poidsSeVise(objectif), !vise.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let v = nombre(vise), p = nombre(poids), t = nombre(taille) / 100
        func kg(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 1) + " kg" }
        if !(v >= 30 && v <= 300) { return "Renseigne un poids visé entre 30 et 300 kg, ou laisse-le vide." }
        if objectif == "seche" && v >= p { return "Pour perdre du gras, vise moins que tes \(kg(p))." }
        if objectif == "masse" && v <= p { return "Pour prendre du muscle, vise plus que tes \(kg(p))." }
        // Sous un IMC de 18,5 : de la maigreur, déconseillé pour la santé (y remonter reste permis).
        let plancher = (18.5 * t * t).rounded(.up)
        if v < p && v < 18.5 * t * t { return "C'est trop maigre pour ta taille : vise au moins \(kg(plancher))." }
        return nil
    }

    /// Un champ saisi, lu comme `Number(…)` : la virgule française passe pour un point ; vide ou illisible : 0 / NaN.
    static func nombre(_ texte: String) -> Double {
        let t = texte.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return t.isEmpty ? 0 : (Double(t) ?? .nan)
    }

    /// Ce qui s'affiche à la dernière étape : l'objectif, et d'où il vient (`onbCalculerApercu`).
    public struct Apercu: Equatable, Sendable {
        /// « 2 140 ».
        public let cible: String
        public let lignes: [(libelle: String, valeur: String)]
        /// Ce qui est dit quand l'objectif a été relevé au plancher, ou quand la sèche n'a pas tout son déficit.
        public let plancher: String?
        /// Le calcul, ligne par ligne : ce que le corps dépense, ce que le but y change, l'objectif.
        public var compte: [(libelle: String, valeur: String)] = []
        /// « 158 g de protéines, 204 g de glucides, 59 g de lipides ».
        public var macros = ""
        /// « À ce rythme, tu arrives à 72 kg en avril. » ; `nil` sans poids visé, ou quand le poids n'est pas ce qui change.
        public var arrivee: String?

        public static func == (a: Apercu, b: Apercu) -> Bool {
            a.cible == b.cible && a.plancher == b.plancher && a.lignes.count == b.lignes.count && zip(a.lignes, b.lignes).allSatisfy { $0.libelle == $1.libelle && $0.valeur == $1.valeur }
        }
    }

    /// L'objectif d'une personne : calculé avec la vraie fonction de l'appli plutôt qu'une formule copiée.
    static func apercu(genre: String, age: Double, taille: Double, poids: Double, pas: Int, objectif: String, vise: Double? = nil, aujourdHui: String) -> Apercu {
        let profil: [String: JSONValeur] = ["height": .nombre(taille), "age": .nombre(age), "gender": .texte(genre)]
        let c = Calculs(journees: [:], profil: profil, aujourdHui: aujourdHui)
        let jour: JSONValeur = .objet(["weight": .nombre(poids), "steps": .nombre(Double(pas)), "workouts": .liste([]), "goal": .texte(objectif)])
        let t = c.cibles(journee: jour, jour: aujourdHui)
        func n(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 0) }
        let lignes: [(libelle: String, valeur: String)] = [("Métabolisme de base", n(t.metabolisme) + " kcal"), ("Dépense estimée", n(t.depense) + " kcal"),
                                                           ("Protéines", n(t.proteines) + " g"), ("Glucides", n(t.glucides) + " g"), ("Lipides", n(t.lipides) + " g")]
        let plancher: String? = !t.sousPlancher ? nil : t.plancherRaison == "minimum"
            ? "Ton objectif ne descend pas sous \(n(t.cible)) kcal, le minimum conseillé pour rester en forme."
            : "Ton objectif ne descend pas sous ton métabolisme de base : en dessous, tu perdrais surtout du muscle et de l'énergie."
        let notes = [t.noteDeficit, plancher].compactMap { $0 }
        var a = Apercu(cible: n(t.cible), lignes: lignes, plancher: notes.isEmpty ? nil : notes.joined(separator: " "))
        // L'écart de chaque jour, et ce qu'il donne sur la balance (7 700 kcal par kilo de gras).
        let ecart = t.cible.rounded() - t.depense.rounded(), kilos = (abs(ecart) * 7 / 7700 * 10).rounded() / 10
        let parSemaine = JSONValeur.nombreFr(kilos, decimales: 1) + " kg par semaine"
        a.compte = [("Ton corps dépense", n(t.depense) + " kcal"),
                    (kilos < 0.1 ? "Pour garder ton poids" : ecart < 0 ? "Pour perdre environ " + parSemaine : "Pour prendre environ " + parSemaine,
                     abs(ecart) < 1 ? "0" : (ecart < 0 ? "− " : "+ ") + n(abs(ecart))),
                    ("Ton objectif", n(t.cible) + " kcal")]
        if let vise, (vise < poids) == (ecart < 0), kilos >= 0.1 {
            let dans = abs(vise - poids) * 7700 / abs(ecart), but = JSONValeur.nombreFr(vise, decimales: 1) + " kg"
            let d = LectureBut.date(dans: dans, aujourdHui: aujourdHui)
            a.arrivee = dans > 365 ? "À ce rythme, il faut plus d'un an pour arriver à \(but)." : "À ce rythme, tu arrives à \(but) \(d.avant)\(d.texte)."
        }
        a.macros = "\(n(t.proteines)) g de protéines, \(n(t.glucides)) g de glucides, \(n(t.lipides)) g de lipides."
        return a
    }
}

extension Depot {
    /// Valide le bilan initial (`onbTerminer`) : le profil reçoit le sexe, l'âge, la taille, les pas habituels et le marqueur
    /// `onboarding` ; le poids et l'objectif vivent dans la journée, pas dans le profil (l'historique reste intact quand ils changent).
    public func terminerBilanInitial(genre: String, age: Double, taille: Double, poids: Double, pas: Int, objectif: String, jour: String) {
        modifierProfil { p in
            p["gender"] = .texte(genre)
            p["age"] = .nombre(age)
            p["height"] = .nombre(taille)
            p["pasHabituels"] = .nombre(Double(pas))
            p["onboarding"] = .texte(Depot.horodatageISO(maintenant()))
            // La carte « Premiers pas » s'affiche même si le choix d'un centre d'intérêt reste vide : tous les centres d'intérêt.
            p["premiersPas"] = .objet(["interets": .liste(BilanInitial.interets.map { .texte($0) }), "masque": .bool(false)])
        }
        modifierJournee(jour) { j in
            j["weight"] = .nombre(poids)
            j["goal"] = .texte(objectif)
        }
    }

    /// Le poids à atteindre, celui que suit Progrès ; `nil` : plus de but chiffré.
    func fixerPoidsVise(_ v: Double?) {
        guard v != nil || MathJS.vrai(coffre.profil["poidsVise"]) else { return }
        modifierProfil { $0["poidsVise"] = v.map { .nombre($0) } ?? .nul }
    }

    /// Une date ISO 8601 avec millisecondes, en UTC (`toISOString`) : `maintenant` est en secondes (ou millisecondes) depuis 1970.
    static func horodatageISO(_ t: Double) -> String {
        let secondes = t > 1e11 ? t / 1000 : t
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: Date(timeIntervalSince1970: secondes))
    }
}

/// Le questionnaire de la première connexion, étape par étape.
@MainActor
@Observable
public final class ModeleBilanInitial {
    /// 1 : le but ; 2 : toi ; 3 : ton quotidien ; 4 : ce que tu veux suivre ; 5 : « C'est prêt ».
    public private(set) var etape = 1
    /// Une réponse donnée ou changée : le reproche d'avant s'efface. (Un champ qui perd le clavier réécrit la même valeur : il reste.)
    public var genre: String? { didSet { if genre != oldValue { erreur = "" } } }
    public var age = "" { didSet { if age != oldValue { erreur = "" } } }
    public var taille = "" { didSet { if taille != oldValue { erreur = "" } } }
    public var poids = "" { didSet { if poids != oldValue { erreur = "" } } }
    /// Le poids à atteindre ; vide : pas de but chiffré.
    public var vise = "" { didSet { if vise != oldValue { erreur = "" } } }
    public var pas: Int? { didSet { if pas != oldValue { erreur = "" } } }
    public var objectif: String? { didSet { if objectif != oldValue { erreur = "" } } }
    /// Ce que la personne veut suivre : la première journée ne parle que de ça.
    public var interets: Set<String> = Set(BilanInitial.interets) { didSet { if interets != oldValue { erreur = "" } } }
    public private(set) var erreur = ""
    public private(set) var apercu: BilanInitial.Apercu?
    @ObservationIgnored private let application: Application

    public init(application: Application) {
        self.application = application
        // Pré-remplissage : si un profil partiel existe déjà, autant ne pas faire retaper ce qu'on sait.
        let c = Calculs(coffre: application.depot?.coffre ?? Coffre(), aujourdHui: application.aujourdHui())
        let p = application.depot?.coffre.profil ?? [:]
        let a = MathJS.nombre(p["age"]), h = MathJS.nombre(p["height"]), w = c.dernierPoidsConnu(application.aujourdHui())
        if a.isFinite, a > 0, a != 25 { age = JSONValeur.chaineJS(a) }
        // Avec la virgule du clavier français : « 74,1 ».
        func ecrit(_ x: Double) -> String { JSONValeur.chaineJS(x).replacingOccurrences(of: ".", with: ",") }
        if h.isFinite, h > 0, h != 175 { taille = ecrit(h) }
        if w != 70 { poids = ecrit(w) }
        if let v = c.poidsViseSur { vise = ecrit(v) }
    }

    public static let derniere = 5
    public var libelleEtape: String { etape < Self.derniere ? "Étape \(etape) sur \(Self.derniere - 1)" : "C'est prêt" }
    public var avancement: Double { Double(etape) / Double(Self.derniere) }

    /// Ce que le corps brûle au repos (« 1 700 »), dès que l'âge, la taille et le poids sont là.
    public var auRepos: String? {
        guard let g = genre, BilanInitial.erreurIdentite(genre: g, age: age, taille: taille, poids: poids) == nil else { return nil }
        let t = calcul("maintien", pas: 0).lignes.first?.valeur
        return t?.replacingOccurrences(of: " kcal", with: "")
    }

    /// Le poids visé retenu : celui qui est écrit, si le but s'y prête.
    private var poidsVise: Double? {
        let v = BilanInitial.nombre(vise)
        return BilanInitial.poidsSeVise(objectif) && v > 0 ? MathJS.arrondi(v * 10) / 10 : nil
    }

    private func calcul(_ objectif: String, pas: Int) -> BilanInitial.Apercu {
        BilanInitial.apercu(genre: genre ?? "m", age: BilanInitial.nombre(age), taille: BilanInitial.nombre(taille), poids: BilanInitial.nombre(poids), pas: pas, objectif: objectif, vise: poidsVise,
                            aujourdHui: application.aujourdHui())
    }

    /// Passe à l'étape `cible` si ce qui précède est valable (`onbSuivant`).
    public func aller(_ cible: Int) {
        if cible > etape {
            if cible == 2 && objectif == nil { erreur = "Choisis ce que tu veux."; return }
            if cible == 3, let e = BilanInitial.erreurIdentite(genre: genre, age: age, taille: taille, poids: poids) ?? BilanInitial.erreurPoidsVise(vise, objectif: objectif, taille: taille, poids: poids) { erreur = e; return }
            if cible == 4 && pas == nil { erreur = "Choisis la journée qui ressemble à la tienne."; return }
            if cible == 5 {
                if interets.isEmpty { erreur = "Choisis au moins une chose à suivre."; return }
                apercu = calcul(objectif ?? "maintien", pas: pas ?? 0)
            }
        }
        erreur = ""
        etape = cible
    }

    /// Valide : le profil et la journée d'aujourd'hui sont écrits, le questionnaire ne reviendra plus.
    public func terminer() {
        guard let depot = application.depot, let g = genre, let p = pas, let o = objectif else { return }
        depot.terminerBilanInitial(genre: g, age: BilanInitial.nombre(age), taille: BilanInitial.nombre(taille), poids: BilanInitial.nombre(poids), pas: p, objectif: o, jour: application.aujourdHui())
        depot.fixerPoidsVise(poidsVise)
        application.profilModifieParLeBilan()
        application.choisirInterets(Array(interets))
    }
}
