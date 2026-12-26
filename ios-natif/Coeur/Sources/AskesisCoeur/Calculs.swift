import Foundation

/// L'arithmétique de JavaScript, là où elle diffère de celle de Swift : les formules de l'appli web sont reprises
/// opération pour opération, dans le même ordre, pour tomber sur les mêmes chiffres.
enum MathJS {
    /// `Math.round` : l'entier le plus proche, la moitié vers le haut (−2,5 donne −2).
    static func arrondi(_ x: Double) -> Double {
        let f = x.rounded(.down)
        return x - f >= 0.5 ? f + 1 : f
    }

    /// `Math.max` : NaN si l'un des deux l'est.
    static func max(_ a: Double, _ b: Double) -> Double { JSONValeur.maxJS(a, b) }

    /// `Math.min` : NaN si l'un des deux l'est.
    static func min(_ a: Double, _ b: Double) -> Double {
        if a.isNaN || b.isNaN { return .nan }
        if a == 0 && b == 0 { return (a.sign == .minus || b.sign == .minus) ? -0.0 : 0 }
        return a < b ? a : b
    }

    /// `x.toFixed(d)` : `d` décimales toujours écrites, l'arrondi fait sur la valeur exacte du nombre, la moitié vers le
    /// haut (1.005 s'écrit « 1.00 » : en binaire, il vaut un peu moins). Pour un nombre fini en dessous de 10^15 et
    /// trois décimales au plus ; au-delà, l'écriture ordinaire du nombre.
    static func fixe(_ x: Double, _ decimales: Int) -> String {
        let d = Swift.max(0, Swift.min(3, decimales))
        guard x.isFinite, abs(x) < 1e15 else { return JSONValeur.chaineJS(x) }
        let negatif = x < 0, a = abs(x)
        var n: UInt64 = 0
        if a != 0 {
            // a = m × 2^e, m entier de 53 bits ; n = a × 10^d arrondi, calculé en entiers.
            let m = (UInt64(1) << 52) | a.significandBitPattern
            let e = Int(a.exponent) - 52
            let dix: UInt64 = [1, 10, 100, 1000][d]
            if e >= 0 {
                n = (m << UInt64(e)) * dix
            } else if -e < 64 {
                let (haut, bas) = m.multipliedFullWidth(by: dix)
                // (haut, bas) / 2^s, la moitié vers le haut. Le produit tient sur 64 bits (m < 2^53, dix ≤ 1000).
                let s = UInt64(-e)
                precondition(haut == 0)
                let q = bas >> s, reste = bas & ((UInt64(1) << s) - 1)
                n = q + (reste >= (UInt64(1) << (s - 1)) ? 1 : 0)
            }
        }
        var chiffres = String(n)
        while chiffres.count <= d { chiffres = "0" + chiffres }
        let coupe = chiffres.index(chiffres.endIndex, offsetBy: -d)
        return (negatif ? "-" : "") + chiffres[..<coupe] + (d > 0 ? "." + chiffres[coupe...] : "")
    }

    /// `a < b` entre deux textes : l'ordre des unités UTF-16.
    static func avant(_ a: String, _ b: String) -> Bool { a.utf16.lexicographicallyPrecedes(b.utf16) }

    /// `Number(v)`, `undefined` compris (NaN).
    static func nombre(_ v: JSONValeur?) -> Double { v?.nombreJS ?? .nan }

    /// `Number(v) || defaut`.
    static func nombre(_ v: JSONValeur?, ou defaut: Double) -> Double {
        let n = nombre(v)
        return n.isNaN || n == 0 ? defaut : n
    }

    static func vrai(_ v: JSONValeur?) -> Bool { v?.estVraiJS ?? false }

    /// La clé sous laquelle JavaScript range une valeur dans un objet (`objet[v]`).
    static func cle(_ v: JSONValeur?) -> String { v?.chaineJS ?? "undefined" }

    /// La médiane des valeurs finies (`mediane`), ou `nil` s'il n'y en a pas.
    static func mediane(_ valeurs: [Double]) -> Double? {
        let v = valeurs.filter { $0.isFinite }.sorted()
        if v.isEmpty { return nil }
        let m = v.count >> 1
        return v.count % 2 == 1 ? v[m] : (v[m - 1] + v[m]) / 2
    }

    /// L'ordre dans lequel JavaScript énumère les clés d'un objet : les entiers d'abord, croissants, puis les autres
    /// dans l'ordre où elles ont été posées.
    static func ordreDesCles(_ posees: [String]) -> [String] {
        var entiers: [(UInt64, String)] = [], autres: [String] = []
        for k in posees {
            let u = Array(k.utf8)
            let estEntier = !u.isEmpty && u.count <= 10 && u.allSatisfy { $0 >= 0x30 && $0 <= 0x39 } && (u.count == 1 || u[0] != 0x30)
            if estEntier, let n = UInt64(k), n <= 4_294_967_294 { entiers.append((n, k)) } else { autres.append(k) }
        }
        return entiers.sorted { $0.0 < $1.0 }.map(\.1) + autres
    }
}

/// Ce qui a été mangé : un repas ou une journée (`sumMeals`).
public struct Totaux: Equatable, Sendable {
    public var kcal = 0.0, proteines = 0.0, glucides = 0.0, lipides = 0.0
    /// Fibres, sucres, sel et gras saturés ne sont connus que pour les aliments qui les portent : le total dit sur
    /// combien d'aliments il repose (`renseignes` sur `aliments`), jamais un faux « 0 g de sel ».
    public var fibres = 0.0, sucres = 0.0, sel = 0.0, grasSatures = 0.0
    public var renseignes = 0, aliments = 0
}

/// La séance de musculation prévue un jour donné, et ce qu'elle coûtera (`prochainesSeances`).
public struct SeancePrevue: Equatable, Sendable {
    public var date: String
    /// « toi » (ajoutée à la main), « jours » (jours choisis) ou « habitude » (repérée dans les séances passées).
    public var source: String
    public var programmeDuJour: Bool
    public var programmeFixe: Bool
    /// Le programme prévu : son identifiant et son nom, tels qu'ils sont dans la liste des programmes.
    public var aProgramme: Bool
    public var programmeId: JSONValeur?
    public var programmeNom: JSONValeur?
    public var series: Double
    public var duree: Double
    public var kcal: Double
    /// D'où vient l'estimation : « historique » (tes dernières séances), « programme » (ce qu'il prévoit), « defaut ».
    public var origine: String
    public var nbBase: Int
    /// L'heure habituelle (10,5 pour 10 h 30), quand au moins deux séances la donnent.
    public var heure: Double?
}

/// La correction de la semaine d'après la balance (`correctionMaintenance`).
public struct Ajustement: Equatable, Sendable {
    public var jours: Int
    public var pesees: Int
    public var reelle: Double?
    public var conso: Double?
    public var formule: Double?
    public var pente: Double?
    public var confiance: Double?
    public var gras: Bool?
    public var kcal: Double
    public var lundi: String
    public var ref: Double?
    public var facteur: Double
}

/// L'objectif d'une journée et ce qui le compose (`computeTargets`).
public struct Cibles: Equatable, Sendable {
    /// Les calories à manger, et les grammes de protéines, glucides et lipides.
    public var cible: Double
    public var proteines: Double
    public var glucides: Double
    public var lipides: Double
    /// L'objectif avant la reprise de la semaine, et ce que la semaine reprend.
    public var cibleBase: Double
    public var reprise: Double
    public var depenseSeances: Double
    public var seancePrevue: SeancePrevue?
    public var prevueKcal: Double
    public var prevueObjectif: Double
    public var metabolisme: Double
    public var plancher: Double
    public var depense: Double
    public var depenseFormule: Double
    public var correction: Double
    public var ajustement: Ajustement?
    public var depensePas: Double
    public var poids: Double
    public var poidsEstime: Bool
    /// « maintien », « seche », « masse », « recomposition » (la valeur gardée dans la journée, telle quelle).
    public var objectif: JSONValeur
    public var sousPlancher: Bool
    /// « minimum » (1 200 / 1 500 kcal) ou « metabolisme ».
    public var plancherRaison: String
    /// Ce que la sèche retire à la dépense (0,2) ; 0 pour les autres objectifs.
    public var deficit: Double
    /// Pourquoi ce déficit est réduit (personne déjà mince, ou mineure), en une phrase.
    public var noteDeficit: String?
    /// Âge ou taille absents : le métabolisme est calculé sur 25 ans et 175 cm.
    public var estime: Bool
}

