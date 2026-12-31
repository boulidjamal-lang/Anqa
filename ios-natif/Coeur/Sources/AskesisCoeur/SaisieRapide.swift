import Foundation

/// La saisie rapide d'un nombre (`SAISIES_RAPIDES`) : la pesée, les pas, une quantité d'eau, le poids visé. « − » et
/// « + » règlent la valeur d'un pas à la fois, le clavier fait le reste ; elle part de la dernière valeur connue.
public struct SaisieRapide: Equatable, Sendable, Identifiable {
    public enum Mode: String, Sendable, CaseIterable {
        case poids, pas, eau, poidsVise
    }

    /// Ce qui cloche dans la valeur : un refus (elle n'est pas possible), ou une question (on la garde, ou on corrige).
    public struct Alerte: Equatable, Sendable {
        public let texte: String
        public let refus: Bool
    }

    public let mode: Mode
    public var id: String { mode.rawValue }
    /// Ce qui est tapé : « 74,3 ».
    public var champ: String
    /// Le jour d'une pesée ; `nil` : aujourd'hui.
    public var jour: String?

    public var titre: String {
        switch mode {
        case .poids: return "Pesée du jour"
        case .pas: return "Pas du jour"
        case .eau: return "Eau bue"
        case .poidsVise: return "Poids visé"
        }
    }

    public var unite: String {
        switch mode {
        case .poids, .poidsVise: return "kg"
        case .pas: return "pas"
        case .eau: return "ml"
        }
    }

    public var note: String {
        switch mode {
        case .poids: return "Idéalement le matin, à jeun."
        case .pas: return "Le nombre affiché par ton téléphone ou ta montre."
        case .eau: return "Ajouté à ce que tu as déjà bu aujourd’hui."
        case .poidsVise: return "Le poids que tu veux atteindre : Progrès te dira quand, à ton rythme. 0 pour l’effacer."
        }
    }

    /// De combien « − » et « + » font bouger la valeur.
    var reglage: Double {
        switch mode {
        case .poids: return 0.1
        case .pas: return 500
        case .eau: return 50
        case .poidsVise: return 0.5
        }
    }

    init(mode: Mode, depart: Double) {
        self.mode = mode
        champ = SaisieRapide.texte(MathJS.arrondi(depart * 10) / 10)
    }

    /// Un nombre comme on le tape en France : la virgule.
    static func texte(_ x: Double) -> String {
        JSONValeur.chaineJS(x).replacingOccurrences(of: ".", with: ",")
    }

    /// La valeur tapée (`Number(champ.value)`, la virgule acceptée) : rien de tapé vaut 0, un texte qui n'est pas un
    /// nombre ne vaut rien (NaN).
    public var valeur: Double {
        JSONValeur.nombreDepuisTexte(champ.replacingOccurrences(of: ",", with: "."))
    }

    /// Une valeur qu'on peut enregistrer : un nombre, positif ou nul.
    public var valide: Bool { valeur >= 0 }

    public mutating func plus() { regler(reglage) }
    public mutating func moins() { regler(-reglage) }

    private mutating func regler(_ d: Double) {
        let v = valeur
        champ = SaisieRapide.texte(MathJS.max(0, MathJS.arrondi(((v.isNaN ? 0 : v) + d) * 10) / 10))
    }
}

extension Repas {
    /// Ce qui est dit quand la journée passe les 6 litres d'eau (`ajouterEau`).
    public static let messageSixLitres = "Plus de 6 L d'eau aujourd'hui. Au-delà, boire trop peut devenir dangereux (le sel du sang se dilue) : bois selon ta soif."

    /// Des millilitres écrits en litres (`texteLitres`) : « 1,25 ».
    public static func texteLitres(_ ml: Double) -> String {
        JSONValeur.nombreFr(MathJS.arrondi(ml / 10) / 100, decimales: 2)
    }
}

extension Repas {
    /// La jauge des pas du jour (`renderJaugePas`) : où on en est face aux repères (5 000, 7 500 — le repère santé —
    /// et 10 000 pas), en une phrase, et le nom de la zone (rien tant qu'aucun pas n'est noté).
    public static func jaugePas(_ valeur: Double) -> (phrase: String, zone: String) {
        let pas = MathJS.max(0, MathJS.arrondi(valeur.isNaN ? 0 : valeur))
        if pas == 0 { return ("Indique tes pas du jour pour voir où tu en es.", "") }
        let zone = pas >= 10_000 ? "Très actif" : pas >= 7500 ? "Actif" : pas >= 5000 ? "Peu actif" : "Sédentaire"
        if pas < 7500 { return ("Encore " + JSONValeur.nombreFr(7500 - pas, decimales: 0) + " pas pour 7\u{a0}500, le repère santé.", zone) }
        return (pas < 10_000 ? "Repère santé atteint." : "Très belle journée de marche.", zone)
    }
}

