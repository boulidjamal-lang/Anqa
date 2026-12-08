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

    public private(set) var jour: String
    public private(set) var titre = ""
    public private(set) var sousTitre = ""
    public private(set) var cibles: Cibles
    public private(set) var totaux = Totaux()
    public private(set) var sections: [Section] = []
    /// Ce qu'on vient de faire et qu'on peut encore annuler : un aliment retiré, un repas repris.
    public private(set) var annulation: Annulation?
    public private(set) var question: QuestionAliment?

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
    nonisolated static func quantite(_ aliment: JSONValeur) -> String {
        let g = MathJS.nombre(aliment["grams"], ou: 0)
        if g <= 0 { return "" }
        return nombre(g, decimales: 1) + "\u{a0}" + (aliment["unite"] == .texte("ml") ? "ml" : "g")
    }

    /// Un nombre écrit à la française : virgule, espace entre les milliers, pas de décimales inutiles.
    nonisolated public static func nombre(_ x: Double, decimales: Int = 0) -> String {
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

    nonisolated private static let jours = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
    nonisolated private static let mois = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

    /// Le jour en toutes lettres : « Aujourd'hui » et, dessous, « mardi 8 décembre ».
    nonisolated static func titres(_ jour: String, aujourdHui: String) -> (String, String) {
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
        annulation = nil
        rafraichir()
    }

    /// Note un aliment tapé à la main dans un repas. Rend `nil` si c'est fait, sinon ce qui manque.
    public func noter(_ saisie: Repas.Saisie, repas: String) -> String? {
        guard let depot = application.depot else { return "Connecte-toi pour noter un repas." }
        guard let aliment = Repas.alimentManuel(saisie) else { return "Renseigne un nom et une quantité." }
        let ou = Repas.ordre.contains(repas) ? repas : "lunch"
        depot.ajouterAliment(aliment, jour: jour, repas: ou)
        annulation = nil
        if let valeur = Repas.inhabituel(aliment) {
            question = QuestionAliment(texte: Repas.question(aliment, valeur), jour: jour, repas: ou, aliment: aliment)
        }
        rafraichir()
        return nil
    }

    /// Retire un aliment ; il reste annulable quelques secondes.
    public func retirer(repas: String, rang: Int) {
        guard let depot = application.depot, let aliment = depot.retirerAliment(jour: jour, repas: repas, rang: rang) else { return }
        let nom = aliment["name"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "Aliment"
        annulation = Annulation(jour: jour, quoi: .retrait(repas: repas, rang: rang, aliment: aliment), texte: "« " + nom + " » retiré")
        rafraichir()
    }

    /// La fiche de la quantité d'un aliment noté, à modifier (`ouvrirPoidsAliment`).
    public func edition(repas: String, rang: Int) -> EditionQuantite? {
        application.depot?.edition(jour: jour, repas: repas, rang: rang)
    }

    /// Enregistre la quantité (et l'unité) modifiées. Rend `false` si ce qui est tapé n'est pas une quantité. Une
    /// valeur hors de l'ordinaire pose la question : garder, ou revenir à la quantité d'avant.
    @discardableResult
    public func changerQuantite(_ fiche: EditionQuantite) -> Bool {
        guard let depot = application.depot, fiche.quantite != nil else { return false }
        if let avant = depot.changerQuantite(fiche, jour: jour),
           let liste = depot.coffre.journees[jour]?["meals"]?[fiche.repas]?.liste, liste.indices.contains(fiche.rang),
           case let apres = liste[fiche.rang],
           let texte = Repas.questionQuantite(avant: avant, apres: apres) {
            question = QuestionAliment(texte: texte, jour: jour, repas: fiche.repas, aliment: apres, avant: avant)
        }
        rafraichir()
        return true
    }

    /// Duplique un aliment, juste sous lui.
    public func dupliquer(repas: String, rang: Int) {
        application.depot?.dupliquerAliment(jour: jour, repas: repas, rang: rang)
        rafraichir()
    }

    /// Propose d'annuler ce que la feuille d'ajout vient de faire (un repas repris).
    public func proposer(_ a: Annulation?) {
        annulation = a
        rafraichir()
    }

    /// Défait ce qu'on vient de faire : remet l'aliment retiré, ou retire le repas repris.
    public func annuler() {
        guard let a = annulation, let depot = application.depot else { return }
        switch a.quoi {
        case .retrait(let repas, let rang, let aliment): depot.remettreAliment(aliment, jour: a.jour, repas: repas, rang: rang)
        case .reprise(let repas, let aliments, let eau): depot.annulerReprise(aliments, jour: a.jour, repas: repas, eau: eau)
        }
        annulation = nil
        rafraichir()
    }

    public func oublierAnnulation() { annulation = nil }

    /// La réponse à la question d'une valeur hors de l'ordinaire : on garde, ou on défait (l'aliment tout juste noté
    /// est retiré ; la quantité modifiée redevient celle d'avant).
    public func repondre(garder: Bool) {
        guard let q = question else { return }
        question = nil
        if garder { return }
        guard let depot = application.depot else { return }
        if let rang = (depot.coffre.journees[q.jour]?["meals"]?[q.repas]?.liste ?? []).lastIndex(of: q.aliment) {
            if let avant = q.avant {
                depot.retablirAliment(avant, jour: q.jour, repas: q.repas, rang: rang)
            } else {
                depot.retirerAliment(jour: q.jour, repas: q.repas, rang: rang)
            }
        }
        rafraichir()
    }
}
