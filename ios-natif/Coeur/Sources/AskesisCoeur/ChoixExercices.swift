import Foundation

/// La bibliothèque telle qu'on y choisit un exercice (`rendrePickerExercices`) : la recherche, le muscle, le matériel,
/// « tous » ou « déjà pratiqués » — dans l'ordre de l'appli web.
extension Carnet {
    public struct ChoixExercices: Equatable, Sendable {
        public struct Ligne: Equatable, Sendable, Identifiable {
            public let id: String
            public let nom: String
            /// Le muscle principal, puis les secondaires : « Pectoraux Épaules, Triceps ».
            public let principal: String
            public let secondaires: String
            /// « Barre · dernière fois hier ».
            public let sousTitre: String
            public let groupe: String
            public let perso: Bool
            /// Le niveau de force atteint sur cet exercice (« Intermédiaire ») et son rang (0 : Débutant … 4 : Élite),
            /// à côté de son nom ; rien sans repère, sans série, ou en dessous du premier seuil.
            public var niveau: Niveau?
            /// Dans l'onglet « Niveau » : où la personne se situe sur cet exercice.
            public var jauge: Jauge?
            public var muscles: String { secondaires.isEmpty ? principal : principal + " " + secondaires }

            public struct Niveau: Equatable, Sendable {
                public let nom: String
                public let rang: Int
            }

            public struct Jauge: Equatable, Sendable {
                /// La part remplie de la jauge (0 à 100) et le rang de sa couleur ; rien tant qu'aucune série ne compte.
                public let position: Double?
                public let rang: Int
                /// « Intermédiaire · plus fort que ~52 % », « Pas encore pratiqué : ouvre la fiche pour voir les repères ».
                public let texte: String
            }
        }

        /// Les onglets de la bibliothèque : tout le catalogue, seulement les exercices déjà pratiqués, ou seulement
        /// ceux qui ont une jauge de niveau de force (du plus fort au plus faible niveau atteint).
        public enum Onglet: String, Sendable, CaseIterable, Identifiable {
            case tous, pratiques, niveau
            public var id: String { rawValue }
            public var nom: String {
                switch self {
                case .tous: return "Tous"
                case .pratiques: return "Pratiqués"
                case .niveau: return "Niveau"
                }
            }
        }

        /// « 12 exercices · 31 en muscle secondaire ».
        public let compte: String
        /// Les exercices dont le muscle choisi est le muscle principal (ou tous, sans muscle choisi).
        public let principaux: [Ligne]
        /// Ceux où il n'est que secondaire (les rowings pour les biceps), sous leur titre.
        public let secondaires: [Ligne]
        /// « Travaillent aussi les biceps ».
        public let titreSecondaires: String
        /// Ce qu'il faut dire quand rien ne correspond.
        public let vide: String?
    }

    /// La coiffe des rotateurs travaille d'abord dans les rotations de l'épaule (`coiffeExercice`).
    static func coiffe(_ exo: Exercice) -> Bool {
        guard exo.groupe == "epaules" else { return false }
        let noms = [" " + exo.cle + " ", " " + exo.cleEn + " "]
        return noms.contains { n in ["rotation interne", "internal rotation", "rotation externe", "external rotation", "rotation cubaine", "cuban rotation"].contains { n.contains($0) } }
    }

    /// Les muscles de la coiffe qui travaillent d'abord (`coiffeExercice`) : « sous-scapulaire » en rotation interne,
    /// « sous-épineux et petit rond » en rotation externe (la rotation cubaine en est une).
    static func texteCoiffe(_ exo: Exercice) -> String? {
        guard exo.groupe == "epaules" else { return nil }
        let noms = [" " + exo.cle + " ", " " + exo.cleEn + " "]
        if noms.contains(where: { n in ["rotation interne", "internal rotation"].contains { n.contains($0) } }) { return "sous-scapulaire" }
        if noms.contains(where: { n in ["rotation externe", "external rotation", "rotation cubaine", "cuban rotation"].contains { n.contains($0) } }) { return "sous-épineux et petit rond" }
        return nil
    }

    /// La dernière séance de chaque exercice (au moins une série cochée), en un passage sur l'historique.
    func dernieresDates() -> [String: JSONValeur] {
        var dates: [String: JSONValeur] = [:]
        for h in historique {
            for x in Carnet.exercices(h) {
                guard let id = x["exerciceId"]?.texte, dates[id] == nil, Carnet.series(x).contains(where: Carnet.fait) else { continue }
                dates[id] = h["date"] ?? .nul
            }
        }
        return dates
    }

