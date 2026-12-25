import Foundation
import UIKit
import Vision
import AskesisCoeur
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple Intelligence, le modèle du téléphone (SystemLanguageModel) : hors ligne, gratuit, rien ne sort de l'iPhone.
/// - le texte (repas décrit, coach du jour, idées de repas, bilan de période) : iOS 26 et plus ;
/// - la photo jointe : iOS 27 (API compilée avec Swift 6.4 / Xcode 27).
/// Même moteur que l'app Capacitor (`IAApple.swift`), mêmes consignes. Avec iOS 27 et l'autorisation d'Apple, les demandes
/// passent d'abord par le modèle des serveurs privés d'Apple (`ServeurApple`), l'iPhone prenant le relais s'il échoue.
struct MoteurApple: MoteurLocalIA {
    func etat() async -> EtatMoteurLocal {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return MoteurAppleTexte.etat() }
        #endif
        return EtatMoteurLocal(appareil: false, vision: false, raison: "iOS 26 et Apple Intelligence nécessaires")
    }

    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
        try await analyserRepas(texte: texte, photo: photo, connus: connus, mesure: nil)
    }

    func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            do {
                let image = photo.flatMap { UIImage(data: $0)?.cgImage }
                var indices = ""
                if let image { indices = await MoteurApple.etiquettes(image) }
                return try await MoteurAppleTexte.repas(texte: texte, image: image, connus: connus, indices: indices, mesure: image == nil ? nil : mesure)
            } catch {
                throw ErreurMoteurLocal(MoteurApple.message(error))
            }
        }
        #endif
        throw ErreurMoteurLocal("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    func choisir(consigne: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            do { return try await MoteurAppleTexte.choisir(consigne: consigne) } catch { throw ErreurMoteurLocal(MoteurApple.message(error)) }
        }
        #endif
        throw ErreurMoteurLocal("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    func repondre(consigne: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            do { return try await MoteurAppleTexte.repondre(consigne: consigne) } catch { throw ErreurMoteurLocal(MoteurApple.message(error)) }
        }
        #endif
        throw ErreurMoteurLocal("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    /// Hector en vraie conversation : une séance du modèle de l'iPhone qui garde le fil et lit les données avec ses outils.
    @MainActor func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return ConversationApple(instructions: instructions, outils: outils, ajout: ajout) }
        #endif
        return nil
    }

    /// Le refus du modèle, dit en clair.
    static func message(_ erreur: Error) -> String {
        let brut = String(describing: erreur)
        if brut.contains("exceededContextWindowSize") { return "Demande trop longue pour l'IA de l'iPhone." }
        if brut.contains("guardrailViolation") { return "L'IA de l'iPhone a refusé cette demande." }
        if brut.contains("unsupportedLanguageOrLocale") { return "Langue non prise en charge par l'IA de l'iPhone." }
        if brut.contains("assetsUnavailable") { return "Apple Intelligence se prépare encore sur cet iPhone : réessaie dans quelques minutes." }
        return brut
    }

    /// Ce que le détecteur d'images de l'iPhone (Vision, sur tous les iPhone, hors ligne) voit sur la photo : des étiquettes
    /// en anglais (« salmon, bread, radish »), données à l'IA comme indices. Le reste (table, couverts, tissu) est écarté
    /// (`etiquettesPhotoIA`).
    static func etiquettes(_ image: CGImage) async -> String {
        await withCheckedContinuation { suite in
            DispatchQueue.global(qos: .userInitiated).async {
                let requete = VNClassifyImageRequest()
                let gestion = VNImageRequestHandler(cgImage: image, options: [:])
                var noms: [String] = []
                if (try? gestion.perform([requete])) != nil {
                    noms = (requete.results ?? [])
                        .filter { $0.confidence >= 0.1 }
                        .sorted { $0.confidence > $1.confidence }
                        .map { $0.identifier.lowercased() }
                        .filter { !MoteurApple.nonAliments.contains($0) }
                        .prefix(10)
                        .map { $0.replacingOccurrences(of: "_", with: " ") }
                }
                suite.resume(returning: noms.joined(separator: ", "))
            }
        }
    }

    static let nonAliments: Set<String> = [
        "food", "foods", "meal", "dish", "dishware", "dining", "table", "tableware", "plate", "platter", "bowl", "utensil", "fork", "knife", "spoon",
        "chopsticks", "cutlery", "wood", "wood_processed", "textile", "cloth", "fabric", "napkin", "linen", "structure", "material", "indoor", "outdoor",
        "people", "adult", "hand", "interior_room", "kitchen", "restaurant", "container", "jar", "bottle", "glass", "cup", "drinking_glass", "furniture",
        "sign", "text", "document", "paper", "art", "illustration", "sky", "plant", "flower", "tree", "grass", "still_life", "produce", "ingredient",
        "cuisine", "recipe", "food_presentation", "tablecloth", "board", "cutting_board", "tray"
    ]
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable(description: "Les aliments d'un repas, avec leur quantité et leurs valeurs nutritionnelles pour 100 g")
struct RepasIA {
    @Guide(description: "« recette » pour un plat cuisiné ou assemblé (gratin, curry, salade composée), sinon « aliment »")
    var type: String
    @Guide(description: "Nom du plat si c'est une recette, sinon vide")
    var nom: String
    @Guide(description: "Chaque aliment ou ingrédient séparément, y compris le pain, les sauces et les accompagnements", .maximumCount(12))
    var aliments: [AlimentIA]
}

