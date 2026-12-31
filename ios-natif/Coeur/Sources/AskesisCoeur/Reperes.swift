import Foundation

/// La page Progrès : où en est la personne en ce moment, une phrase par sujet, et une seule chose à faire. Elle ne dépend d'aucune
/// période choisie : le poids se lit sur six semaines, le reste sur un mois. Le détail d'une ligne (`DetailRepas`…), lui, a sa période.
///
/// Trois règles tiennent toute la page. Ce qu'on ne sait pas ne se juge pas : pas de couleur, pas de rond. La balance est le juge :
/// si le poids va au bon rythme, les repas vont bien, quoi que dise le carnet. Et une valeur impossible ne compte pas : la page
/// demande de la vérifier. (Les cas passés en revue sont dans `Dessins/progres`.)
public struct Reperes: Equatable, Sendable {
    /// Les quatre lignes de la page ; les protéines, l'eau et les pas ont la leur dans le détail.
    public enum Sujet: String, Sendable, Identifiable {
        case poids, repas, force, cardio, proteines, eau, pas
        public var id: String { rawValue }
        public var nom: String {
            switch self {
            case .poids: return "Poids"
            case .repas: return "Repas"
            case .force: return "Force"
            case .cardio: return "Cardio"
            case .proteines: return "Protéines"
            case .eau: return "Eau"
            case .pas: return "Pas"
            }
        }
    }

    /// La couleur d'une ligne. `neutre` : pas (encore) d'avis, donc pas de rond sur la jauge.
    public enum Etat: String, Sendable { case bien, presque, loin, neutre }

    /// Un sujet : son mot, sa phrase, et la place de la personne sur la jauge face à l'idéal (de 0 à 1). Le rond est dans l'idéal
    /// quand c'est bien, et seulement là.
    public struct Ligne: Equatable, Sendable, Identifiable {
        public var id: Sujet { sujet }
        public let sujet: Sujet
        public private(set) var etat = Etat.neutre
        public private(set) var mot = ""
        public private(set) var phrase = ""
        public let ideal: ClosedRange<Double>
        public private(set) var place: Double?
        /// Les deux phrases de son détail ; ce qui ressort est entre deux paires d'étoiles.
        public private(set) var titre = ""
        public private(set) var detail = ""

        init(_ sujet: Sujet, ideal: ClosedRange<Double>) {
            self.sujet = sujet
            self.ideal = ideal
        }

        /// Ce qu'on en dit ; `place` : la personne sur la jauge, posée du bon côté de l'idéal ; `titre` : la grande phrase du détail quand ce
        /// n'est pas la même.
        mutating func dire(_ e: Etat, _ mot: String, _ phrase: String, _ place: Double? = nil, titre: String? = nil, detail: String) {
            etat = e
            self.mot = mot
            self.phrase = phrase
            self.place = place.map { Mots.poser($0, e, ideal) }
            self.titre = titre ?? phrase
            self.detail = detail
        }
    }

    /// Ce que dessine le haut de la page : un chemin qui monte jusqu'au but, ou un plateau quand il n'y a rien à gravir.
    public enum Cas: String, Sendable {
        case sansPesee, ancienne, saut, sansBut, maintien, atteint, neuf, route, eloigne, stable, tropBas, contraire
        public var plateau: Bool { self == .maintien || self == .tropBas || self == .saut }
    }

    public struct Haut: Equatable, Sendable {
        public let cas: Cas
        public let titre: String
        /// Sous le titre ; `fort` : la fin de la phrase à faire ressortir (« mi-février »).
        public let sous: String
        public let fort: String
        /// Les poids écrits sur le chemin : le départ, maintenant, le but.
        public let depart: Double?
        public let actuel: Double?
        public let but: Double?
        /// La part du chemin faite, de 0 à 1.
        public let avance: Double?
        /// « en ce moment », « le 19 déc. ».
        public let quand: String

        /// Le chemin, pour VoiceOver : « Départ 78 kg, 74,1 kg en ce moment, but 72 kg ».
        public var lu: String {
            [depart.map { "Départ " + Mots.kg($0) }, actuel.map { "\(Mots.kg($0)) \(quand)" }, but.map { "but " + Mots.kg($0) }].compactMap { $0 }.joined(separator: ", ")
        }
    }

