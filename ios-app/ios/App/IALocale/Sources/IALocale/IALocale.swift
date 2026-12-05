import CoreImage
import Foundation
import MLX
import MLXLMCommon
import MLXVLM
import Tokenizers

/// L'IA locale : Qwen3-VL 2B Instruct (4 bits) tourne sur l'iPhone, sans
/// réseau une fois téléchargée. Pour les iPhone sans Apple Intelligence.
public enum IALocale {
    /// Le modèle, à une révision figée : les fichiers ne changent jamais sous l'app.
    public static let depot = "mlx-community/Qwen3-VL-2B-Instruct-4bit"
    public static let revision = "9c4f5209e57b31f4b9dfba735de3fb983739c9cc"
    public static let tailleApprox: Int64 = 1_800_000_000

    /// Dans « Application Support » (qu'iOS ne vide pas, contrairement aux
    /// caches), exclu de la sauvegarde iCloud.
    static var dossier: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IALocale/Qwen3-VL-2B-Instruct-4bit", isDirectory: true)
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
        Task { await Moteur.partage.liberer() }
        if FileManager.default.fileExists(atPath: dossier.path) { try FileManager.default.removeItem(at: dossier) }
    }

    // MARK: - Réponse

    /// Une réponse du modèle à une consigne, avec ou sans photo.
    public static func repondre(consigne: String, image: CGImage?, maxTokens: Int = 1200) async throws -> String {
        try await Moteur.partage.repondre(consigne: consigne, image: image, maxTokens: maxTokens)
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
        // Peu de cache GPU : la mémoire va au modèle et à la photo.
        MLX.Memory.cacheLimit = 64 * 1024 * 1024
        let configuration = ModelConfiguration(directory: IALocale.dossier, extraEOSTokens: ["<|im_end|>"])
        let c = try await VLMModelFactory.shared.loadContainer(
            from: SansTelechargement(), using: ChargeurTokenizer(), configuration: configuration)
        conteneur = c
        return c
    }

    func repondre(consigne: String, image: CGImage?, maxTokens: Int) async throws -> String {
        let modele = try await charger()
        let session = ChatSession(
            modele,
            generateParameters: GenerateParameters(maxTokens: maxTokens, temperature: 0.2),
            processing: .init(resize: CGSize(width: 768, height: 768)))
        let images = image.map { [UserInput.Image.ciImage(CIImage(cgImage: $0))] } ?? []
        return try await session.respond(to: consigne, images: images, videos: [], audios: [])
    }

    func liberer() {
        conteneur = nil
        MLX.Memory.clearCache()
    }
}
