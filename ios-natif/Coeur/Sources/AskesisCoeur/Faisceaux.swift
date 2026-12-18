import Foundation

/// Les faisceaux d'un muscle (haut, milieu et bas des pectoraux, les trois deltoïdes…) et la part que chaque exercice
/// leur donne : le choix fait à la main quand il existe, sinon une estimation d'après le nom du mouvement — les mêmes
/// règles que l'appli web (`FAISCEAUX`, `REGLES_FAISCEAUX`, `repartitionFaisceauxEstimee`).
public enum Faisceaux {
    public struct Faisceau: Equatable, Sendable {
        public let cle: String
        public let nom: String
        public let court: String
    }

    private static func f(_ cle: String, _ nom: String, _ court: String) -> Faisceau { Faisceau(cle: cle, nom: nom, court: court) }

    /// Par groupe musculaire, ses faisceaux dans l'ordre où ils se montrent.
    public static let table: [String: [Faisceau]] = [
        "pectoraux": [f("pec_haut", "Haut (claviculaire)", "Haut"), f("pec_milieu", "Milieu (sternal)", "Milieu"), f("pec_bas", "Bas (abdominal)", "Bas")],
        "epaules": [f("delt_ant", "Deltoïde antérieur", "Antérieur"), f("delt_lat", "Deltoïde latéral", "Latéral"), f("delt_post", "Deltoïde postérieur", "Postérieur")],
        "dos": [f("dos_largeur", "Grand dorsal (largeur)", "Largeur (grand dorsal)"), f("dos_epaisseur", "Milieu du dos (épaisseur)", "Épaisseur (milieu du dos)")],
        "quadriceps": [f("quad_droit", "Droit fémoral (centre)", "Droit fémoral"), f("quad_ext", "Vaste externe", "Vaste externe"), f("quad_int", "Vaste interne", "Vaste interne")],
        "ischios": [f("isch_biceps", "Biceps fémoral (extérieur)", "Biceps fémoral"), f("isch_semi", "Semi-tendineux et semi-membraneux (intérieur)", "Semi-tendineux")],
        "fessiers": [f("fes_grand", "Grand fessier", "Grand fessier"), f("fes_moyen", "Moyen fessier", "Moyen fessier")],
        "mollets": [f("mol_gastro", "Gastrocnémiens (jumeaux)", "Gastrocnémiens"), f("mol_soleaire", "Soléaire", "Soléaire"), f("mol_tibial", "Tibial antérieur", "Tibial antérieur")],
        "biceps": [f("bic_long", "Longue portion (extérieur)", "Longue portion"), f("bic_court", "Courte portion (intérieur)", "Courte portion"), f("bic_brachial", "Brachial et brachio-radial", "Brachial")],
        "triceps": [f("tri_long", "Longue portion", "Longue portion"), f("tri_lat", "Vaste latéral", "Vaste latéral"), f("tri_med", "Vaste médial", "Vaste médial")]
    ]

    /// Le poids d'un niveau choisi à la main : 2 = principal, 1 = un peu.
    private static let poidsNiveau: [Int: Double] = [1: 0.4, 2: 1]

    /// Les groupes de l'exercice qui ont des faisceaux (`groupesAFaisceaux`) : le principal, puis les secondaires.
    public static func groupes(_ exo: Exercice) -> [String] {
        var vus: [String] = []
        for g in [exo.groupe] + exo.secondaires where table[g] != nil && !vus.contains(g) { vus.append(g) }
        return vus
    }

    /// Le choix fait à la main pour un groupe (`niveauxFaisceauxManuels`) : un niveau, 1 ou 2, par faisceau connu.
    public static func manuels(_ exo: Exercice, _ groupe: String) -> [String: Int]? {
        guard let tous = exo.faisceaux, tous.objet != nil, let brut = tous[groupe], brut.objet != nil, let liste = table[groupe] else { return nil }
        var niveaux: [String: Int] = [:]
        for x in liste {
            let v = brut[x.cle]?.nombreJS ?? .nan
            if v == 1 || v == 2 { niveaux[x.cle] = Int(v) }
        }
        return niveaux.isEmpty ? nil : niveaux
    }

