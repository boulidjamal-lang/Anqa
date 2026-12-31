import Foundation

/// La place de chaque carte sur l'écran du jour : repas repliés, tout tient entre l'en-tête et la barre, sans défiler. Les cartes qui
/// portent du texte (la semaine, le résumé, Hector) prennent la hauteur qu'il leur faut ; les écarts et les tuiles des pas et de l'eau
/// se partagent le reste, de l'iPhone le plus court au plus grand.
public struct DispositionJour: Equatable, Sendable {
    /// L'écart entre deux cartes.
    public let ecart: Double
    /// La hauteur des tuiles des pas et de l'eau.
    public let tuile: Double
    /// « Tes repas du jour » et son compte au-dessus des ronds : sur un petit iPhone, la place va aux repas eux-mêmes.
    public let titreDesRepas: Bool
    /// Rien à faire défiler.
    public let tient: Bool

    static let ecarts = 7.0...24.0
    static let tuiles = 94.0...126.0
    /// La carte des repas, son ombre comprise, avec et sans son titre.
    static let repas = 154.0, repasSansTitre = 120.0
    /// L'ombre pleine sous les tuiles.
    static let ombre = 4.0

    /// `place` : la hauteur libre entre l'en-tête et la barre. `cartes` : la hauteur de chacune de celles qui portent du texte.
    public init(place: Double, cartes: [Double]) {
        let nombre = Double(cartes.count + 1)
        let fixe = cartes.reduce(0, +) + Self.ombre + Self.tuiles.lowerBound + nombre * Self.ecarts.lowerBound
        titreDesRepas = place >= fixe + Self.repas
        var reste = place - fixe - (titreDesRepas ? Self.repas : Self.repasSansTitre)
        tient = reste >= 0
        reste = max(0, reste)
        var e = Self.ecarts.lowerBound, t = Self.tuiles.lowerBound
        // D'abord des écarts et des tuiles à l'aise, puis un peu plus grands, puis de l'air.
        for (ecartVoulu, tuileVoulue) in [(12, 110), (16, Self.tuiles.upperBound), (Self.ecarts.upperBound, Self.tuiles.upperBound)] {
            let aux = min(reste, (ecartVoulu - e) * nombre)
            e += aux / nombre
            reste -= aux
            let elles = min(reste, tuileVoulue - t)
            t += elles
            reste -= elles
        }
        ecart = e
        tuile = t
    }
}
