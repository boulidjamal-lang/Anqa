import SwiftUI
import UIKit

/// Les couleurs de l'app, en clair et en sombre : le style « Olive » (fond crème, encre violette, corail, pastels).
enum Theme {
    static func couleur(clair: UInt32, sombre: UInt32) -> Color {
        Color(uiColor: UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) })
    }

    /// Le corail d'Olive pour le texte, les icônes et la teinte des commandes (4,7:1 sur blanc).
    static let accent = couleur(clair: 0xCC4522, sombre: 0xFF8A6B)
    /// Le corail vif des gros boutons, et son ombre portée en bas.
    static let corail = couleur(clair: 0xF2603C, sombre: 0xFF7A59)
    static let corailOmbre = couleur(clair: 0xC9472A, sombre: 0xA8402A)
    /// L'encre (titres) et le gris violet (textes secondaires).
    static let encre = couleur(clair: 0x2B2340, sombre: 0xF4EFFA)
    static let gris = couleur(clair: 0x7A7190, sombre: 0xA9A1BC)
    static let proteines = couleur(clair: 0xC62828, sombre: 0xFF7070)
    static let glucides = couleur(clair: 0xA05A00, sombre: 0xFFB454)
    static let lipides = couleur(clair: 0x6D28D9, sombre: 0xA78BFA)
    static let alerte = couleur(clair: 0xB42318, sombre: 0xFF8A80)
    static let eau = couleur(clair: 0x0A6FB8, sombre: 0x5CC8FF)
    /// Le vert des pas : la chaussure qui verdit.
    static let pas = couleur(clair: 0x16A34A, sombre: 0x22C55E)
    /// Les cartes : blanches sur le fond crème (les lignes des listes ont la même couleur).
    static let carte = Color(uiColor: .secondarySystemGroupedBackground)
    /// L'ombre pleine sous les cartes et les tuiles (le relief d'Olive).
    static let ombreCarte = couleur(clair: 0xF0E4D8, sombre: 0x060508)
    static let fond = couleur(clair: 0xFFF6EE, sombre: 0x0F0D13)
    /// Le creux crème posé dans une carte ou sur le fond : pastilles, cases, pistes des anneaux et des barres.
    static let creux = couleur(clair: 0xF4E8DC, sombre: 0x2A2433)
    /// Un champ de saisie posé sur le fond : blanc en clair, gris sombre en sombre (il doit se voir).
    static let champ = Color(uiColor: .secondarySystemGroupedBackground)
    /// Le texte posé SUR la couleur d'accent : blanc en clair, presque noir sur le corail clair du thème sombre.
    static let surAccent = couleur(clair: 0xFFFFFF, sombre: 0x2B0E06)
}

/// Les cinq pastels d'Olive : le fond d'une tuile, son ombre, sa couleur vive (icône, barre) et son texte foncé.
struct Pastel {
    let fond: Color
    let ombre: Color
    let fort: Color
    let texte: Color

    private static func p(_ fond: (UInt32, UInt32), _ ombre: (UInt32, UInt32), _ fort: (UInt32, UInt32), _ texte: (UInt32, UInt32)) -> Pastel {
        Pastel(fond: Theme.couleur(clair: fond.0, sombre: fond.1), ombre: Theme.couleur(clair: ombre.0, sombre: ombre.1),
               fort: Theme.couleur(clair: fort.0, sombre: fort.1), texte: Theme.couleur(clair: texte.0, sombre: texte.1))
    }

