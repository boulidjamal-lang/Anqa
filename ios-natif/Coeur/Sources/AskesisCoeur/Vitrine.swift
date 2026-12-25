import Foundation

/// La vitrine du profil : les chiffres, la grille de régularité, les badges (`niveauUtilisateur`, `regulariteHTML`,
/// `badgesUtilisateur`).
public struct Vitrine: Equatable, Sendable {
    /// Les trois chiffres en grand : séances, jours suivis, jours d'affilée.
    public struct Chiffres: Equatable, Sendable {
        public let seances: Int
        public let joursSuivis: Int
        public let dAffilee: Int
    }

    /// La grille de régularité : 20 semaines de 7 jours, du lundi au dimanche, chaque jour de 0 (rien de noté) à 3 (objectif atteint).
    public struct Regularite: Equatable, Sendable {
        /// Un jour de la grille : `niveau` (0 à 3), `vide` pour un jour à venir, `aujourdHui`.
        public struct Case: Equatable, Sendable {
            public let jour: String
            public let niveau: Int
            public let vide: Bool
            public let aujourdHui: Bool
        }
        public let cases: [Case]
        public let suivis: Int
        /// Les mois sous la grille (« sept. », « oct. »…), de quatre semaines en quatre semaines.
        public let mois: [String]
        public var titre: String { "Régularité" }
        public var resume: String { "\(suivis) jour\(suivis > 1 ? "s" : "") suivi\(suivis > 1 ? "s" : "") en 20 semaines" }
    }

    /// Un badge : gagné ou pas, son niveau (du bronze à la légende), la marche suivante.
    public struct Badge: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
        public let detail: String
        public let ok: Bool
        /// Le chiffre à afficher dans le médaillon (la série, le nombre de séances), ou vide.
        public let valeur: String
        public let explication: String
        /// Les seuils des niveaux (bronze, argent, or, platine, légende), s'il y en a.
        public let seuils: [Int]
        public let niveau: Int
        /// Ce qu'il reste : `v` sur `but`, avec son unité.
        public let progres: (v: Double, but: Double)?
        public let unite: String
        /// Les couleurs de la médaille (`#rrggbb`, du haut gauche au bas droit) des badges de saison et de victoire ; vide pour les autres.
        public var couleurs: [UInt32] = []

        public static func == (a: Badge, b: Badge) -> Bool {
            a.cle == b.cle && a.nom == b.nom && a.detail == b.detail && a.ok == b.ok && a.valeur == b.valeur && a.explication == b.explication
                && a.seuils == b.seuils && a.niveau == b.niveau && a.unite == b.unite && a.couleurs == b.couleurs && a.progres?.v == b.progres?.v && a.progres?.but == b.progres?.but
        }
    }

    public static let metaux = ["Bronze", "Argent", "Or", "Platine", "Légende"]
}

extension Calculs {
    static let niveauxBadges: [String: [Int]] = ["serie": [3, 7, 30, 100, 365], "seances": [10, 50, 100, 250, 500], "marathon": [42, 100, 250, 500, 1000], "gymbro": [1, 3, 5, 10, 25]]

    private func aNote(_ d: String) -> Bool {
        (journees[d]?["meals"]?.objet ?? [:]).values.contains { !($0.liste ?? []).isEmpty }
    }

    /// Les jours où au moins un repas est noté.
    func joursNotes() -> Int { journees.values.filter { ($0["meals"]?.objet ?? [:]).values.contains { !($0.liste ?? []).isEmpty } }.count }

    /// La plus longue série de jours notés d'affilée, depuis le premier (`meilleureSerie`).
    func meilleureSerie() -> Int {
        var meilleure = 0, cours = 0
        var prec: String?
        for d in journees.keys.filter(Assainir.estJour).sorted(by: MathJS.avant) {
            if !aNote(d) { cours = 0; prec = nil; continue }
            cours = prec != nil && Jours.decaler(prec!, 1) == d ? cours + 1 : 1
            prec = d
            meilleure = Swift.max(meilleure, cours)
        }
        return meilleure
    }