    func ligne(_ e: Exercice, dates: [String: JSONValeur], aujourdHui: String) -> ChoixExercices.Ligne {
        var principal = Bibliotheque.nomsGroupes[e.groupe] ?? ""
        if !principal.isEmpty && Carnet.coiffe(e) { principal += " (coiffe des rotateurs)" }
        let secondaires = e.secondaires.filter { $0 != e.groupe }.compactMap { Bibliotheque.nomsGroupes[$0] }.joined(separator: ", ")
        var sousTitre = Bibliotheque.nomMateriel(e.materiel)
        if let d = dates[e.id] {
            var quand = DatesFr.proche(d.texte ?? MathJS.cle(d), aujourdHui: aujourdHui)
            if quand == "Hier" || quand == "Aujourd'hui" { quand = quand.lowercased() }
            sousTitre += " · dernière fois " + quand
        }
        return ChoixExercices.Ligne(id: e.id, nom: e.nom, principal: principal, secondaires: secondaires, sousTitre: sousTitre, groupe: e.groupe, perso: e.perso)
    }

    public func choix(recherche: String = "", groupe: String = "", materiel: String = "", pratiques: Bool = false, aujourdHui: String) -> ChoixExercices {
        choix(recherche: recherche, groupe: groupe, materiel: materiel, onglet: pratiques ? .pratiques : .tous, aujourdHui: aujourdHui, poidsCorps: 70)
    }

    /// - Parameters:
    ///   - groupe: un groupe musculaire, ou « » pour tous. Ses exercices viennent d'abord, puis ceux où il n'est que secondaire.
    ///   - materiel: un matériel, ou « » pour tout.
    ///   - onglet: tous les exercices, seulement ceux déjà pratiqués (au moins une série cochée), ou ceux qui ont un niveau de force.
    ///   - poidsCorps: le dernier poids connu de la personne (les niveaux de force s'y rapportent).
    public func choix(recherche: String = "", groupe: String = "", materiel: String = "", onglet: ChoixExercices.Onglet, aujourdHui: String, poidsCorps: Double) -> ChoixExercices {
        let q = Calculs.normaliserRecherche(.texte(recherche))
        let dates = dernieresDates()
        let niveaux = niveauxDeForce(poidsCorps: poidsCorps)
        func secondaire(_ e: Exercice) -> Bool { !groupe.isEmpty && e.groupe != groupe && e.secondaires.contains(groupe) }
        func direct(_ e: Exercice) -> Bool { e.cle.contains(q) || (!e.nomEn.isEmpty && e.cleEn.contains(q)) }
        // L'app cherche aussi mot à mot, après ceux-là : « presse à pec » trouve « Presse pectorale à la machine ».
        let mots: [Substring] = Regles.natives ? q.split(separator: " ").filter { $0.count > 1 } : []
        func motAMot(_ cle: String) -> Bool { let m: [Substring] = cle.split(separator: " "); return mots.allSatisfy { x in m.contains { $0.hasPrefix(x) } } }
        var liste = biblio.exercices.filter { e in
            if onglet != .tous && dates[e.id] == nil { return false }
            if onglet == .niveau && niveaux[e.id] == nil { return false }
            if !groupe.isEmpty && e.groupe != groupe && !secondaire(e) { return false }
            if !materiel.isEmpty && e.materiel != materiel { return false }
            if !q.isEmpty && !direct(e) && !(mots.count > 1 && (motAMot(e.cle) || motAMot(e.cleEn))) { return false }
            return true
        }
        if onglet == .niveau {
            // Du plus fort au plus faible niveau atteint ; à niveau égal, l'ordre de la bibliothèque.
            func position(_ e: Exercice) -> Double { niveaux[e.id]?.position.flatMap { $0 == 0 || $0.isNaN ? nil : $0 } ?? -1 }
            liste = liste.enumerated().sorted { a, b in position(a.element) != position(b.element) ? position(a.element) > position(b.element) : a.offset < b.offset }.map(\.element)
        } else if onglet == .tous {
            // Les noms qui commencent par la recherche, puis ceux qui la contiennent, puis ceux trouvés mot à mot ; à chaque fois les grands classiques d'abord, puis l'ordre alphabétique.
            let cles: [(debut: Int, phare: Int, ordre: Double)] = liste.map { e in
                (!q.isEmpty && e.cle.hasPrefix(q) ? 0 : q.isEmpty || direct(e) ? 1 : 2, Bibliotheque.phares[e.id] ?? Bibliotheque.phares.count, e.ordre)
            }
            liste = liste.indices.sorted { a, b in
                if cles[a].debut != cles[b].debut { return cles[a].debut < cles[b].debut }
                if cles[a].phare != cles[b].phare { return cles[a].phare < cles[b].phare }
                if cles[a].ordre != cles[b].ordre { return cles[a].ordre < cles[b].ordre }
                return a < b
            }.map { liste[$0] }
        }
        /// Une ligne, avec ce qu'elle dit du niveau de force : la jauge dans l'onglet « Niveau », le niveau atteint ailleurs.
        func ligne(_ e: Exercice) -> ChoixExercices.Ligne {
            var l = self.ligne(e, dates: dates, aujourdHui: aujourdHui)
            guard let n = niveaux[e.id] else { return l }
            if onglet == .niveau {
                if n.best != nil, let position = n.position, let centile = n.centile {
                    l.jauge = ChoixExercices.Ligne.Jauge(position: position, rang: max(0, n.rang ?? 0), texte: "\(n.nom ?? "") · plus fort que ~\(JSONValeur.chaineJS(centile)) %")
                } else {
                    l.jauge = ChoixExercices.Ligne.Jauge(position: nil, rang: 0, texte: "Pas encore pratiqué : ouvre la fiche pour voir les repères")
                }
            } else if n.best != nil, let rang = n.rang, rang >= 0 {
                l.niveau = ChoixExercices.Ligne.Niveau(nom: n.nom ?? "", rang: rang)
            }
            return l
        }
        let principaux = liste.filter { !secondaire($0) }, secondaires = liste.filter(secondaire)
        let compte = [!principaux.isEmpty || secondaires.isEmpty ? Carnet.accord(Double(principaux.count), "exercice") : "", secondaires.isEmpty ? "" : "\(secondaires.count) en muscle secondaire"]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        let nomGroupe = (Bibliotheque.nomsGroupes[groupe] ?? "").lowercased()
        return ChoixExercices(compte: compte, principaux: principaux.map(ligne), secondaires: secondaires.map(ligne),
                              titreSecondaires: "Travaillent aussi " + (groupe == "dos" ? "le dos" : "les " + nomGroupe),
                              vide: liste.isEmpty ? (onglet == .tous ? "Aucun exercice ne correspond à ces filtres." : "Aucun exercice pratiqué ne correspond à ces filtres.") : nil)
    }

