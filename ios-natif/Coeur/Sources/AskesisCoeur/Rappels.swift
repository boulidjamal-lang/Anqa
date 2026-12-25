import Foundation

/// Les notifications de l'app : ce qu'elle programme, et à quel moment (`majRappelsRepos`, `majRappelSeancePause`,
/// `majRappels` de l'appli web). Le cœur dit quoi programmer ; l'app l'envoie à l'iPhone (`CentreDeRappels`).
public enum Rappels {
    /// Une notification à programmer.
    public struct Prevu: Equatable, Sendable {
        /// Son numéro : le même numéro, reprogrammé, remplace la précédente ; annulé, elle disparaît.
        public var id: Int
        public var titre: String
        public var texte: String
        /// Le moment où elle sonne, en millisecondes depuis 1970.
        public var quand: Double
        /// Ce que l'app retrouve quand on touche la notification (`rappel`, `date`).
        public var extra: [String: String] = [:]
        /// Le son joué, quand ce n'est pas le son habituel.
        public var son: String?

        public init(id: Int, titre: String, texte: String, quand: Double, extra: [String: String] = [:], son: String? = nil) {
            self.id = id
            self.titre = titre
            self.texte = texte
            self.quand = quand
            self.extra = extra
            self.son = son
        }
    }

    /// Les notifications sont-elles permises pour l'app ? « Inconnue » : la question n'a pas encore été posée.
    public enum Autorisation: Equatable, Sendable {
        case inconnue, accordee, refusee
    }

    /// Que faire d'une notification quand iOS demande à l'app s'il faut la montrer (il ne le demande que s'il croit l'app devant).
    public enum Affichage: Equatable, Sendable {
        /// Rien : l'écran s'en charge lui-même, ou elle n'a pas sa place dans l'app.
        case tue
        /// Un bandeau et le son.
        case bandeau
        /// Comme app fermée : le bandeau, le son, et l'écran verrouillé la garde.
        case complete
    }

    /// App active, seule la fin d'un repos se montre, et seulement hors de la séance (dedans, l'écran sonne et vibre lui-même).
    /// Mais iOS demande aussi quand l'écran se verrouille au moment où le repos finit : l'app n'est plus active et ne sonnera
    /// pas. Elle répondait « rien », la séance étant à l'écran : le repos finissait en silence.
    public static func affichage(finDeRepos: Bool, appActive: Bool, seanceALEcran: Bool) -> Affichage {
        if !appActive { return .complete }
        return finDeRepos && !seanceALEcran ? .bandeau : .tue
    }

    /// Les numéros : un repos par exercice et par série (41 000 + 100 × exercice + série), la séance laissée en plan,
    /// et une plage par sorte de rappel du jour.
    public static let baseRepos = 41000
    public static let idPause = 42700
    /// L'essai des réglages musculation (« Essayer ») : une fin de repos pour rire, cinq secondes plus tard.
    public static let idEssai = 42701
    public static let sonFinDeRepos = "fin-repos.wav"
}

/// Ce que les Réglages de l'iPhone laissent passer pour Askēsis : ses notifications, et la séance en direct sur l'écran
/// verrouillé. L'app le relit à chaque retour ; ce qui est coupé se dit là où on l'attend (la séance, ses réglages, les rappels).
public struct EtatNotifications: Equatable, Sendable {
    public var autorisation: Rappels.Autorisation
    /// Les notifications se montrent sur l'écran verrouillé.
    public var ecranVerrouille: Bool
    public var son: Bool
    /// « Résumé programmé » : l'iPhone les garde pour plus tard au lieu de les montrer tout de suite.
    public var resume: Bool
    /// « Activités en direct » : la séance en cours sur l'écran verrouillé et dans la Dynamic Island.
    public var activites: Bool

    public init(autorisation: Rappels.Autorisation = .accordee, ecranVerrouille: Bool = true, son: Bool = true, resume: Bool = false, activites: Bool = true) {
        self.autorisation = autorisation
        self.ecranVerrouille = ecranVerrouille
        self.son = son
        self.resume = resume
        self.activites = activites
    }

