import Foundation

/// Le cardio : les séances hors musculation (course, vélo, natation…). Pas de stockage à part : ce sont les sports
/// notés dans chaque journée (`workouts`), avec leur distance (en km), leur intensité (1 facile, 2 modérée, 3 intense)
/// et une note. L'objectif de la semaine est celui de l'OMS : 150 à 300 minutes d'activité modérée, une minute intense
/// comptant double ; en dessous de 75, c'est trop peu. Les mêmes règles que l'appli web, fonction par fonction.
public enum Cardio {
    public static let types = ["course", "cyclisme", "natation", "marche_rapide", "rameur", "hiit", "foot"]
    /// Le nom d'un sport (`SPORT_LABELS`).
    public static let noms: [String: String] = ["musculation": "Musculation", "course": "Course", "natation": "Natation", "cyclisme": "Vélo", "hiit": "HIIT", "foot": "Sport co",
                                                "marche_rapide": "Marche", "rameur": "Rameur"]
    /// L'unité dans laquelle la distance se tape : en mètres pour la natation et le rameur, en km sinon — toujours
    /// gardée en km. Les sports sans distance n'en ont pas.
    public static let unites: [String: String] = ["course": "km", "cyclisme": "km", "marche_rapide": "km", "natation": "m", "rameur": "m"]
    public static let intensites = ["Facile", "Modérée", "Intense"]
    public static let aides = ["Tu peux parler normalement", "Phrases courtes seulement", "Quelques mots, pas plus"]
    public static let objectif = (min: 75.0, cible: 150.0, haut: 300.0, fin: 380.0)
    /// Au-delà, la durée étonne (en minutes) ; et la vitesse au-delà de laquelle une séance n'est pas possible (km/h).
    static let dureeMax = 360.0
    static let vitessesMax: [String: Double] = ["course": 25, "cyclisme": 60, "natation": 8, "marche_rapide": 12, "rameur": 25]
    /// La couleur de chaque sport (celles de l'appli web).
    public static let couleurs: [String: String] = ["course": "#f97316", "cyclisme": "#3b82f6", "natation": "#06b6d4", "marche_rapide": "#10b981", "rameur": "#8b5cf6", "hiit": "#e11d48", "foot": "#eab308"]

    /// Le nom d'une intensité (1, 2 ou 3), ou rien.
    public static func nomIntensite(_ n: Double) -> String? { n == 1 || n == 2 || n == 3 ? intensites[Int(n) - 1] : nil }

    /// Un sport noté dans une journée est-il du cardio (`estSeanceCardio`) : tout sauf la musculation.
    static func estCardio(_ w: JSONValeur?) -> Bool {
        guard let w, w.estVraiJS else { return false }
        return w["source"] != .texte("seance") && w["type"] != .texte("musculation")
    }

    /// L'intensité d'une séance (`intensiteCardio`) : celle qui est notée, sinon modérée — intense pour le HIIT.
    static func intensite(_ w: JSONValeur?) -> Double {
        let n = MathJS.nombre(w?["intensite"])
        if n >= 1 && n <= 3 { return n }
        return w?["type"] == .texte("hiit") ? 3 : 2
    }

    /// Les minutes comptées pour l'objectif de la semaine (`minutesEquivCardio`) : une minute intense compte double.
    static func minutesEquiv(_ w: JSONValeur) -> Double { MathJS.nombre(w["time"], ou: 0) * (intensite(w) == 3 ? 2 : 1) }

    /// « 5:30 » (`texteMinSec`).
    static func texteMinSec(_ minutes: Double) -> String {
        var m = minutes.rounded(.down), s = MathJS.arrondi((minutes - m) * 60)
        if s == 60 { m += 1; s = 0 }
        let secondes = JSONValeur.chaineJS(s)
        return JSONValeur.chaineJS(m) + ":" + (secondes.count < 2 ? "0" + secondes : secondes)
    }

