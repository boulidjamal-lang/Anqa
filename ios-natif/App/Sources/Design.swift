import SwiftUI
import UIKit

/// Les dégradés de l'app, du clair au soutenu : l'olive du progrès, et trois encres pour les cartes sombres au texte blanc
/// (programmes, sports).
enum Degrade {
    static let olive = [Theme.couleur(clair: 0x97AE48, sombre: 0xB4C66A), Theme.couleur(clair: 0x6B8130, sombre: 0x879C41)]
    static let encre = [Theme.couleur(clair: 0x4A3E41, sombre: 0x4B423B), Theme.couleur(clair: 0x211A1D, sombre: 0x2A231E)]
    static let brun = [Theme.couleur(clair: 0x6F5C44, sombre: 0x6A5A46), Theme.couleur(clair: 0x453729, sombre: 0x40352A)]
    static let pierre = [Theme.couleur(clair: 0x635B51, sombre: 0x5C554C), Theme.couleur(clair: 0x3A342E, sombre: 0x37322C)]
}

/// Le ton d'une tuile d'icône : neutre presque partout, bleu pour l'eau, rouge pour une erreur ou ce qui efface.
enum TonIcone {
    case neutre, eau, danger

    var glyphe: Color {
        switch self {
        case .neutre: return Theme.encre
        case .eau: return Theme.eau
        case .danger: return Theme.alerte
        }
    }

    var fond: Color {
        switch self {
        case .neutre: return Theme.creux
        case .eau, .danger: return glyphe.opacity(0.16)
        }
    }
}

/// Un petit symbole dessiné devant un mot (« Record » et son trophée), à la taille et à la couleur du texte.
struct MotAvecSymbole: View {
    let symbole: String
    let mot: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbole).imageScale(.small).accessibilityHidden(true)
            Text(mot)
        }
    }
}

/// Une icône sur une tuile arrondie (le style d'Olive), dans son ton.
struct TuileIcone: View {
    let symbole: String
    var ton: TonIcone = .neutre
    var taille: CGFloat = 30

    var body: some View {
        Image(systemName: symbole)
            .font(.system(size: taille * 0.5, weight: .bold))
            .foregroundStyle(ton.glyphe)
            .frame(width: taille, height: taille)
            .background(ton.fond, in: RoundedRectangle(cornerRadius: taille * 0.34, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Le libellé d'une ligne de réglage : sa tuile, son titre et, au besoin, une précision dessous.
struct LibelleReglage: View {
    let symbole: String
    var ton: TonIcone = .neutre
    let titre: String
    var precision: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            TuileIcone(symbole: symbole, ton: ton)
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

/// Un petit rond « − » ou « + » ; garder le doigt posé répète.
struct RondReglage: View {
    let symbole: String
    let libelle: String
    var taille: CGFloat = 36
    var fond: Color = Theme.creux
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbole)
                .font(.system(size: taille * 0.42, weight: .bold))
                .foregroundStyle(Theme.encre)
                .frame(width: taille, height: taille)
                .background(fond, in: Circle())
                .toucherLarge(6)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(libelle)
    }
}

/// Une ligne qui mène ailleurs : son libellé et un chevron.
struct LigneVers: View {
    let symbole: String
    var ton: TonIcone = .neutre
    let titre: String
    var precision: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            LibelleReglage(symbole: symbole, ton: ton, titre: titre, precision: precision)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(uiColor: .tertiaryLabel))
        }
        .contentShape(Rectangle())
    }
}

/// Une tuile de chiffre : son icône, sa valeur en grand, son libellé dessous.
struct TuileStat: View {
    let symbole: String
    let valeur: String
    let libelle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TuileIcone(symbole: symbole)
            VStack(alignment: .leading, spacing: 1) {
                Text(valeur)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(libelle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.gris)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carteOlive(22)
        .accessibilityElement(children: .combine)
    }
}
