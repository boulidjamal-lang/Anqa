import Foundation

/// La fenêtre « Mesures » d'un jour (`ouvrirMesuresModal`) : le poids, la composition du corps entier (masse grasse,
/// muscle, os, hydratation) et les mensurations au mètre ruban. Gardées dans le profil, jour par jour ; le poids est
/// aussi copié sur la journée, où tout le calcul des calories le lit.
public struct SaisieMesures: Equatable, Sendable, Identifiable {
    /// Un champ de la fenêtre : la clé gardée dans le profil, son nom, son unité.
    public struct Champ: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
        public let unite: String
    }

    public static let composition = [Champ(cle: "grassePct", nom: "Masse grasse", unite: "%"), Champ(cle: "muscleKg", nom: "Muscle", unite: "kg"), Champ(cle: "osKg", nom: "Os", unite: "kg"),
                                     Champ(cle: "eauPct", nom: "Hydratation", unite: "%")]
    public static let mensurations = ProgresCorps.mensurations.map { Champ(cle: $0.cle, nom: $0.nom, unite: "cm") }
    public static let noteComposition = "Rempli par l'import Withings si ta balance le mesure, sinon à la main. Laisse vide ce que tu n'as pas."
    public static let noteMensurations = "Au mètre ruban, le matin, toujours au même endroit (taille : au niveau du nombril). Suivies dans Progrès › Corps."

    public var id: String { jour }
    public let jour: String
    /// « Aujourd'hui », « lun. 7 déc. ».
    public let date: String
    /// « Mesures — Aujourd'hui ».
    public var titre: String { "Mesures — " + date }
    /// Ce qui est tapé : le poids, puis chaque champ par sa clé. Vide : rien de noté.
    public var poids: String
    public var champs: [String: String]

    /// Ce qu'un champ peut valoir : hors de là, c'est une faute de frappe (les limites de l'import Withings ; un tour de 5 à 250 cm).
    static func possible(_ cle: String) -> ClosedRange<Double> {
        switch cle {
        case "grassePct": return Regles.grassePossible
        case "muscleKg": return 5...200
        case "osKg": return 0.3...15
        case "eauPct": return 20...90
        default: return 5...250
        }
    }

    /// Le nombre tapé dans un champ (la virgule acceptée) ; rien pour un champ vide ou qui n'est pas un nombre.
    static func nombre(_ texte: String) -> Double? {
        let t = Repas.rogner(texte).replacingOccurrences(of: ",", with: ".")
        if t.isEmpty { return nil }
        let v = JSONValeur.nombreDepuisTexte(t)
        return v.isNaN ? nil : v
    }
}

extension Depot {
    /// Ouvre la fenêtre sur un jour (`ouvrirMesuresModal`) : le poids de la journée, les mesures déjà notées ce jour-là.
    public func ouvrirMesures(jour: String, aujourdHui: String) -> SaisieMesures {
        // La journée s'ouvre (elle est créée, vide, si elle manque), comme dans l'appli web.
        if coffre.journees[jour] != .objet(Coffre.journeeOuverte(coffre.journees[jour])) { ouvrirJournee(jour) }
        func ecrit(_ v: JSONValeur?) -> String {
            guard let v, !v.estNul else { return "" }
            return v.chaineJS.replacingOccurrences(of: ".", with: ",")
        }
        let mesures = coffre.profil["mesures"].flatMap { $0.estVraiJS ? $0 : nil }
        let existante = mesures?[jour].flatMap { $0.estVraiJS ? $0 : nil }
        var champs: [String: String] = [:]
        for c in SaisieMesures.composition + SaisieMesures.mensurations { champs[c.cle] = ecrit(existante?[c.cle]) }
        return SaisieMesures(jour: jour, date: DatesFr.proche(jour, aujourdHui: aujourdHui), poids: ecrit(coffre.journees[jour]?["weight"]), champs: champs)
    }