    /// L'allure d'une séance, dans l'unité d'usage de chaque sport (`allureCardio`) : min/km à pied, km/h à vélo,
    /// min/100 m en natation, min/500 m au rameur.
    public struct Allure: Equatable, Sendable {
        /// Pour comparer deux séances ; `plusPetitMieux` : une allure en minutes se lit à l'envers.
        public let valeur: Double
        public let texte: String
        public let unite: String
        public let plusPetitMieux: Bool
    }

    static func allure(type: String?, minutes brutes: JSONValeur?, km brut: JSONValeur?) -> Allure? {
        let minutes = MathJS.nombre(brutes ?? .nul), km = MathJS.nombre(brut ?? .nul)
        guard minutes > 0, km > 0 else { return nil }
        switch type {
        case "cyclisme":
            let v = km / (minutes / 60)
            return Allure(valeur: v, texte: JSONValeur.nombreFr(v) + " km/h", unite: "km/h", plusPetitMieux: false)
        case "natation":
            let v = minutes / (km * 10)
            return Allure(valeur: v, texte: texteMinSec(v) + " /100 m", unite: "/100 m", plusPetitMieux: true)
        case "rameur":
            let v = minutes / (km * 2)
            return Allure(valeur: v, texte: texteMinSec(v) + " /500 m", unite: "/500 m", plusPetitMieux: true)
        case "course", "marche_rapide":
            let v = minutes / km
            return Allure(valeur: v, texte: texteMinSec(v) + " /km", unite: "/km", plusPetitMieux: true)
        default:
            return nil
        }
    }

    /// « 1 500 m », « 10,5 km » (`texteDistanceCardio`) ; rien sans distance.
    static func texteDistance(type: String?, km brut: JSONValeur?) -> String {
        let km = MathJS.nombre(brut ?? .nul)
        guard km > 0 else { return "" }
        return type.flatMap { unites[$0] } == "m" ? JSONValeur.nombreFr(km * 1000, decimales: 0) + " m" : JSONValeur.nombreFr(km, decimales: 2) + " km"
    }

    /// « 5 km · 30 min · 6:00 /km » (`resumeSeanceCardio`).
    static func resume(_ w: JSONValeur, sansAllure: Bool = false, sansDistance: Bool = false) -> String {
        var morceaux: [String] = []
        let type = w["type"]?.texte
        if MathJS.nombre(w["distance"]) > 0 && !sansDistance { morceaux.append(texteDistance(type: type, km: w["distance"])) }
        morceaux.append(JSONValeur.chaineJS(MathJS.nombre(w["time"], ou: 0)) + " min")
        if !sansAllure, let a = allure(type: type, minutes: w["time"], km: w["distance"]) { morceaux.append(a.texte) }
        return morceaux.joined(separator: " · ")
    }

    /// Ce qui étonne dans une séance qu'on enregistre (`alerteCardio`) : une durée très longue, une vitesse impossible.
    static func alerte(type: String, minutes: Double, km: Double?) -> String? {
        if minutes > dureeMax {
            let reste = JSONValeur.chaineJS(minutes.truncatingRemainder(dividingBy: 60))
            return JSONValeur.chaineJS((minutes / 60).rounded(.down)) + " h " + (reste.count < 2 ? "0" + reste : reste) + " de séance, c'est très long. Faute de frappe ? (la durée est en minutes)"
        }
        let vitesse = (km ?? 0) > 0 ? (km ?? 0) / (minutes / 60) : 0
        if let max = vitessesMax[type], vitesse > max {
            return JSONValeur.nombreFr(km ?? 0) + " km en " + JSONValeur.chaineJS(minutes) + " min, soit " + JSONValeur.nombreFr(vitesse, decimales: 0)
                + " km/h : c'est trop rapide pour cette activité. Vérifie la distance et la durée."
        }
        return nil
    }

    /// « 7 – 13 déc. », « 30 nov. – 6 déc. » : la semaine en dates (`libelleSemaine`).
    static func libelleSemaine(_ jour: String) -> String {
        let lundi = Calculs.lundiDe(jour), dimanche = Jours.decaler(lundi, 6)
        guard let l = Jours.numero(lundi).map(Jours.civil), let d = Jours.numero(dimanche).map(Jours.civil) else { return "" }
        let mois = DatesFr.moisCourts
        return l.1 == d.1 ? "\(l.2) – \(d.2) \(mois[d.1 - 1])" : "\(l.2) \(mois[l.1 - 1]) – \(d.2) \(mois[d.1 - 1])"
    }
}