    /// Ce qu'ouvre le bouton du conseil.
    public enum Action: Equatable, Sendable {
        case peser, pesees, but, objectif, ajuster, noter, idees(String), seance, cardio
        /// Une valeur à vérifier : le jour d'un repas, la séance (son rang dans l'historique).
        case jour(String), seancePassee(Int)
    }

    public struct Conseil: Equatable, Sendable {
        public let titre: String
        public let sous: String
        public let bouton: String
        public let action: Action?
    }

    public let haut: Haut
    public let lignes: [Ligne]
    public let conseil: Conseil

    public func ligne(_ s: Sujet) -> Ligne { lignes.first { $0.sujet == s } ?? Ligne(s, ideal: 0...1) }
}

extension Calculs {
    public func reperes(_ series: SeriesProgres, carnet: Carnet) -> Reperes {
        LectureProgres(self, series, carnet).page()
    }
}

/// Les règles de la page, sujet par sujet. Chacune se lit sur un mois, ou sur la période du détail.
struct LectureProgres {
    let c: Calculs
    let s: SeriesProgres
    let carnet: Carnet
    /// Le poids face au but.
    let b: LectureBut

    init(_ c: Calculs, _ s: SeriesProgres, _ carnet: Carnet) {
        self.c = c
        self.s = s
        self.carnet = carnet
        b = LectureBut(c)
    }

    func page() -> Reperes {
        let (poids, besoin) = b.ligne()
        let repas = self.repas(besoin), force = self.force(), cardio = self.cardio(), haut = b.haut(besoin)
        return Reperes(haut: haut, lignes: [poids, repas.ligne, force.ligne, cardio.ligne],
                       conseil: conseil(haut, besoin: besoin, repas: repas, force: force, cardio: cardio))
    }

    /// Les jours finis d'une période : aujourd'hui, encore en cours, tirerait tout vers le bas.
    func jours(_ periode: PeriodeProgres) -> Range<Int> {
        let (a, z) = s.bornes(periode), fin = Swift.max(0, Swift.min(z + 1, s.taille - 1))
        return Swift.min(a, fin)..<fin
    }

    // MARK: Les repas

    struct RepasLus {
        var ligne = Reperes.Ligne(.repas, ideal: 0.5...0.7)
        /// Ce que dit le carnet : 1, noté en dessous de l'objectif ; −1, au-dessus.
        var dit = 0
        var notes: SeriesProgres.RepasNotes
    }

