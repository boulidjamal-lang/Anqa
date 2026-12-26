import Foundation

/// Progrès › Résumé, tel qu'il s'affiche : la période en une phrase et la courbe de poids (avec sa projection), quatre
/// chiffres (poids, calories, volume de musculation, cardio), la maintenance réelle, ce qui a bougé, la régularité
/// (`renderResumeProgres`).
public struct ProgresResume: Equatable, Sendable {
    /// Un point de la courbe, dans le repère de son dessin (358 × 132).
    public struct Point: Equatable, Sendable {
        public let x: Double
        public let y: Double
    }

    /// La courbe de poids du héros : pesées en points, tendance en ligne, projection en pointillés jusqu'au poids visé
    /// (ou quatre semaines au rythme actuel).
    public struct Courbe: Equatable, Sendable {
        public static let largeur = 358.0, hauteur = 132.0
        public let pesees: [Point]
        public let tendance: [Point]
        public let derniere: Point
        /// Le bout de la projection, et ce qu'elle dit (« 72 kg », « 14 déc. » ou « dans 28 j »).
        public let projection: Point?
        /// Où s'écrit la dernière date (« aujourd'hui » ou le dernier jour de la période).
        public let abscisseFin: Double
        public let valeurProjection: String
        public let dateProjection: String
        public let debut: String
        public let fin: String
        /// Le dessin légendé « aujourd'hui » quand il y a une projection, la date de fin sinon.
        public let avecProjection: Bool
        public let description: String
    }

    /// Ce que dit le petit dessin d'une tuile.
    public enum Mini: Equatable, Sendable {
        case rien
        case courbe([Double])
        /// Une jauge pleine à tant (de 0 à 1).
        case jauge(Double)
        case barres([Double], objectif: Double?)
    }

    public struct Tuile: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        public let unite: String
        public let evolution: String
        /// « bon », « mauvais » ou rien.
        public let sens: String
        public let mini: Mini
        /// L'onglet que la tuile ouvre.
        public let onglet: String
    }

    public struct Maintenance: Equatable, Sendable {
        /// Calculée, ou encore « Bientôt ».
        public let calculee: Bool
        public let titre: String
        public let valeur: String
        public let texte: String
        /// L'anneau : la part de la maintenance qu'on mange (de 0 à 1), et ce qu'il dit.
        public let part: Double
        public let anneau: String
        /// Ce qu'ouvre le toucher de la carte : le calcul pas à pas, avec les chiffres de la personne.
        public let explication: ExplicationMaintenance
    }

    public struct Fait: Equatable, Sendable, Identifiable {
        public var id: String { gras + suite }
        public let icone: String
        /// « or », « violet », « rouge », « vert », « orange ».
        public let teinte: String
        public let gras: String
        public let suite: String
        public let sous: String
    }

    public struct Jour: Equatable, Sendable, Identifiable {
        public var id: String { jour }
        public let jour: String
        public let repas: Bool
        public let seance: Bool
        public let texte: String
    }

    public enum Action: String, Equatable, Sendable {
        case poidsVise, poids
    }

    public let titre: String
    public let phrase: String
    /// Sous la phrase : la projection, ou une invitation (`action`) dont `texteAction` est le bouton.
    public let sous: String
    public let action: Action?
    public let texteAction: String
    public let courbe: Courbe?
    public let force: String
    public let joursDansLaCible: String
    public let tuiles: [Tuile]
    public let maintenance: Maintenance
    public let faits: [Fait]
    /// « 🔥 12 jours » ; vide sans série en cours.
    public let serie: String
    public let serieSuite: String
    public let calendrier: [Jour]
    public let legendeRepas: String
    public let legendeSeance: String
    public let noteCalendrier: String

    public static let titreFaits = "Ce qui a bougé"
    public static let titreRegularite = "Régularité"
    public static let legendeRien = "Rien"
}

extension SeriesProgres {
    /// La date d'un jour, écrite comme dans les dessins de Progrès (`dateCourtePg`).
    func dateCourte(_ i: Int) -> String { DatesFr.courtePg(jour(i), aujourdHui: aujourdHui) }

