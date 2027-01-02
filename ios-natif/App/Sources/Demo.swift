#if DEBUG
import Foundation
import AskesisCoeur

/// L'app lancée par la chaîne de compilation pour ses captures d'écran (« -demo repas ») : un compte de
/// démonstration, sans réseau ni vrai compte. N'existe pas dans l'app distribuée.
struct Demo {
    let ecran: String

    private static let cleRouverte = "demo-rouverte"

    /// Lue une seule fois : la relecture ne trouverait plus la marque laissée pour l'app rouverte.
    static func demandee() -> Demo? { lue }

    private static let lue: Demo? = {
        let arguments = ProcessInfo.processInfo.arguments
        if let i = arguments.firstIndex(of: "-demo"), i + 1 < arguments.count {
            UserDefaults.standard.set(arguments[i + 1] == "notification", forKey: cleRouverte)
            return Demo(ecran: arguments[i + 1])
        }
        // L'app du test fermée, puis rouverte par sa notification : iOS la lance sans argument, elle revient sur un compte de
        // démonstration, sa séance en cours, à l'écran du jour.
        guard UserDefaults.standard.bool(forKey: cleRouverte) else { return nil }
        UserDefaults.standard.removeObject(forKey: cleRouverte)
        return Demo(ecran: "notification-rouverte")
    }()

    /// « notification » : les vraies notifications de l'iPhone et l'heure qui passe, pour le test qui les touche.
    var notifications: Bool { ["notification", "notification-rouverte"].contains(ecran) }

    @MainActor
    func application() async -> Application {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("demonstration-\(UUID().uuidString)", isDirectory: true)
        // Ce que l'iPhone laisse passer : tout, sauf là où l'on photographie l'avertissement.
        if !notifications { SuiviNotifications.partage.figer(ecran == "notifications-coupees" ? EtatNotifications(autorisation: .refusee, activites: false) : EtatNotifications()) }
        switch ecran {
        case "notification", "notification-rouverte":
            let a = await Demonstration.application(dossier: dossier, horloge: { Date().timeIntervalSince1970 })
            if ecran == "notification-rouverte" { a.entrainement?.demarrer(programme: "p-haut") }
            return a
        // La visite guidée d'un écran.
        case let e where e.hasPrefix("visite-"):
            let a = await Demonstration.application(dossier: dossier)
            a.revoirVisites()
            return a
        // Un compte tout neuf : le questionnaire s'ouvre tout seul, et « Commencer » mène à Jour.
        case "nouveau":
            let a = await Demonstration.application(dossier: dossier)
            a.depot?.modifierProfil { $0 = [:] }
            return a
        case "connexion", "creation", "oubli", "presentation", "presentation1", "presentation2", "presentation3": return await Demonstration.application(dossier: dossier, connectee: false)
        case "accord": return await Demonstration.application(dossier: dossier, accord: false)
        case "profil-ia", "analyse-apple", "ia-serveur", "olive", "olive-ajout", "olive-ajouts", "analyse-periode", "ajout-mesure":
            // Apple Intelligence est « là » : un faux moteur répond à sa place (un simulateur n'en a pas). « ia-serveur » : avec
            // le modèle des serveurs privés d'Apple. L'IA en ligne est coupée, comme dans l'app.
            let a = await Demonstration.application(dossier: dossier, iaEnLigne: false)
            let serveur = ecran == "ia-serveur"
            if serveur {
                ServeurApple.demonstration = ServeurApple.Etat(choisi: true, texte: "Plus précis que le modèle de ton iPhone, qui prend le relais sans réseau. Dernière réponse : aujourd'hui à 12:04.")
            }
            a.moteurLocal = MoteurDemo(serveur: serveur)
            await a.majMoteurIA()
            return a
        case "ia-absente":
            // Un iPhone sans Apple Intelligence, l'IA en ligne coupée : pas d'IA, et la page des réglages le dit.
            let a = await Demonstration.application(dossier: dossier, iaEnLigne: false)
            await a.majMoteurIA()
            return a
        case "seance-corps", "seance-femme":
            // Le dimanche : les séances de la semaine colorent le corps, homme ou femme.
            return await Demonstration.application(dossier: dossier, femme: ecran == "seance-femme", jour: "2026-12-06")
        case let e where e.hasPrefix("progres-"):
            // Un compte dans un cas particulier (« progres-vite », « progres-vite.repas ») ; Hector y répond.
            let a = await Demonstration.application(dossier: dossier, iaEnLigne: false, progres: String(e.dropFirst("progres-".count).prefix { $0 != "." }))
            a.moteurLocal = MoteurDemo()
            await a.majMoteurIA()
            return a
        case let e where e.hasPrefix("admin") || e == "annonce":
            // Le compte est administrateur : l'Administration, ses comptes, ses chiffres, un message à tous.
            return await Demonstration.application(dossier: dossier, admin: true)
        default: return await Demonstration.application(dossier: dossier)
        }
    }
}

