import ActivityKit
import AppIntents
import SwiftUI

// Compilé dans l'app ET dans l'extension de l'activité en direct : ce que l'écran verrouillé montre de la séance en
// cours, et ses trois boutons. Rien ici ne dépend du cœur ni du thème de l'app (l'extension ne les a pas).

/// L'activité en direct de la séance : le nom de la séance (fixe) et ce qui bouge.
struct SeanceAttributs: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// L'exercice de la série à faire ; « Toutes les séries sont faites » à la fin.
        var exercice: String
        /// « Série 2/4 » ; vide quand tout est fait.
        var serie: String
        /// « 60 kg × 10 », « 12 reps », « 45 s ».
        var cible: String
        /// « 3/12 séries ».
        var progression: String
        var avancement: Double
        /// Le repos qui tourne : son début et sa fin.
        var debutRepos: Date?
        var finRepos: Date?
        /// Il reste une série à valider.
        var aValider: Bool
        /// Les séries déjà faites (absentes d'une carte laissée par une version d'avant).
        var faites: Int?

        /// Le repos tourne encore à cet instant.
        func reposEnCours(_ maintenant: Date = Date()) -> ClosedRange<Date>? {
            guard let debut = debutRepos, let fin = finRepos, fin > maintenant, fin > debut else { return nil }
            return debut...fin
        }
    }

    var titre: String
}

/// Les trois gestes de l'écran verrouillé.
enum GesteSeance: String, Sendable {
    case valider, allonger, passer
}

/// Ce que font les boutons : branché par l'app à son lancement (les intentions d'une activité en direct s'exécutent dans
/// le processus de l'app, même lancée en arrière-plan) ; vide dans l'extension.
enum ActionsSeance {
    /// Le geste, et les séries déjà faites sur la carte touchée.
    @MainActor static var faire: ((GesteSeance, Int?) async -> Void)?
}

struct ValiderSerieIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Série faite"
    static let description = IntentDescription("Valide la série à faire de la séance en cours, avec la charge et les répétitions proposées.")
    /// La série que montrait la carte : un second appui avant qu'elle change ne compte pas la suivante.
    @Parameter(title: "Séries déjà faites") var faites: Int?
    init() {}
    init(faites: Int?) { self.faites = faites }
    @MainActor func perform() async throws -> some IntentResult {
        await ActionsSeance.faire?(.valider, faites)
        return .result()
    }
}

struct AllongerReposIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Repos +30 s"
    static let description = IntentDescription("Allonge de 30 secondes le repos en cours.")
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await ActionsSeance.faire?(.allonger, nil)
        return .result()
    }
}

struct PasserReposIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Passer le repos"
    static let description = IntentDescription("Arrête le repos en cours.")
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        await ActionsSeance.faire?(.passer, nil)
        return .result()
    }
}

/// Les couleurs de l'app, figées : l'écran verrouillé est clair (fond sable), la Dynamic Island toujours noire.
enum CouleursActivite {
    private static func c(_ hexa: UInt32) -> Color {
        Color(red: Double((hexa >> 16) & 0xFF) / 255, green: Double((hexa >> 8) & 0xFF) / 255, blue: Double(hexa & 0xFF) / 255)
    }
    static let fond = c(0xF2EADB)
    static let creux = c(0xE3D8C3)
    static let encre = c(0x211A1D)
    static let gris = c(0x6A6052)
    static let corail = c(0xF2603C)
    static let accent = c(0xBD3E1B)
    static let olive = c(0x7F9437)
    /// Dans la Dynamic Island (sur noir).
    static let corailVif = c(0xFF9273)
    static let grisClair = c(0xA99F91)
}

/// Un bouton de l'activité : plein (le geste principal) ou en creux.
struct BoutonActivite<I: AppIntent>: View {
    let titre: String
    var symbole: String? = nil
    let intention: I
    var plein = false
    var sombre = false

    var body: some View {
        Button(intent: intention) {
            HStack(spacing: 5) {
                if let symbole { Image(systemName: symbole).font(.caption.weight(.bold)) }
                Text(titre).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(plein || sombre ? Color.white : CouleursActivite.encre)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(Capsule().fill(plein ? CouleursActivite.corail : (sombre ? Color.white.opacity(0.16) : CouleursActivite.creux)))
        }
        .buttonStyle(.plain)
    }
}

/// L'écran verrouillé : l'exercice, la série à faire, le repos qui défile, l'avancement et les trois boutons.
struct VueVerrouSeance: View {
    let titre: String
    let etat: SeanceAttributs.ContentState
    /// L'état a passé sa date (la fin du repos) sans que l'app ait pu le refaire : le repos est fini.
    var perime = false

    var body: some View {
        let repos = perime ? nil : etat.reposEnCours()
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(etat.exercice)
                        .font(.headline)
                        .foregroundStyle(CouleursActivite.encre)
                        .lineLimit(1)
                    Text(etat.serie.isEmpty ? titre : etat.serie + " · " + etat.cible)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(etat.serie.isEmpty ? CouleursActivite.gris : CouleursActivite.accent)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if let repos {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Repos")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(CouleursActivite.gris)
                        Text(timerInterval: repos, countsDown: true)
                            .font(.title2.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(CouleursActivite.encre)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 76, alignment: .trailing)
                    }
                }
            }
            HStack(spacing: 8) {
                ProgressView(value: min(max(etat.avancement, 0), 1))
                    .tint(CouleursActivite.olive)
                Text(etat.progression)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CouleursActivite.gris)
                    .lineLimit(1)
                    .fixedSize()
            }
            if etat.aValider || repos != nil {
                HStack(spacing: 8) {
                    if etat.aValider {
                        BoutonActivite(titre: "Série faite", symbole: "checkmark", intention: ValiderSerieIntent(faites: etat.faites), plein: true)
                    }
                    if repos != nil {
                        BoutonActivite(titre: "+30 s", intention: AllongerReposIntent())
                        BoutonActivite(titre: "Passer", symbole: "forward.end.fill", intention: PasserReposIntent())
                    }
                }
            }
        }
        .padding(14)
    }
}