// MARK: Ce qu'on lit d'un compte

extension Calculs {
    /// Une séance cardio, là où elle est notée : son jour, son rang parmi les sports du jour.
    public struct SeanceCardio: Equatable, Sendable {
        public let jour: String
        public let index: Int
        public let w: JSONValeur
    }

    /// Toutes les séances cardio renseignées, la plus récente d'abord (`seancesCardio`). `ouvertesDepuis` : les
    /// journées de ce jour-là à aujourd'hui sont lues ouvertes — une journée notée à l'ancienne (un seul sport, à
    /// plat) y a son sport. C'est ainsi que l'appli web les a en main dans Progrès, qui ouvre toutes celles de l'année.
    public func seancesCardio(ouvertesDepuis premier: String? = nil) -> [SeanceCardio] {
        var liste: [SeanceCardio] = []
        for jour in journees.keys.sorted(by: MathJS.avant).reversed() {
            let ouverte = premier.map { !MathJS.avant(jour, $0) && !MathJS.avant(aujourdHui, jour) } ?? false
            let ws = (ouverte ? Coffre.journeeOuverte(journees[jour])["workouts"] : journees[jour]?["workouts"])?.liste ?? []
            for i in ws.indices.reversed() {
                let w = ws[i]
                if Cardio.estCardio(w) && MathJS.vrai(w["type"]) && MathJS.nombre(w["time"]) > 0 { liste.append(SeanceCardio(jour: jour, index: i, w: w)) }
            }
        }
        return liste
    }

    /// Les minutes d'une semaine (`bilanSemaineCardio`) : celles qui comptent pour l'objectif, et le détail par intensité.
    public struct BilanCardio: Equatable, Sendable {
        public var equiv = 0.0
        /// Facile, modérée, intense.
        public var parIntensite = [0.0, 0.0, 0.0]
        public var total: Double { parIntensite[0] + parIntensite[1] + parIntensite[2] }
    }

    public func bilanCardio(lundi: String, seances: [SeanceCardio]? = nil) -> BilanCardio {
        let dimanche = Jours.decaler(lundi, 6)
        var b = BilanCardio()
        for s in seances ?? seancesCardio() where !MathJS.avant(s.jour, lundi) && !MathJS.avant(dimanche, s.jour) {
            let n = Cardio.intensite(s.w)
            if n == 1 || n == 2 || n == 3 { b.parIntensite[Int(n) - 1] += MathJS.nombre(s.w["time"], ou: 0) }
            b.equiv += Cardio.minutesEquiv(s.w)
        }
        return b
    }

    /// L'écran Séance › Cardio (`renderCardio`).
    public struct EcranCardio: Equatable, Sendable {
        public struct Puce: Equatable, Sendable, Identifiable {
            public var id: String { nom }
            public let nom: String
            /// Les minutes de la semaine à cette intensité, écrites.
            public let minutes: String
        }

        public struct Ligne: Equatable, Sendable, Identifiable {
            public var id: String { "\(jour)#\(index)" }
            public let jour: String
            public let index: Int
            /// Le mois que cette séance ouvre (« décembre », « décembre 2025 ») et son total (« 3 séances · 95 min »).
            public let mois: String?
            public let totalMois: String?
            public let type: String
            /// « Course — Sortie longue ».
            public let titre: String
            /// « 30 min · 6:00 /km ».
            public let resume: String
            /// « Hier », « sam. 5 déc. ».
            public let date: String
            /// La distance, sinon la durée.
            public let valeur: String
            public let intensite: String
            /// 1, 2 ou 3 : la force de la pastille.
            public let niveau: Double
            /// La couleur du sport.
            public let couleur: String
            /// Elle vient d'Apple Santé.
            public var deSante = false
        }