    /// La fin d'un repos se voit et s'entend, écran verrouillé.
    public var reposOK: Bool { autorisation == .accordee && ecranVerrouille && son && !resume }

    /// Où en sont les fins de repos, en quelques mots (la page « Séance » des réglages musculation).
    public var texteRepos: String {
        switch autorisation {
        case .refusee: return "Coupées sur cet iPhone"
        case .inconnue: return "À autoriser"
        case .accordee:
            if !ecranVerrouille { return "Cachées sur l'écran verrouillé" }
            if resume { return "Retardées par le résumé programmé" }
            return son ? "Activées" : "Sans son"
        }
    }

    public var texteActivites: String { activites ? "Activée" : "Coupée sur cet iPhone" }

    /// Ce qu'il faut dire pendant une séance ; `nil` quand rien ne manque. (Pas encore demandé : l'iPhone pose la question au
    /// premier repos.)
    public var alerteSeance: String? {
        let repos: String?
        switch autorisation {
        case .refusee: repos = "Notifications coupées : rien ne sonnera à la fin de tes repos, écran verrouillé."
        case .inconnue: repos = nil
        case .accordee:
            if !ecranVerrouille { repos = "Tes fins de repos ne s'affichent pas sur l'écran verrouillé." }
            else if resume { repos = "Le résumé programmé de l'iPhone retarde tes fins de repos." }
            else { repos = son ? nil : "Tes fins de repos arrivent sans son." }
        }
        if activites { return repos }
        let direct = "Activités en direct coupées : ta séance ne s'affiche pas sur l'écran verrouillé."
        guard let repos else { return direct }
        return autorisation == .refusee ? "Notifications et activités en direct coupées : rien ne s'affichera sur l'écran verrouillé, ni la séance, ni la fin des repos." : repos + " " + direct
    }
}

/// Là où les notifications sont programmées (le centre de notifications de l'iPhone).
public protocol CentreDeRappels: Sendable {
    func autorisation() async -> Rappels.Autorisation
    /// Pose la question à la personne ; rend `true` si elle accepte.
    func demander() async -> Bool
    func annuler(_ ids: [Int]) async
    func programmer(_ rappels: [Rappels.Prevu]) async
}

extension Entrainement {
    /// Les fins de repos à programmer : une notification par repos en cours, qui sonne même écran verrouillé
    /// (`majRappelsReposMaintenant`). Pas pour un repos déjà signalé, ni qui finit dans moins de 2 secondes.
    public func rappelsDeRepos(maintenant t: Double) -> [Rappels.Prevu] {
        guard let s = seance else { return [] }
        var res: [Rappels.Prevu] = []
        for (clef, debut) in repos where !reposSignales.contains(clef) {
            guard let (ei, si) = Entrainement.position(clef), s.exercices.indices.contains(ei) else { continue }
            let fin = debut + reposCible(ei) * 1000
            if fin < t + 2000 { continue }
            // `libelleExercice(trouverExercice(id)) || exo.nom || 'Exercice suivant'` : un exercice inconnu s'appelle « Exercice ».
            let exo = s.exercices[ei]
            let complet = carnet.trouver(exo.exerciceId)?.nom ?? "Exercice"
            let nom = !complet.isEmpty ? complet : (MathJS.vrai(exo.champs["nom"]) ? exo.champs["nom"]!.chaineJS : "Exercice suivant")
            res.append(Rappels.Prevu(id: Rappels.baseRepos + ei * 100 + si, titre: "Repos terminé", texte: "\(nom) : à toi pour la série suivante.", quand: fin, son: Rappels.sonFinDeRepos))
        }
        return res.sorted { $0.id < $1.id }
    }

    /// Les repos encore à l'écran qui finissent à l'instant, ou qui viennent de finir : `rappelsDeRepos` ne les programme plus,
    /// mais leur notification déjà programmée doit sonner, app fermée ou sur un autre écran. (Un repos arrêté, lui, n'y est pas.)
    func reposQuiFinissent(maintenant t: Double) -> Set<Int> {
        guard let s = seance else { return [] }
        return Set(repos.compactMap { clef, debut in
            guard let (ei, si) = Entrainement.position(clef), s.exercices.indices.contains(ei), debut + reposCible(ei) * 1000 < t + 2000 else { return nil }
            return Rappels.baseRepos + ei * 100 + si
        })
    }

