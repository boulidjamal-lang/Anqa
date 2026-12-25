import Foundation

/// Les règles propres à l'app iPhone, là où elle s'écarte de l'appli web (bilan du 25 décembre 2026) : l'app les allume à son
/// lancement. Éteintes, le cœur suit l'appli web chiffre pour chiffre : c'est ainsi que les vecteurs des tests le vérifient.
public enum Regles {
    public static var natives = false

    // MARK: Les pas

    /// Au-delà, les pas n'ajoutent plus de calories : une longue sortie déjà notée comme séance les compterait deux fois.
    public static let pasMax = 10_000.0

    // MARK: Les protéines

    /// Par kilo de masse maigre (mesurée, sinon estimée) : en sèche et en recomposition, puis sinon.
    static let proteinesSeche = 2.6, proteines = 2.2

    // MARK: La correction d'après la balance

    /// Le filtre qui suit le poids et l'écart entre la vraie dépense et la formule, jour après jour. Réglé sur des personnes
    /// simulées (eau du corps, paliers, cycle, jours oubliés) : l'objectif bouge d'une dizaine de kcal par semaine au lieu
    /// d'une centaine, avec une erreur quatre fois plus petite.
    enum Filtre {
        /// Ce qu'une pesée peut dire de faux (variance, kg²) ; ce que le poids fait tout seul en un jour (kg) ; ce dont
        /// l'écart peut dériver en un jour (kcal) ; ce qu'on ne sait pas de lui au départ (kcal).
        static let pesee = 1.0, eau = 0.03, derive = 6.0, depart = 200.0
        /// L'incertitude sur ce qui a été mangé : un jour noté, un jour oublié, une suite de jours oubliés (kcal).
        static let note = 100.0, oubli = 500.0, longOubli = 1500.0
        /// Une pesée à plus de 3 kg de ce qu'on attend n'est pas prise (sauf si les suivantes disent pareil).
        static let ecartMax = 3.0, rejetsMax = 3
        /// En dessous, la correction ne bouge pas : l'objectif reste le même d'un lundi à l'autre.
        static let seuil = 15.0
        /// Ce qu'elle peut bouger d'un lundi à l'autre (kcal).
        static let pas = 60.0
    }

    // MARK: L'objectif

    /// De combien on passe au-dessus de l'objectif sans l'avoir dépassé : 5 % ; 15 % en prise de masse, où manger un peu plus est
    /// le but. La même limite partout : l'anneau, « Il te reste », le widget, Hector, « dans la cible » de Progrès.
    static let depassement = 0.05, depassementMasse = 0.15
    /// En dessous de l'objectif, un jour reste « dans la cible » jusqu'à 10 % de moins.
    static let manque = 0.1
}

extension Cibles {
    /// Où en est un jour face à son objectif de calories : il en reste, il est atteint, ou il est dépassé.
    public enum Etat: Sendable { case reste, atteint, depasse }

    /// La part de l'objectif qu'on peut manger en plus sans l'avoir dépassé.
    public var marge: Double { objectif == .texte("masse") ? Regles.depassementMasse : Regles.depassement }
    var margePourCent: Int { Int(MathJS.arrondi(marge * 100)) }

    public func etat(mange kcal: Double) -> Etat {
        if MathJS.arrondi(cible - kcal) >= 0 { return .reste }
        return kcal > cible * (1 + marge) ? .depasse : .atteint
    }

    /// Le jour est « dans la cible » : pas plus de 10 % en dessous, sans l'avoir dépassé.
    func dansLaCible(mange kcal: Double) -> Bool { cible > 0 && kcal >= cible * (1 - Regles.manque) && kcal <= cible * (1 + marge) }
}

extension Calculs {
    // MARK: Protéines

    /// Les protéines du jour : tant de grammes par kilo de masse maigre — mesurée par la balance, sinon estimée (Deurenberg)
    /// d'après la taille, le poids, l'âge et le sexe. Une seule règle : l'objectif ne saute ni le jour où la balance donne un %
    /// de gras, ni en passant un IMC de 30.
    func proteinesNatives(poids: Double, masseMaigre: Double?, seche: Bool) -> Double {
        let maigre = masseMaigre.flatMap { $0 > 0 && $0.isFinite ? $0 : nil } ?? masseMaigreEstimee(poids)
        return MathJS.arrondi(maigre * (seche ? Regles.proteinesSeche : Regles.proteines))
    }

    func masseMaigreEstimee(_ poids: Double) -> Double {
        let taille = MathJS.nombre(profil["height"], ou: 175) / 100, age = MathJS.nombre(profil["age"], ou: 25), femme = profil["gender"] == .texte("f")
        let grasse = 1.2 * poids / (taille * taille) + 0.23 * age - (femme ? 0 : 10.8) - 5.4
        return poids * (1 - Swift.min(60, Swift.max(femme ? 14 : 8, grasse.isFinite ? grasse : 20)) / 100)
    }

    // MARK: La correction d'après la balance

    /// Un jour, vu du filtre : ce qui a été mangé et ce que la formule prévoyait, quand la journée est notée en entier ; la pesée.
    private struct JourDuFiltre {
        var kcal: Double?
        var formule: Double?
        var pesee: Double?
    }

