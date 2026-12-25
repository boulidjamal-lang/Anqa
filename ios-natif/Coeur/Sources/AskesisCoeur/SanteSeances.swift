import Foundation

/// Les séances de sport d'Apple Santé (la montre, Strava, Garmin…), rangées toutes seules dans le cardio des 30 derniers jours :
/// course, vélo, natation, rameur, HIIT, sports collectifs et de raquette. La marche reste dans les pas, qui la comptent déjà ; la
/// musculation, dans les séances de l'app.
extension Sante {
    public struct Seance: Equatable, Sendable {
        /// L'identifiant de Santé : la même séance ne se note pas deux fois.
        public var id: String
        /// Le sport de l'app (`Cardio.types`), et le nom exact quand l'app n'en a qu'un voisin (« Tennis »).
        public var type: String
        public var note: String
        /// Le jour de l'appareil où elle commence, et son début en secondes.
        public var jour: String
        public var debut: Double
        /// Sans les pauses.
        public var minutes: Double
        public var km: Double?
        /// Le cœur en moyenne, en battements par minute : il dit l'intensité.
        public var bpm: Double?

        public init(id: String, type: String, note: String = "", jour: String, debut: Double, minutes: Double, km: Double? = nil, bpm: Double? = nil) {
            self.id = id
            self.type = type
            self.note = note
            self.jour = jour
            self.debut = debut
            self.minutes = minutes
            self.km = km
            self.bpm = bpm
        }

        /// La même sortie, enregistrée deux fois (par la montre et par Strava) : elles se recouvrent sur plus de la moitié.
        func recouvre(_ autre: Seance) -> Bool {
            let commun = Swift.min(debut + minutes * 60, autre.debut + autre.minutes * 60) - Swift.max(debut, autre.debut)
            return commun > Swift.min(minutes, autre.minutes) * 30
        }

        /// L'intensité d'après le cœur : facile sous 64 % du maximum (220 − âge), intense au-delà de 76 %. Sans lui, modérée.
        func intensite(age: Double) -> Double {
            guard let bpm, bpm > 40, age > 0, age < 120 else { return type == "hiit" ? 3 : 2 }
            let part = bpm / (220 - age)
            return part < 0.64 ? 1 : part <= 0.76 ? 2 : 3
        }
    }

    public static let joursDeSeances = 30
    /// En dessous, un départ par erreur.
    static let seanceMin = 5.0
}

extension Depot {
    /// Les séances de Santé que la personne a supprimées (`profil.seancesRetirees`, l'identifiant et le jour) : elles ne reviennent pas.
    var seancesRetirees: [String: String] { (coffre.profil["seancesRetirees"]?.objet ?? [:]).compactMapValues(\.texte) }

    /// Une séance venue de Santé vient d'être supprimée, ou remise.
    func retenirSeanceRetiree(_ w: JSONValeur, jour: String, remise: Bool = false) {
        guard Regles.natives, let id = w["sante"]?.texte else { return }
        modifierProfil { p in
            var toutes = p["seancesRetirees"]?.objet ?? [:]
            toutes[id] = remise ? nil : .texte(jour)
            let limite = Jours.decaler(self.aujourdHui(), -Pesees.memoire)
            toutes = toutes.filter { !MathJS.avant($0.value.texte ?? "", limite) }
            p["seancesRetirees"] = toutes.isEmpty ? nil : .objet(toutes)
        }
    }

    /// Range les séances lues dans Santé. Une sortie déjà tapée à la main n'est pas doublée : elle prend la distance qui lui manque ; celle
    /// d'une source que Santé n'a plus (Strava débranché, la montre reste) non plus. Rend les jours complétés.
    @discardableResult
    func rangerSeances(_ lues: [Sante.Seance], aujourdHui: String) -> Set<String> {
        var connues = Set<String>()
        for j in coffre.journees.values { for w in j["workouts"]?.liste ?? [] { if let id = w["sante"]?.texte { connues.insert(id) } } }
        let retirees = seancesRetirees, vues = Set(lues.map(\.id))
        // Une seule par sortie : celle que l'app connaît déjà, sinon celle qui a la distance, sinon la plus longue.
        func rang(_ s: Sante.Seance) -> [Double] { [connues.contains(s.id) || retirees[s.id] != nil ? 0 : 1, (s.km ?? 0) > 0 ? 0 : 1, -s.minutes, s.debut] }
        var gardees: [Sante.Seance] = []
        let valables = lues.filter { Cardio.types.contains($0.type) && $0.minutes >= Sante.seanceMin && $0.minutes <= 1440 && !MathJS.avant(aujourdHui, $0.jour) }
        for s in valables.sorted(by: { rang($0).lexicographicallyPrecedes(rang($1)) }) where !gardees.contains(where: { $0.recouvre(s) }) { gardees.append(s) }
        let nouvelles = gardees.filter { !connues.contains($0.id) && retirees[$0.id] == nil }.sorted { $0.debut < $1.debut }
        let age = MathJS.nombre(coffre.profil["age"], ou: 25)
        for (jour, duJour) in Dictionary(grouping: nouvelles, by: \.jour).sorted(by: { $0.key < $1.key }) {
            modifierJournee(jour) { j in
                var ws = j["workouts"]?.liste ?? []
                for s in duJour {
                    let minutes = MathJS.arrondi(s.minutes)
                    // Une vitesse impossible (un trajet en voiture oublié) : la durée seule.
                    let km = s.km.flatMap { d in Cardio.unites[s.type] != nil && d > 0 && d / (s.minutes / 60) <= (Cardio.vitessesMax[s.type] ?? .infinity) ? MathJS.arrondi(d * 1000) / 1000 : nil }
                    let deja = ws.firstIndex { w in
                        !(w["sante"]?.texte.map(vues.contains) ?? false) && w["type"] == .texte(s.type) && Cardio.estCardio(w) && abs(MathJS.nombre(w["time"], ou: 0) - minutes) <= Swift.max(10, minutes / 4)
                    }
                    var w = deja.flatMap { ws[$0].objet } ?? ["type": .texte(s.type), "time": .nombre(minutes), "intensite": .nombre(s.intensite(age: age))]
                    if let km, !(MathJS.nombre(w["distance"]) > 0) { w["distance"] = .nombre(km) }
                    if deja == nil && !s.note.isEmpty { w["note"] = .texte(s.note) }
                    w["sante"] = .texte(s.id)
                    if let deja { ws[deja] = .objet(w) } else { ws.append(.objet(w)) }
                }
                j["workouts"] = .liste(ws)
            }
        }
        return Set(nouvelles.map(\.jour))
    }
}
