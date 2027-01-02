import Foundation

/// La visite guidée : à la première ouverture de chaque écran, Hector montre ses éléments un par un et les explique.
///
/// Chaque étape porte le nom de l'élément que l'écran met en lumière (`.visite("anneaux")`), et son texte ne parle que de ce qui est
/// affiché à ce moment-là : pas de « Comme hier » s'il n'y en a pas, pas de drapeau sans poids visé.
///
/// Ce qui reste à montrer est dans le profil synchronisé : `visites` = { jour: false, … } (`false` : à faire ; `true` : vue ; absent :
/// le compte d'avant la visite, qui ne la voit que s'il la demande).
public enum Visite {
    public struct Etape: Equatable, Sendable, Identifiable {
        public let id: String
        public let titre: String
        public let texte: String

        init(_ id: String, _ titre: String, _ texte: String?...) {
            self.id = id
            self.titre = titre
            self.texte = texte.compactMap { $0 }.joined(separator: " ")
        }
    }

    public static let ecrans = ["jour", "ajout", "seance", "encours", "rir", "progres"]

    /// Les écrans à montrer d'après ce qu'on veut suivre. Jour et Progrès concernent tout le monde.
    static func aFaire(_ interets: [String]) -> [String] {
        ecrans.filter { e in
            switch e {
            case "ajout": return interets.contains("nutrition")
            case "seance": return interets.contains("muscu") || interets.contains("cardio")
            case "encours", "rir": return interets.contains("muscu")
            default: return true
            }
        }
    }

    // MARK: Les explications, écran par écran

    /// `conseils` : ceux d'Hector à l'écran (`nil` : sa carte n'y est pas) ; `bulle` : on peut lui parler ; `prevu` : ce qui est écrit
    /// sous le prochain repas vide (« ≈ 910 »).
    public static func jour(palier: Bool, conseils: Int?, bulle: Bool, sante: Bool, prevu: String?) -> [Etape] {
        var l: [Etape] = []
        if palier {
            l.append(Etape("palier", "Ton niveau", "Il monte avec tes repas notés, tes séances et tes records. L'anneau autour, c'est le chemin jusqu'au suivant.",
                           "Touche-le : tes trois défis de la semaine en sortent."))
        }
        l.append(Etape("semaine", "Ta semaine", "Un rond par jour, qui se remplit à mesure que tu notes tes repas.",
                       "Tu as oublié quelque chose hier ? Touche le jour, complète-le, puis touche « Aujourd'hui » pour revenir."))
        l.append(Etape("anneaux", "Ce que tu as mangé", "Au centre, tes calories. Le grand anneau les suit ; les trois autres sont tes protéines, tes glucides et tes lipides.",
                       "Touche-les pour voir d'où vient ton objectif : ce que ton corps brûle, tes pas, ta séance."))
        l.append(Etape("reste", "Ce qu'il te reste", "Ton objectif du jour, moins ce que tu as noté. Il augmente quand tu marches ou que tu t'entraînes.",
                       "Si tu ne surveilles qu'une ligne, prends les protéines : elles protègent ton muscle."))
        if let conseils {
            l.append(Etape("hector", "Moi, Hector", "Je regarde ta journée et je te dis ce qui est le plus utile maintenant.",
                           conseils > 1 ? "Touche mon message pour lire mes \(conseils) conseils en entier." : conseils == 1 ? "Touche mon message pour le lire en entier." : nil,
                           bulle ? "La bulle rouge, c'est pour me parler. Par exemple : « Qu'est-ce que je mange ce soir ? »" : nil))
        }
        l.append(Etape("suivi", "Tes pas et ton eau",
                       sante ? "Tes pas arrivent seuls depuis l'app Santé, et tu peux manger un peu plus." : "Relie l'app Santé et tes pas arriveront seuls. En attendant, + les ajoute.",
                       "Pour l'eau, + verse un verre de 25 cl. Garde le doigt appuyé pour aller plus vite ; − corrige une erreur."))
        l.append(Etape("repas", "Tes quatre repas", "Un rond par repas. Vide, il attend que tu le notes : touche-le. Plein, touche-le pour voir ses aliments et les corriger.",
                       prevu.map { "« \($0) », sous un repas vide : ce que je te conseille d'y mettre." }))
        l.append(Etape("plus", "Le bouton rouge", "Il ajoute ce qui va avec l'écran : ici un repas, dans Séance une séance, dans Progrès une pesée ou tes mensurations.",
                       "Garde le doigt dessus pour avoir tous les raccourcis."))
        return l
    }

