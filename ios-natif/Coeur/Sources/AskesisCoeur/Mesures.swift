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
