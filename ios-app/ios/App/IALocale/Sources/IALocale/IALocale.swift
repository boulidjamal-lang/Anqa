import CoreImage
import Foundation
import MLX
import MLXNN
import MLXGuidedGeneration
import MLXLMCommon
import os
import MLXVLM
import Tokenizers

/// Un modèle de l'IA locale, à une révision figée : ses fichiers ne changent
/// jamais sous l'app.
public struct ModeleLocal: Sendable {
    public let id: String
    public let nom: String
    public let depot: String
    public let revision: String
    public let taille: Int64
    /// Les jetons de fin de tour en plus de celui du tokenizer.
    let finsDeTour: Set<String>
    var dossierNom: String { String(depot.split(separator: "/").last ?? "") }
}

/// L'IA locale : Gemma 4 E2B tourne sur l'iPhone, sans réseau une fois
/// téléchargé. Pour les iPhone sans Apple Intelligence. (Qwen3-VL 4B, essayé,
/// voyait moins bien et bouclait : retiré.)
///
/// C'est Gemma entraîné sur des photos de repas (voir ia-entrainement/). Au 4e
/// entraînement (+ 5 600 repas suisses, MyFoodRepo), sur les mêmes repas jamais vus :
/// erreur moyenne de 173 à 118 kcal, médiane de 89 à 50 kcal, 63 % des aliments
/// retrouvés au lieu de 36 %. Couches de langue en 6 bits (au lieu de 4 : la
/// compression lui faisait perdre 40 kcal), table par couche en 4 bits, sans la
/// partie audio : 1 757 tenseurs, et environ 0,6 Go de mémoire en plus une fois chargé.
public enum IALocale {
    public static let modeles: [ModeleLocal] = [
        ModeleLocal(id: "gemma", nom: "Gemma 4 E2B", depot: "Askesis/gemma-4-e2b-askesis-repas-4bit",
                    revision: "a8b1a5139413fb563aeef3d43d3d9456e6022f4b", taille: 3_541_825_436, finsDeTour: ["<turn|>"])
    ]
    static let cleChoix = "IALocale.modele"
    /// Le modèle choisi (Gemma par défaut).
    public static var choisi: ModeleLocal {
        let id = UserDefaults.standard.string(forKey: cleChoix)
        return modeles.first { $0.id == id } ?? modeles[0]
    }
    public static func choisir(_ id: String) {
        guard modeles.contains(where: { $0.id == id }), id != choisi.id else { return }
        UserDefaults.standard.set(id, forKey: cleChoix)
        noter("Modèle choisi : \(choisi.nom)")
        liberer()
    }
    /// Mémoire libre qu'il faut à l'app pour charger le modèle (3,5 Go) avec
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
    static var racine: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("IALocale", isDirectory: true)
    }
    static func versions(_ m: ModeleLocal) -> VersionsModele { VersionsModele(racine: racine, nom: m.dossierNom, revision: m.revision) }
    /// Les modèles essayés puis retirés (Qwen3-VL 2B et 4B) et le Gemma d'origine,
    /// remplacé par Gemma entraîné : effacés, leurs 1,8, 3,1 et 3,6 Go rendus.
    static var anciensModeles: [URL] {
        ["Qwen3-VL-2B-Instruct-4bit", "Qwen3-VL-4B-Instruct-4bit", "gemma-4-e2b-it-4bit"].map {
            racine.appendingPathComponent($0, isDirectory: true)
        }
    }
    /// Au lancement : les modèles retirés, les téléchargements abandonnés d'une
    /// ancienne version, et la version précédente une fois la nouvelle là.
    public static func effacerAncienModele() {
        let fm = FileManager.default
        for d in anciensModeles where fm.fileExists(atPath: d.path) { try? fm.removeItem(at: d) }
        for m in modeles { versions(m).menage() }
    }

    /// 6 Go de mémoire au moins (iPhone 12 Pro et suivants) : en dessous, le
    /// modèle et la photo ne tiennent pas.
    public static var memoireSuffisante: Bool { ProcessInfo.processInfo.physicalMemory >= 5_500_000_000 }
    /// Une version entière du modèle est sur l'iPhone : celle de l'app, ou une
    /// plus ancienne, qui répond en attendant la nouvelle.
    public static func telecharge(_ m: ModeleLocal = choisi) -> Bool { versions(m).actif != nil }
    /// La version de l'app est sur l'iPhone.
    public static func aJour(_ m: ModeleLocal = choisi) -> Bool { versions(m).aJour }

    // MARK: - Téléchargement

    struct FichierDepot: Decodable { let type: String; let path: String; let size: Int64? }

    /// Télécharge les fichiers du modèle (reprend ceux déjà là). `progression`
    /// reçoit une valeur de 0 à 1. La version précédente répond jusqu'au bout,
    /// si l'iPhone a la place des deux.
    public static func telecharger(_ m: ModeleLocal = choisi, progression: @escaping @Sendable (Double) -> Void) async throws {
        effacerAncienModele()
        let v = versions(m)
        if v.aJour { progression(1); return }
        try FileManager.default.createDirectory(at: racine, withIntermediateDirectories: true)
        let disque = try? racine.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        v.fairePlace(libre: max(disque?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(disque?.volumeAvailableCapacity ?? 0)), taille: m.taille)
        let rep = v.dossier, depot = m.depot, revision = m.revision
        try FileManager.default.createDirectory(at: rep, withIntermediateDirectories: true)
        var valeurs = URLResourceValues(); valeurs.isExcludedFromBackup = true
        var d = rep; try? d.setResourceValues(valeurs)

        let liste = URL(string: "https://huggingface.co/api/models/\(depot)/tree/\(revision)")!
        let (donnees, _) = try await URLSession.shared.data(from: liste)
        let fichiers = try JSONDecoder().decode([FichierDepot].self, from: donnees)
            .filter { $0.type == "file" && !["README.md", ".gitattributes"].contains($0.path) }
        let total = max(1, fichiers.reduce(Int64(0)) { $0 + ($1.size ?? 0) })
        var faits: Int64 = 0
        for f in fichiers {
            let cible = rep.appendingPathComponent(f.path)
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
        FileManager.default.createFile(atPath: v.marqueComplet.path, contents: Data())
        // La nouvelle version est entière : l'ancienne sort de la mémoire et du disque.
        await Moteur.partage.liberer()
        v.menage()
        noter("Nouvelle version prête : \(m.nom), \(m.revision.prefix(8))")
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

    public static func supprimer(_ m: ModeleLocal = choisi) throws {
        effacerAncienModele()
        Task { await Moteur.partage.liberer() }
        try versions(m).toutEffacer()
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
    /// guidée) : toujours un JSON valide, jamais de texte autour. Trop longue
    /// pour `maxTokens`, elle est coupée après son dernier élément entier.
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
    /// Le dossier de la version chargée.
    private var conteneurId: String?

    struct SansTelechargement: Downloader {
        func download(id: String, revision: String?, matching patterns: [String], useLatest: Bool,
                      progressHandler: @Sendable @escaping (Progress) -> Void) async throws -> URL {
            throw NSError(domain: "IALocale", code: 1, userInfo: [NSLocalizedDescriptionKey: "Modèle non téléchargé"])
        }
    }

    func charger() async throws -> ModelContainer {
        let m = IALocale.choisi
        // La version de l'app, sinon la précédente (la nouvelle n'est pas encore téléchargée).
        let actif = IALocale.versions(m).actif
        if let conteneur, conteneurId == actif?.lastPathComponent { return conteneur }
        if conteneur != nil { liberer() }
        guard let dossier = actif else {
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
        IALocale.noter("Chargement de \(m.nom)…")
        if m.id == "gemma" { Moteur.alleger(dossier) }
        let configuration = ModelConfiguration(directory: dossier, extraEOSTokens: m.finsDeTour)
        let c = try await VLMModelFactory.shared.loadContainer(
            from: SansTelechargement(), using: ChargeurTokenizer(), configuration: configuration)
        IALocale.noter("Modèle chargé")
        if m.id == "gemma" { await Moteur.laisserPLESurDisque(c, dossier: dossier) }
        conteneur = c
        conteneurId = dossier.lastPathComponent
        return c
    }

    /// Gemma : sa table par couche (PLE, 1,3 Go) reste sur le disque. Le
    /// modèle n'en lit que les lignes des jetons en cours ; la mémoire est rendue.
    static func laisserPLESurDisque(_ c: ModelContainer, dossier: URL) async {
        do {
            try await c.perform { context in
                let table = try TablePLESurDisque(dossier: dossier)
                try context.model.update(
                    modules: ModuleChildren.unflattened([("language_model.model.embed_tokens_per_layer", table as Module)]),
                    verify: .none)
            }
            MLX.Memory.clearCache()
            IALocale.noter("Table PLE laissée sur le disque")
        } catch {
            IALocale.noter("Table PLE gardée en mémoire : \(error.localizedDescription)")
        }
    }

    /// La photo lue en 280 morceaux d'image, le réglage d'origine de Gemma. Les
    /// plantages venaient de la longueur totale (texte et image) : au-delà
    /// d'environ 1 000 jetons, la lecture d'une photo fait tomber l'app (1 003
    /// passent, 1 080 et 1 103 tombent), quelle que soit la mémoire libre. La
    /// consigne est donc courte, et bornée plus bas. Si l'app tombe quand même
    /// pendant une lecture, elle repasse à 140 au lancement suivant.
    static let cleJetons = "IALocale.jetonsImage280", cleLecture = "IALocale.lectureEnCours"
    static let jetonsMaxAvecPhoto = 1000
    static var jetonsImage: Int {
        let v = UserDefaults.standard.integer(forKey: cleJetons)
        return v > 0 ? v : 280
    }
    /// Une photo est en cours de lecture : si l'app tombe, le drapeau reste levé.
    static func lecture(_ enCours: Bool) { UserDefaults.standard.set(enCours, forKey: cleLecture) }
    static func alleger(_ dossier: URL) {
        if UserDefaults.standard.bool(forKey: cleLecture) {
            lecture(false)
            if jetonsImage > 140 {
                IALocale.noter("L'app est tombée en lisant une photo à \(jetonsImage) : retour à 140")
                UserDefaults.standard.set(140, forKey: cleJetons)
            }
        }
        let budget = Self.jetonsImage
        let url = dossier.appendingPathComponent("processor_config.json")
        guard let data = try? Data(contentsOf: url),
              var json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        json["image_seq_length"] = budget
        json["max_soft_tokens"] = budget
        if var image = json["image_processor"] as? [String: Any] {
            image["image_seq_length"] = budget
            image["max_soft_tokens"] = budget
            json["image_processor"] = image
        }
        if let sortie = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted]) {
            try? sortie.write(to: url, options: .atomic)
            IALocale.noter("Photo lue en \(budget) morceaux d'image")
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

    /// La photo ramenée à 1024 px de côté au plus : le modèle la remet lui-même
    /// à sa taille (768 × 480 à 180 morceaux) ; plus petite, elle était agrandie, donc floue.
    static func reduire(_ image: CGImage, cote: Int = 1024) -> CGImage {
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
                                   processing: .init(resize: CGSize(width: 1024, height: 1024)))
            return try await modele.perform { context in
                Moteur.lecture(true)
                defer { Moteur.lecture(false) }
                IALocale.noter("Lecture de la photo par le modèle…")
                let preparee = try await context.processor.prepare(input: entree)
                let forme = preparee.image.map { "\($0.pixels.shape)" } ?? "aucune"
                IALocale.noter("Photo lue · \(preparee.text.tokens.size) jetons · image \(forme)")
                // Trop long : une erreur claire plutôt que l'app qui tombe.
                if preparee.text.tokens.size > Moteur.jetonsMaxAvecPhoto {
                    throw NSError(domain: "IALocale", code: 5, userInfo: [NSLocalizedDescriptionKey:
                        "Consigne trop longue pour l'IA locale avec une photo (\(preparee.text.tokens.size) jetons, \(Moteur.jetonsMaxAvecPhoto) au plus). Raccourcis ta description."])
                }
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
            if image != nil { Moteur.lecture(true) }
            defer { if image != nil { Moteur.lecture(false) } }
            let preparee = try await context.processor.prepare(input: entree)
            if image != nil && preparee.text.tokens.size > Moteur.jetonsMaxAvecPhoto {
                throw NSError(domain: "IALocale", code: 5, userInfo: [NSLocalizedDescriptionKey:
                    "Consigne trop longue pour l'IA locale avec une photo (\(preparee.text.tokens.size) jetons, \(Moteur.jetonsMaxAvecPhoto) au plus)."])
            }
            IALocale.noter("Génération…")
            var sortie = ""
            do {
                _ = try GuidedGenerationLoop.run(input: preparee, context: context, constraint: contrainte,
                                                 maxTokens: maxTokens, vocabSize: gt.vocabSize) { morceau in
                    sortie += morceau
                    return true
                }
            } catch let erreur where !(erreur is CancellationError) {
                // Une liste plus longue que la place : ce qui est entier est gardé, plutôt que de tout perdre.
                guard let refermee = JSONCoupe.refermer(sortie) else { throw erreur }
                IALocale.noter("Réponse coupée à \(sortie.count) caractères : sa partie entière est gardée")
                return refermee
            }
            return sortie
        }
    }

    func liberer() {
        conteneur = nil
        conteneurId = nil
        grammaire.tokenizer = nil
        MLX.Memory.clearCache()
    }
}

/// La table par couche de Gemma (PLE) lue sur le disque : 262 144 lignes de
/// 4,5 Ko (4 bits), dont seules celles des jetons en cours sont lues, puis
/// décodées comme le ferait QuantizedEmbedding.
final class TablePLESurDisque: Embedding, @unchecked Sendable {
    struct Morceau { let debut: UInt64; let octetsLigne: Int; let colonnes: Int; let type: DType }
    let fd: Int32
    let w: Morceau, s: Morceau, b: Morceau
    let lignes: Int, groupe: Int, bits: Int

    init(dossier: URL) throws {
        let echec = { (m: String) in NSError(domain: "IALocale", code: 10, userInfo: [NSLocalizedDescriptionKey: m]) }
        let nom = "language_model.model.embed_tokens_per_layer"
        // Le fichier qui contient la table, d'après l'index (sinon model.safetensors).
        var fichier = "model.safetensors"
        if let d = try? Data(contentsOf: dossier.appendingPathComponent("model.safetensors.index.json")),
           let index = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let carte = index["weight_map"] as? [String: String], let f = carte["\(nom).weight"] { fichier = f }
        let url = dossier.appendingPathComponent(fichier)
        let fd = open(url.path, O_RDONLY)
        guard fd >= 0 else { throw echec("Fichier du modèle illisible") }
        // L'en-tête safetensors : 8 octets de longueur, puis le JSON des tenseurs.
        var n: UInt64 = 0
        guard pread(fd, &n, 8, 0) == 8, n > 0, n < 50_000_000 else { close(fd); throw echec("En-tête illisible") }
        var entete = Data(count: Int(n))
        let lus = entete.withUnsafeMutableBytes { pread(fd, $0.baseAddress, Int(n), 8) }
        guard lus == Int(n), let json = try? JSONSerialization.jsonObject(with: entete) as? [String: Any] else { close(fd); throw echec("En-tête illisible") }
        func morceau(_ cle: String) throws -> (Morceau, Int) {
            guard let t = json["\(nom).\(cle)"] as? [String: Any], let forme = t["shape"] as? [Int], forme.count == 2,
                  let offs = t["data_offsets"] as? [Int], offs.count == 2, let type = t["dtype"] as? String
            else { throw echec("Table PLE absente (\(cle))") }
            let dtype: DType, taille: Int
            switch type {
            case "U32": dtype = .uint32; taille = 4
            case "BF16": dtype = .bfloat16; taille = 2
            case "F16": dtype = .float16; taille = 2
            case "F32": dtype = .float32; taille = 4
            default: throw echec("Type inattendu \(type)")
            }
            guard offs[1] - offs[0] == forme[0] * forme[1] * taille else { throw echec("Taille inattendue (\(cle))") }
            return (Morceau(debut: 8 + n + UInt64(offs[0]), octetsLigne: forme[1] * taille, colonnes: forme[1], type: dtype), forme[0])
        }
        do {
            let (w, lw) = try morceau("weight"), (s, ls) = try morceau("scales"), (b, lb) = try morceau("biases")
            guard lw == ls, ls == lb, w.type == .uint32 else { throw echec("Table PLE incohérente") }
            // Le format de quantification, d'après config.json (64 et 4 par défaut).
            var groupe = 64, bits = 4
            if let d = try? Data(contentsOf: dossier.appendingPathComponent("config.json")),
               let c = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let q = (c["quantization"] ?? c["quantization_config"]) as? [String: Any] {
                if let parCouche = q[nom] as? [String: Any] {
                    groupe = parCouche["group_size"] as? Int ?? groupe; bits = parCouche["bits"] as? Int ?? bits
                } else {
                    groupe = q["group_size"] as? Int ?? groupe; bits = q["bits"] as? Int ?? bits
                }
            }
            guard w.colonnes * 32 / bits == s.colonnes * groupe else { throw echec("Quantification inattendue") }
            self.fd = fd; self.w = w; self.s = s; self.b = b
            self.lignes = lw; self.groupe = groupe; self.bits = bits
        } catch { close(fd); throw error }
        super.init(weight: MLXArray.zeros([1, 1]))
    }

    deinit { close(fd) }

    private func lire(_ m: Morceau, _ ids: [Int32]) -> MLXArray {
        var donnees = Data(count: ids.count * m.octetsLigne)
        donnees.withUnsafeMutableBytes { tampon in
            guard let base = tampon.baseAddress else { return }
            for (i, id) in ids.enumerated() {
                let ligne = UInt64(max(0, min(Int(id), lignes - 1)))
                _ = pread(fd, base + i * m.octetsLigne, m.octetsLigne, off_t(m.debut + ligne * UInt64(m.octetsLigne)))
            }
        }
        return MLXArray(donnees, [ids.count, m.colonnes], dtype: m.type)
    }

    override func callAsFunction(_ x: MLXArray) -> MLXArray {
        let forme = x.shape
        let ids = x.flattened().asType(.int32).asArray(Int32.self)
        let sortie = dequantized(lire(w, ids), scales: lire(s, ids), biases: lire(b, ids), groupSize: groupe, bits: bits)
        return sortie.reshaped(forme + [-1])
    }
}