extension Depot {
    /// Ajoute de l'eau bue à une journée (`ajouterEau`). Rend ce qu'il faut dire quand la journée passe les 6 litres
    /// (sauf si la quantité vient d'être confirmée).
    @discardableResult
    public func ajouterEau(_ ml: Double, jour: String, verifie: Bool = false) -> String? {
        var message: String?
        modifierJournee(jour) { j in
            let avant = MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0)), apres = MathJS.max(0, avant + ml)
            j["eauMl"] = .nombre(apres)
            if !verifie && avant <= 6000 && apres > 6000 { message = Repas.messageSixLitres }
        }
        return message
    }

    /// Ajoute (ou retire) des pas à une journée : les boutons + et − de la carte des pas, le total rendu en une fois au lâcher.
    /// Jamais sous zéro, ni au-delà de 100 000 pas (la saisie n'en accepte pas plus).
    public func ajouterPas(_ n: Double, jour: String) {
        modifierJournee(jour) { j in
            let avant = MathJS.max(0, MathJS.nombre(j["steps"], ou: 0))
            j["steps"] = .nombre(MathJS.min(100_000, MathJS.max(0, MathJS.arrondi(avant + n))))
        }
    }

    /// Retire 250 ml d'eau (`retirerEau`) : de quoi corriger un toucher de trop.
    public func retirerEau(jour: String) {
        modifierJournee(jour) { j in
            j["eauMl"] = .nombre(MathJS.max(0, MathJS.nombre(j["eauMl"], ou: 0) - 250))
        }
    }

    /// La saisie rapide prête à s'ouvrir (`ouvrirSaisieRapide`). La pesée est toujours celle d'aujourd'hui (elle part
    /// du poids déjà noté aujourd'hui, sinon du dernier connu) ; les pas sont ceux du jour affiché ; l'eau part de
    /// 330 ml.
    public func saisieRapide(_ mode: SaisieRapide.Mode, jour: String, aujourdHui: String) -> SaisieRapide {
        switch mode {
        case .poids:
            let note = MathJS.nombre(coffre.journees[aujourdHui]?["weight"], ou: 0)
            let connu = Calculs(coffre: coffre, aujourdHui: aujourdHui).dernierPoidsConnu(aujourdHui)
            return SaisieRapide(mode: mode, depart: note != 0 ? note : (connu.isNaN || connu == 0 ? 70 : connu))
        case .pas:
            return SaisieRapide(mode: mode, depart: MathJS.nombre(coffre.journees[jour]?["steps"], ou: 0))
        case .eau:
            return SaisieRapide(mode: mode, depart: 330)
        case .poidsVise:
            // Le poids déjà visé, sinon le dernier poids connu, arrondi au kilo.
            let vise = MathJS.nombre(coffre.profil["poidsVise"])
            let connu = Calculs(coffre: coffre, aujourdHui: aujourdHui).dernierPoidsConnu(aujourdHui)
            return SaisieRapide(mode: mode, depart: vise > 0 ? vise : MathJS.arrondi(connu.isNaN || connu == 0 ? 70 : connu))
        }
    }

    /// Ce qui cloche dans la valeur tapée (`alerteSaisieRapide`) : un poids impossible, une pesée très loin de la
    /// dernière, trop de pas, trop d'eau d'un coup ou dans la journée.
    public func alerte(_ s: SaisieRapide, jour: String, aujourdHui: String) -> SaisieRapide.Alerte? {
        let v = s.valeur
        func fr(_ x: Double, _ decimales: Int = 1) -> String { JSONValeur.nombreFr(x, decimales: decimales) }
        switch s.mode {
        case .poids:
            guard v > 0 else { return nil }
            if v < 30 || v > 300 { return .init(texte: fr(v) + " kg, ce n'est pas possible : vérifie la saisie (le poids est en kg).", refus: true) }
            let lePesee = s.jour ?? aujourdHui
            guard let prec = Calculs(coffre: coffre, aujourdHui: aujourdHui).dernierePeseeAvant(lePesee), let jours = Jours.ecart(de: prec.jour, a: lePesee) else { return nil }
            let ecart = v - prec.poids
            if jours <= 14 && abs(ecart) > 3 {
                if lePesee != aujourdHui {
                    return .init(texte: fr(v) + " kg, soit " + fr(abs(ecart)) + " kg de " + (ecart > 0 ? "plus" : "moins") + " que ta pesée du " + DatesFr.jourCourt(prec.jour) + " (" + fr(prec.poids) + " kg). Tu la gardes ?", refus: false)
                }
                return .init(texte: fr(v) + " kg, soit " + fr(abs(ecart)) + " kg de " + (ecart > 0 ? "plus" : "moins") + " que ta dernière pesée (" + fr(prec.poids) + " kg, "
                    + (jours == 1 ? "hier" : "il y a " + String(jours) + " jours") + "). Tu la gardes ?", refus: false)
            }
        case .pas:
            if v > 100_000 { return .init(texte: fr(v, 0) + " pas en une journée, ce n'est pas possible : vérifie la saisie.", refus: true) }
            if v > 60_000 { return .init(texte: fr(v, 0) + " pas, soit environ " + fr(v * 0.75 / 1000, 0) + " km à pied dans la journée. Tu confirmes ?", refus: false) }
        case .eau:
            guard v > 0 else { return nil }
            let total = MathJS.max(0, MathJS.nombre(coffre.journees[jour]?["eauMl"], ou: 0)) + v
            if v > 2000 { return .init(texte: fr(v, 0) + " ml d'un coup, c'est beaucoup. Faute de frappe ?", refus: false) }
            if total > 6000 { return .init(texte: "Cela ferait " + fr(total / 1000) + " L aujourd'hui. Au-delà de 6 L, boire trop peut devenir dangereux. Tu confirmes ?", refus: false) }
        case .poidsVise:
            guard v > 0 else { return nil }
            if v < 30 || v > 300 { return .init(texte: fr(v) + " kg, ce n'est pas possible : vérifie la saisie (le poids est en kg).", refus: true) }
            // Un poids visé qui donnerait un IMC de maigreur : la question est posée.
            let t = MathJS.nombre(coffre.profil["height"]) / 100
            let imc = t > 1 ? v / (t * t) : 0
            if imc != 0 && imc < 18.5 {
                return .init(texte: "Avec " + fr(t, 2) + " m, " + fr(v) + " kg donnerait un IMC de " + fr(imc) + " : en dessous de 18,5, c'est de la maigreur, déconseillé pour la santé. Tu gardes cet objectif ?", refus: false)
            }
        }
        return nil
    }

    /// Ce que devient une saisie rapide qu'on enregistre.
    public enum SuiteSaisie: Equatable, Sendable {
        /// C'est noté (ou il n'y avait rien à noter) : la feuille se ferme.
        case faite
        /// Ce qui est tapé n'est pas un nombre positif ou nul : rien ne se passe.
        case invalide
        /// La valeur n'est pas possible : on le dit, la feuille reste ouverte.
        case refus(String)
        /// La valeur étonne : « Garder » l'enregistre, « Corriger » rend la main.
        case question(String)
    }

    /// Enregistre la valeur tapée (`validerSaisieRapide`) — sauf si elle n'est pas possible ou si elle étonne (à moins
    /// qu'elle vienne d'être confirmée : `verifie`). La pesée va à aujourd'hui (la journée et les mesures du profil) ;
    /// les pas et l'eau, au jour affiché ; le poids visé, au profil. Une pesée ou une quantité d'eau à zéro ne note rien.
    @discardableResult
    public func valider(_ s: SaisieRapide, jour: String, aujourdHui: String, verifie: Bool = false) -> SuiteSaisie {
        let v = s.valeur
        guard v >= 0 else { return .invalide }
        if !verifie, let alerte = alerte(s, jour: jour, aujourdHui: aujourdHui) {
            return alerte.refus ? .refus(alerte.texte) : .question(alerte.texte)
        }
        switch s.mode {
        case .poids:
            guard v > 0 else { return .faite }
            noterPesee(v, jour: s.jour ?? aujourdHui)
        case .pas:
            modifierJournee(jour) { j in j["steps"] = .nombre(MathJS.arrondi(v)) }
        case .eau:
            guard v > 0 else { return .faite }
            ajouterEau(MathJS.arrondi(v), jour: jour, verifie: true)
        case .poidsVise:
            // 0 l'efface.
            modifierProfil { p in p["poidsVise"] = v > 0 ? .nombre(MathJS.arrondi(v * 10) / 10) : .nul }
        }
        return .faite
    }
}
