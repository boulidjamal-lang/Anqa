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

/// Des nombres de séances : par mois (colonnes) ou par groupe musculaire (barres couchées).
struct BarresComptes: View {
    let comptes: [ProgresMuscu.Compte]
    let nom: String
    var horizontales = false

    var body: some View {
        Chart(comptes) { compte in
            if horizontales {
                BarMark(x: .value(nom, compte.n), y: .value("Groupe", compte.etiquette))
                    .foregroundStyle(LinearGradient(colors: Degrade.olive, startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(5)
                    .annotation(position: .trailing, spacing: 4) {
                        Text("\(compte.n)").font(.caption2).foregroundStyle(Theme.gris).monospacedDigit()
                    }
            } else {
                BarMark(x: .value("Mois", compte.etiquette), y: .value(nom, compte.n))
                    .foregroundStyle(LinearGradient(colors: Array(Degrade.olive.reversed()), startPoint: .top, endPoint: .bottom))
                    .cornerRadius(5)
            }
        }
        .chartXAxis {
            if horizontales {
                AxisMarks(position: .bottom) { _ in AxisGridLine(); AxisValueLabel().font(.caption2) }
            } else {
                AxisMarks { _ in AxisValueLabel().font(.caption2) }
            }
        }
        .chartYAxis {
            if horizontales {
                AxisMarks { _ in AxisValueLabel().font(.caption) }
            } else {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in AxisGridLine(); AxisValueLabel().font(.caption2) }
            }
        }
        .chartLegend(.hidden)
    }
}
