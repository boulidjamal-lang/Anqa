import Foundation

/// Les pesées d'un compte, aux règles de l'app : les voir, les corriger, les effacer ; et celles qu'une balance ou Santé apporte —
/// la première du matin, jamais une pesée effacée, et une question quand l'une est loin du poids habituel.
public enum Pesees {
    /// Une pesée notée, dans la liste.
    public struct Pesee: Equatable, Sendable, Identifiable {
        public var id: String { jour }
        public let jour: String
        public let kg: Double
        /// « Aujourd'hui », « mar. 23 déc. ».
        public let date: String
        /// « 74,2 kg ».
        public let texte: String
        /// L'écart avec la pesée d'avant : « +0,3 », « −0,2 », « = » ; vide pour la première.
        public let ecart: String
    }

    public struct Mois: Equatable, Sendable, Identifiable {
        /// « 2026-12 ».
        public let id: String
        /// « Décembre 2026 ».
        public let titre: String
        public let pesees: [Pesee]
    }

    /// Une pesée lue sur une balance ou dans Santé, avec ce que la balance a mesuré en même temps (masse grasse, muscle, os, eau).
    public struct Lue: Equatable, Sendable {
        public let jour: String
        /// L'heure du jour, de 0 à 24.
        public let heure: Double
        public let kg: Double
        public var composition: [String: Double] = [:]
    }

    /// Une pesée lue trop loin du poids habituel : la personne dit si elle est à elle.
    public struct Douteuse: Equatable, Sendable {
        public let lue: Lue
        /// Le poids habituel à ce moment-là.
        public let repere: Double
        /// Toutes les pesées de ce jour-là : ignorer l'une, c'est les ignorer toutes.
        let duJour: [Double]
    }

    /// La question posée pour une ou plusieurs pesées douteuses.
    public struct Question: Equatable, Sendable {
        public let titre: String
        public let texte: String
        let douteuses: [Douteuse]

        init?(_ douteuses: [Douteuse], aujourdHui: String) {
            guard let premiere = douteuses.first else { return nil }
            self.douteuses = douteuses
            func fr(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 1) }
            if douteuses.count == 1 {
                let d = premiere, ecart = d.lue.kg - d.repere, date = DatesFr.proche(d.lue.jour, aujourdHui: aujourdHui)
                titre = "Cette pesée est à toi ?"
                texte = "\(date) : \(fr(d.lue.kg)) kg, soit \(fr(abs(ecart))) kg de \(ecart > 0 ? "plus" : "moins") que d'habitude (\(fr(d.repere)) kg)."
            } else {
                let kg = douteuses.map(\.lue.kg)
                titre = "Ces pesées sont à toi ?"
                texte = "\(douteuses.count) pesées entre \(fr(kg.min() ?? 0)) et \(fr(kg.max() ?? 0)) kg, loin de ton poids habituel (\(fr(premiere.repere)) kg)."
            }
        }
    }

    /// Avant 4 h du matin, une pesée est encore celle de la veille au soir.
    static let debutDuMatin = 4.0
    /// Loin du poids habituel : plus de 3 kg d'écart, et un kilo de plus par semaine passée depuis la pesée la plus proche.
    static let ecartMax = 3.0
    /// Une pesée effacée est retenue le temps que la balance la redonne (elle est relue sur 90 jours).
    static let memoire = 120
    /// Ce qu'une balance mesure en même temps que le poids.
    static let compositions = ["grassePct", "muscleKg", "osKg", "eauPct"]

    static func pareil(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.05 }

    /// L'ordre de préférence d'un jour : la première du matin, sinon la dernière de la nuit.
    static func avant(_ a: Lue, _ b: Lue) -> Bool {
        let ma = a.heure >= debutDuMatin, mb = b.heure >= debutDuMatin
        if ma != mb { return ma }
        return ma ? a.heure < b.heure : a.heure > b.heure
    }
}

extension Depot {
    // MARK: Les pesées notées

