import CoreImage
import Foundation
import MLX
import MLXGuidedGeneration
import MLXLMCommon
import os
import MLXVLM
import Tokenizers

/// L'IA locale : Gemma 4 E2B (4 bits) tourne sur l'iPhone, sans réseau une
/// fois téléchargée. Pour les iPhone sans Apple Intelligence.
public enum IALocale {
    /// Le modèle, à une révision figée : les fichiers ne changent jamais sous l'app.
    public static let depot = "mlx-community/gemma-4-e2b-it-4bit"
    public static let revision = "238767527555cb75a05732a84dff5d6ba0dd6809"
    public static let tailleApprox: Int64 = 3_600_000_000
    /// Mémoire libre qu'il faut à l'app pour charger le modèle (3,6 Go) avec
    /// de la marge pour la photo et la génération ; puis, modèle chargé, pour
    /// lancer une analyse.
    static let memoireNecessaire = 5_000_000_000
    static let memoireAnalyse = 800_000_000

    // MARK: - Journal

    /// Le journal de l'IA locale : chaque étape, avec la mémoire libre, écrite
    /// tout de suite sur le disque. Si iOS ferme l'app (mémoire), la dernière
    /// ligne dit où, et la page l'affiche au retour.
    static var fichierJournal: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("IALocale/journal.txt")
    }
    public static func noter(_ etape: String) {
        let libre = os_proc_available_memory()
        let heure = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withTime, .withColonSeparatorInTime])
        let ligne = "\(heure) · \(etape) · \(libre / 1_000_000) Mo libres"
        var lignes = journal()
        lignes.append(ligne)
        let texte = lignes.suffix(30).joined(separator: "\n")
        try? FileManager.default.createDirectory(at: fichierJournal.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? texte.data(using: .utf8)?.write(to: fichierJournal, options: .atomic)
    }
    public static func journal() -> [String] {
        guard let texte = try? String(contentsOf: fichierJournal, encoding: .utf8) else { return [] }
        return texte.split(separator: "\n").map(String.init)
    }

    /// Dans « Application Support » (qu'iOS ne vide pas, contrairement aux
    /// caches), exclu de la sauvegarde iCloud.
    static var dossier: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IALocale/gemma-4-e2b-it-4bit", isDirectory: true)
    }
    /// Le premier modèle essayé (Qwen3-VL 2B) : effacé, ses 1,8 Go rendus.
    static var ancienModele: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IALocale/Qwen3-VL-2B-Instruct-4bit", isDirectory: true)
    }
    static func effacerAncienModele() {
        if FileManager.default.fileExists(atPath: ancienModele.path) { try? FileManager.default.removeItem(at: ancienModele) }
    }
    static var marqueComplet: URL { dossier.appendingPathComponent(".complet-\(revision)") }

    /// 6 Go de mémoire au moins (iPhone 12 Pro et suivants) : en dessous, le
    /// modèle et la photo ne tiennent pas.
    public static var memoireSuffisante: Bool { ProcessInfo.processInfo.physicalMemory >= 5_500_000_000 }
    public static var telecharge: Bool { FileManager.default.fileExists(atPath: marqueComplet.path) }

    // MARK: - Téléchargement

    struct FichierDepot: Decodable { let type: String; let path: String; let size: Int64? }

    /// Télécharge les fichiers du modèle (reprend ceux déjà là). `progression`
    /// reçoit une valeur de 0 à 1.
    public static func telecharger(progression: @escaping @Sendable (Double) -> Void) async throws {
        effacerAncienModele()
        if telecharge { progression(1); return }
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        var valeurs = URLResourceValues(); valeurs.isExcludedFromBackup = true
        var d = dossier; try? d.setResourceValues(valeurs)

        let liste = URL(string: "https://huggingface.co/api/models/\(depot)/tree/\(revision)")!
        let (donnees, _) = try await URLSession.shared.data(from: liste)
        let fichiers = try JSONDecoder().decode([FichierDepot].self, from: donnees)
            .filter { $0.type == "file" && !["README.md", ".gitattributes"].contains($0.path) }
        let total = max(1, fichiers.reduce(Int64(0)) { $0 + ($1.size ?? 0) })
        var faits: Int64 = 0
        for f in fichiers {
            let cible = dossier.appendingPathComponent(f.path)
            if let taille = f.size, let attributs = try? FileManager.default.attributesOfItem(atPath: cible.path),
               (attributs[.size] as? NSNumber)?.int64Value == taille {
                faits += taille; progression(Double(faits) / Double(total)); continue
            }
            let url = URL(string: "https://huggingface.co/\(depot)/resolve/\(revision)/\(f.path)")!
            let debut = faits
            try await telechargerFichier(url, vers: cible) { ecrits in
                progression(min(1, Double(debut + ecrits) / Double(total)))
            }
            faits += f.size ?? 0
        }
        FileManager.default.createFile(atPath: marqueComplet.path, contents: Data())
        progression(1)
    }

    static func telechargerFichier(_ url: URL, vers cible: URL, ecrits: @escaping (Int64) -> Void) async throws {
        try FileManager.default.createDirectory(at: cible.deletingLastPathComponent(), withIntermediateDirectories: true)
        var suivi: NSKeyValueObservation?
        defer { suivi?.invalidate() }
        try await withCheckedThrowingContinuation { (fin: CheckedContinuation<Void, Error>) in
            let tache = URLSession.shared.downloadTask(with: url) { temporaire, reponse, erreur in
                if let erreur { fin.resume(throwing: erreur); return }
                guard let temporaire, let http = reponse as? HTTPURLResponse, http.statusCode == 200 else {
                    fin.resume(throwing: NSError(domain: "IALocale", code: (reponse as? HTTPURLResponse)?.statusCode ?? -1,
                        userInfo: [NSLocalizedDescriptionKey: "Téléchargement du modèle refusé"]))
                    return
                }
                do {
                    try? FileManager.default.removeItem(at: cible)
                    try FileManager.default.moveItem(at: temporaire, to: cible)
                    fin.resume()
                } catch { fin.resume(throwing: error) }
            }
            suivi = tache.progress.observe(\.completedUnitCount) { p, _ in ecrits(p.completedUnitCount) }
            tache.resume()
        }
    }

    public static func supprimer() throws {
        effacerAncienModele()
        Task { await Moteur.partage.liberer() }
        if FileManager.default.fileExists(atPath: dossier.path) { try FileManager.default.removeItem(at: dossier) }
    }

    // MARK: - Réponse

    /// Une réponse du modèle à une consigne, avec ou sans photo.
    public static func repondre(consigne: String, image: CGImage?, maxTokens: Int = 1200) async throws -> String {
        noter("Réponse demandée (texte libre\(image == nil ? "" : ", avec photo"))")
        do {
            let texte = try await Moteur.partage.repondre(consigne: consigne, image: image, maxTokens: maxTokens)
            noter("Terminé (\(texte.count) caractères)")
            return texte
        } catch { noter("Erreur : \(error.localizedDescription)"); throw error }
    }

    /// Une réponse dont la forme est imposée par un schéma JSON (génération
    /// guidée) : toujours un JSON valide, jamais de texte autour.
    public static func repondreJSON(consigne: String, schema: String, image: CGImage?, maxTokens: Int = 900) async throws -> String {
        noter("Analyse demandée (format imposé\(image == nil ? "" : ", avec photo"))")
        do {
            let json = try await Moteur.partage.repondreJSON(consigne: consigne, schema: schema, image: image, maxTokens: maxTokens)
            noter("Terminé (\(json.count) caractères)")
            return json
        } catch { noter("Erreur : \(error.localizedDescription)"); throw error }
    }

    /// Mémoire basse, ou plus d'usage : le modèle est déchargé (rechargé à la demande).
    public static func liberer() { Task { await Moteur.partage.liberer() } }
}