    /// Ce qui cloche dans les mesures tapées (règles de l'app) : l'objectif de calories se calcule sur le poids et la masse grasse, et
    /// « 185 » pour 18,5 % donnait un métabolisme négatif. Une valeur impossible est refusée ; une pesée ou une masse grasse loin de la
    /// dernière demande confirmation.
    public func alerte(_ s: SaisieMesures, aujourdHui: String, verifie: Bool = false) -> SaisieRapide.Alerte? {
        func fr(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 1) }
        // Un nombre ne se sépare pas de son unité en fin de ligne.
        func colle(_ texte: String) -> String { ["%", "kg", "cm", "?", ":", "»"].reduce(texte.replacingOccurrences(of: "« ", with: "«\u{a0}")) { $0.replacingOccurrences(of: " " + $1, with: "\u{a0}" + $1) } }
        func refus(_ texte: String) -> SaisieRapide.Alerte { .init(texte: colle(texte), refus: true) }
        var questions: [String] = []
        let poids = SaisieMesures.nombre(s.poids)
        if poids == nil && !Repas.rogner(s.poids).isEmpty { return refus("Poids total : « \(s.poids) » n'est pas un nombre.") }
        if let poids {
            if poids < 30 || poids > 300 { return refus(fr(poids) + " kg, ce n'est pas possible : vérifie la saisie (le poids est en kg).") }
            // La même question que pour une pesée, si le poids vient de changer.
            if poids != pesee(s.jour) {
                var rapide = SaisieRapide(mode: .poids, depart: poids)
                rapide.champ = s.poids
                rapide.jour = s.jour
                if let a = alerte(rapide, jour: s.jour, aujourdHui: aujourdHui) { questions.append(a.texte) }
            }
        }
        for c in SaisieMesures.composition + SaisieMesures.mensurations {
            let tape = s.champs[c.cle] ?? ""
            if Repas.rogner(tape).isEmpty { continue }
            guard let v = SaisieMesures.nombre(tape) else { return refus("\(c.nom) : « \(tape) » n'est pas un nombre.") }
            if !SaisieMesures.possible(c.cle).contains(v) { return refus("\(c.nom) : \(fr(v)) \(c.unite), ce n'est pas possible. Vérifie la saisie.") }
        }
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui), kg = poids ?? calculs.dernierPoidsConnu(s.jour)
        if let muscle = SaisieMesures.nombre(s.champs["muscleKg"] ?? ""), muscle >= kg {
            return refus("Muscle : \(fr(muscle)) kg, plus que ton poids (\(fr(kg)) kg). Vérifie la saisie.")
        }
        // Deux mesures proches diffèrent de quelques points ; sans mesure, l'estimation d'après la taille, le poids et l'âge.
        if let gras = SaisieMesures.nombre(s.champs["grassePct"] ?? ""), gras != MathJS.nombre(coffre.profil["mesures"]?[s.jour]?["grassePct"]) {
            if let avant = calculs.derniereGrasse(Jours.decaler(s.jour, -1)), let jours = Jours.ecart(de: avant.jour, a: s.jour), jours <= 90 {
                if abs(gras - avant.pct) > 8 {
                    questions.append("\(fr(gras)) % de masse grasse, soit \(fr(abs(gras - avant.pct))) points de \(gras > avant.pct ? "plus" : "moins") que ta dernière mesure (\(fr(avant.pct)) %). Tu la gardes ?")
                }
            } else {
                let estimee = MathJS.arrondi((1 - calculs.masseMaigreEstimee(kg) / kg) * 100)
                if abs(gras - estimee) > 20 { questions.append("\(fr(gras)) % de masse grasse : avec ta taille et ton poids, on en attend environ \(fr(estimee)) %. Tu la gardes ?") }
            }
        }
        if verifie || questions.isEmpty { return nil }
        return .init(texte: colle(questions.joined(separator: "\n\n")), refus: false)
    }

    /// Enregistre les mesures tapées, sauf si l'une est impossible ou étonne (`verifie` : elle vient d'être confirmée).
    @discardableResult
    public func valider(_ s: SaisieMesures, aujourdHui: String, verifie: Bool = false) -> SuiteSaisie {
        if let a = alerte(s, aujourdHui: aujourdHui, verifie: verifie) { return a.refus ? .refus(a.texte) : .question(a.texte) }
        enregistrer(s)
        return .faite
    }

    /// Enregistre les mesures du jour (`enregistrerMesures`) : elles remplacent celles de ce jour-là dans le profil
    /// (un champ vide n'est pas noté ; une mensuration n'est gardée que positive), et le poids tapé va aussi à la
    /// journée.
    public func enregistrer(_ s: SaisieMesures) {
        let poids = SaisieMesures.nombre(s.poids)
        var entree: [String: JSONValeur] = ["poids": poids.map { .nombre($0) } ?? .nul]
        for c in SaisieMesures.composition { entree[c.cle] = SaisieMesures.nombre(s.champs[c.cle] ?? "").map { .nombre($0) } ?? .nul }
        for c in SaisieMesures.mensurations {
            if let v = SaisieMesures.nombre(s.champs[c.cle] ?? ""), v > 0 { entree[c.cle] = .nombre(v) }
        }
        let avant = pesee(s.jour)
        if let poids { modifierJournee(s.jour) { j in j["weight"] = .nombre(poids) } }
        // Le poids vidé s'efface (l'appli web, elle, le garde).
        else if Regles.natives, avant != nil { modifierJournee(s.jour) { j in j["weight"] = nil } }
        modifierProfil { p in
            var mesures = p["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            mesures[s.jour] = .objet(entree)
            p["mesures"] = .objet(mesures)
            if Regles.natives { self.remplacerPesee(&p, jour: s.jour, avant: avant, apres: poids) }
        }
    }
}
