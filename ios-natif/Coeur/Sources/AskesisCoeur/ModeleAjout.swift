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

/// Une question posée après un ajout ou une quantité hors de l'ordinaire (2 400 kcal pour un seul aliment : faute de
/// frappe ?). C'est déjà noté : on garde, ou on défait — l'aliment tout juste ajouté est retiré, la quantité modifiée
/// redevient celle d'avant.
public struct QuestionAliment: Equatable, Sendable {
    public let texte: String
    /// Le bouton qui défait : « Retirer » (un aliment tout juste noté) ou « Annuler » (une quantité modifiée).
    public let refus: String
    let jour: String
    let repas: String
    let aliment: JSONValeur
    /// Pour une quantité modifiée : l'aliment tel qu'il était.
    let avant: JSONValeur?
    /// Ce qui attend la réponse : l'aliment ne rejoint la base partagée que si on le garde.
    let partage: PartageAjout?

    init(texte: String, jour: String, repas: String, aliment: JSONValeur, avant: JSONValeur? = nil, partage: PartageAjout? = nil) {
        self.texte = texte
        self.jour = jour
        self.repas = repas
        self.aliment = aliment
        self.avant = avant
        self.partage = partage
        refus = avant == nil ? "Retirer" : "Annuler"
    }
}

/// La portion d'un aliment en cours de réglage (`basculerPortion`) : « − » et « + », quelques quantités toutes
/// prêtes, les calories et les macros qui suivent. Pour un aliment déjà mangé, on part de la portion de la dernière
/// fois ; pour un aliment de la recherche, de 100 g et de ses valeurs pour 100 g.
public struct Portion: Equatable, Sendable, Identifiable {
    enum Origine: Equatable, Sendable {
        /// Un aliment déjà mangé : tel qu'il a été noté la dernière fois, et ses valeurs pour 100 g.
        case connu(base: JSONValeur, kcal100: Double, p100: Double, c100: Double, f100: Double, code: String?)
        /// Un aliment de la recherche en ligne.
        case produit(Produit)
    }

    public var id: String { cle }
    public let cle: String
    public let nom: String
    /// « g » ou « ml ».
    public let unite: String
    /// Les quantités proposées : autour de l'habituelle, ou 50 / 100 / 150 / 200 g pour un aliment de la recherche.
    public let choix: [Double]
    public private(set) var quantite: Double
    /// Ce que montre le champ de la quantité (ce qu'on y a tapé, ou la quantité arrondie).
    public private(set) var champ: String
    /// L'aide cru / cuit, pour un aliment de la recherche dont les valeurs valent cru (riz, pâtes, viande…).
    public let aideCuit: Repas.AideCuit?
    /// « Pesé cuit » : la quantité réglée est un poids cuit, compté comme son équivalent cru.
    public private(set) var peseCuit = false
    let origine: Origine

    init(_ e: AlimentConnu, repas: String) {
        let ref = Habitudes.portionHabituelle(e, repas: repas)
        cle = e.cle
        nom = e.nom
        unite = ref["unite"] == .texte("ml") || e.unite == .texte("ml") ? "ml" : "g"
        origine = .connu(base: ref, kcal100: e.kcal100, p100: e.p100, c100: e.c100, f100: e.f100, code: e.code)
        quantite = MathJS.nombre(ref["grams"], ou: 100)
        choix = Habitudes.quantitesAutour(quantite)
        champ = JSONValeur.chaineJS(MathJS.arrondi(quantite))
        aideCuit = nil
    }

