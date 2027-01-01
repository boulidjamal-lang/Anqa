import Foundation

/// Les nombres et les jours de Progrès, écrits comme on les dit.
enum Mots {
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
    /// « le 7 déc. », « le 1er mai ».
    static func leCourt(_ d: String) -> String { "le " + DatesFr.apresLe(DatesFr.jourCourt(d)) }
    static func parSemaine(_ r: Double) -> String { "Tu \(r < 0 ? "perds" : "prends") \(ecart(r)) par semaine" }

    /// La grande phrase d'un détail, coupée en deux lignes à peu près égales : « Tu perds 300 g / par semaine ».
    static func deuxLignes(_ t: String) -> String {
        guard t.count > 17 else { return t }
        let coupes = t.indices.filter { t[$0] == " " && (t.index(after: $0) == t.endIndex || !":;!?»".contains(t[t.index(after: $0)])) }
        guard let i = coupes.min(by: { a, b in
            func plusLongue(_ i: String.Index) -> Int { Swift.max(t[..<i].count, t[i...].count - 1) }
            return plusLongue(a) < plusLongue(b)
        }) else { return t }
        return t[..<i] + "\n" + t[t.index(after: i)...]
    }

    /// Une valeur placée sur la jauge, entre des bornes qui montent.
    static func placer(_ x: Double, _ bornes: [Double], _ places: [Double]) -> Double {
        guard x > bornes[0] else { return places[0] }
        for i in 1..<bornes.count where x <= bornes[i] {
            return places[i - 1] + (x - bornes[i - 1]) / (bornes[i] - bornes[i - 1]) * (places[i] - places[i - 1])
        }
        return places[places.count - 1]
    }

    /// Le rond d'une ligne : bien à l'intérieur de l'idéal quand c'est bien (la bande se voit des deux côtés), à l'extérieur sinon.
    static func poser(_ x: Double, _ etat: Reperes.Etat, _ ideal: ClosedRange<Double>) -> Double {
        if etat == .bien { return Swift.min(ideal.upperBound - 0.05, Swift.max(ideal.lowerBound + 0.05, x)) }
        let milieu = (ideal.lowerBound + ideal.upperBound) / 2
        return x > milieu && ideal.upperBound < 0.95 ? Swift.max(ideal.upperBound + 0.03, x) : Swift.min(ideal.lowerBound - 0.03, x)
    }
}

/// Le poids face au but : où l'on en est, si l'on y va, quand on y sera, et ce que dit la balance. La page Progrès, son détail et le
/// conseil d'Hector s'en servent : ils disent la même chose.
struct LectureBut {
    let c: Calculs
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
    static let presDuBut = 0.3

