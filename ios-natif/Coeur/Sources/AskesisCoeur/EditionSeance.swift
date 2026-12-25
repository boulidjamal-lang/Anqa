import Foundation

/// Une séance de l'historique ouverte pour être corrigée, ou une séance déjà faite notée après coup : sa date, sa durée, ses
/// exercices et leurs séries. Rien ne change avant « Enregistrer » (`Depot.enregistrer`).
public struct EditionSeance: Equatable, Sendable, Identifiable {
    public struct Serie: Equatable, Sendable, Identifiable {
        public let id: Int
        /// Ce qui est tapé : « 62,5 » ; vide, sans charge.
        public var poids: String
        /// Les répétitions, ou la durée d'une tenue (« 45 », « 1:30 »).
        public var reps: String
        public var faite: Bool
        /// « W » pour un échauffement, « D » pour un dégressif… ; `nil` pour une série ordinaire.
        public let lettre: String?
        /// Ce que l'éditeur ne montre pas et garde : technique, RIR, paliers…
        var brut: [String: JSONValeur]
    }

    public struct Exercice: Equatable, Sendable, Identifiable {
        public let id: Int
        public let nom: String
        /// « kg », ou « lest » au poids du corps ; `nil` : rien à charger.
        public let charge: String?
        public let auTemps: Bool
        public var series: [Serie]
        var brut: [String: JSONValeur]
    }

    /// L'identifiant de la séance corrigée ; `nil` : une séance notée après coup.
    let seance: String?
    public var id: String { seance ?? "nouvelle" }
    public var nouvelle: Bool { seance == nil }
    public var jour: String
    /// La durée, en minutes, telle qu'elle est tapée.
    public var duree: String
    public var nom: String
    public var notes: String
    public var exercices: [Exercice]
    var brut: [String: JSONValeur]
    private var jeton = 0

    init(seance: String?, jour: String, duree: String, nom: String, notes: String, brut: [String: JSONValeur]) {
        self.seance = seance
        self.jour = jour
        self.duree = duree
        self.nom = nom
        self.notes = notes
        self.brut = brut
        exercices = []
    }

    private mutating func suivant() -> Int { jeton += 1; return jeton }

    private static func texte(_ v: JSONValeur?, duree: Bool = false) -> String {
        guard let v, !Series.vide(v) else { return "" }
        let x = MathJS.nombre(v)
        guard x.isFinite else { return "" }
        if duree && x >= 60 { return "\(Int(x) / 60):" + (Int(x) % 60 < 10 ? "0" : "") + "\(Int(x) % 60)" }
        return SaisieRapide.texte(MathJS.arrondi(x * 100) / 100)
    }

    private mutating func serie(_ v: JSONValeur, auTemps: Bool, faite: Bool) -> Serie {
        Serie(id: suivant(), poids: EditionSeance.texte(v["poids"]), reps: EditionSeance.texte(v["reps"], duree: auTemps), faite: faite,
              lettre: Series.lettreTechnique(v["technique"]?.texte), brut: v.objet ?? [:])
    }

    /// Ajoute un exercice tel qu'il est gardé ; `faites` : ses séries sont notées comme faites.
    mutating func ajouter(_ e: JSONValeur, carnet: Carnet, faites: Bool? = nil) {
        let exo = carnet.trouver(e["exerciceId"]), mesure = Mesure(exo)
        let lignes = Carnet.series(e)
        // Au poids du corps, le lest se montre quand il y en a un.
        let lestee = lignes.contains { MathJS.nombre($0["poids"], ou: 0) > 0 }
        let charge: String? = mesure.sansCharge ? (mesure.lest && lestee ? "lest" : nil) : "kg"
        var x = Exercice(id: suivant(), nom: carnet.nom(e), charge: charge, auTemps: mesure.temps, series: [], brut: e.objet ?? [:])
        for l in lignes { x.series.append(serie(l, auTemps: mesure.temps, faite: faites ?? Carnet.fait(l))) }
        exercices.append(x)
    }

    /// Une série de plus : la même que la dernière.
    public mutating func ajouterSerie(_ exercice: Int) {
        guard let i = exercices.firstIndex(where: { $0.id == exercice }) else { return }
        let derniere = exercices[i].series.last
        var brut = derniere?.brut ?? [:]
        for cle in ["rir", "record", "paliers"] { brut[cle] = nil }
        exercices[i].series.append(Serie(id: suivant(), poids: derniere?.poids ?? "", reps: derniere?.reps ?? "", faite: true, lettre: derniere?.lettre, brut: brut))
    }

    /// Retire une série ; le dernier retiré emporte l'exercice.
    public mutating func retirerSerie(_ serie: Int, de exercice: Int) {
        guard let i = exercices.firstIndex(where: { $0.id == exercice }) else { return }
        exercices[i].series.removeAll { $0.id == serie }
        if exercices[i].series.isEmpty { exercices.remove(at: i) }
    }

    public mutating func retirerExercice(_ exercice: Int) { exercices.removeAll { $0.id == exercice } }

    public var seriesFaites: Int { exercices.reduce(0) { $0 + $1.series.filter(\.faite).count } }

