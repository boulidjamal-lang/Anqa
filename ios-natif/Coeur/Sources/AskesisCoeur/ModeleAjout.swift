import Foundation
import Observation

/// Ce qu'on peut encore annuler d'un toucher, quelques secondes : un aliment retiré, un repas repris.
public struct Annulation: Equatable, Sendable {
    enum Quoi: Equatable, Sendable {
        case retrait(repas: String, rang: Int, aliment: JSONValeur)
        case reprise(repas: String, aliments: [JSONValeur], eau: Double)
    }

    public let jour: String
    let quoi: Quoi
    /// « « Riz basmati » retiré », « Déjeuner repris : 3 aliments ».
    public let texte: String
}

/// Une question posée après un ajout hors de l'ordinaire (2 400 kcal pour un seul aliment : faute de frappe ?).
/// L'aliment est déjà noté : on le garde, ou on le retire.
public struct QuestionAliment: Equatable, Sendable {
    public let texte: String
    let jour: String
    let repas: String
    let aliment: JSONValeur
}

/// La portion d'un aliment en cours de réglage (`basculerPortion`) : « − » et « + », quelques quantités toutes
/// prêtes, les calories et les macros qui suivent.
public struct Portion: Equatable, Sendable, Identifiable {
    public var id: String { cle }
    public let cle: String
    public let nom: String
    /// « g » ou « ml ».
    public let unite: String
    /// Les quantités proposées : l'habituelle, sa moitié, une fois et demie, le double.
    public let choix: [Double]
    public private(set) var quantite: Double
    /// Ce que montre le champ de la quantité (ce qu'on y a tapé, ou la quantité arrondie).
    public private(set) var champ: String
    let base: JSONValeur
    let kcal100: Double, p100: Double, c100: Double, f100: Double
    let code: String?

    init(_ e: AlimentConnu, repas: String) {
        let ref = Habitudes.portionHabituelle(e, repas: repas)
        cle = e.cle
        nom = e.nom
        unite = ref["unite"] == .texte("ml") || e.unite == .texte("ml") ? "ml" : "g"
        base = ref
        quantite = MathJS.nombre(ref["grams"], ou: 100)
        choix = Habitudes.quantitesAutour(quantite)
        champ = JSONValeur.chaineJS(MathJS.arrondi(quantite))
        (kcal100, p100, c100, f100, code) = (e.kcal100, e.p100, e.c100, e.f100, e.code)
    }

    /// « − » (−1) ou « + » (+1).
    public mutating func pas(_ sens: Int) { choisir(Habitudes.suivante(quantite, sens: sens, unite: unite)) }

    public mutating func choisir(_ q: Double) {
        quantite = q
        champ = JSONValeur.chaineJS(MathJS.arrondi(q))
    }

    /// Une quantité tapée : la virgule vaut un point ; ce qui n'est pas un nombre vaut zéro (rien à ajouter).
    public mutating func saisir(_ texte: String) {
        champ = texte
        let v = Repas.nombreSaisi(texte)
        quantite = v > 0 ? v : 0
    }

    public var possible: Bool { quantite > 0 }

    /// L'aliment tel qu'il sera noté : celui de la dernière fois, à la quantité réglée, sous son nom actuel.
    public var aliment: JSONValeur {
        var a = Habitudes.aLaQuantite(base, quantite).objet ?? [:]
        a["name"] = .texte(nom)
        return .objet(a)
    }

    private func valeur(_ cle: String) -> Double { possible ? MathJS.nombre(aliment[cle], ou: 0) : 0 }

    /// Les calories de la portion réglée (« 1 250 »), et ses macros (« P 12 g · G 40 g · L 3 g »).
    public var kcal: String { ModeleRepas.nombre(valeur("kcal")) }
    public var macros: String {
        func g(_ cle: String) -> String { JSONValeur.chaineJS(MathJS.arrondi(valeur(cle))) }
        return "P " + g("p") + " g · G " + g("c") + " g · L " + g("f") + " g"
    }

    /// Une quantité proposée, telle qu'on la lit (« 150 g »).
    public func libelle(_ q: Double) -> String { ModeleRepas.nombre(q) + (unite == "ml" ? " ml" : " g") }

    /// La saisie détaillée, remplie (« Modifier les valeurs ») : le nom, la quantité réglée, les valeurs pour 100 g
    /// de la dernière fois, le code-barres.
    public var saisie: Repas.Saisie {
        func texte(_ x: Double) -> String { JSONValeur.chaineJS(x).replacingOccurrences(of: ".", with: ",") }
        var s = Repas.Saisie()
        s.nom = nom
        s.quantite = texte(quantite > 0 ? quantite : 100)
        s.unite = unite
        s.kcal100 = MathJS.arrondi(kcal100) == 0 ? "" : texte(MathJS.arrondi(kcal100))
        s.proteines100 = texte(MathJS.arrondi(p100 * 10) / 10)
        s.glucides100 = texte(MathJS.arrondi(c100 * 10) / 10)
        s.lipides100 = texte(MathJS.arrondi(f100 * 10) / 10)
        s.code = code ?? ""
        return s
    }
}

