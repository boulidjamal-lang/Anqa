import Foundation
import Observation

/// Olive, la coach qui discute : une conversation au tutoiement, comme avec une amie qui s'y connaît en nutrition et en
/// musculation. Elle sait où en est la journée (calories, protéines, repas, pas, eau, séance, série de jours) et répond par
/// l'IA choisie (Apple Intelligence sur l'iPhone, ou l'IA en ligne).
public enum OliveParle {
    /// Ce qu'Olive sait de la journée, au moment où l'on ouvre la conversation.
    public struct Contexte: Equatable, Sendable {
        public var pseudo: String?
        /// L'heure qu'il est (0 à 23).
        public var heure: Int
        public var kcalMange: Double
        public var kcalCible: Double
        public var proteinesMange: Double
        public var proteinesCible: Double
        /// Les repas déjà notés (« Petit-déjeuner », « Déjeuner »…) et le nombre de repas de la journée.
        public var repasNotes: [String]
        public var repasTotal: Int
        public var pas: Double
        public var eauBue: Double
        public var eauBesoin: Double
        /// « ce soir », « ce matin » : la séance de musculation prévue aujourd'hui, `nil` sans séance.
        public var seancePrevue: String?
        /// Les jours suivis d'affilée.
        public var serie: Int

        public init(pseudo: String?, heure: Int, kcalMange: Double, kcalCible: Double, proteinesMange: Double, proteinesCible: Double,
                    repasNotes: [String], repasTotal: Int, pas: Double, eauBue: Double, eauBesoin: Double, seancePrevue: String?, serie: Int) {
            self.pseudo = pseudo
            self.heure = heure
            self.kcalMange = kcalMange
            self.kcalCible = kcalCible
            self.proteinesMange = proteinesMange
            self.proteinesCible = proteinesCible
            self.repasNotes = repasNotes
            self.repasTotal = repasTotal
            self.pas = pas
            self.eauBue = eauBue
            self.eauBesoin = eauBesoin
            self.seancePrevue = seancePrevue
            self.serie = serie
        }
    }

    /// Le prénom d'Olive pour toi : le nom d'utilisateur jusqu'au premier signe qui n'est pas une lettre (« alex.fit » → « Alex »).
    public static func prenom(_ pseudo: String?) -> String? {
        guard let p = pseudo?.trimmingCharacters(in: .whitespaces), !p.isEmpty else { return nil }
        let lettres = p.prefix { $0.isLetter }
        guard lettres.count >= 2 else { return nil }
        return lettres.prefix(1).uppercased() + lettres.dropFirst().lowercased()
    }

    private static func nombre(_ x: Double) -> String { JSONValeur.nombreFr(MathJS.arrondi(x), decimales: 0) }
    private static func litres(_ ml: Double) -> String { Repas.texteLitres(ml) }

    /// Le premier mot d'Olive quand on ouvre la conversation : un salut selon l'heure et la journée, sans appel à l'IA.
    /// `graine` choisit la tournure (le jour, pour qu'elle ne change pas à chaque ouverture).
    public static func accueil(_ c: Contexte, graine: Int = 0) -> String {
        let nom = prenom(c.pseudo)
        let a = nom.map { " \($0)" } ?? ""
        let reste = c.kcalCible - c.kcalMange
        func choisir(_ phrases: [String]) -> String { phrases[((graine % phrases.count) + phrases.count) % phrases.count] }
        var phrase: String
        switch c.heure {
        case 5..<11:
            phrase = c.repasNotes.isEmpty
                ? choisir(["Coucou\(a) ! Bien dormi ? Raconte-moi ce que tu prends au petit-déj.",
                           "Hello\(a) ! Nouvelle journée, nouvelle énergie. Je t'aide à bien la démarrer ?"])
                : choisir(["Bien joué\(a), le petit-déj est noté ! On prévoit la suite ensemble ?",
                           "Hello\(a) ! Bon début de journée. Une question pour moi ?"])
        case 11..<14:
            phrase = choisir(["Hey\(a) ! C'est bientôt l'heure de manger. Tu veux une idée pour ce midi ?",
                              "Coucou\(a) ! Le ventre gargouille ? Dis-moi ce qu'il y a dans ton frigo."])
        case 14..<18:
            phrase = reste > 150
                ? choisir(["Re\(a) ! Il te reste \(nombre(reste)) kcal aujourd'hui. Je t'aide à bien les placer ?",
                           "Coucou\(a) ! Encore \(nombre(reste)) kcal à manger aujourd'hui, on y va tranquillement ?"])
                : choisir(["Re\(a) ! Ta journée est presque bouclée côté calories. Bravo !",
                           "Hey\(a) ! Belle journée jusqu'ici. Une question pour moi ?"])
        case 18..<22:
            if let s = c.seancePrevue {
                phrase = choisir(["Séance \(s) ! Tu veux que je te dise quoi manger avant ou après ?",
                                  "Hey\(a) ! On s'entraîne \(s), garde de l'énergie. Une question avant d'y aller ?"])
            } else {
                phrase = choisir(["Bonsoir\(a) ! Alors, cette journée ? Raconte-moi tout.",
                                  "Coucou\(a) ! On fait le point sur ta journée ensemble ?"])
            }
        default:
            phrase = choisir(["Il est tard\(a) ! Une petite question avant d'aller dormir ?",
                              "Encore debout\(a) ? Le sommeil aussi, ça fait progresser. Je t'écoute."])
        }
        if c.serie >= 3 { phrase += " Et bravo pour tes \(c.serie) jours d'affilée !" }
        return phrase
    }

