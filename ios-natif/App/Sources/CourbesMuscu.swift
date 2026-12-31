import SwiftUI
import Charts
import AskesisCoeur

/// Un exercice de « Ta force » : son nom, sa meilleure série, sa petite courbe, son 1RM estimé et ce qu'il a gagné.
struct LigneForce: View {
    let mouvement: ProgresMuscu.Mouvement

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(mouvement.nom)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(mouvement.serie)
                    .font(.caption)
                    .foregroundStyle(Theme.gris)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            if mouvement.courbe.count >= 2 {
                MiniCourbe(valeurs: mouvement.courbe)
                    .frame(width: 64, height: 30)
            }
            VStack(alignment: .trailing, spacing: 2) {
                if !mouvement.valeur.isEmpty {
                    Text(mouvement.valeur)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                }
                if !mouvement.evolution.isEmpty {
                    Text(mouvement.evolution)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(TeinteSens.couleur(mouvement.sens))
                }
            }
            .frame(minWidth: 52, alignment: .trailing)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Une petite courbe sans axes, pour montrer d'un coup d'œil d'où l'on vient.
struct MiniCourbe: View {
    let valeurs: [Double]
    var couleur: Color = Theme.olive

    private var bas: Double { valeurs.min() ?? 0 }

    var body: some View {
        Chart {
            ForEach(Array(valeurs.enumerated()), id: \.offset) { rang, valeur in
                // L'aire part du plus bas de la courbe et s'efface vers le bas (depuis zéro, elle remplissait tout en gris).
                AreaMark(x: .value("Séance", rang), yStart: .value("1RM", bas), yEnd: .value("1RM", valeur))
                    .foregroundStyle(LinearGradient(colors: [couleur.opacity(0.28), couleur.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Séance", rang), y: .value("1RM", valeur))
                    .foregroundStyle(couleur)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartLegend(.hidden)
        .accessibilityHidden(true)
    }
}

/// Des nombres de séances, une colonne par mois.
struct BarresComptes: View {
    let comptes: [ProgresMuscu.Compte]
    let nom: String

    var body: some View {
        Chart(comptes) { compte in
            BarMark(x: .value("Mois", compte.etiquette), y: .value(nom, compte.n))
                .foregroundStyle(LinearGradient(colors: Array(Degrade.olive.reversed()), startPoint: .top, endPoint: .bottom))
                .cornerRadius(5)
        }
        .chartXAxis { AxisMarks { _ in AxisValueLabel().font(.caption2) } }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in AxisGridLine(); AxisValueLabel().font(.caption2) }
        }
        .chartLegend(.hidden)
    }
}

/// Des nombres de séances, une ligne par groupe musculaire : son nom, sa barre, son nombre.
struct LignesComptes: View {
    let comptes: [ProgresMuscu.Compte]
    /// La colonne des noms, et l'épaisseur des barres, suivent la taille du texte.
    @ScaledMetric(relativeTo: .subheadline) private var noms: CGFloat = 112
    @ScaledMetric(relativeTo: .subheadline) private var epaisseur: CGFloat = 12

    var body: some View {
        let plein = CGFloat(max(1, comptes.map(\.n).max() ?? 1))
        VStack(spacing: 9) {
            ForEach(comptes) { compte in
                HStack(spacing: 10) {
                    Text(compte.etiquette)
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: noms, alignment: .leading)
                    GeometryReader { g in
                        Capsule()
                            .fill(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(epaisseur, g.size.width * CGFloat(compte.n) / plein))
                    }
                    .frame(height: epaisseur)
                    Text("\(compte.n)")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .fixedSize()
                        .frame(minWidth: 20, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(compte.etiquette) : \(compte.n) séance\(compte.n > 1 ? "s" : "")")
            }
        }
    }
}
