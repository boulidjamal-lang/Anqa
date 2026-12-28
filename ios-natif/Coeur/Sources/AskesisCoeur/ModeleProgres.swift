import Foundation
import Observation

/// L'onglet « Progrès », sans son dessin : la page (`Reperes` : où l'on en est, une phrase par sujet), le détail de chaque sujet sur la
/// période choisie, et les chiffres qu'on ouvre plus loin. Les écrans lisent cet état et appellent ces gestes.
@MainActor
@Observable
public final class ModeleProgres {
    /// La page : elle parle de maintenant, sans période.
    public private(set) var reperes: Reperes?
    /// Le détail de chaque ligne, sur la période.
    public private(set) var detailPoids: DetailPoids?
    public private(set) var detailRepas: DetailRepas?
    public private(set) var detailForce: DetailForce?
    public private(set) var detailCardio: DetailCardio?
    /// Les muscles travaillés ces 7 derniers jours, et le corps à dessiner.
    public private(set) var semaine: Carnet.CorpsSemaine?
    public private(set) var femme = false

    public private(set) var periode: PeriodeProgres
    /// « 8 nov. → 8 déc. · comparé aux 30 jours d'avant ».
    public private(set) var resume = ""
    /// Ses deux moitiés, pour l'en-tête : « 8 nov. → 8 déc. » et « comparé aux 30 jours d'avant ».
    public private(set) var plage = ""
    public private(set) var comparaison = ""
    /// « 30 jours » : la durée d'une plage choisie à la main.
    public private(set) var duree = ""
    /// Les jours de la période (pour les sélecteurs de date d'une plage choisie à la main).
    public private(set) var debut = ""
    public private(set) var fin = ""
    public private(set) var premierJour = ""
    public private(set) var synthese: ProgresResume?
    public private(set) var corps: ProgresCorps?
    public private(set) var repas: ProgresRepas?
    public private(set) var cardio: ProgresCardio?
    public private(set) var muscu: ProgresMuscu?
    /// Séries par muscle sur 8 semaines et semaine en cours : elles ne dépendent pas de la période.
    public private(set) var zones: ProgresZones?

    @ObservationIgnored private let application: Application
    @ObservationIgnored private var fuseau: TimeZone
    @ObservationIgnored private var series: SeriesProgres?
    @ObservationIgnored private var calculs: Calculs?
    @ObservationIgnored private var carnet: Carnet?
    @ObservationIgnored private var lecture: LectureProgres?
    /// Le sport dont l'allure est suivie dans le détail du cardio (gardé tant qu'il a des sorties sur la période).
    @ObservationIgnored private var sportAllure: String?
    /// L'exercice dont la progression est suivie dans le détail de la force (gardé tant qu'il a des séances sur la période).
    @ObservationIgnored private var exerciceSuivi: String?

    /// Les données d'un autre compte, montrées par l'Administration (lues, jamais écrites) ; `nil` : celles du compte.
    @ObservationIgnored private let coffreFourni: Coffre?
    /// Les données montrées.
    private var coffre: Coffre? { coffreFourni ?? application.depot?.coffre }
    /// Les données d'un autre compte : rien ne s'y modifie.
    public var lectureSeule: Bool { coffreFourni != nil }

    /// - Parameters:
    ///   - periode: la clé de la période gardée d'une ouverture à l'autre (« 30 » par défaut) ;
    ///   - coffre: les données d'un autre compte (Administration) ; `nil` pour celles du compte.
    public init(application: Application, periode: String = "30", fuseau: TimeZone = .current, coffre: Coffre? = nil) {
        self.application = application
        self.coffreFourni = coffre
        self.fuseau = fuseau
        self.periode = PeriodeProgres(cle: periode)
        rafraichir()
    }

    /// Relit les données (à appeler quand `application.version` bouge).
    public func rafraichir() {
        guard let coffre else {
            series = nil
            calculs = nil
            carnet = nil
            zones = nil
            lecture = nil
            reperes = nil
            detailPoids = nil
            detailRepas = nil
            detailForce = nil
            detailCardio = nil
            semaine = nil
            synthese = nil
            corps = nil
            repas = nil
            cardio = nil
            muscu = nil
            resume = ""
            plage = ""
            comparaison = ""
            return
        }
        let calculs = Calculs(coffre: coffre, aujourdHui: application.aujourdHui(), fuseau: fuseau)
        self.calculs = calculs
        let carnet = Carnet(coffre: coffre)
        self.carnet = carnet
        zones = carnet.progresZones(aujourdHui: application.aujourdHui())
        semaine = carnet.corpsSemaine(aujourdHui: application.aujourdHui())
        femme = coffre.profil["gender"] == .texte("f")
        let series = calculs.seriesProgres(), lecture = LectureProgres(calculs, series, carnet)
        self.series = series
        self.lecture = lecture
        reperes = lecture.page()
        recalculer()
    }

    private func recalculer() {
        guard let series else { return }
        let (s, e) = series.bornes(periode)
        resume = series.resume(periode)
        plage = series.plage(periode)
        comparaison = series.comparaison(periode)
        duree = series.duree(periode)
        debut = series.jour(s)
        fin = series.jour(e)
        premierJour = series.jour(0)
        detailPoids = lecture?.detailPoids(periode)
        detailRepas = lecture?.detailRepas(periode)
        detailForce = lecture?.detailForce(periode)
        detailCardio = lecture?.detailCardio(periode)
        if let calculs, let carnet { synthese = calculs.progresResume(series, periode, carnet: carnet) }
        corps = series.corps(s, e)
        repas = series.repas(periode, journees: coffre?.journees ?? [:], seuilProteines: calculs?.seuilProteines(series.dernierPoids) ?? 1.6)
        cardio = calculs?.progresCardio(series, periode, sport: sportAllure)
        sportAllure = cardio?.sport
        if let carnet {
            let auj = application.aujourdHui()
            muscu = carnet.progresMuscu(debut: periode == .tout ? "0000-01-01" : series.jour(s), fin: series.jour(e), exercice: exerciceSuivi,
                                                             poidsCorps: calculs?.dernierPoidsConnu(auj) ?? 70, aujourdHui: auj)
            exerciceSuivi = muscu?.exercice
        }
    }