/// Un faux Apple Intelligence pour les captures : des réponses toutes faites, sans modèle.
struct MoteurDemo: MoteurLocalIA {
    var serveur = false
    func etat() async -> EtatMoteurLocal { EtatMoteurLocal(appareil: true, vision: serveur, serveur: serveur) }
    func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
        "{\"type\": \"recette\", \"nom\": \"Bol de riz poulet curry\", \"aliments\": [{\"name\": \"Riz basmati\", \"grams\": 200, \"marge\": 10, \"kcal100\": 130, \"p100\": 2.7, \"c100\": 28, \"f100\": 0.3, \"x\": -1, \"y\": -1}, {\"name\": \"Poulet\", \"grams\": 150, \"marge\": 15, \"kcal100\": 165, \"p100\": 31, \"c100\": 0, \"f100\": 3.6, \"x\": -1, \"y\": -1}, {\"name\": \"Sauce curry\", \"grams\": 50, \"marge\": 25, \"kcal100\": 110, \"p100\": 2, \"c100\": 8, \"f100\": 7, \"x\": -1, \"y\": -1}]}"
    }
    func choisir(consigne: String) async throws -> String { "{\"choix\": []}" }
    func repondre(consigne: String) async throws -> String {
        // La conversation avec Hector : une réponse d'ami coach, appuyée sur la journée.
        if consigne.contains("tu parles en tant qu'Hector") {
            return "Hector : Ce soir, vise environ 40 g de protéines : un pavé de saumon, une belle portion de riz et des légumes, et tu boucles ta journée pile dans ta cible. Après ta séance, un grand verre d'eau et tu es au top !"
        }
        return "Journée bien tenue : tu es dans ta cible."
    }

    /// La conversation d'Hector des captures : elle passe par l'outil qui lit la journée, comme le vrai modèle le ferait.
    @MainActor func converser(instructions: String, outils: [OutilOlive], ajout: AjoutOlive?) -> ConversationIA? { ConversationDemo(outils: outils, ajout: ajout) }
}

@MainActor
final class ConversationDemo: ConversationIA {
    let outils: [OutilOlive]
    let ajout: AjoutOlive?

    init(outils: [OutilOlive], ajout: AjoutOlive?) {
        self.outils = outils
        self.ajout = ajout
    }

    /// Le point du moment arrive à part, comme pour le vrai modèle.
    func repondre(_ message: String, etat: String) async throws -> String { try await repondre(message) }

    func repondre(_ message: String) async throws -> String {
        // L'analyse d'une période (Progrès) : la consigne de l'app, ses chiffres dedans.
        if message.hasPrefix("Tu es un coach nutrition et préparateur physique.") {
            return "Ton poids descend doucement, à peu près comme tes calories le laissaient prévoir : tout est cohérent. Ta vraie force, c'est la régularité, presque tous tes jours sont notés et tes séances reviennent chaque semaine. Deux choses à viser maintenant : 15 g de protéines de plus par jour (un skyr au goûter suffit), et 1 500 pas de plus les jours sans séance. On commence par laquelle ?"
        }
        // « Ajoute… » : la carte à confirmer, comme le vrai modèle l'appellerait.
        if message.lowercased().hasPrefix("ajoute"), let ajout {
            _ = await ajout.proposer(DemandeAjout(nom: "Frites", grammes: 150, repas: "déjeuner", kcal100: 312, proteines100: 3.4, glucides100: 41, lipides100: 15))
            guard message.contains(",") else { return "Je te le prépare juste en dessous : vérifie la quantité, puis touche « Ajouter »." }
            // Plusieurs aliments : un appel pour chacun, coup sur coup.
            _ = await ajout.proposer(DemandeAjout(nom: "Steak haché", grammes: 125, repas: "déjeuner", kcal100: 172, proteines100: 20, glucides100: 0, lipides100: 10))
            _ = await ajout.proposer(DemandeAjout(nom: "Compote de pommes", grammes: 100, repas: "déjeuner", kcal100: 68, proteines100: 0.3, glucides100: 16, lipides100: 0.2))
            return "Voilà tes trois cartes juste en dessous : vérifie les quantités, puis touche « Ajouter » sur chacune."
        }
        let journee = await outils.first { $0.nom == "voirJournee" }?.lire(0) ?? ""
        let total = journee.split(separator: "\n").first { $0.hasPrefix("Total : ") }.map { String($0.dropFirst(8).prefix { $0 != ";" }).trimmingCharacters(in: .whitespaces) } ?? "ta journée"
        return "J'ai jeté un œil à ta journée : \(total). Ce soir, un pavé de saumon, une belle portion de riz et des légumes, et tu boucles pile dans ta cible. Tu t'entraînes avant ou après ?"
    }
}
#endif
