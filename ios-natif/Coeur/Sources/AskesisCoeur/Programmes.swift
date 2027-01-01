import Foundation

/// Un programme en cours de création ou de modification (`programmeEnEdition`) : son nom et ses exercices, avec pour
/// chacun ses séries (charge et répétitions visées, type). Rien n'est enregistré avant « Enregistrer ».
public struct EditionProgramme: Equatable, Sendable {
    public struct Exercice: Equatable, Sendable, Identifiable {
        /// Un repère propre à cet appareil, le temps de l'édition : jamais écrit.
        public let id: Int
        /// `exerciceId`, `supersetSuivant`, `plage`, `tempo`, `repos`, `lest`…
        public var champs: [String: JSONValeur]
        public var series: [[String: JSONValeur]]

        public var json: JSONValeur {
            var o = champs
            o["series"] = .liste(series.map { .objet($0) })
            return .objet(o)
        }
    }

    /// Un repère propre à cet appareil : une autre édition a un autre repère.
    let jeton: Int
    /// L'identifiant du programme modifié ; `nil` pour un nouveau programme.
    public var id: String?
    public var nom: JSONValeur?
    public var exercices: [Exercice]

    public var json: JSONValeur {
        var o: [String: JSONValeur] = ["id": id.map { .texte($0) } ?? .nul, "exercices": .liste(exercices.map(\.json))]
        if let nom { o["nom"] = nom }
        return .objet(o)
    }
}

/// Créer et modifier ses programmes — geste pour geste comme l'éditeur de l'appli web.
extension Entrainement {
    /// Ce qu'on vient de retirer du programme en édition, et qu'on peut encore remettre.
    public struct AnnulationProgramme: Equatable, Sendable {
        public let message: String
        let edition: Int
        let quoi: Quoi
        enum Quoi: Equatable, Sendable {
            case serie(exercice: Int, rang: Int, serie: [String: JSONValeur])
            case exercice(EditionProgramme.Exercice, rang: Int, precedent: Int?, lien: JSONValeur?)
        }
    }

    public static let questionSuppressionProgramme = "Supprimer ce programme ? Son historique de séances est conservé."
    public static let questionProgrammeDepuisSeance = "En faire un programme réutilisable, avec ces exercices et ces charges ?"

    private func exerciceDeProgramme(_ pe: JSONValeur) -> EditionProgramme.Exercice {
        var o = pe.objet ?? [:]
        let series = Carnet.seriesProgramme(pe).map { $0.objet ?? [:] }
        o["series"] = nil
        return EditionProgramme.Exercice(id: jeton(), champs: o, series: series)
    }

    /// Reprend le poids et les répétitions de la dernière fois pour toute série encore vierge — poids jamais
    /// renseigné (`backfillDerniereFoisProgramme`). Une série déjà renseignée n'est jamais touchée.
    private func reprendreLaDerniereFois(_ pe: inout EditionProgramme.Exercice, _ carnet: Carnet) {
        func vierge(_ s: [String: JSONValeur]) -> Bool { s["poids"] == nil || s["poids"] == .nul }
        guard pe.series.contains(where: vierge), let derniere = carnet.dernierePerf(pe.champs["exerciceId"]), !derniere.series.isEmpty else { return }
        for si in pe.series.indices where vierge(pe.series[si]) {
            let ref = si < derniere.series.count ? derniere.series[si] : derniere.series[derniere.series.count - 1]
            pe.series[si]["poids"] = ref["poids"]
            pe.series[si]["reps"] = ref["reps"]
        }
    }

    // MARK: Ouvrir, fermer

    /// Un programme neuf (`ouvrirCreationProgramme`).
    public func creerProgramme() {
        edition = EditionProgramme(jeton: jeton(), id: nil, nom: "", exercices: [])
    }

