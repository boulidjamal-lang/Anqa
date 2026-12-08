import Foundation
import Observation

/// L'écran « Repas du jour », sans son dessin : ce qu'il montre et ce qu'on peut y faire.
///
/// Les chiffres viennent des mêmes calculs que l'appli web (`Calculs`), et ce qui est noté prend la même forme
/// (`Repas`) : la même journée s'affiche pareil dans les deux applis.
@MainActor
@Observable
public final class ModeleRepas {
    public struct Aliment: Identifiable, Equatable, Sendable {
        public let id: String
        public let repas: String
        public let rang: Int
        public let nom: String
        /// « 150 g », « 25 cl »…
        public let quantite: String
        public let kcal: Double
    }

    public struct Section: Identifiable, Equatable, Sendable {
        /// « breakfast », « lunch », « snack », « dinner ».
        public let id: String
        public let titre: String
        public let kcal: Double
        public let aliments: [Aliment]
    }

    /// Un aliment qu'on vient de retirer, tant qu'on peut encore annuler.
    public struct Retrait: Equatable, Sendable {
        public let jour: String
        public let repas: String
        public let rang: Int
        public let aliment: JSONValeur
        public var texte: String { "« " + (aliment["name"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "Aliment") + " » retiré" }
    }

    public private(set) var jour: String
    public private(set) var titre = ""
    public private(set) var sousTitre = ""
    public private(set) var cibles: Cibles
    public private(set) var totaux = Totaux()
    public private(set) var sections: [Section] = []
    public private(set) var retrait: Retrait?

    @ObservationIgnored private let application: Application

    public init(application: Application) {
        self.application = application
        let aujourdHui = application.aujourdHui()
        jour = aujourdHui
        cibles = Calculs(journees: [:], profil: Coffre.profilDeDepart, aujourdHui: aujourdHui).cibles(jour: aujourdHui)
        rafraichir()
    }

    /// Ce qu'il reste à manger aujourd'hui (négatif : l'objectif est dépassé).
    public var reste: Double { cibles.cible - totaux.kcal }
    public var estAujourdHui: Bool { jour == application.aujourdHui() }
    /// La part de l'objectif déjà mangée, de 0 à 1.
    public var avancement: Double { cibles.cible > 0 ? min(1, max(0, totaux.kcal / cibles.cible)) : 0 }

    /// Relit les données (à appeler quand `application.version` bouge, ou que le jour change).
    public func rafraichir() {
        let aujourdHui = application.aujourdHui()
        let coffre = application.depot?.coffre ?? Coffre()
        let journee = JSONValeur.objet(Coffre.journeeOuverte(coffre.journees[jour]))
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        cibles = calculs.cibles(jour: jour)
        totaux = Calculs.totaux(journee)
        sections = Repas.ordre.map { repas in
            let liste = journee["meals"]?[repas]?.liste ?? []
            return Section(id: repas, titre: Repas.libelles[repas] ?? repas, kcal: Calculs.kcalRepas(journee, repas), aliments: liste.enumerated().map { rang, a in
                Aliment(id: "\(repas)-\(rang)-\(a.canonique.hashValue)", repas: repas, rang: rang, nom: a["name"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "Aliment",
                        quantite: ModeleRepas.quantite(a), kcal: MathJS.arrondi(MathJS.nombre(a["kcal"], ou: 0)))
            })
        }
        (titre, sousTitre) = ModeleRepas.titres(jour, aujourdHui: aujourdHui)
    }

    /// La quantité d'un aliment telle qu'on la lit : « 150 g », « 82,5 g », « 250 ml ».
    static func quantite(_ aliment: JSONValeur) -> String {
        let g = MathJS.nombre(aliment["grams"], ou: 0)
        if g <= 0 { return "" }
        return nombre(g, decimales: 1) + "\u{a0}" + (aliment["unite"] == .texte("ml") ? "ml" : "g")
    }

    /// Un nombre écrit à la française : virgule, espace entre les milliers, pas de décimales inutiles.
    public static func nombre(_ x: Double, decimales: Int = 0) -> String {
        guard x.isFinite else { return "–" }
        let p = pow(10, Double(decimales))
        let arrondi = MathJS.arrondi(abs(x) * p) / p
        let entier = arrondi.rounded(.down)
        var chiffres = String(format: "%.0f", entier)
        var groupes: [String] = []
        while chiffres.count > 3 {
            groupes.insert(String(chiffres.suffix(3)), at: 0)
            chiffres.removeLast(3)
        }
        groupes.insert(chiffres, at: 0)
        var s = groupes.joined(separator: "\u{a0}")
        if decimales > 0 {
            var fraction = String(format: "%.0f", MathJS.arrondi((arrondi - entier) * p))
            while fraction.count < decimales { fraction = "0" + fraction }
            while fraction.hasSuffix("0") { fraction.removeLast() }
            if !fraction.isEmpty { s += "," + fraction }
        }
        return (x < 0 && arrondi != 0 ? "−" : "") + s
    }

    private static let jours = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
    private static let mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

    /// Le jour en toutes lettres : « Aujourd'hui » et, dessous, « mardi 8 décembre ».
    static func titres(_ jour: String, aujourdHui: String) -> (String, String) {
        guard let n = Jours.numero(jour), let w = Calculs.jourSemaine(jour) else { return (jour, "") }
        let (_, m, j) = Jours.civil(n)
        let date = "\(jours[w]) \(j == 1 ? "1er" : String(j)) \(mois[m - 1])"
        switch Jours.ecart(de: aujourdHui, a: jour) ?? 99 {
        case 0: return ("Aujourd'hui", date)
        case -1: return ("Hier", date)
        case 1: return ("Demain", date)
        default: return (date.prefix(1).uppercased() + date.dropFirst(), "")
        }
    }

    // MARK: Les gestes

    public func reculer() { aller(Jours.decaler(jour, -1)) }
    public func avancer() { aller(Jours.decaler(jour, 1)) }
    public func revenirAujourdHui() { aller(application.aujourdHui()) }

    public func aller(_ nouveau: String) {
        guard Jours.numero(nouveau) != nil else { return }
        jour = nouveau
        retrait = nil
        rafraichir()
    }

    /// Note un aliment tapé à la main dans un repas. Rend `nil` si c'est fait, sinon ce qui manque.
    public func noter(_ saisie: Repas.Saisie, repas: String) -> String? {
        guard let depot = application.depot else { return "Connecte-toi pour noter un repas." }
        guard let aliment = Repas.alimentManuel(saisie) else { return "Renseigne un nom et une quantité." }
        depot.ajouterAliment(aliment, jour: jour, repas: Repas.ordre.contains(repas) ? repas : "lunch")
        retrait = nil
        rafraichir()
        return nil
    }

    /// Retire un aliment ; il reste annulable jusqu'au geste suivant.
    public func retirer(repas: String, rang: Int) {
        guard let depot = application.depot, let aliment = depot.retirerAliment(jour: jour, repas: repas, rang: rang) else { return }
        retrait = Retrait(jour: jour, repas: repas, rang: rang, aliment: aliment)
        rafraichir()
    }

    /// Remet l'aliment qu'on vient de retirer.
    public func annulerRetrait() {
        guard let r = retrait, let depot = application.depot else { return }
        depot.remettreAliment(r.aliment, jour: r.jour, repas: r.repas, rang: r.rang)
        retrait = nil
        rafraichir()
    }

    public func oublierRetrait() { retrait = nil }
}
