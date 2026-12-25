import Foundation
import Observation

/// Hector, le coach qui discute : une conversation au tutoiement, comme avec un ami qui s'y connaît en nutrition et en
/// musculation. Elle sait où en est la journée (calories, protéines, repas, pas, eau, séance, série de jours) et répond par
/// l'IA choisie (Apple Intelligence sur l'iPhone, ou l'IA en ligne).
public enum OliveParle {
    /// Ce qu'Hector sait de la journée, au moment où l'on ouvre la conversation.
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
        /// La part de l'objectif qu'on peut manger en plus sans l'avoir dépassé (`Cibles.marge`).
        public var marge: Double

        public init(pseudo: String?, heure: Int, kcalMange: Double, kcalCible: Double, proteinesMange: Double, proteinesCible: Double,
                    repasNotes: [String], repasTotal: Int, pas: Double, eauBue: Double, eauBesoin: Double, seancePrevue: String?, serie: Int, marge: Double = 0.05) {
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
            self.marge = marge
        }

        /// L'objectif de calories est passé, mais pas dépassé (règles de l'app).
        var atteint: Bool { Regles.natives && kcalMange > kcalCible && kcalMange <= kcalCible * (1 + marge) }
    }

    /// Le prénom d'Hector pour toi : le nom d'utilisateur jusqu'au premier signe qui n'est pas une lettre (« alex.fit » → « Alex »).
    public static func prenom(_ pseudo: String?) -> String? {
        guard let p = pseudo?.trimmingCharacters(in: .whitespaces), !p.isEmpty else { return nil }
        let lettres = p.prefix { $0.isLetter }
        guard lettres.count >= 2 else { return nil }
        return lettres.prefix(1).uppercased() + lettres.dropFirst().lowercased()
    }

    private static func nombre(_ x: Double) -> String { JSONValeur.nombreFr(MathJS.arrondi(x), decimales: 0) }
    private static func litres(_ ml: Double) -> String { Repas.texteLitres(ml) }

    /// Le premier mot d'Hector quand on ouvre la conversation : un salut selon l'heure et la journée, sans appel à l'IA.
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
                : Regles.natives && reste < 0 && !c.atteint
                ? choisir(["Re\(a) ! Tes calories du jour sont déjà passées, rien de grave. On cherche un dîner léger ?",
                           "Hey\(a) ! Tu as déjà dépassé ton objectif du jour. Un dîner léger et des protéines, je te montre ?"])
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
        let calories = reste >= 0 ? "\(nombre(reste)) kcal restantes" : c.atteint ? "objectif atteint, \(nombre(-reste)) kcal au-dessus" : "dépassement de \(nombre(-reste)) kcal"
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

    /// La consigne envoyée à l'IA : le message auquel répondre (en tête et en rappel), comment y répondre, qui est Hector, la
    /// conversation, puis la journée pour s'y appuyer au besoin.
    public static func consigne(_ c: Contexte, conversation: [ModeleOlive.Message]) -> String {
        let nom = prenom(c.pseudo)
        let qui = nom ?? "la personne"
        // Le salut d'ouverture d'Hector n'est pas envoyé : l'IA le recopiait (« Coucou… ») à chaque réponse.
        let utiles = Array(conversation.drop { !$0.deMoi })
        let question = utiles.last { $0.deMoi }?.texte ?? ""
        // Les derniers échanges seulement, sans le message auquel répondre (il a sa place à part) : la consigne reste courte
        // (Apple Intelligence a une petite fenêtre).
        let avant = utiles.last?.deMoi == true ? Array(utiles.dropLast()) : utiles
        let echanges = avant.suffix(7).map { ($0.deMoi ? (nom ?? "Moi") : "Hector") + " : " + $0.texte }.joined(separator: "\n")
        // Rédigée comme l'analyse de la journée (la tâche « journee » de l'IA en ligne) : le serveur n'accepte que ses tâches
        // et répond « Hors sujet » à une conversation libre. Mais c'est le message de la personne qui commande la réponse.
        return """
        Tâche : en t'appuyant sur la journée alimentaire et sportive de \(qui), réponds à son message dans votre conversation.

        Le message de \(qui) auquel répondre : « \(question) »

        Comment répondre :
        - Réponds directement à ce message, dès la première phrase. S'il pose une question, réponds à cette question précise, pas à une autre ; ne fais pas le bilan de la journée si on ne te le demande pas.
        - Ne cite les chiffres de la journée que s'ils servent ta réponse.
        - La conversation est déjà commencée : ne commence pas par un salut (« Coucou », « Salut », « Hey ») ni par le prénom, et ne répète pas ce que tu as déjà dit.
        - S'il te parle de toi (ton nom, qui tu es, ce que tu sais faire) : tu t'appelles Hector, le coach de l'app Askēsis, un guerrier grec (un hoplite) au casque ouvert en T et à la cape corail ; tu l'aides pour ses repas, ses séances et sa motivation.
        - Si son message n'a rien à voir avec la forme, la nutrition, le sport ou le moral, dis-le gentiment en une phrase et propose-lui un sujet de sa journée.
        - Tu ne peux rien ajouter ni modifier dans l'app : pour noter un aliment, dis-lui de toucher le + en bas de l'écran. Ne dis jamais que tu as ajouté ou noté quelque chose.

        Format demandé : tu parles en tant qu'Hector, drôle et bienveillant, comme un ami proche qui s'y connaît en nutrition, en musculation et en motivation. Tutoiement ; une à trois phrases courtes, 60 mots au plus ; chaleureux, avec une pointe d'humour ; jamais de jugement ni de culpabilisation ; sans markdown, sans liste, sans emoji. Des conseils concrets et chiffrés quand c'est utile. Pas de diagnostic médical : en cas de douleur, de malaise, de blessure ou de trouble alimentaire, conseille gentiment d'en parler à un professionnel de santé.

        La conversation jusqu'ici (la plus récente en dernier) :
        \(echanges.isEmpty ? "(c'est son premier message)" : echanges)

        Sa journée (il est \(c.heure) h), pour t'appuyer dessus si besoin :
        \(journee(c))

        Rappel, le message auquel répondre : « \(question) ». Écris seulement la réponse d'Hector, sans « Hector : » devant.
        """
    }

    /// Les messages qui n'ont pas besoin de l'IA (son nom, un salut, un merci, « ça va ? ») : Hector y répond tout de suite,
    /// sans dépenser d'essai IA, et sans risquer qu'on lui réponde à côté. `nil` : la question part à l'IA.
    public static func reponseLocale(_ message: String, graine: Int = 0) -> String? {
        let t = normaliser(message)
        guard !t.isEmpty else { return nil }
        let mots = t.split(separator: " ").map(String.init)
        func choisir(_ phrases: [String]) -> String { phrases[((graine % phrases.count) + phrases.count) % phrases.count] }
        let surMoi = ["t appelles", "t appelle", "ton nom", "ton prenom", "qui es tu", "tu es qui", "t es qui", "qui tu es",
                      "tu t appel", "comment tu t ap"]
        if mots.count <= 9, surMoi.contains(where: { " \(t) ".contains(" \($0)") }) {
            return choisir(["Moi, c'est Hector ! L'hoplite qui te coache dans Askēsis : tes repas, tes séances et ta motivation. Tu veux qu'on regarde quoi ?",
                            "Hector, pour te servir ! Je suis ton coach dans Askēsis, un guerrier grec qui s'y connaît en assiettes et en séances. On parle de quoi ?"])
        }
        // Son histoire (d'où il vient, sa famille, sa devise…) : toujours la même, celle d'`OliveHistoire`.
        if let chapitre = OliveHistoire.reponse(message) { return chapitre }
        let saluts: Set<String> = ["salut", "coucou", "bonjour", "bonsoir", "hello", "hey", "yo", "slt", "cc", "re", "hi", "wesh"]
        let politesse: Set<String> = ["hector", "olive", "toi", "ma", "belle", "la", "ca", "va", "cava"]
        let commeVa: Set<String> = ["ca va", "cava", "ca va toi", "et toi", "comment ca va", "comment vas tu", "tu vas bien", "ca va hector", "ca va olive"]
        if commeVa.contains(t) || (mots.first.map(saluts.contains) == true && mots.count <= 4 && t.hasSuffix("ca va")) {
            return choisir(["Toujours en forme, un hoplite ne rouille pas ! Et toi, comment tu te sens aujourd'hui ?",
                            "Super bien, merci ! Et toi, ta journée se passe comment ?"])
        }
        if let premier = mots.first, saluts.contains(premier), mots.count <= 3, mots.dropFirst().allSatisfy(politesse.contains) {
            return choisir(["Coucou ! Dis-moi ce qui te ferait plaisir : une idée de repas, ta séance, ou le point sur ta journée ?",
                            "Hello ! Je suis tout ouïe. On parle repas, séance ou motivation ?"])
        }
        if let premier = mots.first, ["merci", "mercii", "thanks", "top", "super", "parfait", "ok", "okay", "cool"].contains(premier), mots.count <= 4,
           mots.dropFirst().allSatisfy({ ["hector", "olive", "beaucoup", "bcp", "merci", "a", "toi", "c", "est", "top", "super", "ca", "marche"].contains($0) }) {
            return choisir(["Avec plaisir ! Je suis là dès que tu as besoin.",
                            "De rien, c'est mon job de coach ! Reviens quand tu veux."])
        }
        return nil
    }

    /// En minuscules, sans accents ni ponctuation, les apostrophes en espaces (« Tu t’appelles comment ? » → « tu t appelles comment »).
    static func normaliser(_ texte: String) -> String {
        let simple = texte.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR")).lowercased()
        let lettres = simple.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(lettres).split(separator: " ").joined(separator: " ")
    }

    /// La réponse de l'IA, propre à afficher : sans « Hector : » devant, sans gras ni puces de markdown, sans guillemets autour.
    /// Ce que dit Hector quand l'IA en ligne a jugé la question hors de son domaine (elle répond alors « Hors sujet »).
    public static let horsSujet = "Ça, ça sort un peu de mon rayon ! Moi, je suis là pour tes repas, tes séances et ta motivation. Pose-moi une question sur ta journée."

    public static func nettoyer(_ reponse: String) -> String {
        var t = reponse.trimmingCharacters(in: .whitespacesAndNewlines)
        let brut = t.trimmingCharacters(in: CharacterSet(charactersIn: "«»\"'. ").union(.whitespacesAndNewlines)).lowercased()
        if brut == "hors sujet" || brut == "hors-sujet" { return horsSujet }
        // Le point de l'app recopié en tête de réponse : il n'est pas pour la personne.
        if t.hasPrefix("[Point"), let fin = t.firstIndex(of: "]") { t = String(t[t.index(after: fin)...]).trimmingCharacters(in: .whitespacesAndNewlines) }
        for debut in ["Hector :", "Hector:", "**Hector :**", "**Hector:**"] where t.hasPrefix(debut) {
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

/// La conversation avec Hector.
@MainActor
@Observable
public final class ModeleOlive {
    public struct Message: Identifiable, Equatable, Sendable {
        public let id: Int
        /// Écrit par la personne (sinon, par Hector).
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
    /// Hector écrit sa réponse.
    public private(set) var reflechit = false
    public private(set) var contexte: OliveParle.Contexte
    /// Les questions toutes prêtes, tant que la conversation n'a pas commencé.
    public var suggestions: [String] { messages.contains { $0.deMoi } ? [] : OliveParle.suggestions(contexte) }

    @ObservationIgnored private let repondre: @MainActor (String) async throws -> String
    /// Ce qu'Hector propose d'ajouter, en attente du toucher « Ajouter » : une carte par aliment, sous la conversation.
    public private(set) var propositions: [PropositionAjout] = []
    @ObservationIgnored private let ouvrirConversation: (@MainActor (String, @escaping @MainActor (PropositionAjout) -> Void) async -> ConversationIA?)?
    @ObservationIgnored private let noter: (@MainActor (PropositionAjout) -> Bool)?
    /// Relit la journée : avant chaque message, Hector sait ce qui vient d'être noté. `nil` : elle reste celle de l'ouverture.
    @ObservationIgnored private let relire: (@MainActor () -> OliveParle.Contexte)?
    @ObservationIgnored private var conversation: ConversationIA?
    @ObservationIgnored private var conversationCherchee = false
    @ObservationIgnored private var suivant = 1

    /// `repondre` envoie la consigne à l'IA et rend sa réponse (l'app la branche sur le moteur choisi ; les tests, sur un faux).
    /// `ouvrirConversation` (avec le salut d'Hector) ouvre une vraie conversation quand l'IA de l'iPhone sait la tenir : chaque
    /// message y part alors tel quel, elle garde le fil et lit les données elle-même.
    /// `noter` ajoute au repas ce qu'Hector a proposé, quand on touche « Ajouter » (faux : rien n'a pu être noté).
    public init(contexte: OliveParle.Contexte, graine: Int = 0,
                ouvrirConversation: (@MainActor (String, @escaping @MainActor (PropositionAjout) -> Void) async -> ConversationIA?)? = nil,
                noter: (@MainActor (PropositionAjout) -> Bool)? = nil,
                relire: (@MainActor () -> OliveParle.Contexte)? = nil,
                repondre: @escaping @MainActor (String) async throws -> String) {
        self.contexte = contexte
        self.repondre = repondre
        self.ouvrirConversation = ouvrirConversation
        self.noter = noter
        self.relire = relire
        messages = [Message(id: 0, deMoi: false, texte: OliveParle.accueil(contexte, graine: graine))]
    }

    /// Une carte de plus. Le même aliment au même repas (« non, plutôt 200 g », ou l'IA qui s'y reprend) corrige la sienne,
    /// à sa place ; tout autre aliment s'ajoute aux cartes déjà là.
    private func proposer(_ p: PropositionAjout) {
        let nom = OliveParle.normaliser(p.nom)
        if let i = propositions.firstIndex(where: { $0.repas == p.repas && $0.ilYa == p.ilYa && OliveParle.normaliser($0.nom) == nom }) {
            propositions[i] = p
        } else {
            propositions.append(p)
        }
    }

    /// « Ajouter » sur une carte : cet aliment est noté au repas, Hector le confirme ; les autres cartes restent.
    public func confirmerProposition(_ id: Int) {
        guard let i = propositions.firstIndex(where: { $0.id == id }) else { return }
        let p = propositions.remove(at: i)
        if noter?(p) == true {
            ajouter(deMoi: false, "C'est noté : \(p.nom), \(ModeleRepas.nombre(p.grammes)) g au \(p.destination) (\(ModeleRepas.nombre(p.kcal)) kcal).")
        } else {
            ajouter(deMoi: false, "Oups, je n'ai pas réussi à le noter. Tu peux l'ajouter avec le + en bas de l'écran.", erreur: true)
        }
    }

    /// − ou + sur une carte : sa quantité, ses calories et ses macros suivent.
    public func ajusterProposition(_ id: Int, _ sens: Double) {
        guard let i = propositions.firstIndex(where: { $0.id == id }) else { return }
        let p = propositions[i]
        // De 5 en 5, de 10 en 10… sur des nombres ronds : 47 g passe à 50 puis 60.
        let g = sens > 0 ? (p.grammes / p.pas).rounded(.down) * p.pas + p.pas : (p.grammes / p.pas).rounded(.up) * p.pas - p.pas
        propositions[i] = p.avec(grammes: Swift.max(5, g))
    }

    /// La quantité tapée au clavier.
    public func changerProposition(_ id: Int, grammes: Double) {
        guard grammes > 0, let i = propositions.firstIndex(where: { $0.id == id }) else { return }
        propositions[i] = propositions[i].avec(grammes: grammes)
    }

    /// « Annuler » sur une carte : cet aliment n'est pas noté ; les autres cartes restent.
    public func annulerProposition(_ id: Int) {
        guard let i = propositions.firstIndex(where: { $0.id == id }) else { return }
        let p = propositions.remove(at: i)
        ajouter(deMoi: false, "Ok, je n'ajoute pas « \(p.nom) ».")
    }

    /// La journée a bougé (un repas noté pendant la conversation) : Hector le saura à la prochaine réponse.
    public func mettreAJour(_ c: OliveParle.Contexte) { contexte = c }

    /// Envoie un message à Hector et attend sa réponse.
    public func envoyer(_ texte: String) async { await envoyer(texte, consigne: nil, par: repondre) }

    /// L'analyse d'une période (Progrès) : la personne voit sa question, l'IA reçoit la consigne et ses chiffres ; elle reste dans le
    /// fil, on peut en reparler. Rien à analyser : Hector le dit lui-même. `generer` : l'IA hors d'une vraie conversation.
    public func demander(_ question: String, _ preparation: AnalysePeriode.Preparation, par generer: @escaping @MainActor (String) async throws -> String) async {
        switch preparation {
        case .consigne(let consigne):
            await envoyer(question, consigne: consigne, par: generer)
        case .rien(let phrase):
            guard !reflechit else { return }
            ajouter(deMoi: true, question)
            ajouter(deMoi: false, phrase)
        }
    }

    /// `consigne` : ce que l'IA reçoit à la place du message affiché.
    private func envoyer(_ texte: String, consigne preparee: String?, par generer: @MainActor (String) async throws -> String) async {
        let t = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !reflechit else { return }
        if let relire { contexte = relire() }
        ajouter(deMoi: true, t)
        // Une vraie conversation quand l'IA de l'iPhone la tient (cherchée une fois, au premier message).
        if !conversationCherchee, let ouvrir = ouvrirConversation {
            conversationCherchee = true
            reflechit = true
            conversation = await ouvrir(messages.first?.texte ?? "") { [weak self] p in self?.proposer(p) }
            reflechit = false
        }
        if let conversation {
            reflechit = true
            defer { reflechit = false }
            do {
                let etat = relire == nil || preparee != nil ? "" : OliveAgent.etat(contexte)
                let reponse = OliveParle.nettoyer(try await conversation.repondre(preparee ?? t, etat: etat))
                ajouter(deMoi: false, reponse.isEmpty ? "Oups, j'ai perdu le fil… Tu peux redire ?" : reponse)
                return
            } catch {
                // L'IA de l'iPhone a refusé ou échoué : la question repart par le chemin habituel, ci-dessous.
                reflechit = false
            }
        }
        // Son nom, un salut, un merci : Hector répond lui-même, sans IA.
        if preparee == nil, let locale = OliveParle.reponseLocale(t, graine: suivant) {
            ajouter(deMoi: false, locale)
            return
        }
        reflechit = true
        defer { reflechit = false }
        let consigne = preparee ?? OliveParle.consigne(contexte, conversation: messages.filter { !$0.erreur })
        do {
            let reponse = OliveParle.nettoyer(try await generer(consigne))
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
    /// Une réponse d'Hector, par l'IA choisie dans Profil : Apple Intelligence sur l'iPhone quand c'est elle, sinon l'IA en
    /// ligne (avec l'accord de la personne, comme pour l'analyse de la journée). `tache` : « journee », ou « periode » pour
    /// l'analyse d'une période.
    public func reponseOlive(_ consigne: String, tache: String = "journee") async throws -> String {
        guard let client = clientIA else {
            throw ErreurIA.lisible("Je ne peux pas te répondre hors connexion. Reviens quand tu as du réseau !")
        }
        guard await client.pretPour(tache: tache) else {
            throw ErreurIA.lisible("Pour discuter avec moi, active Apple Intelligence ou l'IA en ligne dans ton profil › Intelligence artificielle.")
        }
        return try await client.generer(consigne, tache: tache)
    }
}