    /// La part de chaque faisceau d'après un choix fait à la main (`poidsDepuisNiveaux`).
    static func poids(_ niveaux: [String: Int], _ groupe: String) -> [String: Double] {
        let cles = (table[groupe] ?? []).map(\.cle).filter { niveaux[$0] != nil }
        let total = cles.reduce(0.0) { $0 + (poidsNiveau[niveaux[$1]!] ?? 0) }
        return cles.reduce(into: [:]) { $0[$1] = (poidsNiveau[niveaux[$1]!] ?? 0) / total }
    }

    /// Une estimation dite comme un choix (`niveauxDepuisPoids`) : principal, le faisceau le plus sollicité et tout
    /// faisceau à 40 % ou plus ; le reste, un peu.
    public static func niveaux(_ poids: [String: Double]?) -> [String: Int] {
        let poids = poids ?? [:]
        let max = poids.values.reduce(0.0, MathJS.max)
        var n: [String: Int] = [:]
        for (k, p) in poids {
            if p >= 0.4 || (p > 0 && p >= max - 1e-9) { n[k] = 2 } else if p > 0 { n[k] = 1 }
        }
        return n
    }

    /// La part de chaque faisceau d'un groupe dans cet exercice (`repartitionFaisceaux`).
    public static func repartition(_ exo: Exercice, _ groupe: String) -> [String: Double]? {
        if let m = manuels(exo, groupe) { return poids(m, groupe) }
        return estimee(exo, groupe)
    }

    private static func contient(_ n: String, _ mots: String...) -> Bool { mots.contains { n.contains($0) } }

    private typealias Regle = (String) -> [String: Double]?

    private static let reglePectoraux: Regle = { n in
        if contient(n, " pompe", " push up", " pushup") {
            if contient(n, "declin", "decline", "pieds sureleves", "feet elevated") { return ["pec_haut": 0.6, "pec_milieu": 0.4] }
            if contient(n, "inclin", "incline", "mains sureleves", "au mur", "wall push") { return ["pec_bas": 0.6, "pec_milieu": 0.4] }
        }
        if contient(n, "haut vers le bas", "haute vers", "haute a basse", "haut en bas", "poulie haute", "high to low", "high low", "poitrine basse") { return ["pec_bas": 0.7, "pec_milieu": 0.3] }
        if contient(n, "bas vers le haut", "basse vers", "bas en haut", "poulie basse", "low to high", "low cable") { return ["pec_haut": 0.7, "pec_milieu": 0.3] }
        if contient(n, "declin", "decline", "dips", " dip ") { return ["pec_bas": 0.7, "pec_milieu": 0.3] }
        if contient(n, "inclin", "incline", "landmine", "prise inversee", "reverse grip") { return ["pec_haut": 0.7, "pec_milieu": 0.3] }
        return nil
    }

    private static let regleEpaules: Regle = { n in
        // Rotation interne (coiffe : sous-scapulaire) : en surface, c'est le deltoïde antérieur qui travaille.
        if contient(n, "rotation interne", "internal rotation") { return ["delt_ant": 1] }
        // Rotation cubaine : rowing menton puis rotation externe, bras levé — l'arrière et le côté de l'épaule.
        if contient(n, "rotation cubaine", "cuban rotation") { return ["delt_post": 0.5, "delt_lat": 0.5] }
        if contient(n, "oiseau", "arriere", "posterieur", "face pull", "tirage visage", "tirage facial", "reverse fly", "rear delt", "delt fly", "butterfly inverse", "ecarte inverse", "ecartes inverses", "powell",
                    "rotation externe", "external rotation")
            || (contient(n, "elevation", "raise") && contient(n, "penche", "bent over"))
            || (contient(n, "tirage", "row") && contient(n, "penche", "bent over"))
            || (contient(n, "elevation") && contient(n, " en t ")) || contient(n, " t raise") { return ["delt_post": 1] }
        if contient(n, " laterale", " lateraux", " lateral ", "menton", "upright") {
            return contient(n, "support", "chest supported") ? ["delt_post": 0.6, "delt_lat": 0.4] : ["delt_lat": 0.8, "delt_ant": 0.1, "delt_post": 0.1]
        }
        if contient(n, "en y ", " y raise", " y fly") { return ["delt_lat": 0.5, "delt_post": 0.5] }
        return nil
    }