        public struct Tuile: Equatable, Sendable, Identifiable {
            public var id: String { titre }
            public let titre: String
            /// « 21,1 » et son unité (« km »), ou « — ».
            public let valeur: String
            public let unite: String
            public let detail: String
        }

        public struct Barre: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            public let lettre: String
            public let minutes: Double
            /// Les minutes du jour le plus chargé de la semaine (au moins 30) : l'échelle des barres.
            public let echelle: Double
            /// La hauteur de la barre, la plus haute en faisant 56 : un jour sans séance garde un trait.
            public var hauteur: Double { minutes != 0 ? MathJS.max(10, minutes / echelle * 56) : 8 }
        }

        public static let titre = "Minutes actives"
        public static let ajouter = "Ajouter une séance cardio"
        public static let dernieres = "Dernières séances"
        public static let parJour = "Minutes par jour"

        /// « 7 – 13 déc. · Cardio ».
        public let surtitre: String
        /// Les minutes de la semaine qui comptent pour l'objectif.
        public let minutes: Double
        /// « sur 150 à 300 min conseillées ».
        public let conseil: String
        /// La part de l'arc qui est remplie (300 minutes le remplissent) et la place du repère des 150 minutes.
        public let part: Double
        public let repere: Double
        public let puces: [Puce]
        public let phrase: String
        public let lignes: [Ligne]
        /// Ce qu'il faut dire tant qu'il n'y a aucune séance.
        public let vide: String?
        public let tuiles: [Tuile]
        public let barres: [Barre]
    }

    public func ecranCardio() -> EcranCardio {
        let seances = seancesCardio(), auj = aujourdHui
        let o = Cardio.objectif
        let b = bilanCardio(lundi: Calculs.lundiDe(auj), seances: seances)
        var phrase: String
        if b.equiv < o.cible { phrase = "Encore \(JSONValeur.chaineJS((o.cible - b.equiv).rounded(.up))) min pour l'objectif de la semaine." }
        else if b.equiv < o.haut { phrase = "Objectif atteint. Jusqu'à \(JSONValeur.chaineJS(o.haut)) min, c'est encore mieux." }
        else { phrase = "Plus de \(JSONValeur.chaineJS(o.haut)) min : excellent pour la santé et l'endurance." }
        if b.total >= 120 {
            let pf = MathJS.arrondi(b.parIntensite[0] / b.total * 100)
            phrase += pf >= 65 ? " \(JSONValeur.chaineJS(pf)) % en facile : bon équilibre pour progresser." : " \(JSONValeur.chaineJS(pf)) % en facile : vise plutôt 80 % pour progresser en endurance."
        }
        phrase += " Recommandé : \(JSONValeur.chaineJS(o.cible)) à \(JSONValeur.chaineJS(o.haut)) min par semaine, 1 min intense compte double."

        // Les douze dernières séances, groupées par mois, avec le total de chaque mois.
        let recentes = Array(seances.prefix(12))
        func mois(_ jour: String) -> String { String(jour.prefix(7)) }
        let lignes: [EcranCardio.Ligne] = recentes.enumerated().map { k, s in
            let w = s.w, n = Cardio.intensite(w), type = w["type"]?.texte ?? MathJS.cle(w["type"])
            let m = mois(s.jour), entete = k == 0 || mois(recentes[k - 1].jour) != m
            var titreMois: String?, total: String?
            if entete {
                let duMois = seances.filter { mois($0.jour) == m }
                let minutes = duMois.reduce(0.0) { $0 + MathJS.nombre($1.w["time"], ou: 0) }
                let numero = Int(m.suffix(2)) ?? 1
                titreMois = DatesFr.mois[max(1, min(12, numero)) - 1] + (m.prefix(4) == auj.prefix(4) ? "" : " " + m.prefix(4))
                total = "\(duMois.count) séance\(duMois.count > 1 ? "s" : "") · \(JSONValeur.chaineJS(minutes)) min"
            }
            let note = MathJS.vrai(w["note"]) ? " — " + (w["note"]?.chaineJS ?? "") : ""
            return EcranCardio.Ligne(jour: s.jour, index: s.index, mois: titreMois, totalMois: total, type: type, titre: (Cardio.noms[type] ?? type) + note,
                                     resume: Cardio.resume(w, sansAllure: false, sansDistance: true), date: DatesFr.proche(s.jour, aujourdHui: auj),
                                     valeur: MathJS.nombre(w["distance"]) > 0 ? Cardio.texteDistance(type: type, km: w["distance"]) : JSONValeur.chaineJS(MathJS.nombre(w["time"], ou: 0)) + " min",
                                     intensite: Cardio.nomIntensite(n) ?? "undefined", niveau: n, couleur: Cardio.couleurs[type] ?? "#6366f1", deSante: w["sante"] != nil)
        }

        // La plus longue sortie, la meilleure allure en course (sur un kilomètre au moins), les minutes de chaque jour.
        var longue: (km: Double, s: SeanceCardio)?, meilleure: (a: Cardio.Allure, s: SeanceCardio)?
        for s in seances {
            let km = MathJS.nombre(s.w["distance"], ou: 0)
            if km > 0 && (longue == nil || km > longue!.km) { longue = (km, s) }
            if s.w["type"] == .texte("course"), let a = Cardio.allure(type: "course", minutes: s.w["time"], km: s.w["distance"]), km >= 1, meilleure == nil || a.valeur < meilleure!.a.valeur { meilleure = (a, s) }
        }
        let tuiles: [EcranCardio.Tuile] = seances.isEmpty ? [] : [
            EcranCardio.Tuile(titre: "Plus longue sortie", valeur: longue.map { JSONValeur.nombreFr($0.km) } ?? "—", unite: longue == nil ? "" : "km",
                              detail: longue.map { (Cardio.noms[$0.s.w["type"]?.texte ?? ""] ?? "") + " · " + DatesFr.proche($0.s.jour, aujourdHui: auj) } ?? "Note une distance pour la voir ici"),
            EcranCardio.Tuile(titre: "Meilleure allure", valeur: meilleure.map { Cardio.texteMinSec($0.a.valeur) } ?? "—", unite: meilleure == nil ? "" : "/km",
                              detail: meilleure.map { "Course · " + JSONValeur.nombreFr(MathJS.nombre($0.s.w["distance"])) + " km" } ?? "En course, avec la distance")
        ]
        let lundi = Calculs.lundiDe(auj)
        let parJour: [Double] = (0..<7).map { i in
            let d = Jours.decaler(lundi, i)
            return seances.filter { $0.jour == d }.reduce(0.0) { $0 + MathJS.nombre($1.w["time"], ou: 0) }
        }
        let echelle = parJour.reduce(30.0, MathJS.max)
        let barres: [EcranCardio.Barre] = seances.isEmpty ? [] : zip(["L", "M", "M", "J", "V", "S", "D"], parJour).enumerated().map { EcranCardio.Barre(rang: $0, lettre: $1.0, minutes: $1.1, echelle: echelle) }
        return EcranCardio(surtitre: Cardio.libelleSemaine(auj) + " · Cardio", minutes: MathJS.arrondi(b.equiv), conseil: "sur \(JSONValeur.chaineJS(o.cible)) à \(JSONValeur.chaineJS(o.haut)) min conseillées",
                           part: MathJS.min(1, b.equiv / o.haut), repere: o.cible / o.haut,
                           puces: (0..<3).map { EcranCardio.Puce(nom: Cardio.intensites[$0], minutes: JSONValeur.chaineJS(b.parIntensite[$0])) }, phrase: phrase, lignes: lignes,
                           vide: seances.isEmpty ? "Aucune séance cardio pour l'instant. Ajoute ta première course, sortie vélo ou séance de natation." : nil, tuiles: tuiles, barres: barres)
    }
}