/// « Ta journée » : la dépense estimée ligne par ligne, l'objectif qui en découle, et ce qui l'explique.
public struct DetailDepense: Equatable, Sendable {
    public struct Ligne: Equatable, Sendable, Identifiable {
        public var id: String { libelle }
        public let libelle: String
        public let valeur: String
        /// La dépense totale, l'objectif et le plancher se lisent en gras, sous un filet.
        public let total: Bool

        init(libelle: String, valeur: String, total: Bool = false) {
            self.libelle = libelle
            self.valeur = valeur
            self.total = total
        }
    }

    public let lignes: [Ligne]
    /// L'eau à boire ce jour-là (une autre unité : à part).
    public let eau: Ligne
    /// D'où vient l'ajustement, en une phrase — quand la balance a parlé.
    public let note: String?
    /// « Aucun poids saisi pour ce jour… », ou rien.
    public let notePoids: String

    /// Ce que chaque ligne veut dire (« D'où viennent ces chiffres ? »).
    public static var explications: [(titre: String, texte: String)] {
        guard Regles.natives else { return explicationsWeb }
        return explicationsWeb.map { e in
            switch e.titre {
            case "Vie courante": return (e.titre, "× 1,2, soit environ 4 000 pas. Les pas au-delà s'ajoutent, jusqu'à 10 000.")
            case "Objectif": return (e.titre, e.texte + " Le déficit diminue sous un IMC de 20 ; il n'y en a plus sous 18,5, ni avant 18 ans.")
            case "Ajustement": return (e.titre, "tes repas notés et tes pesées disent peu à peu ce que tu dépenses vraiment, et corrigent la formule chaque lundi (±15 % au plus). Il faut 10 jours notés et 4 pesées sur deux semaines.")
            default: return e
            }
        } + [("Protéines", "2,6 g par kilo de masse maigre en sèche et en recomposition, 2,2 g sinon : ta masse maigre mesurée, ou estimée d'après ta taille, ton poids et ton âge."),
             ("Lipides et glucides", "0,8 g de lipides par kilo de poids, sans sortir de 25 à 30 % des calories. Les glucides sont ce qui reste.")]
    }

    static let explicationsWeb: [(titre: String, texte: String)] = [
        ("Métabolisme de base", "formule de Mifflin-St Jeor (poids, taille, âge, sexe), ou Katch-McArdle si ton % de masse grasse est noté (calcul sur ta masse maigre, protéines aussi)."),
        ("Vie courante", "× 1,2, soit environ 4 000 pas. Seuls les pas au-delà s'ajoutent."),
        ("Séances", "MET du Compendium of Physical Activities × ton poids, moins ce que tu aurais dépensé au repos. Cardio : selon ta vitesse si la distance est notée. Musculation : 3,5 MET repos compris, 2 à 4 min par série faite. La séance prévue aujourd'hui compte d'avance, estimée de la même façon ; dès que tu la notes, sa vraie dépense la remplace."),
        ("Ajustement", "chaque lundi, tes repas notés et ta balance des 4 dernières semaines corrigent la formule (±15 % au plus, 100 kcal par semaine). Il faut 10 jours notés et 4 pesées."),
        ("Objectif", "sèche −20 % (jamais sous le métabolisme de base), masse +15 %. Recomposition : calories du maintien, protéines de sèche.")
    ]
}

/// Les calculs de l'appli web sur les données d'un compte, à un instant : l'objectif du jour et tout ce dont il
/// dépend (métabolisme, pas, séances faites, séance prévue, ajustement à la balance, semaine équilibrée).
///
/// Une photographie : les données ne changent pas sous les calculs, qui gardent ce qu'ils ont déjà trouvé. Quand
/// les données changent, on en refait une.
public struct Calculs {
    public static let repas = ["breakfast", "lunch", "snack", "dinner"]
    static let detailsNutri = ["fib", "suc", "sel", "ags"]

    public let journees: [String: JSONValeur]
    public let profil: [String: JSONValeur]
    public let programmes: [JSONValeur]
    /// Les séances de musculation, la plus récente d'abord (l'ordre de l'appli web).
    public let seances: [JSONValeur]
    public let aujourdHui: String
    /// Les fonctions réservées à Pro sont-elles ouvertes ? (Dans l'app iPhone, tant que Pro n'y est pas vendu : oui.)
    public let accesPro: Bool
    /// Le fuseau de l'appareil : ne sert qu'à lire l'heure de début des séances.
    public let fuseau: TimeZone
    /// Les défis entre gymbros gagnés (gardés sur l'appareil) : ils donnent de l'XP de saison et le badge « Vainqueur ».
    public var defisGagnes: [DefiGagne] = []

    let jours: [String]
    private let mesures: [String: JSONValeur]
    private let joursMesures: [String]
    let memoire = Memoire()

    final class Memoire {
        var ajustements: [String: Ajustement?] = [:]
        var infos: [String: InfosJour?] = [:]
        var habitudes: Habitudes?
        var habitudesProgrammes: HabitudesProgrammes?
    }

    public init(journees: [String: JSONValeur], profil: [String: JSONValeur], programmes: [JSONValeur] = [], seances: [JSONValeur] = [],
                aujourdHui: String, accesPro: Bool = true, fuseau: TimeZone = .current) {
        self.journees = journees
        self.profil = profil
        self.programmes = programmes
        self.seances = seances
        self.aujourdHui = aujourdHui
        self.accesPro = accesPro
        self.fuseau = fuseau
        jours = journees.keys.sorted(by: MathJS.avant)
        mesures = profil["mesures"]?.objet ?? [:]
        joursMesures = mesures.keys.sorted(by: MathJS.avant)
    }

    public init(coffre: Coffre, aujourdHui: String, accesPro: Bool = true, fuseau: TimeZone = .current) {
        self.init(journees: coffre.journees, profil: coffre.profil, programmes: coffre.programmes, seances: coffre.seances,
                  aujourdHui: aujourdHui, accesPro: accesPro, fuseau: fuseau)
        defisGagnes = coffre.defisGagnes.compactMap(DefiGagne.init(json:))
    }

    // MARK: Ce qui a été mangé

    /// Le total d'une journée (`sumMeals`).
    public static func totaux(_ journee: JSONValeur?) -> Totaux {
        var kcal = 0.0, p = 0.0, c = 0.0, f = 0.0, fib = 0.0, suc = 0.0, sel = 0.0, ags = 0.0
        var t = Totaux()
        for m in repas {
            for a in journee?["meals"]?[m]?.liste ?? [] {
                kcal += MathJS.nombre(a["kcal"], ou: 0)
                p += MathJS.nombre(a["p"], ou: 0)
                c += MathJS.nombre(a["c"], ou: 0)
                f += MathJS.nombre(a["f"], ou: 0)
                t.aliments += 1
                if detailsNutri.contains(where: { k in a[k].map { !$0.estNul && $0 != .texte("") } ?? false }) {
                    t.renseignes += 1
                    fib += MathJS.nombre(a["fib"], ou: 0)
                    suc += MathJS.nombre(a["suc"], ou: 0)
                    sel += MathJS.nombre(a["sel"], ou: 0)
                    ags += MathJS.nombre(a["ags"], ou: 0)
                }
            }
        }
        t.kcal = MathJS.arrondi(kcal)
        t.proteines = MathJS.arrondi(p)
        t.glucides = MathJS.arrondi(c)
        t.lipides = MathJS.arrondi(f)
        t.fibres = MathJS.arrondi(fib * 10) / 10
        t.sucres = MathJS.arrondi(suc * 10) / 10
        t.sel = MathJS.arrondi(sel * 100) / 100
        t.grasSatures = MathJS.arrondi(ags * 10) / 10
        return t
    }

    /// Les calories d'un repas (`mealKcal`).
    public static func kcalRepas(_ journee: JSONValeur?, _ repas: String) -> Double {
        MathJS.arrondi((journee?["meals"]?[repas]?.liste ?? []).reduce(0) { $0 + MathJS.nombre($1["kcal"], ou: 0) })
    }

    /// Les repères du jour pour les fibres, les sucres, le sel et les gras saturés (`reperesDetailsNutri`).
    public static func reperesDetails(kcalObjectif: Double) -> (fibres: Double, sucres: Double, sel: Double, grasSatures: Double) {
        let k = MathJS.max(0, kcalObjectif.isNaN ? 0 : kcalObjectif)
        return (30, MathJS.arrondi(k * 0.10 / 4), 5, MathJS.arrondi(k * 0.10 / 9))
    }