@available(iOS 26.0, *)
@Generable(description: "Un aliment du repas")
struct AlimentIA {
    @Guide(description: "Nom courant de l'aliment en français, tel qu'on le chercherait dans une table nutritionnelle (ex. « saumon fumé », « pain de seigle », « riz basmati cuit »). Marque si elle est connue.")
    var nom: String
    @Guide(description: "Poids mangé, en grammes", .range(1...2000))
    var grammes: Int
    @Guide(description: "Marge d'erreur sur le poids, en pourcentage", .range(5...60))
    var marge: Int
    @Guide(description: "Calories pour 100 g", .range(0...900))
    var kcal100: Int
    @Guide(description: "Protéines pour 100 g, en grammes", .range(0...100))
    var proteines100: Double
    @Guide(description: "Glucides pour 100 g, en grammes", .range(0...100))
    var glucides100: Double
    @Guide(description: "Lipides pour 100 g, en grammes", .range(0...100))
    var lipides100: Double
    @Guide(description: "Sur la photo : position horizontale de l'aliment, de 0 (bord gauche) à 100 (bord droit) ; -1 sans photo", .range(-1...100))
    var x: Int
    @Guide(description: "Sur la photo : position verticale de l'aliment, de 0 (haut) à 100 (bas) ; -1 sans photo", .range(-1...100))
    var y: Int
}

@available(iOS 26.0, *)
@Generable(description: "Le choix d'une entrée de la base pour chaque aliment")
struct ChoixIA {
    @Guide(description: "Un choix par aliment, dans l'ordre des aliments")
    var choix: [ChoixAlimentIA]
}

@available(iOS 26.0, *)
@Generable(description: "L'entrée choisie pour un aliment")
struct ChoixAlimentIA {
    @Guide(description: "Numéro de l'aliment (1 pour le premier)", .range(1...30))
    var aliment: Int
    @Guide(description: "Numéro de l'entrée choisie dans la liste de cet aliment, 0 si aucune ne convient", .range(0...20))
    var entree: Int
}

@available(iOS 26.0, *)
enum MoteurAppleTexte {
    static let consignesRepas = """
    Tu es un nutritionniste. On te donne un repas : une photo, une description, ou les deux. \
    Liste chaque aliment visible ou décrit, avec le poids réellement mangé. \
    Sépare chaque élément de l'assiette, même petit ou en partie caché : le pain ou la tartine sous une garniture, \
    le fromage frais, les sauces, les condiments, les pickles, les crudités, les herbes ou graines en quantité. \
    Précise la préparation dans le nom (fumé, grillé, cru, frit, en conserve). \
    Un plat assemblé se décompose : une tartine, un sandwich, un burger ou un wrap donne le pain d'un côté et chaque garniture de l'autre. \
    Les boissons comptent aussi (soda, jus, boisson sportive, lait), chacune avec son volume en grammes. N'ajoute jamais un aliment qui n'est ni vu ni cité. \
    La description de l'utilisateur passe avant ce que tu crois voir (quantités, cuisson, marque, matières grasses). \
    Estime les poids d'après les objets de taille connue (assiette ~26 cm, couverts, verre). \
    Sans indication de quantité, prends une portion habituelle en France. \
    Réponds en français.
    """

