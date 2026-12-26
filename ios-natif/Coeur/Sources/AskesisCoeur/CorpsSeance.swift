import Foundation

/// Le corps de la séance en cours (`renderCorpsSession`) : chaque muscle dans la couleur de sa zone de la semaine — séance en cours
/// comprise —, le nom des muscles de la séance autour (`PlancheMuscles`), leurs séries et leur zone en toutes lettres dans une liste,
/// et une alerte quand un muscle dépasse dix séries dans la séance.
extension Entrainement {
    /// Au-delà, chaque série supplémentaire d'un muscle dans une même séance rapporte peu (`SERIES_MAX_SEANCE`).
    public static let seriesMaxSeance = 10.0

    public struct CorpsEnCours: Equatable, Sendable {
        /// Où en est un muscle.
        public struct Cadran: Equatable, Sendable, Identifiable {
            public var id: String { groupe }
            public let groupe: String
            public let nom: String
            /// Ses séries de la semaine (séance en cours comprise) et celles d'aujourd'hui dans cette séance.
            public let semaine: Double
            public let aujourdHui: Double
            /// Sa zone (« sous », « mv », « mev », « mav », « mrv »), et son nom court (« Zone idéale »).
            public let zone: String
            public let zoneCourt: String
            /// Un muscle qui travaille aussi, sans être le principal d'un exercice.
            public let secondaire: Bool
            /// Les bornes de ses zones : entretien, progression, idéale, trop, et un peu au-delà.
            public let mv: Double, mev: Double, mav: Double, mrv: Double, fin: Double
            /// « 12 », « 7,5 ».
            public let texteSemaine: String
            /// « +3 auj. », ou vide.
            public let texteAujourdHui: String
            /// « Pectoraux · Zone idéale · 12 séries cette semaine dont 3 aujourd'hui. Parfait : encore 10 séries… ».
            public let detail: String
            /// « Ça progresse : encore 4 séries pour la zone idéale. »
            public let phrase: String
        }

        /// Les muscles travaillés cette semaine, du plus au moins travaillé : leurs séries.
        public let semaine: [Carnet.PoidsGroupe]
        /// La zone de chaque muscle travaillé cette semaine, pour colorer le corps.
        public let zones: [String: String]
        /// Les muscles de la séance, les principaux d'abord.
        public let cadrans: [Cadran]
        /// Les autres muscles travaillés cette semaine.
        public let autres: [Cadran]
        /// Les noms autour du corps : les muscles de la séance.
        public let planche: PlancheMuscles
        /// « Pectoraux (12) : plus de 10 séries dans cette séance. Au-delà, chaque série rapporte peu : répartis-les sur la semaine. »
        public let alerte: String?
    }