/// La feuille « Ajouter », sans son dessin : ce qu'elle propose pour un repas et ce qu'on peut y faire.
///
/// Comme celle de l'appli web, elle s'ouvre sur ce qui sert : les repas déjà pris (le même repas, 14 derniers jours),
/// repris d'un toucher ; les aliments habituels DE CE REPAS, ajoutés d'un toucher à la quantité de la dernière fois ;
/// et, dès qu'on tape, « Déjà mangé ». Elle reste ouverte : on enchaîne, le pied dit où en est le repas.
@MainActor
@Observable
public final class ModeleAjout: Identifiable {
    public struct Ligne: Identifiable, Equatable, Sendable {
        /// La clé de l'aliment (`AlimentConnu.cle`).
        public let id: String
        public let nom: String
        public let favori: Bool
        /// « 150 g · 146 kcal » : la portion de la dernière fois à ce repas.
        public let meta: String
        /// Ajouté à ce repas depuis l'ouverture de la feuille : le « + » est devenu une coche, qui le retire.
        public let ajoute: Bool
    }

    public struct Reprise: Identifiable, Equatable, Sendable {
        /// Le jour du repas à reprendre.
        public let id: String
        /// « Hier », « Sam. 5 déc. ».
        public let titre: String
        /// « 3 aliments · 540 kcal ».
        public let meta: String
        public let noms: String
    }

    public struct Pied: Equatable, Sendable {
        /// « Déjeuner · 540 kcal ».
        public var titre = ""
        /// « 3 aliments · il te reste 714 kcal aujourd’hui ».
        public var detail = ""
        /// La journée en une jauge : ce qui est mangé sur l'objectif, de 0 à 1.
        public var part = 0.0
        public var depasse = false
        /// Quelque chose a été ajouté ici depuis l'ouverture : « Annuler le dernier ».
        public var annulable = false
    }

    public let jour: String
    public private(set) var repas: String
    public private(set) var recherche = ""
    public private(set) var reprises: [Reprise] = []
    /// « Souvent au déjeuner », « Tes aliments habituels », « Déjà mangé » ; `nil` quand il n'y a rien à lister.
    public private(set) var titre: String?
    public private(set) var lignes: [Ligne] = []
    public private(set) var pied = Pied()
    public private(set) var question: QuestionAliment?
    /// « Modifier » : épingler un aliment (favori, en tête de liste) ou le retirer de la liste.
    public private(set) var gestion = false

    @ObservationIgnored private let application: Application
    @ObservationIgnored private var depart = 0
    /// Les aliments listés, tels qu'ils étaient quand la liste a été dessinée.
    @ObservationIgnored private var listes: [AlimentConnu] = []
    @ObservationIgnored private var epingles: Set<String> = []
    @ObservationIgnored private var connus: [String: AlimentConnu] = [:]

    public init(application: Application, jour: String, repas: String) {
        self.application = application
        self.jour = jour
        self.repas = Repas.ordre.contains(repas) ? repas : "lunch"
        depart = aliments.count
        redessiner()
    }

    /// Une recherche est en cours (deux caractères au moins) : la feuille montre « Déjà mangé ».
    public var enRecherche: Bool { Repas.rogner(recherche).utf16.count >= 2 }
    /// Ni repas à reprendre ni habitués : la feuille explique comment commencer.
    public var vide: Bool { !enRecherche && reprises.isEmpty && lignes.isEmpty }

    private var aliments: [JSONValeur] { application.depot?.coffre.journees[jour]?["meals"]?[repas]?.liste ?? [] }

