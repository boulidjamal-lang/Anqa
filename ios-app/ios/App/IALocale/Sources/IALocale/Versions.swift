import Foundation

/// Les versions d'un modèle gardées sur l'iPhone, un dossier par révision. Une version plus ancienne, complète, répond
/// encore tant que la nouvelle n'est pas téléchargée en entier ; ensuite elle s'efface. (Jusqu'au 4e entraînement de
/// Gemma, un seul dossier servait à toutes, au nom du dépôt : la nouvelle version laissait l'app sans IA.)
struct VersionsModele {
    /// Le dossier de l'IA locale, commun à tous les modèles.
    let racine: URL
    /// Le nom du dépôt.
    let nom: String
    let revision: String

    /// Le fichier posé quand tous les autres sont là, suivi de la révision.
    static let marque = ".complet-"

    /// Le dossier de la version de l'app.
    var dossier: URL { racine.appendingPathComponent("\(nom)-\(revision.prefix(8))", isDirectory: true) }
    var marqueComplet: URL { dossier.appendingPathComponent(Self.marque + revision) }
    /// La version de l'app est là, en entier.
    var aJour: Bool { FileManager.default.fileExists(atPath: marqueComplet.path) }

    /// Les dossiers des autres versions, entières ou non.
    var autres: [URL] {
        let noms = (try? FileManager.default.contentsOfDirectory(atPath: racine.path)) ?? []
        return noms.filter { ($0 == nom || $0.hasPrefix(nom + "-")) && $0 != dossier.lastPathComponent }.sorted()
            .map { racine.appendingPathComponent($0, isDirectory: true) }
    }
    static func complete(_ dossier: URL) -> Bool {
        ((try? FileManager.default.contentsOfDirectory(atPath: dossier.path)) ?? []).contains { $0.hasPrefix(marque) }
    }
    /// Une version plus ancienne, entière.
    var precedente: URL? { autres.first(where: Self.complete) }
    /// Le dossier qui répond : la version de l'app, sinon la précédente.
    var actif: URL? { aJour ? dossier : precedente }

    /// Rend la place de ce qui ne sert plus : les téléchargements abandonnés d'une autre version ; et, la version de
    /// l'app une fois là, toutes les autres.
    func menage() {
        let fini = aJour
        for d in autres where fini || !Self.complete(d) { try? FileManager.default.removeItem(at: d) }
    }
    /// Avant de télécharger `taille` octets : la version précédente reste si les deux tiennent (avec 1 Go de marge),
    /// sinon elle laisse la place.
    func fairePlace(libre: Int64, taille: Int64) {
        guard libre < taille + 1_000_000_000 else { return }
        for d in autres { try? FileManager.default.removeItem(at: d) }
    }
    func toutEffacer() throws {
        for d in autres + [dossier] where FileManager.default.fileExists(atPath: d.path) { try FileManager.default.removeItem(at: d) }
    }
}