    static func etat() -> EtatMoteurLocal {
        let modele = SystemLanguageModel.default
        let serveur = ServeurApple.capacites()
        var raison = ""
        switch modele.availability {
        case .available: break
        case .unavailable(.deviceNotEligible): raison = "Cet iPhone n'a pas Apple Intelligence (iPhone 15 Pro ou plus récent)"
        case .unavailable(.appleIntelligenceNotEnabled): raison = "Apple Intelligence est désactivée dans Réglages"
        case .unavailable(.modelNotReady): raison = "Apple Intelligence se télécharge encore"
        default: raison = "Apple Intelligence indisponible"
        }
        return EtatMoteurLocal(appareil: modele.isAvailable || serveur.texte,
                               vision: (modele.isAvailable && MoteurAppleVision.disponible()) || serveur.vision,
                               raison: raison, serveur: serveur.texte)
    }

    static func repondre(consigne: String) async throws -> String {
        try await ModeleApple.demander { session in try await session.respond(to: consigne).content }
    }

    /// Les aliments de l'utilisateur : le modèle reprend leur nom exact quand il en reconnaît un.
    static func consignes(connus: String) -> String {
        connus.isEmpty ? consignesRepas : consignesRepas + " Aliments que l'utilisateur mange souvent : quand c'est le même aliment, reprends exactement son nom. " + String(connus.prefix(2500)) + "."
    }

    static func repas(texte: String, image: CGImage?, connus: String, indices: String, mesure: String? = nil) async throws -> String {
        var demande = texte.isEmpty
            ? "Analyse ce repas d'après la photo."
            : (image == nil ? "Repas décrit par l'utilisateur (pas de photo) : « \(texte) ». Liste chaque aliment et chaque boisson qu'il cite, sans en oublier ni en ajouter : un plat assemblé se décompose (sandwich, burger, wrap : le pain, puis chaque garniture et chaque sauce)."
               : "Analyse ce repas d'après la photo. L'utilisateur précise : « \(texte) ». Chaque aliment qu'il nomme doit figurer dans ta liste, en plus de ce que tu vois.")
        if image != nil && !indices.isEmpty {
            demande += " Indices d'un détecteur d'images (en anglais, il peut se tromper : garde seulement ce que tu vois vraiment sur la photo) : \(indices)."
        }
        if let mesure { demande += " " + mesure }
        var resultat: RepasIA
        #if compiler(>=6.4)
        if let image, #available(iOS 27.0, *) {
            resultat = try await MoteurAppleVision.repas(demande: demande, image: image, instructions: consignes(connus: connus))
        } else {
            resultat = try await repasTexte(demande: demande, instructions: consignes(connus: connus))
        }
        #else
        resultat = try await repasTexte(demande: demande, instructions: consignes(connus: connus))
        #endif
        let aliments: [[String: Any]] = resultat.aliments.map { a in
            [
                "name": a.nom, "grams": a.grammes, "marge": a.marge,
                "kcal100": a.kcal100, "p100": a.proteines100, "c100": a.glucides100, "f100": a.lipides100,
                "x": image == nil ? -1 : a.x, "y": image == nil ? -1 : a.y
            ]
        }
        let objet: [String: Any] = ["type": resultat.type == "recette" ? "recette" : "aliment", "nom": resultat.nom, "aliments": aliments]
        let donnees = try JSONSerialization.data(withJSONObject: objet)
        return String(data: donnees, encoding: .utf8) ?? "{}"
    }

    static func choisir(consigne: String) async throws -> String {
        let resultat = try await ModeleApple.demander { session in try await session.respond(to: consigne, generating: ChoixIA.self).content }
        let choix: [[String: Any]] = resultat.choix.map { ["aliment": $0.aliment, "entree": $0.entree] }
        let donnees = try JSONSerialization.data(withJSONObject: ["choix": choix])
        return String(data: donnees, encoding: .utf8) ?? "{}"
    }

    private static func repasTexte(demande: String, instructions: String) async throws -> RepasIA {
        try await ModeleApple.demander(instructions: instructions) { session in
            try await session.respond(to: demande, generating: RepasIA.self).content
        }
    }
}

