import Foundation
import UIKit
import Capacitor
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif
#if canImport(IALocale)
import IALocale
#endif

/// Apple Intelligence, le modèle du téléphone (SystemLanguageModel) : hors
/// ligne, gratuit, rien ne sort de l'iPhone. Il remplace Gemini dans l'app.
/// - le texte (analyse d'un repas décrit, coach du jour) : iOS 26 et plus ;
/// - la photo jointe : iOS 27 (API compilée avec Swift 6.4 / Xcode 27).
/// Sur un iPhone sans Apple Intelligence, « etat » le dit et la page n'y
/// fait pas appel.
/// Le modèle des serveurs d'Apple (Private Cloud Compute) n'est pas utilisé :
/// sur iOS 27.2 et 27.2.1, une erreur du serveur ferme l'app
/// (assertion AppleGMSExecutor.publicError, impossible à intercepter).
public class IAApplePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "IAApplePlugin"
    public let jsName = "IAApple"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "etat", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "analyser", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "analyserRepas", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "choisir", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "etiquettes", returnType: CAPPluginReturnPromise)
    ]

    @objc func etat(_ call: CAPPluginCall) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            call.resolve(IAAppleTexte.etat())
            return
        }
        #endif
        call.resolve(["appareil": false, "vision": false, "serveur": false, "raison": "iOS 26 et Apple Intelligence nécessaires"])
    }

    /// Une réponse libre (coach du jour, bilan) à une consigne en texte.
    @objc func analyser(_ call: CAPPluginCall) {
        let consigne = call.getString("prompt") ?? ""
        let image = IAApplePlugin.imageDepuis(call.getString("image"))
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            Task {
                do {
                    let debut = Date()
                    let texte = try await IAAppleTexte.repondre(consigne: consigne, image: image)
                    call.resolve(["texte": texte, "ms": Int(Date().timeIntervalSince(debut) * 1000)])
                } catch {
                    call.reject(IAApplePlugin.message(error))
                }
            }
            return
        }
        #endif
        call.reject("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    /// Un repas (photo et / ou texte) : la liste des aliments, en JSON, par
    /// génération guidée (la structure est imposée au modèle, pas de texte
    /// à démêler).
    /// Ce que le détecteur d'images de l'iPhone (Vision, sur tous les iPhone,
    /// hors ligne) voit sur la photo : des étiquettes en anglais avec leur
    /// confiance (« salmon » 0,8…). Données ensuite à l'IA comme indices.
    @objc func etiquettes(_ call: CAPPluginCall) {
        guard let image = IAApplePlugin.imageDepuis(call.getString("image")) else { call.resolve(["etiquettes": []]); return }
        DispatchQueue.global(qos: .userInitiated).async {
            let requete = VNClassifyImageRequest()
            let gestion = VNImageRequestHandler(cgImage: image, options: [:])
            var liste: [[String: Any]] = []
            if (try? gestion.perform([requete])) != nil {
                liste = (requete.results ?? [])
                    .filter { $0.confidence >= 0.08 }
                    .sorted { $0.confidence > $1.confidence }
                    .prefix(20)
                    .map { ["nom": $0.identifier, "confiance": Double($0.confidence)] }
            }
            call.resolve(["etiquettes": liste])
        }
    }

    @objc func analyserRepas(_ call: CAPPluginCall) {
        let texte = call.getString("texte") ?? ""
        let connus = call.getString("connus") ?? ""
        let indices = call.getString("indices") ?? ""
        let image = IAApplePlugin.imageDepuis(call.getString("image"))
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            Task {
                do {
                    let debut = Date()
                    let json = try await IAAppleTexte.repas(texte: texte, image: image, connus: connus, indices: indices)
                    call.resolve(["json": json, "ms": Int(Date().timeIntervalSince(debut) * 1000)])
                } catch {
                    call.reject(IAApplePlugin.message(error))
                }
            }
            return
        }
        #endif
        call.reject("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    /// Pour chaque aliment reconnu, le numéro de l'entrée de la base qui lui
    /// correspond le mieux (0 : aucune). La consigne, avec les listes, vient
    /// de la page ; la réponse est imposée au modèle (génération guidée).
    @objc func choisir(_ call: CAPPluginCall) {
        let consigne = call.getString("consigne") ?? ""
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            Task {
                do {
                    let json = try await IAAppleTexte.choisir(consigne: consigne)
                    call.resolve(["json": json])
                } catch {
                    call.reject(IAApplePlugin.message(error))
                }
            }
            return
        }
        #endif
        call.reject("Apple Intelligence indisponible (iOS 26 nécessaire)")
    }

    static func imageDepuis(_ b64: String?) -> CGImage? {
        guard let b64 = b64, !b64.isEmpty, let donnees = Data(base64Encoded: b64), let ui = UIImage(data: donnees) else { return nil }
        return ui.cgImage
    }

    static func message(_ erreur: Error) -> String {
        let brut = String(describing: erreur)
        if brut.contains("exceededContextWindowSize") { return "Demande trop longue pour l'IA de l'iPhone." }
        if brut.contains("guardrailViolation") { return "L'IA de l'iPhone a refusé cette demande." }
        if brut.contains("unsupportedLanguageOrLocale") { return "Langue non prise en charge par l'IA de l'iPhone." }
        if brut.contains("assetsUnavailable") { return "Apple Intelligence se prépare encore sur cet iPhone : réessaie dans quelques minutes." }
        return brut
    }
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
enum IAAppleTexte {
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

    static func etat() -> [String: Any] {
        let modele = SystemLanguageModel.default
        var raison = ""
        switch modele.availability {
        case .available: break
        case .unavailable(.deviceNotEligible): raison = "Cet iPhone n'a pas Apple Intelligence (iPhone 15 Pro ou plus récent)"
        case .unavailable(.appleIntelligenceNotEnabled): raison = "Apple Intelligence est désactivée dans Réglages"
        case .unavailable(.modelNotReady): raison = "Apple Intelligence se télécharge encore"
        default: raison = "Apple Intelligence indisponible"
        }
        return [
            "appareil": modele.isAvailable,
            "vision": modele.isAvailable && IAAppleVision.disponible(),
            "serveur": false,
            "raison": raison
        ]
    }

    static func repondre(consigne: String, image: CGImage?) async throws -> String {
        #if compiler(>=6.4)
        if let image, #available(iOS 27.0, *) {
            return try await IAAppleVision.repondre(consigne: consigne, image: image)
        }
        #endif
        let session = LanguageModelSession(model: SystemLanguageModel.default)
        return try await session.respond(to: consigne).content
    }

    /// Les aliments de l'utilisateur : le modèle reprend leur nom exact quand il en reconnaît un.
    static func consignes(connus: String) -> String {
        connus.isEmpty ? consignesRepas : consignesRepas + " Aliments que l'utilisateur mange souvent : quand c'est le même aliment, reprends exactement son nom. " + String(connus.prefix(2500)) + "."
    }

    static func repas(texte: String, image: CGImage?, connus: String = "", indices: String = "") async throws -> String {
        var demande = texte.isEmpty
            ? "Analyse ce repas d'après la photo."
            : (image == nil ? "Repas décrit par l'utilisateur (pas de photo) : « \(texte) ». Liste chaque aliment et chaque boisson qu'il cite, sans en oublier ni en ajouter : un plat assemblé se décompose (sandwich, burger, wrap : le pain, puis chaque garniture et chaque sauce)."
               : "Analyse ce repas d'après la photo. L'utilisateur précise : « \(texte) ». Chaque aliment qu'il nomme doit figurer dans ta liste, en plus de ce que tu vois.")
        if image != nil && !indices.isEmpty {
            demande += " Indices d'un détecteur d'images (en anglais, il peut se tromper : garde seulement ce que tu vois vraiment sur la photo) : \(indices)."
        }
        var resultat: RepasIA
        #if compiler(>=6.4)
        if let image, #available(iOS 27.0, *) {
            resultat = try await IAAppleVision.repas(demande: demande, image: image, instructions: consignes(connus: connus))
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
        let session = LanguageModelSession(model: SystemLanguageModel.default)
        let resultat = try await session.respond(to: consigne, generating: ChoixIA.self).content
        let choix: [[String: Any]] = resultat.choix.map { ["aliment": $0.aliment, "entree": $0.entree] }
        let donnees = try JSONSerialization.data(withJSONObject: ["choix": choix])
        return String(data: donnees, encoding: .utf8) ?? "{}"
    }

    private static func repasTexte(demande: String, instructions: String) async throws -> RepasIA {
        let session = LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions)
        return try await session.respond(to: demande, generating: RepasIA.self).content
    }
}