    /// Ouvre un programme pour le modifier (`ouvrirEditionProgramme`) : une copie, que rien n'enregistre avant « Enregistrer ».
    @discardableResult
    public func modifierProgramme(_ id: String) -> Bool {
        let carnet = carnet
        guard let p = carnet.programmes.first(where: { $0["id"] == .texte(id) }) else { return false }
        var e = EditionProgramme(jeton: jeton(), id: id, nom: p["nom"], exercices: Carnet.exercices(p).map(exerciceDeProgramme))
        for i in e.exercices.indices { reprendreLaDerniereFois(&e.exercices[i], carnet) }
        edition = e
        return true
    }

    /// Une séance (sans programme) dont on fait un programme : ses exercices, avec les charges et les répétitions
    /// réellement faites (`fermerBilanSeance`).
    public func creerProgramme(depuis seance: JSONValeur) {
        let exercices: [EditionProgramme.Exercice] = Carnet.exercices(seance).map { e in
            var champs: [String: JSONValeur] = ["supersetSuivant": .bool(MathJS.vrai(e["supersetSuivant"]))]
            if let id = e["exerciceId"] { champs["exerciceId"] = id }
            if MathJS.vrai(e["tempo"]) { champs["tempo"] = e["tempo"] }
            let series: [[String: JSONValeur]] = Carnet.series(e).map { s in
                var o: [String: JSONValeur] = ["technique": MathJS.vrai(s["technique"]) ? s["technique"]! : .nul]
                if let p = s["poids"] { o["poids"] = p }
                if let r = s["reps"] { o["reps"] = r }
                return o
            }
            return EditionProgramme.Exercice(id: jeton(), champs: champs, series: series)
        }
        edition = EditionProgramme(jeton: jeton(), id: nil, nom: nil, exercices: exercices)
    }

    /// Quitte l'éditeur sans rien enregistrer (`fermerEditionProgramme`).
    public func fermerEdition() { edition = nil }

    public func nommerProgramme(_ nom: String) {
        guard edition != nil else { return }
        edition!.nom = .texte(nom)
    }

    // MARK: Les exercices du programme

    /// Ajoute un exercice (`choisirExercicePicker`) : trois séries de 10, aux charges de la dernière fois s'il a déjà été fait.
    public func ajouterAuProgramme(_ id: String) {
        guard edition != nil else { return }
        var pe = EditionProgramme.Exercice(id: jeton(), champs: ["exerciceId": .texte(id), "supersetSuivant": false],
                                           series: (0..<3).map { _ in ["poids": .nul, "reps": 10, "technique": .nul] })
        reprendreLaDerniereFois(&pe, carnet)
        edition!.exercices.append(pe)
    }

    /// Remplace un exercice (`remplacerExerciceProgrammeConfirme`) : même place, même nombre de séries, même lien de
    /// superset, même tempo et même objectif ; les charges repartent de la dernière fois sur le nouvel exercice.
    public func remplacerDansProgramme(_ i: Int, par id: String) {
        let carnet = carnet
        guard let e = edition, e.exercices.indices.contains(i), carnet.biblio.trouver(id) != nil else { return }
        let ancien = e.exercices[i]
        var champs = ancien.champs
        champs["exerciceId"] = .texte(id)
        var pe = EditionProgramme.Exercice(id: jeton(), champs: champs, series: ancien.series.map { x in
            ["poids": .nul, "reps": x["reps"].flatMap { $0.estNul ? nil : $0 } ?? 10, "technique": MathJS.vrai(x["technique"]) ? x["technique"]! : .nul]
        })
        reprendreLaDerniereFois(&pe, carnet)
        edition!.exercices[i] = pe
    }

    /// Retire un exercice (`retirerExerciceProgramme`). Rend de quoi le remettre.
    @discardableResult
    public func retirerDuProgramme(_ i: Int) -> AnnulationProgramme? {
        guard let e = edition, e.exercices.indices.contains(i) else { return nil }
        let pe = e.exercices[i]
        let nom = carnet.trouver(pe.champs["exerciceId"])?.nom ?? "Exercice"
        edition!.exercices.remove(at: i)
        // C'est l'exercice qui précédait celui qu'on retire qui perd son lien de superset.
        var precedent: Int?, lien: JSONValeur?
        if i >= 1 {
            precedent = edition!.exercices[i - 1].id
            lien = edition!.exercices[i - 1].champs["supersetSuivant"]
            edition!.exercices[i - 1].champs["supersetSuivant"] = false
        }
        return AnnulationProgramme(message: nom + " retiré", edition: e.jeton, quoi: .exercice(pe, rang: i, precedent: precedent, lien: lien))
    }