    /// Les mesures de masse grasse entre deux jours du graphique (`pointsGrasStats`).
    func pointsGras(_ i0: Int, _ i1: Int) -> [(Double, Double?, Double)] {
        var pts: [(Double, Double?, Double)] = []
        for i in i0...Swift.max(i0, i1) where i1 >= i0 {
            guard let m = mesures[jour(i)], MathJS.vrai(m), MathJS.nombre(m["grassePct"]) > 0 else { continue }
            let p: Double? = MathJS.nombre(m["poids"]) > 0 ? MathJS.nombre(m["poids"]) : poids[i]
            if let p, p > 0 { pts.append((Double(i), p, MathJS.nombre(m["grassePct"]))) }
        }
        return pts
    }

    /// Ce que mange la personne par rapport à ce que son corps dépense, d'après ses pesées et ses repas notés
    /// (`maintenanceSur`) : de quoi la calculer, ou ce qu'il manque.
    struct MaintenanceSur {
        var pesees = 0, jours = 0, joursNotes = 0
        var manque = 0
        var kcal: Double?
        var compo = false
        /// Ce que la personne a mangé en moyenne (arrondi), la variation de sa tendance de poids, les deux bouts de la fenêtre
        /// (rangs dans la série) et ce que la composition corporelle en dit.
        var moyConso = 0.0, delta = 0.0
        var debut = 0, fin = 0
        var detail = Calculs.CompoGrasMaigre()
    }

    static let maintenanceJoursMin = 14, maintenanceRepasMin = 10, maintenanceNbPesees = 4

    func maintenanceSur(_ s: Int, _ e: Int) -> MaintenanceSur {
        let lisse = moyenneGlissante(poids, 7)
        var i0 = -1, i1 = -1
        for i in s...Swift.max(s, e) where e >= s { if lisse[i] != nil { if i0 < 0 { i0 = i }; i1 = i } }
        var m = MaintenanceSur()
        m.pesees = e >= s ? poids[s...e].filter { $0 != nil }.count : 0
        m.jours = i0 >= 0 ? i1 - i0 : 0
        let remplis = i0 >= 0 ? Array(i0...i1).filter(comptable) : []
        m.joursNotes = remplis.count
        if m.jours < Self.maintenanceJoursMin || remplis.count < Self.maintenanceRepasMin || m.pesees < Self.maintenanceNbPesees {
            m.manque = Swift.max(Self.maintenanceJoursMin - m.jours, Self.maintenanceRepasMin - remplis.count, 0)
            return m
        }
        let moyConso = remplis.reduce(0.0) { $0 + (consomme[$1] ?? 0) } / Double(remplis.count)
        let delta = (lisse[i1] ?? 0) - (lisse[i0] ?? 0)
        let detail = Calculs.partGrasMaigreDetail(pentePoids: delta / Double(m.jours), points: pointsGras(i0, i1), fenetre: Double(m.jours))
        let kcal = moyConso - (detail.kcalJour ?? delta * Calculs.kcalParKg / Double(m.jours))
        m.kcal = MathJS.arrondi(kcal / 10) * 10
        m.compo = detail.kcalJour != nil
        m.moyConso = MathJS.arrondi(moyConso)
        m.delta = delta
        m.debut = i0
        m.fin = i1
        m.detail = detail
        return m
    }
}