    public func corpsEnCours() -> CorpsEnCours? {
        guard let s = seance else { return nil }
        let carnet = self.carnet, auj = depot.aujourdHui()
        let exos = Carnet.exercices(s.json)
        let natif = Regles.natives
        var semaine = natif ? carnet.series7Jours(auj) : carnet.seriesSemaine(lundi: Calculs.lundiDe(auj))
        var repere: [String: Double] = [:]
        carnet.ajouterSeriesParGroupe(&semaine, exos, jour: auj, repere: &repere, profil: carnet.profil)
        var seance = Carnet.SeriesCumulees()
        repere = [:]
        carnet.ajouterSeriesParGroupe(&seance, exos, jour: auj, repere: &repere, profil: carnet.profil)

        // Les muscles principaux des exercices, puis leurs muscles secondaires qui ne sont le principal d'aucun exercice.
        var principaux: [String] = [], secondaires: [String] = []
        for e in exos {
            if let exo = carnet.trouver(e["exerciceId"]), ZonesVolume.seuils(exo.groupe, profil: carnet.profil) != nil, !principaux.contains(exo.groupe) { principaux.append(exo.groupe) }
        }
        for e in exos {
            for g in carnet.trouver(e["exerciceId"])?.secondaires ?? [] where ZonesVolume.seuils(g, profil: carnet.profil) != nil && !principaux.contains(g) && !secondaires.contains(g) { secondaires.append(g) }
        }
        // Chaque groupe trié par séries de la semaine, du plus au moins travaillé (à égalité, l'ordre des exercices de la séance).
        func trier(_ l: [String]) -> [String] {
            l.enumerated().sorted { a, b in
                let x = semaine.groupes[a.element] ?? 0, y = semaine.groupes[b.element] ?? 0
                return x != y ? x > y : a.offset < b.offset
            }.map(\.element)
        }
        principaux = trier(principaux); secondaires = trier(secondaires)

        func cadran(_ g: String, secondaire: Bool) -> CorpsEnCours.Cadran? {
            guard let z = ZonesVolume.seuils(g, profil: carnet.profil) else { return nil }
            let v = semaine.groupes[g] ?? 0, a = seance.groupes[g] ?? 0
            let cle = ZonesVolume.cle(g, v, profil: carnet.profil) ?? "sous"
            let court = ZonesVolume.infos[cle]?.court ?? ""
            let detail = "\(Bibliotheque.nomGroupe(g)) · \(court) · \(ZonesVolume.formatSeries(v)) série\(ZonesVolume.pluriel(v)) \(natif ? "en 7 jours" : "cette semaine")"
                + (a > 0 ? " dont \(ZonesVolume.formatSeries(a)) aujourd'hui" : "") + ". " + ZonesVolume.phrase(z, v) + "."
            return CorpsEnCours.Cadran(groupe: g, nom: Bibliotheque.nomGroupe(g), semaine: v, aujourdHui: a, zone: cle, zoneCourt: court, secondaire: secondaire,
                                       mv: z.mv, mev: z.mev, mav: z.mav, mrv: z.mrv, fin: z.mrv + 4, texteSemaine: ZonesVolume.formatSeries(v),
                                       texteAujourdHui: a > 0 ? "+\(ZonesVolume.formatSeries(a)) auj." : "", detail: detail, phrase: ZonesVolume.phrase(z, v) + ".")
        }
        let cadrans = principaux.compactMap { cadran($0, secondaire: false) } + secondaires.compactMap { cadran($0, secondaire: true) }

        let tropCharges = seance.groupes.filter { $0.value > Entrainement.seriesMaxSeance }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        let alerte = tropCharges.isEmpty ? nil
            : tropCharges.map { "\(Bibliotheque.nomGroupe($0.key)) (\(ZonesVolume.formatSeries($0.value)))" }.joined(separator: ", ")
            + " : plus de \(JSONValeur.chaineJS(Entrainement.seriesMaxSeance)) séries dans cette séance. Au-delà, chaque série rapporte peu : répartis-les sur la semaine."
        let travailles = semaine.groupes.filter { $0.value > 0 }.map { Carnet.PoidsGroupe(groupe: $0.key, n: $0.value) }
            .sorted { $0.n != $1.n ? $0.n > $1.n : $0.groupe < $1.groupe }
        var zones: [String: String] = [:]
        for t in travailles { if let cle = ZonesVolume.cle(t.groupe, t.n, profil: carnet.profil) { zones[t.groupe] = cle } }
        let dansLaSeance = Set(cadrans.map(\.groupe))
        let autres = travailles.filter { !dansLaSeance.contains($0.groupe) }.compactMap { cadran($0.groupe, secondaire: true) }
        // Autour du corps : les muscles principaux de la séance ; à moins de quatre, ceux qui travaillent aussi les rejoignent ; une
        // séance encore vide montre ceux de la semaine.
        var nommes = Array(cadrans.filter { !$0.secondaire } + cadrans.filter(\.secondaire).prefix(max(0, 4 - principaux.count)))
        if nommes.isEmpty { nommes = autres }
        let planche = PlancheMuscles(nommes.map { Carnet.PoidsGroupe(groupe: $0.groupe, n: $0.semaine) }, autres: cadrans.count + autres.count - nommes.count,
                                     profil: carnet.profil, femme: carnet.profil["gender"] == .texte("f"))
        return CorpsEnCours(semaine: travailles, zones: zones, cadrans: cadrans, autres: autres, planche: planche, alerte: alerte)
    }
}
