import Foundation
#if canImport(Security)
import Security

/// La session du compte, gardée dans le trousseau de l'appareil.
///
/// Les jetons d'un compte ne vont pas dans un fichier : le trousseau les chiffre avec le code de l'appareil.
/// - Ils restent sur CET appareil (ni sauvegarde iCloud, ni transfert vers un nouveau téléphone) : sur un autre
///   appareil, on se reconnecte.
/// - Ils se lisent téléphone verrouillé, une fois qu'il a été déverrouillé depuis son allumage : une synchronisation
///   en arrière-plan en a besoin.
public struct TrousseauSession: GardeSession {
    public let service: String
    public let compte: String

    public init(service: String = "app.askesis.session", compte: String = "session") {
        self.service = service
        self.compte = compte
    }

    private var cle: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: compte]
    }

    public func lire() -> JSONValeur? {
        var demande = cle
        demande[kSecReturnData] = true
        demande[kSecMatchLimit] = kSecMatchLimitOne
        var rendu: CFTypeRef?
        guard SecItemCopyMatching(demande as CFDictionary, &rendu) == errSecSuccess, let donnees = rendu as? Data else { return nil }
        return try? JSONValeur(donnees: donnees)
    }

    public func ecrire(_ session: JSONValeur?) {
        _ = poser(session)
    }

    /// Garde la session (ou l'oublie) et rend le statut du trousseau. La session en place est remplacée sur place :
    /// à aucun moment le trousseau n'est vide entre l'ancienne et la nouvelle.
    @discardableResult
    func poser(_ session: JSONValeur?) -> OSStatus {
        guard let s = session else {
            let statut = SecItemDelete(cle as CFDictionary)
            return statut == errSecItemNotFound ? errSecSuccess : statut
        }
        let donnees = Data(s.json.utf8)
        let statut = SecItemUpdate(cle as CFDictionary, [kSecValueData: donnees] as CFDictionary)
        guard statut == errSecItemNotFound else { return statut }
        var neuve = cle
        neuve[kSecValueData] = donnees
        neuve[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(neuve as CFDictionary, nil)
    }
}
#endif