// MARK: La fenêtre « Séance cardio »

/// Une séance cardio en cours de saisie : neuve, ou une séance qu'on modifie.
public struct SaisieCardio: Equatable, Sendable, Identifiable {
    public struct Edition: Equatable, Sendable {
        public let jour: String
        public let index: Int
    }

    public var id: String { edition.map { "\($0.jour)#\($0.index)" } ?? "nouvelle" }
    /// La séance modifiée ; rien : une nouvelle séance.
    public var edition: Edition?
    /// L'activité ; « » tant qu'aucune n'est choisie (une séance d'un sport que le cardio ne connaît pas).
    public var type: String
    public var intensite: Double
    /// Ce qui est tapé : la durée en minutes, la distance (dans l'unité du sport), la note.
    public var duree: String
    public var distance: String
    /// Le jour de la séance ; « » : aujourd'hui.
    public var jour: String
    public var note: String

    /// L'unité dans laquelle la distance se tape ; rien pour un sport sans distance.
    public var unite: String? { Cardio.unites[type] }
    public var titre: String { edition == nil ? "Séance cardio" : "Modifier la séance" }
    /// Les deux réponses à la question posée quand la durée ou la vitesse étonne.
    public static let quandMeme = "Enregistrer quand même"
    public static let corriger = "Corriger"

