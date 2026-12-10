import SwiftUI
import AskesisCoeur

struct MaintenanceOuverte: Identifiable {
    let explication: ExplicationMaintenance
    var id: String { explication.valeur }
}

/// « Ta maintenance réelle », expliquée avec les chiffres de la personne : le calcul pas à pas, ce qu'elle en mange sur la
/// période, comment rendre le chiffre juste. Sans assez de données : ce qu'il manque pour la calculer.
struct FeuilleMaintenance: View {
    let explication: ExplicationMaintenance
    @Environment(\.dismiss) private var fermer

    private static let couleursZones: [Color] = [Theme.alerte, Theme.glucides, Theme.accent, Theme.lipides]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(explication.valeur)
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.accent)
                            .monospacedDigit()
                        Text(explication.intro).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(explication.sections) { section in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(section.titre).font(.headline)
                            ForEach(section.lignes) { ligne in
                                ligneCalcul(ligne, etape: !explication.calculee)
                                if ligne.id != section.lignes.last?.id { Divider() }
                            }
                            if let e = section.echelle { echelle(e) }
                            ForEach(Array(section.paragraphes.enumerated()), id: \.offset) { _, p in
                                Text(p).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            ForEach(Array(section.conseils.enumerated()), id: \.offset) { _, c in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("•").foregroundStyle(Theme.accent)
                                    Text(c).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(Theme.carte, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                }
                .padding(16)
            }
            .background(Theme.fond)
            .navigationTitle("Ta maintenance réelle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { fermer() }.fontWeight(.semibold) } }
        }
    }

    @ViewBuilder
    private func ligneCalcul(_ l: ExplicationMaintenance.Ligne, etape: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(l.libelle).font(.subheadline.weight(l.total ? .bold : .semibold)).fixedSize(horizontal: false, vertical: true)
                if !l.detail.isEmpty { Text(l.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            Text(l.valeur)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(etape ? (l.fait ? Theme.accent : Color.secondary) : (l.total ? Theme.accent : Color.primary))
        }
        .accessibilityElement(children: .combine)
    }

    private func echelle(_ e: ExplicationMaintenance.Echelle) -> some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { i in
                            Capsule().fill(Self.couleursZones[i].opacity(i == e.zone ? 1 : 0.28)).frame(height: 8)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    Text("\(e.pct) %")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary, in: Capsule())
                        .foregroundStyle(Color(uiColor: .systemBackground))
                        .position(x: g.size.width * e.position / 100, y: 8)
                }
            }
            .frame(height: 26)
            HStack(alignment: .top, spacing: 3) {
                ForEach(0..<4, id: \.self) { i in
                    VStack(spacing: 1) {
                        Text(e.zones[i].nom).font(.caption2.weight(i == e.zone ? .bold : .regular))
                        Text(e.zones[i].plage).font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tu manges \(e.pct) % de ta maintenance : zone \(e.zones[e.zone].nom.lowercased()), \(e.zones[e.zone].plage)")
    }
}