    /// Déplace un exercice (`deplacerExerciceProgramme`). Le dernier de la liste n'a pas de « suivant » avec qui faire un superset.
    public func deplacerDansProgramme(_ i: Int, _ delta: Int) {
        guard let e = edition, e.exercices.indices.contains(i) else { return }
        let j = i + delta
        guard j >= 0, j < e.exercices.count else { return }
        let x = edition!.exercices.remove(at: i)
        edition!.exercices.insert(x, at: j)
        edition!.exercices[edition!.exercices.count - 1].champs["supersetSuivant"] = false
    }

    /// « Superset avec le suivant » (`toggleSupersetProgramme`).
    public func basculerSuperset(_ i: Int) {
        guard let e = edition, e.exercices.indices.contains(i) else { return }
        edition!.exercices[i].champs["supersetSuivant"] = .bool(!MathJS.vrai(e.exercices[i].champs["supersetSuivant"]))
    }

    /// « Ajouter un lest » : la charge devient visible pour cet exercice au poids du corps.
    public func ajouterLestAuProgramme(_ i: Int) {
        guard let e = edition, e.exercices.indices.contains(i) else { return }
        edition!.exercices[i].champs["lest"] = true
    }

    /// Le tempo d'un exercice du programme. Rend le message à dire s'il ne se lit pas.
    @discardableResult
    public func changerTempoDuProgramme(_ i: Int, _ texte: String) -> String? {
        guard let e = edition, e.exercices.indices.contains(i) else { return nil }
        guard let t = Series.normaliserTempo(.texte(texte)) else {
            return "Le tempo s'écrit avec 4 caractères : des chiffres de 0 à 9, ou X pour « explosif ». Exemples : 3010, 2110, 20X0."
        }
        edition!.exercices[i].champs["tempo"] = t.isEmpty ? nil : .texte(t)
        return nil
    }

    /// La plage de répétitions visée. Rend le message à dire si elle ne se lit pas.
    @discardableResult
    public func changerPlageDuProgramme(_ i: Int, _ texte: String) -> String? {
        guard let e = edition, e.exercices.indices.contains(i) else { return nil }
        guard let t = Series.normaliserPlage(.texte(texte)) else {
            return "La plage de répétitions s'écrit « 8-12 » (de 8 à 12) ou avec une seule valeur, par exemple « 10 »."
        }
        edition!.exercices[i].champs["plage"] = t.isEmpty ? nil : .texte(t)
        return nil
    }

    // MARK: Les séries du programme

    private func serieDeProgramme(_ i: Int, _ si: Int) -> [String: JSONValeur]? {
        guard let e = edition, e.exercices.indices.contains(i), e.exercices[i].series.indices.contains(si) else { return nil }
        return e.exercices[i].series[si]
    }

    /// La charge ou les répétitions visées d'une série (`modifierSerieProgramme`) ; `nil` vide le champ.
    public func modifierSerieDuProgramme(_ i: Int, _ si: Int, _ champ: Champ, _ valeur: Double?) {
        guard serieDeProgramme(i, si) != nil else { return }
        edition!.exercices[i].series[si][champ.rawValue] = valeur.map { $0.isNaN ? .nul : .nombre($0) } ?? .nul
    }

    public func choisirTechniqueDuProgramme(_ i: Int, _ si: Int, _ technique: String?) {
        guard serieDeProgramme(i, si) != nil else { return }
        edition!.exercices[i].series[si]["technique"] = technique.map { .texte($0) } ?? .nul
    }