    /// Quelques questions toutes prêtes, à toucher plutôt qu'à écrire.
    public static func suggestions(_ c: Contexte) -> [String] {
        var s: [String] = []
        if c.heure >= 16 { s.append("Qu'est-ce que je mange ce soir ?") } else { s.append("Une idée de repas pour ce midi ?") }
        if c.seancePrevue != nil { s.append("Motive-moi pour ma séance") }
        s.append("Comment se passe ma journée ?")
        if c.proteinesCible - c.proteinesMange > 25 { s.append("Comment avoir plus de protéines ?") }
        return s
    }

    /// Ce que l'app sait de la journée, en lignes simples pour l'IA.
    static func journee(_ c: Contexte) -> String {
        let reste = c.kcalCible - c.kcalMange
        let calories = reste >= 0 ? "\(nombre(reste)) kcal restantes" : "dépassement de \(nombre(-reste)) kcal"
        let repas = c.repasNotes.isEmpty ? "aucun pour l'instant" : c.repasNotes.joined(separator: ", ")
        return """
        - Calories : \(nombre(c.kcalMange)) kcal mangées sur un objectif de \(nombre(c.kcalCible)) kcal (\(calories)).
        - Protéines : \(nombre(c.proteinesMange)) g sur \(nombre(c.proteinesCible)) g.
        - Repas notés : \(c.repasNotes.count) sur \(c.repasTotal) (\(repas)).
        - Pas : \(nombre(c.pas)) (repère : 7 500).
        - Eau : \(litres(c.eauBue)) L sur \(litres(c.eauBesoin)) L.
        - Séance de musculation : \(c.seancePrevue.map { "prévue \($0)" } ?? "aucune prévue aujourd'hui").
        - Jours suivis d'affilée : \(c.serie).
        """
    }

    /// La consigne envoyée à l'IA : qui est Olive, comment elle parle, la journée, la conversation, le dernier message.
    public static func consigne(_ c: Contexte, conversation: [ModeleOlive.Message]) -> String {
        let nom = prenom(c.pseudo)
        let qui = nom ?? "la personne"
        // Les derniers échanges seulement : la consigne reste courte (Apple Intelligence a une petite fenêtre).
        let echanges = conversation.suffix(8).map { ($0.deMoi ? (nom ?? "Moi") : "Olive") + " : " + $0.texte }.joined(separator: "\n")
        // Rédigée comme l'analyse de la journée (la tâche « journee » de l'IA en ligne) : le serveur n'accepte que ses tâches
        // et répond « Hors sujet » à une conversation libre. Le format demandé : la voix d'Olive.
        return """
        Tâche : en t'appuyant sur la journée alimentaire et sportive de \(qui) décrite ci-dessous, réponds à sa dernière question par un conseil court et concret.

        Format demandé : tu parles en tant qu'Olive, la mascotte coach de l'app Askēsis, une petite olive verte, drôle et bienveillante, comme une amie proche qui s'y connaît en nutrition, en musculation et en motivation. Tutoiement ; une à quatre phrases courtes, 80 mots au plus ; chaleureuse, encourageante, avec une pointe d'humour ; jamais de jugement ni de culpabilisation ; sans markdown, sans liste, sans emoji. Donne des conseils concrets et chiffrés quand c'est utile, en t'appuyant sur les chiffres de la journée. Pas de diagnostic médical : en cas de douleur, de malaise, de blessure ou de trouble alimentaire, conseille gentiment d'en parler à un professionnel de santé. Si la question s'éloigne de la forme, de la nutrition, du sport ou du moral, ramène-la avec le sourire à la journée.

        La journée de \(qui) (il est \(c.heure) h) :
        \(journee(c))

        Les échanges précédents avec Olive, puis la dernière question :
        \(echanges)

        Réponds à la dernière question de \(qui), sans écrire « Olive : » devant.
        """
    }

    /// La réponse de l'IA, propre à afficher : sans « Olive : » devant, sans gras ni puces de markdown, sans guillemets autour.
    /// Ce que dit Olive quand l'IA en ligne a jugé la question hors de son domaine (elle répond alors « Hors sujet »).
    public static let horsSujet = "Ça, ça sort un peu de mon rayon ! Moi, je suis là pour tes repas, tes séances et ta motivation. Pose-moi une question sur ta journée."

