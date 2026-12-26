import Foundation

/// Ce que le corps (le mannequin) montre : les muscles de la semaine, d'un programme, d'une séance.
extension Carnet {
    /// Un groupe musculaire et ce qu'il pèse (exercices d'un programme, séries d'une séance).
    public struct PoidsGroupe: Equatable, Sendable {
        public let groupe: String
        public let n: Double
    }

    /// Les groupes d'un programme et leur nombre d'exercices, dans l'ordre où ils apparaissent (`groupesProgramme`).
    public func poidsGroupes(_ programme: JSONValeur) -> [PoidsGroupe] {
        groupes(programme).map { PoidsGroupe(groupe: $0.groupe, n: Double($0.n)) }
    }

    /// Les séries de travail d'une séance par groupe (principal pour 1, secondaires pour ½), du plus au moins travaillé.
    public func seriesParGroupe(seance h: JSONValeur) -> [PoidsGroupe] {
        var acc = SeriesCumulees(), repere: [String: Double] = [:]
        ajouterSeriesParGroupe(&acc, Carnet.exercices(h), jour: MathJS.cle(h["date"]), repere: &repere, profil: profil)
        return acc.groupes.map { PoidsGroupe(groupe: $0.key, n: $0.value) }
            .sorted { $0.n != $1.n ? $0.n > $1.n : $0.groupe < $1.groupe }
    }

    /// Le corps de « Ta semaine » (`renderVitrineMuscu`) : chaque muscle dans la couleur de sa zone de la semaine, les
    /// séries et séances faites, ceux qui sont en zone idéale ou à travailler, les records du mois.
    public struct CorpsSemaine: Equatable, Sendable {
        /// « 7 – 13 déc. ».
        public let libelle: String
        /// La zone (« sous », « mv », « mev », « mav », « mrv ») de chaque muscle travaillé cette semaine.
        public let zones: [String: String]
        public let series: Int
        public let seances: Int
        /// Une série faite depuis lundi : « Ta semaine » passe devant la séance à faire. C'est la semaine du calendrier, même
        /// quand les chiffres portent sur les 7 derniers jours ; sinon la séance à faire ne serait presque jamais la première.
        public let commencee: Bool
        /// La semaine d'avant, pour une semaine encore vide.
        public let seriesPrecedentes: Int
        public let seancesPrecedentes: Int
        public let enZoneIdeale: Int
        public let aTravailler: Int
        public let records: Int
        /// Les noms autour du corps : les muscles les plus travaillés.
        public let planche: PlancheMuscles
    }

    public func corpsSemaine(aujourdHui auj: String) -> CorpsSemaine {
        // Dans l'app, « ta semaine » est celle qui finit aujourd'hui : le corps ne s'éteint plus le lundi.
        let natif = Regles.natives
        let lundi = natif ? Jours.decaler(auj, -6) : Calculs.lundiDe(auj), lundiPrecedent = Jours.decaler(lundi, -7)
        let cumul = natif ? series7Jours(auj).groupes : seriesSemaine(lundi: lundi).groupes
        var zones: [String: String] = [:]
        for (g, n) in cumul where n > 0 { if let cle = ZonesVolume.cle(g, n, profil: profil) { zones[g] = cle } }
        func date(_ h: JSONValeur) -> String { MathJS.cle(h["date"]) }
        func depuis(_ debut: String) -> [JSONValeur] { historique.filter { !MathJS.avant(date($0), debut) && !MathJS.avant(auj, date($0)) } }
        let cetteSemaine = depuis(lundi)
        let precedente = historique.filter { !MathJS.avant(date($0), lundiPrecedent) && MathJS.avant(date($0), lundi) }
        func series(_ l: [JSONValeur]) -> Int { l.reduce(0) { $0 + Calculs.seriesFaites($1) } }
        let toutes = ZonesVolume.defauts.keys.map { ZonesVolume.cle($0, cumul[$0] ?? 0, profil: profil) ?? "sous" }
        // Les records du mois : les exercices dont le meilleur 1RM estimé dépasse tout ce qui précède.
        let debutMois = String(auj.prefix(8)) + "01"
        let duMois = historique.filter { !MathJS.avant(date($0), debutMois) }
        let avant = historique.filter { MathJS.avant(date($0), debutMois) }
        var vus: [JSONValeur] = [], records = 0
        for h in duMois { for e in Carnet.exercices(h) { if let id = e["exerciceId"], !vus.contains(id) { vus.append(id) } } }
        for id in vus {
            if let b = meilleur(id, dans: duMois), (meilleur(id, dans: avant).map { b.valeur > $0.valeur } ?? true) { records += 1 }
        }
        return CorpsSemaine(libelle: natif ? "7 derniers jours" : Cardio.libelleSemaine(auj), zones: zones, series: series(cetteSemaine), seances: cetteSemaine.count,
                            commencee: series(depuis(Calculs.lundiDe(auj))) > 0,
                            seriesPrecedentes: series(precedente), seancesPrecedentes: precedente.count,
                            enZoneIdeale: toutes.filter { $0 == "mav" }.count, aTravailler: toutes.filter { $0 == "sous" || $0 == "mv" }.count, records: records,
                            planche: PlancheMuscles(cumul.filter { $0.value > 0 }.map { PoidsGroupe(groupe: $0.key, n: $0.value) }
                                .sorted { $0.n != $1.n ? $0.n > $1.n : $0.groupe < $1.groupe }, profil: profil, femme: profil["gender"] == .texte("f")))
    }
}

extension Mannequin {
    /// La part de la couleur « cible » dans celle d'un muscle de la séance, de 45 à 100 % selon ses séries (`couleursSeance`).
    public static func partCible(series n: Double) -> Int { Int(MathJS.arrondi(45 + 55 * min(1, n / 6))) }
}