    init(_ c: Calculs) {
        self.c = c
        let lu = c.lecturePoids(), vise = c.poidsViseSur, vers = c.objectifEnVigueur, kilos = lu.actuel
        let ici = kilos.map(Mots.un), ecart = ici.flatMap { a in vise.map { Mots.un($0 - a) } }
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

    // MARK: Le poids

    /// La ligne du poids, et ce que dit la balance : 1, il faudrait manger plus ; −1, manger moins ; 0, c'est bien ; rien tant
    /// qu'on ne sait pas.
    func ligne() -> (Reperes.Ligne, besoin: Int?) {
        var l = Reperes.Ligne(.poids, ideal: 0.34...0.68), besoin: Int?
        func dire(_ e: Reperes.Etat, _ mot: String, _ phrase: String, _ place: Double? = nil, _ b: Int? = nil, detail: String) {
            l.dire(e, mot, phrase, place, detail: detail)
            besoin = b
        }
        guard let kilos = p.actuel, let actuel else {
            dire(.neutre, "Pas de pesée", "Une pesée par semaine suffit", detail: "**Le matin, à jeun** : c'est là qu'elle est la plus juste.")
            return (l, nil)
        }
        if p.age >= LecturePoids.recent {
            dire(.neutre, "À mettre à jour", p.age < 100 ? "Pas de pesée depuis \(Mots.jours(p.age))" : "Pas de pesée depuis longtemps", detail: "La dernière : **\(Mots.kg(actuel))**\(p.age < 300 ? ", \(Mots.leJour(p.dernier))" : "").")
            return (l, nil)
        }
        if let saut = p.saut {
            let monte = saut.apres > saut.avant
            dire(.presque, "À vérifier", "\(Mots.ecart(saut.apres - saut.avant)) de \(monte ? "plus" : "moins") en \(Mots.jours(saut.jours))", monte ? 0.96 : 0.04,
                 detail: "**\(Mots.kg(saut.apres))** sur la balance, \(Mots.kg(saut.avant)) \(Mots.leCourt(saut.jourAvant)).")
            return (l, nil)
        }
        switch p.rythme {
        case .inconnu(let jours):
            let d = p.depuisDebut
            dire(.neutre, "À suivre", p.recul < 7 ? "\(Mots.kg(actuel)) : c'est ton départ" : abs(d) < 0.25 ? "Ton poids n'a pas bougé" : "\(Mots.ecart(d)) de \(d < 0 ? "moins" : "plus") depuis le début",
                 detail: "Dans **\(Mots.jours(jours))**, je te dirai ton vrai rythme.")
        case .aConfirmer(let r):
            dire(.neutre, "À confirmer", abs(r) / kilos * 100 < 0.2 ? "Il tient bon, pour l'instant" : "Environ \(Mots.ecart(r)) de \(r < 0 ? "moins" : "plus") par semaine",
                 detail: "Encore **\(Mots.jours(resteASuivre))** de pesées pour en être sûr.")
        case .connu(let r):
            let x = r / kilos * 100, dit = Mots.parSemaine(r)
            if atteint && !garder && abs(reste ?? 0) < 0.95 {
                dire(.bien, "But atteint", "Maintenant, garde ce poids", 0.5, 0, detail: "Tu visais **\(Mots.kg(but ?? actuel))** : bravo.")
            } else if sens == 0 {
                // Tenir, à deux cents grammes près. Quand maigrir est déconseillé, remonter est une bonne nouvelle.
                let place = Mots.placer(x, [-1, -0.25, 0.25, 1], [0.04, 0.34, 0.68, 0.96])
                if abs(x) <= 0.25 { dire(.bien, "Stable", "Ton poids tient bon", place, 0, detail: protege ? "**C'est bien** : ne descends pas plus." : "**C'est ce qu'il faut** : continue comme ça.") }
                else if protege && x > 0 { dire(.bien, "C'est bien", dit, place, 0, detail: c.mineur ? "**C'est normal** : tu grandis encore." : "**C'est une bonne nouvelle** à ton poids.") }
                else {
                    dire(protege || abs(x) > 0.6 ? .loin : .presque, protege ? "Attention" : x < 0 ? "Ça descend" : "Ça monte", dit, place, x < 0 ? 1 : -1,
                         detail: !protege ? "**Ton poids doit tenir** : ajuste un peu tes repas." : c.mineur ? "**Avant 18 ans**, on ne cherche pas à maigrir." : "**À ton poids**, mieux vaut ne plus maigrir.")
                }
            } else {
                let autre = "**Tu vises l'inverse** : ça se joue dans tes repas.", rien = "**Depuis un mois** : ça se joue dans tes repas."
                if sens < 0 {
                    let place = Mots.placer(-x, [-0.7, 0, 0.2, 1, 1.8], [0.04, 0.2, 0.34, 0.68, 0.96])
                    if x < -1 { dire(.loin, "Trop vite", dit, place, 1, detail: "**C'est trop vite** : tu perds aussi du muscle.") }
                    else if x <= -0.2 { dire(.bien, "Bon rythme", dit, place, 0, detail: "**C'est un bon rythme** pour garder tes muscles.") }
                    else if x < 0.2 { dire(.presque, "Ça stagne", "Ton poids ne bouge presque plus", place, -1, detail: rien) }
                    else { dire(.loin, "Ça monte", dit, place, -1, detail: autre) }
                } else {
                    let place = Mots.placer(x, [-0.7, 0, 0.1, 0.5, 1.2], [0.04, 0.2, 0.34, 0.68, 0.96])
                    if x > 0.5 { dire(.presque, "Un peu vite", dit, place, -1, detail: "**C'est un peu vite** : tu prends aussi du gras.") }
                    else if x >= 0.1 { dire(.bien, "Bon rythme", dit, place, 0, detail: "**C'est un bon rythme** : surtout du muscle.") }
                    else if x > -0.2 { dire(.presque, "Ça stagne", "Ton poids ne bouge presque pas", place, 1, detail: rien) }
                    else { dire(.loin, "Ça descend", dit, place, 1, detail: autre) }
                }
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
        let d = Self.date(dans: dans, aujourdHui: c.aujourdHui)
        return (Int(dans), d.avant, d.texte)
    }

    /// Une date à venir, dite sans faire croire qu'on la connaît au jour près : « début mars », « à la mi-février », « en juin ».
    static func date(dans: Double, aujourdHui: String) -> (avant: String, texte: String) {
        let (_, m, j) = Jours.civil(Jours.numero(Jours.decaler(aujourdHui, Int(dans))) ?? 0), nom = DatesFr.mois[m - 1]
        // Le jour exact serait faux de deux semaines une fois sur dix.
        if dans > 75 { return ("en ", nom) }
        return (j > 10 && j <= 20 ? "à la " : "", j <= 10 ? "début " + nom : j <= 20 ? "mi-" + nom : "fin " + nom)
    }

    var quand: String { p.age <= 7 ? "en ce moment" : p.age < 300 ? Mots.leCourt(p.dernier) : "il y a longtemps" }

    /// La part du chemin faite, du départ au but.
    private var avance: Double? {
        if atteint { return 1 }
        guard let a = p.actuel, let but, let depart = p.depart else { return nil }
        return abs(depart - but) < 0.5 ? 0 : Swift.max(0, Swift.min(0.97, (depart - a) / (depart - but)))
    }

    func haut(_ besoin: Int?) -> Reperes.Haut {
        let quand = self.quand
        func dire(_ cas: Reperes.Cas, _ titre: String, _ sous: String, fort: String = "", _ avance: Double? = nil) -> Reperes.Haut {
            .init(cas: cas, titre: titre, sous: sous, fort: fort, depart: p.depart.map(Mots.un), actuel: actuel, but: but, avance: avance, quand: quand)
        }
        guard let actuel else {
            return dire(.sansPesee, but.map { "Ton but : " + Mots.kg($0) } ?? "Tout commence ici", "Ta première pesée te place sur le chemin.", 0)
        }
        if p.age >= LecturePoids.recent {
            return dire(.ancienne, "Ton poids a dû bouger", "Dernière pesée : \(Mots.kg(actuel)), \(p.age < 300 ? Mots.leJour(p.dernier) : "il y a longtemps").", avance)
        }
        if let saut = p.saut {
            return dire(.saut, "C'est bien toi ?", "\(Mots.kg(saut.apres)) sur la balance, \(Mots.kg(saut.avant)) \(Mots.leCourt(saut.jourAvant))")
        }
        if protege && (objectif == "seche" || (reste ?? 0) < -Self.presDuBut || besoin == 1) {
            if c.mineur { return dire(.tropBas, "Tu grandis encore", "Avant 18 ans, on ne cherche pas à maigrir.") }
            return dire(.tropBas, "Tu es déjà mince", "\(Mots.kg(actuel)) pour \(Mots.fr(MathJS.nombre(c.profil["height"]) / 100, 2))\(Mots.nb)m : ne descends pas plus.")
        }
        if let but, let reste {
            if atteint { return dire(.atteint, "Tu y es !", abs(reste) < 0.95 ? "\(Mots.kg(but)) : à toi de les garder." : "Tu visais \(Mots.kg(but)), tu es à \(Mots.kg(actuel)).", 1) }
            if contraire { return dire(.contraire, "Ton but ne colle pas", objectif == "seche" ? "Tu es en sèche, mais tu vises plus lourd." : "Tu prends de la masse, mais tu vises moins.") }
            return versLeBut(reste, dire, besoin)
        }
        if garder {
            guard let r = p.connu, let pct else { return dire(.maintien, "\(Mots.kg(actuel)) \(quand)", "Dans \(Mots.jours(resteASuivre)), tu sauras si ça tient.") }
            if abs(pct) <= 0.25 { return dire(.maintien, "Ton poids tient bon", "\(Mots.kg(actuel)), stable depuis un mois.") }
            return dire(.maintien, r < 0 ? "Ton poids descend" : "Ton poids monte", "\(Mots.kg(actuel)), soit \(Mots.ecart(r * 4)) de \(r < 0 ? "moins" : "plus") en un mois.")
        }
        let d = p.depuisDebut, invite = "Choisis ton but, et le chemin s'affiche."
        let bienParti = p.recul >= LecturePoids.essai && abs(d) >= 0.5 && (d < 0) == (objectif == "seche")
        return dire(.sansBut, bienParti ? "Déjà \(Mots.ecart(d)) de \(d < 0 ? "moins" : "plus")" : "\(Mots.kg(actuel)) \(quand)", invite)
    }

    /// Combien de jours de pesées il manque pour se prononcer.
    private var resteASuivre: Int {
        if case .inconnu(let j) = p.rythme { return j }
        return Swift.max(1, LecturePoids.verdict - p.recul)
    }

    private func versLeBut(_ reste: Double, _ dire: (Reperes.Cas, String, String, String, Double?) -> Reperes.Haut, _ besoin: Int?) -> Reperes.Haut {
        let titre = "Encore \(Mots.ecart(reste)) à \(reste < 0 ? "perdre" : "prendre")", avance = self.avance
        if garder { return dire(.contraire, titre, objectif == "maintien" ? "Mais en maintien, ton poids ne bouge pas." : "En recomposition, ton poids bouge peu.", "", avance) }
        guard let r = p.connu, let pct else { return dire(.neuf, titre, "Dans \(Mots.jours(resteASuivre)), je te dirai quand tu y seras.", "", avance) }
        let bonSens = (r < 0) == (reste < 0)
        if !bonSens && abs(pct) >= 0.2 { return dire(.eloigne, titre, "Mais tu \(r < 0 ? "perds" : "prends") \(Mots.ecart(r)) par semaine.", "", avance) }
        if !bonSens || abs(pct) < (reste < 0 ? 0.2 : 0.1) { return dire(.stable, titre, "Ton poids ne bouge plus depuis un mois.", "", avance) }
        if besoin == 1 && reste < 0 { return dire(.route, titre, "Tu vas un peu trop vite pour tes muscles.", "", avance) }
        guard let arrivee = arrivee() else {
            // Peut-être déjà là, faute de pesée récente ; ou encore plus d'un an de route : on dit plutôt ce qui est fait.
            if reste / r * 7 - Double(p.age) <= 0 { return dire(.route, titre, "Tu y es peut-être déjà : pèse-toi.", "", avance) }
            let fait = p.depart.flatMap { d in p.actuel.map { abs($0 - d) } } ?? 0
            return dire(.route, titre, fait >= 1 ? "Déjà \(Mots.ecart(fait)) de \(reste < 0 ? "moins" : "plus") : continue comme ça." : "Un pas après l'autre : ça prendra plus d'un an.", "", avance)
        }
        if arrivee.dans < 10 { return dire(.route, titre, "À ce rythme, tu y es dans quelques jours.", "", avance) }
        return dire(.route, titre, "À ce rythme, tu y es \(arrivee.avant)\(arrivee.texte).", arrivee.texte, avance)
    }

    // MARK: Le conseil d'Hector

    /// Ce qu'Hector dit du poids sur l'écran du jour : le même avis que Progrès, avec quoi en faire. `bravo` : sa tournure du jour quand
    /// tout va bien ; `relance` : ce que l'app fait déjà quand le poids stagne.
    func conseil(bravo: String, relance: String) -> (priorite: Int, texte: String, court: String?)? {
        guard case .connu(let r) = p.rythme, let pct, p.age < LecturePoids.recent, p.saut == nil else { return nil }
        let rythme = "\(Mots.ecart(r)) par semaine", dit = "Tu \(r < 0 ? "perds" : "prends") <b>\(rythme)</b>", vise = but.map { "<b>\(Mots.kg($0))</b>" }
        if protege {
            return pct < -0.25 ? (42, "\(dit) : ce n'est pas conseillé \(c.mineur ? "avant 18 ans" : "à ton poids"). Remonte un peu tes calories.", nil) : nil
        }
        if atteint && !garder, let vise, abs(reste ?? 0) < 0.95 {
            return (30, "Tu es à ton but, \(vise) : bravo ! Passe en maintien pour le garder.", "Tu es à ton but, \(vise) : bravo !")
        }
        if sens == 0 {
            return abs(pct) <= 0.25 ? nil : (22, "\(dit) depuis un mois, alors que tu vises un poids stable.", "\(dit) alors que tu vises un poids stable.")
        }
        // Dans le sens voulu, en % du poids par semaine : trop vite, au bon rythme, presque rien, ou dans l'autre sens.
        let va = pct * Double(sens), perte = sens < 0
        if va > (perte ? 1 : 0.5) {
            return perte ? (42, "Tu perds vite : <b>\(rythme)</b>, plus de 1\(Mots.nb)% de ton poids. Remonte un peu tes calories pour garder ton muscle.", "Tu perds vite : <b>\(rythme)</b>. Remonte un peu tes calories.")
                : (36, "Tu prends un peu vite : <b>\(rythme)</b>. Un peu moins de calories, et ce sera surtout du muscle.", "Tu prends un peu vite : <b>\(rythme)</b>.")
        }
        if va >= (perte ? 0.2 : 0.1) {
            let debut = "\(dit) : \(bravo)."
            guard let vise, let a = arrivee() else { return (21, debut, nil) }
            return (21, a.dans < 10 ? "\(debut) Encore quelques jours et tu es à \(vise)." : "\(debut) À ce rythme, \(vise) \(a.avant)<b>\(a.texte)</b>.", debut)
        }
        if va > -0.2 {
            let relance = !relance.isEmpty ? relance : perte ? "Pour relancer : 100 à 150 kcal de moins par jour, ou 2\(Mots.nb)000 pas de plus." : "Pour relancer : 150 à 200 kcal de plus par jour, surtout des glucides."
            return (36, "Ton poids ne bouge presque plus depuis un mois\(vise.map { " (tu vises \($0))" } ?? ""). \(relance)", "Ton poids ne bouge presque plus depuis un mois.")
        }
        let ecart = "Ton poids \(r > 0 ? "monte" : "baisse") (<b>\(rythme)</b>) alors que tu vises \(vise ?? (perte ? "une perte" : "une prise"))."
        return (40, ecart + " L'écart vient souvent du week-end.", ecart)
    }
}
