import Foundation

/// Une astuce (`ASTUCES`) : la première fois qu'on ouvre un écran, une petite carte apparaît juste au-dessus de l'élément
/// qu'elle explique. Rien ne s'assombrit, rien ne s'ouvre : on continue d'utiliser l'écran. « Compris » passe à l'astuce
/// suivante de l'écran ; la croix les masque toutes pour cet écran.
///
/// Celles déjà vues sont gardées dans le profil (`astucesVues`, synchronisé), donc jamais remontrées, sur aucun appareil :
/// les identifiants sont ceux du site. Les textes, eux, décrivent les écrans de l'app (pas d'engrenage dans Profil, un + par
/// repas, un menu « … » par exercice).
public struct Astuce: Equatable, Sendable, Identifiable {
    public let id: String
    /// L'écran, sous le nom du site : `repas`, `seance`, `stats` (Progrès), `reglages` (Profil).
    public let ecran: String
    /// Sur un même écran, des astuces qui ne se voient pas ensemble (Séance, puis la séance en cours : `session`) : leur
    /// compte « Astuce 1 sur 3 » et leur croix restent à part.
    public let partie: String
    /// `muscu` : celles que relance « Astuces de la musculation ».
    public let groupe: String?
    /// Ne se montre que si l'IA est prête.
    public let ia: Bool
    public let titre: String
    public let texte: String
}

/// L'astuce à montrer, et sa place parmi celles de sa partie d'écran.
public struct AstuceAffichee: Equatable, Sendable {
    public let astuce: Astuce
    public let rang: Int
    public let total: Int
    /// « Astuce 2 sur 4 », ou « Astuce » quand elle est seule.
    public var pied: String { total > 1 ? "Astuce \(rang) sur \(total)" : "Astuce" }
}

public enum Astuces {
    /// Toutes les astuces, dans l'ordre où elles se montrent sur chaque écran.
    public static func toutes(ia: Bool) -> [Astuce] {
        func a(_ id: String, _ ecran: String, partie: String = "", groupe: String? = nil, ia: Bool = false, _ titre: String, _ texte: String) -> Astuce {
            Astuce(id: id, ecran: ecran, partie: partie, groupe: groupe, ia: ia, titre: titre, texte: texte)
        }
        return [
            // Repas
            a("repas-semaine", "repas", "Ta semaine", "Un anneau par jour, rempli par tes calories. Fais défiler les jours pour en revoir un."),
            a("repas-bilan", "repas", "Bilan de la journée",
              "Tes calories et tes macros face à ton objectif. Touche-le pour ta dépense du jour" + (ia ? " et une analyse de ta journée par l'IA." : ".")),
            a("repas-stats", "repas", "Pas et eau", "+ et − ajoutent 500 pas ou 250 ml ; garde le doigt appuyé pour aller plus vite. Touche la chaussure ou la gourde pour une valeur exacte."),
            a("repas-plus", "repas", "Tes repas",
              "Touche un repas noté : ses aliments s'ouvrent dessous. Un repas vide s'ajoute d'un toucher : " + (ia ? "une recette, un aliment, une photo ou un code-barres." : "une recette, un aliment ou un code-barres.")),
            // Séance
            a("seance-mode", "seance", groupe: "muscu", "Musculation ou cardio", "Juste au-dessus, passe à ton cardio : course, vélo, natation, HIIT…"),
            a("seance-corps", "seance", groupe: "muscu", "Ta semaine de muscu", "Ton corps se colore selon tes séries des 7 derniers jours : vert en zone idéale. Autour, tes muscles les plus travaillés. Touche-le pour le détail."),
            a("seance-programmes", "seance", groupe: "muscu", "Tes programmes",
              "Touche un programme pour le voir et lancer la séance. Pour en créer un ou parcourir les exercices, c'est juste en dessous."),
            a("seance-ia", "seance", groupe: "muscu", ia: true, "Programme par l'IA",
              "Ton objectif, tes jours et ton matériel : l'IA te propose un programme complet, à modifier ensuite."),
            // La séance en cours
            a("session-series", "seance", partie: "session", groupe: "muscu", "Un exercice à la fois",
              "Règle la charge et les répétitions, puis valide : le repos démarre. Touche le nom de la série pour la marquer (échauffement, dégressif…), et une série déjà faite pour la corriger. Glisse de côté pour changer d'exercice."),
            a("session-glisser", "seance", partie: "session", groupe: "muscu", "Toute ta séance",
              "Touche un exercice pour y aller, garde le doigt dessus pour le déplacer. Son « … » le retire ou le remplace. Ton programme, lui, ne change pas."),
            a("session-volume", "seance", partie: "session", groupe: "muscu", "Le volume de ta semaine",
              "Les muscles de ta séance autour du corps : leurs séries sur 7 jours, et combien il en faut pour la zone idéale. La coche : tu y es. Touche un muscle pour le détail."),
            a("session-terminer", "seance", partie: "session", groupe: "muscu", "Terminer la séance",
              "Ta séance rejoint ton historique, avec tes records : 1RM, charge, volume."),
            // Progrès
            a("stats-onglets", "stats", "Tes progrès",
              "Une phrase par sujet : le rond, c'est toi, la bande verte, l'idéal. Touche une ligne pour voir pourquoi, jour après jour."),
            // Profil : l'objectif vient avant les réglages dans l'app.
            a("profil-objectif", "reglages", "Ton objectif", "Sèche, maintien, prise de masse ou recomposition : il règle tes calories et tes macros."),
            a("profil-reglages", "reglages", "Tes réglages", "Ici et plus bas : ton compte, Apple Santé, ta balance Withings, l'IA et ces astuces."),
        ]
    }

