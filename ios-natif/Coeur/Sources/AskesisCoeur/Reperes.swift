import Foundation

/// La page Progrès : où en est la personne en ce moment, une phrase par sujet, et une seule chose à faire. Elle ne dépend d'aucune
/// période choisie : le poids se lit sur six semaines, les repas, la force et le cardio sur quatre.
///
/// Trois règles tiennent toute la page. Ce qu'on ne sait pas ne se juge pas : pas de couleur, pas de rond. La balance est le juge :
/// si le poids va au bon rythme, les repas vont bien, quoi que dise le carnet. Et une valeur impossible ne compte pas : la page
/// demande de la vérifier. (Les cas passés en revue sont dans `Dessins/progres`.)
public struct Reperes: Equatable, Sendable {
    public enum Sujet: String, CaseIterable, Sendable, Identifiable {
        case poids, repas, force, cardio
        public var id: String { rawValue }
        public var nom: String {
            switch self {
            case .poids: return "Poids"
            case .repas: return "Repas"
            case .force: return "Force"
            case .cardio: return "Cardio"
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
        public fileprivate(set) var etat = Etat.neutre
        public fileprivate(set) var mot = ""
        public fileprivate(set) var phrase = ""
        public let ideal: ClosedRange<Double>
        public fileprivate(set) var place: Double?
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

    public func ligne(_ s: Sujet) -> Ligne { lignes.first { $0.sujet == s } ?? Ligne(sujet: s, ideal: 0...1) }
}

extension Calculs {
    public func reperes(_ series: SeriesProgres, carnet: Carnet) -> Reperes {
        LectureProgres(self, series, carnet).page()
    }
}

/// Les règles de la page, sujet par sujet.
struct LectureProgres {
    let c: Calculs
    let s: SeriesProgres
    let carnet: Carnet
    let objectif: String
    let but: Double?
    let p: LecturePoids
    /// Le poids au bout de la ligne, à cent grammes près : celui qu'on écrit, et celui dont on part pour dire ce qu'il reste.
    let actuel: Double?
    /// Ce qu'il reste jusqu'au but : négatif, à perdre ; positif, à prendre.
    let reste: Double?
    /// Maigrir n'est pas conseillé à cette personne : trop mince, ou pas encore 18 ans.
    let protege: Bool
    let atteint: Bool
    /// L'objectif et le poids visé se contredisent.
    let contraire: Bool
    /// Le rythme en % du poids par semaine, quand on peut s'y fier.
    let pct: Double?

    /// Le but est atteint à trois cents grammes près.
    private static let presDuBut = 0.3

    init(_ c: Calculs, _ s: SeriesProgres, _ carnet: Carnet) {
        self.c = c
        self.s = s
        self.carnet = carnet
        let lu = c.lecturePoids(), vise = c.poidsViseSur, vers = c.objectifEnVigueur, kilos = lu.actuel
        let ici = kilos.map(Self.un), ecart = ici.flatMap { a in vise.map { Self.un($0 - a) } }
        objectif = vers
        but = vise
        p = lu
        actuel = ici
        reste = ecart
        protege = c.perteDeconseillee(kilos)
        pct = lu.connu.flatMap { r in kilos.map { r / $0 * 100 } }
        // Le but est derrière : plus lourd en sèche, plus léger en prise de muscle.
        let derriere = ecart.map { vers == "seche" && $0 > 0 || vers == "masse" && $0 < 0 } ?? false
        // Atteint le mois dernier : quelques centaines de grammes ne font pas repartir.
        let recent = lu.auBut.map { $0 <= 28 } ?? false
        let yEst = ecart.map { abs($0) <= Self.presDuBut || recent && abs($0) <= 0.8 || lu.passe && derriere } ?? false
        atteint = yEst
        contraire = derriere && !yEst
    }

    var garder: Bool { objectif == "maintien" || objectif == "recomposition" }

    /// Où le poids doit aller : −1, descendre ; 1, monter ; 0, tenir.
    var sens: Int { objectif == "masse" && !atteint ? 1 : protege || atteint || garder ? 0 : -1 }

    // MARK: Écrire

    static let nb = "\u{a0}"
    static func un(_ x: Double) -> Double { MathJS.arrondi(x * 10) / 10 }
    static func fr(_ x: Double, _ d: Int = 0) -> String { JSONValeur.nombreFr(x, decimales: d) }
    /// « 74,2 kg ».
    static func kg(_ x: Double) -> String { fr(un(x), 1) + nb + "kg" }
    /// Ce qu'il reste, ce qui a changé : « 600 g », « 2,2 kg », « 14 kg ».
    static func ecart(_ x: Double) -> String {
        let a = abs(x)
        if a < 0.95 { return fr(MathJS.max(50, MathJS.arrondi(a * 20) * 50)) + nb + "g" }
        return (a < 9.95 ? fr(un(a), 1) : fr(MathJS.arrondi(a))) + nb + "kg"
    }
    static func jours(_ n: Int) -> String { "\(n)\(nb)jour\(n > 1 ? "s" : "")" }
    /// « le 7 décembre », « le 1er mai ».
    static func leJour(_ d: String) -> String {
        guard let n = Jours.numero(d) else { return d }
        let (_, m, j) = Jours.civil(n)
        return "le \(j == 1 ? "1er" : String(j))\(nb)\(DatesFr.mois[m - 1])"
    }
    static func parSemaine(_ r: Double) -> String { "Tu \(r < 0 ? "perds" : "prends") \(ecart(r)) par semaine" }

    /// Une valeur placée sur la jauge, entre des bornes qui montent.
    static func placer(_ x: Double, _ bornes: [Double], _ places: [Double]) -> Double {
        guard x > bornes[0] else { return places[0] }
        for i in 1..<bornes.count where x <= bornes[i] {
            return places[i - 1] + (x - bornes[i - 1]) / (bornes[i] - bornes[i - 1]) * (places[i] - places[i - 1])
        }
        return places[places.count - 1]
    }

    /// Le rond d'une ligne : bien à l'intérieur de l'idéal quand c'est bien, bien à l'extérieur sinon.
    static func poser(_ x: Double, _ etat: Reperes.Etat, _ ideal: ClosedRange<Double>) -> Double {
        if etat == .bien { return Swift.min(ideal.upperBound - 0.02, Swift.max(ideal.lowerBound + 0.02, x)) }
        let milieu = (ideal.lowerBound + ideal.upperBound) / 2
        return x > milieu && ideal.upperBound < 0.95 ? Swift.max(ideal.upperBound + 0.03, x) : Swift.min(ideal.lowerBound - 0.03, x)
    }

    func page() -> Reperes {
        let (poids, besoin) = self.poids()
        let (repas, carnetDit) = self.repas(besoin)
        let force = self.force(), cardio = self.cardio(), haut = self.haut(besoin)
        return Reperes(haut: haut, lignes: [poids, repas, force.ligne, cardio.ligne],
                       conseil: conseil(haut, besoin: besoin, carnetDit: carnetDit, repas: repas, force: force, cardio: cardio))
    }

    // MARK: Le poids

    /// La ligne du poids, et ce que dit la balance : 1, il faudrait manger plus ; −1, manger moins ; 0, c'est bien ; rien tant
    /// qu'on ne sait pas.
    func poids() -> (Reperes.Ligne, besoin: Int?) {
        var l = Reperes.Ligne(sujet: .poids, ideal: 0.34...0.68), besoin: Int?
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ place: Double? = nil, _ b: Int? = nil) {
            l.etat = e
            l.mot = mot
            l.phrase = phrase
            l.place = place.map { Self.poser($0, e, l.ideal) }
            besoin = b
        }
        guard let kilos = p.actuel, let actuel else {
            dire(.neutre, "Pas de pesée", "Une pesée par semaine suffit")
            return (l, nil)
        }
        if p.age >= LecturePoids.recent {
            dire(.neutre, "À mettre à jour", p.age < 100 ? "Pas de pesée depuis \(Self.jours(p.age))" : "Pas de pesée depuis longtemps")
            return (l, nil)
        }
        if let saut = p.saut {
            let monte = saut.apres > saut.avant
            dire(.presque, "À vérifier", "\(Self.ecart(saut.apres - saut.avant)) de \(monte ? "plus" : "moins") en \(Self.jours(saut.jours))", monte ? 0.96 : 0.04)
            return (l, nil)
        }
        switch p.rythme {
        case .inconnu:
            let d = p.depuisDebut
            dire(.neutre, "À suivre", p.recul < 7 ? "\(Self.kg(actuel)) : c'est ton départ" : abs(d) < 0.25 ? "Ton poids n'a pas bougé" : "\(Self.ecart(d)) de \(d < 0 ? "moins" : "plus") depuis le début")
        case .aConfirmer(let r):
            dire(.neutre, "À confirmer", abs(r) / kilos * 100 < 0.2 ? "Il tient bon, pour l'instant" : "Environ \(Self.ecart(r)) de \(r < 0 ? "moins" : "plus") par semaine")
        case .connu(let r):
            let x = r / kilos * 100, dit = Self.parSemaine(r)
            if atteint && !garder && abs(reste ?? 0) < 0.95 {
                dire(.bien, "But atteint", "Maintenant, garde ce poids", 0.5, 0)
            } else if sens == 0 {
                // Tenir, à deux cents grammes près. Quand maigrir est déconseillé, remonter est une bonne nouvelle.
                let place = Self.placer(x, [-1, -0.25, 0.25, 1], [0.04, 0.34, 0.68, 0.96])
                if abs(x) <= 0.25 { dire(.bien, "Stable", "Ton poids tient bon", place, 0) }
                else if protege && x > 0 { dire(.bien, "C'est bien", dit, place, 0) }
                else { dire(protege || abs(x) > 0.6 ? .loin : .presque, protege ? "Attention" : x < 0 ? "Ça descend" : "Ça monte", dit, place, x < 0 ? 1 : -1) }
            } else if sens < 0 {
                let place = Self.placer(-x, [-0.7, 0, 0.2, 1, 1.8], [0.04, 0.2, 0.34, 0.68, 0.96])
                if x < -1 { dire(.loin, "Trop vite", dit, place, 1) }
                else if x <= -0.2 { dire(.bien, "Bon rythme", dit, place, 0) }
                else if x < 0.2 { dire(.presque, "Ça stagne", "Ton poids ne bouge presque plus", place, -1) }
                else { dire(.loin, "Ça monte", dit, place, -1) }
            } else {
                let place = Self.placer(x, [-0.7, 0, 0.1, 0.5, 1.2], [0.04, 0.2, 0.34, 0.68, 0.96])
                if x > 0.5 { dire(.presque, "Un peu vite", dit, place, -1) }
                else if x >= 0.1 { dire(.bien, "Bon rythme", dit, place, 0) }
                else if x > -0.2 { dire(.presque, "Ça stagne", "Ton poids ne bouge presque pas", place, 1) }
                else { dire(.loin, "Ça descend", dit, place, 1) }
            }
        }
        return (l, besoin)
    }

    // MARK: Le haut de la page

    /// Le jour où l'on arrive au but, quand le poids y va : compté depuis la dernière pesée, il ne glisse pas les jours où l'on ne se
    /// pèse pas. `texte` : « début mars », « à la mi-février », « en juin ».
    func arrivee() -> (dans: Int, avant: String, texte: String)? {
        guard let r = p.connu, let reste, !atteint, !contraire, !garder, r != 0, (r < 0) == (reste < 0) else { return nil }
        let dans = reste / r * 7 - Double(p.age)
        guard dans > 0, dans <= 365 else { return nil }
        let (_, m, j) = Jours.civil(Jours.numero(Jours.decaler(c.aujourdHui, Int(dans))) ?? 0), nom = DatesFr.mois[m - 1]
        // Le jour exact serait faux de deux semaines une fois sur dix.
        if dans > 75 { return (Int(dans), "en ", nom) }
        return (Int(dans), j > 10 && j <= 20 ? "à la " : "", j <= 10 ? "début " + nom : j <= 20 ? "mi-" + nom : "fin " + nom)
    }

    var quand: String { p.age <= 7 ? "en ce moment" : p.age < 300 ? "le " + DatesFr.jourCourt(p.dernier) : "il y a longtemps" }

    /// La part du chemin faite, du départ au but.
    private var avance: Double? {
        if atteint { return 1 }
        guard let a = p.actuel, let but, let depart = p.depart else { return nil }
        return abs(depart - but) < 0.5 ? 0 : Swift.max(0, Swift.min(0.97, (depart - a) / (depart - but)))
    }

    func haut(_ besoin: Int?) -> Reperes.Haut {
        let quand = self.quand
        func dire(_ cas: Reperes.Cas, _ titre: String, _ sous: String, fort: String = "", _ avance: Double? = nil) -> Reperes.Haut {
            .init(cas: cas, titre: titre, sous: sous, fort: fort, depart: p.depart.map(Self.un), actuel: actuel, but: but, avance: avance, quand: quand)
        }
        guard let actuel else {
            return dire(.sansPesee, but.map { "Ton but : " + Self.kg($0) } ?? "Tout commence ici", "Ta première pesée te place sur le chemin.", 0)
        }
        if p.age >= LecturePoids.recent {
            return dire(.ancienne, "Ton poids a dû bouger", "Dernière pesée : \(Self.kg(actuel)), \(p.age < 300 ? Self.leJour(p.dernier) : "il y a longtemps").", avance)
        }
        if let saut = p.saut {
            return dire(.saut, "C'est bien toi ?", "\(Self.kg(saut.apres)) sur la balance, \(Self.kg(saut.avant)) le \(DatesFr.jourCourt(saut.jourAvant))")
        }
        if protege && (objectif == "seche" || (reste ?? 0) < -Self.presDuBut || besoin == 1) {
            if c.mineur { return dire(.tropBas, "Tu grandis encore", "Avant 18 ans, on ne cherche pas à maigrir.") }
            return dire(.tropBas, "Tu es déjà mince", "\(Self.kg(actuel)) pour \(Self.fr(MathJS.nombre(c.profil["height"]) / 100, 2))\(Self.nb)m : ne descends pas plus.")
        }
        if let but, let reste {
            if atteint { return dire(.atteint, "Tu y es !", abs(reste) < 0.95 ? "\(Self.kg(but)) : à toi de les garder." : "Tu visais \(Self.kg(but)), tu es à \(Self.kg(actuel)).", 1) }
            if contraire { return dire(.contraire, "Ton but ne colle pas", objectif == "seche" ? "Tu es en sèche, mais tu vises plus lourd." : "Tu prends de la masse, mais tu vises moins.") }
            return versLeBut(reste, dire, besoin)
        }
        if garder {
            guard let r = p.connu, let pct else { return dire(.maintien, "\(Self.kg(actuel)) \(quand)", "Dans \(Self.jours(resteASuivre)), tu sauras si ça tient.") }
            if abs(pct) <= 0.25 { return dire(.maintien, "Ton poids tient bon", "\(Self.kg(actuel)), stable depuis un mois.") }
            return dire(.maintien, r < 0 ? "Ton poids descend" : "Ton poids monte", "\(Self.kg(actuel)), soit \(Self.ecart(r * 4)) de \(r < 0 ? "moins" : "plus") en un mois.")
        }
        let d = p.depuisDebut, invite = "Choisis ton but, et le chemin s'affiche."
        let bienParti = p.recul >= LecturePoids.essai && abs(d) >= 0.5 && (d < 0) == (objectif == "seche")
        return dire(.sansBut, bienParti ? "Déjà \(Self.ecart(d)) de \(d < 0 ? "moins" : "plus")" : "\(Self.kg(actuel)) \(quand)", invite)
    }

    /// Combien de jours de pesées il manque pour se prononcer.
    private var resteASuivre: Int {
        if case .inconnu(let j) = p.rythme { return j }
        return Swift.max(1, LecturePoids.verdict - p.recul)
    }

    private func versLeBut(_ reste: Double, _ dire: (Reperes.Cas, String, String, String, Double?) -> Reperes.Haut, _ besoin: Int?) -> Reperes.Haut {
        let titre = "Encore \(Self.ecart(reste)) à \(reste < 0 ? "perdre" : "prendre")", avance = self.avance
        if garder { return dire(.contraire, titre, objectif == "maintien" ? "Mais en maintien, ton poids ne bouge pas." : "En recomposition, ton poids bouge peu.", "", avance) }
        guard let r = p.connu, let pct else { return dire(.neuf, titre, "Dans \(Self.jours(resteASuivre)), je te dirai quand tu y seras.", "", avance) }
        let bonSens = (r < 0) == (reste < 0)
        if !bonSens && abs(pct) >= 0.2 { return dire(.eloigne, titre, "Mais tu \(r < 0 ? "perds" : "prends") \(Self.ecart(r)) par semaine.", "", avance) }
        if !bonSens || abs(pct) < (reste < 0 ? 0.2 : 0.1) { return dire(.stable, titre, "Ton poids ne bouge plus depuis un mois.", "", avance) }
        if besoin == 1 && reste < 0 { return dire(.route, titre, "Tu vas un peu trop vite pour tes muscles.", "", avance) }
        guard let arrivee = arrivee() else {
            // Peut-être déjà là, faute de pesée récente ; ou encore plus d'un an de route : on dit plutôt ce qui est fait.
            if reste / r * 7 - Double(p.age) <= 0 { return dire(.route, titre, "Tu y es peut-être déjà : pèse-toi.", "", avance) }
            let fait = p.depart.flatMap { d in p.actuel.map { abs($0 - d) } } ?? 0
            return dire(.route, titre, fait >= 1 ? "Déjà \(Self.ecart(fait)) de \(reste < 0 ? "moins" : "plus") : continue comme ça." : "Un pas après l'autre : ça prendra plus d'un an.", "", avance)
        }
        if arrivee.dans < 10 { return dire(.route, titre, "À ce rythme, tu y es dans quelques jours.", "", avance) }
        return dire(.route, titre, "À ce rythme, tu y es \(arrivee.avant)\(arrivee.texte).", arrivee.texte, avance)
    }

    // MARK: Les repas

    /// Les quatre dernières semaines, sans aujourd'hui (la journée n'est pas finie).
    var mois: Range<Int> { Swift.max(0, s.taille - 29)..<Swift.max(0, s.taille - 1) }

    /// La ligne des repas, et ce que dit le carnet : 1, noté en dessous de l'objectif ; −1, au-dessus.
    func repas(_ besoin: Int?) -> (Reperes.Ligne, carnetDit: Int) {
        var l = Reperes.Ligne(sujet: .repas, ideal: 0.5...0.7)
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ place: Double? = nil) {
            l.etat = e
            l.mot = mot
            l.phrase = phrase
            l.place = place.map { Self.poser($0, e, l.ideal) }
        }
        let n = s.taille, bilan = s.repasNotes(mois), nb = Self.nb
        guard let dernier = (0..<n).last(where: { s.rempli[$0] }) else {
            dire(.neutre, "Pas noté", "Note tes repas pour les voir ici")
            return (l, 0)
        }
        if n - 1 - dernier > 7 {
            dire(.neutre, "En pause", "Rien de noté depuis \(Self.jours(n - 1 - dernier))")
            return (l, 0)
        }
        guard bilan.pleins.count >= 4, bilan.vise > 0 else {
            if bilan.partiels.count >= 3 { dire(.neutre, "Incomplet", "Il manque des repas dans ton carnet") }
            else if bilan.pleins.isEmpty { dire(.neutre, "C'est parti", "Ton premier avis arrive bientôt") }
            else { dire(.neutre, "À suivre", "Encore \(Self.jours(4 - bilan.pleins.count)) à noter pour un avis") }
            return (l, 0)
        }
        let marge = objectif == "masse" ? Regles.depassementMasse : Regles.depassement, x = (bilan.mange - bilan.vise) / bilan.vise
        let dit = x < -Regles.manque ? 1 : x > marge ? -1 : 0
        let kcal = Self.fr(MathJS.max(10, MathJS.arrondi(abs(bilan.mange - bilan.vise) / 10) * 10)) + nb + "kcal"
        let place = Self.placer(x, [-0.4, -Regles.manque, marge, 0.4], [0.04, 0.5, 0.7, 0.96]), ton: Reperes.Etat = abs(x) > 0.2 ? .loin : .presque
        switch (besoin, dit) {
        case (nil, 0), (.some(0), 0): dire(.bien, "Dans le vert", "Tu manges ce qu'il te faut", place)
        // La balance dit que c'est bon : c'est elle qui a raison, pas le carnet.
        case (.some(0), _): dire(.bien, "Ça marche", atteint && !garder ? "Tes repas t'ont mené au but" : "Ne change rien, ton poids suit", 0.6)
        case (nil, 1), (.some(1), 1): dire(ton, ton == .loin ? "Trop peu" : "Un peu juste", "Il te manque \(kcal) par jour", place)
        case (.some(1), _) where protege: dire(.loin, "Trop peu", "Mange un peu plus chaque jour", 0.3)
        case (_, -1) where protege: dire(.bien, "Dans le vert", "Tu manges à ta faim, c'est bien", 0.6)
        case (nil, _), (.some(-1), -1): dire(ton, ton == .loin ? "Beaucoup trop" : "Un peu trop", "\(kcal) de trop par jour", place)
        // Le carnet et la balance ne vont pas ensemble : des oublis, ou un objectif qui doit bouger.
        case (.some(-1), 1): dire(.presque, "À vérifier", "Il manque des choses dans ton carnet", 0.4)
        default: dire(.presque, "À ajuster", suitLaBalance ? "Ton objectif va s'adapter lundi" : "Ton objectif est à revoir", besoin == 1 ? 0.4 : 0.8)
        }
        return (l, dit)
    }

