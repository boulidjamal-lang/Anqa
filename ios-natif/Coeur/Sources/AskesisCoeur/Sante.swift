import Foundation

/// Apple Santé : ce que l'app lit de Santé (pas, poids, masse grasse) et ce qu'elle en fait (`lireSante` de l'appli web).
///
/// Les pas d'un jour prennent la plus grande des deux valeurs (une saisie plus haute, d'une montre par exemple, n'est
/// jamais écrasée) ; une pesée de Santé ne remplit qu'un jour encore sans pesée ; un % de masse grasse ne remplit qu'un
/// jour sans mesure de masse grasse. L'accès à Santé lui-même est dans l'app (HealthKit) : le cœur ne reçoit que des
/// valeurs, rangées par jour de l'appareil.
public enum Sante {
    /// Une valeur lue dans Santé : le jour de l'appareil où elle a été prise, et sa valeur.
    public struct Echantillon: Equatable, Sendable {
        public var jour: String
        public var valeur: Double
        /// L'heure du jour, de 0 à 24.
        public var heure: Double
        public init(jour: String, valeur: Double, heure: Double = 12) {
            self.jour = jour
            self.valeur = valeur
            self.heure = heure
        }
    }

    /// Ce que l'app demande à lire (`SANTE_LECTURE`).
    public static let lecture = ["steps", "weight", "bodyFat"]
    /// Les pas des 7 derniers jours ; les pesées et le % de masse grasse des 90 derniers jours.
    public static let joursDePas = 7
    public static let joursDePesees = 90
    /// Au plus 500 pesées (ou mesures de masse grasse), les plus récentes d'abord.
    public static let limite = 500

    /// Santé n'est pas relue plus d'une fois par minute, sauf demande expresse.
    public static let delaiEntreLectures: Double = 60
}

/// Là où l'app lit Santé (HealthKit sur l'iPhone) : le cœur ne connaît que ces demandes.
public protocol SourceSante: Sendable {
    func disponible() async -> Bool
    /// Demande l'accès en lecture aux pas, au poids et à la masse grasse.
    func demanderAcces() async
    /// Les pas de chaque jour (la somme du jour) depuis ce jour inclus (AAAA-MM-JJ, jour de l'appareil).
    func pas(depuis jour: String) async -> [Sante.Echantillon]
    /// Les pesées en kilos, la plus récente d'abord, depuis ce jour inclus.
    func pesees(depuis jour: String, limite: Int) async -> [Sante.Echantillon]
    /// La masse grasse de 0 à 1, la plus récente d'abord, depuis ce jour inclus.
    func masseGrasse(depuis jour: String, limite: Int) async -> [Sante.Echantillon]
    /// Les séances de sport depuis ce jour inclus.
    func seances(depuis jour: String) async -> [Sante.Seance]
    /// Santé a déjà demandé à la personne tout ce que l'app sait lire (sinon il reste une autorisation à donner : les séances).
    func toutDemande() async -> Bool
}

extension SourceSante {
    public func seances(depuis jour: String) async -> [Sante.Seance] { [] }
    public func toutDemande() async -> Bool { true }
}