    /// `besoin` : ce que dit la balance (`LectureBut.ligne`).
    func repas(_ besoin: Int?, _ periode: PeriodeProgres = .jours30) -> RepasLus {
        let jours = self.jours(periode), notes = s.repasNotes(jours), nb = Mots.nb
        var r = RepasLus(notes: notes)
        // Aujourd'hui compte ici : le premier repas vient d'être noté.
        let fin = s.bornes(periode).e, dernier = fin >= 0 ? (0...fin).last { s.rempli[$0] } : nil
        guard let dernier else {
            r.ligne.dire(.neutre, "Pas noté", "Note tes repas pour les voir ici", detail: "**Quatre jours** suffisent pour un premier avis.")
            return r
        }
        if fin - dernier > 7 {
            r.ligne.dire(.neutre, "En pause", "Rien de noté depuis \(Mots.jours(fin - dernier))", detail: "Reprends quand tu veux : **quatre jours** suffisent.")
            return r
        }
        guard notes.pleins.count >= 4, notes.vise > 0 else {
            let regle = "Un jour compte quand **presque tout** y est noté."
            if notes.partiels.count >= 3 { r.ligne.dire(.neutre, "Incomplet", "Il manque des repas dans ton carnet", detail: regle) }
            else if notes.pleins.isEmpty { r.ligne.dire(.neutre, "C'est parti", "Ton premier avis arrive bientôt", detail: "Il me faut **quatre jours** notés en entier.") }
            else { r.ligne.dire(.neutre, "À suivre", "Encore \(Mots.jours(4 - notes.pleins.count)) à noter pour un avis", detail: regle) }
            return r
        }
        let marge = b.objectif == "masse" ? Regles.depassementMasse : Regles.depassement, x = (notes.mange - notes.vise) / notes.vise
        r.dit = x < -Regles.manque ? 1 : x > marge ? -1 : 0
        let kcal = Mots.fr(MathJS.max(10, MathJS.arrondi(abs(notes.mange - notes.vise) / 10) * 10)) + nb + "kcal"
        let place = Mots.placer(x, [-0.4, -Regles.manque, marge, 0.4], [0.04, 0.5, 0.7, 0.96]), ton: Reperes.Etat = abs(x) > 0.2 ? .loin : .presque
        let mange = Mots.fr(notes.mange) + nb + "kcal", vise = Mots.fr(notes.vise), faudrait = "\(mange) par jour, il en faudrait **\(vise)**."
        switch (besoin, r.dit) {
        case (nil, 0), (.some(0), 0): r.ligne.dire(.bien, "Dans le vert", "Tu manges ce qu'il te faut", place, detail: "**\(mange)** par jour, pour \(vise) visées.")
        // La balance dit que c'est bon : c'est elle qui a raison, pas le carnet.
        case (.some(0), _):
            r.ligne.dire(.bien, "Ça marche", b.atteint && !b.garder ? "Tes repas t'ont mené au but" : "Ne change rien, ton poids suit", 0.6, detail: "\(mange) notées pour \(vise) visées : **ta balance dit que c'est bon**.")
        case (nil, 1), (.some(1), 1):
            r.ligne.dire(ton, ton == .loin ? "Trop peu" : "Un peu juste", "Il te manque \(kcal) par jour", place, titre: ton == .loin ? "Tu ne manges pas assez" : "Tu ne manges pas tout à fait assez", detail: faudrait)
        case (.some(1), _) where b.protege: r.ligne.dire(.loin, "Trop peu", "Mange un peu plus chaque jour", 0.3, detail: "**\(mange)** par jour, et ton poids descend.")
        case (_, -1) where b.protege: r.ligne.dire(.bien, "Dans le vert", "Tu manges à ta faim, c'est bien", 0.6, detail: "**\(mange)** par jour, pour \(vise) visées.")
        case (nil, _), (.some(-1), -1):
            r.ligne.dire(ton, ton == .loin ? "Beaucoup trop" : "Un peu trop", "\(kcal) de trop par jour", place, titre: ton == .loin ? "Tu manges trop pour ton objectif" : "Tu manges un peu trop", detail: faudrait)
        // Le carnet et la balance ne vont pas ensemble : des oublis, ou un objectif qui doit bouger.
        case (.some(-1), 1): r.ligne.dire(.presque, "À vérifier", "Il manque des choses dans ton carnet", 0.4, detail: "**\(mange)** notées par jour, mais ton poids ne suit pas.")
        default:
            r.ligne.dire(.presque, "À ajuster", suitLaBalance ? "Ton objectif va s'adapter lundi" : "Ton objectif est à revoir", besoin == 1 ? 0.4 : 0.8, detail: "**\(mange)** par jour pour \(vise) visées, mais ton poids ne suit pas.")
        }
        return r
    }

    /// L'objectif se corrige chaque lundi d'après la balance.
    private var suitLaBalance: Bool { c.profil["ajustementBalance"] != .bool(false) && c.accesPro }

    // MARK: La force

    /// Un exercice fait en ce moment : sa meilleure série d'avant et celle de maintenant.
    struct Leve {
        let id: JSONValeur
        let avant: Carnet.Meilleur?
        let maintenant: Carnet.Meilleur
        /// Dans combien de séances.
        let fois: Int
    }

    struct Force {
        var ligne = Reperes.Ligne(.force, ideal: 0.5...1)
        /// Une charge une fois et demie au-dessus de toutes les autres : la série, et sa séance.
        var etonnante: (serie: String, rang: Int)?
        var jamais = false, enPause = false
        /// Du plus pratiqué au moins pratiqué.
        var leves: [Leve] = []
        /// Faute de mois d'avant, la force se compare à ses débuts.
        var auDebut = false
        /// Les séances lues, et la dernière faite.
        var seances = 0
        var derniere = ""
    }