    private static let regleEpaulesAvant: Regle = { n in
        if contient(n, "pallof") { return nil }
        if contient(n, "frontale", "front raise") { return ["delt_ant": 1] }
        if contient(n, "arnold") { return ["delt_ant": 0.6, "delt_lat": 0.4] }
        if contient(n, "developpe", "press", "militaire", "pompe", "push up", "handstand", "equilibre sur les mains", "jerk", "jete", "thruster") { return ["delt_ant": 0.75, "delt_lat": 0.25] }
        return nil
    }

    private static let regleDos: Regle = { n in
        if contient(n, "rowing", " row ", "rameur", "rangee", "tirage horizontal", "tirage assis", "tirage bas", "poulie basse", "retraction", "t bar", "australien", "australian", "inverted",
                    "face pull", "tirage visage", "tirage facial", "oiseau", "reverse fly", "rear delt", "delt fly", "laterale arriere", "laterales arriere", "butterfly inverse", "powell", "elevation en t",
                    "support pour la poitrine", "support poitrine", "high row") { return ["dos_epaisseur": 0.7, "dos_largeur": 0.3] }
        if contient(n, " traction", " tractions", "pull up", "pullup", "chin up", "chinup", "tirage vertical", "tirage poitrine", "nuque", "poulie haute", "pulldown", "pull down",
                    "pullover", "pull over", "bras tendus", "straight arm", "muscle up", "lever", "grimper de corde", "rope climb", "suspension", "tirage incline") { return ["dos_largeur": 0.8, "dos_epaisseur": 0.2] }
        return nil
    }

    private static let regleQuadriceps: Regle = { n in
        if contient(n, "leg extension", "extension des jambes", "extension de jambe", "extension de la jambe", "extension du genou", "extension terminale du genou", "sissy", "knee extension") {
            return ["quad_droit": 0.5, "quad_ext": 0.25, "quad_int": 0.25]
        }
        if contient(n, "flechisseur", "hip flexor", "releve de jambe", "releve des jambes", "releves de jambes", "releve de genou", "leg raise", "knee raise", "montee de genou") { return ["quad_droit": 1] }
        if contient(n, "squat", "presse", "press", "fente", "lunge", "hack", "step up", "montee sur", "pistol", "chaise", "wall sit", "saut", "jump", "bulgare", "split") {
            return ["quad_ext": 0.45, "quad_int": 0.4, "quad_droit": 0.15]
        }
        return nil
    }

    private static let regleIschios: Regle = { n in
        if contient(n, "leg curl", "curl des ischio", "curl ischio", "curl des jambes", "flexion des jambes", "flexion de jambe", "flexion du genou", "flexion des genoux", "nordic", "nordique", "glute ham",
                    "ischio jambiers glutea", "hamstring curl", "lying curl", "seated curl") { return ["isch_semi": 0.65, "isch_biceps": 0.35] }
        if contient(n, "souleve de terre", "deadlift", "roumain", "romanian", "jambes tendues", "stiff leg", "good morning", "hyperextension", "extension lombaire", "extension du dos", "extension de hanche",
                    "extension de la hanche", "hip extension", "back extension", "swing", "balancement", "pull through", "charniere", "hinge") { return ["isch_biceps": 0.65, "isch_semi": 0.35] }
        return nil
    }

    private static let regleFessiers: Regle = { n in
        if contient(n, "abduction", "abducteur", "fire hydrant", "marche laterale", "pas chasse", "monster walk", "marche monstre", "clamshell", "coquille", "elevation laterale de la jambe", "releve lateral",
                    "side lying", "allonge sur le cote", "side leg", "lateral walk", "crab walk", "marche du crabe") { return ["fes_moyen": 0.8, "fes_grand": 0.2] }
        if contient(n, "fente", "lunge", "bulgare", "split squat", "step up", "montee sur", "pistol", "unilateral", "une jambe", "single leg", "one leg", "curtsy", "reverence") { return ["fes_grand": 0.65, "fes_moyen": 0.35] }
        if contient(n, "hip thrust", "pont", "bridge", "squat", "souleve", "deadlift", "kickback", "coup de pied", "extension de hanche", "extension de la hanche", "hip extension", "presse", "good morning", "swing",
                    "balancement") { return ["fes_grand": 0.85, "fes_moyen": 0.15] }
        return nil
    }