    /// Celles qui peuvent se montrer (`astucesApplicables`) : sans IA, pas d'astuce sur l'IA.
    public static func applicables(ia: Bool) -> [Astuce] { toutes(ia: ia).filter { !$0.ia || ia } }

    /// Les astuces déjà vues (`astucesVues`).
    public static func vues(_ profil: [String: JSONValeur]) -> Set<String> {
        Set((profil["astucesVues"]?.liste ?? []).compactMap(\.texte))
    }

    /// Les astuces sont à montrer (`astucesActives`) : à la fin du choix des centres d'intérêt d'un nouveau compte, ou relancées.
    public static func actives(_ profil: [String: JSONValeur]) -> Bool { MathJS.vrai(profil["astucesActives"]) }

    /// La prochaine astuce non vue d'un écran (`afficherAstuce`), parmi celles dont l'élément est affiché (`presentes`).
    public static func suivante(ecran: String, partie: String = "", presentes: Set<String>, profil: [String: JSONValeur], ia: Bool) -> AstuceAffichee? {
        guard actives(profil) else { return nil }
        let vues = vues(profil)
        let liste = applicables(ia: ia).filter { $0.ecran == ecran && $0.partie == partie }
        guard let a = liste.first(where: { !vues.contains($0.id) && presentes.contains($0.id) }), let k = liste.firstIndex(of: a) else { return nil }
        return AstuceAffichee(astuce: a, rang: k + 1, total: liste.count)
    }

    /// Les astuces de la même partie d'écran (la croix les masque toutes).
    public static func partie(de a: Astuce, ia: Bool) -> [String] {
        applicables(ia: ia).filter { $0.ecran == a.ecran && $0.partie == a.partie }.map(\.id)
    }

    /// Retient des astuces vues (`noterAstuces`). Toutes vues : les astuces se coupent (Profil › Aide les relance).
    public static func noter(_ ids: [String], profil: inout [String: JSONValeur], ia: Bool) {
        var liste: [JSONValeur] = []
        var deja = Set<String>()
        for v in profil["astucesVues"]?.liste ?? [] {
            if let t = v.texte { if deja.insert(t).inserted { liste.append(v) } } else { liste.append(v) }
        }
        for id in ids where deja.insert(id).inserted { liste.append(.texte(id)) }
        profil["astucesVues"] = .liste(liste)
        if applicables(ia: ia).allSatisfy({ deja.contains($0.id) }) {
            profil["astucesActives"] = .bool(false)
            profil["tutorielVu"] = .bool(true)
        }
    }

    /// « Revoir les astuces » (toutes) ou « Astuces de la musculation » (`relancerAstuces`) : elles redeviennent à voir.
    public static func relancer(groupe: String?, profil: inout [String: JSONValeur]) {
        let ids = Set(toutes(ia: true).filter { groupe == nil || $0.groupe == groupe }.map(\.id))
        profil["astucesVues"] = .liste((profil["astucesVues"]?.liste ?? []).filter { v in !(v.texte.map(ids.contains) ?? false) })
        profil["astucesActives"] = .bool(true)
    }

    /// Un nouveau compte (aucune astuce encore notée) : elles s'afficheront au fil des écrans (`validerInterets`).
    public static func activerSiNouveau(profil: inout [String: JSONValeur]) {
        guard profil["astucesVues"]?.liste == nil else { return }
        profil["astucesVues"] = .liste([])
        profil["astucesActives"] = .bool(true)
    }
}

extension Application {
    /// L'astuce à montrer sur un écran, ou `nil` (aucune, déjà vues, ou leur élément n'est pas affiché).
    public func astuce(ecran: String, partie: String = "", presentes: Set<String>) -> AstuceAffichee? {
        _ = version
        guard let profil = depot?.coffre.profil else { return nil }
        return Astuces.suivante(ecran: ecran, partie: partie, presentes: presentes, profil: profil, ia: iaPrete)
    }

    /// « Compris » : l'astuce est vue, la suivante de l'écran prend sa place.
    public func noterAstuce(_ a: Astuce) { noterAstuces([a.id]) }

    /// La croix : toutes les astuces de cette partie d'écran sont vues.
    public func masquerAstuces(comme a: Astuce) { noterAstuces(Astuces.partie(de: a, ia: iaPrete)) }

    func noterAstuces(_ ids: [String]) {
        guard let depot else { return }
        let ia = iaPrete
        depot.modifierProfil { Astuces.noter(ids, profil: &$0, ia: ia) }
        version += 1
    }

    /// Relance les astuces (Profil › Aide, carte « Premiers pas ») et ouvre l'écran où elles commencent : Repas, ou Séance
    /// en musculation pour celles de la musculation (`ouvrir` : non pour les captures d'un autre écran).
    public func relancerAstuces(groupe: String? = nil, ouvrir: Bool = true) {
        guard let depot else { return }
        depot.modifierProfil { Astuces.relancer(groupe: groupe, profil: &$0) }
        version += 1
        astucesRelancees += 1
        guard ouvrir else { return }
        if groupe == "muscu" { seanceDemandee = "muscu" } else { rappelTouche = "repas" }
    }
}
