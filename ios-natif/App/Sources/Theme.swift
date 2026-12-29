import SwiftUI
import UIKit

/// Les couleurs de l'app, en clair et en sombre. Peu de couleurs, un rôle chacune : le corail est à Hector et à ce qu'on touche,
/// l'olive dit le progrès, le bleu est l'eau et rien d'autre. Tout le reste est neutre : papier, sable, brun, encre. Deux signaux
/// s'y ajoutent, rares : l'ocre (à regarder) et le rouge (un problème, un dépassement, ce qui efface).
enum Theme {
    static func couleur(clair: UInt32, sombre: UInt32) -> Color { Color(uiColor: uiCouleur(clair: clair, sombre: sombre)) }

    /// La même, pour UIKit (la barre de navigation, le corps dessiné en image).
    static func uiCouleur(clair: UInt32, sombre: UInt32) -> UIColor {
        UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) }
    }

    /// Le corail du texte, des icônes et des commandes (4,5:1 au moins sur les cartes et le fond) ; un peu plus foncé quand il se
    /// lit sur le sable ou sur l'ocre d'Hector.
    static let accent = couleur(clair: 0xBD3E1B, sombre: 0xFF9273)
    static let accentSurSable = couleur(clair: 0xAE3817, sombre: 0xFF9273)
    /// Le corail vif des gros boutons, et son ombre portée en bas.
    static let corail = couleur(clair: 0xF2603C, sombre: 0xFF7A59)
    static let corailOmbre = couleur(clair: 0xC9472A, sombre: 0xA8402A)
    /// L'olive du progrès : barres, anneaux, courbes, coches ; celle des textes (et des pleins qui portent un texte) ; ce qui se
    /// pose dessus.
    static let olive = couleur(clair: 0x7F9437, sombre: 0xA6BA55)
    static let oliveTexte = couleur(clair: 0x55682A, sombre: 0xB9CC72)
    static let surOlive = couleur(clair: 0xFFFFFF, sombre: 0x1B1F0E)
    /// Le bleu de l'eau.
    static let eau = couleur(clair: 0x2F7E98, sombre: 0x4FA6C0)
    /// L'encre (titres, chiffres, ce qui est choisi), le gris chaud (textes secondaires) et le brun (la seconde série d'un
    /// graphique, un ami face à toi).
    static let uiEncre = uiCouleur(clair: 0x211A1D, sombre: 0xF7EFE3)
    static let encre = Color(uiColor: uiEncre)
    static let gris = couleur(clair: 0x6A6052, sombre: 0xA99F91)
    static let brun = couleur(clair: 0x7A6B55, sombre: 0xB5A58A)
    /// Les trois macros : de l'encre au sable, du plus foncé au plus clair (en sombre, du plus clair au plus foncé).
    static let proteines = couleur(clair: 0x2B2326, sombre: 0xF7EFE3)
    static let glucides = couleur(clair: 0x7F6848, sombre: 0xB9A483)
    static let lipides = couleur(clair: 0xB79B69, sombre: 0x85775F)
    /// Les deux signaux : l'ocre, à regarder ; le rouge, un problème.
    static let attention = couleur(clair: 0x855600, sombre: 0xE9B75C)
    static let alerte = couleur(clair: 0xB42318, sombre: 0xFF8A80)
    /// Les cartes et les lignes des listes : blanches sur le fond sable ; en sombre, un brun un peu plus clair que le fond (le gris
    /// d'iOS est froid, et s'éclaircit dans les feuilles jusqu'à cacher les creux). `uiCarteTouchee` : la ligne qu'on touche.
    static let uiCarte = uiCouleur(clair: 0xFFFFFF, sombre: 0x211C18)
    static let uiCarteTouchee = uiCouleur(clair: 0xE9DFCC, sombre: 0x3C352E)
    static let carte = Color(uiColor: uiCarte)
    /// L'ombre pleine sous les cartes et les tuiles (le relief d'Olive).
    static let ombreCarte = couleur(clair: 0xE0D5C0, sombre: 0x080605)
    static let uiFond = uiCouleur(clair: 0xF2EADB, sombre: 0x13100E)
    static let fond = Color(uiColor: uiFond)
    /// Le creux sable posé dans une carte ou sur le fond : pastilles, cases, pistes des anneaux et des barres.
    static let creux = couleur(clair: 0xE9DFCC, sombre: 0x352E28)
    /// Le même, posé sur le fond de l'écran sans carte : un peu plus foncé en clair, où il s'y perdait.
    static let creuxSurFond = couleur(clair: 0xDFD3BD, sombre: 0x352E28)
    /// Dans Progrès : la bande de l'idéal sur une jauge, et le sable de ce qui est passé (la charge d'avant, un jour hors de l'idéal).
    static let ideal = couleur(clair: 0xBFCB93, sombre: 0x5E6E31)
    static let sable = couleur(clair: 0xC6B697, sombre: 0x5F564C)
    /// Un champ de saisie posé sur le fond : comme une carte (il doit se voir).
    static let champ = carte
    /// Le texte posé SUR la couleur d'accent : blanc en clair, presque noir sur le corail clair du thème sombre.
    static let surAccent = couleur(clair: 0xFFFFFF, sombre: 0x2B0E06)
}