    private static let regleMollets: Regle = { n in
        if contient(n, "tibial", "tibia", "releve des orteils", "releve de pointe", "dorsiflexion", "toe raise") { return ["mol_tibial": 1] }
        if contient(n, "assis", "seated") { return ["mol_soleaire": 0.75, "mol_gastro": 0.25] }
        if contient(n, "mollet", "calf", "calves", "pointe des pieds", "pointes de pieds", "donkey", "flexion plantaire") { return ["mol_gastro": 0.75, "mol_soleaire": 0.25] }
        return nil
    }

    // « Inversé » n'a pas le même sens partout : un curl inversé est en pronation (brachial), une traction ou un rowing
    // en prise inversée est en supination. Voir `estimee`.
    private static let regleBiceps: Regle = { n in
        if contient(n, "marteau", "hammer", "prise neutre", "neutral grip", "zottman", "brachial", "cross body", "en travers du corps") { return ["bic_brachial": 0.6, "bic_long": 0.25, "bic_court": 0.15] }
        if contient(n, "incline", "bayesian", "drag", "derriere le corps", "behind") { return ["bic_long": 0.6, "bic_court": 0.25, "bic_brachial": 0.15] }
        if contient(n, "pupitre", "scott", "preacher", "concentration", "concentre", "spider", "araignee") { return ["bic_court": 0.6, "bic_long": 0.25, "bic_brachial": 0.15] }
        if contient(n, "prise large", "wide grip", "mains ecartees") { return ["bic_court": 0.5, "bic_long": 0.3, "bic_brachial": 0.2] }
        if contient(n, "prise serree", "close grip", "narrow") { return ["bic_long": 0.5, "bic_court": 0.3, "bic_brachial": 0.2] }
        return nil
    }

    private static let regleTriceps: Regle = { n in
        let ext = contient(n, "extension")
        // Extension assis ou debout avec haltère ou barre : bras au-dessus de la tête.
        if contient(n, "au dessus de la tete", "overhead", "nuque", "derriere la tete", "pullover", "pull over")
            || (ext && contient(n, "assis", "debout", "seated", "standing") && !contient(n, "poulie", "cable", "machine")) { return ["tri_long": 0.6, "tri_lat": 0.2, "tri_med": 0.2] }
        if contient(n, "barre au front", "skull", "jm press", "tate", "french press")
            || (ext && contient(n, "couche", "allonge", "lying", "banc incline", "incline bench")) { return ["tri_long": 0.45, "tri_lat": 0.3, "tri_med": 0.25] }
        if contient(n, "prise inversee", "reverse grip", "supination", "supine", "sous main") { return ["tri_med": 0.45, "tri_lat": 0.3, "tri_long": 0.25] }
        if contient(n, "pushdown", "push down", "poulie haute", "kickback", "dips", "prise serree", "close grip", "diamant", "diamond", "pompe", "push up", "developpe", "press", "extension a la poulie",
                    "extension des triceps a la poulie", "corde") { return ["tri_lat": 0.45, "tri_med": 0.3, "tri_long": 0.25] }
        return nil
    }

    /// Quand rien n'est reconnu (jambes) : mouvement polyarticulaire ou exercice non classé, à parts à peu près égales.
    private static let parDefaut: [String: [String: Double]] = [
        "quadriceps": ["quad_droit": 1.0 / 3, "quad_ext": 1.0 / 3, "quad_int": 1.0 / 3],
        "ischios": ["isch_biceps": 0.5, "isch_semi": 0.5],
        "fessiers": ["fes_grand": 0.75, "fes_moyen": 0.25],
        "mollets": ["mol_gastro": 0.5, "mol_soleaire": 0.5]
    ]
    private static let reglesParDefaut: [String: Regle] = ["quadriceps": regleQuadriceps, "ischios": regleIschios, "fessiers": regleFessiers, "mollets": regleMollets]

