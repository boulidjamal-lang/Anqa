import ActivityKit
import SwiftUI
import WidgetKit

/// L'extension des widgets : la séance en cours (écran verrouillé, Dynamic Island) et « Ta journée » (écran d'accueil).
@main
struct AskesisActiviteBundle: WidgetBundle {
    var body: some Widget {
        ActiviteSeanceWidget()
        WidgetResumeJour()
    }
}

struct ActiviteSeanceWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SeanceAttributs.self) { contexte in
            VueVerrouSeance(titre: contexte.attributes.titre, etat: contexte.state, perime: contexte.isStale)
                .activityBackgroundTint(CouleursActivite.fond)
                .activitySystemActionForegroundColor(CouleursActivite.encre)
        } dynamicIsland: { contexte in
            let etat = contexte.state
            let repos = contexte.isStale ? nil : etat.reposEnCours()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(etat.exercice).font(.headline).foregroundStyle(.white).lineLimit(1)
                        Text(etat.serie.isEmpty ? etat.progression : etat.serie + " · " + etat.cible)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CouleursActivite.corailVif)
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let repos {
                        Text(timerInterval: repos, countsDown: true)
                            .font(.title2.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 76, alignment: .trailing)
                    } else {
                        Text(etat.progression).font(.caption.weight(.semibold)).foregroundStyle(CouleursActivite.grisClair)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        if etat.aValider {
                            BoutonActivite(titre: "Série faite", symbole: "checkmark", intention: ValiderSerieIntent(faites: etat.faites), plein: true, sombre: true)
                        }
                        if repos != nil {
                            BoutonActivite(titre: "+30 s", intention: AllongerReposIntent(), sombre: true)
                            BoutonActivite(titre: "Passer", symbole: "forward.end.fill", intention: PasserReposIntent(), sombre: true)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(CouleursActivite.corailVif)
            } compactTrailing: {
                if let repos {
                    Text(timerInterval: repos, countsDown: true)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .frame(width: 44, alignment: .trailing)
                } else {
                    Text(etat.serie.replacingOccurrences(of: "Série ", with: ""))
                        .monospacedDigit()
                        .foregroundStyle(CouleursActivite.corailVif)
                }
            } minimal: {
                Image(systemName: repos == nil ? "dumbbell.fill" : "timer").foregroundStyle(CouleursActivite.corailVif)
            }
            .keylineTint(CouleursActivite.corailVif)
        }
    }
}