/// Le tokenizer du modèle (swift-transformers), adapté au protocole de MLX.
/// Écrit à la main plutôt que par les macros de MLXHuggingFace, qui ne se
/// compilent pas sur les Mac de GitHub.
struct ChargeurTokenizer: MLXLMCommon.TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        PontTokenizer(try await Tokenizers.AutoTokenizer.from(modelFolder: directory))
    }
}

struct PontTokenizer: MLXLMCommon.Tokenizer {
    private let amont: any Tokenizers.Tokenizer
    init(_ amont: any Tokenizers.Tokenizer) { self.amont = amont }

    func encode(text: String, addSpecialTokens: Bool) -> [Int] {
        amont.encode(text: text, addSpecialTokens: addSpecialTokens)
    }
    func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String {
        amont.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens)
    }
    func convertTokenToId(_ token: String) -> Int? { amont.convertTokenToId(token) }
    func convertIdToToken(_ id: Int) -> String? { amont.convertIdToToken(id) }
    var bosToken: String? { amont.bosToken }
    var eosToken: String? { amont.eosToken }
    var unknownToken: String? { amont.unknownToken }
    func applyChatTemplate(messages: [[String: any Sendable]], tools: [[String: any Sendable]]?,
                           additionalContext: [String: any Sendable]?) throws -> [Int] {
        do {
            return try amont.applyChatTemplate(messages: messages, tools: tools, additionalContext: additionalContext)
        } catch Tokenizers.TokenizerError.missingChatTemplate {
            throw MLXLMCommon.TokenizerError.missingChatTemplate
        }
    }
}

