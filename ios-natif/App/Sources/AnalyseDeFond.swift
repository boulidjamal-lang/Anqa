import Foundation
import UIKit
import BackgroundTasks
import UserNotifications
import AskesisCoeur

/// L'analyse IA d'un repas continue quand on quitte l'app.
///
/// - iOS 26 et plus : une tâche « continuée » garde l'app éveillée jusqu'à la fin de l'analyse, avec sa progression affichée
///   par l'iPhone (écran verrouillé, île dynamique). Avant iOS 26 : l'iPhone laisse une trentaine de secondes.
/// - Fenêtre refermée pendant une analyse en ligne : le serveur la poursuit ; la tâche le suit jusqu'au résultat.
/// - Finie alors que l'app n'est pas à l'écran : une notification le dit ; la toucher rouvre l'app sur Repas, où l'analyse
///   attend (dans sa fenêtre, ou annoncée en haut de l'écran).
/// L'analyse en ligne continue de toute façon au serveur, même app fermée : son résultat est annoncé au retour.
@MainActor
final class AnalyseDeFond {
    static let partagee = AnalyseDeFond()
    /// Les identifiants permis dans le fichier d'informations de l'app (`BGTaskSchedulerPermittedIdentifiers`).
    static let prefixe = (Bundle.main.bundleIdentifier ?? "com.jambou.askesis.natif") + ".analyse"

    private var enCours = false
    private var tacheUIKit: UIBackgroundTaskIdentifier = .invalid
    /// Termine la tâche continuée (succès ou non).
    private var finTache: ((Bool) -> Void)?
    private var progression: Task<Void, Never>?
    private var expiree = false

    /// L'analyse commence (fenêtre ouverte, app à l'écran) : la tâche continuée est demandée.
    func commencer() {
        terminerTaches(succes: false)
        enCours = true
        expiree = false
        if #available(iOS 26.0, *) { demanderTacheContinuee() }
    }

    @available(iOS 26.0, *)
    private func demanderTacheContinuee() {
        let id = Self.prefixe + "." + UUID().uuidString
        _ = BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: .main) { tache in
            guard let tache = tache as? BGContinuedProcessingTask else {
                tache.setTaskCompleted(success: false)
                return
            }
            MainActor.assumeIsolated { AnalyseDeFond.partagee.prendre(tache) }
        }
        let demande = BGContinuedProcessingTaskRequest(identifier: id, title: "Analyse de ton repas", subtitle: "L'IA reconnaît les aliments…")
        // Pas de file d'attente : une analyse se fait maintenant ou pas du tout (le temps d'arrière-plan prend le relais).
        demande.strategy = .fail
        try? BGTaskScheduler.shared.submit(demande)
    }

    @available(iOS 26.0, *)
    private func prendre(_ tache: BGContinuedProcessingTask) {
        guard enCours else {
            tache.setTaskCompleted(success: true)
            return
        }
        tache.progress.totalUnitCount = 100
        tache.progress.completedUnitCount = 5
        tache.expirationHandler = {
            // L'iPhone reprend la main : l'analyse en ligne continue au serveur, son résultat sera annoncé au retour.
            Task { @MainActor in AnalyseDeFond.partagee.expirer() }
        }
        finTache = { ok in
            tache.progress.completedUnitCount = 100
            tache.setTaskCompleted(success: ok)
        }
        // Une IA ne dit pas où elle en est : la barre avance doucement, sans jamais finir avant le résultat.
        progression = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                let fait = tache.progress.completedUnitCount
                if fait < 92 { tache.progress.completedUnitCount = fait + (fait < 60 ? 3 : 1) }
            }
        }
    }

    private func expirer() {
        expiree = true
        progression?.cancel()
        progression = nil
        finTache = nil
    }

    /// L'app passe en arrière-plan pendant l'analyse : sans tâche continuée (avant iOS 26, ou refusée), le temps que
    /// l'iPhone accorde.
    func enArrierePlan() {
        guard enCours, finTache == nil, tacheUIKit == .invalid else { return }
        tacheUIKit = UIApplication.shared.beginBackgroundTask(withName: "analyse-ia") {
            Task { @MainActor in AnalyseDeFond.partagee.finirTempsUIKit() }
        }
    }

    private func finirTempsUIKit() {
        guard tacheUIKit != .invalid else { return }
        UIApplication.shared.endBackgroundTask(tacheUIKit)
        tacheUIKit = .invalid
    }

    /// L'analyse a rendu la main (`ModeleAnalyseIA.analyser`) : son résultat, son erreur, ou la fenêtre refermée pendant
    /// une analyse en ligne, qu'on suit alors au serveur.
    func apres(_ modele: ModeleAnalyseIA, application: Application) async {
        guard enCours else { return }
        switch modele.etat {
        case .resultat:
            terminer(succes: true, titre: "Ton analyse de repas est prête", texte: "Touche pour vérifier les aliments et les ajouter.")
        case .saisie:
            if let e = modele.erreur, e != "Analyse arrêtée." {
                terminer(succes: false, titre: "L'analyse de ton repas n'a pas abouti", texte: e)
            } else {
                terminer(succes: false, titre: nil, texte: nil)
            }
        case .analyse:
            if application.analyseEnSuspens { await suivreAuServeur(application) } else { terminer(succes: false, titre: nil, texte: nil) }
        }
    }

    /// La fenêtre est refermée, l'analyse continue au serveur : on la suit jusqu'au résultat (dix minutes au plus).
    private func suivreAuServeur(_ application: Application) async {
        for _ in 0..<120 {
            if expiree || !enCours { return }
            await application.verifierSuiviIA()
            if application.analysePrete != nil {
                terminer(succes: true, titre: "Ton analyse de repas est prête", texte: "Touche pour la voir et ajouter les aliments.")
                return
            }
            if let info = application.infoIA {
                terminer(succes: false, titre: "Analyse de ton repas", texte: info)
                return
            }
            if !application.analyseEnSuspens {
                terminer(succes: false, titre: nil, texte: nil)
                return
            }
            try? await Task.sleep(for: .seconds(5))
        }
        terminer(succes: false, titre: nil, texte: nil)
    }

    /// Fin : la tâche se termine ; si l'app n'est pas à l'écran, une notification dit ce qui s'est passé.
    private func terminer(succes: Bool, titre: String?, texte: String?) {
        guard enCours else { return }
        enCours = false
        if let titre, let texte, UIApplication.shared.applicationState != .active {
            let contenu = UNMutableNotificationContent()
            contenu.title = titre
            contenu.body = texte
            contenu.sound = .default
            contenu.userInfo = ["rappel": "analyse"]
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "analyse-ia", content: contenu, trigger: nil)) { _ in }
        }
        terminerTaches(succes: succes)
    }

    private func terminerTaches(succes: Bool) {
        progression?.cancel()
        progression = nil
        finTache?(succes)
        finTache = nil
        finirTempsUIKit()
    }
}