    /// La séance laissée en plan : une notification 30 minutes après la dernière action, à la minute près, pour ne pas
    /// découvrir le lendemain une séance encore ouverte (`majRappelSeancePauseMaintenant`).
    public func rappelDePause(maintenant t: Double) -> Rappels.Prevu? {
        guard let s = seance else { return nil }
        let derniere = MathJS.nombre(s.champs["derniereAction"], ou: 0)
        let quand = (((derniere != 0 ? derniere : t) + SeanceEnCours.inactiviteMs) / 60000).rounded(.up) * 60000
        guard quand > t else { return nil }
        return Rappels.Prevu(id: Rappels.idPause, titre: "Séance en pause", texte: "\(s.nom) : tu as fini ? Touche pour la terminer, seul ton temps d'entraînement est compté.", quand: quand, extra: ["rappel": "pause"])
    }
}

/// Les rappels du jour que la personne a choisis (`reglagesRappels`) : une sorte par ligne, allumée ou non, avec son heure.
public struct ReglagesRappels: Equatable, Sendable {
    public struct Reglage: Equatable, Sendable {
        public var on = false
        /// « 18:00 » ; `nil` pour les rappels qui suivent l'heure de la séance.
        public var heure: String?
    }

    /// Les sortes, dans l'ordre où l'écran les montre.
    public enum Sorte: String, CaseIterable, Sendable {
        case proteines, seance, avant, pesee, eau, serie, defi

        /// Le numéro de départ de la sorte : 7 numéros (un par jour) à partir de là.
        public var base: Int {
            switch self {
            case .proteines: return 42000
            case .seance: return 42100
            case .pesee: return 42200
            case .eau: return 42300
            case .avant: return 42400
            case .serie: return 42500
            case .defi: return 42600
            }
        }

        /// Son heure quand rien n'est choisi (la séance et l'avant-séance suivent l'heure de la séance).
        public var heureParDefaut: String? {
            switch self {
            case .proteines: return "18:00"
            case .pesee: return "08:00"
            case .eau: return "16:00"
            case .serie: return "20:30"
            case .defi: return "10:00"
            case .seance, .avant: return nil
            }
        }

        public var titre: String {
            switch self {
            case .proteines: return "Protéines"
            case .seance: return "Séance prévue"
            case .avant: return "Avant la séance"
            case .pesee: return "Pesée"
            case .eau: return "Hydratation"
            case .serie: return "Série en danger"
            case .defi: return "Défi de la semaine"
            }
        }

        public var precision: String {
            switch self {
            case .proteines: return "Si tu es en retard"
            case .seance: return "2 h après son heure, si pas faite"
            case .avant: return "1 h avant ton heure habituelle"
            case .pesee: return "Après 7 jours sans pesée"
            case .eau: return "Moins de la moitié bue"
            case .serie: return "Rien de noté ce jour-là"
            case .defi: return "Le week-end, s'il t'en manque peu"
            }
        }
    }

    /// Les jours programmés d'avance.
    public static let jours = 7
    /// Au moins 3 jours de suite pour que « ta série s'arrête » ait un sens.
    public static let serieMin = 3

    public var reglages: [Sorte: Reglage] = [:]

    public init() {
        for s in Sorte.allCases { reglages[s] = Reglage(on: false, heure: s.heureParDefaut) }
    }

    /// Relit les réglages gardés ; une heure qui n'est pas « hh:mm » redevient celle par défaut.
    public init(json: JSONValeur?) {
        self.init()
        for s in Sorte.allCases {
            let x = json?[s.rawValue]
            let heure = x?["heure"]?.texte
            let valide = heure.flatMap { h in h.count == 5 && h.utf8.enumerated().allSatisfy { i, c in i == 2 ? c == 58 : (48...57).contains(c) } ? h : nil }
            reglages[s] = Reglage(on: MathJS.vrai(x?["on"]), heure: valide ?? s.heureParDefaut)
        }
    }

