import Foundation

// Le détail de chaque ligne de Progrès, sur la période choisie : une grande phrase et une petite, un dessin, et ce qu'on peut ouvrir.
// Sur « 30 jours », il dit la même chose que la ligne touchée.

/// Le poids : la courbe et ce qu'il reste jusqu'au drapeau.
public struct DetailPoids: Equatable, Sendable {
    /// La grande phrase, en deux lignes.
    public let titre: String
    /// Ce qui ressort est entre deux paires d'étoiles.
    public let sous: String
    public let courbe: CourbePoids?
    /// Aucune pesée sur la période : ce qu'il faut en dire à la place de la courbe.
    public let vide: String?
    /// « **1,4 kg de moins** en 30 jours. »
    public let evolution: String
    /// Ce qui s'ouvre dessous : « 72 kg », « 8 ce mois-ci », « 18 % », « 84 cm » (vides quand rien n'est noté).
    public let but: String
    public let pesees: String
    public let gras: String
    public let taille: String

    public static let note = "Les points sont tes pesées. Elles bougent d'un jour à l'autre, c'est normal : regarde le trait."
}

/// Les repas : un bâton par jour face à l'idéal, les protéines et l'eau.
public struct DetailRepas: Equatable, Sendable {
    public let titre: String
    public let sous: String
    public let batons: Batons
    /// « **6 jours réussis** sur les 20 que tu as notés. »
    public let compte: String
    /// Le week-end, les jours à moitié notés : ce qu'il y a à en dire.
    public let notes: [String]
    public let proteines: Reperes.Ligne
    public let eau: Reperes.Ligne
}

/// La force : ce que l'on soulevait, ce que l'on soulève.
public struct DetailForce: Equatable, Sendable {
    public struct Leve: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        /// « 55 », ou « 60 × 8 » quand la charge seule ne dit pas ce qui a changé ; vide quand rien n'a changé.
        public let avant: String
        /// Rien à comparer : il vient d'arriver.
        public let nouveau: Bool
        /// « 60 kg » et « × 12 ».
        public let maintenant: String
        public let suite: String
        /// La longueur des deux barres, de 0 à 1.
        public let partAvant: Double
        public let part: Double
    }

    /// La meilleure série d'un exercice, et quand elle a été faite.
    public struct Record: Equatable, Sendable, Identifiable {
        public let id: String
        public let nom: String
        /// « 60 kg × 12 ».
        public let serie: String
        /// « Hier », « lun. 7 déc. ».
        public let quand: String
        /// Battue pendant la période : il faisait moins bien avant.
        public let battu: Bool
    }

    public let titre: String
    public let sous: String
    public let leves: [Leve]
    /// Les records battus sur la période (le dernier devant), puis les meilleures séries des autres exercices (le plus pratiqué devant).
    public let palmares: [Record]
    /// « Battus ce mois-ci ».
    public let titreBattus: String
    /// Ce qui s'ouvre dessous : « 4 ce mois-ci », « 12 ce mois-ci ».
    public let records: String
    public let seances: String
}

/// Le cardio : les minutes de chaque semaine face à l'idéal, et les pas.
public struct DetailCardio: Equatable, Sendable {
    public let titre: String
    public let sous: String
    public let batons: Batons
    /// « **2 semaines réussies** sur 4. »
    public let compte: String
    /// « Cette semaine : **101 min** sur 150. Une sortie suffit. » ; vide pour une période passée.
    public let semaine: String
    public let pas: Reperes.Ligne
}