    // MARK: Ce qui sera gardé

    private static func valeur(_ texte: String, duree: Bool) -> Double? {
        let t = Repas.rogner(texte)
        if t.isEmpty { return nil }
        if duree, let s = Series.lireDuree(t) { return s }
        let v = JSONValeur.nombreDepuisTexte(t.replacingOccurrences(of: ",", with: "."))
        return v.isFinite ? MathJS.max(0, v) : nil
    }

    var minutes: Double? {
        let v = Repas.nombreSaisi(duree)
        return v >= 1 && v <= 600 ? MathJS.arrondi(v) : nil
    }

    /// Ce qui empêche d'enregistrer ; `nil` quand tout est bon.
    public var refus: String? {
        if minutes == nil { return "La durée se note en minutes, de 1 à 600." }
        if seriesFaites == 0 { return "Coche au moins une série faite." }
        for e in exercices {
            for s in e.series {
                let p = Self.valeur(s.poids, duree: false) ?? 0, r = Self.valeur(s.reps, duree: e.auTemps) ?? 0
                if p > 1000 { return "\(e.nom) : \(s.poids) kg, ce n'est pas possible." }
                if r > (e.auTemps ? Entrainement.dureeSerieMax : 1000) { return "\(e.nom) : \(s.reps) \(e.auTemps ? "de tenue" : "répétitions"), ce n'est pas possible." }
                if s.faite && r <= 0 { return "\(e.nom) : il manque \(e.auTemps ? "la durée" : "les répétitions") d'une série." }
            }
        }
        return nil
    }

    var exercicesJSON: [JSONValeur] {
        exercices.map { e in
            var o = e.brut
            o["series"] = .liste(e.series.map { s in
                var x = s.brut
                let p = Self.valeur(s.poids, duree: false), r = Self.valeur(s.reps, duree: e.auTemps)
                let poids: JSONValeur = p.map { .nombre($0) } ?? .nul, reps: JSONValeur = r.map { .nombre($0) } ?? .nul
                // Un record noté au moment de la séance ne vaut plus si la série change (l'historique les recalcule).
                if MathJS.nombre(x["poids"], ou: 0) != (p ?? 0) || MathJS.nombre(x["reps"], ou: 0) != (r ?? 0) { x["record"] = nil }
                x["poids"] = poids
                x["reps"] = reps
                x["fait"] = .bool(s.faite)
                return .objet(x)
            })
            return .objet(o)
        }
    }
}

extension Carnet {
    /// Une séance de l'historique, prête à être corrigée.
    public func edition(seance rang: Int) -> EditionSeance? {
        guard historique.indices.contains(rang), let o = historique[rang].objet, let id = o["id"]?.texte else { return nil }
        let h = historique[rang]
        var e = EditionSeance(seance: id, jour: MathJS.cle(h["date"]), duree: MathJS.vrai(h["dureeMin"]) ? SaisieRapide.texte(MathJS.nombre(h["dureeMin"], ou: 0)) : "60",
                              nom: MathJS.vrai(h["programmeNom"]) ? h["programmeNom"]!.chaineJS : "Séance libre", notes: MathJS.vrai(h["notes"]) ? h["notes"]!.chaineJS : "", brut: o)
        for x in Carnet.exercices(h) { e.ajouter(x, carnet: self) }
        return e
    }

    /// Une séance déjà faite, à noter après coup : d'un programme (ses exercices, avec les charges de la dernière fois), ou vide.
    public func seancePassee(programme id: String?, jour: String) -> EditionSeance {
        let programme = programmes.first { id != nil && $0["id"] == .texte(id!) }
        let nom = programme?["nom"].flatMap { MathJS.vrai($0) ? $0.chaineJS : nil } ?? "Séance libre"
        let duree = programme.flatMap { derniereSeance(programme: $0["id"]) }.map { MathJS.nombre($0["dureeMin"], ou: 0) } ?? 0
        var brut: [String: JSONValeur] = ["programmeId": programme?["id"] ?? .nul]
        if programme != nil { brut["programmeNom"] = .texte(nom) }
        var e = EditionSeance(seance: nil, jour: jour, duree: SaisieRapide.texte(duree > 0 ? duree : 60), nom: nom, notes: "", brut: brut)
        if let programme { for x in exercicesDeSeance(programme) { e.ajouter(preparer(x), carnet: self, faites: true) } }
        return e
    }

    /// Un exercice de plus dans une séance corrigée : trois séries, aux valeurs de la dernière fois.
    public func ajouter(exercice id: String, a e: inout EditionSeance) {
        let vides: JSONValeur = .liste((0..<3).map { _ in ["poids": .nul, "reps": .nul] })
        for x in exercicesDeSeance(["exercices": [["exerciceId": .texte(id), "series": vides]]]) { e.ajouter(preparer(x), carnet: self, faites: true) }
    }