    /// Toutes les pesées, de la plus récente à la plus ancienne, rangées par mois.
    public func pesees(aujourdHui: String) -> [Pesees.Mois] {
        var notees: [(jour: String, kg: Double)] = []
        for (jour, j) in coffre.journees {
            let kg = MathJS.nombre(j["weight"])
            if kg.isFinite && kg > 0 && Jours.ecart(de: jour, a: jour) != nil { notees.append((jour, kg)) }
        }
        notees.sort { MathJS.avant($0.jour, $1.jour) }
        var mois: [(id: String, pesees: [Pesees.Pesee])] = []
        for i in notees.indices.reversed() {
            let (jour, kg) = notees[i]
            var ecart = ""
            if i > 0 {
                let e = MathJS.arrondi((kg - notees[i - 1].kg) * 10) / 10
                ecart = e == 0 ? "=" : (e > 0 ? "+" : "−") + JSONValeur.nombreFr(abs(e), decimales: 1)
            }
            let pesee = Pesees.Pesee(jour: jour, kg: kg, date: DatesFr.proche(jour, aujourdHui: aujourdHui), texte: JSONValeur.nombreFr(kg, decimales: 1) + "\u{a0}kg", ecart: ecart)
            let id = String(jour.prefix(7))
            if mois.last?.id == id { mois[mois.count - 1].pesees.append(pesee) } else { mois.append((id, [pesee])) }
        }
        return mois.map { m in
            let titre = DatesFr.longue(m.id + "-01").split(separator: " ").suffix(2).joined(separator: " ")
            return Pesees.Mois(id: m.id, titre: titre.prefix(1).uppercased() + titre.dropFirst(), pesees: m.pesees)
        }
    }

    /// La pesée d'un jour, prête à être corrigée ou notée après coup : ce qui est noté ce jour-là, sinon le poids connu alors.
    public func saisiePesee(jour: String, aujourdHui: String) -> SaisieRapide {
        let note = MathJS.nombre(coffre.journees[jour]?["weight"], ou: 0)
        let connu = Calculs(coffre: coffre, aujourdHui: aujourdHui).dernierPoidsConnu(jour)
        var s = SaisieRapide(mode: .poids, depart: note > 0 ? note : (connu.isNaN || connu == 0 ? 70 : connu))
        s.jour = jour
        return s
    }

    /// Le poids noté un jour.
    public func pesee(_ jour: String) -> Double? {
        let kg = MathJS.nombre(coffre.journees[jour]?["weight"])
        return kg.isFinite && kg > 0 ? kg : nil
    }

    /// La balance a aussi mesuré la composition du corps ce jour-là (elle part avec la pesée).
    public func compositionLe(_ jour: String) -> Bool {
        guard let m = coffre.profil["mesures"]?[jour]?.objet else { return false }
        return Pesees.compositions.contains { MathJS.nombre(m[$0]) > 0 }
    }