    static let peche = p((0xFFDCD2, 0x3B2520), (0xF5C1B3, 0x1E1310), (0xFF7A59, 0xFF8A6B), (0x8A3A26, 0xFFC2B2))
    static let lavande = p((0xE5DDFF, 0x2A2446), (0xCFC3F7, 0x16122A), (0x8D6CF5, 0xB7A3FF), (0x5B3FC4, 0xD3C7FF))
    static let menthe = p((0xD3F3E1, 0x16342A), (0xB3E3C7, 0x0B1C16), (0x3DBE7A, 0x5FD99A), (0x1E7A4C, 0x9BE8C0))
    static let ciel = p((0xD6EEFF, 0x172B3D), (0xB9DDF7, 0x0B1724), (0x3AA0F0, 0x6CC0FF), (0x1F5F8F, 0xA8D8FF))
    static let beurre = p((0xFFE9A8, 0x3A3116), (0xF2D47E, 0x1E190A), (0xF4B63F, 0xFFD36B), (0x6B5A1E, 0xFFE08A))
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
            .frame(minHeight: 54)
            .carteOlive(18, fond: Theme.champ)
    }
}

/// Ferme le clavier, quel que soit le champ qui l'a ouvert.
@MainActor
func fermerLeClavier() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// Attend que les feuilles ouvertes par-dessus l'app aient fini de se refermer : iOS n'en montre pas une nouvelle avant, et
/// l'action semblerait sans effet. Rend la main tout de suite quand rien n'est ouvert ; jamais plus de trois secondes.
@MainActor
func attendreLesFeuillesRefermees() async {
    for _ in 0..<30 {
        let racines = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
        guard racines.contains(where: { $0.presentedViewController != nil }) else { return }
        try? await Task.sleep(for: .milliseconds(100))
    }
}

extension View {
    /// Une petite icône à toucher : la zone qui répond déborde du dessin (douze points de chaque côté), sans rien déplacer à
    /// l'écran. Sans elle, une croix de quinze points se rate, et le toucher tombe à côté.
    /// `cotes` : moins large sur les côtés quand un autre bouton est tout près.
    func toucherLarge(_ marge: CGFloat = 12, cotes: CGFloat? = nil) -> some View {
        let zone = ZoneDeToucher(cotes: cotes ?? marge, hauteur: marge)
        return contentShape(zone).contentShape(.accessibility, zone)
    }
}

/// Un menu qui reste en place. Le chrono et les repos redessinent la séance chaque seconde : un menu ouvert se refaisait avec
/// elle, et un toucher tombé à ce moment-là ne faisait rien. Celui-ci n'est refait que si `cle` change : elle dit tout ce que
/// montrent ses lignes et son bouton, et tout ce que ses actions retiennent.
struct MenuFixe<Lignes: View, Bouton: View>: View {
    let cle: [String]
    @ViewBuilder let lignes: () -> Lignes
    @ViewBuilder let bouton: () -> Bouton

    var body: some View { Fige(cle: cle, lignes: lignes, bouton: bouton).equatable() }

    private struct Fige: View, Equatable {
        let cle: [String]
        let lignes: () -> Lignes
        let bouton: () -> Bouton

        nonisolated static func == (a: Fige, b: Fige) -> Bool { a.cle == b.cle }

        var body: some View {
            Menu { Morceau(cle: cle, contenu: lignes) } label: { Morceau(cle: cle, contenu: bouton) }
        }
    }

    /// Les lignes aussi : iOS redemande parfois le contenu du menu ouvert, et des boutons neufs le feraient pâlir.
    private struct Morceau<Contenu: View>: View, Equatable {
        let cle: [String]
        let contenu: () -> Contenu

        nonisolated static func == (a: Morceau, b: Morceau) -> Bool { a.cle == b.cle }

        var body: some View { contenu() }
    }
}

/// Ce qui change chaque seconde se lit là-dedans : seul ce morceau se redessine, pas l'écran autour ni les fenêtres ouvertes
/// par-dessus.
struct MorceauVivant<Contenu: View>: View {
    @ViewBuilder let contenu: () -> Contenu
    var body: some View { contenu() }
}

private struct ZoneDeToucher: Shape {
    let cotes: CGFloat
    let hauteur: CGFloat
    func path(in cadre: CGRect) -> Path { Path(cadre.insetBy(dx: -cotes, dy: -hauteur)) }
}
