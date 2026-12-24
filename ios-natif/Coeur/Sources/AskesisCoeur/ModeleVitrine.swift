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
    /// Le palier et la saison en cours, et le plus haut palier atteint (il ouvre les cadres d'avatar).
    public private(set) var palier = 0
    public private(set) var saisonNom = ""
    public private(set) var palierMax = 0
    /// Le cadre de mon avatar (celui choisi, sinon le plus beau débloqué).
    public private(set) var cadre: String?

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
        let passe = calculs.passeSaison(), passees = calculs.saisonsPassees()
        palier = passe.palier
        saisonNom = passe.saison.nom
        palierMax = calculs.palierMax(passe, passees: passees)
        cadre = application.monCadre(calculs, palierMax: palierMax)
        badges = calculs.badges(carnet: Carnet(coffre: coffre, biblio: biblio!.biblio), gymbros: application.gymbroAmis) + calculs.badgesDeSaison(passe, passees: passees) + calculs.badgesDeVictoire()
    }
}