    /// L'objectif se corrige chaque lundi d'après la balance.
    private var suitLaBalance: Bool { c.profil["ajustementBalance"] != .bool(false) && c.accesPro }

    // MARK: La force

    struct Force {
        var ligne = Reperes.Ligne(sujet: .force, ideal: 0.5...1)
        /// Une charge une fois et demie au-dessus de toutes les autres : la série, et sa séance.
        var etonnante: (serie: String, rang: Int)?
        var jamais = false, enPause = false
    }

    private static func jour(_ h: JSONValeur) -> String { h["date"]?.texte ?? "" }

    func force() -> Force {
        var f = Force()
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ place: Double? = nil) {
            f.ligne.etat = e
            f.ligne.mot = mot
            f.ligne.phrase = phrase
            f.ligne.place = place.map { Self.poser($0, e, f.ligne.ideal) }
        }
        let auj = c.aujourdHui, deuxSemaines = Jours.decaler(auj, -13), quatreSemaines = Jours.decaler(auj, -27), jour = Self.jour
        let faites = carnet.historique.filter { h in
            Jours.numero(jour(h)) != nil && !MathJS.avant(auj, jour(h)) && Carnet.exercices(h).contains { Carnet.series($0).contains(where: Carnet.fait) }
        }.sorted { MathJS.avant(jour($0), jour($1)) }
        guard let derniere = faites.last else {
            f.jamais = true
            dire(.neutre, "À commencer", "Ta première séance t'attend")
            return f
        }
        guard !MathJS.avant(jour(derniere), deuxSemaines) else {
            f.enPause = true
            let k = Jours.ecart(de: jour(derniere), a: auj) ?? 0
            dire(.neutre, "En pause", k < 100 ? "Pas de séance depuis \(Self.jours(k))" : "Pas de séance depuis longtemps")
            return f
        }
        let recentes = faites.filter { !MathJS.avant(jour($0), quatreSemaines) }
        var avant = faites.filter { MathJS.avant(jour($0), quatreSemaines) }
        // Le dernier mois d'entraînement d'avant, jusqu'à quatre mois en arrière : une pause ne fait pas perdre la comparaison.
        var pause = zip(recentes, recentes.dropFirst()).map { Jours.ecart(de: jour($0), a: jour($1)) ?? 0 }.max() ?? 0
        if let der = avant.last.map(jour), let pr = recentes.first.map(jour) {
            let vide = Jours.ecart(de: der, a: pr) ?? 0, debut = Jours.decaler(der, -27)
            pause = Swift.max(pause, vide)
            avant = vide > 120 ? [] : avant.filter { !MathJS.avant(jour($0), debut) }
        }
        var ids: [JSONValeur] = []
        for h in recentes { for e in Carnet.exercices(h) { if let id = e["exerciceId"], !ids.contains(id) { ids.append(id) } } }
        /// La meilleure série d'un exercice, séance par séance.
        func meilleures(_ id: JSONValeur, _ l: [JSONValeur]) -> [(h: JSONValeur, m: Carnet.Meilleur)] {
            l.compactMap { h in carnet.meilleur(id, dans: [h]).flatMap { $0.valeur.isFinite && $0.valeur > 0 ? (h, $0) : nil } }
        }
        var comparables: [Double] = [], premiers: [Double] = [], mesurees = 0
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
            if !r.isEmpty { mesurees += 1 }
            func compare(_ x: Double?, _ y: Double?) -> Double? { x.flatMap { x in y.map { Swift.max(-0.5, Swift.min(0.5, $0 / x - 1)) } } }
            if let v = compare(a.map(\.m.valeur).max(), r.map(\.m.valeur).max()) { comparables.append(v) }
            // Ses débuts, face à ses deux dernières semaines.
            if let debut = r.first.map({ jour($0.h) }) {
                func depuis(_ h: JSONValeur) -> Int { Jours.ecart(de: debut, a: jour(h)) ?? 0 }
                if let v = compare(r.filter { depuis($0.h) < 7 }.map(\.m.valeur).max(), r.filter { depuis($0.h) >= 7 && !MathJS.avant(jour($0.h), deuxSemaines) }.map(\.m.valeur).max()) { premiers.append(v) }
            }
        }
        let auDebut = comparables.isEmpty, parts = (auDebut ? premiers : comparables).sorted(), k = parts.count
        if mesurees == 0 { dire(.neutre, "Pas notée", "Note tes charges pour la voir") }
        else if parts.isEmpty { dire(.neutre, "À suivre", recentes.count == 1 ? "Première séance faite, bravo" : "Refais les mêmes exercices") }
        else {
            // Le milieu, pas la moyenne : un exercice qui s'emballe ne parle pas pour les autres.
            let v = k >= 3 ? (k % 2 == 1 ? parts[k / 2] : (parts[k / 2 - 1] + parts[k / 2]) / 2) : parts.reduce(0, +) / Double(k)
            let pc = MathJS.arrondi(v * 100), place = Self.placer(v, [-0.12, -0.02, 0, 0.15], [0.04, 0.5, 0.56, 0.95]), qui = auDebut ? "qu'au début" : "qu'avant"
            if pc >= 2 { dire(.bien, "Ça monte", "Tu soulèves \(Self.fr(pc))\(Self.nb)% de plus \(qui)", place) }
            else if pc >= -2 { dire(.bien, "Ça tient", "Tu soulèves autant \(qui)", place) }
            else if pause >= 14 { dire(.neutre, "Reprise", "Tu reprends : ça va revenir") }
            else { dire(pc <= -7 ? .loin : .presque, "Ça baisse", "Tu soulèves \(Self.fr(-pc))\(Self.nb)% de moins \(qui)", place) }
        }
        return f
    }

    // MARK: Le cardio, et les pas

    struct CardioLu {
        var ligne = Reperes.Ligne(sujet: .cardio, ideal: 0.74...1)
        /// Un jour à plus de douze heures de sport : sa durée est sans doute une faute de frappe.
        var tropLong: String?
        /// Les minutes par semaine (une intense compte double), et les pas par jour quand ils sont notés.
        var minutes = 0.0
        var pas: Double?
    }

    static let pasIdeal = 8000.0

    func cardio() -> CardioLu {
        var l = CardioLu()
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ part: Double? = nil) {
            l.ligne.etat = e
            l.ligne.mot = mot
            l.ligne.phrase = phrase
            l.ligne.place = part.map { Self.poser(Self.placer($0, [0, 1, 2], [0.04, 0.74, 0.95]), e, l.ligne.ideal) }
        }
        let auj = c.aujourdHui, debut = Jours.decaler(auj, -27), nb = Self.nb
        var parJour: [String: Double] = [:]
        for x in c.seancesCardio(ouvertesDepuis: debut) where !MathJS.avant(x.jour, debut) && !MathJS.avant(auj, x.jour) {
            let m = Cardio.minutesEquiv(x.w)
            if m.isFinite { parJour[x.jour, default: 0] += m }
        }
        l.tropLong = parJour.filter { $0.value > 2 * Cardio.dureeMax }.map(\.key).max(by: MathJS.avant)
        // Une journée ne compte pas plus de six heures : au-delà, une faute de frappe tiendrait le mois à elle seule.
        let minutes = parJour.values.reduce(0) { $0 + Swift.min($1, Cardio.dureeMax) }
        // Les semaines vraiment vécues, quatre au plus.
        let premier = c.premierJourSuivi.flatMap { Jours.numero($0) == nil || MathJS.avant(auj, $0) ? nil : $0 } ?? auj
        let semaines = Swift.max(1, Swift.min(4, Double((Jours.ecart(de: premier, a: auj) ?? 0) + 1) / 7))
        l.minutes = MathJS.arrondi(minutes / semaines)
        l.pas = s.pasParJour(mois).map { MathJS.arrondi($0 / 100) * 100 }
        let cible = Cardio.objectif.cible
        if l.minutes >= cible {
            dire(.bien, "Objectif tenu", l.minutes < 600 ? "\(Self.fr(l.minutes))\(nb)min par semaine" : "\(Self.fr(MathJS.arrondi(l.minutes / 60)))\(nb)h par semaine", l.minutes / cible)
        } else if let pas = l.pas, pas >= Self.pasIdeal {
            dire(.bien, "Tu marches assez", "\(Self.fr(pas)) pas par jour, ça compte", pas / Self.pasIdeal)
        } else if l.minutes > 0 {
            dire(.presque, "Encore un peu", "Il te manque \(Self.fr(cible - l.minutes))\(nb)min par semaine", Swift.max(l.minutes / cible, (l.pas ?? 0) / Self.pasIdeal))
        } else if let pas = l.pas, pas >= Self.pasIdeal / 2 {
            dire(.presque, "Encore un peu", "\(Self.fr(pas)) pas par jour, vise \(Self.fr(Self.pasIdeal))", pas / Self.pasIdeal)
        } else {
            dire(.neutre, "À commencer", "Une marche de 30\(nb)min, ça compte")
        }
        return l
    }

    // MARK: Une seule chose à faire

    /// D'abord ce qui n'a pas l'air vrai, puis la santé, puis ce qui manque pour y voir clair, puis le plus utile ; et sinon, continuer.
    private func conseil(_ haut: Reperes.Haut, besoin: Int?, carnetDit: Int, repas: Reperes.Ligne, force: Force, cardio: CardioLu) -> Reperes.Conseil {
        func dire(_ titre: String, _ sous: String, _ bouton: String = "", _ action: Reperes.Action? = nil) -> Reperes.Conseil {
            .init(titre: titre, sous: sous, bouton: bouton, action: action)
        }
        if haut.cas == .saut { return dire("Cette pesée m'étonne", "Regarde si c'est bien la tienne", "Vérifier", .pesees) }
        if let kilos = p.ecartee, p.age <= 7 { return dire("Cette pesée m'étonne", "\(Self.kg(kilos)) : c'est bien toi ?", "Vérifier", .pesees) }
        if let i = s.journeeEnorme() {
            return dire("Un repas m'étonne", "\(Self.fr(Swift.min(s.consomme[i] ?? 0, 999_999)))\(Self.nb)kcal le \(DatesFr.jourCourt(s.jour(i)))", "Vérifier", .jour(s.jour(i)))
        }
        if let x = force.etonnante { return dire("Une charge m'étonne", x.serie, "Vérifier", .seancePassee(x.rang)) }
        if let d = cardio.tropLong { return dire("Une séance m'étonne", "Sa durée, le \(DatesFr.jourCourt(d))", "Vérifier", .cardio) }
        switch haut.cas {
        case .sansPesee: return dire("Commence par te peser", "Le matin, à jeun", "Me peser", .peser)
        case .ancienne: return dire("Pèse-toi demain matin", "À jeun : tout se remet à jour", "Me peser", .peser)
        case .tropBas:
            return objectif == "seche" || (reste ?? 0) < -Self.presDuBut ? dire("Passe en maintien", "Et mange à ta faim", "Changer", .objectif)
                : dire("Mange un peu plus", "Pour ne plus perdre de poids", "Des idées", .idees("Qu'est-ce que je peux manger de plus chaque jour ?"))
        case .contraire: return dire("Mets ton objectif à jour", garder ? "Ou change ton poids visé" : "Il contredit ton poids visé", "Changer", .objectif)
        case .atteint where !garder: return dire("Passe en maintien", "Pour garder ton résultat", "Changer", .objectif)
        default: break
        }
        if but == nil && !garder { return dire("Choisis ton but", "Je te dirai quand tu y seras", "Choisir", .but) }
        if repas.etat == .neutre { return dire("Note tes repas", s.repasNotes(mois).pleins.isEmpty ? "Quatre jours, et tu as ton avis" : "Même en gros, ça suffit", "Noter", .noter) }
        if carnetDit == 1 && besoin == -1 { return dire("Cherche les oublis", "Huile, sauces, boissons") }
        if carnetDit == 1 && besoin != 0 { return dire("Mange un peu plus", "Une collation de plus par jour", "Des idées", .idees("Quelle collation je peux ajouter chaque jour ?")) }
        if carnetDit == -1 && besoin != 0 && besoin != 1 && !protege { return dire("Allège un repas par jour", "Le soir, c'est le plus simple", "Des idées", .idees("Comment alléger mon dîner sans avoir faim ?")) }
        if besoin == 1 || besoin == -1 { return suitLaBalance ? dire("Continue à te peser", "Ton objectif s'adapte le lundi") : dire("Laisse l'app ajuster", "D'après ta balance", "Activer", .ajuster) }
        if force.ligne.etat == .loin || force.ligne.etat == .presque { return dire("Repose-toi mieux", "Dors plus, garde tes charges") }
        if force.enPause { return dire("Reprends en douceur", "Une séance courte suffit", "Séance", .seance) }
        if force.jamais { return dire("Essaie une séance", "Vingt minutes suffisent", "Séance", .seance) }
        if cardio.ligne.etat != .bien { return dire("Marche un peu plus", "Une sortie de 30\(Self.nb)min par semaine") }
        return p.connu == nil ? dire("Continue à te peser", "Une fois par semaine suffit") : dire("Continue comme ça", "Tout va dans le bon sens")
    }
}

extension SeriesProgres {
    /// Les repas notés de ces jours-là : les journées entières (elles seules comptent), celles à moitié notées, et la moyenne des
    /// premières face à leur objectif. Une journée énorme compte pour deux fois et demie l'objectif, pas plus : une faute de frappe à
    /// 25 000 kcal ne fait plus la moyenne du mois.
    func repasNotes(_ jours: some Sequence<Int>) -> (pleins: [Int], partiels: [Int], mange: Double, vise: Double) {
        var pleins: [Int] = [], partiels: [Int] = []
        for i in jours where rempli.indices.contains(i) && rempli[i] {
            if comptable(i) && (cible[i] ?? 0) > 0 { pleins.append(i) } else if i < taille - 1 { partiels.append(i) }
        }
        return (pleins, partiels, Self.moyenne(pleins.map(mangePlafonne)), Self.moyenne(pleins.map { cible[$0] ?? 0 }))
    }

    func mangePlafonne(_ i: Int) -> Double { Swift.min(consomme[i] ?? 0, 2.5 * (cible[i] ?? 0)) }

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
