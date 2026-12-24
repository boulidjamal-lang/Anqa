import Foundation

/// Un exercice qu'on déplace au doigt (appui long, puis glisser), sans son dessin : la liste compacte posée sous le doigt,
/// la place où il tomberait si on lâchait, les voisins qui s'écartent, la liste qui défile quand le doigt est au bord.
/// Même geste que l'appli web (`initReordre`). Toutes les hauteurs sont celles de l'écran, de haut en bas.
public struct Reordonnancement: Equatable, Sendable {
    /// Une ligne et l'écart jusqu'à la suivante.
    public let hauteur: Double
    public let ecart: Double
    public let nombre: Int
    /// La place de départ de l'exercice tenu.
    public let origine: Int
    /// La partie visible de l'écran : au bord, la liste défile.
    public let zone: ClosedRange<Double>
    /// Le haut de la première ligne.
    public private(set) var haut: Double
    public private(set) var doigt: Double
    private let doigtDepart: Double

    public var pas: Double { hauteur + ecart }

    /// La liste se pose de façon que l'exercice tenu soit sous le doigt.
    public init?(nombre: Int, origine: Int, doigt: Double, zone: ClosedRange<Double>, hauteur: Double = 60, ecart: Double = 10) {
        guard nombre > 1, (0..<nombre).contains(origine) else { return nil }
        self.nombre = nombre
        self.origine = origine
        self.zone = zone
        self.hauteur = hauteur
        self.ecart = ecart
        self.doigt = doigt
        doigtDepart = doigt
        haut = doigt - Double(origine) * (hauteur + ecart) - hauteur / 2
    }

    public mutating func suivre(_ y: Double) { doigt = y }

    /// La place où l'exercice tomberait maintenant.
    public var cible: Int { min(max(0, Int(((doigt - haut + ecart / 2) / pas).rounded(.down))), nombre - 1) }

    /// De combien une ligne s'écarte de sa place : celle qu'on tient suit le doigt, celles qu'elle dépasse lui laissent la leur.
    public func decalage(_ rang: Int) -> Double {
        if rang == origine { return min(max(doigt, haut + hauteur / 2), haut + Double(nombre - 1) * pas + hauteur / 2) - (haut + Double(origine) * pas + hauteur / 2) }
        if origine < cible && rang > origine && rang <= cible { return -pas }
        if origine > cible && rang >= cible && rang < origine { return pas }
        return 0
    }

    /// Le temps passe avec le doigt près d'un bord : la liste défile, d'autant plus vite qu'il en est proche — seulement du
    /// côté où il est allé, et tant qu'il reste des lignes à voir.
    public mutating func defiler(secondes: Double) {
        let bord = 90.0, vitesse = 700.0
        if doigt < zone.lowerBound + bord && doigt < doigtDepart - 12 {
            let limite = max(haut, zone.lowerBound + 8)
            haut = min(limite, haut + min(1, (zone.lowerBound + bord - doigt) / bord) * vitesse * secondes)
        } else if doigt > zone.upperBound - bord && doigt > doigtDepart + 12 {
            let limite = min(haut, zone.upperBound - 8 - (Double(nombre) * pas - ecart))
            haut = max(limite, haut - min(1, (doigt - (zone.upperBound - bord)) / bord) * vitesse * secondes)
        }
    }
}
