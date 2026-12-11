import Foundation
import Observation

/// Ce que montre la vitrine du profil : les chiffres, la grille de régularité, les badges.
@MainActor
@Observable
public final class ModeleVitrine {
    public private(set) var chiffres = Vitrine.Chiffres(seances: 0, joursSuivis: 0, dAffilee: 0)
    public private(set) var regularite = Vitrine.Regularite(cases: [], suivis: 0, mois: [])
    /// Les badges de l'appli web (« En équipe » compte mes gymbros acceptés).
    public private(set) var badges: [Vitrine.Badge] = []

    @ObservationIgnored private let application: Application
    @ObservationIgnored private var biblio: (perso: [JSONValeur], communaute: [JSONValeur], corrections: [JSONValeur], biblio: Bibliotheque)?

    public init(application: Application) {
        self.application = application
        rafraichir()
    }

    public func rafraichir() {
        let coffre = application.depot?.coffre ?? Coffre()
        if biblio == nil || biblio!.perso != coffre.exercicesPerso || biblio!.communaute != coffre.communaute || biblio!.corrections != coffre.corrections {
            biblio = (coffre.exercicesPerso, coffre.communaute, coffre.corrections,
                      Bibliotheque(perso: coffre.exercicesPerso, communaute: coffre.communaute, corrections: coffre.corrections))
        }
        let calculs = Calculs(coffre: coffre, aujourdHui: application.aujourdHui())
        chiffres = calculs.chiffresVitrine()
        regularite = calculs.regularite()
        badges = calculs.badges(carnet: Carnet(coffre: coffre, biblio: biblio!.biblio), gymbros: application.gymbroAmis) + calculs.badgesDeSaison() + calculs.badgesDeVictoire()
    }
}
