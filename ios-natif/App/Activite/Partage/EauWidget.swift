import AppIntents
import Foundation

// Compilé dans l'app ET dans l'extension : le bouton « +250 ml » du widget. L'extension n'a pas les données du compte : elle garde
// l'eau dans le groupe partagé et l'ajoute au chiffre affiché ; l'app la note dans la journée à sa prochaine ouverture.

/// L'eau bue depuis le widget, en attendant l'app.
enum EauEnAttente {
    private static let debut = "eau-widget" + ResumeWidget.suffixe + "-"
    private static var reserve: UserDefaults? { UserDefaults(suiteName: ResumeWidget.groupe) }

    /// Une clé par verre : l'app et le widget peuvent y toucher en même temps sans en perdre un.
    static func ajouter(_ ml: Double, jour: String = ResumeWidget.jour(Date())) {
        reserve?.set([jour, "\(ml)"], forKey: debut + UUID().uuidString)
    }

    /// Ce qui attend, sans y toucher.
    static func attente(_ jour: String) -> Double { lire().filter { $0.jour == jour }.reduce(0) { $0 + $1.ml } }

    /// Prend ce qui attend, verre par verre : à noter dans la journée de chacun.
    static func prendre() -> [(jour: String, ml: Double)] {
        let tout = lire()
        for v in tout { reserve?.removeObject(forKey: v.cle) }
        return tout.map { ($0.jour, $0.ml) }
    }

    private static func lire() -> [(cle: String, jour: String, ml: Double)] {
        (reserve?.dictionaryRepresentation() ?? [:]).compactMap { cle, v in
            guard cle.hasPrefix(debut), let l = v as? [String], l.count == 2, let ml = Double(l[1]) else { return nil }
            return (cle, l[0], ml)
        }
    }
}

/// « + » à côté de l'eau, sur le widget : un verre de 250 ml, sans ouvrir l'app.
struct BoireIntent: AppIntent {
    static let title: LocalizedStringResource = "Boire 250 ml"
    static let description = IntentDescription("Ajoute un verre d'eau à ta journée depuis le widget.")
    static let isDiscoverable = false
    init() {}

    func perform() async throws -> some IntentResult {
        EauEnAttente.ajouter(250)
        // Le widget se redessine avec le nouveau chiffre ; un résumé d'hier n'est pas touché.
        if var r = ResumeWidget.lire(), r.jour == ResumeWidget.jour(Date()) {
            r.eauBue += 250
            r.ecrire()
        }
        return .result()
    }
}
