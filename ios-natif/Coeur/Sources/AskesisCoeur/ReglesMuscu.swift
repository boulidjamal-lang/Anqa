import Foundation

// Les règles de l'app pour la musculation et les moyennes (`Regles.natives`) : 7 derniers jours au lieu d'une semaine qui
// repart de zéro le lundi, seules les séries faites comptent, les étirements ne sont pas des séries, la bonne barre.

extension Exercice {
    /// Les postures qui font vraiment travailler un muscle : elles restent des séries.
    private static let posturesActives = ["boat", "bow pose", "chair", "crow", "dolphin", "locust", "warrior", "crescent", "headstand", "shoulderstand", "crab", "three legged"]

    /// Un étirement, une posture de souplesse, un exercice de mobilité : les étirements de la bibliothèque (e1191 à e1265), et ce
    /// que son nom annonce (un exercice créé par la personne compris).
    static func estSouplesse(id: String, cle: String, cleEn: String, perso: Bool) -> Bool {
        if !perso, id.hasPrefix("e"), let n = Int(id.dropFirst()), (1191...1265).contains(n) { return true }
        let fr = " " + cle + " ", en = " " + cleEn + " "
        if fr.contains(" etirement") || fr.contains(" stretch") || en.contains(" stretch") { return true }
        guard fr.contains(" posture d") || en.contains(" pose ") else { return false }
        return !Exercice.posturesActives.contains { en.contains($0) }
    }

    /// Le poids de la barre, tel qu'on la trouve en salle : 10 kg pour une barre EZ, 20 kg pour la barre olympique.
    public var barreHabituelle: Double { (" " + cle + " ").contains(" ez ") || (" " + cleEn + " ").contains(" ez bar ") ? 10 : 20 }
}

extension Series {
    /// Les barres qu'on peut choisir pour un exercice.
    public static let barres: [Double] = [10, 15, 20]

    /// Les disques à charger de chaque côté d'une barre de ce poids (écrit à côté, où il se choisit).
    static func barre(_ total: Double, barre poids: Double) -> Barre {
        if total < poids { return Barre(titre: "Plus léger que la barre", disques: [], reste: "") }
        var reste = MathJS.arrondi((total - poids) / 2 * 100) / 100
        if reste == 0 { return Barre(titre: "Barre seule", disques: [], reste: "") }
        var pris: [Double] = []
        for d in disques { while reste >= d - 1e-9 { pris.append(d); reste = MathJS.arrondi((reste - d) * 100) / 100 } }
        return Barre(titre: "Par côté :", disques: pris.map { JSONValeur.nombreFr($0, decimales: 2) }, reste: reste > 0 ? "+ \(JSONValeur.nombreFr(reste, decimales: 2)) kg" : "")
    }
}

extension Carnet {
    /// Le poids de la barre d'un exercice : celui que la personne a choisi (`profil.barres`), sinon l'habituel.
    public func barre(_ exo: Exercice) -> Double {
        let choisi = MathJS.nombre(profil["barres"]?[exo.id])
        return choisi > 0 ? choisi : exo.barreHabituelle
    }

    /// Les séries de travail faites entre deux jours, compris.
    public func series(du debut: String, au fin: String) -> SeriesCumulees {
        var acc = SeriesCumulees(), repere: [String: Double] = [:]
        for h in historique {
            guard let d = h["date"]?.texte, !MathJS.avant(d, debut), !MathJS.avant(fin, d) else { continue }
            ajouterSeriesParGroupe(&acc, Carnet.exercices(h), jour: d, repere: &repere, profil: profil)
        }
        return acc
    }

    /// Les 7 derniers jours, aujourd'hui compris.
    func series7Jours(_ auj: String) -> SeriesCumulees { series(du: Jours.decaler(auj, -6), au: auj) }
}