extension Mots {
    /// « ce mois-ci », « en 3 mois » : après un nombre.
    static func sur(_ p: PeriodeProgres) -> String {
        switch p {
        case .jours7: return "en 7\(nb)jours"
        case .jours30: return "ce mois-ci"
        case .mois3: return "en 3\(nb)mois"
        case .mois6: return "en 6\(nb)mois"
        case .an: return "en un an"
        case .tout: return "en tout"
        case .perso: return "sur la période"
        }
    }
    /// « en 30 jours », « depuis le début » : ce qui a changé.
    static func depuis(_ p: PeriodeProgres) -> String {
        switch p {
        case .jours30: return "en 30\(nb)jours"
        case .tout: return "depuis le début"
        default: return sur(p)
        }
    }
    /// « ven. 5 déc. », « ven. 1er mai ».
    static func jourSemaine(_ d: String) -> String {
        let t = DatesFr.jourCourt(d), k = Calculs.jourSemaine(d).map { DatesFr.joursCourts[$0] + " " } ?? ""
        return k + DatesFr.apresLe(t)
    }
    /// « du 2 au 8 déc. », « du 28 nov. au 4 déc. ».
    static func duAu(_ a: String, _ b: String) -> String {
        let x = DatesFr.apresLe(DatesFr.jourCourt(a)), y = DatesFr.apresLe(DatesFr.jourCourt(b))
        guard a.prefix(7) == b.prefix(7), let j = x.components(separatedBy: nb).first else { return "du \(x) au \(y)" }
        return "du \(j) au \(y)"
    }
    static func s(_ n: Int) -> String { n > 1 ? "s" : "" }
    /// « Aujourd'hui », « Hier », « lun. 7 déc. », « 7 déc. 2025 ».
    static func quand(_ d: String, _ aujourdHui: String) -> String {
        d.prefix(4) == aujourdHui.prefix(4) || (Jours.ecart(de: d, a: aujourdHui) ?? 0) < 60 ? DatesFr.proche(d, aujourdHui: aujourdHui).replacingOccurrences(of: " ", with: nb) : DatesFr.courte(d).replacingOccurrences(of: " ", with: nb)
    }
}

extension LectureProgres {
    /// La période finit aujourd'hui.
    private func finitAujourdHui(_ z: Int) -> Bool { z >= s.taille - 1 }

    /// Les bouts d'un dessin : « 9 nov. », « aujourd'hui ».
    private func bouts(_ a: Int, _ z: Int) -> (debut: String, fin: String) {
        (DatesFr.apresLe(s.dateCourte(a)), finitAujourdHui(z) ? "aujourd'hui" : DatesFr.apresLe(s.dateCourte(z)))
    }

    // MARK: Le poids

