import Foundation
import UIKit
import Capacitor
#if canImport(FoundationModels)
import FoundationModels
#endif

/// ESSAI : analyse d'un repas par Apple Intelligence, pour la comparer à Gemini
/// (bouton « Comparer » de l'analyse IA). Deux modèles d'Apple :
/// - « appareil » : le modèle du téléphone (SystemLanguageModel), hors ligne ;
/// - « serveur » : le modèle des serveurs privés d'Apple (Private Cloud Compute).
/// La photo leur est jointe comme image (API d'iOS 27, Swift 6.4 / Xcode 27). Compilé avec un SDK plus
/// ancien, ou sur un iPhone sans Apple Intelligence, le module répond « indisponible »
/// et l'appli ne montre pas le bouton.
public class IAApplePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "IAApplePlugin"
    public let jsName = "IAApple"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "etat", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "analyser", returnType: CAPPluginReturnPromise)
    ]

    @objc func etat(_ call: CAPPluginCall) {
        #if compiler(>=6.4) && canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            call.resolve(IAAppleModeles.etat())
            return
        }
        #endif
        call.resolve(["appareil": false, "serveur": false, "raison": "iOS 27 et Apple Intelligence nécessaires"])
    }

    @objc func analyser(_ call: CAPPluginCall) {
        let consigne = call.getString("prompt") ?? ""
        let modele = call.getString("modele") ?? "appareil"
        if modele == "serveur", let raison = IAAppleBeta.serveurBloque() {
            call.reject(raison)
            return
        }
        var image: CGImage?
        if let b64 = call.getString("image"), !b64.isEmpty, let donnees = Data(base64Encoded: b64), let ui = UIImage(data: donnees) {
            image = ui.cgImage
        }
        #if compiler(>=6.4) && canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            Task {
                do {
                    let debut = Date()
                    let texte = try await IAAppleModeles.repondre(consigne: consigne, image: image, serveur: modele == "serveur")
                    call.resolve(["texte": texte, "ms": Int(Date().timeIntervalSince(debut) * 1000)])
                } catch {
                    call.reject(String(describing: error))
                }
            }
            return
        }
        #endif
        call.reject("Apple Intelligence indisponible (iOS 27 nécessaire)")
    }
}

/// Modèle serveur d'Apple (Private Cloud Compute) coupé : quand le serveur renvoie une erreur,
/// FoundationModels s'arrête lui-même sur une assertion (AppleGMSExecutor.publicError) et ferme l'app.
/// Vu sur iOS 27.2 (24B5084k, build 118) puis sur iOS 27.2.1 (24B156) : rien ne peut l'intercepter
/// depuis l'app. Le modèle de l'iPhone reste.
enum IAAppleBeta {
    static func serveurBloque() -> String? {
        "Modèle serveur d'Apple coupé : sur cette version d'iOS, une erreur du serveur ferme l'app"
    }
}

#if compiler(>=6.4) && canImport(FoundationModels)
@available(iOS 27.0, *)
enum IAAppleModeles {
    static func etat() -> [String: Any] {
        let appareil = SystemLanguageModel.default
        let serveur = PrivateCloudComputeLanguageModel()
        return [
            "appareil": appareil.isAvailable && appareil.capabilities.contains(.vision),
            "serveur": IAAppleBeta.serveurBloque() == nil && serveur.isAvailable && serveur.capabilities.contains(.vision),
            "raisonServeur": IAAppleBeta.serveurBloque() ?? "",
            "appareilDispo": appareil.isAvailable,
            "serveurDispo": serveur.isAvailable
        ]
    }

    static func repondre(consigne: String, image: CGImage?, serveur: Bool) async throws -> String {
        let session: LanguageModelSession = serveur
            ? LanguageModelSession(model: PrivateCloudComputeLanguageModel())
            : LanguageModelSession(model: SystemLanguageModel.default)
        let reponse: LanguageModelSession.Response<String>
        if let image {
            reponse = try await session.respond {
                consigne
                Attachment(image)
            }
        } else {
            reponse = try await session.respond(to: consigne)
        }
        return reponse.content
    }
}
#endif
