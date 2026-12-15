import SwiftUI
import UIKit

/// Le langage visuel commun de l'app : des tuiles d'icônes en dégradé (comme les Réglages de l'iPhone), une couleur par onglet
/// et son halo en haut de l'écran (le nouveau design de l'appli web : `--acc` par onglet, `body::before`).
enum Degrade {
    static func de(_ clair: UInt32, _ fonce: UInt32) -> [Color] { [Color(uiColor: UIColor(hexa: clair)), Color(uiColor: UIColor(hexa: fonce))] }

    // Les couleurs d'Olive (les mêmes que ses pastels et ses anneaux), du clair au soutenu.
    static let vert = de(0x5FD99A, 0x2FA36B)
    static let teal = de(0x7FE0C4, 0x26977C)
    static let bleu = de(0x8CCBFF, 0x3A8FE0)
    static let violet = de(0xC9BAFF, 0x8D6CF5)
    static let indigo = de(0xB7A3FF, 0x6F55E0)
    static let orange = de(0xFFC27A, 0xF0843A)
    static let rose = de(0xFFB4A0, 0xF2603C)
    static let rouge = de(0xFF9A80, 0xD9472A)
    static let cyan = de(0x9BE3F0, 0x2B9DB8)
    static let or = de(0xFFE08A, 0xE8A52A)
    static let gris = de(0xC4BED0, 0x8A82A0)
}

extension Theme {
    private static func teinte(clair: UInt32, sombre: UInt32) -> Color {
        Color(uiColor: UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) })
    }

    /// La couleur de chaque onglet (`html.design2 body.sur-…`).
    static let seance = teinte(clair: 0x2FA36B, sombre: 0x5FD99A)
    static let progres = teinte(clair: 0x8D6CF5, sombre: 0xB7A3FF)
    static let profil = teinte(clair: 0x5B3FC4, sombre: 0xD3C7FF)
    static let cardio = teinte(clair: 0xF2603C, sombre: 0xFF8A6B)
}

/// Une icône sur une tuile arrondie pastel (le style d'Olive) : un fond clair de sa couleur, le glyphe dans sa couleur vive.
struct TuileIcone: View {
    let symbole: String
    let couleurs: [Color]
    var taille: CGFloat = 30
    @Environment(\.colorScheme) private var schema

    var body: some View {
        let vive = schema == .dark ? (couleurs.first ?? .accentColor) : (couleurs.last ?? .accentColor)
        Image(systemName: symbole)
            .font(.system(size: taille * 0.5, weight: .bold))
            .foregroundStyle(vive)
            .frame(width: taille, height: taille)
            .background(vive.opacity(schema == .dark ? 0.22 : 0.16), in: RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Le libellé d'une ligne de réglage : sa tuile, son titre et, au besoin, une précision dessous.
struct LibelleReglage: View {
    let symbole: String
    let couleurs: [Color]
    let titre: String
    var precision: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            TuileIcone(symbole: symbole, couleurs: couleurs)
            // Des couleurs fixes, pas les styles « primary / secondary » : dans un bouton, ceux-là prennent la couleur du bouton.
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).foregroundStyle(Theme.encre)
                if let precision, !precision.isEmpty {
                    Text(precision).font(.caption).foregroundStyle(Theme.gris)
                }
            }
        }
    }
}

/// Une ligne qui mène ailleurs : son libellé et un chevron.
struct LigneVers: View {
    let symbole: String
    let couleurs: [Color]
    let titre: String
    var precision: String? = nil
    var badge: Int = 0

    var body: some View {
        HStack(spacing: 8) {
            LibelleReglage(symbole: symbole, couleurs: couleurs, titre: titre, precision: precision)
            Spacer(minLength: 8)
            if badge > 0 {
                Text("\(badge)")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.corail))
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(uiColor: .tertiaryLabel))
        }
        .contentShape(Rectangle())
    }
}

/// Le fond d'un onglet derrière sa liste : le crème d'Olive (la couleur de l'onglet ne sert plus qu'à ses icônes).
struct HaloOnglet: ViewModifier {
    let couleur: Color

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { Theme.fond.ignoresSafeArea() }
    }
}

extension View {
    /// Le halo de la couleur de l'onglet, derrière la liste de l'écran.
    func haloOnglet(_ couleur: Color) -> some View { modifier(HaloOnglet(couleur: couleur)) }
}

/// Une tuile de chiffre : son icône, sa valeur en grand, son libellé dessous.
struct TuileStat: View {
    let symbole: String
    let couleurs: [Color]
    let valeur: String
    let libelle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TuileIcone(symbole: symbole, couleurs: couleurs, taille: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(valeur)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(libelle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carteOlive(22)
        .accessibilityElement(children: .combine)
    }
}
