import SwiftUI
import UIKit
import AskesisCoeur

/// Les couleurs des zones de volume, de « pas grand-chose » à « danger » : sable gris (trop peu), brun (entretien), olive clair
/// (progression), olive profond (zone idéale), rouge (trop). Une version par thème.
enum TeintesZones {
    /// (en clair, en sombre).
    static func teinte(_ zone: String) -> (clair: UInt32, sombre: UInt32)? {
        switch zone {
        // Un vrai doré, pas un gris : dès la première série, le muscle travaillé s'allume (gris, il se confondait avec un muscle
        // au repos). Puis terre, olive claire, olive, rouge : assez loin les unes des autres, daltoniens compris.
        case "sous": return (0xF0BA58, 0xF1B26C)
        case "mv": return (0xB87236, 0xB0733F)
        case "mev": return (0x9DB958, 0xC6E08A)
        case "mav": return (0x556C33, 0x829D30)
        case "mrv": return (0xC8372B, 0xFF6257)
        default: return nil
        }
    }

    static func fond(_ zone: String) -> Color {
        teinte(zone).map { Theme.couleur(clair: $0.clair, sombre: $0.sombre) } ?? Theme.creux
    }

    /// Pour du texte : des teintes plus foncées en thème clair.
    static func texte(_ zone: String) -> Color {
        switch zone {
        case "sous": return Theme.couleur(clair: 0x7F5710, sombre: 0xF1B26C)
        case "mv": return Theme.couleur(clair: 0x8F5220, sombre: 0xD49A66)
        case "mev": return Theme.couleur(clair: 0x536D20, sombre: 0xC6E08A)
        case "mav": return Theme.couleur(clair: 0x43562A, sombre: 0xA6BA55)
        case "mrv": return Theme.alerte
        default: return Theme.gris
        }
    }

    /// Le chiffre écrit dans une case : à l'encre sur les fonds clairs (tous, en thème sombre), blanc sur les autres.
    static func surCase(_ zone: String) -> Color {
        ["sous", "mv", "mev"].contains(zone) ? Theme.couleur(clair: 0x211A1D, sombre: 0x1B1712) : Theme.couleur(clair: 0xFFFFFF, sombre: 0x1B1712)
    }
}

/// Progrès › Muscu : séries par muscle sur 8 semaines, puis la semaine en cours muscle par muscle.
struct SectionsZones: View {
    let zones: ProgresZones
    /// Les seuils ont été personnalisés ; `regler` ouvre les réglages musculation.
    var personnalisees = false
    var regler: () -> Void = {}
    @State private var tous = false

    var body: some View {
        Section {
            if let vide = zones.grilleVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
                    .id("suite-zones")
            } else {
                GrilleZones(colonnes: zones.colonnes, lignes: tous || zones.principales.isEmpty ? zones.principales + zones.autres : zones.principales)
                    .padding(.vertical, 4)
                    .id("suite-zones")
                if !zones.principales.isEmpty && !zones.autres.isEmpty {
                    Button(tous ? ProgresZones.boutonGrands : ProgresZones.boutonAutres(zones.autres.count)) { tous.toggle() }
                        .font(.subheadline)
                }
                LegendeZones(zones: ProgresZones.legende)
            }
        } header: {
            Text(ProgresZones.titreGrille)
        } footer: {
            if zones.grilleVide == nil { Text(ProgresZones.legendeGrille) }
        }
        Section {
            Text(zones.titreSemaine)
                .font(.subheadline.weight(.semibold))
            Text(ProgresZones.noteSemaine)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
            if let vide = zones.semaineVide {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(Theme.gris)
            }
            ForEach(zones.actifs) { ligne in
                LigneZone(ligne: ligne)
            }
            if !zones.inactifs.isEmpty {
                DisclosureGroup(ProgresZones.titreInactifs(zones.inactifs.count)) {
                    ForEach(zones.inactifs) { ligne in
                        LigneZone(ligne: ligne)
                            .padding(.top, 6)
                    }
                }
                .font(.subheadline.weight(.semibold))
            }
        } header: {
            Text(ProgresZones.titreSemaineDepliee)
        }
        Section {
            Text(ProgresZones.noteZones)
                .font(.footnote)
                .foregroundStyle(Theme.gris)
            ForEach(ZonesVolume.ordre, id: \.self) { cle in
                if let info = ZonesVolume.infos[cle] {
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(TeintesZones.fond(cle))
                            .frame(width: 4)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(info.nom).font(.subheadline.weight(.bold)).foregroundStyle(TeintesZones.texte(cle))
                                if !info.sigle.isEmpty { Text(info.sigle).font(.caption2).foregroundStyle(Theme.gris) }
                            }
                            Text(info.desc).font(.footnote).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Button(personnalisees ? "Modifier mes zones personnalisées" : "Personnaliser les zones par muscle", action: regler)
        } header: {
            Text(ProgresZones.titreZones)
        }
    }
}

