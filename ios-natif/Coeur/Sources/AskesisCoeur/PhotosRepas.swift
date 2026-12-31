import Foundation

/// La photo d'un repas analysé par l'IA, en vignette (480 px, JPEG), gardée sur cet iPhone seulement — les 40 dernières
/// (`garderPhotoRepas`, `photoRepas`) : elle coiffe la carte du repas.
extension Application {
    /// Combien de vignettes on garde.
    static let photosGardees = 40

    private var dossierPhotos: URL? { dossierDuCompte?.appendingPathComponent("photos-repas", isDirectory: true) }
    private var fichierIndexPhotos: URL? { dossierPhotos?.appendingPathComponent("index.json") }

    private static func clePhoto(_ jour: String, _ repas: String) -> String { jour + "_" + repas }

    /// L'ordre dans lequel les vignettes ont été gardées, la plus ancienne d'abord.
    private func ordrePhotos() -> [String] {
        guard let f = fichierIndexPhotos, let d = try? Data(contentsOf: f), let v = try? JSONValeur(donnees: d), let l = v.liste else { return [] }
        return l.compactMap(\.texte)
    }

    /// La vignette d'un repas, si l'analyse en a gardé une.
    public func photoRepas(jour: String, repas: String) -> Data? {
        let cle = Application.clePhoto(jour, repas)
        if let d = cachePhotosRepas[cle] { return d }
        guard let dossier = dossierPhotos, let d = try? Data(contentsOf: dossier.appendingPathComponent(cle + ".jpg")) else { return nil }
        cachePhotosRepas[cle] = d
        return d
    }

    /// Garde la vignette d'un repas (la précédente du même repas est remplacée) ; au-delà de 40, les plus anciennes partent.
    public func garderPhotoRepas(_ jpeg: Data, jour: String, repas: String) {
        guard !jpeg.isEmpty, let dossier = dossierPhotos, let index = fichierIndexPhotos else { return }
        let cle = Application.clePhoto(jour, repas)
        let fm = FileManager.default
        try? fm.createDirectory(at: dossier, withIntermediateDirectories: true)
        guard (try? jpeg.write(to: dossier.appendingPathComponent(cle + ".jpg"), options: .atomic)) != nil else { return }
        var ordre = ordrePhotos().filter { $0 != cle }
        ordre.append(cle)
        for ancienne in ordre.prefix(Swift.max(0, ordre.count - Application.photosGardees)) {
            try? fm.removeItem(at: dossier.appendingPathComponent(ancienne + ".jpg"))
            cachePhotosRepas[ancienne] = nil
        }
        ordre = Array(ordre.suffix(Application.photosGardees))
        try? Data(JSONValeur.liste(ordre.map { .texte($0) }).json.utf8).write(to: index, options: .atomic)
        cachePhotosRepas[cle] = jpeg
        version += 1
    }
}