    /// La part de chaque faisceau, estimée d'après le nom du mouvement (`repartitionFaisceauxEstimee`).
    public static func estimee(_ exo: Exercice, _ groupe: String) -> [String: Double]? {
        let noms = [" " + exo.cle + " ", " " + exo.cleEn + " "]
        func parNom(_ regle: Regle) -> [String: Double]? {
            for n in noms { if let r = regle(n) { return r } }
            return nil
        }
        switch groupe {
        case "pectoraux":
            return parNom(reglePectoraux) ?? (exo.groupe == "epaules" ? ["pec_haut": 1] : ["pec_milieu": 0.6, "pec_haut": 0.2, "pec_bas": 0.2])
        case "epaules":
            if let r = parNom(regleEpaules) { return r }
            if exo.groupe == "pectoraux" || exo.groupe == "triceps" { return ["delt_ant": 1] }
            if exo.groupe == "dos" || exo.groupe == "trapezes" { return ["delt_post": 1] }
            return parNom(regleEpaulesAvant) ?? ["delt_ant": 1.0 / 3, "delt_lat": 1.0 / 3, "delt_post": 1.0 / 3]
        case "dos":
            return parNom(regleDos) ?? ["dos_largeur": 0.5, "dos_epaisseur": 0.5]
        case "mollets" where exo.groupe != "mollets":
            // Mollets en muscle secondaire (leg curl, squats, sauts) : ce sont surtout les gastrocnémiens, qui croisent aussi le genou.
            return parNom(regleMollets) ?? ["mol_gastro": 0.7, "mol_soleaire": 0.3]
        case "biceps":
            let curl = exo.groupe == "biceps" || exo.groupe == "avant_bras"
            if curl && noms.contains(where: { contient($0, "inverse", "reverse", "pronation") }) { return ["bic_brachial": 0.6, "bic_long": 0.2, "bic_court": 0.2] }
            // Tirages et rowings : le biceps aide, le brachial aussi (prise neutre ou pronation) — sauf en prise marteau
            // ou serrée, reconnue par le nom.
            return parNom(regleBiceps) ?? (curl ? ["bic_long": 0.4, "bic_court": 0.4, "bic_brachial": 0.2] : ["bic_long": 0.35, "bic_court": 0.35, "bic_brachial": 0.3])
        case "triceps":
            return parNom(regleTriceps) ?? ["tri_long": 1.0 / 3, "tri_lat": 1.0 / 3, "tri_med": 1.0 / 3]
        default:
            guard let defaut = parDefaut[groupe], let regle = reglesParDefaut[groupe] else { return nil }
            return parNom(regle) ?? defaut
        }
    }

    /// Une ligne de la fiche : un groupe, et ses faisceaux sollicités (le principal ressort).
    public struct Ligne: Equatable, Sendable, Identifiable {
        public struct Puce: Equatable, Sendable, Identifiable {
            public var id: String { nom }
            public let nom: String
            public let principal: Bool
        }
        public var id: String { groupe }
        public let groupe: String
        public let puces: [Puce]
    }

    /// Les faisceaux sollicités, groupe par groupe (`faisceauxFicheHTML`), et s'ils sont estimés d'après le mouvement.
    public static func lignes(_ exo: Exercice) -> (lignes: [Ligne], estimes: Bool) {
        let g = groupes(exo)
        var estimes = false
        let lignes: [Ligne] = g.map { groupe in
            let choisis = manuels(exo, groupe)
            if choisis == nil { estimes = true }
            let n = choisis ?? niveaux(estimee(exo, groupe))
            return Ligne(groupe: Bibliotheque.nomGroupe(groupe), puces: (table[groupe] ?? []).filter { n[$0.cle] != nil }.map { Ligne.Puce(nom: $0.court, principal: n[$0.cle] == 2) })
        }
        return (lignes, estimes)
    }
}
