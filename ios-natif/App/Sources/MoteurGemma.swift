import Foundation
import Observation
import UIKit
import AskesisCoeur
#if canImport(IALocale)
import IALocale
#endif
#if canImport(FoundationModels)
import FoundationModels
#endif

/// L'IA de l'iPhone, au choix dans Réglages › Intelligence artificielle : Apple Intelligence (iPhone 15 Pro et plus) ou
/// Gemma, le modèle téléchargé une fois (`IALocale`, 3,5 Go, iPhone avec 6 Go de mémoire). Sans choix, Apple Intelligence
/// quand elle est là, sinon Gemma. Rien ne sort de l'iPhone avec Gemma.
struct MoteurIPhone: MoteurLocalIA {
    private let apple = MoteurApple()
    private let gemma = MoteurGemma()

    /// Le modèle choisi (« apple » ou « gemma »), gardé sur cet iPhone ; la page des réglages le lit avec `@AppStorage`.
    static let cleChoix = "ia-iphone-modele"
    /// Le choix, ou à défaut celui qui va de soi : Apple Intelligence quand elle est là, sinon Gemma.
    static var choix: String {
        UserDefaults.standard.string(forKey: cleChoix) ?? (MoteurApple.pret || !MoteurGemma.pret ? "apple" : "gemma")
    }

    /// Gemma répond : il est choisi et téléchargé, ou Apple Intelligence manque. Décidé sans attendre, à chaque demande.
    static var gemmaActif: Bool { MoteurGemma.pret && (choix == "gemma" || !MoteurApple.pret) }

    private var choisi: any MoteurLocalIA { Self.gemmaActif ? gemma : apple }

    func etat() async -> EtatMoteurLocal {
        let a = await apple.etat()
        if !Self.gemmaActif { return a }
        // Gemma répond ; la raison d'Apple Intelligence reste, pour la page des réglages.
        var g = await gemma.etat()
        g.raison = a.raison
        return g
    }

    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
        try await choisi.analyserRepas(texte: texte, photo: photo, connus: connus, mesure: nil)
    }

    func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String {
        try await choisi.analyserRepas(texte: texte, photo: photo, connus: connus, mesure: mesure)
    }

    func choisir(consigne: String) async throws -> String { try await choisi.choisir(consigne: consigne) }

    func repondre(consigne: String) async throws -> String { try await choisi.repondre(consigne: consigne) }

    @MainActor func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA? {
        Self.gemmaActif ? gemma.converser(instructions: instructions, outils: outils, ajout: ajout)
            : apple.converser(instructions: instructions, outils: outils, ajout: ajout)
    }
}

extension MoteurApple {
    /// Apple Intelligence répond maintenant (sur l'iPhone, ou par les serveurs privés d'Apple), sans attendre.
    static var pret: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable || ServeurApple.capacites().texte }
        #endif
        return false
    }
}

/// Gemma 4 E2B sur l'iPhone (MLX, paquet `IALocale` de l'ancienne app) : le texte, la photo, Hector. Les réponses ont la
/// forme imposée (schéma JSON) de celles d'Apple Intelligence, lues ensuite par les mêmes règles.
struct MoteurGemma: MoteurLocalIA {
    static let nom = "Gemma"

    /// Téléchargé, et l'iPhone a la mémoire qu'il faut.
    static var pret: Bool {
        #if canImport(IALocale)
        return IALocale.memoireSuffisante && IALocale.telecharge()
        #else
        return false
        #endif
    }

    func etat() async -> EtatMoteurLocal {
        EtatMoteurLocal(appareil: Self.pret, vision: Self.pret, raison: Self.pret ? "" : "Gemma n'est pas téléchargé", nom: Self.nom)
    }