extension Depot {
    /// Fusionne ce que Santé a répondu dans les journées et les mesures du compte. Rend le nombre de journées complétées.
    ///
    /// - Parameters:
    ///   - poids: les pesées, la plus récente d'un jour en premier (c'est elle qui est gardée).
    ///   - gras: les mesures de masse grasse, les plus récentes d'abord ; Santé les donne de 0 à 1.
    @discardableResult
    public func importerSante(pas: [Sante.Echantillon], poids: [Sante.Echantillon], gras: [Sante.Echantillon]) -> Int {
        // Les pas : la plus grande des deux valeurs.
        var nouveauxPas: [String: Double] = [:]
        for e in pas {
            let n = MathJS.arrondi(e.valeur.isNaN ? 0 : e.valeur)
            let actuel = nouveauxPas[e.jour] ?? MathJS.nombre(coffre.journees[e.jour]?["steps"], ou: 0)
            if n > actuel { nouveauxPas[e.jour] = n }
        }

        // Les pesées : la plus récente de chaque jour, dans une plage plausible, dans un jour encore sans pesée.
        var mesures: [String: JSONValeur] = coffre.profil["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
        var nouveauxPoids: [String: Double] = [:]
        var vus = Set<String>()
        for e in poids {
            let kg = MathJS.arrondi(e.valeur * 10) / 10
            if vus.contains(e.jour) || !(kg > 20 && kg < 400) { continue }
            vus.insert(e.jour)
            if MathJS.nombre(Coffre.journeeOuverte(coffre.journees[e.jour])["weight"]) > 0 { continue }
            nouveauxPoids[e.jour] = kg
            var m = mesures[e.jour].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            m["poids"] = .nombre(kg)
            mesures[e.jour] = .objet(m)
        }

        // La masse grasse (de 0 à 1 chez Santé) : seulement les jours qui n'en ont pas.
        var nouveauxGras = Set<String>()
        var vusGras = Set<String>()
        for e in gras {
            var v = e.valeur
            if v > 0 && v <= 1 { v *= 100 }
            v = MathJS.arrondi(v * 10) / 10
            if vusGras.contains(e.jour) || !(v > 2 && v < 70) { continue }
            vusGras.insert(e.jour)
            if let m = mesures[e.jour], m.estVraiJS, let g = m["grassePct"], !g.estNul { continue }
            var m = mesures[e.jour].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            m["grassePct"] = .nombre(v)
            mesures[e.jour] = .objet(m)
            nouveauxGras.insert(e.jour)
        }

        let tous = Set(nouveauxPas.keys).union(nouveauxPoids.keys).union(nouveauxGras)
        if tous.isEmpty { return 0 }
        for jour in Set(nouveauxPas.keys).union(nouveauxPoids.keys).sorted() {
            modifierJournee(jour) { j in
                if let n = nouveauxPas[jour] { j["steps"] = .nombre(n) }
                if let kg = nouveauxPoids[jour] { j["weight"] = .nombre(kg) }
            }
        }
        if !nouveauxPoids.isEmpty || !nouveauxGras.isEmpty {
            modifierProfil { p in p["mesures"] = .objet(mesures) }
        }
        return tous.count
    }

    /// Les mêmes, aux règles de l'app : la première pesée du matin, jamais une pesée effacée, une question pour celle qui est loin du
    /// poids habituel (`rangerPesees`). La masse grasse vient de la même pesée (la mesure la plus proche dans la journée).
    func rangerSante(pas: [Sante.Echantillon], poids: [Sante.Echantillon], gras: [Sante.Echantillon]) -> (completes: Int, douteuses: [Pesees.Douteuse]) {
        let jours = importerSante(pas: pas, poids: [], gras: [])
        var lues = poids.map { Pesees.Lue(jour: $0.jour, heure: $0.heure, kg: MathJS.arrondi($0.valeur * 10) / 10) }
        var ecarts: [Int: Double] = [:], seules: [Sante.Echantillon] = []
        for g in gras {
            let v = MathJS.arrondi((g.valeur > 0 && g.valeur <= 1 ? g.valeur * 100 : g.valeur) * 10) / 10
            guard v > 2 && v < 70 else { continue }
            guard let i = lues.indices.filter({ lues[$0].jour == g.jour }).min(by: { abs(lues[$0].heure - g.heure) < abs(lues[$1].heure - g.heure) }) else { seules.append(g); continue }
            let ecart = abs(lues[i].heure - g.heure)
            if ecarts[i].map({ $0 <= ecart }) ?? false { continue }
            ecarts[i] = ecart
            lues[i].composition["grassePct"] = v
        }
        let r = rangerPesees(lues)
        // Une masse grasse sans pesée ce jour-là : elle se note seule, comme avant.
        let retirees = peseesRetirees
        return (jours + r.completes.count + importerSante(pas: [], poids: [], gras: seules.filter { retirees[$0.jour] == nil }), r.douteuses)
    }
}