    public func chiffresVitrine() -> Vitrine.Chiffres {
        Vitrine.Chiffres(seances: seances.count, joursSuivis: joursNotes(), dAffilee: joursDAffilee())
    }

    /// La grille de régularité (`regulariteHTML`).
    public func regularite() -> Vitrine.Regularite {
        let auj = aujourdHui
        let lundi = Jours.decaler(auj, -(((Calculs.jourSemaine(auj) ?? 0) + 6) % 7))
        let debut = Jours.decaler(lundi, -19 * 7)
        var suivis = 0
        var cases: [Vitrine.Regularite.Case] = []
        for i in 0..<140 {
            let d = Jours.decaler(debut, i)
            if MathJS.avant(auj, d) { cases.append(.init(jour: d, niveau: 0, vide: true, aujourdHui: false)); continue }
            var n = 0
            if let jour = journees[d], jour.estObjetSimple, let meals = jour["meals"], meals.estObjetSimple {
                let kc = Calculs.repas.reduce(0.0) { a, m in
                    a + ((meals[m]?.liste).map { $0.reduce(0.0) { $0 + MathJS.nombre($1["kcal"], ou: 0) } } ?? 0)
                }
                if kc > 0 {
                    suivis += 1
                    let c = cibles(jour: d), cibleJour = c.cible
                    let cible = cibleJour != 0 && !cibleJour.isNaN ? cibleJour : 2000, r = kc / cible
                    n = (Regles.natives ? c.dansLaCible(mange: kc) : r >= 0.9 && r <= 1.1) ? 3 : r >= 0.6 ? 2 : 1
                }
            }
            cases.append(.init(jour: d, niveau: n, vide: false, aujourdHui: d == auj))
        }
        let mois = [0, 4, 8, 12, 16].map { s -> String in
            let (_, m, _) = Jours.civil(Jours.numero(Jours.decaler(debut, s * 7)) ?? 0)
            return Calculs.moisCourts[m - 1]
        }
        return Vitrine.Regularite(cases: cases, suivis: suivis, mois: mois)
    }

    /// `toLocaleDateString('fr-FR', { month: 'short' })`, sans le point.
    static let moisCourts = ["janv", "févr", "mars", "avr", "mai", "juin", "juil", "août", "sept", "oct", "nov", "déc"]

