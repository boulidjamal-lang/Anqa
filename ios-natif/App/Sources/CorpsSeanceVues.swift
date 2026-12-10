import SwiftUI
import UIKit
import AskesisCoeur

/// Le corps de la séance en cours : chaque série cochée colore le muscle travaillé dans la couleur de sa zone de la semaine, avec
/// pour chaque muscle un cadran (l'anneau des cinq zones, rempli jusqu'aux séries de la semaine) et l'alerte au-delà de dix séries
/// dans la séance (`renderCorpsSession`).
struct CarteCorpsSeance: View {
    let corps: Entrainement.CorpsEnCours
    let femme: Bool
    @State private var ouvert: String?
    @Environment(\.colorScheme) private var schema

    private var couleurs: [String: UIColor] {
        var c: [String: UIColor] = [:]
        for (g, zone) in corps.zones { c[g] = TeintesZones.uiCouleur(zone, sombre: schema == .dark) }
        return c
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let alerte = corps.alerte {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.glucides)
                    Text(alerte).font(.footnote).fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.glucides.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            HStack(alignment: .center, spacing: 14) {
                CorpsFaceEtDos(poids: [], femme: femme, couleurs: couleurs)
                    .frame(width: 150, height: 170)
                VStack(alignment: .leading, spacing: 6) {
                    if corps.semaine.isEmpty {
                        Text("Coche une série : le muscle travaillé se colore.").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Flux(espace: 5) {
                            ForEach(corps.semaine, id: \.groupe) { t in
                                (Text(Bibliotheque.nomGroupe(t.groupe) + " ") + Text(ZonesVolume.formatSeries(t.n)).fontWeight(.bold).foregroundStyle(Theme.accent))
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.primary.opacity(0.08), in: Capsule())
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !corps.cadrans.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ta semaine par muscle").font(.subheadline.weight(.bold))
                    Text("Touche un muscle pour le détail").font(.caption).foregroundStyle(.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(corps.cadrans) { c in
                            Button {
                                withAnimation(.easeOut(duration: 0.2)) { ouvert = ouvert == c.groupe ? nil : c.groupe }
                            } label: {
                                CadranZone(cadran: c)
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(c.nom) : \(c.texteSemaine) séries cette semaine, \(c.zoneCourt)\(c.aujourdHui > 0 ? ", dont \(ZonesVolume.formatSeries(c.aujourdHui)) aujourd'hui" : "")")
                            .accessibilityAddTraits(ouvert == c.groupe ? .isSelected : [])
                        }
                    }
                }
                if let g = ouvert, let c = corps.cadrans.first(where: { $0.groupe == g }) {
                    Text(c.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onChange(of: corps.cadrans.map(\.groupe)) { _, groupes in
            if let g = ouvert, !groupes.contains(g) { ouvert = nil }
        }
    }
}

/// Le cadran d'un muscle : l'anneau des cinq zones (de « trop peu » à « trop »), rempli jusqu'aux séries de la semaine ; la part
/// d'aujourd'hui en plus clair. Le total au centre, la zone dessous (`cadranZoneHTML`).
struct CadranZone: View {
    let cadran: Entrainement.CorpsEnCours.Cadran

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                anneau
                Text(cadran.texteSemaine).font(.system(size: 15, weight: .heavy, design: .rounded)).monospacedDigit()
            }
            .frame(width: 66, height: 66)
            Text(cadran.nom).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            Text(cadran.zoneCourt).font(.system(size: 10, weight: .bold)).foregroundStyle(TeintesZones.texte(cadran.zone)).lineLimit(1)
            if !cadran.texteAujourdHui.isEmpty {
                Text(cadran.texteAujourdHui).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
        }
        .frame(width: 78)
        .opacity(cadran.secondaire ? 0.7 : 1)
        .contentShape(Rectangle())
    }

    /// Un arc de l'anneau, de la part `de` à la part `a` du tour (0 en haut, dans le sens des aiguilles d'une montre).
    private func arc(_ de: Double, _ a: Double, _ couleur: Color, _ opacite: Double) -> some View {
        Circle()
            .trim(from: max(0, de), to: max(max(0, de), a))
            .stroke(couleur.opacity(opacite), style: StrokeStyle(lineWidth: 7, lineCap: .butt))
            .rotationEffect(.degrees(-90))
            .padding(3.5 + 2.5)
    }

    private var anneau: some View {
        let fin = cadran.fin
        func f(_ x: Double) -> Double { max(0, min(x, fin)) / fin }
        let bornes = [0, cadran.mv, cadran.mev, cadran.mav, cadran.mrv, fin]
        let zones = ["sous", "mv", "mev", "mav", "mrv"]
        let avant = max(0, cadran.semaine - cadran.aujourdHui)
        let couleur = TeintesZones.fond(cadran.zone)
        return ZStack {
            ForEach(Array(zones.enumerated()), id: \.offset) { i, z in
                arc(f(bornes[i]) + 0.008, f(bornes[i + 1]) - 0.008, TeintesZones.fond(z), 0.22)
            }
            if avant > 0 { arc(0, f(avant), couleur, 1) }
            if cadran.aujourdHui > 0 { arc(f(avant), f(cadran.semaine), couleur, 0.5) }
        }
    }
}