    // MARK: La dernière valeur connue

    /// Le rang du dernier jour ≤ `avant` dans une liste triée, ou −1 (`dernierIndexAvant`).
    private static func dernierIndexAvant(_ dates: [String], _ avant: String) -> Int {
        var bas = 0, haut = dates.count - 1, res = -1
        while bas <= haut {
            let m = (bas + haut) >> 1
            if !MathJS.avant(avant, dates[m]) {
                res = m
                bas = m + 1
            } else { haut = m - 1 }
        }
        return res
    }

    /// Le dernier poids noté à cette date (`dernierPoidsConnu`) : sans lui, chaque journée repartirait à 70 kg.
    public func dernierPoidsConnu(_ avant: String) -> Double {
        dernierPoids(avant) ?? (Regles.natives ? 70 : MathJS.nombre(profil["weight"], ou: 70))
    }

    /// Le même, ou rien : les 70 kg d'office ne sont le poids de personne.
    func dernierPoids(_ avant: String) -> Double? {
        var i = Calculs.dernierIndexAvant(jours, avant)
        while i >= 0 {
            if let w = Calculs.poidsNote(journees[jours[i]]?["weight"]) { return w }
            i -= 1
        }
        return Regles.natives ? Calculs.poidsNote(profil["weight"]) : nil
    }

    /// Un poids noté ; rien s'il manque ou, dans l'app, s'il n'est pas possible.
    static func poidsNote(_ v: JSONValeur?) -> Double? {
        let w = MathJS.nombre(v)
        guard w.isFinite && w > 0 else { return nil }
        return Regles.natives && !Regles.poidsPossible.contains(w) ? nil : w
    }

    /// La dernière pesée d'avant ce jour (`dernierePeseeAvant`) : son jour et son poids.
    public func dernierePeseeAvant(_ jour: String) -> (jour: String, poids: Double)? {
        var i = Calculs.dernierIndexAvant(jours, Jours.decaler(jour, -1))
        while i >= 0 {
            if let w = Calculs.poidsNote(journees[jours[i]]?["weight"]) { return (jours[i], w) }
            i -= 1
        }
        return nil
    }

    /// « Ta journée » : d'où vient l'objectif du jour (`majDetailDepense`) — la dépense estimée ligne par ligne, puis
    /// l'objectif qui en découle, l'eau à boire, et ce que la balance y a changé.
    public func detailDepense(_ jour: String) -> DetailDepense { detailDepense(cibles(jour: jour), jour: jour) }