    // MARK: Analyser ma période

    /// Ce qu'on demande à Hector sur la période affichée (`lancerAnalysePeriode`) : la question, et la consigne avec ses chiffres
    /// (nutrition, poids, activité, séances de musculation), ou la phrase qui dit pourquoi il n'y a rien à analyser.
    public func demandeAnalyse() -> (question: String, preparation: AnalysePeriode.Preparation)? {
        guard let series, let carnet else { return nil }
        let (s, e) = series.bornes(periode)
        let muscu = e >= 0 && e < series.taille ? carnet.comptePeriode(debut: periode == .tout ? "0000-01-01" : series.jour(s), fin: series.jour(e)) : (seances: 0, series: 0)
        return ("Analyse ma période : " + series.plage(periode),
                AnalysePeriode.preparer(series, de: s, a: e, seances: muscu.seances, seriesFaites: muscu.series))
    }

    /// Choisit l'exercice dont la progression est suivie (`afficherProgressionExercice`).
    public func choisir(exercice: String) {
        exerciceSuivi = exercice
        recalculer()
    }

    /// Choisit le sport dont l'allure est suivie (`choisirAllureCardio`).
    public func choisir(sport: String) {
        sportAllure = sport
        recalculer()
    }

    /// Change de période (`choisirPeriodeStats`).
    public func choisir(_ p: PeriodeProgres) {
        periode = p
        recalculer()
    }

    /// Passe à une plage choisie à la main, sur la période affichée.
    public func choisirPerso() {
        guard let series else { return }
        let (s, e) = series.bornes(periode)
        choisir(.perso(debut: s, fin: e))
    }

    /// Déplace le début ou la fin d'une plage choisie à la main ; les deux bouts ne se croisent pas : celui qu'on
    /// déplace pousse l'autre.
    public func regler(debut jour: String) { regler(jour, leDebut: true) }
    public func regler(fin jour: String) { regler(jour, leDebut: false) }

    private func regler(_ jour: String, leDebut: Bool) {
        guard let series, let ecart = Jours.ecart(de: series.jour(0), a: jour) else { return }
        let rang = max(0, min(series.taille - 1, ecart))
        var (s, e) = series.bornes(periode)
        if leDebut { s = rang; e = max(e, rang) } else { e = rang; s = min(s, rang) }
        choisir(.perso(debut: s, fin: e))
    }

    // MARK: Ce qu'on peut noter depuis Progrès

    /// Laisse l'objectif suivre la balance (le conseil « Laisse l'app ajuster »).
    public func suivreLaBalance() {
        guard !lectureSeule else { return }
        application.depot?.suivreLaBalance(true)
        rafraichir()
    }

    /// Le poids visé, prêt à être réglé.
    public func saisiePoidsVise() -> SaisieRapide? {
        guard !lectureSeule else { return nil }
        let auj = application.aujourdHui()
        return application.depot?.saisieRapide(.poidsVise, jour: auj, aujourdHui: auj)
    }

    /// La pesée du jour, prête à être saisie.
    public func saisiePoids() -> SaisieRapide? {
        guard !lectureSeule else { return nil }
        let auj = application.aujourdHui()
        return application.depot?.saisieRapide(.poids, jour: auj, aujourdHui: auj)
    }

    /// Enregistre une saisie rapide — sauf valeur impossible (refus) ou étonnante (question : `verifie` la confirme).
    public func valider(_ s: SaisieRapide, verifie: Bool = false) -> Depot.SuiteSaisie {
        guard !lectureSeule, let depot = application.depot else { return .invalide }
        let auj = application.aujourdHui()
        let suite = depot.valider(s, jour: auj, aujourdHui: auj, verifie: verifie)
        rafraichir()
        return suite
    }

    /// Vingt semaines de jours notés et d'objectifs atteints.
    public func regularite() -> Vitrine.Regularite? { calculs?.regularite() }

    /// La séance la plus récente d'un programme, en détail (la fenêtre d'un programme, dans Progrès › Force).
    public func detailDernierePassage(_ programme: ProgresMuscu.Programme) -> Carnet.DetailSeance? {
        guard let c = carnet, c.historique.indices.contains(programme.rangDerniere) else { return nil }
        return c.detail(seance: programme.rangDerniere, fuseau: fuseau)
    }

    /// La fenêtre « Mesures » d'aujourd'hui : le poids, la composition, les mensurations.
    public func mesures() -> SaisieMesures? {
        guard !lectureSeule else { return nil }
        let auj = application.aujourdHui()
        return application.depot?.ouvrirMesures(jour: auj, aujourdHui: auj)
    }

    /// Enregistre les mesures — sauf valeur impossible (refus) ou étonnante (question : `verifie` la confirme).
    @discardableResult
    public func enregistrer(_ s: SaisieMesures, verifie: Bool = false) -> Depot.SuiteSaisie {
        guard !lectureSeule, let depot = application.depot else { return .invalide }
        let suite = depot.valider(s, aujourdHui: application.aujourdHui(), verifie: verifie)
        rafraichir()
        return suite
    }
}