    /// La correction de chaque lundi (règles de l'app) : un filtre suit, jour après jour, le poids et l'écart entre la vraie
    /// dépense et la formule. L'eau du corps, qui fait bouger la balance d'un jour à l'autre, ne le trompe plus ; une pesée
    /// aberrante est laissée de côté. Rend `nil` tant qu'il n'y a pas 10 jours notés et 4 pesées sur deux semaines.
    func correctionDuFiltre(_ lundi: String) -> Ajustement? {
        typealias F = Regles.Filtre
        let premier = jours.first { d in
            guard let j = journees[d], j.estVraiJS else { return false }
            return MathJS.nombre(j["weight"]) > 0 || (j["meals"]?.objet ?? [:]).values.contains { ($0.liste?.count ?? 0) > 0 }
        }
        let courant = Calculs.lundiDe(aujourdHui)
        // La chaîne part du premier jour, deux ans en arrière au plus ; elle va jusqu'à cette semaine (ou au lundi demandé).
        let limite = Jours.decaler(courant, -7 * Calculs.ajustSemainesMax)
        guard var debut = premier else { memoire.ajustements[lundi] = .some(nil); return nil }
        if MathJS.avant(debut, limite) { debut = limite }
        let fin = MathJS.avant(lundi, courant) ? courant : lundi
        guard MathJS.avant(debut, lundi), let n = Jours.ecart(de: debut, a: fin), n > 0 else { memoire.ajustements[lundi] = .some(nil); return nil }

        var poids: Double?, ecart = 0.0
        var pp = 1.0, pe = 0.0, ee = F.depart * F.depart          // les incertitudes : poids, croisée, écart
        var habituel = 0.0, aHabituel = false, oublis = 0, rejets = 0
        var notes = 0, pesees = 0, premierePesee = 0, dernierePesee = 0, formuleConnue: Double?
        var fenetre: [JourDuFiltre] = []
        var prec = 0.0
        for i in 0...n {
            let d = Jours.decaler(debut, i)
            if d == Calculs.lundiDe(d) {
                memoire.ajustements[d] = .some(ajustementDuLundi(d, ecart: ecart, incertitude: ee.squareRoot(), fenetre: fenetre, formuleConnue: formuleConnue,
                                                                 pret: notes >= Calculs.ajustJoursMin && pesees >= Calculs.ajustPeseesMin && Double(dernierePesee - premierePesee) >= Calculs.ajustEtendueMin, prec: &prec))
            }
            if i == n { break }
            let x = infosJour(d)
            var j = JourDuFiltre(pesee: x?.poids)
            if let x, let f = x.formule, f > 0 {
                formuleConnue = f
                if x.kcal >= f * 0.5 { j.kcal = x.kcal; j.formule = f }
            }
            // La pesée du matin.
            if let p = j.pesee {
                if pesees == 0 { premierePesee = i }
                pesees += 1
                dernierePesee = i
                if let attendu = poids {
                    let s = pp + F.pesee, r = p - attendu
                    if abs(r) <= Swift.max(F.ecartMax, 4 * s.squareRoot()) {
                        rejets = 0
                        let kp = pp / s, ke = pe / s
                        poids = attendu + kp * r
                        ecart += ke * r
                        ee -= ke * pe
                        pe *= 1 - kp
                        pp *= 1 - kp
                    } else {
                        rejets += 1
                        // Plusieurs de suite : c'est le poids qui a vraiment changé (ou la balance). On repart de là.
                        if rejets >= F.rejetsMax { poids = p; pp = F.pesee; pe = 0; rejets = 0 }
                    }
                } else { poids = p; pp = F.pesee; pe = 0 }
            }
            // La journée : ce qu'elle ajoute au poids si l'écart est le bon.
            let mange: Double, doute: Double
            if let k = j.kcal, let f = j.formule {
                mange = k - f
                doute = F.note
                habituel = aHabituel ? habituel + 0.1 * (mange - habituel) : mange
                aHabituel = true
                notes += 1
                oublis = 0
            } else {
                mange = habituel
                oublis += 1
                doute = oublis <= 2 ? F.oubli : F.longOubli
            }
            if let p = poids {
                let c = 1 / Calculs.kcalParKg
                poids = p + (mange - ecart) * c
                pp += -2 * c * pe + c * c * ee + (doute * c) * (doute * c) + F.eau * F.eau
                pe -= c * ee
                ee += F.derive * F.derive
            }
            fenetre.append(j)
            if fenetre.count > Calculs.ajustFenetre { fenetre.removeFirst() }
        }
        return memoire.ajustements[lundi] ?? nil
    }

    private func ajustementDuLundi(_ lundi: String, ecart: Double, incertitude: Double, fenetre: [JourDuFiltre], formuleConnue: Double?, pret: Bool, prec: inout Double) -> Ajustement? {
        let notes = fenetre.filter { $0.kcal != nil }
        let formule = notes.isEmpty ? formuleConnue : notes.reduce(0) { $0 + ($1.formule ?? 0) } / Double(notes.count)
        guard pret, let formule, formule > 0 else { return nil }
        let plafond = Calculs.ajustPlafond * formule
        let cible = Swift.max(-plafond, Swift.min(plafond, ecart))
        if abs(cible - prec) >= Regles.Filtre.seuil {
            prec = MathJS.arrondi(Swift.max(prec - Regles.Filtre.pas, Swift.min(prec + Regles.Filtre.pas, cible)) / 10) * 10
        }
        let conso = notes.isEmpty ? nil : notes.reduce(0) { $0 + ($1.kcal ?? 0) } / Double(notes.count)
        return Ajustement(jours: notes.count, pesees: fenetre.filter { $0.pesee != nil }.count, reelle: MathJS.arrondi(formule + ecart), conso: conso.map(MathJS.arrondi), formule: MathJS.arrondi(formule),
                          pente: conso.map { ($0 - formule - ecart) / Calculs.kcalParKg }, confiance: Swift.max(0, 1 - incertitude / Regles.Filtre.depart), gras: false,
                          kcal: prec, lundi: lundi, ref: formule, facteur: (formule + prec) / formule)
    }
}