    /// Les mêmes consignes qu'Apple Intelligence ; avec une photo, la consigne reste courte (au-delà d'environ 1 000 jetons,
    /// texte et image ensemble, la lecture de la photo fait tomber l'app).
    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
        try await analyserRepas(texte: texte, photo: photo, connus: connus, mesure: nil)
    }

    func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String {
        let image = photo.flatMap { UIImage(data: $0)?.cgImage }
        var consigne = Self.consignesRepas
        let habitudes = String(connus.prefix(image == nil ? 1500 : 300))
        if !habitudes.isEmpty { consigne += " Aliments que l'utilisateur mange souvent : quand c'est le même aliment, reprends exactement son nom. " + habitudes + "." }
        consigne += "\n\n" + (texte.isEmpty ? "Analyse ce repas d'après la photo."
            : image == nil ? "Repas décrit par l'utilisateur (pas de photo) : « \(texte) ». Liste chaque aliment et chaque boisson qu'il cite, sans en oublier ni en ajouter."
            : "Analyse ce repas d'après la photo. L'utilisateur précise : « \(texte) ». Chaque aliment qu'il nomme doit figurer dans ta liste.")
        if image != nil, let mesure { consigne += " " + mesure }
        consigne += " Réponds en JSON : type (« recette » pour un plat cuisiné ou assemblé, sinon « aliment »), nom (du plat si c'est une recette), aliments (au plus 12) avec name (nom courant en français), grams (poids mangé), marge (en %), kcal100, p100, c100, f100 (pour 100 g), x et y (position sur la photo de 0 à 100, -1 sans photo)."
        // Environ 85 jetons par aliment, 12 aliments au plus.
        let json = try await Self.json(consigne: consigne, schema: Self.schemaRepas, image: image, maxTokens: 1200)
        return Self.sansPosition(json, photo: image != nil)
    }

    func choisir(consigne: String) async throws -> String {
        try await Self.json(consigne: consigne + " Réponds en JSON : choix, un par aliment dans l'ordre, avec aliment (son numéro) et entree (le numéro choisi, 0 si aucune ne convient).",
                            schema: Self.schemaChoix, image: nil, maxTokens: 400)
    }

    func repondre(consigne: String) async throws -> String {
        try await Self.texte(consigne, maxTokens: 900)
    }

    @MainActor func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA? {
        ConversationGemma(instructions: instructions, outils: outils)
    }

    // MARK: Le modèle

    static func texte(_ consigne: String, maxTokens: Int) async throws -> String {
        #if canImport(IALocale)
        do { return try await IALocale.repondre(consigne: consigne, image: nil, maxTokens: maxTokens) } catch { throw ErreurMoteurLocal(error.localizedDescription) }
        #else
        throw ErreurMoteurLocal("Gemma est absent de cette version de l'app.")
        #endif
    }

    static func json(consigne: String, schema: String, image: CGImage?, maxTokens: Int) async throws -> String {
        #if canImport(IALocale)
        do { return try await IALocale.repondreJSON(consigne: consigne, schema: schema, image: image, maxTokens: maxTokens) } catch { throw ErreurMoteurLocal(error.localizedDescription) }
        #else
        throw ErreurMoteurLocal("Gemma est absent de cette version de l'app.")
        #endif
    }

    /// Sans photo, pas de position sur la photo.
    static func sansPosition(_ json: String, photo: Bool) -> String {
        guard !photo, let d = json.data(using: .utf8), var objet = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let aliments = objet["aliments"] as? [[String: Any]] else { return json }
        objet["aliments"] = aliments.map { a -> [String: Any] in var a = a; a["x"] = -1; a["y"] = -1; return a }
        guard let sortie = try? JSONSerialization.data(withJSONObject: objet) else { return json }
        return String(data: sortie, encoding: .utf8) ?? json
    }

    static let consignesRepas = """
    Tu es un nutritionniste. On te donne un repas : une photo, une description, ou les deux. \
    Liste chaque aliment visible ou décrit, avec le poids réellement mangé. Sépare chaque élément (pain, garnitures, sauces, \
    boissons). Précise la préparation dans le nom (grillé, frit, cru). N'ajoute jamais un aliment ni vu ni cité. \
    La description passe avant ce que tu crois voir. Sans quantité, prends une portion habituelle en France.
    """

    static let schemaRepas = """
    {"type":"object","properties":{"type":{"type":"string"},"nom":{"type":"string"},\
    "aliments":{"type":"array","items":{"type":"object","properties":{"name":{"type":"string"},\
    "grams":{"type":"integer"},"marge":{"type":"integer"},"kcal100":{"type":"integer"},"p100":{"type":"number"},\
    "c100":{"type":"number"},"f100":{"type":"number"},"x":{"type":"integer"},"y":{"type":"integer"}},\
    "required":["name","grams","marge","kcal100","p100","c100","f100","x","y"]}}},"required":["type","nom","aliments"]}
    """

    static let schemaChoix = """
    {"type":"object","properties":{"choix":{"type":"array","items":{"type":"object","properties":{\
    "aliment":{"type":"integer"},"entree":{"type":"integer"}},"required":["aliment","entree"]}}},"required":["choix"]}
    """
}

