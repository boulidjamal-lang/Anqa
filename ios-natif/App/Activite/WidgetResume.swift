import SwiftUI
import WidgetKit

/// Le widget de l'écran d'accueil (et de l'écran verrouillé) : les calories qui restent, l'eau du jour, les protéines. Les
/// chiffres viennent de l'app (`ResumeWidget`), écrits à chaque changement de la journée ; à minuit, le widget attend l'app.
struct WidgetResumeJour: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "resume-jour", provider: FournisseurResume()) { entree in
            VueWidgetResume(entree: entree)
                .containerBackground(CouleursWidget.fond, for: .widget)
        }
        .configurationDisplayName("Ta journée")
        .description("Les calories qui te restent et l'eau bue aujourd'hui.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct EntreeResume: TimelineEntry {
    let date: Date
    /// `nil` : pas encore de chiffres pour ce jour (l'app ne s'est pas ouverte depuis minuit).
    let resume: ResumeWidget?
}

struct FournisseurResume: TimelineProvider {
    private static let exemple = ResumeWidget(jour: ResumeWidget.jour(Date()), objectif: 1947, mange: 798, proteines: 68, proteinesObjectif: 157,
                                              eauBue: 750, eauBesoin: 3000, pas: 4819)

    func placeholder(in context: Context) -> EntreeResume { EntreeResume(date: Date(), resume: Self.exemple) }

    func getSnapshot(in context: Context, completion: @escaping (EntreeResume) -> Void) {
        completion(EntreeResume(date: Date(), resume: context.isPreview ? Self.exemple : Self.duJour(Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntreeResume>) -> Void) {
        let maintenant = Date()
        let minuit = Calendar.current.startOfDay(for: maintenant).addingTimeInterval(86_400 + 60)
        // Maintenant, puis juste après minuit (le résumé d'hier n'est plus montré) ; l'app redessine à chaque changement.
        let entrees = [EntreeResume(date: maintenant, resume: Self.duJour(maintenant)), EntreeResume(date: minuit, resume: Self.duJour(minuit))]
        completion(Timeline(entries: entrees, policy: .after(minuit.addingTimeInterval(3600))))
    }

    static func duJour(_ date: Date) -> ResumeWidget? {
        guard let r = ResumeWidget.lire(), r.jour == ResumeWidget.jour(date) else { return nil }
        return r
    }
}

struct VueWidgetResume: View {
    let entree: EntreeResume
    @Environment(\.widgetFamily) private var famille

    var body: some View {
        switch famille {
        case .accessoryCircular: circulaire
        case .accessoryRectangular: rectangulaire
        case .systemMedium: moyen
        default: petit
        }
    }

    private var r: ResumeWidget? { entree.resume }

    /// L'anneau des calories, le reste au centre.
    private func anneau(_ r: ResumeWidget, taille: CGFloat, epaisseur: CGFloat) -> some View {
        ZStack {
            Circle().stroke(CouleursWidget.creux, lineWidth: epaisseur)
            Circle().trim(from: 0, to: r.part)
                .stroke(r.depasse ? CouleursWidget.alerte : CouleursWidget.olive, style: StrokeStyle(lineWidth: epaisseur, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text((r.atteint ? "+" : "") + ResumeWidget.nombre(abs(r.reste)))
                    .font(.system(size: taille * 0.22, weight: .heavy, design: .rounded))
                    .foregroundStyle(CouleursWidget.encre)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(r.depasse ? "kcal de trop" : r.atteint ? "objectif atteint" : "kcal restantes")
                    .font(.system(size: taille * 0.085, weight: .semibold, design: .rounded))
                    .foregroundStyle(CouleursWidget.gris)
                    .lineLimit(1)
            }
            .padding(epaisseur + 2)
        }
        .frame(width: taille, height: taille)
    }

    /// L'eau du jour ; `jauge` : sa barre, quand il y a la place.
    private func ligneEau(_ r: ResumeWidget, jauge: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "drop.fill").foregroundStyle(CouleursWidget.eau)
            if jauge { ProgressView(value: r.partEau).tint(CouleursWidget.eau) }
            Text("\(ResumeWidget.litres(r.eauBue)) / \(ResumeWidget.litres(r.eauBesoin)) L")
                .monospacedDigit()
                .foregroundStyle(CouleursWidget.encre)
                .fixedSize()
            if !jauge { Spacer(minLength: 0) }
            // Un verre de plus, sans ouvrir l'app.
            Button(intent: BoireIntent()) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(CouleursWidget.eau, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ajouter 250 millilitres d'eau")
        }
        .font(.system(size: 12, weight: .bold, design: .rounded))
    }

    private var attente: some View {
        VStack(spacing: 6) {
            Image(systemName: "fork.knife").font(.title3).foregroundStyle(CouleursWidget.corail)
            Text("Ouvre Askēsis pour ta journée").font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(CouleursWidget.encre).multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var petit: some View {
        if let r {
            VStack(spacing: 8) {
                anneau(r, taille: 92, epaisseur: 9)
                ligneEau(r, jauge: false)
            }
        } else { attente }
    }

    @ViewBuilder
    private var moyen: some View {
        if let r {
            HStack(spacing: 16) {
                anneau(r, taille: 120, epaisseur: 11)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ta journée").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(CouleursWidget.encre)
                    Text("\(ResumeWidget.nombre(r.mange)) / \(ResumeWidget.nombre(r.objectif)) kcal")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(CouleursWidget.gris).monospacedDigit()
                    HStack(spacing: 6) {
                        Circle().fill(CouleursWidget.encre).frame(width: 8, height: 8)
                        Text("Protéines \(ResumeWidget.nombre(r.proteines)) / \(ResumeWidget.nombre(r.proteinesObjectif)) g")
                            .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(CouleursWidget.encre).monospacedDigit()
                    }
                    ligneEau(r, jauge: true)
                }
            }
        } else { attente }
    }

    @ViewBuilder
    private var circulaire: some View {
        if let r {
            Gauge(value: r.part) {
                Image(systemName: "fork.knife")
            } currentValueLabel: {
                Text(ResumeWidget.nombre(abs(r.reste))).minimumScaleFactor(0.5)
            }
            .gaugeStyle(.accessoryCircular)
        } else {
            Image(systemName: "fork.knife")
        }
    }

    @ViewBuilder
    private var rectangulaire: some View {
        if let r {
            VStack(alignment: .leading, spacing: 2) {
                Text(r.depasse ? "\(ResumeWidget.nombre(-r.reste)) kcal de trop" : r.atteint ? "Objectif atteint" : "\(ResumeWidget.nombre(r.reste)) kcal restantes")
                    .font(.headline).widgetAccentable()
                Text("Eau \(ResumeWidget.litres(r.eauBue)) / \(ResumeWidget.litres(r.eauBesoin)) L · \(ResumeWidget.nombre(r.proteines)) g prot.")
                    .font(.caption)
            }
        } else {
            Text("Ouvre Askēsis").font(.headline)
        }
    }
}
