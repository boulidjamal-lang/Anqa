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

        public static func == (a: Apercu, b: Apercu) -> Bool {
            a.cible == b.cible && a.plancher == b.plancher && a.lignes.count == b.lignes.count && zip(a.lignes, b.lignes).allSatisfy { $0.libelle == $1.libelle && $0.valeur == $1.valeur }
        }
    }

    /// L'objectif d'une personne : calculé avec la vraie fonction de l'appli plutôt qu'une formule copiée.
    static func apercu(genre: String, age: Double, taille: Double, poids: Double, pas: Int, objectif: String, aujourdHui: String) -> Apercu {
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
        return Apercu(cible: n(t.cible), lignes: lignes, plancher: notes.isEmpty ? nil : notes.joined(separator: " "))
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
    /// 1 : identité ; 2 : activité ; 3 : objectif ; 4 : « C'est prêt ».
    public private(set) var etape = 1
    public var genre: String?
    public var age = ""
    public var taille = ""
    public var poids = ""
    public var pas: Int?
    public var objectif: String?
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
    }

    public var libelleEtape: String { etape < 4 ? "Étape \(etape) sur 3" : "Ton objectif est prêt" }
    public var avancement: Double { Double(etape) * 0.25 }

    /// Passe à l'étape `cible` si ce qui précède est valable (`onbSuivant`).
    public func aller(_ cible: Int) {
        if cible > etape {
            if cible == 2, let e = BilanInitial.erreurIdentite(genre: genre, age: age, taille: taille, poids: poids) { erreur = e; return }
            if cible == 3 && pas == nil { erreur = "Choisis ton niveau d'activité."; return }
            if cible == 4 {
                guard let o = objectif else { erreur = "Choisis un objectif."; return }
                apercu = BilanInitial.apercu(genre: genre ?? "m", age: BilanInitial.nombre(age), taille: BilanInitial.nombre(taille), poids: BilanInitial.nombre(poids),
                                             pas: pas ?? 0, objectif: o, aujourdHui: application.aujourdHui())
            }
        }
        erreur = ""
        etape = cible
    }

    /// Valide : le profil et la journée d'aujourd'hui sont écrits, le questionnaire ne reviendra plus.
    public func terminer() {
        guard let depot = application.depot, let g = genre, let p = pas, let o = objectif else { return }
        depot.terminerBilanInitial(genre: g, age: BilanInitial.nombre(age), taille: BilanInitial.nombre(taille), poids: BilanInitial.nombre(poids), pas: p, objectif: o, jour: application.aujourdHui())
        application.profilModifieParLeBilan()
        // Juste après le bilan : « Par où veux-tu commencer ? ».
        application.interetsAChoisir = true
    }
}
