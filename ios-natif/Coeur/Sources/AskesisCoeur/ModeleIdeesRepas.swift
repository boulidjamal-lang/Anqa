import Foundation
import Observation

/// « Idées de l'IA selon mes macros » : deux idées de repas qui complètent ce qu'il reste à manger, pour un repas d'un jour
/// (`chercherRecettesMacros`). Affichées avec leurs macros ; les ingrédients se déplient d'un toucher.
@MainActor
@Observable
public final class ModeleIdeesRepas {
    public enum Etat: Equatable, Sendable {
        case repos
        case enCours
        case idees([IdeesRepas.Idee])
        /// La réponse brute de l'IA quand elle n'a pas donné de JSON, une erreur, ou « objectif atteint ».
        case texte(String)
    }

    public let jour: String
    public let repas: String?
    public private(set) var etat = Etat.repos
    /// L'idée dont les ingrédients sont dépliés.
    public private(set) var ideeOuverte: Int?
    /// « L'IA n'est pas activée sur ton compte. » : à dire dans une alerte.
    public private(set) var alerteIA: String?
    @ObservationIgnored private let application: Application

    public init(application: Application, jour: String, repas: String?) {
        self.application = application
        self.jour = jour
        self.repas = repas
    }

    public func oublierAlerteIA() { alerteIA = nil }

    public func chercher() async {
        guard let depot = application.depot, let client = application.clientIA else { return }
        if client.etat?.pret != true { await client.verifierEtat() }
        guard client.etat?.pret == true else {
            alerteIA = "L'IA n'est pas activée sur ton compte."
            return
        }
        switch IdeesRepas.preparer(Calculs(coffre: depot.coffre, aujourdHui: application.aujourdHui()), jour: jour, repas: repas) {
        case .rien(let phrase):
            etat = .texte(phrase)
        case .consigne(let consigne):
            etat = .enCours
            ideeOuverte = nil
            do {
                switch IdeesRepas.lire(try await client.generer(consigne, tache: "recettes")) {
                case .idees(let l): etat = .idees(l)
                case .brut(let t): etat = .texte(t)
                }
            } catch let erreur as ErreurIA {
                etat = .texte(erreur.affiche)
            } catch {
                etat = .texte("Erreur Gemini : \(error)")
            }
        }
    }

    /// Déplie les ingrédients d'une idée, ou les replie (`basculerIdeeRecette`).
    public func basculer(_ rang: Int) { ideeOuverte = ideeOuverte == rang ? nil : rang }
}