    /// Un exercice tel qu'une séance le commence, réduit à ce que l'historique garde ; sans répétitions connues, le bas de la plage.
    private func preparer(_ x: JSONValeur) -> JSONValeur {
        guard var o = x.objet else { return x }
        o["replie"] = nil
        o["repos"] = nil
        let mini = Series.plage(o["plage"])?.min ?? (Mesure(trouver(o["exerciceId"])).temps ? 30 : 10)
        o["series"] = .liste((o["series"]?.liste ?? []).map { s in
            var s = s.objet ?? [:]
            if Series.vide(s["reps"]) { s["reps"] = .nombre(mini) }
            return .objet(s)
        })
        return .objet(o)
    }
}

extension Depot {
    /// Enregistre une séance corrigée, ou notée après coup : l'historique, et le sport de sa journée (durée, séries, jour).
    /// Rend ce qui cloche, `nil` quand c'est fait.
    public func enregistrer(_ e: EditionSeance) -> String? {
        if let refus = e.refus { return refus }
        guard let minutes = e.minutes, Jours.numero(e.jour) != nil else { return "La date ne va pas." }
        let t = maintenant(), avant = e.seance.flatMap { id in coffre.seances.first { $0["id"] == .texte(id) } }
        if e.seance != nil && avant == nil { return "Cette séance n'est plus dans ton historique." }
        let ancienJour = avant.map { MathJS.cle($0["date"]) } ?? e.jour, nom = Repas.rogner(e.nom).isEmpty ? "Séance libre" : Repas.rogner(e.nom)
        var o = avant?.objet ?? e.brut
        let id = e.seance ?? Entrainement.idUnique("hist", t)
        o["id"] = .texte(id)
        o["date"] = .texte(e.jour)
        o["programmeNom"] = .texte(nom)
        o["notes"] = .texte(Repas.rogner(e.notes))
        o["exercices"] = .liste(e.exercicesJSON)
        o["maj"] = .nombre(t)
        // Ses heures suivent : décalées avec le jour, la fin d'après la durée. Une séance notée après coup n'en a pas.
        let debut = MathJS.nombre(o["debut"]), changee = MathJS.nombre(o["dureeMin"], ou: 0) != minutes
        if debut > 0, debut.isFinite, ancienJour != e.jour || changee {
            let nouveau = debut + Double(Jours.ecart(de: ancienJour, a: e.jour) ?? 0) * 86_400_000
            o["debut"] = .nombre(nouveau)
            o["fin"] = .nombre(nouveau + minutes * 60_000)
        }
        o["dureeMin"] = .nombre(minutes)
        let entree = JSONValeur.objet(o)
        let rangSport = avant.flatMap { rangDuSport($0, jour: ancienJour) }
        modifierCollection("seances_musculation") { l in
            if let i = l.firstIndex(where: { $0["id"] == .texte(id) }) { l[i] = entree } else { l.insert(entree, at: 0) }
        }
        trierSeances()
        // Le sport du jour : corrigé sur place, ou déplacé avec la séance ; retiré à la main par la personne, il ne revient pas.
        var effort: [String: JSONValeur] = ["type": "musculation", "source": "seance"]
        if let rangSport, let deja = coffre.journees[ancienJour]?["workouts"]?.liste?[rangSport].objet { effort = deja }
        effort["time"] = .nombre(minutes)
        effort["seriesFaites"] = .nombre(Double(e.seriesFaites))
        effort["nom"] = .texte(nom)
        effort["seance"] = .texte(id)
        if let rangSport, ancienJour == e.jour {
            modifierJournee(e.jour) { j in
                var l = j["workouts"]?.liste ?? []
                if l.indices.contains(rangSport) { l[rangSport] = .objet(effort) }
                j["workouts"] = .liste(l)
            }
        } else if e.nouvelle || rangSport != nil {
            if let rangSport { retirerSport(jour: ancienJour, rang: rangSport) }
            modifierJournee(e.jour) { j in j["workouts"] = .liste((j["workouts"]?.liste ?? []) + [.objet(effort)]) }
        }
        return nil
    }
}

extension ModeleSeance {
    /// Une séance de l'historique, prête à être corrigée.
    public func correction(seance rang: Int) -> EditionSeance? { application.entrainement?.carnet.edition(seance: rang) }

    /// Une séance déjà faite, à noter après coup (`programme` : `nil`, une séance vide). La date part d'hier.
    public func seancePassee(programme id: String?) -> EditionSeance? {
        application.entrainement?.carnet.seancePassee(programme: id, jour: Jours.decaler(application.aujourdHui(), -1))
    }

    public func ajouter(exercice id: String, a e: inout EditionSeance) { application.entrainement?.carnet.ajouter(exercice: id, a: &e) }

    /// Enregistre ; rend ce qui cloche, `nil` quand c'est fait.
    public func enregistrer(_ e: EditionSeance) -> String? {
        guard let depot = application.depot else { return "Connecte-toi d'abord." }
        if let refus = depot.enregistrer(e) { return refus }
        application.entrainement?.relire()
        rafraichir()
        return nil
    }

    /// Le rang d'une séance dans l'historique, d'après son identifiant.
    public func rang(seance id: String) -> Int? { application.entrainement?.carnet.historique.firstIndex { $0["id"] == .texte(id) } }
}