    /// Les types de mouvement reconnus dans un nom, du plus précis au plus large (« leg extension » avant « extension »).
    static let motifsDeMouvement: [[String]] = [
        ["leg extension", "extension des jambes", "extension de jambe"], ["leg curl", "curl des ischio", "curl ischio", "flexion des jambes"],
        ["presse a cuisses", "presse a jambes", "leg press", "hack squat"], ["souleve de terre", "deadlift", "good morning"],
        ["hip thrust", "pont fessier", "pont"], ["abduction"], ["adduction"], ["mollet"],
        ["squat"], ["fente", "split squat"], ["developpe", "press"], ["ecarte", "butterfly", "pec deck"],
        ["pompe"], ["dips"], ["curl"], ["extension", "barre au front", "kickback"], ["elevation"],
        ["oiseau", "face pull"], ["rowing"], ["tirage"], ["traction", "chin up"], ["pullover"], ["haussement", "shrug"],
        ["crunch", "releve", "sit up"], ["planche", "gainage"], ["rotation", "russe", "bucheron"], ["etirement", "posture"]
    ]

    static func motifDeMouvement(_ exo: Exercice) -> Int {
        let n = " " + exo.cle + " "
        return motifsDeMouvement.firstIndex { $0.contains { n.contains($0) } } ?? -1
    }

    /// Les exercices qui peuvent en remplacer un (`exercicesSimilaires`) : même groupe musculaire principal, classés
    /// par même type de mouvement, muscles secondaires en commun, déjà pratiqués, même matériel.
    public func similaires(_ exerciceId: String, combien: Int = 6) -> [Exercice] {
        guard let a = biblio.trouver(exerciceId) else { return [] }
        let motifA = Carnet.motifDeMouvement(a)
        let secA = Set(a.secondaires)
        let pratiques = Set(historique.flatMap { Carnet.exercices($0).compactMap { $0["exerciceId"]?.texte } })
        let notes: [(c: Exercice, score: Double, rang: Int)] = biblio.exercices.enumerated().compactMap { rang, c in
            guard c.id != a.id, c.groupe == a.groupe else { return nil }
            var score = 0.0
            if motifA >= 0 && Carnet.motifDeMouvement(c) == motifA { score += 6 }
            for g in c.secondaires where secA.contains(g) { score += 1.5 }
            if pratiques.contains(c.id) { score += 2 }
            if c.materiel == a.materiel { score += 1 }
            return (c, score, rang)
        }
        return notes.sorted { $0.score != $1.score ? $0.score > $1.score : $0.rang < $1.rang }.prefix(max(0, combien)).map(\.c)
    }
}