    /// Un aliment de la recherche (`specProduit`) : 100 g proposés d'emblée, l'aide cru / cuit s'il y a lieu.
    init(_ p: Produit, cle: String) {
        self.cle = cle
        nom = p.nom
        unite = Repas.uniteProbable(p.nom)
        origine = .produit(p)
        quantite = 100
        choix = unite == "ml" ? [100, 250, 330, 500] : [50, 100, 150, 200]
        champ = "100"
        aideCuit = unite == "ml" ? nil : Repas.aideCruCuit(p.nom)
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

    /// Coche ou décoche « pesé cuit » (seulement quand l'aide est proposée).
    public mutating func basculerCuit() {
        if aideCuit != nil { peseCuit.toggle() }
    }

    public var possible: Bool { quantite > 0 }

    /// Le poids cru que vaut la quantité réglée, si elle est un poids cuit.
    public var cru: Double? { aideCuit.map { MathJS.max(1, MathJS.arrondi(quantite / $0.facteur)) } }

    /// La quantité comptée : le poids cru quand « pesé cuit » est coché.
    var compte: Double { peseCuit ? (cru ?? quantite) : quantite }

    /// L'aliment tel qu'il sera noté. Déjà mangé : celui de la dernière fois, à la quantité réglée, sous son nom
    /// actuel. De la recherche : ses valeurs pour 100 g à la quantité comptée (la densité fait le lien pour une
    /// boisson), ses détails, son code-barres, l'eau qu'il compte, et le poids cuit s'il a été pesé cuit.
    public var aliment: JSONValeur {
        switch origine {
        case .connu(let base, _, _, _, _, _):
            var a = Habitudes.aLaQuantite(base, quantite).objet ?? [:]
            a["name"] = .texte(nom)
            return .objet(a)
        case .produit(let p):
            let q = compte, n = p.nutriments
            let f = (unite == "ml" ? q * Repas.densiteLiquide(p.nom) : q) / 100
            var a: [String: JSONValeur] = ["name": .texte(p.nom), "grams": .nombre(q), "unite": .texte(unite), "kcal": .nombre((n["energy-kcal_100g"] ?? 0) * f),
                                           "p": .nombre((n["proteins_100g"] ?? 0) * f), "c": .nombre((n["carbohydrates_100g"] ?? 0) * f), "f": .nombre((n["fat_100g"] ?? 0) * f)]
            for (cle, source) in [("fib", "fiber_100g"), ("suc", "sugars_100g"), ("sel", "salt_100g"), ("ags", "saturated-fat_100g")] {
                if let v = n[source] { a[cle] = .nombre(MathJS.arrondi(v * f * 100) / 100) }
            }
            if peseCuit && quantite != 0 { a["cuit"] = .nombre(quantite) }
            if p.code.estVraiJS { a["code"] = p.code }
            if unite == "ml" && !Repas.estAlcool(p.nom) { a["eauMl"] = .nombre(MathJS.arrondi(q)) }
            return .objet(a)
        }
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

    /// L'aide cru / cuit en toutes lettres : ce qu'elle dit, et ce que propose son bouton.
    public var noteCuit: (texte: String, bouton: String)? {
        guard let aide = aideCuit, let cru else { return nil }
        if peseCuit { return ("\(ModeleRepas.nombre(quantite)) g cuit comptés comme \(ModeleRepas.nombre(cru)) g cru.", "Compter cru") }
        return ("Valeurs pour \(aide.nom) cru. Pesé cuit ?", "Compter \(ModeleRepas.nombre(cru)) g cru")
    }

    /// La saisie détaillée, remplie (« Modifier les valeurs », `fillFromOFF`) : le nom, la quantité comptée, les
    /// valeurs pour 100 g, les détails connus, le code-barres.
    public var saisie: Repas.Saisie {
        func texte(_ x: Double) -> String { JSONValeur.chaineJS(x).replacingOccurrences(of: ".", with: ",") }
        func dixieme(_ x: Double) -> String { texte(MathJS.arrondi(x * 10) / 10) }
        var s = Repas.Saisie()
        s.nom = nom
        s.quantite = texte(compte > 0 ? compte : 100)
        s.unite = unite
        switch origine {
        case .connu(_, let kcal100, let p100, let c100, let f100, let code):
            (s.origine, s.nomOrigine) = ("historique", nom)
            s.kcal100 = MathJS.arrondi(kcal100) == 0 ? "" : texte(MathJS.arrondi(kcal100))
            (s.proteines100, s.glucides100, s.lipides100) = (dixieme(p100), dixieme(c100), dixieme(f100))
            s.code = .texte(code ?? "")
        case .produit(let p):
            (s.origine, s.nomOrigine) = (p.source, p.nom)
            let n = p.nutriments, kcal = MathJS.arrondi(n["energy-kcal_100g"] ?? 0)
            s.kcal100 = kcal == 0 ? "" : texte(kcal)
            (s.proteines100, s.glucides100, s.lipides100) = (dixieme(n["proteins_100g"] ?? 0), dixieme(n["carbohydrates_100g"] ?? 0), dixieme(n["fat_100g"] ?? 0))
            func detail(_ cle: String) -> String { n[cle].map { texte(MathJS.arrondi($0 * 100) / 100) } ?? "" }
            (s.fibres100, s.sucres100, s.sel100, s.grasSatures100) = (detail("fiber_100g"), detail("sugars_100g"), detail("salt_100g"), detail("saturated-fat_100g"))
            s.code = p.code.estVraiJS ? p.code : ""
        }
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
        /// Son dessin sur sa tuile.
        public var icone = IconesAliments.parDefaut
    }

    public struct Reprise: Identifiable, Equatable, Sendable {
        /// Le jour du repas à reprendre.
        public let id: String
        /// « Hier », « Sam. 5 déc. ».
        public let titre: String
        /// « 3 aliments · 540 kcal ».
        public let meta: String
        public let noms: String
        /// En petit : « Comme hier », « Comme lundi », « Comme le 5 déc. » ; « 540 kcal », et les dessins de ses aliments (cinq au plus).
        public var comme = ""
        public var kcal = ""
        public var icones: [String] = []
    }

    /// Le dernier aliment ajouté ici, à ajuster sans quitter la fenêtre : sa quantité, ce qu'il vaut, quelques quantités toutes prêtes.
    public struct Dernier: Equatable, Sendable {
        public let nom: String
        public let icone: String
        public let quantite: Double
        /// « g » ou « ml ».
        public let unite: String
        /// « 34 kcal · P 2 g · G 6 g · L 1 g » ; où la place manque, « 34 kcal · P 2 · G 6 · L 1 », sinon « 34 kcal ».
        public let meta: String
        public let court: String
        public let kcal: String
        public let choix: [Double]

        /// Une quantité, telle qu'on la lit (« 150 g ») ; ce que montre le champ (« 150 »).
        public func libelle(_ q: Double) -> String { ModeleRepas.nombre(q) + (unite == "ml" ? " ml" : " g") }
        public var champ: String { JSONValeur.chaineJS(MathJS.arrondi(quantite)) }
    }

    /// Un aliment trouvé en ligne : le toucher ouvre le réglage de la portion (100 g proposés).
    public struct LigneProduit: Identifiable, Equatable, Sendable {
        public let id: String
        public let nom: String
        /// « 352 kcal/100 g », « 118 kcal/100 g · mon aliment ».
        public let meta: String
    }

    /// Les aliments d'une source, sous son titre : « Mes aliments », « Créés par les utilisateurs », « Base
    /// d’aliments », « Base USDA ».
    public struct Groupe: Identifiable, Equatable, Sendable {
        public var id: String { titre }
        public let titre: String
        public var lignes: [LigneProduit]
    }

    public enum EnLigne: Equatable, Sendable {
        /// Rien à chercher en ligne (pas de recherche, ou pas de compte).
        case rien
        case enCours
        case faite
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
        /// En court : « 540 kcal », « il te reste 714 kcal », et les dessins des derniers aliments du repas (trois au plus).
        public var kcal = ""
        public var reste = ""
        public var icones: [String] = []
    }

    public let jour: String
    public private(set) var repas: String
    public private(set) var recherche = ""
    public private(set) var reprises: [Reprise] = []
    /// « Souvent au déjeuner », « Tes aliments habituels », « Déjà mangé » ; `nil` quand il n'y a rien à lister.
    public private(set) var titre: String?
    public private(set) var lignes: [Ligne] = []
    public private(set) var pied = Pied()
    public private(set) var dernier: Dernier?
    public private(set) var question: QuestionAliment?
    /// Ce que la recherche en ligne a trouvé de plus que « Déjà mangé », groupé par source.
    public private(set) var groupes: [Groupe] = []
    public private(set) var enLigne: EnLigne = .rien
    /// Pourquoi la recherche en ligne n'a rien donné (hors ligne, base injoignable) ; `nil` sinon.
    public private(set) var probleme: String?
    /// La recherche en ligne part d'elle-même un instant après la dernière frappe (les tests la lancent eux-mêmes).
    @ObservationIgnored public var rechercheAutomatique = true
    /// « Modifier » : épingler un aliment (favori, en tête de liste) ou le retirer de la liste.
    public private(set) var gestion = false

    @ObservationIgnored private let application: Application
    @ObservationIgnored private var depart = 0
    /// Les aliments listés, tels qu'ils étaient quand la liste a été dessinée.
    @ObservationIgnored private var listes: [AlimentConnu] = []
    @ObservationIgnored private var epingles: Set<String> = []
    @ObservationIgnored private var connus: [String: AlimentConnu] = [:]
    @ObservationIgnored private var produits: [String: Produit] = [:]
    @ObservationIgnored private var numero = 0
    @ObservationIgnored private var attente: Task<Void, Never>?
    /// Le dernier aliment tel qu'il a été ajouté : chaque réglage part de là, les arrondis ne s'accumulent pas.
    @ObservationIgnored private var modeleDuDernier: JSONValeur?
    /// Le même, avant qu'on tape sa quantité : on y revient si le nombre tapé est une faute de frappe. `nil` : on ne tape pas.
    @ObservationIgnored private var avantSaisie: JSONValeur?
    /// Ce que dit le champ pendant qu'on tape (zéro : vidé).
    @ObservationIgnored private var tape = 0.0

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
        func icone(_ a: JSONValeur) -> String { IconesAliments.de(a["name"]?.chaineJS ?? "", profil: coffre.profil) }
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
                               noms: r.aliments.map { $0["name"]?.chaineJS ?? "" }.joined(separator: ", "),
                               comme: ModeleAjout.comme(r.date, jour: jour), kcal: ModeleRepas.nombre(kcal) + " kcal", icones: r.aliments.prefix(5).map(icone))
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
                         ajoute: dernierAjoutIci(e, dans: notes) != nil, icone: IconesAliments.de(e.nom, profil: coffre.profil))
        }
        modeleDuDernier = notes.count > depart ? notes.last.map(modele) : nil
        dernier = modeleDuDernier.flatMap { m in notes.last.map { ModeleAjout.dernier($0, ajoute: m, profil: coffre.profil) } }
        let journee = JSONValeur.objet(Coffre.journeeOuverte(coffre.journees[jour]))
        let kcal = notes.reduce(0) { $0 + MathJS.nombre($1["kcal"], ou: 0) }
        let cibles = Calculs(coffre: coffre, aujourdHui: application.aujourdHui()).cibles(jour: jour), cible = cibles.cible, mange = Calculs.totaux(journee).kcal
        let atteint = Regles.natives && cibles.etat(mange: mange) == .atteint
        let reste = MathJS.arrondi(cible - mange), part = cible > 0 ? mange / cible : 0
        pied = Pied(titre: (Repas.libelles[repas] ?? repas) + " · " + ModeleRepas.nombre(kcal) + " kcal",
                    detail: "\(notes.count) aliment\(notes.count > 1 ? "s" : "") · "
                        + (reste >= 0 ? "il te reste \(ModeleRepas.nombre(reste)) kcal aujourd’hui" : atteint ? "objectif du jour atteint (+\(ModeleRepas.nombre(-reste)) kcal)" : "objectif du jour dépassé de \(ModeleRepas.nombre(-reste)) kcal"),
                    part: min(1, max(0, part)), depasse: part > 1 && !atteint, annulable: notes.count > depart,
                    kcal: ModeleRepas.nombre(kcal) + " kcal",
                    reste: reste >= 0 ? "il te reste \(ModeleRepas.nombre(reste)) kcal" : atteint ? "objectif du jour atteint" : "objectif dépassé de \(ModeleRepas.nombre(-reste)) kcal",
                    icones: notes.suffix(3).map { IconesAliments.de($0["name"]?.chaineJS ?? "", profil: coffre.profil) })
    }

    /// Le dernier aliment noté tel qu'il a été ajouté, si `actuel` n'en est qu'une autre quantité ; sinon (un autre aliment, ou le même
    /// corrigé ailleurs) ce qui est noté.
    private func modele(_ actuel: JSONValeur) -> JSONValeur {
        modeleDuDernier.flatMap { Habitudes.aLaQuantite($0, MathJS.nombre(actuel["grams"], ou: 0)) == actuel ? $0 : nil } ?? actuel
    }

    /// `ajoute` : le même, tel qu'il a été ajouté ; les quantités toutes prêtes l'entourent, et ne bougent pas quand on en choisit une.
    nonisolated private static func dernier(_ a: JSONValeur, ajoute: JSONValeur, profil: [String: JSONValeur]) -> Dernier {
        func arrondi(_ cle: String) -> String { ModeleRepas.nombre(MathJS.arrondi(MathJS.nombre(a[cle], ou: 0))) }
        func detail(_ unite: String) -> String { [("P", "p"), ("G", "c"), ("L", "f")].map { " · \($0.0) \(arrondi($0.1))\(unite)" }.joined() }
        let nom = a["name"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "Aliment", q = MathJS.nombre(a["grams"], ou: 0), kcal = arrondi("kcal") + " kcal"
        return Dernier(nom: nom, icone: IconesAliments.de(nom, profil: profil), quantite: q, unite: a["unite"] == .texte("ml") ? "ml" : "g",
                       meta: kcal + detail(" g"), court: kcal + detail(""), kcal: kcal,
                       choix: q > 0 ? Habitudes.quantitesAutour(MathJS.nombre(ajoute["grams"], ou: q)) : [])
    }

    nonisolated private static let joursLongs = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

    /// Un repas passé, dit par son jour : « Comme hier », « Comme lundi » dans la semaine, « Comme le 5 déc. » au-delà.
    nonisolated static func comme(_ date: String, jour: String) -> String {
        guard let a = Jours.numero(date), let b = Jours.numero(jour), let w = Calculs.jourSemaine(date) else { return "Comme avant" }
        if b - a == 1 { return "Comme hier" }
        if (2...6).contains(b - a) { return "Comme " + joursLongs[w] }
        let (_, m, j) = Jours.civil(a)
        return "Comme le \(j == 1 ? "1er" : String(j)) \(moisCourts[m - 1])"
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
        finirLaSaisie()
        repas = nouveau
        depart = aliments.count
        redessiner()
        lancerEnLigne()
    }

    public func chercher(_ texte: String) {
        recherche = texte
        redessiner()
        lancerEnLigne()
    }

    // MARK: La recherche en ligne

    private static let titres = ["perso": "Mes aliments", "partage": "Créés par les utilisateurs", "usda": "Base USDA"]

    /// Efface les résultats en ligne et, s'il y a quelque chose à chercher, relance la recherche un instant après
    /// (les frappes se suivent : une seule demande pour toutes).
    private func lancerEnLigne() {
        attente?.cancel()
        attente = nil
        numero += 1   // une réponse encore en route n'écrit plus ici
        groupes = []
        produits = [:]
        probleme = nil
        guard enRecherche, application.recherche != nil else {
            enLigne = .rien
            return
        }
        enLigne = .enCours
        guard rechercheAutomatique else { return }
        attente = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(160))
            if Task.isCancelled { return }
            await self?.chercherEnLigne()
        }
    }

    /// Cherche en ligne ce qui est tapé : les aliments des utilisateurs, la base, USDA — moins ce que « Déjà mangé »
    /// montre déjà (même nom ou même code-barres).
    public func chercherEnLigne() async {
        guard enRecherche, let moteur = application.recherche else { return }
        numero += 1
        let moi = numero
        enLigne = .enCours
        let noms = Set(listes.map { Calculs.normaliserRecherche(.texte($0.nom)) }), codes = Set(listes.compactMap { $0.code.map(Repas.rogner) })
        let r = await moteur.chercher(Repas.rogner(recherche))
        guard moi == numero else { return }   // une frappe plus récente a pris le relais
        let reste = r.suite.filter { !noms.contains(Calculs.normaliserRecherche(.texte($0.nom))) && !($0.code.estVraiJS && codes.contains($0.codeBarres)) }
        var nouveaux: [Groupe] = []
        produits = [:]
        for (rang, p) in reste.enumerated() {
            let titre = ModeleAjout.titres[p.source] ?? "Base d’aliments", id = "en-ligne-\(rang)"
            var meta = JSONValeur.chaineJS(MathJS.arrondi(p.kcal100)) + " kcal/100 g"
            // On dit d'où vient un aliment d'utilisateur, jamais de qui.
            if p.source == "partage" { meta += p.estMien == true ? (p.valide == false ? " · mon aliment, en attente de validation" : " · mon aliment") : " · créé par un utilisateur" }
            let ligne = LigneProduit(id: id, nom: p.nom.isEmpty ? "Produit inconnu" : p.nom, meta: meta)
            if let i = nouveaux.firstIndex(where: { $0.titre == titre }) { nouveaux[i].lignes.append(ligne) } else { nouveaux.append(Groupe(titre: titre, lignes: [ligne])) }
            produits[id] = p
        }
        groupes = nouveaux
        probleme = reste.isEmpty && !r.probleme.isEmpty ? r.probleme : nil
        enLigne = .faite
        // Un produit renommé a pu réécrire des repas : le pied et les coches suivent.
        rafraichir()
    }

    /// Entre dans le mode « Modifier » (épingler, retirer de la liste), ou en sort.
    public func gerer(_ actif: Bool) {
        gestion = actif
        redessiner()
    }

    private func noter(_ aliment: JSONValeur, partage: PartageAjout) {
        guard let depot = application.depot else { return }
        finirLaSaisie()
        depot.ajouterAliment(aliment, jour: jour, repas: repas)
        if let valeur = Repas.inhabituel(aliment) {
            // Noté tout de suite ; la base n'apprend rien tant qu'on ne l'a pas gardé.
            question = QuestionAliment(texte: Repas.question(aliment, valeur), jour: jour, repas: repas, aliment: aliment, partage: partage)
        } else {
            application.partagerAlimentNote(aliment, partage)
        }
        rafraichir()
    }

    /// « + » : l'aliment tel qu'il a été noté la dernière fois à ce repas (quantité, valeurs, code-barres), sous son
    /// nom actuel. La coche : retire celui qu'on vient d'ajouter.
    public func basculer(_ cle: String) {
        guard let e = connus[cle], let depot = application.depot else { return }
        let notes = aliments
        if let rang = dernierAjoutIci(e, dans: notes) {
            // Celui dont on tapait la quantité s'en va : rien à juger. Un autre : ce qui est tapé d'abord.
            if rang == notes.count - 1 { avantSaisie = nil } else { finirLaSaisie() }
            depot.retirerAliment(jour: jour, repas: repas, rang: rang)
            rafraichir()
        } else {
            var a = Habitudes.portionHabituelle(e, repas: repas).objet ?? [:]
            a["name"] = .texte(e.nom)
            noter(.objet(a), partage: .historique)
        }
    }

    /// « − » (−1) ou « + » (+1) sur le dernier aliment ajouté ici.
    public func pasDuDernier(_ sens: Int) {
        guard let d = dernier else { return }
        reglerDernier(Habitudes.suivante(d.quantite, sens: sens, unite: d.unite))
    }

    /// Change la quantité du dernier aliment ajouté ici : ses valeurs, ses détails, l'eau d'une boisson, les ingrédients d'une recette
    /// suivent. Une quantité hors de l'ordinaire pose la question ; pas pendant la frappe (`termine` : non), où « 2 000 » passe par 2 et 20.
    /// Le champ laissé vide (zéro) rend la quantité d'avant la frappe.
    public func reglerDernier(_ q: Double, termine: Bool = true) {
        if !termine { tape = q }
        let notes = aliments, rang = notes.count - 1
        guard notes.count > depart, let actuel = notes.last, let depot = application.depot, q > 0 || termine else { return }
        let avant = avantSaisie ?? actuel, nouveau = q > 0 ? Habitudes.aLaQuantite(modele(actuel), MathJS.min(q, 5000)) : avant
        avantSaisie = termine ? nil : avant
        if nouveau != actuel { depot.retablirAliment(nouveau, jour: jour, repas: repas, rang: rang) }
        if termine, Repas.inhabituel(avant) == nil, let valeur = Repas.inhabituel(nouveau) {
            question = QuestionAliment(texte: Repas.question(nouveau, valeur), jour: jour, repas: repas, aliment: nouveau, avant: avant)
        }
        rafraichir()
    }

    /// Fini de taper la quantité du dernier aliment (le champ quitté, ou autre chose fait sans le quitter) : elle est jugée. Rien n'a été
    /// tapé (le champ seulement touché) : rien ne change, même les décimales que le champ n'affiche pas.
    public func finirLaSaisie() {
        if avantSaisie != nil { reglerDernier(tape) }
    }

    /// La portion d'un aliment, prête à être réglée : celle de la dernière fois à ce repas ; pour un aliment trouvé
    /// en ligne, 100 g.
    public func portion(_ cle: String) -> Portion? {
        if let e = connus[cle] { return Portion(e, repas: repas) }
        return produits[cle].map { Portion($0, cle: cle) }
    }

    /// « Ajouter » sous la portion réglée.
    public func ajouter(_ portion: Portion) {
        guard portion.possible else { return }
        switch portion.origine {
        case .connu: noter(portion.aliment, partage: .historique)
        case .produit(let p): noter(portion.aliment, partage: .produit(p))
        }
    }

    /// Note une saisie détaillée (« Modifier les valeurs », « Saisir à la main »). Rend `nil` si c'est fait, sinon ce
    /// qui manque.
    public func noter(_ saisie: Repas.Saisie) -> String? {
        guard application.depot != nil else { return "Connecte-toi pour noter un repas." }
        guard let aliment = Repas.alimentManuel(saisie) else { return "Renseigne un nom et une quantité." }
        noter(aliment, partage: .saisie(saisie))
        if !enRecherche { redessiner() }
        return nil
    }

    /// Cherche un produit par son code-barres : chez nous d'abord, puis OpenFoodFacts, puis ce qui a déjà été mangé.
    public func chercherCode(_ code: String) async -> SuiteCode {
        guard let moteur = application.recherche else { return .introuvable(question: RechercheAliments.questionSansReseau) }
        let suite = await moteur.chercherCode(code)
        // Un produit de notre base a pu donner son nom à des repas déjà notés : le pied et les coches suivent.
        rafraichir()
        return suite
    }

    /// La quantité proposée pour un produit scanné, et d'où elle vient : celle de la dernière fois (à ce repas, sinon la dernière tout
    /// court), sinon la portion de l'étiquette, sinon 100.
    public func quantiteProposee(_ p: ProduitScanne) -> (quantite: Double, origine: String) {
        guard Regles.natives else { return (100, "") }
        let connus = Habitudes(coffre: application.depot?.coffre ?? Coffre(), nomsParCode: application.nomsParCode).aliments
        if let deja = connus.first(where: { !p.code.isEmpty && $0.code == p.code }) {
            let g = MathJS.nombre(Habitudes.portionHabituelle(deja, repas: repas)["grams"])
            if g > 0 { return (MathJS.arrondi(g * 10) / 10, "comme la dernière fois") }
        }
        if let portion = p.portion { return (portion, "une portion, d'après l'étiquette") }
        return (100, "")
    }

    /// Ajoute au repas le produit trouvé par son code-barres (`ajouterAlimentBarcode`) : la quantité tapée, 100 si
    /// rien n'est tapé. Une fiche sans calories n'est pas notée : elle rend la saisie à la main, déjà remplie.
    public func ajouter(_ produit: ProduitScanne, quantite texte: String) -> SuiteAjoutScanne {
        let tape = Repas.nombreSaisi(texte), g = tape != 0 ? tape : 100
        if produit.sansDonnees {
            var s = Repas.Saisie()
            s.nom = produit.nom
            s.quantite = JSONValeur.chaineJS(g)
            if !produit.code.isEmpty { s.code = .texte(produit.code) }
            return .aCompleter(s)
        }
        noter(RechercheAliments.alimentScanne(produit, quantite: g), partage: .scan(produit))
        if !enRecherche { redessiner() }
        return .ajoute
    }

    /// La saisie à la main d'un produit qu'aucune base ne connaît, avec son code-barres (`saisieManuelleAvecCode`).
    public func saisieAvecCode(_ code: String) -> Repas.Saisie {
        var s = Repas.Saisie()
        let propre = Repas.rogner(code)
        if !propre.isEmpty { s.code = .texte(propre) }
        return s
    }

    /// « Annuler le dernier » : retire le dernier aliment ajouté ici depuis l'ouverture.
    public func annulerDernier() {
        let notes = aliments
        guard notes.count > depart, let depot = application.depot else { return }
        avantSaisie = nil
        depot.retirerAliment(jour: jour, repas: repas, rang: notes.count - 1)
        redessiner()
        lancerEnLigne()
    }

    /// Reprend un repas déjà pris : ses aliments sont recopiés dans ce repas. Rend de quoi annuler (la feuille se
    /// ferme, l'écran Repas propose l'annulation quelques secondes).
    public func reprendre(_ date: String) -> Annulation? {
        guard let depot = application.depot else { return nil }
        finirLaSaisie()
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
        if garder {
            if let p = q.partage { application.partagerAlimentNote(q.aliment, p) }
            return
        }
        guard let depot = application.depot else { return }
        if let rang = (depot.coffre.journees[q.jour]?["meals"]?[q.repas]?.liste ?? []).lastIndex(of: q.aliment) {
            // Une quantité changée redevient celle d'avant ; un aliment tout juste noté s'en va.
            if let avant = q.avant {
                depot.retablirAliment(avant, jour: q.jour, repas: q.repas, rang: rang)
            } else {
                depot.retirerAliment(jour: q.jour, repas: q.repas, rang: rang)
            }
        }
        rafraichir()
    }
}
