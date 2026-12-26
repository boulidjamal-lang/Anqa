import Foundation
import Observation

/// Ce que l'écran Profil montre du compte : l'objectif en vigueur, l'ajustement d'après la balance, et ce qui sert
/// aux calculs — le sexe, l'âge, la taille.
public struct FicheProfil: Equatable, Sendable {
    public struct Objectif: Identifiable, Equatable, Sendable {
        public let id: String
        public let nom: String
    }

    /// Les objectifs proposés, dans l'ordre de l'appli web.
    public static let objectifs = [
        Objectif(id: "maintien", nom: "Maintien"), Objectif(id: "recomposition", nom: "Recomposition (muscle + perte de gras)"),
        Objectif(id: "seche", nom: "Sèche"), Objectif(id: "masse", nom: "Prise de masse")
    ]
    public static let noteObjectif = "Reste actif jusqu'à ce que tu le changes — l'historique passé n'est jamais réécrit."
    public static let noteRecomposition = "Calories du maintien, protéines de sèche : prendre du muscle et perdre du gras à la fois, si tu progresses encore en charge."

    /// L'objectif en vigueur aujourd'hui (`dernierObjectifConnu`) : « maintien », « recomposition », « seche », « masse ».
    public let objectif: String
    /// L'objectif suit la balance (`ajustementActif`) ; sans accès Pro, le réglage n'est pas proposé.
    public let suitLaBalance: Bool
    public let balanceReglable: Bool
    /// Où en est l'ajustement cette semaine (`texteAjustement`).
    public let noteBalance: String
    /// Pourquoi la sèche n'a pas tout son déficit (personne déjà mince, ou mineure) ; rien sinon.
    public let noteDeficit: String?
    /// « m » ou « f ».
    public let sexe: String
    /// L'âge et la taille (cm) tels que les champs les montrent : ceux du profil, sinon ceux que les calculs prennent
    /// par défaut (25 ans, 175 cm).
    public let age: String
    public let taille: String

    public init(coffre: Coffre, aujourdHui: String, accesPro: Bool = true) {
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui, accesPro: accesPro)
        let o = calculs.dernierObjectifConnu(aujourdHui)
        objectif = o.texte ?? o.chaineJS
        balanceReglable = accesPro
        suitLaBalance = coffre.profil["ajustementBalance"] != .bool(false) && accesPro
        noteBalance = calculs.texteAjustement()
        noteDeficit = objectif == "seche" ? calculs.noteDeficit(calculs.dernierPoidsConnu(aujourdHui)) : nil
        sexe = coffre.profil["gender"] == .texte("f") ? "f" : "m"
        age = FicheProfil.champ(coffre.profil["age"]) ?? "25"
        taille = FicheProfil.champ(coffre.profil["height"]) ?? "175"
    }

    /// Une valeur du profil telle qu'un champ la montre (`remplirInfosPersonnelles`), avec la virgule ; rien si elle
    /// manque.
    static func champ(_ v: JSONValeur?) -> String? {
        guard let v, !v.estNul, v != .texte("") else { return nil }
        return v.chaineJS.replacingOccurrences(of: ".", with: ",")
    }
}

extension Depot {
    /// Change l'objectif (`changerObjectif`) : il vaut à partir d'aujourd'hui, quel que soit le jour affiché ; les
    /// journées passées gardent celui qui était en vigueur.
    public func changerObjectif(_ objectif: String, aujourdHui: String) {
        modifierJournee(aujourdHui) { j in j["goal"] = .texte(objectif) }
    }

    /// L'objectif suit ou non la balance (`basculerAjustementBalance`) : seul le refus est noté dans le profil.
    public func suivreLaBalance(_ actif: Bool) {
        modifierProfil { p in p["ajustementBalance"] = actif ? nil : .bool(false) }
    }

    /// Le sexe, l'âge et la taille (`sauvegarderParametresGlobaux`). Un âge hors de 10 à 110 ans, une taille hors de
    /// 100 à 250 cm, ou rien de tapé : la valeur connue reste.
    public func noterCorps(sexe: String, age: String, taille: String) {
        func tape(_ t: String) -> Double { JSONValeur.nombreDepuisTexte(t.replacingOccurrences(of: ",", with: ".")) }
        modifierProfil { p in
            p["gender"] = .texte(sexe == "f" ? "f" : "m")
            let a = tape(age), t = tape(taille)
            if a >= 10 && a <= 110 { p["age"] = .nombre(a) }
            if t >= 100 && t <= 250 { p["height"] = .nombre(t) }
        }
    }
}

/// L'écran Profil, sans son dessin : l'objectif, l'ajustement d'après la balance, le sexe, l'âge et la taille.
@MainActor
@Observable
public final class ModeleProfil {
    public private(set) var fiche: FicheProfil
    /// Ce qui est tapé dans les champs de l'âge et de la taille ; enregistré par `enregistrerCorps`.
    public var age: String
    public var taille: String

    @ObservationIgnored private let application: Application

    public init(application: Application) {
        self.application = application
        let lue = FicheProfil(coffre: application.depot?.coffre ?? Coffre(), aujourdHui: application.aujourdHui())
        fiche = lue
        age = lue.age
        taille = lue.taille
    }

    /// Relit le compte (à appeler quand `application.version` bouge). Les champs reprennent ce qui est enregistré.
    public func rafraichir() {
        fiche = FicheProfil(coffre: application.depot?.coffre ?? Coffre(), aujourdHui: application.aujourdHui())
        age = fiche.age
        taille = fiche.taille
    }

    public func choisirObjectif(_ objectif: String) {
        guard FicheProfil.objectifs.contains(where: { $0.id == objectif }), objectif != fiche.objectif else { return }
        application.depot?.changerObjectif(objectif, aujourdHui: application.aujourdHui())
        rafraichir()
    }

    public func suivreLaBalance(_ actif: Bool) {
        guard fiche.balanceReglable, actif != fiche.suitLaBalance else { return }
        application.depot?.suivreLaBalance(actif)
        rafraichir()
    }

    public func choisirSexe(_ sexe: String) {
        guard sexe != fiche.sexe else { return }
        application.depot?.noterCorps(sexe: sexe, age: age, taille: taille)
        rafraichir()
    }

    /// Enregistre l'âge et la taille tapés ; une valeur impossible est oubliée, le champ reprend celle d'avant.
    public func enregistrerCorps() {
        guard age != fiche.age || taille != fiche.taille else { return }
        application.depot?.noterCorps(sexe: fiche.sexe, age: age, taille: taille)
        rafraichir()
    }
}