    public var json: JSONValeur {
        var o: [String: JSONValeur] = [:]
        for s in Sorte.allCases {
            let r = reglages[s] ?? Reglage()
            var x: [String: JSONValeur] = ["on": .bool(r.on)]
            if let h = r.heure { x["heure"] = .texte(h) }
            o[s.rawValue] = .objet(x)
        }
        return .objet(o)
    }

    public subscript(_ s: Sorte) -> Reglage {
        get { reglages[s] ?? Reglage() }
        set { reglages[s] = newValue }
    }

    public var unAllume: Bool { reglages.values.contains { $0.on } }
}

extension Calculs {
    /// Les rappels à programmer pour les 7 prochains jours (`rappelsPrevus`) : protéines et eau en retard, séance prévue
    /// (une heure avant, puis si elle n'est pas faite), pesée après une semaine, série de jours notés en danger.
    /// Leur texte vient de ce qui est noté à cet instant.
    ///
    /// - Parameters:
    ///   - ancrePesee: le jour retenu pour la prochaine pesée, gardé d'un calcul à l'autre : ouvrir l'appli chaque jour sans
    ///     se peser ne le décale pas (sinon, un rappel par jour).
    ///   - enSeance: une séance est déjà en cours : rien à rappeler pour aujourd'hui.
    /// - Returns: les rappels, du plus proche au plus lointain, et le jour de pesée à retenir.
    public func rappelsPrevus(maintenant: Double, reglages r: ReglagesRappels, ancrePesee: String?, enSeance: Bool = false) -> (rappels: [Rappels.Prevu], ancrePesee: String?) {
        let apres = maintenant + 60000
        var res: [Rappels.Prevu] = []
        func fr(_ n: Double) -> String { Carnet.milliersFr(MathJS.arrondi(n)) }
        func litres(_ n: Double) -> String { JSONValeur.chaineJS(MathJS.arrondi(n / 100) / 10).replacingOccurrences(of: ".", with: ",") }
        /// `new Date(jour + 'T' + hh:mm + ':00')`, à l'heure de l'appareil.
        func a(_ jour: String, _ hhmm: String) -> Double? {
            let p = jour.split(separator: "-").compactMap { Int($0) }, h = hhmm.split(separator: ":").compactMap { Int($0) }
            guard p.count == 3, h.count == 2, h[0] < 24, h[1] < 60 else { return nil }
            return instant(annee: p[0], mois: p[1], jour: p[2], heure: h[0], minute: h[1])
        }
        func ajouter(_ sorte: ReglagesRappels.Sorte, _ k: Int, _ at: Double?, _ titre: String, _ texte: String, _ date: String) {
            guard let at, at > apres else { return }
            res.append(Rappels.Prevu(id: sorte.base + k, titre: titre, texte: texte, quand: at, extra: ["rappel": sorte.rawValue, "date": date]))
        }

        for k in 0..<ReglagesRappels.jours {
            let d = Jours.decaler(aujourdHui, k), j: JSONValeur? = journees[d]
            var prot: (p: Double, manque: Double, cible: Double)?, eau: (bu: Double, quota: Double)?
            if r[.proteines].on {
                let t = cibles(jour: d), p = Calculs.totaux(j).proteines, manque = MathJS.arrondi(t.proteines - p)
                if manque > MathJS.max(20, t.proteines * 0.15) { prot = (p, manque, t.proteines) }
            }
            if r[.eau].on {
                let bu = MathJS.nombre(j?["eauMl"], ou: 0), quota = quotaEau(d)
                if bu < quota * 0.5 { eau = (bu, quota) }
            }
            // En retard sur les deux le même jour : un seul message, à la plus tardive des deux heures.
            let hp = r[.proteines].heure ?? "", he = r[.eau].heure ?? ""
            if let prot, let eau {
                let reste = litres(eau.quota - eau.bu)
                ajouter(.proteines, k, a(d, hp > he ? hp : he), "Protéines et eau",
                        prot.p > 0 ? "Il te manque \(fr(prot.manque)) g de protéines et \(reste) L d'eau aujourd'hui."
                                   : "Rien de noté aujourd'hui : il te reste \(fr(prot.cible)) g de protéines et \(reste) L d'eau.", d)
            } else if let prot {
                ajouter(.proteines, k, a(d, hp), "Protéines",
                        prot.p > 0 ? "Il te manque \(fr(prot.manque)) g de protéines aujourd'hui." : "Rien de noté aujourd'hui : ton objectif est de \(fr(prot.cible)) g de protéines.", d)
            } else if let eau {
                ajouter(.eau, k, a(d, he), "Hydratation", "Tu en es à \(litres(eau.bu)) L sur \(litres(eau.quota)) L : pense à boire.", d)
            }
        }

        if r[.seance].on || r[.avant].on {
            for s in prochainesSeances(ReglagesRappels.jours) {
                let k = (Jours.numero(s.date) ?? 0) - (Jours.numero(aujourdHui) ?? 0), connue = s.heure != nil, heure = s.heure ?? 19
                // Déjà en train de s'entraîner : rien à rappeler pour aujourd'hui.
                if k == 0 && enSeance { continue }
                func aHeure(_ hh: Double) -> Double? {
                    let p = s.date.split(separator: "-").compactMap { Int($0) }
                    guard p.count == 3 else { return nil }
                    return instant(annee: p[0], mois: p[1], jour: p[2], heure: Int(hh.rounded(.down)), minute: Int(MathJS.arrondi((hh.truncatingRemainder(dividingBy: 1)) * 60)))
                }
                // `s.nom` : le nom du programme prévu, sinon « Séance ».
                let nom = s.aProgramme ? (s.programmeNom?.chaineJS ?? "") : "Séance"
                // Une heure avant ton heure habituelle (19 h si elle n'est pas connue : alors 18 h).
                if r[.avant].on {
                    ajouter(.avant, k, aHeure(MathJS.max(6, heure - 1)), "Séance " + nom,
                            "\(connue ? "Dans 1 h, comme d'habitude" : "Prévue aujourd'hui") : environ \(fr(s.duree)) min, \(Carnet.accord(s.series, "série")).", s.date)
                }
                if r[.seance].on {
                    ajouter(.seance, k, aHeure(MathJS.min(21.5, heure + 2)), "Séance " + nom, "Pas encore faite. Pas aujourd'hui ? Retire-la pour ajuster ton objectif.", s.date)
                }
            }
        }

        if r[.serie].on {
            // Jours d'affilée avec un repas noté (comme la série de Progrès). Le rappel vaut pour le premier jour pas encore
            // noté : aujourd'hui, ou demain si aujourd'hui l'est déjà.
            func notee(_ d: String) -> Bool { journees[d]?.objet != nil && journees[d]?["meals"]?.objet != nil && Calculs.totaux(journees[d]).kcal > 0 }
            let k = notee(aujourdHui) ? 1 : 0
            var n = 0, d = Jours.decaler(aujourdHui, k - 1)
            while n < 3650 && notee(d) {
                n += 1
                d = Jours.decaler(d, -1)
            }
            if n >= ReglagesRappels.serieMin {
                let jour = Jours.decaler(aujourdHui, k)
                ajouter(.serie, k, a(jour, r[.serie].heure ?? ""), "Ta série de \(fr(Double(n))) jours s'arrête ce soir", "Rien de noté aujourd'hui : note un repas avant minuit pour la garder.", jour)
            }
        }

        if r[.defi].on {
            // Le week-end, un défi de la semaine encore faisable et à 1 ou 2 du but.
            let defis = (passeSaison().semaine ?? []).filter { !$0.ok }
            let dimanche = Jours.decaler(Calculs.lundiDe(aujourdHui), 6)
            let noms: [String: (String, String)] = ["muscu": ("séance de muscu", "séances de muscu"), "cardio": ("séance de cardio", "séances de cardio"),
                                                    "journees": ("journée notée", "journées notées"), "eau": ("jour d'eau atteint", "jours d'eau atteints"), "pesee": ("pesée", "pesées")]
            var k = 0
            while k < ReglagesRappels.jours && !MathJS.avant(dimanche, Jours.decaler(aujourdHui, k)) {
                defer { k += 1 }
                let d = Jours.decaler(aujourdHui, k), w = Calculs.jourSemaine(d) ?? 1
                if w != 6 && w != 0 { continue }
                let restants = (Jours.numero(dimanche) ?? 0) - (Jours.numero(d) ?? 0) + 1
                var proches: [(i: Int, x: DefiSemaine, manque: Int)] = []
                for (i, x) in defis.enumerated() {
                    let manque = x.but - x.fait, double = x.cle == "muscu" || x.cle == "cardio"
                    if noms[x.cle] != nil && manque <= 2 && manque <= restants * (double ? 2 : 1) { proches.append((i, x, manque)) }
                }
                // Les plus proches du but d'abord ; à égalité, l'ordre des défis (le tri de JavaScript est stable).
                proches.sort { $0.manque != $1.manque ? $0.manque < $1.manque : $0.i < $1.i }
                guard let o = proches.first else { continue }
                var texte = "Plus que \(o.manque) \(o.manque > 1 ? noms[o.x.cle]!.1 : noms[o.x.cle]!.0) pour réussir « \(o.x.nom) » : +\(PasseSaisonRegles.gainDefiSemaine) XP."
                if proches.count > 1 { texte += " " + (proches.count > 2 ? "\(proches.count - 1) autres défis sont" : "Un autre défi est") + " à ta portée." }
                texte += w == 0 ? " Fin ce soir." : " Fin dimanche soir."
                ajouter(.defi, k, a(d, r[.defi].heure ?? ""), "Défi de la semaine", texte, d)
            }
        }

        var ancre = ancrePesee
        if r[.pesee].on {
            // Le premier matin possible à 7 jours ou plus de la dernière pesée, puis chaque semaine.
            var derniere = ""
            for (d, j) in journees where !MathJS.avant(aujourdHui, d) && MathJS.avant(derniere, d) && MathJS.nombre(j["weight"], ou: 0) > 0 { derniere = d }
            var d: String
            if let an = ancre, !an.isEmpty, derniere.isEmpty || !MathJS.avant(an, Jours.decaler(derniere, 7)) { d = an } else { ancre = nil; d = "" }
            if ancre == nil { d = !derniere.isEmpty && MathJS.avant(aujourdHui, Jours.decaler(derniere, 7)) ? Jours.decaler(derniere, 7) : aujourdHui }
            let heure = r[.pesee].heure ?? ""
            while let t = a(d, heure), t <= apres { d = Jours.decaler(d, ancre != nil && d == ancre ? 7 : 1) }
            ancre = d
            var jour = d
            while (Jours.numero(jour) ?? 0) - (Jours.numero(aujourdHui) ?? 0) < ReglagesRappels.jours {
                let ecart = derniere.isEmpty ? nil : (Jours.numero(jour) ?? 0) - (Jours.numero(derniere) ?? 0)
                ajouter(.pesee, (Jours.numero(jour) ?? 0) - (Jours.numero(aujourdHui) ?? 0), a(jour, heure), "Pesée",
                        ecart.map { "Dernière pesée il y a \($0) jours : pèse-toi ce matin, à jeun." } ?? "Pèse-toi ce matin, à jeun : ton objectif sera plus juste.", jour)
                jour = Jours.decaler(jour, 7)
            }
        }
        // Du plus proche au plus lointain ; à la même minute, l'ordre où ils ont été ajoutés.
        let ordonnes = res.enumerated().sorted { $0.element.quand != $1.element.quand ? $0.element.quand < $1.element.quand : $0.offset < $1.offset }.map(\.element)
        return (ordonnes, ancre)
    }

    /// Un instant à l'heure de l'appareil (jour, heure et minute écrits comme un humain : `new Date(a, m - 1, j, h, min)`).
    func instant(annee: Int, mois: Int, jour: Int, heure: Int, minute: Int) -> Double? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuseau
        var c = DateComponents()
        c.year = annee; c.month = mois; c.day = jour; c.hour = heure; c.minute = minute; c.second = 0
        return cal.date(from: c).map { $0.timeIntervalSince1970 * 1000 }
    }
}
