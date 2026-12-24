import Foundation

/// Moi : « Signaler un problème » (le message arrive dans Administration › Erreurs) et « Exporter mes données ».
extension Application {
    /// Envoie un problème décrit par la personne : une ligne de `erreurs_appli`, de type « signalement », avec l'écran,
    /// l'appareil et la version. `nil` : envoyé ; sinon ce qu'il faut dire.
    public func signalerProbleme(_ texte: String, ecran: String = "moi") async -> String? {
        let t = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "Décris le problème en quelques mots." }
        guard etat == .connectee, !utilisateur.isEmpty else { return "Connecte-toi pour envoyer ton message." }
        do {
            let s = try await compte.serveur()
            try await s.insererAdmin("erreurs_appli", [
                "utilisateur": .texte(utilisateur), "type": "signalement", "message": .texte(String(t.prefix(1000))),
                "ecran": .texte(ecran), "appareil": .texte(Application.plateformeAppareil), "version": .texte(Application.versionAppli),
            ])
            return nil
        } catch {
            if case .reseau? = error as? ErreurServeur { return "Pas de réseau : ton message n'est pas parti, réessaie plus tard." }
            return "Ton message n'est pas parti, réessaie plus tard."
        }
    }

    /// « Exporter mes données » : le profil, les journées (repas, eau, pas, pesées), les programmes, les séances et les
    /// exercices personnels, en JSON lisible ; `nil` sans compte ouvert.
    public func exportDonnees() -> Data? {
        guard let c = depot?.coffre else { return nil }
        let objet: JSONValeur = .objet([
            "application": "Askēsis",
            "version": .texte(Application.versionAppli),
            "exporte_le": .texte(Application.instantISO(horloge())),
            "profil": .objet(c.profil),
            "journees": .objet(c.journees),
            "programmes": .liste(c.programmes),
            "seances": .liste(c.seances),
            "exercices_perso": .liste(c.exercicesPerso),
        ])
        let brut = Data(objet.json.utf8)
        guard let o = try? JSONSerialization.jsonObject(with: brut),
              let lisible = try? JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .sortedKeys]) else { return brut }
        return lisible
    }

    /// Le nom du fichier exporté : « askesis-2026-12-17.json ».
    public var nomExport: String { "askesis-\(aujourdHui()).json" }
}