    public static func ajout(reprise: Bool, tuiles: Bool, photo: Bool) -> [Etape] {
        var l: [Etape] = []
        if reprise {
            l.append(Etape("reprises", "Tout un repas d'un coup", "Tu manges souvent pareil ? + reprend ce repas en entier, avec les mêmes quantités. « Annuler » reste proposé quelques secondes."))
        }
        if tuiles {
            l.append(Etape("tuiles", "Ce que tu manges souvent", "Touche une tuile : l'aliment s'ajoute avec ta quantité habituelle. Tu règles les grammes juste après, en bas ; retouche-la pour l'enlever."))
        }
        l.append(Etape("chercher", "Chercher", "Tape un bout de nom : « poul » suffit. Je cherche dans tes aliments d'abord, puis dans la base.", "Rien ne va ? Tu peux le saisir à la main."))
        l.append(Etape("facons", "Plus rapide encore", "Scanner lit le code-barres d'un paquet.",
                       photo ? "Photo IA reconnaît ton assiette et estime les quantités : vérifie-les, une photo ne voit ni l'huile ni la sauce." : nil,
                       "Recette ajoute une portion de ta cuisine."))
        l.append(Etape("total", "Où tu en es", "Le total de ce repas, et ce qu'il te restera dans la journée. Tout est déjà enregistré : « Terminé » ne fait que fermer."))
        return l
    }

    /// `programmee` : une séance de programme est proposée aujourd'hui (sinon, la carte de la toute première séance).
    /// `muscu` : on est côté musculation (le cardio n'a que le haut de l'écran en commun).
    public static func seance(muscu: Bool = true, programmee: Bool, semaine: Bool, programmes: Bool, ia: Bool) -> [Etape] {
        var l = [
            Etape("mode", "Muscu ou cardio", "Passe de l'un à l'autre ici. Chacun garde ses séances et ses records."),
            Etape("reglages", "Les réglages", "Tes jours de séance, la durée de ton repos, et combien de séries tu veux faire par muscle."),
            Etape("gymbros", "Tes gymbros", "Tes amis, et qui s'entraîne en ce moment. Touche quelqu'un pour suivre sa séance ou le défier sur un exercice."),
            programmee
                ? Etape("dujour", "Ta séance du jour", "Celle de ton programme qui tombe aujourd'hui. Touche la carte pour voir les exercices avant d'y aller.", "« C'est parti ! » lance le chrono et la première série.")
                : Etape("dujour", "Ta première séance", "Pas besoin de programme pour commencer : « C'est parti ! » ouvre une séance vide, et tu ajoutes tes exercices au fur et à mesure.",
                        "À la fin, tu pourras en faire un programme.")
        ]
        guard muscu else { return Array(l.prefix(3)) }
        if semaine {
            l.append(Etape("muscles", "Tes muscles cette semaine", "Deux nombres par muscle : les séries faites sur 7 jours, et celles que je te conseille.",
                           "En vert, il a son compte. Sinon, c'est lui qu'il faut travailler."))
        }
        if programmes { l.append(Etape("programmes", "Tes programmes", "Touche-en un pour voir ses exercices et le lancer. Garde le doigt dessus pour le modifier, le copier ou le supprimer.")) }
        l.append(Etape("creer", "Créer un programme", "Tu choisis tes exercices, dans l'ordre que tu veux, le nombre de séries et tes jours."))
        if ia { l.append(Etape("programme-ia", "Ou le faire faire", "Quelques questions sur ton but, tes jours et ton matériel, et je te propose un programme. Tu peux encore tout y changer.")) }
        return l
    }