    func detailPoids(_ periode: PeriodeProgres) -> DetailPoids {
        let (a, z) = s.bornes(periode), plage = a <= z ? Array(a...z) : [], present = finitAujourdHui(z), ligne = b.ligne().0
        let pesees = plage.compactMap { i in s.peseesSures[i].map { CourbePoids.Pesee(rang: i - a, poids: $0, bulle: "\(Mots.jourSemaine(s.jour(i))) : \(Mots.kg($0))") } }
        let suivi = plage.map { s.ligne[$0] }, connus = suivi.compactMap { $0 }
        var evolution = ""
        if let x = connus.first, let y = connus.last, connus.count >= 7 {
            let d = Mots.un(y) - Mots.un(x)
            evolution = abs(d) < 0.15 ? "**Le même poids** qu'au début." : "**\(Mots.ecart(d)) de \(d < 0 ? "moins" : "plus")** \(Mots.depuis(periode))."
        }
        // La suite jusqu'au but, seulement quand on y va et que la courbe finit aujourd'hui (une semaine à côté de trois mois ne dit rien).
        var projection: CourbePoids.Projection?
        if present, plage.count >= 28, let but = b.but, let r = b.arrivee() { projection = .init(dans: r.dans, but: but, date: DatesFr.apresLe(DatesFr.jourCourt(Jours.decaler(c.aujourdHui, r.dans)))) }
        let (debut, fin) = bouts(a, z)
        let courbe = pesees.isEmpty && connus.isEmpty ? nil : CourbePoids(jours: plage.count, pesees: pesees, ligne: suivi, projection: connus.isEmpty ? nil : projection, debut: debut, fin: fin)
        // Les dernières mesures connues à la fin de la période.
        let gras = (0...Swift.max(0, z)).last { MathJS.nombre(s.grasse[$0] ?? nil) > 0 }.map { Mots.fr(MathJS.nombre(s.grasse[$0] ?? nil)) + Mots.nb + "%" } ?? ""
        let bout = s.jour(z), tours = s.mesures.filter { !MathJS.avant(bout, $0.key) && MathJS.nombre($0.value["tailleCm"]) > 0 }
        let taille = tours.keys.max(by: MathJS.avant).flatMap { tours[$0] }.map { Mots.fr(MathJS.nombre($0["tailleCm"]), 1) + Mots.nb + "cm" } ?? ""
        let combien = plage.filter { s.poids[$0] != nil }.count
        // Une période passée ne parle pas du rythme d'aujourd'hui.
        let titre = present ? ligne.titre : evolution.isEmpty ? "Pas assez de pesées pour le dire" : evolution.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: ".", with: "")
        return DetailPoids(titre: Mots.deuxLignes(titre), sous: present ? ligne.detail : "Du **\(debut)** au **\(fin)**.", courbe: courbe,
                           vide: courbe == nil ? (s.poids.contains { $0 != nil } ? "Aucune pesée sur ces jours-là." : "Ta courbe commence à ta première pesée.") : nil,
                           evolution: present ? evolution : "", but: b.but.map(Mots.kg) ?? "", pesees: combien > 0 ? "\(combien) \(Mots.sur(periode))" : "", gras: gras, taille: taille)
    }

    // MARK: Les repas

    func detailRepas(_ periode: PeriodeProgres) -> DetailRepas {
        let (a, z) = s.bornes(periode), n = z - a + 1
        // La balance d'aujourd'hui ne juge pas une semaine, ni une période passée.
        let repas = self.repas(finitAujourdHui(z) && n >= 28 ? b.ligne().besoin : nil, periode), pleins = repas.notes.pleins
        var notes: [String] = []
        if n <= 35 && !repas.notes.partiels.isEmpty { notes.append("Les bâtons pâles sont des jours à moitié notés : ils ne comptent pas.") }
        if let we = s.ecartWeekEnd(a, z), abs(we.diff) >= 200 {
            notes.append("Le week-end, tu manges **\(Mots.fr(MathJS.arrondi(abs(we.diff) / 10) * 10))\(Mots.nb)kcal de \(we.diff > 0 ? "plus" : "moins")** par jour.")
        }
        let reussis = pleins.filter { s.dansCible[$0] }.count, total = pleins.count
        let compte: String
        if total < 2 { compte = "" }
        else if reussis == total { compte = "**Tes \(total) jours notés** sont tous réussis." }
        else if reussis == 0 { compte = "**Pas encore de jour réussi** sur les \(total) notés." }
        else { compte = "**\(reussis) jour\(Mots.s(reussis)) réussi\(Mots.s(reussis))** sur les \(total) que tu as notés." }
        return DetailRepas(titre: Mots.deuxLignes(repas.ligne.titre), sous: repas.ligne.detail, batons: batonsRepas(a, z, vise: repas.notes.vise), compte: compte, notes: notes, proteines: proteines(repas.notes), eau: eau(periode))
    }

    /// Un bâton par jour jusqu'à cinq semaines, par semaine jusqu'à six mois, par mois au-delà.
    private func batonsRepas(_ a: Int, _ z: Int, vise: Double) -> Batons {
        let bas = 1 - Regles.manque, haut = 1 + (b.objectif == "masse" ? Regles.depassementMasse : Regles.depassement), (debut, fin) = bouts(a, z)
        func kcal(_ x: Double) -> String { Mots.fr(x) + Mots.nb + "kcal" }
        /// La part de l'objectif sur quelques jours : ceux qui comptent.
        func baton(_ jours: [Int], _ quand: String) -> Batons.Baton {
            let l = s.repasNotes(jours)
            guard !l.pleins.isEmpty else { return .init(part: nil, bien: false, compte: false, bulle: "\(quand) : rien de noté") }
            let part = l.mange / l.vise
            return .init(part: part, bien: part >= bas && part <= haut, compte: true, bulle: "\(quand) : \(kcal(l.mange)) par jour")
        }
        var batons: [Batons.Baton] = []
        let n = z - a + 1
        if n <= 35 {
            batons = (a...Swift.max(a, z)).map { i in
                let quand = Mots.jourSemaine(s.jour(i))
                guard s.rempli.indices.contains(i), s.rempli[i], let vise = s.cible[i], vise > 0 else { return .init(part: nil, bien: false, compte: false, bulle: "\(quand) : rien de noté") }
                // Aujourd'hui n'est pas fini ; un jour à moitié noté ne compte pas.
                let compte = s.comptable(i), mange = s.mange(i)
                return .init(part: mange / vise, bien: compte && s.dansCible[i], compte: compte, bulle: "\(quand) : \(kcal(s.consomme[i] ?? 0))" + (compte ? "" : i == s.taille - 1 ? ", pas fini" : ", à moitié noté"))
            }
        } else {
            batons = tranches(a, z).map { baton(Array($0.jours), $0.quand) }
        }
        return Batons(batons: batons, ideal: bas...haut, plafond: 1.25, legende: vise > 0 ? "l'idéal : autour de \(kcal(MathJS.arrondi(vise)))" : "l'idéal", debut: debut, fin: fin)
    }

    /// Les semaines d'une période (comptées depuis sa fin), ou ses mois quand elle est longue.
    private func tranches(_ a: Int, _ z: Int) -> [(jours: ClosedRange<Int>, quand: String)] {
        let n = z - a + 1
        if n <= 190 {
            return (0..<Swift.max(1, n / 7)).reversed().map { k in
                let fin = z - 7 * k, debut = fin - 6
                return (debut...fin, Mots.duAu(s.jour(debut), s.jour(fin)))
            }
        }
        var l: [(jours: ClosedRange<Int>, quand: String)] = []
        for i in a...z {
            let mois = s.jour(i).prefix(7)
            if let d = l.last, s.jour(d.jours.lowerBound).prefix(7) == mois { l[l.count - 1].jours = d.jours.lowerBound...i } else { l.append((i...i, DatesFr.mois[(Int(mois.suffix(2)) ?? 1) - 1])) }
        }
        return l
    }

    private func proteines(_ notes: SeriesProgres.RepasNotes) -> Reperes.Ligne {
        var l = Reperes.Ligne(.proteines, ideal: 0.7...1)
        guard notes.pleins.count >= 3 else {
            l.dire(.neutre, "Pas d'avis", "Note tes repas pour les suivre ici", detail: "")
            return l
        }
        // Ce que Progrès demande : 1,6 g par kilo, ou l'objectif du jour s'il est plus bas ; sans poids connu, l'objectif seul.
        let poids = c.dernierPoids(c.aujourdHui), moyenne = SeriesProgres.moyenne(notes.pleins.map { s.proteines[$0] ?? 0 })
        let demande = poids.map { c.seuilProteines($0) * $0 } ?? SeriesProgres.moyenne(notes.pleins.compactMap { s.cibleP[$0] })
        guard demande > 0, moyenne.isFinite else { return l }
        let manque = MathJS.arrondi(demande) - MathJS.arrondi(moyenne), r = moyenne / demande, g = Mots.nb + "g"
        let place = Mots.placer(r, [0, 1, 1.6], [0.04, 0.72, 0.97]), detail = "**\(Mots.fr(moyenne))\(g)** par jour, il en faudrait \(Mots.fr(demande))."
        if manque <= 0 { l.dire(.bien, "Assez", "\(Mots.fr(moyenne))\(g) par jour : c'est ce qu'il faut", place, detail: detail) }
        else if r >= 0.85 { l.dire(.presque, "Presque", "\(Mots.fr(manque))\(g) de plus par jour et c'est bon", place, detail: detail) }
        else { l.dire(r >= 0.65 ? .presque : .loin, "Trop peu", "Il t'en manque \(Mots.fr(manque))\(g) par jour", place, detail: detail) }
        return l
    }

    private func eau(_ periode: PeriodeProgres) -> Reperes.Ligne {
        var l = Reperes.Ligne(.eau, ideal: 0.7...1)
        let bus = jours(periode).filter { (s.eauBue[$0] ?? 0) > 0 }
        guard bus.count >= 3 else {
            if bus.isEmpty { l.dire(.neutre, "Pas notée", "Note ton eau pour la suivre ici", detail: "") }
            else { l.dire(.neutre, "À suivre", "Encore \(Mots.jours(3 - bus.count)) à noter pour un avis", detail: "") }
            return l
        }
        let bu = SeriesProgres.moyenne(bus.map { Swift.min(s.eauBue[$0] ?? 0, 10_000) }), voulu = SeriesProgres.moyenne(bus.map { s.eauObjectif[$0] })
        guard voulu > 0 else { return l }
        let r = bu / voulu, litres = Mots.fr(bu / 1000, 1) + Mots.nb + "L", verres = MathJS.max(1, MathJS.arrondi((voulu - bu) / 250)), place = Mots.placer(r, [0, 1, 1.6], [0.04, 0.72, 0.97])
        let detail = "**\(litres)** par jour, il en faudrait \(Mots.fr(voulu / 1000, 1))."
        // Un demi-verre près.
        if voulu - bu < 125 { l.dire(.bien, "Assez", "\(litres) par jour : c'est ce qu'il faut", place, detail: detail) }
        else if r >= 0.7 { l.dire(.presque, "Presque", "\(verres == 1 ? "Un verre" : "\(Mots.fr(verres)) verres") de plus et c'est bon", place, detail: detail) }
        else { l.dire(.presque, "Trop peu", "Il t'en manque \(Mots.fr(verres)) verres par jour", place, detail: detail) }
        return l
    }

    // MARK: La force

    func detailForce(_ periode: PeriodeProgres) -> DetailForce {
        let f = force(periode), (a, z) = s.bornes(periode), debut = periode == .tout ? "0000-01-01" : s.jour(a), fin = s.jour(z)
        let sommet = f.leves.flatMap { [$0.maintenant.valeur, $0.avant?.valeur ?? 0] }.max() ?? 1
        let leves: [DetailForce.Leve] = f.leves.map { l in
            let exo = carnet.trouver(l.id), m = l.maintenant, id = MathJS.cle(l.id), nom = nomExercice(l.id)
            let part = m.valeur / sommet * 0.94, partAvant = (l.avant?.valeur ?? 0) / sommet * 0.94
            func reps(_ x: Carnet.Meilleur) -> String { "×\(Mots.nb)\(MathJS.cle(x.reps))" }
            if Mesure(exo).aPart {
                let texte = Series.texte(exo, poids: m.poids, reps: m.reps), avant = l.avant.map { Series.texte(exo, poids: $0.poids, reps: $0.reps) } ?? ""
                return .init(id: id, nom: nom, avant: avant == texte ? "" : avant, nouveau: l.avant == nil, maintenant: texte, suite: "", partAvant: partAvant, part: part)
            }
            // La charge seule suffit quand elle va dans le même sens que la force ; sinon, les répétitions aussi.
            let kg = MathJS.nombre(m.poids)
            let avant = l.avant.map { x -> String in
                let k = MathJS.nombre(x.poids), nu = Mots.fr(k, 1)
                return m.valeur == x.valeur && k == kg ? "" : (kg - k) * (m.valeur - x.valeur) > 0 ? nu : "\(nu)\(Mots.nb)\(reps(x))"
            }
            return .init(id: id, nom: nom, avant: avant ?? "", nouveau: l.avant == nil, maintenant: Mots.fr(kg, 1) + Mots.nb + "kg", suite: reps(m), partAvant: partAvant, part: part)
        }
        let palmares = self.palmares(debut, fin), battus = palmares.filter(\.battu).count
        return DetailForce(titre: Mots.deuxLignes(f.ligne.titre), sous: f.ligne.detail, leves: leves, palmares: palmares, titreBattus: "Battus \(Mots.sur(periode))",
                           records: battus > 0 ? "\(battus) \(Mots.sur(periode))" : "", seances: f.seances > 0 ? "\(f.seances) \(Mots.sur(periode))" : "")
    }

    /// Le nom d'un exercice ; plus dans la bibliothèque, il garde celui noté dans sa séance.
    private func nomExercice(_ id: JSONValeur) -> String {
        carnet.trouver(id)?.nom ?? carnet.historique.lazy.flatMap { Carnet.exercices($0) }.first { $0["exerciceId"] == id && MathJS.vrai($0["nom"]) }.map { MathJS.cle($0["nom"]) } ?? "Exercice supprimé"
    }

    /// La meilleure série de chaque exercice à la fin de la période. Un record battu : elle date de la période, et l'exercice avait été
    /// fait avant (la première fois n'en est pas un). À série égale, la première garde le record.
    private func palmares(_ debut: String, _ fin: String) -> [DetailForce.Record] {
        /// Un exercice : ses meilleures séries, séance après séance.
        struct Suivi {
            let exo: Exercice?
            var faites: [(jour: String, m: Carnet.Meilleur)] = []
            /// Le rang de la dernière séance lue.
            var derniere = -1
        }
        var suivis: [JSONValeur: Suivi] = [:], ordre: [JSONValeur] = []
        // De la plus ancienne séance à la plus récente (l'historique commence par la dernière).
        let seances = carnet.historique.reversed().map { (jour: Self.jour($0), h: $0) }.filter { Jours.numero($0.jour) != nil && !MathJS.avant(fin, $0.jour) }
            .enumerated().sorted { $0.element.jour != $1.element.jour ? MathJS.avant($0.element.jour, $1.element.jour) : $0.offset < $1.offset }.map(\.element)
        for (rang, (jour, h)) in seances.enumerated() {
            // Chaque série n'est lue qu'une fois : des années de séances tiennent en quelques millisecondes.
            for e in Carnet.exercices(h) {
                guard let id = e["exerciceId"] else { continue }
                if suivis[id] == nil { suivis[id] = Suivi(exo: carnet.trouver(id)) }
                var x = suivis[id]!, best = x.derniere == rang ? x.faites.last?.m : nil
                for s in Carnet.series(e) where Carnet.fait(s) {
                    let v = Series.valeur(x.exo, poids: s["poids"], reps: s["reps"])
                    if v.isFinite, v > best?.valeur ?? 0 { best = .init(valeur: v, poids: s["poids"], reps: s["reps"], date: h["date"]) }
                }
                guard let best else { continue }
                if x.faites.isEmpty { ordre.append(id) }
                // Le même exercice deux fois dans une séance : une seule fois ici.
                if x.derniere == rang { x.faites[x.faites.count - 1].m = best } else { x.faites.append((jour, best)) }
                x.derniere = rang
                suivis[id] = x
            }
        }
        var records: [(r: DetailForce.Record, jour: String, fois: Int)] = []
        for id in ordre {
            guard let suivi = suivis[id] else { continue }
            var faites = suivi.faites
            let fois = faites.count, valeurs = faites.map(\.m.valeur).sorted()
            // La charge qui étonne la page n'est pas un record.
            if fois >= 4, let haut = valeurs.last, haut > 1.5 * valeurs[fois - 2] { faites.removeAll { $0.m.valeur == haut } }
            var best = faites[0]
            for x in faites.dropFirst() where x.m.valeur > best.m.valeur { best = x }
            let battu = !MathJS.avant(best.jour, debut) && faites.contains { MathJS.avant($0.jour, debut) }
            let serie = Series.texte(suivi.exo, poids: best.m.poids, reps: best.m.reps).replacingOccurrences(of: " ", with: Mots.nb)
            records.append((.init(id: MathJS.cle(id), nom: nomExercice(id), serie: serie, quand: Mots.quand(best.jour, c.aujourdHui), battu: battu), best.jour, fois))
        }
        return records.enumerated().sorted { a, b in
            let (x, y) = (a.element, b.element)
            if x.r.battu != y.r.battu { return x.r.battu }
            if x.r.battu, x.jour != y.jour { return MathJS.avant(y.jour, x.jour) }
            return x.fois != y.fois ? x.fois > y.fois : a.offset < b.offset
        }.map(\.element.r)
    }

    // MARK: Le cardio

    func detailCardio(_ periode: PeriodeProgres) -> DetailCardio {
        let l = cardio(periode), (a, z) = s.bornes(periode), n = z - a + 1, cible = Cardio.objectif.cible, nb = Mots.nb
        func minutes(_ jours: ClosedRange<Int>) -> Double { jours.reduce(0) { $0 + (l.parJour[s.jour($1)] ?? 0) } }
        func dit(_ m: Double) -> String { m > 0 ? Mots.fr(m) + nb + "min" : "rien" }
        let (debut, fin) = bouts(a, z)
        let batons: Batons, compte: String
        if n < 28 {
            // Moins de quatre semaines : chaque jour, sans avis (l'objectif est celui d'une semaine).
            let parJour = (a...Swift.max(a, z)).map { i in minutes(i...i) }, plafond = Swift.max(45, parJour.max() ?? 0) * 1.1
            batons = Batons(batons: parJour.enumerated().map { k, m in .init(part: m > 0 ? m : nil, bien: true, compte: true, bulle: "\(Mots.jourSemaine(s.jour(a + k))) : \(dit(m))") }, ideal: nil, plafond: plafond, legende: "", debut: debut, fin: fin)
            let faits = parJour.filter { $0 > 0 }.count
            compte = faits > 0 ? "**\(faits) jour\(Mots.s(faits)) de cardio** en \(Mots.jours(n))." : ""
        } else {
            // Une semaine par bâton ; un mois quand la période est longue, ramené à la semaine.
            let t = tranches(a, z).map { ($0.quand, minutes($0.jours) / Swift.max(1, Double($0.jours.count) / 7)) }, semaines = n <= 190
            let commence = c.premierJourSuivi ?? c.aujourdHui, vecues = tranches(a, z).filter { !MathJS.avant(s.jour($0.jours.upperBound), commence) }.count
            batons = Batons(batons: t.map { .init(part: $0.1 > 0 ? $0.1 / cible : nil, bien: $0.1 >= cible, compte: true, bulle: "\($0.0) : \(dit(MathJS.arrondi($0.1)))" + (semaines || $0.1 <= 0 ? "" : " par semaine")) }, ideal: 1...1.6, plafond: 1.6,
                            legende: "l'idéal : dès \(Mots.fr(cible))\(nb)min\(semaines ? "" : " par semaine")", debut: debut, fin: fin)
            let r = t.filter { $0.1 >= cible }.count, quoi = semaines ? "semaine" : "mois", pluriel = semaines ? Mots.s(r) : ""
            compte = l.minutes <= 0 ? "" : r == 0 ? "**Pas encore de \(quoi) réussi\(semaines ? "e" : "")** sur \(vecues)." : "**\(r) \(quoi)\(pluriel) réussi\(semaines ? "e" : "")\(Mots.s(r))** sur \(Swift.max(r, vecues))."
        }
        var semaine = ""
        if finitAujourdHui(z) {
            let lundi = Calculs.lundiDe(c.aujourdHui), faites = MathJS.arrondi(l.parJour.filter { !MathJS.avant($0.key, lundi) }.values.reduce(0, +)), reste = cible - faites
            semaine = reste <= 0 ? "Cette semaine : **\(Mots.fr(faites))\(nb)min**. C'est fait, le reste est du bonus." : "Cette semaine : **\(Mots.fr(faites))\(nb)min** sur \(Mots.fr(cible))." + (reste <= 40 ? " Une sortie suffit." : "")
        }
        return DetailCardio(titre: Mots.deuxLignes(l.ligne.titre), sous: l.ligne.detail, batons: batons, compte: compte, semaine: semaine, pas: pas(l.pas))
    }

    private func pas(_ moyenne: Double?) -> Reperes.Ligne {
        var l = Reperes.Ligne(.pas, ideal: 0.74...1)
        guard let pas = moyenne else {
            l.dire(.neutre, "Pas notés", "Relie Apple Santé pour les suivre ici", detail: "")
            return l
        }
        let r = pas / Self.pasIdeal, place = Mots.placer(r, [0, 1, 2], [0.04, 0.74, 0.95]), dit = Mots.fr(pas)
        if r >= 1 { l.dire(.bien, "Bien", "\(dit) pas par jour", place, detail: "") }
        else { l.dire(r >= 0.5 ? .presque : .loin, r >= 0.75 ? "Presque" : "Trop peu", "\(dit) pas par jour, vise \(Mots.fr(Self.pasIdeal))", place, detail: "") }
        return l
    }
}