/// Hector avec Gemma : pas d'outils, alors les chiffres du jour sont lus avant chaque réponse et donnés avec le fil des
/// derniers échanges. Gemma ne peut rien ajouter : le « + » de l'app s'en charge.
@MainActor
final class ConversationGemma: ConversationIA {
    private let instructions: String
    private let outils: [OutilOlive]
    private var echanges: [(moi: String, olive: String)] = []

    init(instructions: String, outils: [OutilOlive]) {
        self.instructions = instructions
        self.outils = outils
    }

    func repondre(_ message: String) async throws -> String { try await repondre(message, etat: "") }

    func repondre(_ message: String, etat: String) async throws -> String {
        var donnees: [String] = etat.isEmpty ? [] : [etat]
        for o in outils where ["voirJournee", "voirObjectif"].contains(o.nom) { donnees.append(await o.lire(0)) }
        let fil = echanges.suffix(4).map { "Moi : \($0.moi)\nHector : \($0.olive)" }.joined(separator: "\n")
        let consigne = instructions
            + "\n\nIci, tu n'as pas d'outils : voici ce que tu sais de sa journée.\n" + donnees.joined(separator: "\n")
            + "\nTu ne peux rien ajouter : pour noter un aliment, dis-lui de toucher le « + »."
            + (fil.isEmpty ? "" : "\n\nVos derniers échanges :\n" + fil)
            + "\n\nMoi : " + message + "\nHector (une à trois phrases) :"
        let reponse = try await MoteurGemma.texte(consigne, maxTokens: 300).trimmingCharacters(in: .whitespacesAndNewlines)
        echanges.append((message, reponse))
        return reponse
    }
}

/// Le téléchargement de Gemma (Mon profil › Intelligence artificielle) : sa progression, son erreur. Un seul à la fois,
/// gardé même si on quitte la page.
@MainActor
@Observable
final class TelechargementGemma {
    static let partage = TelechargementGemma()

    private(set) var enCours = false
    private(set) var progression = 0.0
    var erreur: String?
    /// Monte à chaque changement (téléchargé, supprimé) : la page se relit.
    private(set) var version = 0

    static var possible: Bool {
        #if canImport(IALocale)
        return IALocale.memoireSuffisante
        #else
        return false
        #endif
    }

    static var telecharge: Bool {
        #if canImport(IALocale)
        return IALocale.telecharge()
        #else
        return false
        #endif
    }

    /// L'app connaît une version de Gemma plus récente que celle de cet iPhone, qui répond en attendant.
    static var nouvelleVersion: Bool {
        #if canImport(IALocale)
        return IALocale.telecharge() && !IALocale.aJour()
        #else
        return false
        #endif
    }

    /// Efface, en arrière-plan, les modèles remplacés (le Gemma d'origine, les Qwen essayés, la version d'avant une fois la
    /// nouvelle téléchargée) : l'app ne s'en sert plus.
    static func effacerAnciens() {
        #if canImport(IALocale)
        Task.detached(priority: .utility) { IALocale.effacerAncienModele() }
        #endif
    }

    /// « 3,54 Go ».
    static var taille: String {
        #if canImport(IALocale)
        return ByteCountFormatter.string(fromByteCount: IALocale.choisi.taille, countStyle: .file)
        #else
        return "3,54 Go"
        #endif
    }

    func telecharger(_ application: Application) {
        #if canImport(IALocale)
        guard !enCours else { return }
        enCours = true
        erreur = nil
        progression = 0
        Task {
            do {
                try await IALocale.telecharger { valeur in Task { @MainActor in TelechargementGemma.partage.progression = valeur } }
            } catch {
                erreur = "Le téléchargement s'est arrêté : \(error.localizedDescription). Réessaie (il reprend où il en était)."
            }
            enCours = false
            version += 1
            await application.majMoteurIA()
        }
        #endif
    }

    func supprimer(_ application: Application) {
        #if canImport(IALocale)
        do { try IALocale.supprimer() } catch { erreur = error.localizedDescription }
        version += 1
        Task { await application.majMoteurIA() }
        #endif
    }
}