extension Calculs {
    /// Progrès › Résumé sur une période.
    public func progresResume(_ series: SeriesProgres, _ periode: PeriodeProgres, carnet: Carnet) -> ProgresResume {
        func js(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        func fr(_ x: Double, _ d: Int = 1) -> String { JSONValeur.nombreFr(x, decimales: d) }
        let (s, e) = series.bornes(periode), n = e - s + 1
        let b = series.bilan(s, e)
        let bp = series.precedente(periode).map { series.bilan($0.s, $0.e) }
        let tout = periode == .tout
        let debutMuscu = tout ? "0000-01-01" : series.jour(s), finMuscu = series.jour(e)
        let (seances, avant) = carnet.seancesPeriode(debut: debutMuscu, fin: finMuscu)
        let f = carnet.evolutionForce(seances, avant)
        let pr = series.projection(b)
        let objectif = dernierObjectifConnu(aujourdHui).texte ?? ""
        let nbSeances = seances.count

        // La période en une phrase.
        func phrase() -> String {
            if let r = b.rythmeSemaine, b.pesees >= 2, b.poidsRef > 0 {
                let pct = abs(r) / b.poidsRef * 100, x = fr(MathJS.max(0.1, abs(r)), 1)
                let forceOk = f.map { $0.pct >= -0.02 } ?? false, forceHausse = f.map { $0.pct >= 0.02 } ?? false
                if pct < 0.15 { return forceHausse ? "Poids stable et force en hausse : tu progresses." : "Ton poids est stable sur la période." }
                if r < 0 { return f != nil ? (forceOk ? "Tu perds \(x) kg par semaine sans perdre de force." : "Tu perds \(x) kg par semaine, mais ta force baisse un peu.") : "Tu perds \(x) kg par semaine." }
                return forceHausse ? "Tu prends \(x) kg par semaine et ta force monte." : "Tu prends \(x) kg par semaine."
            }
            if nbSeances > 0 || b.joursRemplis > 0 { return "\(nbSeances) séance\(nbSeances > 1 ? "s" : "") de muscu et \(b.dansLaCible) jour\(b.dansLaCible > 1 ? "s" : "") dans ta cible." }
            return "Note tes repas, tes pesées et tes séances : ta période se résumera ici."
        }

        // Le héros : sa phrase, ce qu'on peut en faire, sa courbe.
        let projection = series.texte(pr)
        var sous: String, action: ProgresResume.Action?, texteAction = ""
        if b.pesees >= 2 {
            if !projection.isEmpty { sous = projection; action = nil } else { action = .poidsVise; texteAction = "Fixe un poids visé"; sous = " pour voir quand tu l'atteins." }
        } else {
            action = .poids; texteAction = "Pèse-toi"; sous = " au moins deux fois sur la période pour voir ta tendance."
        }
        let courbe = b.pesees >= 2 ? courbeHeros(series, s, e, pr) : nil

        // Les quatre tuiles.
        let lisse = moyenneGlissante(series.poids, 7)
        func bonSens(_ d: Double?) -> String {
            guard let d, !(abs(d) < 0.1) else { return "" }
            if d < 0 && perteDeconseillee(dernierPoidsConnu(aujourdHui)) { return "" }
            if objectif == "seche" || objectif == "recomposition" { return d < 0 ? "bon" : "mauvais" }
            return objectif == "masse" ? (d > 0 ? "bon" : "mauvais") : ""
        }
        let premierLundi = tout ? series.jour(s) : debutMuscu
        var lundis: [String] = []
        do {
            var courant = Calculs.lundiDe(finMuscu)
            let premier = Calculs.lundiDe(premierLundi)
            while !MathJS.avant(courant, premier) && lundis.count < 8 { lundis.insert(courant, at: 0); courant = Jours.decaler(courant, -7) }
        }
        let volSemaines = lundis.map { l in seances.filter { Calculs.lundiDe($0["date"]?.chaineJS ?? "") == l }.reduce(0.0) { $0 + Carnet.volume($1) } }
        let volume = seances.reduce(0.0) { $0 + Carnet.volume($1) }
        let volumeAvant = avant.map { $0.reduce(0.0) { $0 + Carnet.volume($1) } }
        let pctVolume: Double? = volumeAvant.flatMap { $0 > 0 ? MathJS.arrondi((volume - $0) / $0 * 100) : nil }
        let cardioToutes = seancesCardio(ouvertesDepuis: series.jour(0))
        let cardioPeriode = cardioToutes.filter { !MathJS.avant($0.jour, debutMuscu) && !MathJS.avant(finMuscu, $0.jour) }
        let cardioSemaines = lundis.map { l in cardioPeriode.filter { Calculs.lundiDe($0.jour) == l }.reduce(0.0) { $0 + Cardio.minutesEquiv($1.w) } }
        let cardioMoyenne = MathJS.arrondi(cardioPeriode.reduce(0.0) { $0 + Cardio.minutesEquiv($1.w) } / (Regles.natives ? semainesVecues(du: debutMuscu, au: finMuscu) : MathJS.max(1, Double(n) / 7)))
        let cible = Cardio.objectif.cible
        let parts = lisse[s...e].compactMap { $0 }
        let tuiles = [
            ProgresResume.Tuile(titre: "Poids", valeur: b.poidsFin.map { fr(MathJS.arrondi($0 * 10) / 10) } ?? "—", unite: b.poidsFin != nil ? "kg" : "",
                                evolution: b.deltaPoids.map { ($0 < 0 ? "↘ " : $0 > 0 ? "↗ " : "") + texteSigne($0, " kg") } ?? "pas de tendance", sens: bonSens(b.deltaPoids),
                                mini: parts.count >= 2 ? .courbe(parts) : .rien, onglet: "poids"),
            ProgresResume.Tuile(titre: "Calories / jour", valeur: b.joursRemplis > 0 ? fr(b.moyConso, 0) : "—", unite: b.joursRemplis > 0 ? "kcal" : "",
                                evolution: b.joursRemplis > 0 ? "objectif moyen \(fr(b.moyCible, 0))" + (b.moyCible != 0 ? " · " + texteSigne((b.moyConso - b.moyCible) / b.moyCible * 100, "\u{a0}%", decimales: 0) : "") : "aucun repas noté",
                                sens: "", mini: b.joursRemplis > 0 ? .jauge(b.moyCible > 0 ? MathJS.max(0, MathJS.min(1, b.moyConso / b.moyCible)) : 0) : .rien, onglet: "nutrition"),
            ProgresResume.Tuile(titre: "Volume muscu", valeur: volume >= 1000 ? fr(MathJS.arrondi(volume / 100) / 10) : fr(MathJS.arrondi(volume), 0), unite: volume >= 1000 ? "t" : "kg",
                                evolution: pctVolume.map { ($0 >= 0 ? "↗ +" : "↘ −") + js(abs($0)) + " %" } ?? "\(nbSeances) séance\(nbSeances > 1 ? "s" : "")",
                                sens: pctVolume.map { $0 >= 0 ? "bon" : "mauvais" } ?? "", mini: .barres(volSemaines, objectif: nil), onglet: "muscu"),
            ProgresResume.Tuile(titre: "Cardio / semaine", valeur: fr(cardioMoyenne, 0), unite: "min", evolution: "objectif \(js(cible)) min", sens: cardioMoyenne >= cible ? "bon" : "mauvais",
                                mini: .barres(cardioSemaines, objectif: cible), onglet: "activite")
        ]

        // La maintenance réelle : la même quelle que soit la période (ses trois mois, davantage s'il manque des pesées) ;
        // ce qu'on en mange, lui, est celui de la période.
        var mt = series.maintenanceSur(Swift.max(0, e - 91 + 1), e), mois = 3
        if !((mt.kcal ?? 0) != 0 || Swift.max(0, e - 91 + 1) == 0) {
            for (jours, m) in [(182, 6), (365, 12)] {
                let debut = Swift.max(0, e - jours + 1)
                mt = series.maintenanceSur(debut, e)
                mois = m
                if (mt.kcal ?? 0) != 0 || debut == 0 { break }
            }
        }
        let fenetre = e >= series.taille - 1 ? "tes \(mois) derniers mois" : "les \(mois) mois jusqu'au \(series.dateCourte(e))"
        let pctMaint: Double? = (mt.kcal ?? 0) != 0 && b.joursRemplis > 0 ? MathJS.arrondi(b.moyConso / (mt.kcal ?? 1) * 100) : nil
        let maintenance: ProgresResume.Maintenance
        if let kcal = mt.kcal, kcal != 0 {
            let periodeLibelle = n == 1 ? "Ce jour-là" : "Sur ces \(n) jours"
            let suite: String
            if let pctMaint {
                suite = "\(periodeLibelle), tu manges \(js(pctMaint))\u{a0}% de ta maintenance" + (b.rythmeSemaine.map { " → " + texteSigne($0, " kg par semaine", decimales: 1) } ?? "") + "."
            } else {
                suite = "Pas de journée notée en entier sur " + (n == 1 ? "ce jour" : "ces \(n) jours") + "."
            }
            maintenance = ProgresResume.Maintenance(calculee: true, titre: "Ta maintenance réelle", valeur: fr(kcal, 0) + " kcal",
                                                    texte: "Calculée sur \(fenetre) (pesées\(mt.compo ? ", masse grasse" : ""), repas notés), pas sur une formule. " + suite,
                                                    part: Swift.max(0, Swift.min(1, (pctMaint ?? 0) / 100)), anneau: pctMaint.map { js($0) + " %" } ?? "–",
                                                    explication: ExplicationMaintenance.calculee(mt, mois: mois, b: b, n: n, series: series, e: e, seuil: seuilProteines(b.poidsRef)))
        } else {
            let reste = SeriesProgres.maintenanceNbPesees - mt.pesees
            maintenance = ProgresResume.Maintenance(calculee: false, titre: "Ta maintenance réelle", valeur: "Bientôt",
                                                    texte: (mt.manque != 0 ? "Encore \(mt.manque) jour\(mt.manque > 1 ? "s" : "") de repas notés et \(SeriesProgres.maintenanceNbPesees) pesées" : "Encore \(reste) pesée\(reste > 1 ? "s" : "")")
                                                        + " pour la calculer d'après ta balance.", part: 0, anneau: "…",
                                                    explication: ExplicationMaintenance.aVenir(mt, series: series, e: e))
        }

        // Ce qui a bougé : trois faits au plus.
        var faits: [ProgresResume.Fait] = []
        let ancien = carnet.historique.filter { MathJS.avant($0["date"]?.chaineJS ?? "undefined", tout ? "9999" : debutMuscu) }
        var ids: [JSONValeur] = []
        for h in seances { for x in Carnet.exercices(h) { if let id = x["exerciceId"], !ids.contains(id) { ids.append(id) } } }
        let records = ids.enumerated().compactMap { rang, id -> (rang: Int, id: JSONValeur, b: Carnet.Meilleur)? in
            guard let m = carnet.meilleur(id, dans: seances), let a = carnet.meilleur(id, dans: ancien), m.valeur > a.valeur else { return nil }
            return (rang, id, m)
        }.sorted { x, z in x.b.valeur != z.b.valeur ? x.b.valeur > z.b.valeur : x.rang < z.rang }
        if !records.isEmpty {
            let noms = records.prefix(3).map { r -> String in
                let exo = carnet.trouver(r.id)
                return (exo?.nom ?? MathJS.cle(r.id)) + " " + (Mesure(exo).aPart ? Series.texte(exo, poids: r.b.poids, reps: r.b.reps) : "\(fr(MathJS.nombre(r.b.poids))) kg × \(MathJS.cle(r.b.reps))")
            }
            faits.append(ProgresResume.Fait(icone: "🏆", teinte: "or", gras: "\(records.count) record\(records.count > 1 ? "s" : "")", suite: " sur la période", sous: noms.joined(separator: " · ")))
        }
        if let we = series.ecartWeekEnd(s, e), abs(we.diff) >= 200 {
            faits.append(ProgresResume.Fait(icone: "🍕", teinte: "violet", gras: "Le week-end : " + texteSigne(we.diff, " kcal", decimales: 0), suite: " par jour",
                                            sous: we.diff > 0 && we.horsCibleWe > 0 ? "C'est ce qui fait sortir \(we.horsCibleWe) de tes \(we.horsCible) jours hors cible." : "Par rapport à tes jours de semaine."))
        }
        if seances.count >= 2 {
            // Les séries par semaine et par muscle, en moyenne sur la période (douze semaines au plus).
            var semaines: [String] = []
            do {
                var courant = Calculs.lundiDe(finMuscu)
                let premier = Calculs.lundiDe(premierLundi)
                while !MathJS.avant(courant, premier) && semaines.count < 12 { semaines.insert(courant, at: 0); courant = Jours.decaler(courant, -7) }
            }
            var moyenne: [String: Double] = [:]
            for l in semaines { for (g, v) in carnet.seriesSemaine(lundi: l).groupes { moyenne[g, default: 0] += v } }
            if !semaines.isEmpty { for g in Array(moyenne.keys) { moyenne[g] = (moyenne[g] ?? 0) / Double(semaines.count) } }
            if Regles.natives {
                // Les jours vraiment vécus, douze semaines au plus : la semaine qui commence ne compte plus pour zéro.
                let depuis = Jours.decaler(finMuscu, -83), du = MathJS.avant(debutMuscu, depuis) ? depuis : debutMuscu
                moyenne = carnet.series(du: du, au: finMuscu).groupes.mapValues { $0 / semainesVecues(du: du, au: finMuscu) }
            }
            let seuils = { (g: String) in ZonesVolume.seuils(g, profil: carnet.profil) }
            let faibles = ProgresZones.grands.enumerated().filter { seuils($0.element) != nil && (moyenne[$0.element] ?? 0) < (seuils($0.element)?.mev ?? 0) }.sorted { a, z in
                let ra = (moyenne[a.element] ?? 0) / (seuils(a.element)?.mev ?? 1), rz = (moyenne[z.element] ?? 0) / (seuils(z.element)?.mev ?? 1)
                return ra != rz ? ra < rz : a.offset < z.offset
            }.prefix(2).map(\.element)
            if let premier = faibles.first {
                let noms = faibles.map { Bibliotheque.nomGroupe($0) }, v = moyenne[premier] ?? 0
                let serie = "\(ZonesVolume.formatSeries(v)) série\(v >= 2 ? "s" : "")", minimum = js(seuils(premier)?.mev ?? 0)
                faits.append(ProgresResume.Fait(icone: "⚠️", teinte: "rouge", gras: noms.joined(separator: " et "), suite: " en retrait",
                                                sous: Regles.natives ? "\(noms[0]) : \(serie) par semaine en moyenne. Vise au moins \(minimum)."
                                                    : "\(serie) / semaine en moyenne pour \(noms[0].lowercased()) : vise au moins \(minimum)."))
            }
        }
        if let proteines = b.protParKg {
            let pk = fr(MathJS.arrondi(proteines * 10) / 10), seuil = seuilProteines(b.poidsRef)
            faits.append(proteines >= seuil
                ? ProgresResume.Fait(icone: "🥩", teinte: "vert", gras: "Protéines : \(pk) g/kg", suite: " en moyenne", sous: "Dans la cible \(b.dansLaCible) jour\(b.dansLaCible > 1 ? "s" : "") sur \(b.joursRemplis).")
                : ProgresResume.Fait(icone: "🥩", teinte: "orange", gras: "Protéines : \(pk) g/kg", suite: " en moyenne", sous: "Vise au moins \(fr(seuil)) g/kg pour garder et construire ton muscle."))
        }
        if let bp, bp.joursRemplis > 0, b.joursRemplis > 0, faits.count < 3 {
            let d = b.dansLaCible - bp.dansLaCible
            if d != 0 { faits.append(ProgresResume.Fait(icone: "🎯", teinte: d > 0 ? "vert" : "orange", gras: "\(b.dansLaCible) jours dans ta cible", suite: "", sous: "\(d > 0 ? "\(d) de plus" : "\(-d) de moins") que la période d'avant.")) }
        }

        // La régularité : la série de jours avec des repas notés, puis les 35 derniers jours de la période.
        var actuelle = 0, record = 0, courante = 0
        var i = series.taille - 1
        if i >= 0 && !series.rempli[i] { i -= 1 }
        while i >= 0 && series.rempli[i] { actuelle += 1; i -= 1 }
        for r in series.rempli { courante = r ? courante + 1 : 0; record = Swift.max(record, courante) }
        let nbCal = Swift.min(n, 35), debCal = e - nbCal + 1
        var joursDeSeance = Set<String>()
        for h in carnet.historique { if let d = h["date"]?.texte, !MathJS.avant(d, series.jour(debCal)), !MathJS.avant(series.jour(e), d) { joursDeSeance.insert(d) } }
        for x in cardioToutes where !MathJS.avant(x.jour, series.jour(debCal)) && !MathJS.avant(series.jour(e), x.jour) { joursDeSeance.insert(x.jour) }
        var nbRepas = 0, nbSeance = 0
        var calendrier: [ProgresResume.Jour] = []
        for k in debCal...e {
            let iso = series.jour(k), r = series.rempli[k], sm = joursDeSeance.contains(iso)
            if r { nbRepas += 1 }
            if sm { nbSeance += 1 }
            calendrier.append(ProgresResume.Jour(jour: iso, repas: r, seance: sm, texte: "\(series.dateCourte(k)) : \(r ? "repas notés" : "pas de repas noté")\(sm ? ", séance" : "")"))
        }

        return ProgresResume(titre: "Ta période en une phrase", phrase: phrase(), sous: sous, action: action, texteAction: texteAction, courbe: courbe,
                             force: Carnet.texteForce(f), joursDansLaCible: b.joursRemplis > 0 ? "\(b.dansLaCible) / \(b.joursRemplis)" : "—", tuiles: tuiles, maintenance: maintenance,
                             faits: Array(faits.prefix(3)),
                             serie: actuelle > 0 ? "🔥 \(actuelle) jour\(actuelle > 1 ? "s" : "")" : "",
                             serieSuite: actuelle > 0 ? "de suite avec tes repas notés · record \(record)" : "Note tes repas aujourd'hui pour lancer une série de jours\(record > 0 ? " (record : \(record))" : "").",
                             calendrier: calendrier, legendeRepas: "Repas notés · \(nbRepas) j", legendeSeance: "Séance · \(nbSeance)",
                             noteCalendrier: nbCal < n ? "Les \(nbCal) derniers jours de la période." : "")
    }

    /// La courbe de poids du héros (`courbePoidsHeros`) : rien sans deux points de tendance.
    func courbeHeros(_ series: SeriesProgres, _ s: Int, _ e: Int, _ pr: ProjectionPoids?) -> ProgresResume.Courbe? {
        let lisse = moyenneGlissante(series.poids, 7), n = e - s + 1
        var pesees: [(Double, Double)] = [], tendance: [(Double, Double)] = []
        for i in s...e {
            if let p = series.poids[i] { pesees.append((Double(i - s), p)) }
            if let t = lisse[i] { tendance.append((Double(i - s), t)) }
        }
        guard tendance.count >= 2, let derniere = tendance.last else { return nil }
        var horizon = 0.0, finProjection: Double?
        if let pr, let r = pr.rythme, abs(r) >= 0.02 {
            if (pr.jours ?? 0) > 0 && (pr.jours ?? 0) <= MathJS.max(28, Double(n)) { horizon = pr.jours ?? 0; finProjection = pr.vise }
            else { horizon = MathJS.min(28, MathJS.max(7, MathJS.arrondi(Double(n) / 2))); finProjection = derniere.1 + r * horizon / 7 }
        }
        let total = Double(n - 1) + horizon
        let jusquauVise = finProjection != nil && pr?.vise != nil && finProjection == pr?.vise
        var valeurs = pesees.map(\.1) + tendance.map(\.1)
        if let finProjection { valeurs.append(finProjection) }
        if let vise = pr?.vise, horizon != 0, jusquauVise { valeurs.append(vise) }
        var bas = valeurs.min() ?? 0, haut = valeurs.max() ?? 0
        if haut - bas < 1 { bas -= 0.5; haut += 0.5 }
        let w = 358.0, h = 132.0, pg = 4.0, pd = 60.0, ph = 10.0, pb = 18.0
        func x(_ i: Double) -> Double { pg + i / MathJS.max(1, total) * (w - pg - pd) }
        func y(_ v: Double) -> Double { ph + (haut - v) / (haut - bas) * (h - ph - pb) }
        let pas = Swift.max(1, Int((Double(pesees.count) / 90).rounded(.up)))
        let points = pesees.enumerated().filter { $0.offset % pas == 0 }.map { ProgresResume.Point(x: x($0.element.0), y: y($0.element.1)) }
        let ligne = tendance.map { ProgresResume.Point(x: x($0.0), y: y($0.1)) }
        let bout = finProjection.map { ProgresResume.Point(x: x(total), y: y($0)) }
        let dateFin = series.jour(e)
        return ProgresResume.Courbe(
            pesees: points, tendance: ligne, derniere: ProgresResume.Point(x: x(derniere.0), y: y(derniere.1)), projection: bout, abscisseFin: x(Double(n - 1)),
            valeurProjection: finProjection.map { JSONValeur.nombreFr(MathJS.arrondi($0 * 10) / 10) + " kg" } ?? "",
            dateProjection: finProjection == nil ? "" : (jusquauVise ? DatesFr.courtePg(Jours.decaler(dateFin, Int(horizon)), aujourdHui: aujourdHui) : "dans \(JSONValeur.chaineJS(horizon))\u{a0}j"),
            debut: series.dateCourte(s), fin: horizon != 0 ? "aujourd'hui" : series.dateCourte(e), avecProjection: horizon != 0,
            description: "Courbe de poids : pesées et tendance" + (finProjection != nil ? (jusquauVise ? ", projection jusqu'au poids visé" : ", projection à \(JSONValeur.chaineJS(horizon)) jours") : ""))
    }
}