    /// Les badges (`badgesUtilisateur`). `gymbros` : les amis qui ont accepté l'invitation (0 tant que l'app n'a pas Gymbro).
    public func badges(carnet: Carnet, gymbros: Int = 0) -> [Vitrine.Badge] {
        let auj = aujourdHui, serie = joursDAffilee(), nbSeances = seances.count
        let sept = (0..<7).map { Jours.decaler(auj, -$0 - 1) }
        let dansCible = sept.filter { d in
            guard let j = journees[d], MathJS.vrai(j["meals"]) else { return false }
            let k = Calculs.totaux(j).kcal, c = cibles(jour: d), t = c.cible
            return k > 0 && (Regles.natives ? c.dansLaCible(mange: k) : abs(k - t) <= t * 0.1)
        }.count
        let hydrate = sept.filter { d in
            guard let j = journees[d] else { return false }
            return MathJS.nombre(j["eauMl"]) >= quotaEau(d)
        }.count
        let km = seancesCardio().reduce(0.0) { $0 + MathJS.nombre($1.w["distance"], ou: 0) }
        let depuis30 = Jours.decaler(auj, -30)
        func date(_ h: JSONValeur) -> String { MathJS.cle(h["date"]) }
        let recents = seances.filter { !MathJS.avant(date($0), depuis30) }, anciens = seances.filter { MathJS.avant(date($0), depuis30) }
        var ids: [JSONValeur] = []
        for h in recents { for e in Carnet.exercices(h) { let id = e["exerciceId"] ?? .nul; if !ids.contains(id) { ids.append(id) } } }
        let record = ids.contains { id in
            guard let b = carnet.meilleur(id, dans: recents), let a = carnet.meilleur(id, dans: anciens) else { return false }
            return b.valeur > a.valeur
        }
        let serieMax = Swift.max(serie, meilleureSerie()), pmax = palierMax()
        func niveaux(_ cle: String, _ v: Double, _ unite: String) -> (niveau: Int, seuils: [Int], unite: String, progres: (v: Double, but: Double)?) {
            let seuils = Calculs.niveauxBadges[cle] ?? [], niveau = seuils.filter { v >= Double($0) }.count
            return (niveau, seuils, unite, niveau >= seuils.count ? nil : (v, Double(seuils[niveau])))
        }
        func badge(_ cle: String, _ nom: String, _ detail: String, ok: Bool, valeur: String = "", explication: String, niveaux n: (niveau: Int, seuils: [Int], unite: String, progres: (v: Double, but: Double)?)? = nil,
                   progres: (v: Double, but: Double)? = nil, unite: String = "") -> Vitrine.Badge {
            Vitrine.Badge(cle: cle, nom: nom, detail: detail, ok: ok, valeur: valeur, explication: explication, seuils: n?.seuils ?? [], niveau: n?.niveau ?? 0,
                          progres: n.map { $0.progres } ?? progres, unite: n?.unite ?? unite)
        }
        // `nombreFr` de l'appli web : l'espace insécable ordinaire entre les milliers.
        let fr = { (x: Double) in JSONValeur.nombreFr(MathJS.arrondi(x), decimales: 0) }
        let jours = { (n: Int) in "\(n) jour\(n > 1 ? "s" : "")" }
        return [
            badge("serie", "Série", serie >= 3 ? "\(serie) jours" : serieMax >= 3 ? "Record : \(serieMax) jours" : "Note 3 jours d’affilée", ok: serieMax >= 3, valeur: serie >= 3 ? "\(serie)" : "",
                  explication: "Note tes repas plusieurs jours d’affilée. Le niveau suit ta meilleure série (\(jours(serieMax))) ; ta série en cours : \(jours(serie)).",
                  niveaux: niveaux("serie", Double(serieMax), "jours")),
            badge("seances", nbSeances >= 100 ? "Centurion" : "Séances", nbSeances >= 10 ? "\(nbSeances) au total" : "Objectif : 10 séances", ok: nbSeances >= 10, valeur: nbSeances >= 10 ? "\(nbSeances)" : "",
                  explication: "Chaque séance de musculation enregistrée compte, depuis ta toute première.", niveaux: niveaux("seances", Double(nbSeances), "séances")),
            badge("cible", "Pile poil", dansCible >= 5 ? "\(dansCible) j sur 7 dans la cible" : "5 jours sur 7 dans la cible", ok: dansCible >= 5,
                  explication: Regles.natives
                      ? "Sur les 7 derniers jours, 5 jours dans ta cible : au plus 10 % sous ton objectif calorique, \(cibles(jour: auj).margePourCent) % au-dessus. Il se garde en tenant le rythme."
                      : "Sur les 7 derniers jours, 5 jours à moins de 10 % de ton objectif calorique. Il se garde en tenant le rythme.", progres: (Double(dansCible), 5), unite: "jours dans la cible"),
            badge("record", "Record", record ? "Battu ce mois-ci" : "Bats une charge", ok: record,
                  explication: "Bats, dans les 30 derniers jours, ton meilleur 1RM estimé (la charge que tu pourrais soulever une fois) sur un exercice."),
            badge("eau", "Hydraté", hydrate >= 5 ? "\(hydrate) j sur 7" : "5 jours sur 7 d’eau", ok: hydrate >= 5, explication: "Atteins ton objectif d’eau 5 jours sur les 7 derniers.", progres: (Double(hydrate), 5), unite: "jours"),
            badge("marathon", "Marathon", km >= 42 ? "\(fr(km)) km cumulés" : "\(fr(km)) / 42 km", ok: km >= 42,
                  explication: "Les kilomètres de toutes tes séances de cardio (course, vélo, natation…), mis bout à bout.", niveaux: niveaux("marathon", km.rounded(.down), "km")),
            badge("gymbro", "En équipe", gymbros > 0 ? "\(gymbros) gymbro\(gymbros > 1 ? "s" : "")" : "Ajoute un gymbro", ok: gymbros > 0,
                  explication: "Tes gymbros : des amis qui ont accepté ton invitation. Vous voyez vos séances et votre saison.", niveaux: niveaux("gymbro", Double(gymbros), "gymbros")),
            badge("eclair", "Explosif", pmax >= 25 ? "Palier 25 atteint" : "Atteins le palier 25", ok: pmax >= 25,
                  explication: "Atteins le palier 25 du passe de saison, dans n’importe quelle saison.", progres: (Double(Swift.min(pmax, 25)), 25), unite: "paliers")
        ]
    }