    /// Ajoute une série, sur le modèle de la dernière (`ajouterSerieProgramme`).
    public func ajouterSerieAuProgramme(_ i: Int) {
        guard let e = edition, e.exercices.indices.contains(i) else { return }
        var s: [String: JSONValeur] = ["technique": .nul]
        if let d = e.exercices[i].series.last {
            if let p = d["poids"] { s["poids"] = p }
            if let r = d["reps"] { s["reps"] = r }
        } else {
            s["poids"] = .nul
            s["reps"] = .nul
        }
        edition!.exercices[i].series.append(s)
    }

    /// Supprime une série (`retirerSerieProgramme`) — jamais la dernière qui reste. Rend de quoi la remettre.
    @discardableResult
    public func retirerSerieDuProgramme(_ i: Int, _ si: Int) -> AnnulationProgramme? {
        guard let e = edition, e.exercices.indices.contains(i), e.exercices[i].series.count > 1, e.exercices[i].series.indices.contains(si) else { return nil }
        let retiree = edition!.exercices[i].series.remove(at: si)
        return AnnulationProgramme(message: "Série supprimée", edition: e.jeton, quoi: .serie(exercice: e.exercices[i].id, rang: si, serie: retiree))
    }

    /// Remet ce qui vient d'être retiré.
    public func annuler(_ a: AnnulationProgramme) {
        switch a.quoi {
        case .serie(let exercice, let rang, let serie):
            // La série revient dans son exercice, où qu'il soit — s'il est toujours dans le programme ouvert.
            guard let i = edition?.exercices.firstIndex(where: { $0.id == exercice }) else { return }
            edition!.exercices[i].series.insert(serie, at: min(rang, edition!.exercices[i].series.count))
        case .exercice(let pe, let rang, let precedent, let lien):
            guard let e = edition, e.jeton == a.edition else { return }
            edition!.exercices.insert(pe, at: min(rang, e.exercices.count))
            if let precedent, let i = edition!.exercices.firstIndex(where: { $0.id == precedent }) { edition!.exercices[i].champs["supersetSuivant"] = lien }
        }
    }

    // MARK: Enregistrer, dupliquer, supprimer

    /// Enregistre le programme (`validerProgramme`). Rend le message à dire s'il manque un nom ou un exercice.
    @discardableResult
    public func enregistrerProgramme() -> String? {
        guard let e = edition else { return nil }
        let nom = Repas.rogner(MathJS.vrai(e.nom) ? e.nom!.chaineJS : "")
        if nom.isEmpty { return "Donne un nom à ce programme." }
        if e.exercices.isEmpty { return "Ajoute au moins un exercice." }
        let t = depot.maintenant()
        let exercices = JSONValeur.liste(e.exercices.map(\.json))
        depot.modifierCollection("programmes_musculation") { liste in
            if let id = e.id {
                guard let i = liste.firstIndex(where: { $0["id"] == .texte(id) }), var p = liste[i].objet else { return }
                p["nom"] = .texte(nom)
                p["exercices"] = exercices
                p["maj"] = .nombre(t)
                liste[i] = .objet(p)
            } else {
                liste.append(["id": .texte(Entrainement.idUnique("prog", t)), "nom": .texte(nom), "exercices": exercices, "creeLe": .nombre(t), "maj": .nombre(t)])
            }
        }
        edition = nil
        return nil
    }

    /// Une copie du programme, « (copie) » (`dupliquerProgramme`).
    public func dupliquerProgramme(_ id: String) {
        guard let p = depot.coffre.programmes.first(where: { $0["id"] == .texte(id) }) else { return }
        let t = depot.maintenant()
        let exercices: [JSONValeur] = Carnet.exercices(p).map { e in
            var o = e.objet ?? [:]
            o["series"] = .liste(Carnet.seriesProgramme(e))
            return .objet(o)
        }
        depot.modifierCollection("programmes_musculation") { liste in
            liste.append(["id": .texte(Entrainement.idUnique("prog", t)), "nom": .texte(MathJS.cle(p["nom"]) + " (copie)"), "exercices": .liste(exercices), "creeLe": .nombre(t), "maj": .nombre(t)])
        }
    }

    /// Supprime un programme (`supprimerProgramme`) : son historique de séances est conservé.
    public func supprimerProgramme(_ id: String) {
        depot.supprimer("programmes_musculation", id: id)
        if edition?.id == id { edition = nil }
    }