    static func jour(_ h: JSONValeur) -> String { h["date"]?.texte ?? "" }

    /// « qu'il y a un mois », « qu'il y a 3 mois ».
    private static func ilYA(_ p: PeriodeProgres) -> String {
        switch p {
        case .jours30: return "qu'il y a un mois"
        case .mois3: return "qu'il y a 3\(Mots.nb)mois"
        case .mois6: return "qu'il y a 6\(Mots.nb)mois"
        case .an: return "qu'il y a un an"
        case .tout: return "qu'au début"
        case .jours7, .perso: return "qu'avant"
        }
    }

    /// La force des quatre dernières semaines face au mois d'entraînement d'avant. Le détail la compare au début de sa période
    /// (« il y a 3 mois ») ; sur moins de quatre semaines, il montre ce qui a été soulevé sans juger.
    func force(_ periode: PeriodeProgres = .jours30) -> Force {
        var f = Force()
        let jour = Self.jour, (a, z) = s.bornes(periode), fin = s.jour(z), n = z - a + 1
        let longue = n > 35 || periode == .tout, debut = periode == .tout ? "0000-01-01" : s.jour(a)
        // Ce qui se compare : ces jours-ci, et ce qui précède ce jour-là.
        let recent = Jours.decaler(fin, -(Swift.min(n, 28) - 1)), repere = longue ? debut : recent, deuxSemaines = Jours.decaler(fin, -13)
        let faites = carnet.historique.filter { h in
            Jours.numero(jour(h)) != nil && !MathJS.avant(fin, jour(h)) && Carnet.exercices(h).contains { Carnet.series($0).contains(where: Carnet.fait) }
        }.sorted { MathJS.avant(jour($0), jour($1)) }
        guard let derniere = faites.last else {
            f.jamais = true
            f.ligne.dire(.neutre, "À commencer", "Ta première séance t'attend", detail: "**Vingt minutes** suffisent pour commencer.")
            return f
        }
        f.derniere = jour(derniere)
        f.seances = faites.filter { !MathJS.avant(jour($0), debut) }.count
        let recentes = faites.filter { !MathJS.avant(jour($0), recent) }
        guard !recentes.isEmpty, !MathJS.avant(f.derniere, deuxSemaines) else {
            f.enPause = true
            let k = Jours.ecart(de: f.derniere, a: fin) ?? 0
            f.ligne.dire(.neutre, "En pause", k < 100 ? "Pas de séance depuis \(Mots.jours(k))" : "Pas de séance depuis longtemps", detail: "La dernière : **\(Mots.leJour(f.derniere))**.")
            return f
        }
        var avant = faites.filter { MathJS.avant(jour($0), repere) }
        // Le dernier mois d'entraînement d'avant, jusqu'à quatre mois en arrière : une pause ne fait pas perdre la comparaison.
        var pause = zip(recentes, recentes.dropFirst()).map { Jours.ecart(de: jour($0), a: jour($1)) ?? 0 }.max() ?? 0
        if let der = avant.last.map(jour), let pr = faites.first(where: { !MathJS.avant(jour($0), repere) }).map(jour) {
            let vide = Jours.ecart(de: der, a: pr) ?? 0, debutDuMois = Jours.decaler(der, -27)
            pause = Swift.max(pause, vide)
            avant = vide > 120 ? [] : avant.filter { !MathJS.avant(jour($0), debutDuMois) }
        }
        // Une longue période où l'on a commencé : ses quatre premières semaines, face aux dernières.
        if longue && avant.isEmpty, let pr = faites.first(where: { !MathJS.avant(jour($0), debut) }).map(jour) {
            let bout = Jours.decaler(pr, 27)
            avant = faites.filter { !MathJS.avant(jour($0), pr) && !MathJS.avant(bout, jour($0)) && MathJS.avant(jour($0), recent) }
            f.auDebut = !avant.isEmpty
        }
        var ids: [JSONValeur] = []
        for h in recentes { for e in Carnet.exercices(h) { if let id = e["exerciceId"], !ids.contains(id) { ids.append(id) } } }
        /// La meilleure série d'un exercice, séance par séance.
        typealias Faite = (h: JSONValeur, m: Carnet.Meilleur)
        func meilleures(_ id: JSONValeur, _ l: [JSONValeur]) -> [Faite] {
            l.compactMap { h in carnet.meilleur(id, dans: [h]).flatMap { $0.valeur.isFinite && $0.valeur > 0 ? (h, $0) : nil } }
        }
        func sommet(_ l: [Faite]) -> Carnet.Meilleur? { l.max { $0.m.valeur < $1.m.valeur }?.m }
        func part(_ x: Carnet.Meilleur?, _ y: Carnet.Meilleur?) -> Double? { x.flatMap { x in y.map { Swift.max(-0.5, Swift.min(0.5, $0.valeur / x.valeur - 1)) } } }
        var comparables: [Double] = [], premiers: [Double] = []
        for id in ids {
            var a = meilleures(id, avant), r = meilleures(id, recentes)
            let toutes = (a + r).map(\.m.valeur).sorted()
            // Une fois et demie au-dessus de toutes les autres : une faute de frappe, sans doute. Elle ne compte pas.
            if toutes.count >= 4, let haut = toutes.last, haut > 1.5 * toutes[toutes.count - 2] {
                if let x = r.last(where: { $0.m.valeur == haut }), !MathJS.avant(jour(x.h), deuxSemaines), let rang = carnet.historique.firstIndex(of: x.h) {
                    f.etonnante = (Series.texte(carnet.trouver(id), poids: x.m.poids, reps: x.m.reps), rang)
                }
                a.removeAll { $0.m.valeur == haut }
                r.removeAll { $0.m.valeur == haut }
            }
            guard let maintenant = sommet(r), let debutDuR = r.first.map({ jour($0.h) }) else { continue }
            var depart = sommet(a)
            if let v = part(depart, maintenant) { comparables.append(v) }
            // Ses débuts, face à ses deux dernières semaines.
            func depuis(_ h: JSONValeur) -> Int { Jours.ecart(de: debutDuR, a: jour(h)) ?? 0 }
            let tot = sommet(r.filter { depuis($0.h) < 7 }), tard = sommet(r.filter { depuis($0.h) >= 7 && !MathJS.avant(jour($0.h), deuxSemaines) })
            if let v = part(tot, tard) {
                premiers.append(v)
                if depart == nil { depart = tot }
            }
            f.leves.append(Leve(id: id, avant: depart, maintenant: maintenant, fois: r.count))
        }
        // Les plus pratiqués d'abord ; à égalité, dans l'ordre où ils ont été faits.
        f.leves = f.leves.enumerated().sorted { $0.element.fois != $1.element.fois ? $0.element.fois > $1.element.fois : $0.offset < $1.offset }.map(\.element)
        if comparables.isEmpty { f.auDebut = true }
        let parts = (comparables.isEmpty ? premiers : comparables).sorted(), k = parts.count
        guard !f.leves.isEmpty else {
            f.ligne.dire(.neutre, "Pas notée", "Note tes charges pour la voir", detail: "**Le poids et les répétitions**, pendant ta séance.")
            return f
        }
        let seances = "**\(f.seances)\(Mots.nb)séance\(f.seances > 1 ? "s" : "")**"
        guard k > 0 else {
            f.ligne.dire(.neutre, "À suivre", recentes.count == 1 ? "Première séance faite, bravo" : "Refais les mêmes exercices", detail: "Ta force se lit d'une **séance à l'autre**.")
            return f
        }
        // Moins de quatre semaines : une semaine légère n'est pas une perte de force.
        guard n >= 28 else {
            f.ligne.dire(.neutre, "À suivre", "\(f.seances)\(Mots.nb)séance\(f.seances > 1 ? "s" : "") en \(Mots.jours(n))", detail: "Ta force se juge sur **un mois**, pas sur \(n == 7 ? "une semaine" : Mots.jours(n)).")
            return f
        }
        // Le milieu, pas la moyenne : un exercice qui s'emballe ne parle pas pour les autres.
        let v = k >= 3 ? (k % 2 == 1 ? parts[k / 2] : (parts[k / 2 - 1] + parts[k / 2]) / 2) : parts.reduce(0, +) / Double(k)
        let pc = MathJS.arrondi(v * 100), place = Mots.placer(v, [-0.12, -0.02, 0, 0.15], [0.04, 0.5, 0.56, 0.95]), qui = f.auDebut ? "qu'au début" : "qu'avant"
        // « Tu es plus fort qu'il y a un mois » : au genre du profil, ou sans.
        let depuis = f.auDebut ? "qu'au début" : Self.ilYA(periode), fort = ["m": "fort", "f": "forte"][c.profil["gender"]?.texte ?? ""]
        let montees = parts.filter { $0 >= 0.01 }.count
        if pc >= 2 {
            f.ligne.dire(.bien, "Ça monte", "Tu soulèves \(Mots.fr(pc))\(Mots.nb)% de plus \(qui)", place, titre: fort.map { "Tu es plus \($0) \(depuis)" } ?? "Tu soulèves plus \(depuis)",
                         detail: seances + (montees < k ? ", et \(montees) charges sur \(k) ont monté." : k > 1 ? ", et toutes tes charges ont monté." : ", et ta charge a monté."))
        } else if pc >= -2 {
            f.ligne.dire(.bien, "Ça tient", "Tu soulèves autant \(qui)", place, titre: fort.map { "Tu es aussi \($0) \(depuis)" } ?? "Tu soulèves autant \(depuis)", detail: seances + ", et tes charges tiennent.")
        } else if pause >= 14 {
            f.ligne.dire(.neutre, "Reprise", "Tu reprends : ça va revenir", detail: seances + ". Garde des charges confortables.")
        } else {
            f.ligne.dire(pc <= -7 ? .loin : .presque, "Ça baisse", "Tu soulèves \(Mots.fr(-pc))\(Mots.nb)% de moins \(qui)", place, detail: seances + ". Dors plus, mange assez : ça revient.")
        }
        return f
    }