/// La photo jointe au modèle : iOS 27 seulement (Attachment, capacité .vision).
enum IAAppleVision {
    static func disponible() -> Bool {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) { return SystemLanguageModel.default.capabilities.contains(.vision) }
        #endif
        return false
    }

    #if compiler(>=6.4)
    @available(iOS 27.0, *)
    static func repondre(consigne: String, image: CGImage) async throws -> String {
        let session = LanguageModelSession(model: SystemLanguageModel.default)
        return try await session.respond {
            consigne
            Attachment(image)
        }.content
    }

    @available(iOS 27.0, *)
    static func repas(demande: String, image: CGImage, instructions: String) async throws -> RepasIA {
        let session = LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions)
        return try await session.respond(generating: RepasIA.self) {
            demande
            Attachment(image)
        }.content
    }
    #endif
}
#endif

// MARK: - IA locale (Gemma 4 E2B par MLX)


/// L'IA locale (Gemma 4 E2B) vue de la page : son état, son téléchargement (3,6 Go,
/// une fois, avec sa progression), sa suppression, et une réponse à une consigne
/// (avec ou sans photo). Pour les iPhone sans Apple Intelligence.
public class IALocalePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "IALocalePlugin"
    public let jsName = "IALocale"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "etat", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "choisirModele", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "telecharger", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "supprimer", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "analyser", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "analyserJSON", returnType: CAPPluginReturnPromise)
    ]
    private var enCours = false
    private var progression = 0.0

    override public func load() {
        #if canImport(IALocale)
        // Mémoire basse : le modèle est déchargé, il sera rechargé à la demande.
        NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            IALocale.liberer()
        }
        // Les modèles retirés (Qwen) sont effacés du téléphone dès l'ouverture.
        DispatchQueue.global(qos: .utility).async { IALocale.effacerAncienModele() }
        #endif
    }

    @objc func etat(_ call: CAPPluginCall) {
        #if canImport(IALocale)
        let choisi = IALocale.choisi
        call.resolve([
            "compatible": IALocale.memoireSuffisante,
            "telecharge": IALocale.telecharge(choisi),
            "enCours": enCours,
            "progression": progression,
            "taille": choisi.taille,
            "modele": choisi.nom,
            "modeleId": choisi.id,
            "modeles": IALocale.modeles.map { m -> [String: Any] in
                ["id": m.id, "nom": m.nom, "taille": m.taille, "telecharge": IALocale.telecharge(m)]
            },
            "journal": IALocale.journal(),
            "raison": IALocale.memoireSuffisante ? "" : "Cet iPhone n'a pas assez de mémoire pour l'IA locale (6 Go nécessaires)."
        ])
        #else
        call.resolve(["compatible": false, "telecharge": false, "enCours": false, "progression": 0, "raison": "IA locale absente de cette version"])
        #endif
    }

    /// Le modèle utilisé (et téléchargé, supprimé) : « gemma » ou « qwen4b ».
    @objc func choisirModele(_ call: CAPPluginCall) {
        #if canImport(IALocale)
        if enCours { call.reject("Attends la fin du téléchargement en cours."); return }
        IALocale.choisir(call.getString("id") ?? "")
        progression = 0
        call.resolve(["modeleId": IALocale.choisi.id, "telecharge": IALocale.telecharge()])
        #else
        call.reject("IA locale absente de cette version")
        #endif
    }

    @objc func telecharger(_ call: CAPPluginCall) {
        #if canImport(IALocale)
        guard IALocale.memoireSuffisante else { call.reject("Cet iPhone n'a pas assez de mémoire pour l'IA locale (6 Go nécessaires)."); return }
        if enCours { call.resolve(["enCours": true]); return }
        enCours = true
        Task {
            do {
                try await IALocale.telecharger { valeur in
                    DispatchQueue.main.async {
                        // Au plus un évènement par pour cent.
                        if Int(valeur * 100) != Int(self.progression * 100) || valeur >= 1 {
                            self.progression = valeur
                            self.notifyListeners("progression", data: ["valeur": valeur])
                        }
                    }
                }
                DispatchQueue.main.async { self.enCours = false; call.resolve(["telecharge": true]) }
            } catch {
                DispatchQueue.main.async { self.enCours = false; call.reject("Téléchargement interrompu : \(error.localizedDescription)") }
            }
        }
        #else
        call.reject("IA locale absente de cette version")
        #endif
    }

    @objc func supprimer(_ call: CAPPluginCall) {
        #if canImport(IALocale)
        do { try IALocale.supprimer(); progression = 0; call.resolve() } catch { call.reject(error.localizedDescription) }
        #else
        call.resolve()
        #endif
    }

    /// Une réponse au format imposé par un schéma JSON (analyse d'un repas, choix des entrées).
    @objc func analyserJSON(_ call: CAPPluginCall) {
        let consigne = call.getString("prompt") ?? ""
        let schema = call.getString("schema") ?? "{}"
        let image = IAApplePlugin.imageDepuis(call.getString("image"))
        let maxTokens = call.getInt("maxTokens") ?? 900
        #if canImport(IALocale)
        Task {
            do {
                let debut = Date()
                let json = try await IALocale.repondreJSON(consigne: consigne, schema: schema, image: image, maxTokens: maxTokens)
                call.resolve(["json": json, "ms": Int(Date().timeIntervalSince(debut) * 1000)])
            } catch {
                call.reject(error.localizedDescription)
            }
        }
        #else
        call.reject("IA locale absente de cette version")
        #endif
    }

    @objc func analyser(_ call: CAPPluginCall) {
        let consigne = call.getString("prompt") ?? ""
        let image = IAApplePlugin.imageDepuis(call.getString("image"))
        let maxTokens = call.getInt("maxTokens") ?? 1200
        #if canImport(IALocale)
        Task {
            do {
                let debut = Date()
                let texte = try await IALocale.repondre(consigne: consigne, image: image, maxTokens: maxTokens)
                call.resolve(["texte": texte, "ms": Int(Date().timeIntervalSince(debut) * 1000)])
            } catch {
                call.reject(error.localizedDescription)
            }
        }
        #else
        call.reject("IA locale absente de cette version")
        #endif
    }
}