    // MARK: Exercices personnalisés

    /// Les muscles secondaires qu'on peut cocher pour un exercice : ceux dont le volume est suivi, sauf le muscle principal.
    public static func secondairesProposes(_ principal: String) -> [String] {
        Bibliotheque.groupes.map(\.cle).filter { Entrainement.groupesSuivis.contains($0) && $0 != principal }
    }
    static let groupesSuivis: Set<String> = ["pectoraux", "dos", "epaules", "biceps", "triceps", "quadriceps", "ischios", "fessiers", "adducteurs", "mollets", "abdos", "lombaires", "avant_bras", "trapezes"]

    /// Un lien de photo acceptable (`urlImageValide`) : il commence par http:// ou https://, sans espace.
    static func lienImageValide(_ lien: String) -> Bool {
        let u = Array(lien.unicodeScalars)
        func commence(_ prefixe: String) -> Bool {
            let p = Array(prefixe.unicodeScalars)
            return u.count > p.count && zip(u, p).allSatisfy { a, b in (a.value >= 0x41 && a.value <= 0x5A ? a.value + 32 : a.value) == b.value }
        }
        return (commence("http://") || commence("https://")) && !u.contains(where: JSONValeur.estBlancJS)
    }

    /// Crée un exercice personnalisé, ou modifie le sien (`validerExercicePerso`) — même identifiant, pour ne pas
    /// perdre l'historique de ses séances. Rend le message à dire s'il manque un nom ou si le lien de la photo ne va pas.
    @discardableResult
    public func enregistrerExercice(_ id: String? = nil, nom: String, groupe: String, secondaires: [String], materiel: String, disques: Bool = false, auTemps: Bool, photo: String = "") -> String? {
        let propre = Repas.rogner(nom)
        if propre.isEmpty { return "Donne un nom à cet exercice." }
        let image = Repas.rogner(photo)
        if !image.isEmpty && !Entrainement.lienImageValide(image) { return "Le lien de la photo doit commencer par http:// ou https://." }
        let t = depot.maintenant()
        let sec = JSONValeur.liste(secondaires.map { .texte($0) })
        depot.modifierCollection("exercices_perso_musculation") { liste in
            if let id {
                guard let i = liste.firstIndex(where: { $0["id"] == .texte(id) }), var e = liste[i].objet else { return }
                e["nom"] = .texte(propre)
                e["groupe"] = .texte(groupe)
                e["secondaires"] = sec
                e["materiel"] = .texte(materiel)
                e["disques"] = disques ? true : nil
                e["maj"] = .nombre(t)
                e["temps"] = auTemps ? true : nil
                e["img"] = image.isEmpty ? nil : [.texte(image)]
                liste[i] = .objet(e)
            } else {
                var e: [String: JSONValeur] = ["id": .texte(Entrainement.idUnique("perso", t)), "nom": .texte(propre), "groupe": .texte(groupe), "secondaires": sec, "materiel": .texte(materiel),
                                               "perso": true, "maj": .nombre(t)]
                if disques { e["disques"] = true }
                if auTemps { e["temps"] = true }
                if !image.isEmpty { e["img"] = [.texte(image)] }
                liste.append(.objet(e))
            }
        }
        return nil
    }

    // MARK: Ce que l'éditeur montre

    public struct VueEdition: Equatable, Sendable {
        public struct Serie: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            public let numero: String
            public let technique: String?
            public let poids: String?
            public let reps: String
        }

        public struct Exercice: Equatable, Sendable, Identifiable {
            public let id: Int
            public let rang: Int
            public let exerciceId: String?
            /// Le nom de l'exercice, ou « Exercice supprimé ».
            public let nom: String
            public let groupe: String?
            /// « Barre » ; pour un exercice introuvable : « Exercice introuvable ».
            public let materiel: String
            /// « Superset avec le suivant » : coché ou non ; `nil` pour le dernier (rien à lier).
            public let superset: Bool?
            public let tempo: String?
            public let resumeTempo: String
            public let objectif: String
            public let exempleObjectif: String
            /// « Série », « Poids (kg) » ou « Lest (kg) » (s'il y a une charge), « Répétitions » ou « Durée (s) ».
            public let colonnes: [String]
            public let series: [Serie]
            public let lest: Bool
            public let auTemps: Bool
            public var avecCharge: Bool { colonnes.count > 2 }
        }