    public static func encours(derniere: Bool, voisins: Bool) -> [Etape] {
        [
            Etape("geste", "Le mouvement", "Les muscles qui travaillent sont en couleur. Touche-le pour lire comment te placer et les erreurs à éviter.",
                  voisins ? "Fais glisser de côté pour passer à un autre exercice." : nil),
            Etape("serie", "Règle ta série", "Avec + et −, ou touche un chiffre pour le taper.",
                  derniere ? "« La dernière fois » te rappelle ce que tu as fait : je pars de là." : "La première fois, prends une charge que tu contrôles bien. Ensuite, je la remplis d'après ta dernière séance."),
            Etape("valider", "Valider", "Touche quand la série est finie. Ton repos part tout seul, et je te préviens à la fin, même téléphone verrouillé."),
            Etape("series", "Tes séries", "Une case par série. Touche-en une pour la corriger, + pour en ajouter une. Une coupe apparaît quand tu bats un record."),
            Etape("toute", "Toute la séance", "La liste de tes exercices : change leur ordre, remplace une machine prise, ajoutes-en un. C'est aussi là qu'on termine.")
        ]
    }

    public static let rir = [
        Etape("rir", "Il t'en restait combien ?", "Combien de répétitions tu aurais encore pu faire. 0 : tu étais à fond. 3 : il t'en restait trois.",
              "C'est ce qui m'aide le plus : avec ça, je sais quand te faire monter la charge.")
    ]

    public static func progres(_ r: Reperes, bouton: Bool) -> [Etape] {
        let h = r.haut
        var l = [Etape("chemin", "Ton chemin", h.actuel != nil ? "Mon casque, c'est toi en ce moment." : nil, h.depart != nil ? "En bas à gauche, ton poids de départ." : nil,
                       h.but != nil ? "Le drapeau, c'est ton poids visé." : "Fixe un poids visé, et un drapeau apparaîtra au sommet.",
                       "Pèse-toi le matin, deux ou trois fois par semaine : je pourrai te dire quand tu arrives.")]
        for ligne in r.lignes {
            let comment = ligne.id != r.lignes.first?.id ? nil : ligne.place != nil
                ? "Sur la barre, le rond, c'est toi, et la bande verte, l'idéal. Dedans, continue comme ça. En dehors, touche la ligne : je t'explique quoi changer."
                : "Sur la barre, la bande verte, c'est l'idéal. Un rond montrera où tu en es dès que j'aurai assez de données."
            switch ligne.sujet {
            case .poids: l.append(Etape("ligne-poids", "Ton poids", "Est-ce qu'il va dans le bon sens, et à la bonne vitesse.", comment))
            case .repas: l.append(Etape("ligne-repas", "Tes repas", "Est-ce que tu manges ce qu'il faut pour ton but.", comment, "Touche la ligne pour tes calories, tes protéines et ce que tu manges le plus."))
            case .force: l.append(Etape("ligne-force", "Ta force", "Est-ce que tu soulèves plus qu'avant.", comment, "Touche la ligne pour tes records et ta progression, exercice par exercice."))
            case .cardio: l.append(Etape("ligne-cardio", "Ton cardio", "Tes minutes de sport et tes pas de la semaine, face à ce qui est conseillé pour ton cœur.", comment))
            default: break
            }
        }
        l.append(Etape("conseil", "Un seul conseil", "Celui qui changera le plus de choses en ce moment. Je le mets à jour tous les jours.", bouton ? "Le bouton t'y emmène, ou le fait pour toi." : nil))
        return l
    }
}

extension Application {
    /// L'écran attend encore sa visite. Jamais avant que le questionnaire et le nom soient faits.
    public func visiteAFaire(_ ecran: String) -> Bool {
        _ = version
        return depot?.coffre.profil["visites"]?[ecran] == .bool(false) && !bilanInitialAFaire && !pseudoAChoisir
    }

    /// Montrée jusqu'au bout, ou passée : elle ne revient pas.
    public func finirVisite(_ ecran: String) { noterVisites([ecran], vue: true) }

    /// Mon profil › « Revoir les explications » : tous les écrans, à leur prochaine ouverture.
    public func revoirVisites() { noterVisites(Visite.ecrans, vue: false) }

    func noterVisites(_ ecrans: [String], vue: Bool) {
        depot?.modifierProfil { p in
            var v = p["visites"]?.objet ?? [:]
            for e in ecrans { v[e] = .bool(vue) }
            p["visites"] = .objet(v)
        }
        version += 1
    }
}