/// Le modèle chargé, une seule fois, et une seule réponse à la fois.
actor Moteur {
    static let partage = Moteur()
    private var conteneur: ModelContainer?

    struct SansTelechargement: Downloader {
        func download(id: String, revision: String?, matching patterns: [String], useLatest: Bool,
                      progressHandler: @Sendable @escaping (Progress) -> Void) async throws -> URL {
            throw NSError(domain: "IALocale", code: 1, userInfo: [NSLocalizedDescriptionKey: "Modèle non téléchargé"])
        }
    }

    func charger() async throws -> ModelContainer {
        if let conteneur { return conteneur }
        guard IALocale.telecharge else {
            throw NSError(domain: "IALocale", code: 2, userInfo: [NSLocalizedDescriptionKey: "Télécharge d'abord l'IA locale (Profil › Intelligence artificielle)."])
        }
        // Assez de mémoire libre ? Sinon iOS fermerait l'app en plein chargement.
        let libre = os_proc_available_memory()
        if libre > 0 && libre < IALocale.memoireNecessaire {
            throw NSError(domain: "IALocale", code: 3, userInfo: [NSLocalizedDescriptionKey:
                "Pas assez de mémoire libre pour l'IA locale (\(libre / 1_000_000) Mo). Ferme d'autres applis puis réessaie."])
        }
        // Peu de cache GPU : la mémoire va au modèle et à la photo.
        MLX.Memory.cacheLimit = 64 * 1024 * 1024
        IALocale.noter("Chargement du modèle…")
        Moteur.alleger()
        let configuration = ModelConfiguration(directory: IALocale.dossier, extraEOSTokens: ["<turn|>"])
        let c = try await VLMModelFactory.shared.loadContainer(
            from: SansTelechargement(), using: ChargeurTokenizer(), configuration: configuration)
        IALocale.noter("Modèle chargé")
        conteneur = c
        return c
    }

    /// Moins de morceaux d'image pour le modèle (140 au lieu de 280) :
    /// la photo est lue en plus petit, la mémoire tient.
    static let jetonsImage = 140
    static func alleger() {
        let url = IALocale.dossier.appendingPathComponent("processor_config.json")
        guard let data = try? Data(contentsOf: url),
              var json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        json["image_seq_length"] = jetonsImage
        json["max_soft_tokens"] = jetonsImage
        if var image = json["image_processor"] as? [String: Any] {
            image["image_seq_length"] = jetonsImage
            image["max_soft_tokens"] = jetonsImage
            json["image_processor"] = image
        }
        if let sortie = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted]) {
            try? sortie.write(to: url, options: .atomic)
            IALocale.noter("Photo limitée à \(jetonsImage) jetons")
        }
    }

    /// Modèle chargé : reste-t-il de quoi analyser ? Sinon il est déchargé et
    /// la page reçoit un message, plutôt qu'iOS ne ferme l'app.
    func verifierMarge() throws {
        let libre = os_proc_available_memory()
        if libre > 0 && libre < IALocale.memoireAnalyse {
            liberer()
            throw NSError(domain: "IALocale", code: 4, userInfo: [NSLocalizedDescriptionKey:
                "Mémoire trop juste pour analyser (\(libre / 1_000_000) Mo libres). Ferme d'autres applis puis réessaie."])
        }
    }

    /// La photo ramenée à 512 px de côté au plus, avant d'aller au modèle.
    static func reduire(_ image: CGImage, cote: Int = 512) -> CGImage {
        let k = min(1, Double(cote) / Double(max(image.width, image.height)))
        if k >= 1 { return image }
        let l = max(1, Int(Double(image.width) * k)), h = max(1, Int(Double(image.height) * k))
        guard let ctx = CGContext(data: nil, width: l, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return image }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: l, height: h))
        return ctx.makeImage() ?? image
    }

    func repondre(consigne: String, image: CGImage?, maxTokens: Int) async throws -> String {
        let modele = try await charger()
        try verifierMarge()
        if let image {
            // Avec une photo : chaque étape préparée ici et notée dans le journal,
            // pour savoir où ça casse si l'app tombe.
            let petite = Moteur.reduire(image)
            IALocale.noter("Photo réduite à \(petite.width)×\(petite.height)")
            let entree = UserInput(chat: [.user(consigne, images: [.ciImage(CIImage(cgImage: petite))])],
                                   processing: .init(resize: CGSize(width: 512, height: 512)))
            return try await modele.perform { context in
                IALocale.noter("Lecture de la photo par le modèle…")
                let preparee = try await context.processor.prepare(input: entree)
                let forme = preparee.image.map { "\($0.pixels.shape)" } ?? "aucune"
                IALocale.noter("Photo lue · \(preparee.text.tokens.size) jetons · image \(forme)")
                var sortie = ""
                var premier = true
                let flux = try generate(input: preparee, parameters: GenerateParameters(maxTokens: maxTokens, temperature: 0.2), context: context)
                for await evenement in flux {
                    if case .chunk(let morceau) = evenement {
                        if premier { IALocale.noter("Génération commencée"); premier = false }
                        sortie += morceau
                    }
                }
                return sortie
            }
        }
        let session = ChatSession(
            modele,
            generateParameters: GenerateParameters(maxTokens: maxTokens, temperature: 0.2),
            processing: .init(resize: CGSize(width: 768, height: 768)))
        let images = image.map { [UserInput.Image.ciImage(CIImage(cgImage: $0))] } ?? []
        return try await session.respond(to: consigne, images: images, videos: [], audios: [])
    }

    /// Le tokenizer de grammaire (vocabulaire du modèle) : construit une fois.
    final class Grammaire: @unchecked Sendable { var tokenizer: GrammarTokenizer? }
    private let grammaire = Grammaire()

    func repondreJSON(consigne: String, schema: String, image: CGImage?, maxTokens: Int) async throws -> String {
        let modele = try await charger()
        try verifierMarge()
        let images = image.map { [UserInput.Image.ciImage(CIImage(cgImage: $0))] } ?? []
        let entree = UserInput(chat: [.user(consigne, images: images)], processing: .init(resize: CGSize(width: 768, height: 768)))
        let grammaire = self.grammaire
        return try await modele.perform { context in
            let tokenizer = context.tokenizer
            let gt: GrammarTokenizer
            if let deja = grammaire.tokenizer { gt = deja } else {
                IALocale.noter("Préparation du format imposé…")
                let vocab = TokenizerVocabExtractor.extractForGrammar(from: tokenizer)
                gt = try GrammarTokenizer(vocab: vocab.vocab, vocabType: vocab.vocabType, eosTokenId: Int32(tokenizer.eosTokenId ?? 0))
                grammaire.tokenizer = gt
            }
            let contrainte = try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: tokenizer)
            IALocale.noter("Format prêt, lecture de la photo…")
            let preparee = try await context.processor.prepare(input: entree)
            IALocale.noter("Génération…")
            var sortie = ""
            _ = try GuidedGenerationLoop.run(input: preparee, context: context, constraint: contrainte,
                                             maxTokens: maxTokens, vocabSize: gt.vocabSize) { morceau in
                sortie += morceau
                return true
            }
            return sortie
        }
    }

    func liberer() {
        conteneur = nil
        grammaire.tokenizer = nil
        MLX.Memory.clearCache()
    }
}