/// Le modèle d'une demande : celui des serveurs privés d'Apple quand il la prend (`ServeurApple`), sinon celui de l'iPhone.
@available(iOS 26.0, *)
enum ModeleApple {
    /// Pose la question (`faire`) à la séance du modèle des serveurs d'Apple s'il est prêt (et lit les photos quand `vision`) ;
    /// s'il échoue (pas de réseau, limite du jour, erreur du serveur), la même question va au modèle de l'iPhone. Chaque appel
    /// au serveur est marqué le temps qu'il revient (`ServeurApple.debutAppel`) : une fermeture de l'app pendant l'attente
    /// coupe le modèle serveur au lancement suivant.
    static func demander<T>(instructions: String? = nil, vision: Bool = false,
                            _ faire: (LanguageModelSession) async throws -> T) async throws -> T {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            let capacites = ServeurApple.capacites()
            if capacites.texte && (!vision || capacites.vision) {
                let modele = PrivateCloudComputeLanguageModel()
                let session: LanguageModelSession
                if let instructions {
                    session = LanguageModelSession(model: modele, instructions: instructions)
                } else {
                    session = LanguageModelSession(model: modele)
                }
                ServeurApple.debutAppel()
                do {
                    let reponse = try await faire(session)
                    ServeurApple.finAppel()
                    return reponse
                } catch {
                    ServeurApple.finAppel(raison: ServeurApple.raison(error))
                    if !ServeurApple.repliUtile(error) { throw error }
                }
            }
        }
        #endif
        let session: LanguageModelSession
        if let instructions {
            session = LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions)
        } else {
            session = LanguageModelSession(model: SystemLanguageModel.default)
        }
        return try await faire(session)
    }
}

/// La photo jointe au modèle : iOS 27 seulement (Attachment, capacité .vision).
enum MoteurAppleVision {
    static func disponible() -> Bool {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) { return SystemLanguageModel.default.capabilities.contains(.vision) }
        #endif
        return false
    }

    #if compiler(>=6.4)
    @available(iOS 27.0, *)
    static func repas(demande: String, image: CGImage, instructions: String) async throws -> RepasIA {
        try await ModeleApple.demander(instructions: instructions, vision: true) { session in
            try await session.respond(generating: RepasIA.self) {
                demande
                Attachment(image)
            }.content
        }
    }
    #endif
}
#endif

#if canImport(FoundationModels)
/// Un outil d'Hector tel que le modèle d'Apple l'appelle : il dit combien de jours en arrière, l'outil rend ce qu'il a lu.
@available(iOS 26.0, *)
struct OutilOliveApple: Tool {
    let name: String
    let description: String
    let outil: OutilOlive

    @Generable
    struct Arguments {
        @Guide(description: "Il y a combien de jours : 0 pour aujourd'hui, 1 pour hier, 2 pour avant-hier… (0 si la question ne parle pas d'un jour précis)", .range(0...60))
        var jours: Int
    }

    func call(arguments: Arguments) async throws -> String {
        await outil.lire(arguments.jours)
    }
}

/// L'outil qui propose d'ajouter un aliment : une carte s'affiche dans la conversation, rien n'est noté sans « Ajouter ».
@available(iOS 26.0, *)
struct OutilAjoutApple: Tool {
    let name = "proposerAjout"
    let description = "Propose d'ajouter un aliment ou un plat à un repas d'aujourd'hui, ou d'un jour passé s'il est dit (hier, avant-hier…) : une carte s'affiche, et il n'est noté que quand la personne touche « Ajouter ». Un seul aliment par appel : un appel pour chacun s'il y en a plusieurs."
    let ajout: AjoutOlive

    @Generable
    struct Arguments {
        @Guide(description: "Nom courant de l'aliment ou du plat, en français (ex. « frites », « pizza margherita »)")
        var nom: String
        @Guide(description: "Quantité mangée, en grammes (une portion habituelle si elle n'est pas dite)", .range(1...2000))
        var grammes: Int
        @Guide(description: "Le repas : « petit-déjeuner », « déjeuner », « collation » ou « dîner »")
        var repas: String
        @Guide(description: "Calories pour 100 g", .range(0...900))
        var kcal100: Int
        @Guide(description: "Protéines pour 100 g, en grammes", .range(0...100))
        var proteines100: Double
        @Guide(description: "Glucides pour 100 g, en grammes", .range(0...100))
        var glucides100: Double
        @Guide(description: "Lipides pour 100 g, en grammes", .range(0...100))
        var lipides100: Double
        @Guide(description: "Il y a combien de jours il a été mangé : 0 pour aujourd'hui (si rien n'est dit), 1 pour hier, 2 pour avant-hier…", .range(0...7))
        var ilYaJours: Int
    }

