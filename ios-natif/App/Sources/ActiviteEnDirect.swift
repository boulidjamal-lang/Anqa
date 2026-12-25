import ActivityKit
import AskesisCoeur
import Foundation
import OSLog
import SwiftUI

extension SeanceAttributs.ContentState {
    init(_ e: Entrainement.EtatActivite) {
        self.init(exercice: e.exercice, serie: e.serie, cible: e.cible, progression: e.progression, avancement: e.avancement,
                  debutRepos: e.debutRepos.map { Date(timeIntervalSince1970: $0) }, finRepos: e.finRepos.map { Date(timeIntervalSince1970: $0) },
                  aValider: e.aValider, faites: e.faites)
    }
}

/// L'activité en direct de la séance (écran verrouillé, Dynamic Island) : elle démarre avec la séance, suit chaque série
/// et chaque repos, s'arrête à la fin. Ses trois boutons arrivent ici, même app fermée (iOS la relance en arrière-plan).
@MainActor
final class ActiviteEnDirect {
    static let partagee = ActiviteEnDirect()
    /// Dans le journal de l'iPhone : la carte demandée ou refusée, et ce que portait la carte touchée (des nombres seulement).
    private static let journal = Logger(subsystem: "com.jambou.askesis", category: "seance-en-direct")

    /// Le dernier état envoyé, pour ne mettre l'activité à jour que quand il change (l'app le donne chaque seconde).
    private var envoye: SeanceAttributs.ContentState?
    private var titreEnvoye: String?
    /// Les mises à jour, l'une après l'autre (deux demandes en même temps feraient deux activités).
    private var file: Task<Void, Never>?
    /// L'iPhone a refusé la dernière demande (app pas encore à l'écran, activités en direct coupées dans les Réglages) : elle
    /// est refaite au retour dans l'app. Sans cela, la séance n'arrivait sur l'écran verrouillé qu'à la série suivante.
    private var aRedemander = false
    /// Le modèle des gestes quand l'écran Séance n'a pas été ouvert (app relancée par un bouton de l'écran verrouillé).
    private var modele: ModeleSeance?

    /// Branche la séance de l'app et les boutons de l'écran verrouillé.
    func brancher(_ demarrage: Demarrage) {
        ActionsSeance.faire = { [weak self] geste, faites in await self?.faire(geste, faites, demarrage) }
    }

    func suivre(_ application: Application) {
        application.surSeance = { [weak self] etat in self?.maj(etat) }
    }

    /// Un bouton de l'écran verrouillé, et les séries déjà faites sur la carte touchée.
    private func faire(_ geste: GesteSeance, _ faites: Int?, _ demarrage: Demarrage) async {
        await demarrage.preparer()
        guard let application = demarrage.application else { return }
        // Relancée en arrière-plan, l'app relit d'abord le compte gardé sur l'iPhone.
        for _ in 0..<25 where application.entrainement == nil {
            try? await Task.sleep(for: .milliseconds(200))
        }
        guard application.entrainement != nil else { return }
        let m = modele ?? ModeleSeance(application: application)
        modele = m
        m.rafraichir()
        switch geste {
        case .valider:
            let seance = m.etatActivite()?.faites ?? -1, comptee = m.validerSerieAFaire(faites: faites)
            Self.journal.notice("série faite : carte à \(faites ?? -1), séance à \(seance), \(comptee ? "comptée" : "carte dépassée", privacy: .public)")
            // Rien de compté, la carte touchée est dépassée (second appui, ou série cochée à l'instant dans l'app) : elle est redessinée.
            if !comptee {
                envoye = nil
                maj(m.etatActivite())
            }
        case .allonger: m.allongerRepos()
        case .passer: m.passerRepos()
        }
        // L'écran Séance, s'il est ouvert, relit la séance (`version`) ; l'activité a déjà reçu le nouvel état.
        application.signalerChangementSeance()
        await file?.value
    }

    /// Le nouvel état de la séance (`nil` : plus de séance en cours).
    func maj(_ etat: Entrainement.EtatActivite?) {
        let contenu = etat.map(SeanceAttributs.ContentState.init)
        if contenu == envoye && etat?.titre == titreEnvoye && (contenu != nil || Activity<SeanceAttributs>.activities.isEmpty) { return }
        envoye = contenu
        titreEnvoye = etat?.titre
        let avant = file
        file = Task {
            await avant?.value
            aRedemander = !(await Self.appliquer(titre: etat?.titre, contenu: contenu))
        }
    }

    /// Au retour dans l'app : ce que l'iPhone avait refusé est redemandé.
    func auPremierPlan(_ etat: Entrainement.EtatActivite?) {
        guard aRedemander else { return }
        envoye = nil
        maj(etat)
    }

    /// Rend `false` quand l'iPhone n'a pas voulu montrer la séance.
    private static func appliquer(titre: String?, contenu: SeanceAttributs.ContentState?) async -> Bool {
        let actives = Activity<SeanceAttributs>.activities
        guard let titre, let contenu else {
            for a in actives { await a.end(nil, dismissalPolicy: .immediate) }
            return true
        }
        // À la fin du repos, l'état est périmé : l'écran verrouillé retire le repos tout seul, même app endormie.
        let perime = contenu.finRepos.flatMap { $0 > Date() ? $0 : nil }
        let nouveau = ActivityContent(state: contenu, staleDate: perime)
        // « Périmée » : son repos est fini, mais elle est toujours là. La refaire (au lieu de la mettre à jour) la faisait
        // disparaître quand « Série faite » était touché sur l'écran verrouillé : app fermée, iOS n'en crée pas de nouvelle.
        if let a = actives.first(where: { $0.attributes.titre == titre && ($0.activityState == .active || $0.activityState == .stale) }) {
            await a.update(nouveau)
            for autre in actives where autre.id != a.id { await autre.end(nil, dismissalPolicy: .immediate) }
            return true
        }
        for a in actives { await a.end(nil, dismissalPolicy: .immediate) }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
        // Seulement app ouverte (iOS refuse en arrière-plan) : la séance se démarre de toute façon dans l'app.
        do {
            _ = try Activity.request(attributes: SeanceAttributs(titre: titre), content: nouveau, pushType: nil)
            SuiviNotifications.partage.refusActivite = nil
            journal.notice("carte demandée")
            return true
        } catch {
            // Les réglages musculation le disent : sans cela, rien n'expliquait l'écran verrouillé vide.
            SuiviNotifications.partage.refusActivite = "Refusée par l'iPhone : " + error.localizedDescription
            journal.error("carte refusée : \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
            return false
        }
    }
}

/// Pour les captures : l'activité en direct telle que l'écran verrouillé la montre (sur un fond sombre), et sa version
/// à la fin du repos.
struct ApercuVerrou: View {
    let etat: Entrainement.EtatActivite?

    var body: some View {
        VStack(spacing: 18) {
            Text("12:41").font(.system(size: 76, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.9))
            if let etat {
                let contenu = SeanceAttributs.ContentState(etat)
                VueVerrouSeance(titre: etat.titre, etat: contenu)
                    .background(CouleursActivite.fond, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                VueVerrouSeance(titre: etat.titre, etat: contenu, perime: true)
                    .background(CouleursActivite.fond, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(red: 0.17, green: 0.14, blue: 0.12), Color(red: 0.38, green: 0.32, blue: 0.26)], startPoint: .top, endPoint: .bottom))
    }
}
