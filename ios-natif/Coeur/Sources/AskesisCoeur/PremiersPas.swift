import Foundation

/// La carte « Premiers pas » du haut de l'écran Repas : quelques étapes qui se cochent toutes seules dès que la chose est
/// faite (`etapesPremiersPas`, `renderPremiersPas`). L'état vit dans le profil : `premiersPas` = `{ interets, masque }` ;
/// sans lui (comptes d'avant la carte), rien ne s'affiche tant qu'on ne la rouvre pas.
public struct PremiersPas: Equatable, Sendable {
    public struct Etape: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        /// `profil`, `repas`, `pas` (l'app : `sante`), `muscu`, `cardio`.
        public let cle: String
        public let titre: String
        public let sous: String
        public let fait: Bool
    }

    public static let interets = ["nutrition", "muscu", "cardio"]

    public let etapes: [Etape]

    public var faites: Int { etapes.filter(\.fait).count }
    public var reste: Int { etapes.count - faites }
    public var titre: String { reste > 0 ? "Premiers pas" : "Bravo, c'est parti !" }
    public var sousTitre: String { reste > 0 ? "Encore \(reste) étape\(reste > 1 ? "s" : "") pour bien démarrer" : "Tu connais l'essentiel de l'appli." }
    public var boutonMasquer: String { reste > 0 ? "Masquer" : "Fermer" }

    /// La première journée, guidée : la prochaine chose à faire, une seule, et à quoi elle sert.
    public struct Prochaine: Equatable, Sendable {
        public let cle: String
        public let rang: Int
        public let total: Int
        public let titre: String
        public let pourquoi: String
        public let bouton: String
    }

    /// `nil` : tout est fait. Le profil, rempli juste avant, n'est pas compté.
    public func prochaine(heure: Int) -> Prochaine? {
        let liste = etapes.filter { $0.cle != "profil" }
        guard let k = liste.firstIndex(where: { !$0.fait }) else { return nil }
        let textes: (String, String, String)
        switch liste[k].cle {
        case "repas":
            let noms = ["breakfast": "ton petit-déjeuner", "lunch": "ton déjeuner", "snack": "ta collation", "dinner": "ton dîner"]
            textes = ("Note " + (noms[Calculs.repasDuMoment(heure: heure)] ?? "ton repas"), "C'est le geste qui compte le plus : sans lui, je ne peux pas te conseiller.", "On y va")
        case "sante": textes = ("Relie Apple Santé", "Tes pas et ton poids arrivent tout seuls, et je règle tes calories dessus.", "Relier")
        case "pas": textes = ("Note tes pas du jour", "Plus tu marches, plus tu peux manger : je règle tes calories dessus.", "Noter mes pas")
        case "muscu": textes = ("Choisis ton programme", "Je te dirai quoi soulever à chaque séance, d'après la précédente.", "Voir les programmes")
        default: textes = ("Note une séance de cardio", "Elle compte dans tes calories du jour.", "Ajouter")
        }
        return Prochaine(cle: liste[k].cle, rang: k + 1, total: liste.count, titre: textes.0, pourquoi: textes.1, bouton: textes.2)
    }

    /// Comme au tout premier jour (les captures : le compte de démonstration a déjà tout fait).
    public var vierge: PremiersPas { PremiersPas(etapes: etapes.map { Etape(cle: $0.cle, titre: $0.titre, sous: $0.sous, fait: $0.cle == "profil") }) }

    /// Sur l'iPhone, Apple Santé donne les pas : l'étape la relie, au lieu de faire recopier un nombre. Faite dès qu'elle est reliée,
    /// ou des pas notés à la main.
    func avecSante(reliee: Bool) -> PremiersPas {
        PremiersPas(etapes: etapes.map { e in
            e.cle != "pas" ? e : Etape(cle: "sante", titre: "Relie Apple Santé", sous: "Tes pas et ton poids arrivent tout seuls", fait: e.fait || reliee)
        })
    }
}

extension Calculs {
    /// Les premiers pas à montrer, ou `nil` : la carte est masquée (sauf `memeMasques`), ou le compte n'a pas encore cet état.
    public func premiersPas(memeMasques: Bool = false) -> PremiersPas? {
        guard let pp = profil["premiersPas"], MathJS.vrai(pp), memeMasques || !MathJS.vrai(pp["masque"]) else { return nil }
        let choisis = (pp["interets"]?.liste ?? []).compactMap(\.texte)
        let interets = choisis.isEmpty ? PremiersPas.interets : choisis
        let aRepas = journees.values.contains { ($0["meals"]?.objet ?? [:]).values.contains { !($0.liste ?? []).isEmpty } }
        let aPas = journees.values.contains { MathJS.nombre($0["steps"], ou: 0) > 0 }
        var etapes = [PremiersPas.Etape(cle: "profil", titre: "Ton profil", sous: "Objectif et calories calculés", fait: MathJS.vrai(profil["onboarding"]))]
        if interets.contains("nutrition") { etapes.append(.init(cle: "repas", titre: "Note ton premier repas", sous: "Ton déjeuner, par exemple", fait: aRepas)) }
        if interets.contains("nutrition") || interets.contains("cardio") {
            etapes.append(.init(cle: "pas", titre: "Indique tes pas du jour", sous: "Le nombre affiché par ton téléphone", fait: aPas))
        }
        if interets.contains("muscu") {
            etapes.append(.init(cle: "muscu", titre: "Crée ton premier programme", sous: "Ou lance une séance vide", fait: !programmes.isEmpty || !seances.isEmpty))
        }
        if interets.contains("cardio") { etapes.append(.init(cle: "cardio", titre: "Ajoute une séance cardio", sous: "Course, vélo, natation…", fait: !seancesCardio().isEmpty)) }
        return PremiersPas(etapes: etapes)
    }

    /// Le repas que propose l'heure (`repasDuMoment`).
    public static func repasDuMoment(heure h: Int) -> String {
        h < 11 ? "breakfast" : h < 15 ? "lunch" : h < 18 ? "snack" : "dinner"
    }
}

extension Depot {
    /// Retient ce qui a été choisi ou masqué (`enregistrerPremiersPas`) : les centres d'intérêt, et si la carte est masquée.
    public func enregistrerPremiersPas(interets: [String]? = nil, masque: Bool? = nil) {
        modifierProfil { p in
            var pp = p["premiersPas"]?.objet ?? [:]
            if let interets { pp["interets"] = .liste(interets.map { .texte($0) }) }
            if let masque { pp["masque"] = .bool(masque) }
            p["premiersPas"] = .objet(pp)
        }
    }
}