    /// Note une pesée : dans la journée et dans les mesures du profil. L'ancienne valeur du jour, si elle change, n'est plus reprise
    /// d'une balance ; celle-ci, si elle avait été effacée, redevient bonne.
    func noterPesee(_ kg: Double, jour: String) {
        let avant = pesee(jour)
        modifierJournee(jour) { j in j["weight"] = .nombre(kg) }
        modifierProfil { p in
            var mesures = p["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            var duJour = mesures[jour]?.objet ?? [:]
            duJour["poids"] = .nombre(kg)
            mesures[jour] = .objet(duJour)
            p["mesures"] = .objet(mesures)
            if Regles.natives { self.remplacerPesee(&p, jour: jour, avant: avant, apres: kg) }
        }
    }

    /// La pesée d'un jour a changé (ou s'en va) : l'ancienne n'est plus reprise d'une balance ; la nouvelle, si elle avait été
    /// effacée, redevient bonne.
    func remplacerPesee(_ p: inout [String: JSONValeur], jour: String, avant: Double?, apres: Double?) {
        changerRetirees(&p, jour: jour) { l in
            if let apres { l.removeAll { Pesees.pareil($0, apres) } }
            if let avant, apres.map({ !Pesees.pareil(avant, $0) }) ?? true, !l.contains(where: { Pesees.pareil($0, avant) }) { l.append(avant) }
        }
    }

    /// Efface la pesée d'un jour, avec ce que la balance a mesuré en même temps. La balance ou Santé ne la remettront pas.
    public func effacerPesee(jour: String) {
        guard let kg = pesee(jour) else { return }
        modifierJournee(jour) { j in j["weight"] = nil }
        modifierProfil { p in
            var mesures = p["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
            if var m = mesures[jour]?.objet {
                for cle in ["poids"] + Pesees.compositions { m[cle] = nil }
                mesures[jour] = m.isEmpty ? nil : .objet(m)
                p["mesures"] = .objet(mesures)
            }
            self.remplacerPesee(&p, jour: jour, avant: kg, apres: nil)
        }
    }

    // MARK: Les pesées effacées

    /// Les pesées effacées ou ignorées, par jour (`profil.peseesRetirees`) : une balance ne les remet pas.
    var peseesRetirees: [String: [Double]] {
        (coffre.profil["peseesRetirees"]?.objet ?? [:]).mapValues { ($0.liste ?? []).map { MathJS.nombre($0) }.filter { $0 > 0 } }
    }

    private func changerRetirees(_ p: inout [String: JSONValeur], jour: String, _ changer: (inout [Double]) -> Void) {
        var toutes = p["peseesRetirees"]?.objet ?? [:]
        var l = (toutes[jour]?.liste ?? []).map { MathJS.nombre($0) }.filter { $0 > 0 }
        changer(&l)
        toutes[jour] = l.isEmpty ? nil : .liste(l.map { .nombre($0) })
        let limite = Jours.decaler(aujourdHui(), -Pesees.memoire)
        toutes = toutes.filter { !MathJS.avant($0.key, limite) }
        p["peseesRetirees"] = toutes.isEmpty ? nil : .objet(toutes)
    }

    /// Une pesée effacée qu'un autre appareil a remise (l'appli web relit la balance, elle aussi) repart.
    public func oterLesPeseesRetirees() {
        guard Regles.natives else { return }
        for (jour, valeurs) in peseesRetirees {
            if let kg = pesee(jour), valeurs.contains(where: { Pesees.pareil($0, kg) }) { effacerPesee(jour: jour) }
        }
    }

    // MARK: Ce qu'une balance apporte

    /// Range des pesées lues sur une balance ou dans Santé : un jour sans pesée prend la première du matin ; la composition vient de
    /// la même pesée, là où elle manque. Ce qui est noté ne change jamais ; une pesée effacée ne revient pas ; une pesée loin du
    /// poids habituel attend la réponse de la personne. Rend les jours complétés et les pesées douteuses.
    func rangerPesees(_ lues: [Pesees.Lue]) -> (completes: Set<String>, douteuses: [Pesees.Douteuse]) {
        let retirees = peseesRetirees
        var parJour: [String: [Pesees.Lue]] = [:]
        for l in lues where l.kg > 20 && l.kg < 400 {
            if (retirees[l.jour] ?? []).contains(where: { Pesees.pareil($0, l.kg) }) { continue }
            parJour[l.jour, default: []].append(l)
        }
        guard !parJour.isEmpty else { return ([], []) }
        // Le poids habituel : la pesée notée la plus proche dans le temps ; sans aucune, le milieu de ce que la balance a lu.
        let origine = aujourdHui()
        var notees: [(rang: Int, kg: Double)] = coffre.journees.compactMap { jour, j in
            let kg = MathJS.nombre(j["weight"])
            guard kg.isFinite, kg > 0, let rang = Jours.ecart(de: origine, a: jour) else { return nil }
            return (rang, kg)
        }
        let tries = lues.map(\.kg).sorted(), milieu = tries[tries.count / 2]
        func repere(_ jour: String) -> (kg: Double, tolerance: Double) {
            guard let rang = Jours.ecart(de: origine, a: jour), let proche = notees.min(by: { abs($0.rang - rang) < abs($1.rang - rang) }) else { return (milieu, Pesees.ecartMax) }
            return (proche.kg, Pesees.ecartMax + Double(Swift.max(0, abs(proche.rang - rang) - 7)) / 7)
        }
        var mesures = coffre.profil["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
        var poids: [String: Double] = [:], completes = Set<String>(), mesuresChangees = false, douteuses: [Pesees.Douteuse] = []
        for jour in parJour.keys.sorted(by: MathJS.avant) {
            let duJour = (parJour[jour] ?? []).sorted(by: Pesees.avant)
            let choisie: Pesees.Lue
            if let note = pesee(jour) {
                // Déjà notée : la composition vient de la pesée qui lui ressemble, à un kilo près.
                guard let proche = duJour.min(by: { abs($0.kg - note) < abs($1.kg - note) }), abs(proche.kg - note) <= 1 else { continue }
                choisie = proche
            } else {
                let r = repere(jour)
                guard let bonne = duJour.first(where: { abs($0.kg - r.kg) <= r.tolerance }) else {
                    douteuses.append(Pesees.Douteuse(lue: duJour[0], repere: r.kg, duJour: duJour.map(\.kg)))
                    continue
                }
                choisie = bonne
                poids[jour] = bonne.kg
                if let rang = Jours.ecart(de: origine, a: jour) { notees.append((rang, bonne.kg)) }
            }
            if completer(&mesures, jour: jour, avec: choisie, poids: poids[jour] != nil) { mesuresChangees = true; completes.insert(jour) }
        }
        for jour in poids.keys.sorted() { modifierJournee(jour) { $0["weight"] = .nombre(poids[jour] ?? 0) } }
        if mesuresChangees { modifierProfil { $0["mesures"] = .objet(mesures) } }
        return (completes.union(poids.keys), douteuses)
    }

    /// Complète les mesures d'un jour avec une pesée ; rend `true` si quelque chose y a changé.
    private func completer(_ mesures: inout [String: JSONValeur], jour: String, avec l: Pesees.Lue, poids: Bool) -> Bool {
        var m = mesures[jour].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:], change = false
        if poids { m["poids"] = .nombre(l.kg); change = true }
        for (cle, v) in l.composition where m[cle] == nil || m[cle] == .nul { m[cle] = .nombre(v); change = true }
        if change { mesures[jour] = .objet(m) }
        return change
    }

    /// La réponse à « Cette pesée est à toi ? » : gardées, elles remplissent leur jour ; ignorées, elles ne reviennent pas. Un jour pesé
    /// à la main entre-temps garde sa pesée.
    public func repondre(_ q: Pesees.Question, garder: Bool) {
        if garder {
            let aNoter = q.douteuses.filter { pesee($0.lue.jour) == nil }
            guard !aNoter.isEmpty else { return }
            for d in aNoter { modifierJournee(d.lue.jour) { $0["weight"] = .nombre(d.lue.kg) } }
            modifierProfil { p in
                var mesures = p["mesures"].flatMap { $0.estVraiJS ? $0.objet : nil } ?? [:]
                for d in aNoter { _ = self.completer(&mesures, jour: d.lue.jour, avec: d.lue, poids: true) }
                p["mesures"] = .objet(mesures)
            }
        } else {
            modifierProfil { p in
                for d in q.douteuses {
                    self.changerRetirees(&p, jour: d.lue.jour) { l in for kg in d.duJour where !l.contains(where: { Pesees.pareil($0, kg) }) { l.append(kg) } }
                }
            }
        }
    }
}

extension Application {
    /// La question à poser sur les pesées lues trop loin du poids habituel ; `nil` s'il n'y en a pas.
    public var questionPesees: Pesees.Question? {
        var vues: [Pesees.Douteuse] = []
        // La balance Withings écrit aussi dans Santé : la même pesée n'est demandée qu'une fois.
        for d in peseesDouteuses.sorted(by: { $0.key < $1.key }).flatMap(\.value) where !vues.contains(where: { $0.lue.jour == d.lue.jour }) { vues.append(d) }
        return Pesees.Question(vues.sorted { MathJS.avant($0.lue.jour, $1.lue.jour) }, aujourdHui: aujourdHui())
    }

    func noterDouteuses(_ l: [Pesees.Douteuse], de source: String) {
        let nouvelles: [Pesees.Douteuse]? = l.isEmpty ? nil : l
        if peseesDouteuses[source] != nouvelles { peseesDouteuses[source] = nouvelles }
    }

    public func repondrePesees(garder: Bool) {
        guard let q = questionPesees else { return }
        peseesDouteuses = [:]
        depot?.repondre(q, garder: garder)
    }
}