    // MARK: Les badges de saison et de victoire

    /// Les couleurs d'une médaille de saison (`MEDAILLES_SAISON`).
    static let medaillesSaison: [String: [UInt32]] = [
        "bronze": [0xFCD34D, 0xB45309], "argent": [0xF8FAFC, 0x94A3B8], "or": [0xFEF08A, 0xF59E0B],
        "platine": [0xE0F2FE, 0x7DD3FC, 0xA78BFA], "legende": [0xFBBF24, 0xF43F5E, 0x8B5CF6]
    ]
    static let couleursVictoire: [UInt32] = [0xFDE68A, 0xF59E0B]

    /// Un badge de saison par saison où le palier 10 est atteint, au métal du plus haut badge gagné (`vitrineHTML`).
    public func badgesDeSaison(_ passe: PasseSaison? = nil, passees: [SaisonPassee]? = nil) -> [Vitrine.Badge] {
        let p = passe ?? passeSaison()
        let toutes = [(saison: p.saison, palier: p.palier, enCours: true)] + (passees ?? saisonsPassees()).map { (saison: $0.saison, palier: $0.palier, enCours: false) }
        return toutes.filter { $0.palier >= 10 }.compactMap { x in
            guard let r = PasseSaisonRegles.recompenses.last(where: { $0.sorte == .badge && $0.palier <= x.palier }) else { return nil }
            let s = x.saison
            return Vitrine.Badge(cle: "saison-" + s.id, nom: r.nom.replacingOccurrences(of: "Badge ", with: "") + " · " + s.nom,
                                 detail: (x.enCours ? "Saison en cours" : "Saison \(s.nom) \(s.annee)") + ", palier \(x.palier)", ok: true, valeur: "\(x.palier)",
                                 explication: "\(r.nom), gagné au palier \(r.palier) de la saison \(s.nom) \(s.annee)\(x.enCours ? " (en cours)" : "").",
                                 seuils: [], niveau: 0, progres: nil, unite: "", couleurs: Calculs.medaillesSaison[r.cle] ?? [])
        }
    }

    /// Un badge « Vainqueur » par défi gagné contre mes gymbros, les douze derniers, le plus récent d'abord (`vitrineHTML`).
    public func badgesDeVictoire() -> [Vitrine.Badge] {
        defisGagnes.suffix(12).reversed().map { v in
            Vitrine.Badge(cle: "victoire-" + v.id, nom: "Vainqueur", detail: v.exercice + " · " + DatesFr.courte(v.fin), ok: true, valeur: "1er",
                          explication: "Premier du défi entre gymbros sur \(v.exercice), terminé le \(DatesFr.apresLe(DatesFr.courte(v.fin))).", seuils: [], niveau: 0, progres: nil, unite: "",
                          couleurs: Calculs.couleursVictoire)
        }
    }
}