    /// Le nombre tapé dans le champ de la distance (`Number(texte.replace(',', '.'))`).
    private var nombreDistance: Double {
        var t = distance
        if let virgule = t.firstIndex(of: ",") { t.replaceSubrange(virgule...virgule, with: ".") }
        return MathJS.nombre(.texte(t))
    }

    /// La distance en km (`lireDistanceCardio`) ; rien sans distance, ou pour un sport qui n'en a pas.
    public var km: Double? {
        guard let unite else { return nil }
        let v = nombreDistance
        guard v > 0 else { return nil }
        return unite == "m" ? v / 1000 : v
    }

    /// Les minutes tapées (`Number(champ) || 0`).
    var minutes: Double { MathJS.nombre(.texte(duree), ou: 0) }

    /// Change d'activité (`choisirTypeCardio`). La même distance dans une autre unité de saisie (km ↔ m) est convertie,
    /// plutôt que de laisser « 5 » devenir 5 mètres ; une nouvelle séance de HIIT passe à « intense ».
    public mutating func choisir(type t: String) {
        let avant = Cardio.unites[type], apres = Cardio.unites[t], v = nombreDistance
        if v > 0, let avant, let apres, avant != apres {
            distance = apres == "m" ? JSONValeur.chaineJS(MathJS.arrondi(v * 1000))
                : String(String.UnicodeScalarView(JSONValeur.nombreFr(v / 1000, decimales: 2).unicodeScalars.filter { !JSONValeur.estBlancJS($0) }))
        }
        type = t
        if t == "hiit" && edition == nil { intensite = 3 }
    }
}

extension Depot {
    /// Ouvre la fenêtre (`ouvrirCardio`) : sur une séance notée, pour la modifier — sinon une nouvelle séance, au jour
    /// donné ou aujourd'hui.
    public func ouvrirCardio(jour: String? = nil, index: Int? = nil, aujourdHui: String) -> SaisieCardio {
        var existante: JSONValeur?
        if let jour, let index, let ws = coffre.journees[jour]?["workouts"]?.liste, ws.indices.contains(index), ws[index].estVraiJS { existante = ws[index] }
        guard let w = existante, let jour, let index else {
            return SaisieCardio(edition: nil, type: "course", intensite: 2, duree: "", distance: "", jour: jour.flatMap { $0.isEmpty ? nil : $0 } ?? aujourdHui, note: "")
        }
        let type = (w["type"]?.texte).flatMap { Cardio.types.contains($0) ? $0 : nil } ?? ""
        let temps = MathJS.nombre(w["time"]), km = MathJS.nombre(w["distance"])
        return SaisieCardio(edition: SaisieCardio.Edition(jour: jour, index: index), type: type, intensite: Cardio.intensite(w), duree: temps > 0 ? JSONValeur.chaineJS(temps) : "",
                            distance: km > 0 ? JSONValeur.chaineJS(Cardio.unites[type] == "m" ? MathJS.arrondi(km * 1000) : km) : "",
                            jour: jour.isEmpty ? aujourdHui : jour, note: MathJS.vrai(w["note"]) ? (w["note"]?.chaineJS ?? "") : "")
    }