extension Entrainement {
    /// Le poids de la barre pour cet exercice, retenu pour les prochaines fois ; la barre habituelle ne se note pas.
    public func choisirBarre(_ ei: Int, _ kg: Double) {
        guard let s = seance, s.exercices.indices.contains(ei), let exo = carnet.trouver(s.exercices[ei].exerciceId) else { return }
        depot.modifierProfil { p in
            var b = p["barres"]?.objet ?? [:]
            b[exo.id] = kg == exo.barreHabituelle ? nil : .nombre(kg)
            p["barres"] = b.isEmpty ? nil : .objet(b)
        }
    }
}

extension Depot {
    /// Supprime une séance de l'historique et le sport qu'elle avait ajouté à sa journée : ses calories partent avec elle.
    public func supprimerSeance(_ id: String) {
        guard let h = coffre.seances.first(where: { $0["id"] == .texte(id) }) else { return supprimer("seances_musculation", id: id) }
        let jour = h["date"]?.texte ?? ""
        supprimer("seances_musculation", id: id)
        guard let rang = rangDuSport(h, jour: jour) else { return }
        retirerSport(jour: jour, rang: rang)
    }

    /// L'entrée de sport que cette séance a laissée dans sa journée : par son identifiant, sinon par son nom, sa durée et ses séries.
    func rangDuSport(_ h: JSONValeur, jour: String) -> Int? {
        let sports = coffre.journees[jour]?["workouts"]?.liste ?? []
        func deSeance(_ w: JSONValeur) -> Bool { w["source"] == .texte("seance") }
        if let i = sports.firstIndex(where: { deSeance($0) && $0["seance"] != nil && $0["seance"] == h["id"] }) { return i }
        let nom = h["programmeNom"], series = Double(Calculs.seriesFaites(h))
        let pareils = sports.indices.filter { deSeance(sports[$0]) && sports[$0]["seance"] == nil && sports[$0]["nom"] == nom }
        return pareils.first { MathJS.nombre(sports[$0]["time"]) == MathJS.nombre(h["dureeMin"]) && MathJS.nombre(sports[$0]["seriesFaites"], ou: 0) == series } ?? pareils.first
    }

    func retirerSport(jour: String, rang: Int) {
        guard (coffre.journees[jour]?["workouts"]?.liste ?? []).indices.contains(rang) else { return }
        modifierJournee(jour) { j in
            var l = j["workouts"]?.liste ?? []
            guard l.indices.contains(rang) else { return }
            l.remove(at: rang)
            j["workouts"] = .liste(l)
        }
    }

    /// Une séance de musculation encore comptée dans la dépense d'un jour alors qu'elle n'est plus dans l'historique (supprimée
    /// avant que ses calories ne partent avec elle).
    public struct SportOrphelin: Equatable, Sendable, Identifiable {
        public var id: Int { rang }
        public let rang: Int
        public let nom: String
    }

    public func sportsOrphelins(jour: String) -> [SportOrphelin] {
        let sports = coffre.journees[jour]?["workouts"]?.liste ?? []
        guard sports.contains(where: { $0["source"] == .texte("seance") }) else { return [] }
        var libres = Set(sports.indices.filter { sports[$0]["source"] == .texte("seance") })
        for h in coffre.seances where h["date"] == .texte(jour) {
            let nom = h["programmeNom"]
            if let i = libres.sorted().first(where: { sports[$0]["seance"] != nil && sports[$0]["seance"] == h["id"] }) ?? libres.sorted().first(where: { sports[$0]["seance"] == nil && sports[$0]["nom"] == nom }) { libres.remove(i) }
        }
        return libres.sorted().map { SportOrphelin(rang: $0, nom: MathJS.vrai(sports[$0]["nom"]) ? sports[$0]["nom"]!.chaineJS : "Séance") }
    }

    public func retirerSportOrphelin(jour: String, _ s: SportOrphelin) {
        guard sportsOrphelins(jour: jour).contains(s) else { return }
        retirerSport(jour: jour, rang: s.rang)
    }
}