/// Un muscle par ligne, une case par semaine (la plus récente à droite, soulignée), colorée selon sa zone.
struct GrilleZones: View {
    let colonnes: [String]
    let lignes: [ProgresZones.LigneGrille]

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Text("Muscle")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.gris)
                    .gridColumnAlignment(.leading)
                ForEach(Array(colonnes.enumerated()), id: \.offset) { rang, jour in
                    Text(jour)
                        .font(.caption2.weight(rang == colonnes.count - 1 ? .bold : .regular))
                        .foregroundStyle(rang == colonnes.count - 1 ? Theme.encre : Theme.gris)
                        .underline(rang == colonnes.count - 1)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(lignes) { ligne in
                GridRow {
                    Text(ligne.nom)
                        .font(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 84, alignment: .leading)
                    ForEach(Array(ligne.cases.enumerated()), id: \.offset) { _, c in
                        Text(c.texte)
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .foregroundStyle(TeintesZones.surCase(c.zone))
                            .frame(maxWidth: .infinity, minHeight: 26)
                            .background(TeintesZones.fond(c.zone), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(c.aria)
                    }
                }
            }
        }
    }
}

/// La légende de la grille : une pastille par zone.
struct LegendeZones: View {
    let zones: [String]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(zones, id: \.self) { cle in
                HStack(spacing: 4) {
                    Circle().fill(TeintesZones.fond(cle)).frame(width: 8, height: 8)
                    Text(ZonesVolume.infos[cle]?.nom ?? "")
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(Theme.gris)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityHidden(true)
    }
}

/// Un muscle de la semaine : sa zone et ses séries, sa barre, ce qu'il reste à faire, le détail par faisceau.
struct LigneZone: View {
    let ligne: ProgresZones.LigneSemaine

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(ligne.nom).font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(ligne.resume)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(TeintesZones.texte(ligne.zone))
                    .monospacedDigit()
            }
            BarreZone(ligne: ligne)
            Text(ligne.phrase)
                .font(.caption)
                .foregroundStyle(Theme.gris)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = ligne.faisceaux {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(detail.lignes) { f in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(f.nom).font(.caption)
                                    Spacer(minLength: 8)
                                    Text(f.texte).font(.caption).foregroundStyle(Theme.gris).monospacedDigit()
                                }
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Theme.creux)
                                        Capsule().fill(Theme.olive).frame(width: g.size.width * CGFloat(max(0, min(100, f.part)) / 100))
                                    }
                                }
                                .frame(height: 6)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        ForEach(detail.alertes, id: \.self) { alerte in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundStyle(Theme.attention)
                                    .accessibilityHidden(true)
                                Text(alerte).font(.caption).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let avis = detail.avis {
                            Text(avis).font(.caption).foregroundStyle(Theme.gris)
                        }
                        Text(detail.note).font(.caption2).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                } label: {
                    Text(detail.titre)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(detail.alertes.isEmpty ? Theme.gris : Theme.attention)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// La barre d'un muscle : découpée aux seuils de ses zones, remplie jusqu'aux séries de la semaine, avec un curseur à
/// la zone atteinte.
struct BarreZone: View {
    let ligne: ProgresZones.LigneSemaine

    var body: some View {
        GeometryReader { g in
            let valides = ligne.troncons.allSatisfy { $0.poids.isFinite && $0.poids >= 0 && $0.remplissage.isFinite }
            let total = max(ligne.troncons.reduce(0) { $0 + max(0, $1.poids.isFinite ? $1.poids : 0) }, 0.0001)
            let utile = max(g.size.width - 12, 0)
            ZStack(alignment: .leading) {
                HStack(spacing: 3) {
                    ForEach(Array(ligne.troncons.enumerated()), id: \.offset) { _, t in
                        let largeur = valides ? utile * CGFloat(t.poids / total) : utile / 5
                        ZStack(alignment: .leading) {
                            Capsule().fill(TeintesZones.fond(t.zone).opacity(0.28))
                            Capsule().fill(TeintesZones.fond(t.zone)).frame(width: largeur * CGFloat(valides ? t.remplissage : 0))
                        }
                        .frame(width: largeur, height: 8)
                    }
                }
                if valides {
                    Circle()
                        .fill(TeintesZones.fond(ligne.zone))
                        .overlay(Circle().stroke(Theme.carte, lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .offset(x: min(max(utile * CGFloat(ligne.curseur) + CGFloat(ligne.tronconCurseur) * 3 - 7, 0), max(g.size.width - 14, 0)))
                }
            }
            .frame(height: 14)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}