    func call(arguments: Arguments) async throws -> String {
        await ajout.proposer(DemandeAjout(nom: arguments.nom, grammes: Double(arguments.grammes), repas: arguments.repas,
                                          kcal100: Double(arguments.kcal100), proteines100: arguments.proteines100,
                                          glucides100: arguments.glucides100, lipides100: arguments.lipides100, ilYa: arguments.ilYaJours))
    }
}

/// La conversation avec Hector : une seule séance du modèle pour toute la discussion (il se souvient de ce qui a été dit).
/// Le modèle des serveurs privés d'Apple (plus grand) la tient quand il est là (iOS 27, autorisation d'Apple, interrupteur de
/// Profil allumé) ; s'il ne répond pas (réseau, limite du jour), celui de l'iPhone reprend, avec les derniers échanges. Une
/// séance qui déborde de la mémoire du modèle repart de même.
@available(iOS 26.0, *)
@MainActor
final class ConversationApple: ConversationIA {
    private let instructions: String
    private let outils: [any Tool]
    private var surServeur: Bool
    private var session: LanguageModelSession
    private var echanges: [(message: String, reponse: String)] = []

    init(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) {
        var siens: [any Tool] = outils.map { OutilOliveApple(name: $0.nom, description: $0.description, outil: $0) }
        if let ajout { siens.append(OutilAjoutApple(ajout: ajout)) }
        let serveur = ConversationApple.serveurPret()
        self.instructions = instructions
        self.outils = siens
        surServeur = serveur
        session = ConversationApple.seance(instructions: instructions, outils: siens, serveur: serveur)
    }

    private static func serveurPret() -> Bool {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) { return ServeurApple.capacites().texte }
        #endif
        return false
    }

    private static func seance(instructions: String, outils: [any Tool], serveur: Bool) -> LanguageModelSession {
        #if compiler(>=6.4)
        if serveur, #available(iOS 27.0, *) {
            return LanguageModelSession(model: PrivateCloudComputeLanguageModel(), tools: outils, instructions: instructions)
        }
        #endif
        return LanguageModelSession(model: SystemLanguageModel.default, tools: outils, instructions: instructions)
    }

    /// Une nouvelle séance, avec le fil des derniers échanges dans ses instructions.
    private func repartir(serveur: Bool) {
        let fil = echanges.suffix(3).map { "Elle ou lui : \($0.message)\nToi : \($0.reponse)" }.joined(separator: "\n")
        surServeur = serveur
        session = ConversationApple.seance(instructions: fil.isEmpty ? instructions : instructions + "\n\nVos derniers échanges :\n" + fil,
                                           outils: outils, serveur: serveur)
    }

    func repondre(_ message: String) async throws -> String { try await repondre(message, etat: "") }

    /// L'état de la journée part avec le message, sans rester dans le fil repris par une nouvelle séance.
    func repondre(_ message: String, etat: String) async throws -> String {
        do {
            return try await demander(message, etat: etat)
        } catch {
            let deborde = String(describing: error).contains("exceededContextWindowSize")
            if surServeur && !deborde && ServeurApple.repliUtile(error) {
                repartir(serveur: false)
            } else if deborde {
                repartir(serveur: surServeur)
            } else {
                throw ErreurMoteurLocal(MoteurApple.message(error))
            }
            do { return try await demander(message, etat: etat) } catch { throw ErreurMoteurLocal(MoteurApple.message(error)) }
        }
    }

    private func demander(_ message: String, etat: String) async throws -> String {
        let serveur = surServeur
        if serveur { ServeurApple.debutAppel() }
        do {
            let reponse = try await session.respond(to: etat.isEmpty ? message : etat + "\n\n" + message).content
            if serveur { ServeurApple.finAppel() }
            echanges.append((message, reponse))
            return reponse
        } catch {
            if serveur { ServeurApple.finAppel(raison: ServeurApple.raison(error)) }
            throw error
        }
    }
}
#endif