    // MARK: Le cardio, et les pas

    struct CardioLu {
        var ligne = Reperes.Ligne(.cardio, ideal: 0.74...1)
        /// Un jour à plus de douze heures de sport : sa durée est sans doute une faute de frappe.
        var tropLong: String?
        /// Les minutes par semaine (une intense compte double), et les pas par jour quand ils sont notés.
        var minutes = 0.0
        var pas: Double?
        /// Les minutes de chaque jour, telles qu'elles comptent.
        var parJour: [String: Double] = [:]
    }

    static let pasIdeal = 8000.0

    func cardio(_ periode: PeriodeProgres = .jours30) -> CardioLu {
        var l = CardioLu()
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ part: Double? = nil, titre: String? = nil, detail: String) {
            l.ligne.dire(e, mot, phrase, part.map { Mots.placer($0, [0, 1, 2], [0.04, 0.74, 0.95]) }, titre: titre, detail: detail)
        }
        let (a, z) = s.bornes(periode), debut = periode == .tout ? "0000-01-01" : s.jour(a), fin = s.jour(z), nb = Mots.nb
        for x in c.seancesCardio(ouvertesDepuis: s.jour(0)) where !MathJS.avant(x.jour, debut) && !MathJS.avant(fin, x.jour) {
            let m = Cardio.minutesEquiv(x.w)
            if m.isFinite { l.parJour[x.jour, default: 0] += m }
        }
        l.tropLong = l.parJour.filter { $0.value > 2 * Cardio.dureeMax }.map(\.key).max(by: MathJS.avant)
        // Une journée ne compte pas plus de six heures : au-delà, une faute de frappe tiendrait le mois à elle seule.
        l.parJour = l.parJour.mapValues { Swift.min($0, Cardio.dureeMax) }
        // Les semaines vraiment vécues : un compte neuf n'est pas jugé sur ce qu'il a fait avant d'arriver.
        l.minutes = MathJS.arrondi(l.parJour.values.reduce(0, +) / c.semainesVecues(du: debut, au: fin))
        l.pas = s.pasParJour(jours(periode), auMoins: z - a < 14 ? 3 : 5).map { MathJS.arrondi($0 / 100) * 100 }
        let cible = Cardio.objectif.cible, ideal = Mots.fr(Self.pasIdeal)
        if l.minutes >= cible {
            dire(.bien, "Objectif tenu", Self.parSemaine(l.minutes), l.minutes / cible, titre: Self.parSemaine(l.minutes) + ", objectif tenu", detail: "L'idéal commence à **\(Mots.fr(cible))\(nb)min**.")
        } else if let pas = l.pas, pas >= Self.pasIdeal {
            dire(.bien, "Tu marches assez", "\(Mots.fr(pas)) pas par jour, ça compte", pas / Self.pasIdeal, titre: "Tu marches assez, ça compte", detail: "**\(Mots.fr(pas)) pas** par jour : l'idéal commence à \(ideal).")
        } else if l.minutes > 0 {
            dire(.presque, "Encore un peu", "Il te manque \(Mots.fr(cible - l.minutes))\(nb)min par semaine", Swift.max(l.minutes / cible, (l.pas ?? 0) / Self.pasIdeal),
                 detail: "**\(Mots.fr(l.minutes))\(nb)min** par semaine : l'idéal commence à \(Mots.fr(cible)).")
        } else if let pas = l.pas, pas >= Self.pasIdeal / 2 {
            dire(.presque, "Encore un peu", "\(Mots.fr(pas)) pas par jour, vise \(ideal)", pas / Self.pasIdeal, titre: "Marche encore un peu", detail: "**\(Mots.fr(pas)) pas** par jour : l'idéal commence à \(ideal).")
        } else {
            dire(.neutre, "À commencer", "Une marche de 30\(nb)min, ça compte", detail: "L'idéal : **\(Mots.fr(cible))\(nb)min** par semaine, ou \(ideal) pas par jour.")
        }
        return l
    }

    /// « 175 min par semaine », « 12 h par semaine ».
    static func parSemaine(_ minutes: Double) -> String {
        (minutes < 600 ? Mots.fr(minutes) + Mots.nb + "min" : Mots.fr(MathJS.arrondi(minutes / 60)) + Mots.nb + "h") + " par semaine"
    }

    // MARK: Une seule chose à faire

    /// D'abord ce qui n'a pas l'air vrai, puis la santé, puis ce qui manque pour y voir clair, puis le plus utile ; et sinon, continuer.
    private func conseil(_ haut: Reperes.Haut, besoin: Int?, repas: RepasLus, force: Force, cardio: CardioLu) -> Reperes.Conseil {
        func dire(_ titre: String, _ sous: String, _ bouton: String = "", _ action: Reperes.Action? = nil) -> Reperes.Conseil {
            .init(titre: titre, sous: sous, bouton: bouton, action: action)
        }
        if haut.cas == .saut { return dire("Cette pesée m'étonne", "Regarde si c'est bien la tienne", "Vérifier", .pesees) }
        if let kilos = b.p.ecartee, b.p.age <= 7 { return dire("Cette pesée m'étonne", "\(Mots.kg(kilos)) : c'est bien toi ?", "Vérifier", .pesees) }
        if let i = s.journeeEnorme() {
            return dire("Un repas m'étonne", "\(Mots.fr(Swift.min(s.consomme[i] ?? 0, 999_999)))\(Mots.nb)kcal \(Mots.leCourt(s.jour(i)))", "Vérifier", .jour(s.jour(i)))
        }
        if let x = force.etonnante { return dire("Une charge m'étonne", x.serie, "Vérifier", .seancePassee(x.rang)) }
        if let d = cardio.tropLong { return dire("Une séance m'étonne", "Sa durée, \(Mots.leCourt(d))", "Vérifier", .cardio) }
        switch haut.cas {
        case .sansPesee: return dire("Commence par te peser", "Le matin, à jeun", "Me peser", .peser)
        case .ancienne: return dire("Pèse-toi demain matin", "À jeun : tout se remet à jour", "Me peser", .peser)
        case .tropBas:
            return b.objectif == "seche" || (b.reste ?? 0) < -LectureBut.presDuBut ? dire("Passe en maintien", "Et mange à ta faim", "Changer", .objectif)
                : dire("Mange un peu plus", "Pour ne plus perdre de poids", "Des idées", .idees("Qu'est-ce que je peux manger de plus chaque jour ?"))
        case .contraire: return dire("Mets ton objectif à jour", b.garder ? "Ou change ton poids visé" : "Il contredit ton poids visé", "Changer", .objectif)
        case .atteint where !b.garder: return dire("Passe en maintien", "Pour garder ton résultat", "Changer", .objectif)
        default: break
        }
        if b.but == nil && !b.garder { return dire("Choisis ton but", "Je te dirai quand tu y seras", "Choisir", .but) }
        if repas.ligne.etat == .neutre { return dire("Note tes repas", repas.notes.pleins.isEmpty ? "Quatre jours, et tu as ton avis" : "Même en gros, ça suffit", "Noter", .noter) }
        if repas.dit == 1 && besoin == -1 { return dire("Cherche les oublis", "Huile, sauces, boissons") }
        if repas.dit == 1 && besoin != 0 { return dire("Mange un peu plus", "Une collation de plus par jour", "Des idées", .idees("Quelle collation je peux ajouter chaque jour ?")) }
        if repas.dit == -1 && besoin != 0 && besoin != 1 && !b.protege { return dire("Allège un repas par jour", "Le soir, c'est le plus simple", "Des idées", .idees("Comment alléger mon dîner sans avoir faim ?")) }
        if besoin == 1 || besoin == -1 { return suitLaBalance ? dire("Continue à te peser", "Ton objectif s'adapte le lundi") : dire("Laisse l'app ajuster", "D'après ta balance", "Activer", .ajuster) }
        if force.ligne.etat == .loin || force.ligne.etat == .presque { return dire("Repose-toi mieux", "Dors plus, garde tes charges") }
        if force.enPause { return dire("Reprends en douceur", "Une séance courte suffit", "Séance", .seance) }
        if force.jamais { return dire("Essaie une séance", "Vingt minutes suffisent", "Séance", .seance) }
        if cardio.ligne.etat != .bien { return dire("Marche un peu plus", "Une sortie de 30\(Mots.nb)min par semaine") }
        return b.p.connu == nil ? dire("Continue à te peser", "Une fois par semaine suffit") : dire("Continue comme ça", "Tout va dans le bon sens")
    }
}

