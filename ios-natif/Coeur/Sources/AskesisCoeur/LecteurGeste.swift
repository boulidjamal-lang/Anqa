import Foundation
import Gestes

/// Un geste dessiné à l'encre, animé (`<exercice>.geste`) : l'aller du mouvement, de la fin du geste à son début, sans fond. Il se lit
/// image par image, dans l'ordre ; l'app le rejoue dans un sens puis dans l'autre. Le fichier porte aussi la petite image des listes.
/// Le format et la lecture (AV1, par dav1d) sont dans la cible C `Gestes` ; les fichiers sont faits par `ia-entrainement/videos`.
public final class LecteurGeste {
    /// Ce que le fichier contient, sans rien décoder.
    public struct Entete: Equatable {
        public let largeur, hauteur: Int
        /// Le nombre d'images de l'aller, et combien il en passe par seconde.
        public let images, cadence: Int
        /// Un tour complet qui recommence (le pédalage), rangé dans l'ordre ; sinon l'aller d'un mouvement, de sa fin à son début.
        public let tour: Bool
        /// Le côté de la petite image des listes (0 : il n'y en a pas).
        public let vignette: Int

        public init?(_ octets: Data) {
            var e = GesteEntete()
            guard octets.withUnsafeBytes({ geste_entete($0.bindMemory(to: UInt8.self).baseAddress, $0.count, &e) }) == 0 else { return nil }
            (largeur, hauteur, images, cadence, tour, vignette) = (Int(e.largeur), Int(e.hauteur), Int(e.images), Int(e.cadence), e.tour == 1, Int(e.vignette))
        }
    }

    public let entete: Entete
    /// La taille des images que ce lecteur rend.
    public let largeur, hauteur: Int
    /// Une ligne, puis une image entière, en octets (BVRA, 8 bits, prémultiplié).
    public var ligne: Int { largeur * 4 }
    public var taille: Int { ligne * hauteur }
    private let octets: NSData          // dav1d lit dedans tant que le lecteur vit
    private let lecteur: OpaquePointer

    /// Rend `nil` si le fichier est abîmé. `vignette` : la petite image des listes au lieu du geste.
    public init?(_ donnees: Data, vignette: Bool = false) {
        guard let entete = Entete(donnees) else { return nil }
        let octets = donnees as NSData
        guard let lecteur = geste_ouvrir(octets.bytes.assumingMemoryBound(to: UInt8.self), octets.length, vignette ? 1 : 0) else { return nil }
        (self.entete, self.octets, self.lecteur) = (entete, octets, lecteur)
        (largeur, hauteur) = vignette ? (entete.vignette, entete.vignette) : (entete.largeur, entete.hauteur)
    }

    deinit { geste_fermer(lecteur) }

    /// Écrit l'image suivante (`taille` octets) ; faux quand il n'y en a plus, ou que le fichier est abîmé.
    public func suivante(_ sortie: UnsafeMutableRawPointer) -> Bool {
        geste_suivante(lecteur, sortie.assumingMemoryBound(to: UInt8.self), ligne) == 1
    }

    /// L'ordre où l'app montre les images : la fin du geste tenue un instant, le retour, le début tenu un instant, et l'aller ; en boucle.
    /// Un tour complet se joue toujours dans le même sens, sans arrêt.
    public static func boucle(_ images: Int, tour: Bool = false, tenue: Int = 2) -> [Int] {
        guard images > 1, !tour else { return Array(0..<max(0, images)) }
        return Array(repeating: 0, count: tenue) + Array(0..<images) + Array(repeating: images - 1, count: tenue) + Array((1..<(images - 1)).reversed())
    }
}