    /// L'appli web ouvre la journée de la séance dès que la fenêtre calcule sa dépense (elle la crée, vide, sans la
    /// marquer) : à faire après chaque geste qui relance ce calcul — ouverture, activité, intensité, durée, distance, jour.
    public func preparer(_ s: SaisieCardio, aujourdHui: String) {
        let jour = s.jour.isEmpty ? aujourdHui : s.jour
        let ouverte = Coffre.journeeOuverte(coffre.journees[jour])
        if coffre.journees[jour] != .objet(ouverte) { ouvrirJournee(jour) }
    }

    /// L'en-tête de la fenêtre (`majHerosCardio`) : l'activité, la dépense estimée et l'allure, en direct.
    public struct HerosCardio: Equatable, Sendable {
        /// « Nouvelle séance », « Modifier la séance ».
        public let surtitre: String
        /// « Course », ou « Choisis l'activité ».
        public let titre: String
        /// « ≈ 312 » (puis « kcal »), ou « — ».
        public let depense: String
        /// « 30 min · 5 km · 6:00 /km », ou « Indique la durée ».
        public let detail: String
        /// « Modérée ».
        public let intensite: String?
    }

    public func heros(_ s: SaisieCardio, aujourdHui: String) -> HerosCardio {
        let minutes = s.minutes, km = s.km
        let allure = Cardio.allure(type: s.type, minutes: .nombre(minutes), km: km.map { .nombre($0) })
        let jour = s.jour.isEmpty ? aujourdHui : s.jour
        let calculs = Calculs(coffre: coffre, aujourdHui: aujourdHui)
        let note = MathJS.nombre(coffre.journees[jour]?["weight"], ou: 0)
        let poids = note != 0 && !Regles.natives ? note : calculs.dernierPoidsConnu(jour)
        let kcal = !s.type.isEmpty && minutes > 0
            ? MathJS.arrondi(Calculs.kcalSeance(type: .texte(s.type), minutes: .nombre(minutes), poids: poids, seriesFaites: 0, intensite: .nombre(s.intensite), distance: km.map { .nombre($0) },
                                                metabolisme: calculs.metabolismeDeBase(poids: poids, jour: jour))) : 0
        var morceaux: [String] = []
        if minutes > 0 { morceaux.append(JSONValeur.chaineJS(minutes) + " min") }
        if let km, km != 0 { morceaux.append(JSONValeur.nombreFr(km, decimales: 2) + " km") }
        return HerosCardio(surtitre: s.edition == nil ? "Nouvelle séance" : "Modifier la séance", titre: s.type.isEmpty ? "Choisis l'activité" : (Cardio.noms[s.type] ?? s.type),
                           depense: kcal != 0 ? "≈ " + JSONValeur.nombreFr(kcal, decimales: 0) : "—",
                           detail: (morceaux.isEmpty ? "Indique la durée" : morceaux.joined(separator: " · ")) + (allure.map { " · " + $0.texte } ?? ""), intensite: Cardio.nomIntensite(s.intensite))
    }

    /// Ce que devient une séance qu'on enregistre.
    public enum SuiteCardio: Equatable, Sendable {
        /// C'est noté : la fenêtre se ferme.
        case faite
        /// Il manque l'activité ou la durée : on le dit, la fenêtre reste ouverte.
        case refus(String)
        /// La durée ou la vitesse étonne : « Enregistrer quand même » ou « Corriger ».
        case question(String)
    }