extension SeriesProgres {
    /// Les repas notés de quelques jours : les journées entières (elles seules comptent), celles à moitié notées, et la moyenne des
    /// premières face à leur objectif.
    typealias RepasNotes = (pleins: [Int], partiels: [Int], mange: Double, vise: Double)

    func repasNotes(_ jours: some Sequence<Int>) -> RepasNotes {
        var pleins: [Int] = [], partiels: [Int] = []
        for i in jours where rempli.indices.contains(i) && rempli[i] {
            if comptable(i) && (cible[i] ?? 0) > 0 { pleins.append(i) } else if i < taille - 1 { partiels.append(i) }
        }
        return (pleins, partiels, Self.moyenne(pleins.map(mange)), Self.moyenne(pleins.map { cible[$0] ?? 0 }))
    }

    /// Une journée énorme compte pour deux fois et demie l'objectif, pas plus : une faute de frappe à 25 000 kcal ne fait plus la moyenne
    /// du mois.
    func mange(_ i: Int) -> Double {
        let x = consomme[i] ?? 0, c = cible[i] ?? 0
        return Regles.natives && c > 0 ? Swift.min(x, 2.5 * c) : x
    }

    /// Un jour des deux dernières semaines où il y a de quoi manger pour trois : sans doute une faute de frappe.
    func journeeEnorme() -> Int? {
        (Swift.max(0, taille - 14)..<taille).last { i in (cible[i] ?? 0) > 0 && (consomme[i] ?? 0) > Swift.max(7000, (cible[i] ?? 0) * 3.5) }
    }

    /// La moyenne des pas, sur les jours où ils sont notés (un jour sans rien n'est pas un jour sans marcher) ; rien avant cinq jours.
    func pasParJour(_ jours: some Sequence<Int>, auMoins: Int = 5) -> Double? {
        let notes = jours.compactMap { pas.indices.contains($0) ? pas[$0] : nil }.filter { $0 > 0 && $0.isFinite }.map { Swift.min($0, 60_000) }
        return notes.count >= auMoins ? Self.moyenne(notes) : nil
    }
}