    /// Dessine la liste : les repas à reprendre et les habitués du repas, ou « Déjà mangé » pendant une recherche.
    /// Comme dans l'appli web, elle ne se redessine pas à chaque ajout — elle ne bouge pas sous le doigt pendant
    /// qu'on enchaîne : seuls les coches et le pied suivent (`rafraichir`).
    private func redessiner() {
        let coffre = application.depot?.coffre ?? Coffre()
        let habitudes = Habitudes(coffre: coffre, nomsParCode: application.nomsParCode)
        if enRecherche {
            listes = habitudes.dejaMange(Repas.rogner(recherche), repas: repas)
            titre = listes.isEmpty ? nil : "Déjà mangé"
            reprises = []
        } else {
            let (t, l) = habitudes.habituels(repas: repas)
            listes = l
            titre = l.isEmpty ? nil : t
            reprises = habitudes.repasAReprendre(repas, jour: jour).map { r in
                let kcal = r.aliments.reduce(0) { $0 + MathJS.nombre($1["kcal"], ou: 0) }
                return Reprise(id: r.date, titre: r.date == Jours.decaler(jour, -1) ? "Hier" : ModeleAjout.jourCourt(r.date),
                               meta: "\(r.aliments.count) aliment\(r.aliments.count > 1 ? "s" : "") · \(ModeleRepas.nombre(kcal)) kcal",
                               noms: r.aliments.map { $0["name"]?.chaineJS ?? "" }.joined(separator: ", "))
            }
        }
        epingles = Set(listes.map(\.cle).filter(habitudes.estFavori))
        connus = Dictionary(listes.map { ($0.cle, $0) }, uniquingKeysWith: { a, _ in a })
        rafraichir()
    }

    /// Met à jour les coches et le pied (à appeler quand `application.version` bouge) : ce qui a été ajouté ici, où
    /// en est le repas, ce qu'il reste pour la journée.
    public func rafraichir() {
        let coffre = application.depot?.coffre ?? Coffre()
        let notes = aliments
        lignes = listes.map { e in
            let portion = Habitudes.portionHabituelle(e, repas: repas)
            return Ligne(id: e.cle, nom: e.nom, favori: epingles.contains(e.cle),
                         meta: ModeleAjout.quantite(portion) + " · " + ModeleRepas.nombre(MathJS.nombre(portion["kcal"], ou: 0)) + " kcal",
                         ajoute: dernierAjoutIci(e, dans: notes) != nil)
        }
        let journee = JSONValeur.objet(Coffre.journeeOuverte(coffre.journees[jour]))
        let kcal = notes.reduce(0) { $0 + MathJS.nombre($1["kcal"], ou: 0) }
        let cible = Calculs(coffre: coffre, aujourdHui: application.aujourdHui()).cibles(jour: jour).cible, mange = Calculs.totaux(journee).kcal
        let reste = MathJS.arrondi(cible - mange), part = cible > 0 ? mange / cible : 0
        pied = Pied(titre: (Repas.libelles[repas] ?? repas) + " · " + ModeleRepas.nombre(kcal) + " kcal",
                    detail: "\(notes.count) aliment\(notes.count > 1 ? "s" : "") · "
                        + (reste >= 0 ? "il te reste \(ModeleRepas.nombre(reste)) kcal aujourd’hui" : "objectif du jour dépassé de \(ModeleRepas.nombre(-reste)) kcal"),
                    part: min(1, max(0, part)), depasse: part > 1, annulable: notes.count > depart)
    }

    /// La quantité d'un aliment noté, arrondie (`quantiteAliment`) : « 150 g », « 250 ml ».
    nonisolated static func quantite(_ aliment: JSONValeur) -> String {
        ModeleRepas.nombre(MathJS.nombre(aliment["grams"], ou: 0)) + (aliment["unite"] == .texte("ml") ? " ml" : " g")
    }

    nonisolated private static let joursCourts = ["Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam."]
    nonisolated private static let moisCourts = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

    /// « Sam. 5 déc. ».
    nonisolated static func jourCourt(_ jour: String) -> String {
        guard let n = Jours.numero(jour), let w = Calculs.jourSemaine(jour) else { return jour }
        let (_, m, j) = Jours.civil(n)
        return "\(joursCourts[w]) \(j == 1 ? "1er" : String(j)) \(moisCourts[m - 1])"
    }

    /// Le dernier aliment de ce nom (ou de ce code-barres) ajouté ici depuis l'ouverture de la feuille : son rang.
    private func dernierAjoutIci(_ e: AlimentConnu, dans notes: [JSONValeur]) -> Int? {
        let debut = min(depart, notes.count)
        if debut >= notes.count { return nil }
        let nom = Calculs.normaliserRecherche(.texte(e.nom)), code = e.code.map(Repas.rogner) ?? ""
        for i in stride(from: notes.count - 1, through: debut, by: -1) {
            let a = notes[i]
            if !code.isEmpty, let c = a["code"], c.estVraiJS, Repas.rogner(c.chaineJS) == code { return i }
            if Calculs.normaliserRecherche(a["name"]) == nom { return i }
        }
        return nil
    }

    // MARK: Les gestes

    public func choisirRepas(_ nouveau: String) {
        guard Repas.ordre.contains(nouveau), nouveau != repas else { return }
        repas = nouveau
        depart = aliments.count
        redessiner()
    }

    public func chercher(_ texte: String) {
        recherche = texte
        redessiner()
    }

