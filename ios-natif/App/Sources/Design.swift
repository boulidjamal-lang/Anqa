import SwiftUI
import UIKit

/// Le langage visuel commun de l'app : des tuiles d'icônes en dégradé (comme les Réglages de l'iPhone), une couleur par onglet
/// et son halo en haut de l'écran (le nouveau design de l'appli web : `--acc` par onglet, `body::before`).
enum Degrade {
    static func de(_ clair: UInt32, _ fonce: UInt32) -> [Color] { [Color(uiColor: UIColor(hexa: clair)), Color(uiColor: UIColor(hexa: fonce))] }

    static let vert = de(0x34D399, 0x10B981)
    static let teal = de(0x2DD4BF, 0x0E9B70)
    static let bleu = de(0x38BDF8, 0x2F6BFF)
    static let violet = de(0xA78BFA, 0x6D4CFF)
    static let indigo = de(0x818CF8, 0x4F46E5)
    static let orange = de(0xFBBF24, 0xF97316)
    static let rose = de(0xFB7185, 0xE11D48)
    static let rouge = de(0xF87171, 0xDC2626)
    static let cyan = de(0x67E8F9, 0x0891B2)
    static let or = de(0xFCD34D, 0xF59E0B)
    static let gris = de(0xA1A1AA, 0x71717A)
}

extension Theme {
    private static func teinte(clair: UInt32, sombre: UInt32) -> Color {
        Color(uiColor: UIColor { traits in UIColor(hexa: traits.userInterfaceStyle == .dark ? sombre : clair) })
    }

    /// La couleur de chaque onglet (`html.design2 body.sur-…`).
    static let seance = teinte(clair: 0x0E9B70, sombre: 0x34D399)
    static let progres = teinte(clair: 0x1683DD, sombre: 0x4CC3FF)
    static let profil = teinte(clair: 0x7148E0, sombre: 0xA78BFA)
    static let cardio = teinte(clair: 0xEA580C, sombre: 0xFB923C)
}

/// Une icône sur une tuile arrondie en dégradé, glyphe blanc.
struct TuileIcone: View {
    let symbole: String
    let couleurs: [Color]
    var taille: CGFloat = 30

    var body: some View {
        Image(systemName: symbole)
            .font(.system(size: taille * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: taille, height: taille)
            .background(LinearGradient(colors: couleurs, startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: taille * 0.27, style: .continuous))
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
                Text(titre).foregroundStyle(Color.primary)
                if let precision, !precision.isEmpty {
                    Text(precision).font(.caption).foregroundStyle(Color.secondary)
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
                    .background(Capsule().fill(Color.red))
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(uiColor: .tertiaryLabel))
        }
        .contentShape(Rectangle())
    }
}

/// Le halo de l'onglet en haut de l'écran, derrière une liste : une lueur de sa couleur qui s'efface vers le bas.
struct HaloOnglet: ViewModifier {
    let couleur: Color
    @Environment(\.colorScheme) private var schema

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background {
                ZStack(alignment: .top) {
                    Theme.fond
                    RadialGradient(colors: [couleur.opacity(schema == .dark ? 0.26 : 0.18), couleur.opacity(0)],
                                   center: UnitPoint(x: 0.25, y: 0), startRadius: 0, endRadius: 380)
                        .frame(height: 420)
                        .frame(maxWidth: .infinity)
                }
                .ignoresSafeArea()
            }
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
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
