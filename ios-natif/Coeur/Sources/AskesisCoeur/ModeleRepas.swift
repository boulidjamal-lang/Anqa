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
        /// Protéines, glucides et lipides, en grammes (`it.p`, `it.c`, `it.f`).
        public var proteines: Double = 0
        public var glucides: Double = 0
        public var lipides: Double = 0
        /// Les ingrédients d'un aliment venu d'une recette : son poids découle d'eux, c'est eux qu'on ajuste.
        public var ingredients: [Ingredient] = []

        /// La macro qui apporte le plus de calories : elle teinte l'icône de l'aliment (`--teinte` de `renderMeals`).
        public var dominante: Macro {
            let p = proteines * 4, c = glucides * 4, f = lipides * 9
            return p >= Swift.max(c, f) ? .proteines : c >= f ? .glucides : .lipides
        }

        public struct Ingredient: Identifiable, Equatable, Sendable {
            public let id: Int
            public let nom: String
            /// Son poids en grammes, tel qu'on le tape : « 75 », « 12,5 ».
            public let grammes: String
        }
    }

    public struct Section: Identifiable, Equatable, Sendable {
        /// « breakfast », « lunch », « snack », « dinner ».
        public let id: String
        public let titre: String
        public let kcal: Double
        /// La vignette de la photo analysée par l'IA pour ce repas, si elle est gardée.
        public let photo: Data?
        public let aliments: [Aliment]

        /// Les macros du repas, en grammes (`repas-macros`).
        public var proteines: Double { aliments.reduce(0) { $0 + $1.proteines } }
        public var glucides: Double { aliments.reduce(0) { $0 + $1.glucides } }
        public var lipides: Double { aliments.reduce(0) { $0 + $1.lipides } }
        /// La part des calories venant de chaque macro, dans l'ordre protéines, glucides, lipides (`repas-equilibre`) ; zéro partout
        /// sans macros.
        public var equilibre: (proteines: Double, glucides: Double, lipides: Double) {
            let p = proteines * 4, c = glucides * 4, f = lipides * 9, somme = p + c + f
            guard somme > 0 else { return (0, 0, 0) }
            return (p / somme, c / somme, f / somme)
        }
        /// « 32 g prot. », « 45 g gluc. », « 12 g lip. » : les macros du repas sous sa barre (`repas-macros`).
        public var legende: [String] {
            [(proteines, "prot."), (glucides, "gluc."), (lipides, "lip.")].map { "\(Int(MathJS.arrondi($0.0))) g \($0.1)" }
        }
        /// « 1 aliment », « 3 aliments ».
        public var nombre: String { "\(aliments.count) aliment\(aliments.count > 1 ? "s" : "")" }
        /// « Ajouter ton petit-déjeuner », « Ajouter une collation »… (`meal-card--vide`).
        public var invitation: String {
            "Ajouter " + (["breakfast": "ton petit-déjeuner", "lunch": "ton déjeuner", "snack": "une collation", "dinner": "ton dîner"][id] ?? titre)
        }
    }

    /// Les trois macros, pour teinter un aliment.
    public enum Macro: Sendable { case proteines, glucides, lipides }

    /// Ce que pèse un repas dans la journée, pour dire combien il conseille d'en manger quand il est vide (`friseJourneeHTML`).
    public nonisolated static let partsRepas: [String: Double] = ["breakfast": 0.25, "lunch": 0.35, "snack": 0.1, "dinner": 0.3]

    /// « 480 » : la part de l'objectif `cible` qui revient au repas, à 10 kcal près (`friseJourneeHTML`).
    public nonisolated static func conseil(cible: Double, repas: String) -> String {
        JSONValeur.nombreFr(MathJS.arrondi(cible * (partsRepas[repas] ?? 0) / 10) * 10, decimales: 0)
    }

    /// Ce que chaque repas encore vide peut recevoir (`ModeleRepas.conseils`), relu à chaque changement de la journée.
    public private(set) var conseilsDuJour: [String: Double] = [:]

    /// Sous le rond d'un repas vide : « ≈ 870 » ; « léger » quand il ne reste presque rien ; rien pour un repas dont l'heure est
    /// passée, ou un jour passé.
    public func conseilCourt(_ repas: String) -> String {
        guard Regles.natives else { return cibles.cible > 0 ? "≈\u{a0}" + ModeleRepas.conseil(cible: cibles.cible, repas: repas) : "" }
        guard let kcal = conseilsDuJour[repas] else { return "" }
        return kcal < 100 ? "léger" : "≈\u{a0}" + ModeleRepas.nombre(kcal)
    }

    /// « ≈ 480 kcal » sous un repas vide ; `nil` sans objectif.
    public func conseil(_ repas: String) -> String? {
        guard cibles.cible > 0, ModeleRepas.partsRepas[repas] != nil else { return nil }
        if Regles.natives { return conseilsDuJour[repas].map { $0 < 100 ? "Quelque chose de léger" : "≈\u{a0}\(ModeleRepas.nombre($0))\u{a0}kcal" } }
        return "≈\u{a0}" + ModeleRepas.conseil(cible: cibles.cible, repas: repas) + "\u{a0}kcal"
    }

    /// L'eau bue dans la journée affichée, face au besoin du jour.
    public struct Eau: Equatable, Sendable {
        public let bu: Double
        public let besoin: Double
        /// « 1,25 / 2,6 L ».
        public let texte: String
        /// « 1,25 » et « 2,6 » : l'eau bue et le besoin, en litres.
        public let litresBus: String
        public let litresBesoin: String
        /// La part du besoin déjà bue, de 0 à 1.
        public let part: Double
        public let atteint: Bool

        init(bu: Double, besoin: Double) {
            self.bu = bu
            self.besoin = besoin
            litresBus = Repas.texteLitres(bu)
            litresBesoin = Repas.texteLitres(besoin)
            texte = Repas.texteLitres(bu) + " / " + Repas.texteLitres(besoin) + "\u{a0}L"
            part = besoin > 0 ? min(1, max(0, bu / besoin)) : 0
            atteint = bu >= besoin
        }
    }

    /// Les pas de la journée affichée : leur nombre, où ils mènent, et la zone (« Actif »).
    public struct Pas: Equatable, Sendable {
        public let nombre: Double
        public let phrase: String
        public let zone: String

        init(_ valeur: Double) {
            nombre = MathJS.max(0, MathJS.arrondi(valeur.isNaN ? 0 : valeur))
            (phrase, zone) = Repas.jaugePas(valeur)
        }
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
    public private(set) var eau = Eau(bu: 0, besoin: 0)
    /// « Ta journée » : d'où vient l'objectif du jour, ligne par ligne.
    public private(set) var detail = DetailDepense(lignes: [], eau: .init(libelle: "", valeur: ""), note: nil, notePoids: "")
    public private(set) var pas = Pas(0)
    /// Des séances supprimées dont les calories comptent encore dans la dépense du jour (supprimées par une version d'avant).
    public private(set) var sportsOrphelins: [Depot.SportOrphelin] = []
    /// La pesée d'aujourd'hui, si elle est notée.
    public private(set) var pesee: Double?
    /// Les cartes « Pas du jour » et « Poids » de l'écran (`cartePasHTML`, `carteStatsPoidsHTML`).
    public private(set) var tuilePas = Calculs.TuileRepas(titre: "Pas du jour", valeur: "—", unite: "", ligne: "", serie: [], repere: 7500, vide: true)
    public private(set) var tuilePoids = Calculs.TuileRepas(titre: "Poids · 30\u{a0}j", valeur: "—", unite: "", ligne: "", serie: [], repere: nil, vide: true)
    /// « dont 267 kcal · séance ce soir » sous « Il te reste » : la séance prévue aujourd'hui, déjà comptée dans l'objectif.
    public private(set) var seancePrevueHeros: (kcal: String, moment: String)?
    /// « −120 kcal · pour équilibrer ta semaine ».
    public private(set) var semaineHeros: String?
    /// Fibres, sucres, sel et gras saturés du jour, quand des aliments les portent (`afficherDetailNutri`).
    public private(set) var detailNutri: DetailNutri?
    /// Monte à chaque relecture : les anneaux de la semaine se redessinent.
    public private(set) var donnees = 0
    @ObservationIgnored private var calculsCourants: Calculs?
    @ObservationIgnored private var partsMemo: [String: Double] = [:]
    @ObservationIgnored private var depassesMemo: [String: Bool] = [:]

    /// Une ligne du détail nutritionnel.
    public struct LigneNutri: Equatable, Sendable, Identifiable {
        public var id: String { libelle }
        public let libelle: String
        /// « 12,3 g ».
        public let valeur: String
        /// « au plus 38 g par jour ».
        public let repere: String
        /// « depasse » (au-delà du repère à ne pas dépasser), « manque » (en dessous de celui à atteindre), ou vide.
        public let etat: String
    }

    public struct DetailNutri: Equatable, Sendable {
        public let lignes: [LigneNutri]
        /// « tous les aliments renseignés », « sur 2 aliments sur 5 ».
        public let source: String
    }

    /// La part de l'objectif mangée un jour (l'anneau de la semaine).
    public func partDuJour(_ jour: String) -> Double {
        if let p = partsMemo[jour] { return p }
        let p = calculsCourants?.partDuJour(jour) ?? 0
        partsMemo[jour] = p
        return p
    }

    /// Le jour a dépassé son objectif de calories (`Calculs.depasseLeJour`).
    public func depasseLeJour(_ jour: String) -> Bool {
        if let d = depassesMemo[jour] { return d }
        let d = calculsCourants?.depasseLeJour(jour) ?? false
        depassesMemo[jour] = d
        return d
    }

    /// Aujourd'hui, à l'heure de l'appareil.
    public var aujourdHui: String { application.aujourdHui() }

    /// Un jour de la roulette de la semaine.
    public struct JourRoulette: Equatable, Sendable, Identifiable {
        public var id: String { jour }
        public let jour: String
        /// « L », « M », « J »…
        public let lettre: String
        public let numero: Int
        /// Après aujourd'hui : grisé, on n'y va pas.
        public let futur: Bool
    }

    /// Les jours de la roulette : de 180 jours avant aujourd'hui (ou 14 avant le jour affiché, s'il est plus ancien) jusqu'à dimanche,
    /// au moins trois jours après aujourd'hui (`renderSemaine`).
    public func joursDeLaRoulette() -> [JourRoulette] {
        let lettres = ["D", "L", "M", "M", "J", "V", "S"]
        let auj = aujourdHui
        var debut = Jours.decaler(auj, -180)
        if MathJS.avant(jour, debut) { debut = Jours.decaler(jour, -14) }
        let w = Calculs.jourSemaine(auj) ?? 0
        let dimanche = Jours.decaler(auj, (7 - w) % 7)
        let fin = MathJS.avant(Jours.decaler(auj, 3), dimanche) ? dimanche : Jours.decaler(auj, 3)
        var liste: [JourRoulette] = []
        var d = debut
        while !MathJS.avant(fin, d) && liste.count < 4000 {
            let n = Jours.numero(d).map { Jours.civil($0).2 } ?? 0
            liste.append(JourRoulette(jour: d, lettre: lettres[Calculs.jourSemaine(d) ?? 0], numero: n, futur: MathJS.avant(auj, d)))
            d = Jours.decaler(d, 1)
        }
        return liste
    }

    /// Le jour affiché, en court, dans l'en-tête quand ce n'est pas aujourd'hui : « Hier », « Mer. 23 déc. » (avec l'année quand ce n'est
    /// pas celle en cours).
    public var jourEnCourt: String { Self.enCourt(jour, aujourdHui: application.aujourdHui()) }

    nonisolated static func enCourt(_ jour: String, aujourdHui: String) -> String {
        if Jours.ecart(de: aujourdHui, a: jour) == -1 { return "Hier" }
        return ModeleAjout.jourCourt(jour) + (jour.prefix(4) == aujourdHui.prefix(4) ? "" : " " + jour.prefix(4))
    }

    /// Ce qu'il faut dire après un geste (« Plus de 6 L d'eau aujourd'hui… »).
    public private(set) var message: String?

    @ObservationIgnored private let application: Application
    /// Le jour qu'on était à la dernière lecture : après minuit, l'écran qui montrait « aujourd'hui » passe au nouveau jour.
    @ObservationIgnored private var aujourdHuiVu: String
    /// Une feuille est ouverte sur le jour affiché : il ne change pas sous elle, même après minuit (`couche-ouverte`).
    @ObservationIgnored public var feuilleOuverte = false {
        didSet { if oldValue && !feuilleOuverte && application.aujourdHui() != aujourdHuiVu { rafraichir() } }
    }

    public init(application: Application) {
        self.application = application
        let aujourdHui = application.aujourdHui()
        jour = aujourdHui
        aujourdHuiVu = aujourdHui
        cibles = Calculs(journees: [:], profil: Coffre.profilDeDepart, aujourdHui: aujourdHui).cibles(jour: aujourdHui)
        rafraichir()
    }

    /// « Dépense estimée : 2 228 kcal » : le lien vers le détail de la journée.
    public var depense: String { "Dépense estimée : " + JSONValeur.nombreFr(cibles.depense, decimales: 0) + " kcal" }

    /// Ce qu'il reste à manger aujourd'hui (négatif : l'objectif est dépassé).
    public var reste: Double { cibles.cible - totaux.kcal }
    /// Où en est la journée : il en reste, l'objectif est atteint (5 % de plus, c'est encore lui), ou il est dépassé.
    public var etat: Cibles.Etat { cibles.etat(mange: totaux.kcal) }
    public var estAujourdHui: Bool { jour == application.aujourdHui() }
    /// La part de l'objectif déjà mangée, de 0 à 1.
    public var avancement: Double { cibles.cible > 0 ? min(1, max(0, totaux.kcal / cibles.cible)) : 0 }

    /// La carte « Premiers pas » du haut de Repas, ou `nil` quand elle est masquée.
    public private(set) var premiersPas: PremiersPas?

    /// Masque la carte « Premiers pas » (`masquerPremiersPas`).
    public func masquerPremiersPas() {
        application.depot?.enregistrerPremiersPas(masque: true)
        rafraichir()
    }

    @ObservationIgnored private var biblioCoach: (perso: [JSONValeur], communaute: [JSONValeur], corrections: [JSONValeur], biblio: Bibliotheque)?

    /// Ce que dit le coach du jour (`analyseCoach`) pour le jour affiché, du plus important au moins important.
    public func constatsCoach() -> [ConstatCoach] {
        let coffre = application.depot?.coffre ?? Coffre()
        if biblioCoach == nil || biblioCoach!.perso != coffre.exercicesPerso || biblioCoach!.communaute != coffre.communaute || biblioCoach!.corrections != coffre.corrections {
            biblioCoach = (coffre.exercicesPerso, coffre.communaute, coffre.corrections,
                           Bibliotheque(perso: coffre.exercicesPerso, communaute: coffre.communaute, corrections: coffre.corrections))
        }
        let calculs = Calculs(coffre: coffre, aujourdHui: application.aujourdHui())
        let contexte = ContexteCoach(jour: jour, carnet: Carnet(coffre: coffre, biblio: biblioCoach!.biblio),
                                     aliments: Habitudes(coffre: coffre, nomsParCode: application.nomsParCode).aliments,
                                     recettesPerso: application.recettesPerso, maintenant: Date(timeIntervalSince1970: application.horloge()),
                                     pseudo: application.pseudo, seanceActive: coffre.seanceEnCours)
        return calculs.constatsCoach(contexte)
    }

    /// Relit les données (à appeler quand `application.version` bouge, ou que le jour change). Après minuit, l'écran qui
    /// montrait « aujourd'hui » passe au nouveau jour (`suivreHeureCoach`) : sinon le petit-déjeuner irait à la veille.
    public func rafraichir() {
        let aujourdHui = application.aujourdHui()
        if aujourdHui != aujourdHuiVu && !feuilleOuverte {
            if jour == aujourdHuiVu {
                jour = aujourdHui
                annulation = nil
            }
            aujourdHuiVu = aujourdHui
        }
        let coffre = application.depot?.coffre ?? Coffre()
        let journee = JSONValeur.objet(Coffre.journeeOuverte(coffre.journees[jour]))
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        cibles = calculs.cibles(jour: jour)
        totaux = Calculs.totaux(journee)
        sections = Repas.ordre.map { repas in
            let liste = journee["meals"]?[repas]?.liste ?? []
            return Section(id: repas, titre: Repas.libelles[repas] ?? repas, kcal: Calculs.kcalRepas(journee, repas), photo: application.photoRepas(jour: jour, repas: repas), aliments: ModeleRepas.aliments(liste, repas: repas))
        }
        (titre, sousTitre) = ModeleRepas.titres(jour, aujourdHui: aujourdHui)
        eau = Eau(bu: MathJS.max(0, MathJS.nombre(journee["eauMl"], ou: 0)), besoin: calculs.quotaEau(jour))
        detail = calculs.detailDepense(cibles, jour: jour)
        pas = Pas(MathJS.nombre(journee["steps"], ou: 0))
        sportsOrphelins = application.depot?.sportsOrphelins(jour: jour) ?? []
        let poids = MathJS.nombre(coffre.journees[aujourdHui]?["weight"])
        pesee = poids.isFinite && poids > 0 ? poids : nil
        calculsCourants = calculs
        // Un autre jour que ceux qui viennent n'a plus rien à conseiller ; aujourd'hui, l'heure compte.
        let ecart = Jours.ecart(de: aujourdHui, a: jour) ?? 0
        conseilsDuJour = ecart < 0 ? [:] : ModeleRepas.conseils(cible: cibles.cible, mange: totaux.kcal, vides: sections.filter { $0.aliments.isEmpty }.map(\.id),
                                                                heure: ecart == 0 ? calculs.heureDe(application.horloge() * 1000) : nil)
        premiersPas = calculs.premiersPas().map { Regles.natives && application.sourceSante != nil ? $0.avecSante(reliee: application.santeConnectee) : $0 }
        partsMemo = [:]
        depassesMemo = [:]
        donnees += 1
        tuilePas = calculs.tuilePas(jour: jour)
        tuilePoids = calculs.tuilePoids()
        // La séance prévue aujourd'hui (déjà dans l'objectif) et ce que la semaine reprend.
        if let s = cibles.seancePrevue, cibles.prevueObjectif > 0 {
            seancePrevueHeros = (JSONValeur.nombreFr(MathJS.arrondi(cibles.prevueObjectif), decimales: 0).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") + "\u{a0}kcal", calculs.momentSeance(s))
        } else { seancePrevueHeros = nil }
        semaineHeros = cibles.reprise > 0 ? "−" + JSONValeur.nombreFr(cibles.reprise, decimales: 0).replacingOccurrences(of: "\u{a0}", with: "\u{202f}") + "\u{a0}kcal · pour équilibrer ta semaine" : nil
        if totaux.renseignes > 0 {
            let rep = Calculs.reperesDetails(kcalObjectif: cibles.cible)
            func ligne(_ libelle: String, _ v: Double, _ r: Double, _ dec: Int, max: Bool) -> LigneNutri {
                let hors = max ? v > r : v < r
                return LigneNutri(libelle: libelle, valeur: JSONValeur.nombreFr(v, decimales: dec) + "\u{a0}g", repere: (max ? "au plus " : "au moins ") + JSONValeur.nombreFr(r, decimales: 0) + "\u{a0}g par jour",
                                  etat: hors ? (max ? "depasse" : "manque") : "")
            }
            detailNutri = DetailNutri(lignes: [ligne("Fibres", totaux.fibres, rep.fibres, 1, max: false), ligne("Sucres", totaux.sucres, rep.sucres, 1, max: true),
                                               ligne("Sel", totaux.sel, rep.sel, 2, max: true), ligne("Gras saturés", totaux.grasSatures, rep.grasSatures, 1, max: true)],
                                      source: totaux.renseignes < totaux.aliments ? "sur \(Carnet.accord(Double(totaux.renseignes), "aliment")) sur \(totaux.aliments)" : "tous les aliments renseignés")
        } else { detailNutri = nil }
    }

    /// Les aliments d'un repas. Leur repère ne dépend pas de leur rang : quand l'un part, les suivants restent les mêmes à
    /// l'écran (deux aliments identiques se distinguent par leur ordre).
    nonisolated static func aliments(_ liste: [JSONValeur], repas: String) -> [Aliment] {
        var vus: [String: Int] = [:]
        return liste.enumerated().map { rang, a in
            let cle = a.canonique
            vus[cle, default: 0] += 1
            return aliment(a, repas: repas, rang: rang, cle: cle, fois: vus[cle] ?? 1)
        }
    }

    /// Un aliment noté, tel que l'écran le montre (`renderMeals`).
    nonisolated static func aliment(_ a: JSONValeur, repas: String, rang: Int, cle: String, fois: Int) -> Aliment {
        Aliment(id: "\(repas)-\(cle.hashValue)-\(fois)", repas: repas, rang: rang, nom: a["name"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "Aliment",
                quantite: ModeleRepas.quantite(a), kcal: MathJS.arrondi(MathJS.nombre(a["kcal"], ou: 0)),
                proteines: grammes(a["p"]), glucides: grammes(a["c"]), lipides: grammes(a["f"]),
                ingredients: ModeleRepas.ingredients(a))
    }

    /// Des grammes de macro tels que les lit l'appli web (`Number(it.p) || 0`) : un nombre fini, sinon zéro.
    nonisolated static func grammes(_ v: JSONValeur?) -> Double {
        let n = MathJS.nombre(v, ou: 0)
        return n.isFinite ? n : 0
    }

    /// Les ingrédients d'un aliment venu d'une recette (`renderMeals`).
    nonisolated static func ingredients(_ aliment: JSONValeur) -> [Aliment.Ingredient] {
        (aliment["ingredients"]?.liste ?? []).enumerated().map { j, ing in
            Aliment.Ingredient(id: j, nom: ing["nom"]?.chaineJS ?? "", grammes: ing["grammes"].map { nombre($0.nombreJS.isNaN ? 0 : $0.nombreJS, decimales: 1).replacingOccurrences(of: "\u{202f}", with: "").replacingOccurrences(of: "\u{a0}", with: "") } ?? "")
        }
    }

    /// La quantité d'un aliment telle qu'on la lit : « 150 g », « 82,5 g », « 250 ml ».
    nonisolated static func quantite(_ aliment: JSONValeur) -> String {
        let g = MathJS.nombre(aliment["grams"], ou: 0)
        if g <= 0 { return "" }
        return nombre(g, decimales: 1) + "\u{a0}" + (aliment["unite"] == .texte("ml") ? "ml" : "g")
    }

    /// Un nombre écrit à la française, comme l'appli web l'écrit (`nombreFr`) : virgule, espace entre les milliers, pas
    /// de décimales inutiles. Un nombre négatif porte un vrai signe moins.
    nonisolated public static func nombre(_ x: Double, decimales: Int = 0) -> String {
        guard x.isFinite else { return "–" }
        let s = JSONValeur.nombreFr(abs(x), decimales: decimales)
        return (x < 0 && s != "0" ? "−" : "") + s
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
        let partage = PartageAjout.saisie(saisie)
        if let valeur = Repas.inhabituel(aliment) {
            question = QuestionAliment(texte: Repas.question(aliment, valeur), jour: jour, repas: ou, aliment: aliment, partage: partage)
        } else {
            application.partagerAlimentNote(aliment, partage)
        }
        rafraichir()
        return nil
    }

    // MARK: Les analyses de l'IA

    /// Où en est une réponse de l'IA : au repos, en route, ou le texte à montrer (réponse, erreur, ou phrase « rien à analyser »).
    public enum EtatTexteIA: Equatable, Sendable {
        case repos
        case enCours
        case texte(String)
    }

    public private(set) var analyseJour = EtatTexteIA.repos
    /// « L'IA n'est pas activée sur ton compte. » : à dire dans une alerte.
    public private(set) var alerteIA: String?

    public func oublierAlerteIA() { alerteIA = nil }

    /// Le client de l'IA, prêt : sinon l'alerte (`iaIndisponible`).
    private func clientPret() async -> ClientIA? {
        guard let client = application.clientIA else { return nil }
        guard await client.pretPour(tache: "journee") else {
            alerteIA = "L'IA n'est pas activée sur ton compte."
            return nil
        }
        return client
    }

    /// L'IA analyse la journée affichée : nutrition, activité, séance comprise (`lancerAnalyseJour`).
    public func analyserJour() async {
        guard let depot = application.depot, let client = await clientPret() else { return }
        let consigne = AnalyseJournee.consigne(Calculs(coffre: depot.coffre, aujourdHui: application.aujourdHui()), carnet: Carnet(coffre: depot.coffre), jour: jour)
        analyseJour = .enCours
        do {
            analyseJour = .texte(try await client.generer(consigne, tache: "journee").trimmingCharacters(in: .whitespacesAndNewlines))
        } catch let erreur as ErreurIA {
            analyseJour = .texte(erreur.affiche)
        } catch {
            analyseJour = .texte("Erreur Gemini : \(error)")
        }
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
        guard let depot = application.depot, fiche.quantite != nil, fiche.erreurValeurs == nil else { return false }
        if fiche.modifiee || fiche.vers == fiche.repas, let avant = depot.changerQuantite(fiche, jour: jour),
           let liste = depot.coffre.journees[jour]?["meals"]?[fiche.repas]?.liste, liste.indices.contains(fiche.rang),
           case let apres = liste[fiche.rang],
           let texte = Repas.questionQuantite(avant: avant, apres: apres) {
            question = QuestionAliment(texte: texte, jour: jour, repas: fiche.vers, aliment: apres, avant: avant)
        }
        depot.deplacerAliment(jour: jour, repas: fiche.repas, rang: fiche.rang, vers: fiche.vers)
        rafraichir()
        return true
    }

    /// Passe un aliment à un autre repas du jour.
    public func deplacer(repas: String, rang: Int, vers: String) {
        application.depot?.deplacerAliment(jour: jour, repas: repas, rang: rang, vers: vers)
        rafraichir()
    }

    /// Change le poids d'un ingrédient d'un aliment venu d'une recette (`modifierPoidsIngredientAliment`) : le poids de
    /// l'aliment et ses valeurs suivent. Un texte qui n'est pas un nombre compte pour 0.
    public func changerIngredient(repas: String, rang: Int, ingredient: Int, texte: String) {
        let grammes = MathJS.max(0, Repas.nombreSaisi(texte))
        application.depot?.changerIngredient(jour: jour, repas: repas, rang: rang, ingredient: ingredient, grammes: grammes)
        rafraichir()
    }

    /// Duplique un aliment, juste sous lui.
    public func dupliquer(repas: String, rang: Int) {
        application.depot?.dupliquerAliment(jour: jour, repas: repas, rang: rang)
        rafraichir()
    }

    /// Ajoute de l'eau bue au jour affiché (ou en retire, avec une quantité négative) ; passé 6 litres, un message le dit.
    public func ajouterEau(_ ml: Double) {
        if let dit = application.depot?.ajouterEau(ml, jour: jour) { message = dit }
        rafraichir()
    }

    /// Retire 250 ml d'eau : de quoi corriger un toucher de trop.
    public func retirerEau() {
        application.depot?.retirerEau(jour: jour)
        rafraichir()
    }

    /// Ajoute (ou retire) des pas au jour affiché : les boutons + et − de la carte des pas.
    public func ajouterPas(_ n: Double) {
        application.depot?.ajouterPas(n, jour: jour)
        rafraichir()
    }

    /// Une séance supprimée ne compte plus dans la dépense du jour.
    public func retirer(_ s: Depot.SportOrphelin) {
        application.depot?.retirerSportOrphelin(jour: jour, s)
        rafraichir()
    }

    public func oublierMessage() { message = nil }

    /// La saisie rapide prête à s'ouvrir : la pesée d'aujourd'hui, les pas du jour affiché, une quantité d'eau.
    public func saisie(_ mode: SaisieRapide.Mode) -> SaisieRapide? {
        application.depot?.saisieRapide(mode, jour: jour, aujourdHui: application.aujourdHui())
    }

    /// Enregistre une saisie rapide — sauf valeur impossible (refus) ou étonnante (question : `verifie` la confirme).
    public func valider(_ s: SaisieRapide, verifie: Bool = false) -> Depot.SuiteSaisie {
        guard let depot = application.depot else { return .invalide }
        let suite = depot.valider(s, jour: jour, aujourdHui: application.aujourdHui(), verifie: verifie)
        rafraichir()
        return suite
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
        if garder {
            if let p = q.partage { application.partagerAlimentNote(q.aliment, p) }
            return
        }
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