    /// Enregistre la séance (`enregistrerCardio`) : elle va à son jour (jamais dans le futur) ; modifiée, elle garde ce
    /// qu'elle portait d'autre, et change de journée si son jour a changé.
    @discardableResult
    public func enregistrer(_ s: SaisieCardio, aujourdHui: String, verifie: Bool = false) -> SuiteCardio {
        let minutes = MathJS.arrondi(s.minutes)
        if s.type.isEmpty { return .refus("Choisis l'activité.") }
        if !(minutes > 0) { return .refus("Indique la durée de la séance, en minutes.") }
        var jour = s.jour.isEmpty ? aujourdHui : s.jour
        if MathJS.avant(aujourdHui, jour) { jour = aujourdHui }
        let km = s.km
        if !verifie, let alerte = Cardio.alerte(type: s.type, minutes: minutes, km: km) { return .question(alerte) }
        // La note : sans espaces autour, 80 caractères au plus.
        let rognee = Repas.rogner(s.note)
        let note = String(decoding: Array(rognee.utf16.prefix(80)), as: UTF16.self)
        func remplir(_ w: inout [String: JSONValeur]) {
            w["type"] = .texte(s.type)
            w["time"] = .nombre(minutes)
            w["intensite"] = .nombre(s.intensite)
            w["distance"] = km.flatMap { $0 != 0 ? .nombre(MathJS.arrondi($0 * 1000) / 1000) : nil }
            w["note"] = note.isEmpty ? nil : .texte(note)
        }
        guard let e = s.edition else {
            modifierJournee(jour) { j in
                var w: [String: JSONValeur] = [:]
                remplir(&w)
                j["workouts"] = .liste((j["workouts"]?.liste ?? []) + [.objet(w)])
            }
            return .faite
        }
        let anciens = Coffre.journeeOuverte(coffre.journees[e.jour])["workouts"]?.liste ?? []
        guard anciens.indices.contains(e.index), anciens[e.index].estVraiJS else {
            // La séance n'est plus là (une synchronisation l'a retirée) : la fenêtre se ferme, rien n'est noté.
            preparer(SaisieCardio(edition: nil, type: "", intensite: 2, duree: "", distance: "", jour: e.jour, note: ""), aujourdHui: aujourdHui)
            return .faite
        }
        var w = anciens[e.index].objet ?? [:]
        remplir(&w)
        if jour != e.jour {
            modifierJournee(e.jour) { j in
                var ws = j["workouts"]?.liste ?? []
                if ws.indices.contains(e.index) { ws.remove(at: e.index) }
                j["workouts"] = .liste(ws)
            }
            modifierJournee(jour) { j in j["workouts"] = .liste((j["workouts"]?.liste ?? []) + [.objet(w)]) }
        } else {
            modifierJournee(jour) { j in
                var ws = j["workouts"]?.liste ?? []
                if ws.indices.contains(e.index) { ws[e.index] = .objet(w) }
                j["workouts"] = .liste(ws)
            }
        }
        return .faite
    }

    /// Une séance supprimée, qu'on peut encore remettre.
    public struct AnnulationCardio: Equatable, Sendable {
        public let texte: String
        let jour: String
        let index: Int
        let retiree: JSONValeur
    }

    /// Supprime la séance qu'on modifie (`supprimerCardio`). Rend de quoi la remettre.
    @discardableResult
    public func supprimerCardio(_ s: SaisieCardio) -> AnnulationCardio? {
        guard let e = s.edition else { return nil }
        var retiree: JSONValeur?
        modifierJournee(e.jour) { j in
            var ws = j["workouts"]?.liste ?? []
            if ws.indices.contains(e.index) { retiree = ws.remove(at: e.index) }
            j["workouts"] = .liste(ws)
        }
        guard let r = retiree, r.estVraiJS else { return nil }
        retenirSeanceRetiree(r, jour: e.jour)
        return AnnulationCardio(texte: "Séance cardio supprimée", jour: e.jour, index: e.index, retiree: r)
    }

    /// Remet la séance qui vient d'être supprimée, à sa place.
    public func annuler(_ a: AnnulationCardio) {
        modifierJournee(a.jour) { j in
            var ws = j["workouts"]?.liste ?? []
            ws.insert(a.retiree, at: min(a.index, ws.count))
            j["workouts"] = .liste(ws)
        }
        retenirSeanceRetiree(a.retiree, jour: a.jour, remise: true)
    }
}
