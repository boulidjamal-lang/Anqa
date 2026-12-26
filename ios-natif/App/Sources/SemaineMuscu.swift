import SwiftUI
import UIKit
import AskesisCoeur

extension TeintesZones {
    /// Les mêmes couleurs, pour dessiner le corps.
    static func uiCouleur(_ zone: String, sombre: Bool) -> UIColor? { teinte(zone).map { UIColor(hexa: sombre ? $0.sombre : $0.clair) } }
}

/// « Ta semaine » (Séance › Musculation) : le même corps que dans la séance en cours (`PlancheCorps`), avec les muscles les plus
/// travaillés ces 7 derniers jours, et au-dessus le nombre de séries et de séances. Le reste (records, zones, progression) est dans
/// Progrès, qu'un toucher ouvre.
struct SemaineMuscu: View {
    let corps: Carnet.CorpsSemaine
    let femme: Bool
    let ouvrir: () -> Void

    private func compte(_ series: Int, _ seances: Int) -> String {
        "\(series) série\(series > 1 ? "s" : "") · \(seances) séance\(seances > 1 ? "s" : "")"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Ta semaine")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.encre)
                Spacer(minLength: 0)
                if corps.series > 0 {
                    Text(compte(corps.series, corps.seances))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.gris)
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            PlancheCorps(planche: corps.planche, femme: femme, zones: corps.zones, aide: "Ouvre le détail de la musculation dans Progrès") { _ in ouvrir() }
            if corps.series == 0 {
                Text(corps.seriesPrecedentes > 0
                     ? "Rien ces 7 derniers jours (\(compte(corps.seriesPrecedentes, corps.seancesPrecedentes)) les 7 jours d'avant) : le corps se rallume à ta prochaine série."
                     : "Ta première série allume le corps.")
                    .font(.footnote)
                    .foregroundStyle(Theme.gris)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }
}