    /// Entre dans le mode « Modifier » (épingler, retirer de la liste), ou en sort.
    public func gerer(_ actif: Bool) {
        gestion = actif
        redessiner()
    }

    private func noter(_ aliment: JSONValeur) {
        guard let depot = application.depot else { return }
        depot.ajouterAliment(aliment, jour: jour, repas: repas)
        if let valeur = Repas.inhabituel(aliment) {
            question = QuestionAliment(texte: Repas.question(aliment, valeur), jour: jour, repas: repas, aliment: aliment)
        }
        rafraichir()
    }

    /// « + » : l'aliment tel qu'il a été noté la dernière fois à ce repas (quantité, valeurs, code-barres), sous son
    /// nom actuel. La coche : retire celui qu'on vient d'ajouter.
    public func basculer(_ cle: String) {
        guard let e = connus[cle], let depot = application.depot else { return }
        if let rang = dernierAjoutIci(e, dans: aliments) {
            depot.retirerAliment(jour: jour, repas: repas, rang: rang)
            rafraichir()
        } else {
            var a = Habitudes.portionHabituelle(e, repas: repas).objet ?? [:]
            a["name"] = .texte(e.nom)
            noter(.objet(a))
        }
    }

    /// La portion d'un aliment, prête à être réglée : celle de la dernière fois à ce repas.
    public func portion(_ cle: String) -> Portion? { connus[cle].map { Portion($0, repas: repas) } }

    /// « Ajouter » sous la portion réglée.
    public func ajouter(_ portion: Portion) {
        guard portion.possible else { return }
        noter(portion.aliment)
    }

    /// Note une saisie détaillée (« Modifier les valeurs », « Saisir à la main »). Rend `nil` si c'est fait, sinon ce
    /// qui manque.
    public func noter(_ saisie: Repas.Saisie) -> String? {
        guard application.depot != nil else { return "Connecte-toi pour noter un repas." }
        guard let aliment = Repas.alimentManuel(saisie) else { return "Renseigne un nom et une quantité." }
        noter(aliment)
        if !enRecherche { redessiner() }
        return nil
    }

    /// « Annuler le dernier » : retire le dernier aliment ajouté ici depuis l'ouverture.
    public func annulerDernier() {
        let notes = aliments
        guard notes.count > depart, let depot = application.depot else { return }
        depot.retirerAliment(jour: jour, repas: repas, rang: notes.count - 1)
        redessiner()
    }

    /// Reprend un repas déjà pris : ses aliments sont recopiés dans ce repas. Rend de quoi annuler (la feuille se
    /// ferme, l'écran Repas propose l'annulation quelques secondes).
    public func reprendre(_ date: String) -> Annulation? {
        guard let depot = application.depot else { return nil }
        let source = depot.coffre.journees[date]?["meals"]?[repas]?.liste ?? []
        if source.isEmpty { return nil }
        let eau = depot.reprendreRepas(source, jour: jour, repas: repas)
        rafraichir()
        return Annulation(jour: jour, quoi: .reprise(repas: repas, aliments: source, eau: eau),
                          texte: (Repas.libelles[repas] ?? repas) + " repris : \(source.count) aliment\(source.count > 1 ? "s" : "")")
    }

    /// Épingle un aliment en tête de liste, ou le désépingle (`basculerAlimentFavori`). Gardé dans le profil : les
    /// autres appareils du compte suivent.
    public func basculerFavori(_ cle: String) {
        application.depot?.modifierProfil { p in
            let l = p["alimentsFavoris"]?.liste ?? []
            let nouvelle = l.contains(.texte(cle)) ? l.filter { $0 != .texte(cle) } : [.texte(cle)] + l
            p["alimentsFavoris"] = nouvelle.isEmpty ? nil : .liste(nouvelle)
        }
        redessiner()
    }

    /// Retire un aliment de la liste sans toucher aux repas passés (`masquerDejaMange`) : il revient de lui-même s'il
    /// est remangé ensuite.
    public func masquer(_ cle: String) {
        let aujourdHui = application.aujourdHui()
        application.depot?.modifierProfil { p in
            var m = p["dejaMangeMasques"]?.objet ?? [:]
            m[cle] = .texte(aujourdHui)
            p["dejaMangeMasques"] = .objet(m)
        }
        redessiner()
    }

    /// La réponse à la question d'une valeur hors de l'ordinaire : on garde l'aliment, ou on le retire.
    public func repondre(garder: Bool) {
        guard let q = question else { return }
        question = nil
        if garder { return }
        guard let depot = application.depot else { return }
        if let rang = (depot.coffre.journees[q.jour]?["meals"]?[q.repas]?.liste ?? []).lastIndex(of: q.aliment) {
            depot.retirerAliment(jour: q.jour, repas: q.repas, rang: rang)
        }
        rafraichir()
    }
}