        public let nouveau: Bool
        /// « Programme », « Nouveau programme ».
        public let surtitre: String
        public let nomSaisi: String
        /// Le nom tel qu'il s'affichera, ou « Sans nom ».
        public let nom: String
        public let groupes: String
        public let puces: [String]
        public let exercices: [Exercice]
    }

    public func vueEdition() -> VueEdition? {
        guard let e = edition else { return nil }
        let carnet = carnet
        let p = e.json
        let cles = carnet.groupes(p).enumerated().sorted { a, b in a.element.n != b.element.n ? a.element.n > b.element.n : a.offset < b.offset }.map { Bibliotheque.nomGroupe($0.element.groupe) }
        let series = e.exercices.reduce(0) { $0 + $1.series.count }
        let saisi = MathJS.vrai(e.nom) ? e.nom!.chaineJS : ""
        let exercices: [VueEdition.Exercice] = e.exercices.enumerated().map { i, pe in
            let exo = carnet.trouver(pe.champs["exerciceId"]), mesure = Mesure(exo)
            let avecCharge = !mesure.sansCharge || (mesure.lest && (MathJS.vrai(pe.champs["lest"]) || pe.series.contains { MathJS.nombre($0["poids"]) > 0 }))
            func champ(_ v: JSONValeur?) -> String { v == nil || v == .nul ? "" : v!.chaineJS }
            let tempo = MathJS.vrai(pe.champs["tempo"]) ? pe.champs["tempo"]!.chaineJS : ""
            return VueEdition.Exercice(id: pe.id, rang: i, exerciceId: pe.champs["exerciceId"]?.texte, nom: exo?.nom ?? "Exercice supprimé", groupe: exo.map { Bibliotheque.nomsGroupes[$0.groupe] ?? "" },
                                       materiel: exo?.nomMateriel ?? "Exercice introuvable",
                                       superset: i == e.exercices.count - 1 ? nil : MathJS.vrai(pe.champs["supersetSuivant"]),
                                       tempo: mesure.temps ? nil : tempo, resumeTempo: mesure.temps || tempo.isEmpty ? "" : Series.resumeTempo(tempo),
                                       objectif: Series.normaliserPlage(pe.champs["plage"]) ?? "", exempleObjectif: mesure.temps ? "30-60" : "8-12",
                                       colonnes: ["Série"] + (avecCharge ? [mesure.lest ? "Lest (kg)" : "Poids (kg)"] : []) + [mesure.temps ? "Durée (s)" : "Répétitions"],
                                       series: pe.series.enumerated().map { si, s in
                                           VueEdition.Serie(rang: si, numero: Series.lettreTechnique(s["technique"]?.texte) ?? String(si + 1), technique: s["technique"]?.texte,
                                                            poids: avecCharge ? champ(s["poids"]) : nil, reps: champ(s["reps"]))
                                       },
                                       lest: !avecCharge && mesure.lest && !mesure.temps, auTemps: mesure.temps)
        }
        return VueEdition(nouveau: e.id == nil, surtitre: e.id == nil ? "Nouveau programme" : "Programme", nomSaisi: saisi,
                          nom: Repas.rogner(saisi).isEmpty ? "Sans nom" : Repas.rogner(saisi),
                          groupes: cles.isEmpty ? "Ajoute des exercices : les muscles travaillés s’allument." : cles.prefix(4).joined(separator: ", "),
                          puces: ["\(e.exercices.count) exercice\(e.exercices.count > 1 ? "s" : "")", "\(series) série\(series > 1 ? "s" : "")"] + (series > 0 ? ["≈ \(JSONValeur.chaineJS(MathJS.arrondi(Double(series) * 2.5))) min"] : []),
                          exercices: exercices)
    }
}