extension Calculs {
    /// Le premier jour où la personne a noté quelque chose (repas, pesée, sport, séance) : avant, il n'y a rien à moyenner.
    var premierJourSuivi: String? {
        let seance = seances.compactMap { $0["date"]?.texte }.filter { !$0.isEmpty }.min(by: MathJS.avant)
        let jour = jours.first { d in
            guard let j = journees[d], j.estVraiJS else { return false }
            return MathJS.nombre(j["weight"]) > 0 || !(j["workouts"]?.liste ?? []).isEmpty || (j["meals"]?.objet ?? [:]).values.contains { ($0.liste?.count ?? 0) > 0 }
        }
        return [seance, jour].compactMap { $0 }.min(by: MathJS.avant)
    }

    /// Le nombre de semaines d'une moyenne « par semaine » : celles que la personne a vraiment vécues dans la période, une au
    /// moins. Un compte neuf n'est plus divisé par des semaines d'avant son inscription ; « Tout » l'est par toutes les siennes.
    func semainesVecues(du debut: String, au fin: String) -> Double {
        var d = debut
        if let premier = premierJourSuivi, MathJS.avant(d, premier) { d = premier }
        guard let n = Jours.ecart(de: d, a: fin) else { return 1 }
        return Swift.max(1, Double(n + 1) / 7)
    }

    /// Le poids et le rythme (kg par semaine) dont Hector parle : ceux que Progrès montre sur 30 jours, au bout de la même ligne. Le
    /// poids visé a ainsi la même date des deux côtés. Rien sans deux pesées dans le mois.
    func poidsDuMois() -> (poids: Double, rythme: Double)? {
        let pesees: [Double?] = (0..<365).reversed().map { k in
            let w = MathJS.nombre(journees[Jours.decaler(aujourdHui, -k)]?["weight"])
            return w.isFinite && w > 0 ? w : nil
        }
        let ligne = Array(Tendance.lisser(pesees).suffix(30))
        guard let poids = ligne.compactMap({ $0 }).last, let rythme = rythmeTendance(ligne) else { return nil }
        return (poids, rythme)
    }

    /// Les protéines à viser par kilo de poids, telles que Progrès les juge : 1,6 g, ou l'objectif du jour s'il est plus bas.
    func seuilProteines(_ poids: Double) -> Double {
        guard Regles.natives, poids > 0 else { return 1.6 }
        return Swift.min(1.6, (cibles(jour: aujourdHui).proteines / poids * 10).rounded(.down) / 10)
    }
}

extension ModeleRepas {
    /// L'heure à partir de laquelle un repas encore vide a pu être sauté.
    nonisolated static let finDuRepas: [String: Double] = ["breakfast": 11, "lunch": 15.5, "snack": 18.5, "dinner": 28]

    /// Ce que chaque repas encore vide peut recevoir (règles de l'app) : ce qui reste à manger, partagé entre eux, chacun selon son
    /// poids dans la journée. Un repas est sauté quand son heure est passée et qu'un repas d'après est noté : sa part va alors aux
    /// autres. L'heure seule n'en dit rien : à 13 h, un petit-déjeuner vide est peut-être seulement à noter, et le déjeuner passait de
    /// 570 à 760 kcal sans que personne n'ait rien fait. Jamais plus de 1,75 fois sa part ordinaire (des repas oubliés ne font pas un
    /// dîner de 1 900 kcal). `heure` : `nil` pour un autre jour qu'aujourd'hui.
    nonisolated static func conseils(cible: Double, mange: Double, vides: [String], heure: Double?) -> [String: Double] {
        let aVenir = vides.filter { m in
            guard let heure, heure >= (finDuRepas[m] ?? 28), let rang = Repas.ordre.firstIndex(of: m) else { return true }
            return Repas.ordre[(rang + 1)...].allSatisfy(vides.contains)
        }
        let total = aVenir.reduce(0.0) { $0 + (partsRepas[$1] ?? 0) }, reste = Swift.max(0, cible - mange)
        guard cible > 0, total > 0 else { return [:] }
        return aVenir.reduce(into: [:]) { r, m in
            let part = partsRepas[m] ?? 0
            r[m] = MathJS.arrondi(Swift.min(reste * part / total, cible * part * 1.75) / 10) * 10
        }
    }
}