    public static func nettoyer(_ reponse: String) -> String {
        var t = reponse.trimmingCharacters(in: .whitespacesAndNewlines)
        let brut = t.trimmingCharacters(in: CharacterSet(charactersIn: "«»\"'. ").union(.whitespacesAndNewlines)).lowercased()
        if brut == "hors sujet" || brut == "hors-sujet" { return horsSujet }
        for debut in ["Olive :", "Olive:", "**Olive :**", "**Olive:**"] where t.hasPrefix(debut) {
            t = String(t.dropFirst(debut.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
        let lignes = t.split(separator: "\n", omittingEmptySubsequences: false).map { ligne -> String in
            var l = ligne.trimmingCharacters(in: .whitespaces)
            for puce in ["- ", "* ", "• "] where l.hasPrefix(puce) { l = String(l.dropFirst(puce.count)) }
            return l
        }
        t = lignes.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.count >= 2, let p = t.first, let d = t.last, (p == "\"" && d == "\"") || (p == "«" && d == "»") {
            t = String(t.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return t
    }
}

/// La conversation avec Olive.
@MainActor
@Observable
public final class ModeleOlive {
    public struct Message: Identifiable, Equatable, Sendable {
        public let id: Int
        /// Écrit par la personne (sinon, par Olive).
        public let deMoi: Bool
        public let texte: String
        /// Une réponse qui n'a pas pu venir (réseau, IA indisponible) : affichée à part, jamais renvoyée à l'IA.
        public let erreur: Bool

        public init(id: Int, deMoi: Bool, texte: String, erreur: Bool = false) {
            self.id = id
            self.deMoi = deMoi
            self.texte = texte
            self.erreur = erreur
        }
    }

    public private(set) var messages: [Message]
    /// Olive écrit sa réponse.
    public private(set) var reflechit = false
    public private(set) var contexte: OliveParle.Contexte
    /// Les questions toutes prêtes, tant que la conversation n'a pas commencé.
    public var suggestions: [String] { messages.contains { $0.deMoi } ? [] : OliveParle.suggestions(contexte) }

    @ObservationIgnored private let repondre: @MainActor (String) async throws -> String
    @ObservationIgnored private var suivant = 1

    /// `repondre` envoie la consigne à l'IA et rend sa réponse (l'app la branche sur le moteur choisi ; les tests, sur un faux).
    public init(contexte: OliveParle.Contexte, graine: Int = 0, repondre: @escaping @MainActor (String) async throws -> String) {
        self.contexte = contexte
        self.repondre = repondre
        messages = [Message(id: 0, deMoi: false, texte: OliveParle.accueil(contexte, graine: graine))]
    }

    /// La journée a bougé (un repas noté pendant la conversation) : Olive le saura à la prochaine réponse.
    public func mettreAJour(_ c: OliveParle.Contexte) { contexte = c }

    /// Envoie un message à Olive et attend sa réponse.
    public func envoyer(_ texte: String) async {
        let t = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !reflechit else { return }
        ajouter(deMoi: true, t)
        reflechit = true
        defer { reflechit = false }
        let consigne = OliveParle.consigne(contexte, conversation: messages.filter { !$0.erreur })
        do {
            let reponse = OliveParle.nettoyer(try await repondre(consigne))
            ajouter(deMoi: false, reponse.isEmpty ? "Oups, je n'ai rien trouvé à dire… Tu peux reformuler ?" : reponse)
        } catch let e as ErreurIA {
            ajouter(deMoi: false, e.affiche, erreur: true)
        } catch {
            ajouter(deMoi: false, "Je n'arrive pas à te répondre pour l'instant. Réessaie dans un moment.", erreur: true)
        }
    }

    private func ajouter(deMoi: Bool, _ texte: String, erreur: Bool = false) {
        messages.append(Message(id: suivant, deMoi: deMoi, texte: texte, erreur: erreur))
        suivant += 1
    }
}

extension Application {
    /// Une réponse d'Olive, par l'IA choisie dans Profil : Apple Intelligence sur l'iPhone quand c'est elle, sinon l'IA en
    /// ligne (avec l'accord de la personne, comme pour l'analyse de la journée).
    public func reponseOlive(_ consigne: String) async throws -> String {
        guard let client = clientIA else {
            throw ErreurIA.lisible("Je ne peux pas te répondre hors connexion. Reviens quand tu as du réseau !")
        }
        guard await client.pretPour(tache: "journee") else {
            throw ErreurIA.lisible("Pour discuter avec moi, active Apple Intelligence ou l'IA en ligne dans Moi › IA.")
        }
        return try await client.generer(consigne, tache: "journee")
    }
}
