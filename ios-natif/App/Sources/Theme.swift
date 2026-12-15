import SwiftUI
import UIKit

/// Les couleurs de l'app : celles de l'appli web, en clair et en sombre.
enum Theme {
    private static func couleur(clair: UInt32, sombre: UInt32) -> Color {
        Color(uiColor: UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) })
    }

    static let accent = couleur(clair: 0x00703A, sombre: 0x14B566)
    static let proteines = couleur(clair: 0xC62828, sombre: 0xFF7070)
    static let glucides = couleur(clair: 0xA05A00, sombre: 0xFFB454)
    static let lipides = couleur(clair: 0x6D28D9, sombre: 0xA78BFA)
    static let alerte = couleur(clair: 0xB42318, sombre: 0xFF8A80)
    static let eau = couleur(clair: 0x0A6FB8, sombre: 0x5CC8FF)
    /// Le vert des pas : la chaussure qui verdit.
    static let pas = couleur(clair: 0x16A34A, sombre: 0x22C55E)
    /// L'intérieur de la chaussure (le col), sombre dans les deux thèmes.
    static let interieurChaussure = couleur(clair: 0x2B2F36, sombre: 0x48484A)
    static let carte = Color(uiColor: .secondarySystemGroupedBackground)
    static let fond = Color(uiColor: .systemGroupedBackground)
    /// Un champ de saisie posé sur le fond : blanc en clair, gris sombre en sombre (il doit se voir).
    static let champ = Color(uiColor: .secondarySystemGroupedBackground)
    /// Le texte posé SUR la couleur d'accent : blanc en clair, presque noir sur le vert vif du thème sombre.
    static let surAccent = couleur(clair: 0xFFFFFF, sombre: 0x04120A)
}

/// Le thème choisi dans Profil › Affichage (`choisirTheme`) : « clair », « sombre » ou « auto » (le réglage de l'iPhone), gardé
/// sur cet appareil. Il s'applique aux fenêtres de l'app : écrans, feuilles, alertes et claviers suivent.
enum ThemeChoisi {
    static let cle = "mc_theme"
    static let valeurs = ["clair", "sombre", "auto"]

    static func appliquer(_ choix: String) {
        let style: UIUserInterfaceStyle = choix == "clair" ? .light : choix == "sombre" ? .dark : .unspecified
        for scene in UIApplication.shared.connectedScenes {
            (scene as? UIWindowScene)?.windows.forEach { $0.overrideUserInterfaceStyle = style }
        }
    }
}

extension UIColor {
    convenience init(hexa: UInt32) {
        self.init(red: CGFloat((hexa >> 16) & 0xFF) / 255, green: CGFloat((hexa >> 8) & 0xFF) / 255, blue: CGFloat(hexa & 0xFF) / 255, alpha: 1)
    }
}

/// L'écran que la chaîne de compilation veut photographier (« repas », « ajout », « profil »…), ou rien.
private struct CleEcranDeDemonstration: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var ecranDeDemonstration: String? {
        get { self[CleEcranDeDemonstration.self] }
        set { self[CleEcranDeDemonstration.self] = newValue }
    }
}

extension View {
    /// Un champ de saisie de l'écran de connexion.
    func champDeSaisie() -> some View {
        self.padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Theme.champ, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