/// Le papier et l'encre des dessins (Hector, la chaussure, la gourde, le corps) : les mêmes en clair et en sombre, comme un autocollant.
/// (Hector seul s'inverse en sombre : ses images ont leur version.) Les outils qui les dessinent sont dans `Dessins`.
enum Encre {
    static let uiPapier = UIColor(hexa: 0xFFFDF8)
    /// Les cheveux et la barbe du corps : noirs, ils disparaissaient sur le fond sombre.
    static let uiCheveux = UIColor(hexa: 0x6B4A3A)
    static let papier = Color(uiColor: uiPapier)
    static let noir = Color(uiColor: UIColor(hexa: 0x17121F))
}

/// Les trois teintes de tuile, et leur ombre pleine : le sable (un chiffre ou une réponse posés sur une carte), l'ocre pâle d'Hector
/// (ce qu'il dit) et l'olive (ce qui vient d'être fini).
struct Pastel {
    let fond: Color
    let ombre: Color

    private static func p(_ fond: (UInt32, UInt32), _ ombre: (UInt32, UInt32)) -> Pastel {
        Pastel(fond: Theme.couleur(clair: fond.0, sombre: fond.1), ombre: Theme.couleur(clair: ombre.0, sombre: ombre.1))
    }

    static let sable = p((0xEDE3CF, 0x332C26), (0xD8CBB2, 0x0C0A09))
    static let hector = p((0xE8DCC4, 0x2E2722), (0xD0C1A3, 0x0A0807))
    static let olive = p((0xE4E9CC, 0x2B311A), (0xC9D2A6, 0x10140A))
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
        guard uneFeuilleEstOuverte() else { return }
        try? await Task.sleep(for: .milliseconds(100))
    }
}

/// Une feuille, une fenêtre ou une alerte est posée par-dessus l'app.
@MainActor
func uneFeuilleEstOuverte() -> Bool {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.contains { $0.presentedViewController != nil }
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

/// Une page qui se prépare : le fond de l'app, sur toute sa place. Un rond d'attente laissait voir un fond blanc derrière lui, et la page
/// grandissait à partir de lui au premier passage sur son onglet.
struct AttenteDePage: View {
    var body: some View {
        Theme.fond
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
    }
}

/// Un menu qui reste en place. Le chrono et les repos redessinent la séance chaque seconde : un menu ouvert se refaisait avec
/// elle, et un toucher tombé à ce moment-là ne faisait rien. Celui-ci n'est refait que si `cle` change : elle dit tout ce que
/// montrent ses lignes et son bouton, et tout ce que ses actions retiennent.
/// `marge`, `cotes` : ce que la zone à toucher déborde du dessin, sans rien déplacer (un menu ne répond que dans son cadre :
/// `toucherLarge` n'y suffit pas).
struct MenuFixe<Lignes: View, Bouton: View>: View {
    let cle: [String]
    var marge: CGFloat = 0
    var cotes: CGFloat = 0
    @ViewBuilder let lignes: () -> Lignes
    @ViewBuilder let bouton: () -> Bouton

    var body: some View {
        Fige(cle: cle, marge: marge, cotes: cotes, lignes: lignes, bouton: bouton).equatable()
            .padding(.vertical, -marge)
            .padding(.horizontal, -cotes)
    }

    private struct Fige: View, Equatable {
        let cle: [String]
        let marge: CGFloat
        let cotes: CGFloat
        let lignes: () -> Lignes
        let bouton: () -> Bouton

        nonisolated static func == (a: Fige, b: Fige) -> Bool { a.cle == b.cle }

        var body: some View {
            Menu { Morceau(cle: cle, contenu: lignes) } label: {
                Morceau(cle: cle, contenu: bouton).padding(.vertical, marge).padding(.horizontal, cotes).contentShape(Rectangle())
            }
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