    /// Le même détail, pour un objectif déjà calculé.
    public func detailDepense(_ t: Cibles, jour: String) -> DetailDepense {
        func kcal(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 0) + " kcal" }
        func tel(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 3).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") }
        // Le sport sur une seule ligne : les séances faites et la séance prévue aujourd'hui, comptée d'avance.
        let prevue = t.seancePrevue
        let nomPrevu = prevue.map { $0.aProgramme ? ($0.programmeNom ?? .nul).chaineJS + ", " : "" } ?? ""
        let sport = prevue == nil ? "Séances de sport"
            : t.depenseSeances > 0 ? "Séances de sport (dont " + (nomPrevu.isEmpty ? "une prévue" : nomPrevu + "prévue") + ")"
            : "Séance de sport (" + nomPrevu + "prévue)"
        var lignes = [
            DetailDepense.Ligne(libelle: "Métabolisme de base", valeur: kcal(t.metabolisme)),
            DetailDepense.Ligne(libelle: "Vie courante (× 1,2)", valeur: kcal(MathJS.arrondi(t.metabolisme * 0.2))),
            DetailDepense.Ligne(libelle: Regles.natives ? "Pas, de 4 000 à 10 000" : "Pas au-delà de 4 000", valeur: "+ " + kcal(t.depensePas)),
            DetailDepense.Ligne(libelle: sport, valeur: "+ " + kcal(t.depenseSeances + (prevue != nil ? t.prevueKcal : 0)))
        ]
        if t.correction != 0 && !t.correction.isNaN {
            lignes.append(.init(libelle: "Ajustement d'après ta balance", valeur: (t.correction > 0 ? "+ " : "− ") + kcal(abs(t.correction))))
        }
        let objectif = t.objectif.texte ?? t.objectif.chaineJS
        let seche = t.deficit > 0 ? "sèche −" + String(Int(MathJS.arrondi(t.deficit * 100))) + " %" : "sèche sans déficit"
        let nom = ["seche": seche, "masse": "masse +15 %", "maintien": "maintien", "recomposition": "recomposition"][objectif] ?? objectif
        lignes.append(.init(libelle: "Dépense totale estimée", valeur: kcal(t.depense), total: true))
        lignes.append(.init(libelle: "Objectif (" + nom + ")", valeur: kcal(t.cible), total: true))
        if t.sousPlancher {
            lignes.append(.init(libelle: Regles.natives && t.plancherRaison == "minimum" ? "Relevé au minimum conseillé" : "Ramené au métabolisme de base", valeur: "plancher", total: true))
        }
        var note: String?
        if let a = t.ajustement, let reelle = a.reelle {
            note = Regles.natives ? "D'après tes repas et tes pesées, tu dépenses environ " + tel(reelle) + "\u{a0}kcal par jour ; la formule en prévoyait "
                + (a.formule.map(tel) ?? "—") + ". Affiné chaque lundi, en douceur : une pesée isolée n'y change presque rien."
                : "D'après tes repas et ta balance des 4 dernières semaines, tu dépenses environ " + tel(reelle) + "\u{a0}kcal par jour ; la formule en prévoyait "
                + (a.formule.map(tel) ?? "undefined") + ". Recalculé chaque lundi, 100\u{a0}kcal d'écart au plus d'une semaine à l'autre."
        }
        if let deficit = t.noteDeficit { note = [deficit, note].compactMap { $0 }.joined(separator: "\n") }
        return DetailDepense(lignes: lignes, eau: .init(libelle: "Objectif eau", valeur: tel(quotaEau(jour)) + " ml"), note: note,
                             notePoids: t.poidsEstime ? "Aucun poids saisi pour ce jour : calcul basé sur " + JSONValeur.nombreFr(t.poids) + " kg (dernier poids connu)." : "")
    }

    /// Ce que le Profil dit de l'ajustement de l'objectif d'après la balance (`texteAjustement`) : coupé, la
    /// correction de la semaine, ou ce qu'il faut pour qu'il y en ait une.
    public func texteAjustement() -> String {
        if !accesPro { return "Avec Pro, ton objectif est corrigé chaque lundi d'après tes repas notés et ta balance." }
        if profil["ajustementBalance"] == .bool(false) { return "Désactivé : ton objectif suit la formule seule." }
        let a = correctionMaintenance(aujourdHui)
        if let a, a.kcal != 0, !a.kcal.isNaN {
            // Le nombre comme `toLocaleString('fr-FR')` l'écrit : les milliers séparés par une espace fine insécable.
            let kcal = JSONValeur.nombreFr(abs(a.kcal), decimales: 3).replacingOccurrences(of: "\u{a0}", with: "\u{202f}")
            return "Cette semaine : " + (a.kcal > 0 ? "+" : "−") + kcal + "\u{a0}kcal sur ta dépense. Recalculé chaque lundi d'après tes repas notés et tes pesées."
        }
        if let a, a.reelle != nil { return "Cette semaine : la formule tombe juste, aucun ajustement. Recalculé chaque lundi." }
        return Regles.natives ? "Tes repas notés et tes pesées corrigent peu à peu la formule, chaque lundi. Il faut 10 jours notés et 4 pesées sur deux semaines."
            : "Chaque lundi, tes repas notés et tes pesées des 4 dernières semaines corrigent la formule. Il faut 10 jours notés et 4 pesées."
    }

    /// L'eau à boire dans la journée (`quotaEauSuggere`), en ml — calculée, jamais réglée : tant de ml par kg selon
    /// l'âge (35 avant 30 ans, 33 jusqu'à 55, 30 jusqu'à 65, 28 après), 5 % de moins pour une femme, 10 ml par
    /// minute de sport notée ce jour-là ; arrondie à 100 ml, jamais sous 1,2 l.
    public func quotaEau(_ jour: String) -> Double {
        let poids = dernierPoidsConnu(jour)
        let age = MathJS.nombre(profil["age"], ou: 25)
        let minutes = (journees[jour]?["workouts"]?.liste ?? []).reduce(0.0) { $0 + MathJS.nombre($1["time"], ou: 0) }
        var mlParKg = 35.0
        if age >= 65 { mlParKg = 28 } else if age >= 55 { mlParKg = 30 } else if age >= 30 { mlParKg = 33 }
        if profil["gender"] == .texte("f") { mlParKg *= 0.95 }
        return MathJS.max(1200, MathJS.arrondi((poids * mlParKg + minutes * 10) / 100) * 100)
    }

    /// Le dernier pourcentage de masse grasse mesuré à cette date (`derniereGrassePctConnue`).
    public func derniereGrassePctConnue(_ avant: String) -> Double? { derniereGrasse(avant)?.pct }

    /// La même, avec son jour. Dans l'app, une valeur impossible ne compte pas : la mesure d'avant sert.
    func derniereGrasse(_ avant: String) -> (jour: String, pct: Double)? {
        var i = Calculs.dernierIndexAvant(joursMesures, avant)
        while i >= 0 {
            let g = MathJS.nombre(mesures[joursMesures[i]]?["grassePct"])
            if g.isFinite && g > 0 && (!Regles.natives || Regles.grassePossible.contains(g)) { return (joursMesures[i], g) }
            i -= 1
        }
        return nil
    }

    /// L'objectif en vigueur à cette date (`dernierObjectifConnu`) : celui du dernier changement explicite.
    public func dernierObjectifConnu(_ avant: String) -> JSONValeur {
        var i = Calculs.dernierIndexAvant(jours, avant)
        while i >= 0 {
            if let g = journees[jours[i]]?["goal"], g.estVraiJS { return g }
            i -= 1
        }
        return "maintien"
    }

    private func jourOuAujourdHui(_ jour: String?) -> String {
        if let j = jour, !j.isEmpty { return j }
        return aujourdHui
    }

    /// Le métabolisme de base (`metabolismeDeBase`) : Katch-McArdle quand la masse grasse est mesurée, sinon
    /// Mifflin-St Jeor.
    public func metabolismeDeBase(poids: Double, jour: String?) -> Double {
        let taille = MathJS.nombre(profil["height"], ou: 175), age = MathJS.nombre(profil["age"], ou: 25)
        let grasse = derniereGrassePctConnue(jourOuAujourdHui(jour))
        if let g = grasse {
            let maigre = poids * (1 - g / 100)
            if maigre != 0 && !maigre.isNaN { return 370 + 21.6 * maigre }
        }
        return 10 * poids + 6.25 * taille - 5 * age + (profil["gender"] == .texte("f") ? -161 : 5)
    }

    // MARK: La dépense d'une séance

    static let metSports: [String: Double] = ["musculation": 3.5, "course": 9.0, "natation": 7.0, "cyclisme": 7.5, "hiit": 8.0, "foot": 8.0, "marche_rapide": 4.5, "rameur": 7.0]
    static let facteurIntensite: [String: Double] = ["1": 0.8, "2": 1, "3": 1.2]
    static let metParVitesse: [String: [(Double, Double)]] = [
        "course": [(6.4, 6.0), (8.0, 8.3), (9.7, 9.8), (11.3, 11.0), (12.9, 11.8), (14.5, 12.8), (16.1, 14.5), (17.7, 16.0), (19.3, 19.0)],
        "marche_rapide": [(3.2, 2.8), (4.0, 3.0), (4.8, 3.5), (5.6, 4.3), (6.4, 5.0), (7.2, 7.0), (8.0, 8.3)],
        "cyclisme": [(12, 4.0), (17.7, 6.8), (20.9, 8.0), (24.1, 10.0), (28.2, 12.0), (33, 15.8)]
    ]
    static let vitessePlausible: [String: (Double, Double)] = ["course": (4, 25), "marche_rapide": (2, 9), "cyclisme": (5, 60)]

    /// Le MET d'une séance dont la distance est connue, d'après sa vitesse (`metSelonVitesse`).
    static func metSelonVitesse(_ type: String, minutes: Double, km: Double) -> Double? {
        guard let table = metParVitesse[type], let bornes = vitessePlausible[type] else { return nil }
        let v = km / (minutes / 60)
        if !(v > 0) || !v.isFinite { return nil }
        if v < bornes.0 || v > bornes.1 { return nil }
        if v <= table[0].0 { return table[0].1 }
        for k in 1..<table.count {
            let (v0, m0) = table[k - 1], (v1, m1) = table[k]
            if v <= v1 { return m0 + (m1 - m0) * (v - v0) / (v1 - v0) }
        }
        return table[table.count - 1].1
    }

    /// La dépense NETTE d'une séance (`kcalSeance`) : la dépense brute moins le repos de la même durée, déjà compté
    /// dans le métabolisme de base.
    public static func kcalSeance(type: JSONValeur?, minutes: JSONValeur?, poids: Double, seriesFaites: JSONValeur?, intensite: JSONValeur?,
                                  distance: JSONValeur? = nil, metabolisme: Double? = nil) -> Double {
        let reposParMin: Double
        if let b = metabolisme, b > 0 { reposParMin = b / 1440 } else { reposParMin = 3.5 * poids / 200 }
        func net(_ met: Double, _ min: Double) -> Double { MathJS.max(0, met * 3.5 * poids / 200 - reposParMin) * min }
        let n = MathJS.nombre(seriesFaites)
        if type == .texte("musculation") && n > 0 {
            let m = MathJS.nombre(minutes)
            return net(3.5, m > 0 ? MathJS.min(MathJS.max(m, n * 2), n * 4) : n * 3)
        }
        let sport = MathJS.cle(type)
        guard let base = metSports[sport] else { return 0 }
        let met = metSelonVitesse(sport, minutes: MathJS.nombre(minutes), km: MathJS.nombre(distance))
            ?? base * (facteurIntensite[MathJS.cle(intensite)] ?? 1)
        return net(met, MathJS.nombre(minutes, ou: 0))
    }

    // MARK: Les séances prévues

    static let prevuesSemaines = 8, prevuesPart = 0.5, prevuesMin = 2, prevuesPauseJours = 10
    static let ordreJours = [1, 2, 3, 4, 5, 6, 0]

    /// Le jour de la semaine d'une date (0 = dimanche), ou `nil` si ce n'en est pas une.
    static func jourSemaine(_ jour: String) -> Int? {
        guard let n = Jours.numero(jour) else { return nil }
        return ((n + 4) % 7 + 7) % 7
    }

    /// Le lundi de la semaine d'une date (`lundiDe`).
    static func lundiDe(_ jour: String) -> String {
        guard let w = jourSemaine(jour) else { return jour }
        return Jours.decaler(jour, -((w + 6) % 7))
    }

    /// Le nombre de séries faites d'une séance (`seriesFaitesSeance`).
    static func seriesFaites(_ seance: JSONValeur?) -> Int {
        (seance?["exercices"]?.liste ?? []).reduce(0) { n, e in
            n + (e["series"]?.liste ?? []).filter { MathJS.vrai($0["fait"]) }.count
        }
    }

    struct Reglage {
        var mode: String
        var jours: [Double]
        var exceptions: [String: JSONValeur]
        var programmes: [String: JSONValeur]
    }

    func reglageSeancesPrevues() -> Reglage {
        let r = profil["seancesPrevues"]
        let mode = r?["mode"]?.texte ?? ""
        return Reglage(mode: ["auto", "jours", "off"].contains(mode) ? mode : "auto",
                       jours: (r?["jours"]?.liste ?? []).map(\.nombreJS).filter { $0 >= 0 && $0 <= 6 },
                       exceptions: r?["exceptions"]?.objet ?? [:],
                       programmes: r?["programmes"]?.objet ?? [:])
    }

    /// Une séance de musculation a-t-elle eu lieu ce jour-là ? (`seanceMuscuFaite`)
    func seanceMuscuFaite(_ date: String) -> Bool {
        if let ws = journees[date]?["workouts"]?.liste, ws.contains(where: { $0["type"] == .texte("musculation") }) { return true }
        return seances.contains { $0["date"] == .texte(date) && Calculs.seriesFaites($0) > 0 }
    }

    struct Habitudes {
        var jours: [Int] = []
        var semaines = 0
        var pause = false
    }

    /// Les jours de la semaine où la personne s'entraîne d'habitude (`habitudesSeance`).
    func habitudesSeance() -> Habitudes {
        if let h = memoire.habitudes { return h }
        var dates = Set<String>()
        for h in seances {
            if let d = h["date"]?.texte, !d.isEmpty, Calculs.seriesFaites(h) > 0 { dates.insert(d) }
        }
        for (d, j) in journees {
            if let ws = j["workouts"]?.liste, ws.contains(where: { $0["type"] == .texte("musculation") }) { dates.insert(d) }
        }
        let passees = dates.filter { MathJS.avant($0, aujourdHui) }.sorted(by: MathJS.avant)
        var res = Habitudes()
        if let premiere = passees.first, let derniere = passees.last {
            var debut = Jours.decaler(aujourdHui, -7 * Calculs.prevuesSemaines)
            if MathJS.avant(debut, premiere) { debut = premiere }
            if let duree = Jours.ecart(de: debut, a: aujourdHui) {
                res.semaines = Int((Double(duree) / 7).rounded(.down))
                res.pause = MathJS.avant(derniere, Jours.decaler(aujourdHui, -Calculs.prevuesPauseJours))
                if duree >= 14 && !res.pause {
                    var occ = [Int](repeating: 0, count: 7), faits = [Int](repeating: 0, count: 7)
                    var d = debut, garde = 0
                    while MathJS.avant(d, aujourdHui) && garde < 4000 {
                        garde += 1
                        if let w = Calculs.jourSemaine(d) {
                            occ[w] += 1
                            if dates.contains(d) { faits[w] += 1 }
                        }
                        d = Jours.decaler(d, 1)
                    }
                    res.jours = Calculs.ordreJours.filter { w in faits[w] >= Calculs.prevuesMin && Double(faits[w]) / Double(occ[w]) >= Calculs.prevuesPart }
                }
            }
        }
        memoire.habitudes = res
        return res
    }

    /// `normaliserRecherche` : minuscules, sans accents, tout ce qui n'est ni lettre ni chiffre devient une espace.
    public static func normaliserRecherche(_ t: JSONValeur?) -> String {
        guard let v = t, v.estVraiJS else { return "" }
        let bas = v.chaineJS.lowercased().replacingOccurrences(of: "\u{153}", with: "oe").replacingOccurrences(of: "\u{e6}", with: "ae")
        var sortie = "", blanc = false
        for u in bas.decomposedStringWithCanonicalMapping.unicodeScalars {
            if u.value >= 0x300 && u.value <= 0x36F { continue }
            if (u.value >= 0x61 && u.value <= 0x7A) || (u.value >= 0x30 && u.value <= 0x39) {
                if blanc && !sortie.isEmpty { sortie.append(" ") }
                blanc = false
                sortie.unicodeScalars.append(u)
            } else { blanc = true }
        }
        return sortie
    }

    /// Le programme d'une séance passée, parmi les programmes actuels (`programmeDeSeance`) : son rang dans la liste.
    func programmeDeSeance(_ h: JSONValeur) -> Int? {
        if programmes.isEmpty { return nil }
        if let id = h["programmeId"], id.estVraiJS, let i = programmes.firstIndex(where: { $0["id"] == id }) { return i }
        let nom = MathJS.vrai(h["programmeNom"]) ? Calculs.normaliserRecherche(h["programmeNom"]) : ""
        if !nom.isEmpty && nom != Calculs.normaliserRecherche("Séance libre"),
           let i = programmes.firstIndex(where: { Calculs.normaliserRecherche($0["nom"]) == nom }) { return i }
        func exercices(_ v: JSONValeur) -> Set<String> {
            Set((v["exercices"]?.liste ?? []).compactMap { e in e["exerciceId"].flatMap { $0.estVraiJS ? $0.canonique : nil } })
        }
        let exos = exercices(h)
        if exos.isEmpty { return nil }
        var meilleur: Int?, score = 0.0
        for (i, p) in programmes.enumerated() {
            let ep = exercices(p)
            if ep.isEmpty { continue }
            let commun = exos.filter { ep.contains($0) }.count
            let sc = Double(commun) / Double(exos.count + ep.count - commun)
            if sc > score {
                score = sc
                meilleur = i
            }
        }
        return score >= 0.5 ? meilleur : nil
    }

    /// La clé d'une séance de l'historique (`cleSeanceMuscu`).
    static func cleSeance(_ h: JSONValeur) -> String {
        if let id = h["id"], id.estVraiJS { return id.canonique }
        let fin: JSONValeur = MathJS.vrai(h["fin"]) ? h["fin"]! : MathJS.vrai(h["debut"]) ? h["debut"]! : ""
        return JSONValeur.texte(MathJS.cle(h["date"]) + "|" + fin.chaineJS).canonique
    }

    struct HabitudesProgrammes {
        /// Le programme de chaque jour de la semaine, celui qui suit d'habitude chaque programme, le dernier fait :
        /// des rangs dans la liste des programmes (`nil` : trouvé dans les séances mais plus dans la liste).
        var jour: [Int: Int?] = [:]
        var suivant: [String: Int?] = [:]
        var derniere: Int?
        var programmeDe: [String: JSONValeur?] = [:]
    }

    /// Ce que les séances passées disent des programmes (`habitudesProgrammes`).
    func habitudesProgrammes() -> HabitudesProgrammes {
        if let h = memoire.habitudesProgrammes { return h }
        var res = HabitudesProgrammes()
        defer { memoire.habitudesProgrammes = res }
        if programmes.isEmpty { return res }
        var faites: [(date: String, fin: Double, p: Int, rang: Int)] = []
        for h in seances {
            guard let date = h["date"]?.texte, !date.isEmpty, !MathJS.avant(aujourdHui, date), let p = programmeDeSeance(h) else { continue }
            res.programmeDe[Calculs.cleSeance(h)] = .some(programmes[p]["id"])
            faites.append((date, MathJS.nombre(h["fin"], ou: 0), p, faites.count))
        }
        // Par date, puis par heure de fin ; à égalité, l'ordre de l'historique (le tri de JavaScript est stable).
        faites.sort { a, b in
            if a.date != b.date { return MathJS.avant(a.date, b.date) }
            if a.fin != b.fin { return a.fin < b.fin }
            return a.rang < b.rang
        }
        res.derniere = faites.last?.p
        let debut = Jours.decaler(aujourdHui, -7 * Calculs.prevuesSemaines)
        var parJour: [Int: [Int]] = [:]
        for x in faites where !MathJS.avant(x.date, debut) {
            if let w = Calculs.jourSemaine(x.date) { parJour[w, default: []].append(x.p) }
        }
        /// Le plus fréquent d'une suite de programmes : sa clé et son nombre (le premier, dans l'ordre des clés de
        /// JavaScript, parmi les plus fréquents).
        func plusFrequent(_ rangs: [Int]) -> (cle: String, compte: Int)? {
            var compte: [String: Int] = [:], posees: [String] = []
            for p in rangs {
                let k = MathJS.cle(programmes[p]["id"])
                if compte[k] == nil { posees.append(k) }
                compte[k, default: 0] += 1
            }
            var meilleur: (cle: String, compte: Int)?
            for k in MathJS.ordreDesCles(posees) where compte[k]! > (meilleur?.compte ?? 0) { meilleur = (k, compte[k]!) }
            return meilleur
        }
        func parCle(_ k: String) -> Int? { programmes.firstIndex { $0["id"] == .texte(k) } }
        for (w, l) in parJour {
            let n = l.count
            if n >= 2 && programmes[l[n - 1]]["id"] == programmes[l[n - 2]]["id"] {
                res.jour[w] = .some(l[n - 1])
                continue
            }
            if let m = plusFrequent(l), m.compte >= 2 && m.compte * 2 > n { res.jour[w] = .some(parCle(m.cle)) }
        }
        var suite: [String: [Int]] = [:]
        let recentes = Array(faites.suffix(60))
        for i in recentes.indices.dropFirst() {
            suite[MathJS.cle(programmes[recentes[i - 1].p]["id"]), default: []].append(recentes[i].p)
        }
        for (a, l) in suite {
            if let m = plusFrequent(l), m.compte >= 2 { res.suivant[a] = .some(parCle(m.cle)) }
        }
        return res
    }

    /// Le programme qui vient après `p` : l'ordre habituel, sinon celui de la liste (`programmeApres`).
    func programmeApres(_ p: Int?, _ hab: HabitudesProgrammes) -> Int {
        if let p = p, let s = hab.suivant[MathJS.cle(programmes[p]["id"])], let rang = s { return rang }
        let i = p.flatMap { p in programmes.firstIndex { $0["id"] == programmes[p]["id"] } } ?? -1
        return (i + 1) % programmes.count
    }

    /// Le nombre de séries qu'un exercice de programme prévoit (`normaliserSeriesProgramme(...).length`).
    static func seriesPrevues(_ exercice: JSONValeur) -> Double {
        if let l = exercice["series"]?.liste { return Double(l.count) }
        return MathJS.max(1, MathJS.nombre(exercice["series"], ou: 3)).rounded(.up)
    }

    /// L'heure (10,5 pour 10 h 30) d'un instant en millisecondes, au fuseau de l'appareil.
    func heureDe(_ ms: Double) -> Double {
        guard ms.isFinite, abs(ms) <= 8.64e15 else { return .nan }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        let x = c.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms.rounded(.towardZero) / 1000))
        return Double(x.hour ?? 0) + Double(x.minute ?? 0) / 60
    }

    /// Ce que coûtera la séance du programme `p` (ou une séance sans programme) ce jour-là (`estimationSeance`).
    func estimationSeance(_ p: Int?, date: String, source: String, programmeDuJour: Bool, programmeFixe: Bool) -> SeancePrevue {
        let faites = seances.filter { Calculs.seriesFaites($0) > 0 }
        var base: [JSONValeur]
        if let p = p {
            let de = habitudesProgrammes().programmeDe, id = programmes[p]["id"]
            base = Array(faites.filter { (de[Calculs.cleSeance($0)] ?? nil) == id }.prefix(3))
        } else { base = Array(faites.prefix(5)) }
        var origine = base.isEmpty ? "" : "historique"
        var series = base.isEmpty ? nil : MathJS.mediane(base.map { Double(Calculs.seriesFaites($0)) })
        if !((series ?? .nan) > 0), let p = p {
            series = (programmes[p]["exercices"]?.liste ?? []).reduce(0) { $0 + Calculs.seriesPrevues($1) }
            origine = "programme"
        }
        if !((series ?? .nan) > 0) {
            series = 18
            origine = "defaut"
        }
        let nbSeries = MathJS.arrondi(series ?? 18)
        var dureeBase: Double?
        if !base.isEmpty { dureeBase = MathJS.mediane(base.map { MathJS.nombre($0["dureeMin"]) }.filter { $0 > 0 }) }
        let duree = MathJS.arrondi((dureeBase ?? 0) != 0 ? dureeBase! : nbSeries * 3)
        let poids = Regles.natives ? dernierPoidsConnu(date) : MathJS.nombre(journees[date]?["weight"], ou: dernierPoidsConnu(date))
        let kcal = MathJS.arrondi(Calculs.kcalSeance(type: "musculation", minutes: .nombre(duree), poids: poids, seriesFaites: .nombre(nbSeries), intensite: nil,
                                                    metabolisme: metabolismeDeBase(poids: poids, jour: date)))
        let w = Calculs.jourSemaine(date)
        let avecDebut = seances.filter { MathJS.nombre($0["debut"]) > 0 }
        let memeJour = avecDebut.filter { h in h["date"]?.texte.flatMap { Calculs.jourSemaine($0) } == w && MathJS.vrai(h["date"]) }
            .prefix(6).map { heureDe(MathJS.nombre($0["debut"])) }
        let heures = memeJour.count >= 2 ? Array(memeJour) : avecDebut.prefix(8).map { heureDe(MathJS.nombre($0["debut"])) }
        return SeancePrevue(date: date, source: source, programmeDuJour: programmeDuJour, programmeFixe: programmeFixe,
                            aProgramme: p != nil, programmeId: p.flatMap { programmes[$0]["id"] }, programmeNom: p.flatMap { programmes[$0]["nom"] },
                            series: nbSeries, duree: duree, kcal: kcal, origine: origine, nbBase: base.count,
                            heure: heures.count >= 2 ? MathJS.mediane(heures) : nil)
    }

    /// Les séances prévues d'aujourd'hui à dans `nbJours` − 1 jours (`prochainesSeances`). Celle d'aujourd'hui n'y
    /// est plus dès qu'elle est faite : c'est sa vraie dépense qui compte.
    public func prochainesSeances(_ nbJours: Int) -> [SeancePrevue] {
        let r = reglageSeancesPrevues()
        let habP = programmes.isEmpty ? nil : habitudesProgrammes()
        var precedent = habP?.derniere
        var res: [SeancePrevue] = []
        for k in 0..<max(0, nbJours) {
            let date = Jours.decaler(aujourdHui, k)
            guard let w = Calculs.jourSemaine(date) else { continue }
            if k == 0 && seanceMuscuFaite(date) { continue }
            let exc = r.exceptions[date]
            var source: String?
            if exc == .bool(false) { continue }
            if exc == .bool(true) { source = "toi" } else if r.mode == "off" { continue } else if r.mode == "jours" {
                if r.jours.contains(Double(w)) { source = "jours" }
            } else if habitudesSeance().jours.contains(w) { source = "habitude" }
            guard let s = source else { continue }
            var fixe: Int?
            if let id = r.programmes[String(w)], id.estVraiJS { fixe = programmes.firstIndex { $0["id"] == id } }
            let duJour: Int? = habP.flatMap { $0.jour[w] ?? nil }
            let p: Int? = fixe ?? (habP.map { duJour ?? programmeApres(precedent, $0) })
            if let p = p { precedent = p }
            res.append(estimationSeance(p, date: date, source: s, programmeDuJour: fixe != nil || duJour != nil, programmeFixe: fixe != nil))
        }
        return res
    }

    /// La séance prévue aujourd'hui et pas encore faite (`seancePrevueDuJour`).
    public func seancePrevueDuJour(_ date: String) -> SeancePrevue? {
        date == aujourdHui ? prochainesSeances(1).first : nil
    }

    // MARK: L'ajustement d'après la balance

    static let ajustFenetre = 28, ajustJoursMin = 10, ajustPeseesMin = 4, ajustEtendueMin = 14.0
    static let ajustPasSemaine = 100.0, ajustPlafond = 0.15, ajustSemainesMax = 104
    static let kcalParKg = 7700.0, kcalKgGras = 9440.0, kcalKgMaigre = 1816.0
    static let compoMesuresMin = 8, compoEtendueMin = 21.0, compoIncertitudeMax = 150.0

    /// Ce que la composition corporelle dit de la tendance du poids (`partGrasMaigre`) : de quoi séparer le gras de la
    /// masse maigre, ou la raison pour laquelle on ne le peut pas.
    struct CompoGrasMaigre: Equatable {
        /// Les calories par jour que représente la variation du gras et de la masse maigre.
        var kcalJour: Double?
        var penteGras: Double?
        var penteMaigre: Double?
        /// Le nombre de mesures retenues.
        var mesures = 0
        /// « peu », « courte », « bruit » ou « incoherent » quand on ne peut pas.
        var raison: String?
    }

    /// Gras ou muscle ? (`partGrasMaigre`) : les calories stockées ou puisées par jour, quand la balance mesure la
    /// masse grasse assez souvent ; sinon `nil` (on garde 7 700 kcal par kilo).
    static func partGrasMaigre(pentePoids: Double, points: [(Double, Double?, Double)], fenetre: Double) -> Double? {
        partGrasMaigreDetail(pentePoids: pentePoids, points: points, fenetre: fenetre).kcalJour
    }

    static func partGrasMaigreDetail(pentePoids: Double, points: [(Double, Double?, Double)], fenetre: Double) -> CompoGrasMaigre {
        let pts: [(Double, Double)] = points.compactMap { p in
            guard let poids = p.1, poids > 0, p.2 > 2, p.2 < 70 else { return nil }
            return (p.0, poids * p.2 / 100)
        }.sorted { $0.0 < $1.0 }
        let n = pts.count
        if n < compoMesuresMin { return CompoGrasMaigre(mesures: n, raison: "peu") }
        if pts[n - 1].0 - pts[0].0 < MathJS.max(compoEtendueMin, fenetre / 2) { return CompoGrasMaigre(mesures: n, raison: "courte") }
        let mx = pts.reduce(0) { $0 + $1.0 } / Double(n), my = pts.reduce(0) { $0 + $1.1 } / Double(n)
        let sxx = pts.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
        let penteGras = pts.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / sxx
        let residus = pts.reduce(0) { a, p in
            let e = p.1 - my - penteGras * (p.0 - mx)
            return a + e * e
        }
        if (kcalKgGras - kcalKgMaigre) * (residus / Double(n - 2) / sxx).squareRoot() > compoIncertitudeMax { return CompoGrasMaigre(mesures: n, raison: "bruit") }
        let penteMaigre = pentePoids - penteGras
        if abs(penteMaigre) * 7 > 0.5 || abs(penteGras) * 7 > 1.5 { return CompoGrasMaigre(mesures: n, raison: "incoherent") }
        return CompoGrasMaigre(kcalJour: penteGras * kcalKgGras + penteMaigre * kcalKgMaigre, penteGras: penteGras, penteMaigre: penteMaigre, mesures: n)
    }

    struct InfosJour {
        var kcal: Double
        var poids: Double?
        var formule: Double?
    }

    func infosJour(_ d: String) -> InfosJour? {
        if let connu = memoire.infos[d] { return connu }
        var r: InfosJour?
        if let j = journees[d], j.estVraiJS {
            let kcal = Calculs.totaux(j).kcal
            r = InfosJour(kcal: kcal, poids: Calculs.poidsNote(j["weight"]), formule: kcal > 0 ? MathJS.arrondi(depenseFormule(j, jour: d, gardee: true).depense) : nil)
        }
        memoire.infos[d] = .some(r)
        return r
    }

    /// La correction de la semaine de `jour` d'après la balance (`correctionMaintenance`), ou `nil`.
    public func correctionMaintenance(_ jour: String) -> Ajustement? {
        guard profil["ajustementBalance"] != .bool(false) && accesPro else { return nil }
        let lundi = Calculs.lundiDe(jour)
        if let connu = memoire.ajustements[lundi] { return connu }
        if Regles.natives { return correctionDuFiltre(lundi) }
        // Le premier jour noté ou pesé : la chaîne des semaines part de là, à 0.
        let premier = jours.first { d in
            guard let j = journees[d], j.estVraiJS else { return false }
            return MathJS.nombre(j["weight"]) > 0 || (j["meals"]?.objet ?? [:]).values.contains { ($0.liste?.count ?? 0) > 0 }
        }
        guard let p = premier, MathJS.avant(p, lundi) else {
            memoire.ajustements[lundi] = .some(nil)
            return nil
        }
        var debut = Jours.decaler(Calculs.lundiDe(p), 7)
        let limite = Jours.decaler(lundi, -7 * Calculs.ajustSemainesMax)
        if MathJS.avant(debut, limite) { debut = limite }
        // On reprend à la dernière semaine déjà calculée, s'il y en a une.
        var prec = 0.0, ref: Double?, w = debut
        var k = Jours.decaler(lundi, -7), garde = 0
        while !MathJS.avant(k, debut) && garde < 600 {
            garde += 1
            if let m = memoire.ajustements[k] {
                prec = m?.kcal ?? 0
                ref = m?.ref
                w = Jours.decaler(k, 7)
                break
            }
            k = Jours.decaler(k, -7)
        }
        let fenetre = Calculs.ajustFenetre
        while !MathJS.avant(lundi, w) {
            var notes: [InfosJour] = [], pesees: [(Double, Double)] = [], gras: [(Double, Double?, Double)] = []
            for i in stride(from: fenetre, through: 1, by: -1) {
                let d = Jours.decaler(w, -i)
                guard let x = infosJour(d) else { continue }
                if let f = x.formule, f != 0, x.kcal >= f * 0.5 { notes.append(x) }
                if let pds = x.poids { pesees.append((Double(fenetre - i), pds)) }
                if let m = mesures[d], m.estVraiJS, MathJS.nombre(m["grassePct"]) > 0 {
                    let pm = MathJS.nombre(m["poids"])
                    gras.append((Double(fenetre - i), pm > 0 ? pm : x.poids, MathJS.nombre(m["grassePct"])))
                }
            }
            let etendue = pesees.isEmpty ? 0 : pesees[pesees.count - 1].0 - pesees[0].0
            var kcal: Double
            var a = Ajustement(jours: notes.count, pesees: pesees.count, kcal: 0, lundi: w, facteur: 1)
            if notes.count >= Calculs.ajustJoursMin && pesees.count >= Calculs.ajustPeseesMin && etendue >= Calculs.ajustEtendueMin {
                // Pente du poids par les moindres carrés : une pesée isolée ne la fausse pas.
                let n = Double(pesees.count)
                let mx = pesees.reduce(0) { $0 + $1.0 } / n, my = pesees.reduce(0) { $0 + $1.1 } / n
                let pente = pesees.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / pesees.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
                let conso = notes.reduce(0) { $0 + $1.kcal } / Double(notes.count)
                let formule = notes.reduce(0) { $0 + ($1.formule ?? 0) } / Double(notes.count)
                let compo = Calculs.partGrasMaigre(pentePoids: pente, points: gras, fenetre: Double(fenetre))
                let reelle = conso - (compo ?? pente * Calculs.kcalParKg)
                let confiance = MathJS.min(1, Double(notes.count) / Double(fenetre))
                let cible = MathJS.max(-Calculs.ajustPlafond * formule, MathJS.min(Calculs.ajustPlafond * formule, (reelle - formule) * confiance))
                kcal = MathJS.max(prec - Calculs.ajustPasSemaine, MathJS.min(prec + Calculs.ajustPasSemaine, cible))
                a.reelle = MathJS.arrondi(reelle)
                a.conso = MathJS.arrondi(conso)
                a.formule = MathJS.arrondi(formule)
                a.pente = pente
                a.confiance = confiance
                a.gras = compo != nil
                ref = formule
            } else {
                // Pas assez de données : on revient vers 0, au même pas.
                kcal = prec > 0 ? MathJS.max(0, prec - Calculs.ajustPasSemaine) : MathJS.min(0, prec + Calculs.ajustPasSemaine)
            }
            kcal = MathJS.arrondi(kcal / 10) * 10
            var res: Ajustement?
            if (kcal != 0 && !kcal.isNaN) || a.reelle != nil {
                a.kcal = kcal
                a.ref = ref
                // facteur : la même correction en proportion, pour le métabolisme de base (plancher).
                a.facteur = (ref ?? 0) != 0 && !(ref ?? 0).isNaN ? (ref! + kcal) / ref! : 1
                res = a
            }
            memoire.ajustements[w] = .some(res)
            prec = kcal
            w = Jours.decaler(w, 7)
        }
        return memoire.ajustements[lundi] ?? nil
    }

    // MARK: L'objectif du jour

    /// Le poids de référence des protéines quand la masse grasse n'est pas mesurée (`poidsReferenceProteines`) : au
    /// delà d'un IMC de 30, la masse maigre estimée par la formule de Deurenberg.
    func poidsReferenceProteines(_ poids: Double) -> Double {
        let taille = MathJS.nombre(profil["height"], ou: 175) / 100, age = MathJS.nombre(profil["age"], ou: 25)
        let imc = poids / (taille * taille)
        if !(imc > 30) { return poids }
        let grasse = MathJS.min(60, MathJS.max(10, 1.2 * imc + 0.23 * age - 10.8 * (profil["gender"] == .texte("f") ? 0 : 1) - 5.4))
        return poids * (1 - grasse / 100)
    }

    struct Depense {
        var poids: Double
        var metabolisme: Double
        var masseMaigre: Double?
        var pas: Double
        var seances: Double
        var prevue: SeancePrevue?
        /// La dépense de la formule, sans arrondi ni ajustement.
        var depense: Double
    }

    /// La dépense du jour d'après la formule : métabolisme × 1,2 + pas en plus + séances + séance prévue.
    /// `gardee` : la journée est celle qui est gardée à cette date (pas une journée fabriquée le temps d'un calcul).
    func depenseFormule(_ journee: JSONValeur?, jour: String?, gardee: Bool) -> Depense {
        let reference = jourOuAujourdHui(jour)
        let poids = Regles.natives ? Calculs.poidsNote(journee?["weight"]) ?? dernierPoidsConnu(reference) : MathJS.nombre(journee?["weight"], ou: dernierPoidsConnu(reference))
        let bmr = metabolismeDeBase(poids: poids, jour: jour)
        var maigre: Double?
        if let g = derniereGrassePctConnue(reference) { maigre = poids * (1 - g / 100) }
        // Le facteur 1,2 inclut déjà environ 4 000 pas : on ne compte que le surplus, pondéré par la masse.
        let pasNotes = MathJS.nombre(journee?["steps"])
        let pasAVenir = Regles.natives && jour == aujourdHui && suitSesPas(aujourdHui)
        let pasDuJour = pasNotes > 0 ? pasNotes : pasAVenir ? 0 : MathJS.nombre(profil["pasHabituels"], ou: 0)
        let pasEnPlus = MathJS.max(0, (Regles.natives ? MathJS.min(pasDuJour, Regles.pasMax) : pasDuJour) - 4000)
        let pas = pasEnPlus * 0.03 * (poids / 70)
        var seances = 0.0
        for w in journee?["workouts"]?.liste ?? [] {
            seances += Calculs.kcalSeance(type: w["type"], minutes: w["time"], poids: poids, seriesFaites: w["seriesFaites"], intensite: w["intensite"],
                                          distance: w["distance"], metabolisme: bmr)
        }
        // Séance prévue aujourd'hui, pas encore faite : sa dépense estimée compte dès le matin.
        let prevue = gardee && jour == aujourdHui ? seancePrevueDuJour(aujourdHui) : nil
        let depense = bmr * 1.2 + pas + seances + (prevue?.kcal ?? 0)
        return Depense(poids: poids, metabolisme: bmr, masseMaigre: maigre, pas: pas, seances: seances, prevue: prevue, depense: depense)
    }

    /// L'objectif de la journée gardée à cette date (`computeTargets(getDay(jour), jour)`).
    public func cibles(jour: String) -> Cibles {
        cibles(journee: .objet(Coffre.journeeOuverte(journees[jour])), jour: jour, gardee: true)
    }

    /// L'objectif d'une journée (`computeTargets`). `jour` absent : un calcul hors calendrier (bilan de départ), sans
    /// ajustement ni reprise. `brut` : la formule seule. `sansSemaine` : sans la reprise de la semaine.
    public func cibles(journee: JSONValeur?, jour: String?, gardee: Bool = false, brut: Bool = false, sansSemaine: Bool = false) -> Cibles {
        let date = (jour?.isEmpty == false) ? jour : nil
        let reference = jourOuAujourdHui(date)
        let d = depenseFormule(journee, jour: date, gardee: gardee && date != nil)
        let poids = d.poids, bmr = d.metabolisme
        let prevueKcal = d.prevue?.kcal ?? 0
        var tdee = d.depense
        let tdeeFormule = tdee
        // Ajustement d'après la balance : le même toute la semaine.
        let ajustement = brut || date == nil ? nil : correctionMaintenance(date!)
        let correction = ajustement?.kcal ?? 0
        tdee += correction

        // L'objectif s'hérite du dernier changement explicite : changer d'objectif aujourd'hui ne touche jamais les
        // journées passées.
        let objectif: JSONValeur = MathJS.vrai(journee?["goal"]) ? journee!["goal"]! : dernierObjectifConnu(reference)
        let poidsConnu = Calculs.poidsNote(journee?["weight"]) ?? dernierPoids(reference), deficit = deficitSeche(poidsConnu)
        let adj = objectif == .texte("seche") ? -deficit : objectif == .texte("masse") ? 0.15 : 0
        var cible = MathJS.arrondi(tdee * (1 + adj))
        // Le déficit ne passe jamais sous le métabolisme de base (ajusté s'il baisse), ni sous 1 200 / 1 500 kcal.
        let plancherBmr = MathJS.arrondi(bmr * (ajustement.map { MathJS.min(1, $0.facteur) } ?? 1))
        let plancherMinimum: Double = profil["gender"] == .texte("f") ? 1200 : 1500
        let plancher = MathJS.max(plancherBmr, plancherMinimum)
        let sousPlancher = cible < plancher
        if sousPlancher { cible = plancher }
        // Ce que la séance prévue ajoute vraiment à l'objectif.
        let prevueObjectif = prevueKcal != 0 && !prevueKcal.isNaN ? cible - MathJS.max(plancher, MathJS.arrondi((tdee - prevueKcal) * (1 + adj))) : 0

        // Protéines sur la masse maigre quand elle est connue ; en sèche et en recomposition, 2,2 g par kilo.
        var refProteines = poidsReferenceProteines(poids)
        if let m = d.masseMaigre, m != 0, !m.isNaN { refProteines = m }
        let seche = objectif == .texte("seche") || objectif == .texte("recomposition")
        let proteines = Regles.natives ? proteinesNatives(poids: poids, masseMaigre: d.masseMaigre, seche: seche) : MathJS.arrondi(refProteines * (seche ? 2.2 : 1.8))
        // Semaine équilibrée : ce qui a été mangé en trop depuis lundi est repris sur les jours qui restent.
        let cibleBase = cible
        // En prise de masse, un excès n'est pas à rattraper (règles de l'app) ; ni chez qui un déficit ne va pas.
        let sansReprise = Regles.natives && (objectif == .texte("masse") || deficit == 0)
        let reprise = sansSemaine || sansReprise || date == nil || MathJS.avant(date!, aujourdHui) ? 0 : repriseSemaineKcal(date!, cible: cible, plancher: plancher)
        cible -= reprise
        // Les lipides ne descendent pas sous 0,8 g par kilo de poids total ; dans l'app, ils ne prennent jamais plus de 30 % des calories.
        var lipides = MathJS.max(MathJS.arrondi(poids * 0.8), MathJS.arrondi((cible * 0.25) / 9))
        if Regles.natives { lipides = MathJS.min(lipides, MathJS.arrondi(cible * Regles.lipidesMax / 9)) }
        let glucides = MathJS.max(0, MathJS.arrondi((cible - proteines * 4 - lipides * 9) / 4))
        return Cibles(cible: cible, proteines: proteines, glucides: glucides, lipides: lipides, cibleBase: cibleBase, reprise: reprise,
                      depenseSeances: MathJS.arrondi(d.seances), seancePrevue: d.prevue, prevueKcal: MathJS.arrondi(prevueKcal), prevueObjectif: prevueObjectif,
                      metabolisme: MathJS.arrondi(bmr), plancher: plancher, depense: MathJS.arrondi(tdee), depenseFormule: MathJS.arrondi(tdeeFormule),
                      correction: correction, ajustement: ajustement, depensePas: MathJS.arrondi(d.pas), poids: poids,
                      poidsEstime: Calculs.poidsNote(journee?["weight"]) == nil, objectif: objectif, sousPlancher: sousPlancher,
                      plancherRaison: plancher > plancherBmr ? "minimum" : "metabolisme",
                      deficit: objectif == .texte("seche") ? deficit : 0, noteDeficit: objectif == .texte("seche") ? noteDeficit(poidsConnu) : nil,
                      estime: !(MathJS.nombre(profil["age"]) > 0 && MathJS.nombre(profil["height"]) > 0))
    }

    /// Ce que la semaine reprend aujourd'hui (`repriseSemaineKcal`) : l'excès net depuis lundi, réparti sur les jours
    /// qui restent. Jamais plus de 15 % de l'objectif, ni sous le plancher ; un manque ne se rattrape pas.
    func repriseSemaineKcal(_ jour: String, cible: Double, plancher: Double) -> Double {
        var surplus = 0.0
        var d = Calculs.lundiDe(jour), garde = 0
        while MathJS.avant(d, jour) && garde < 7 {
            garde += 1
            defer { d = Jours.decaler(d, 1) }
            guard let brute = journees[d], brute.estVraiJS else { continue }
            let j = JSONValeur.objet(Coffre.journeeOuverte(brute))
            let mange = Calculs.totaux(j).kcal, base = cibles(journee: j, jour: d, gardee: true, sansSemaine: true).cible
            if !(base > 0) || mange < base * 0.6 { continue }
            surplus += mange - base
        }
        if surplus <= 0 { return 0 }
        guard let w = Calculs.jourSemaine(jour) else { return 0 }
        let restants = Double(7 - ((w + 6) % 7))
        let marge = MathJS.max(0, cible - (plancher.isNaN ? 0 : plancher))
        let reprise = MathJS.arrondi(MathJS.min(MathJS.min(surplus / restants, cible * 0.15), marge) / 10) * 10
        // Arrondie à la dizaine, elle passait jusqu'à 5 kcal sous le plancher.
        return Regles.natives ? MathJS.min(reprise, marge) : reprise
    }
}
