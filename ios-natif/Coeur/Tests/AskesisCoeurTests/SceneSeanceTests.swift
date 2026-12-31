import XCTest
@testable import AskesisCoeur

/// L'écran de la séance, un exercice à la fois : ce qu'il montre, le repos en grand, la suite, et se promener sans perdre le fil.
@MainActor
final class SceneSeanceTests: XCTestCase {
    override func setUp() async throws { Regles.natives = true }
    override func tearDown() async throws { Regles.natives = false }

    private func serie(_ poids: Double, _ reps: Double, _ technique: String? = nil) -> JSONValeur {
        ["poids": .nombre(poids), "reps": .nombre(reps), "technique": technique.map { .texte($0) } ?? .nul]
    }

    /// Une séance démarrée depuis un programme, et de quoi avancer l'horloge (secondes).
    private func seance(_ exercices: [JSONValeur], reglage: (inout Coffre) -> Void = { _ in }) -> (Entrainement, (Double) -> Void) {
        var horloge = 1_000_000_000_000.0
        var coffre = Coffre()
        coffre.programmes = [["id": "p", "nom": "Haut", "exercices": .liste(exercices)]]
        reglage(&coffre)
        let depot = Depot(coffre: coffre)
        depot.maintenant = { horloge }
        depot.aujourdHui = { "2026-12-27" }
        let e = Entrainement(depot: depot)
        XCTAssertTrue(e.demarrer(programme: "p"))
        return (e, { horloge += $0 * 1000 })
    }

    private var deux: [JSONValeur] {
        [["exerciceId": "e1", "supersetSuivant": false, "plage": "8-12", "series": [serie(60, 8), serie(62.5, 8)]],
         ["exerciceId": "e42", "supersetSuivant": false, "series": [serie(10, 12), serie(10, 12)]]]
    }

    private func grand(_ s: Entrainement.Scene?) -> Entrainement.GrandRepos? { if case .enGrand(let g)? = s?.repos { return g } else { return nil } }

    func testLaPremiereSerie() async {
        let (e, _) = seance(deux)
        guard let s = e.scene() else { return XCTFail("pas d'écran") }
        XCTAssertEqual(s.titre, "Haut")
        XCTAssertEqual(s.place, "1/2")
        XCTAssertEqual(s.exercice?.rang, 0)
        XCTAssertEqual(s.serie, 0)
        XCTAssertEqual(s.pave?.titre, "Série 1")
        XCTAssertEqual(s.pastilles.map(\.titre), ["Série 1", "Série 2"])
        XCTAssertEqual(s.pastilles.map(\.valeur), ["60 × 8", "62,5 × 8"])
        XCTAssertEqual(s.pastilles.map(\.choisie), [true, false])
        XCTAssertEqual(s.segments.map(\.part), [0, 0])
        XCTAssertEqual(s.segments.map(\.courant), [true, false])
        XCTAssertNil(s.avant)
        XCTAssertEqual(s.apres?.exerciceId, "e42")
        XCTAssertEqual(s.repos, .aucun)
        XCTAssertTrue(s.resteAFaire)
        XCTAssertFalse(s.ailleurs)
        XCTAssertTrue(s.sousTitre.hasPrefix("Pectoraux"), s.sousTitre)
        XCTAssertTrue(s.sousTitre.hasSuffix(" · 8 à 12 reps"), s.sousTitre)
    }

    func testLeReposEnGrandPuisLaSuite() async {
        let (e, avancer) = seance(deux)
        _ = e.valider(0, 0)
        guard let g = grand(e.scene()) else { return XCTFail("pas de repos") }
        XCTAssertEqual(g.faite, "Série 1 faite · 60 kg × 8")
        XCTAssertEqual(g.ensuite, "Ensuite : série 2")
        XCTAssertEqual(g.detail, "62,5 kg × 8")
        XCTAssertEqual(g.duree, "sur 1:30")
        XCTAssertEqual(e.compteRepos(), Entrainement.CompteRepos(chrono: "1:30", part: 0, fini: false))
        avancer(30)
        XCTAssertEqual(e.compteRepos()?.chrono, "1:00")
        XCTAssertEqual(e.compteRepos()?.part ?? 0, 1.0 / 3, accuracy: 0.001)
        // Fini : la série suivante, et depuis combien de temps.
        avancer(68)
        guard let apres = e.scene() else { return XCTFail("pas d'écran") }
        XCTAssertEqual(apres.repos, .fini)
        XCTAssertEqual(apres.serie, 1)
        XCTAssertEqual(e.compteRepos(), Entrainement.CompteRepos(chrono: "+0:08", part: 1, fini: true))
        // Deux minutes plus tard, on n'en parle plus.
        avancer(120)
        e.tic()
        XCTAssertEqual(e.scene()?.repos, .aucun)
        XCTAssertNil(e.compteRepos())
    }

    /// Après la dernière série d'un exercice, le repos annonce l'exercice suivant ; il ne s'affichait pas.
    func testLeReposAvantLExerciceSuivant() async {
        let (e, avancer) = seance(deux)
        _ = e.valider(0, 0); avancer(95)
        _ = e.valider(0, 1)
        guard let s = e.scene(), let g = grand(s) else { return XCTFail("pas de repos") }
        XCTAssertEqual(s.place, "2/2", "la suite est au deuxième exercice")
        XCTAssertEqual([g.ei, g.si], [0, 1])
        XCTAssertEqual(g.ensuite, "Ensuite : " + e.carnet.trouver("e42")!.nom)
        XCTAssertEqual(g.exerciceId, "e42")
        XCTAssertNotNil(e.etatActivite()?.finRepos, "l'écran verrouillé le montre aussi")
        // Un seul repos à la fois : celui de la série d'avant ne sonne plus.
        XCTAssertEqual(e.repos.count, 1)
        // La toute dernière série de la séance : plus de repos, il n'y a plus rien à faire.
        XCTAssertTrue(e.passerRepos())
        _ = e.valider(1, 0); avancer(95)
        _ = e.valider(1, 1)
        guard let fin = e.scene() else { return XCTFail("pas d'écran") }
        XCTAssertFalse(fin.resteAFaire)
        XCTAssertEqual(fin.repos, .aucun)
        XCTAssertNil(fin.serie)
        XCTAssertEqual(fin.exercice?.rang, 1, "on reste sur le dernier exercice fait")
        XCTAssertNil(e.etatActivite()?.finRepos)
    }

    /// Un superset s'enchaîne : rien entre ses deux exercices, le repos après le tour.
    func testLeSupersetSansReposEntreSesExercices() async {
        let (e, avancer) = seance([["exerciceId": "e1", "supersetSuivant": true, "series": [serie(60, 8), serie(60, 8)]],
                                   ["exerciceId": "e42", "supersetSuivant": false, "series": [serie(10, 12), serie(10, 12)]]])
        _ = e.valider(0, 0)
        XCTAssertEqual(e.scene()?.repos, .aucun)
        XCTAssertEqual(e.scene()?.exercice?.rang, 1)
        XCTAssertTrue(e.repos.isEmpty, "rien à attendre, rien à sonner")
        avancer(40)
        _ = e.valider(1, 0)
        XCTAssertEqual(grand(e.scene())?.ensuite, "Ensuite : " + e.carnet.trouver("e1")!.nom)
        XCTAssertEqual(e.scene()?.exercice?.rang, 0)
        XCTAssertEqual(e.lignesDeSeance().map(\.lie), [false, true])
    }

    func testAllerVoirAilleursEtRevenir() async {
        let (e, _) = seance(deux)
        _ = e.valider(0, 0)
        let autre = Entrainement.Choix(exercice: e.seance!.exercices[1].id)
        guard let s = e.scene(autre, reposReduit: true) else { return XCTFail("pas d'écran") }
        XCTAssertEqual(s.exercice?.rang, 1)
        XCTAssertEqual(s.serie, 0)
        XCTAssertEqual(s.repos, .reduit, "il tourne toujours")
        XCTAssertTrue(s.ailleurs)
        // Une série déjà faite, pour la corriger : son pavé s'ouvre avec ses valeurs.
        guard let faite = e.scene(Entrainement.Choix(exercice: e.seance!.exercices[0].id, serie: 0), reposReduit: true) else { return XCTFail("pas d'écran") }
        XCTAssertTrue(faite.faite)
        XCTAssertEqual(faite.pave?.poids, "60")
        XCTAssertEqual(faite.pastilles.map(\.choisie), [true, false])
        e.ajuster(0, 0, .poids, 2.5)
        XCTAssertEqual(e.scene(Entrainement.Choix(exercice: e.seance!.exercices[0].id, serie: 0))?.pastilles.first?.valeur, "62,5 × 8")
        // Un choix qui n'existe plus : la séance suit son cours.
        XCTAssertEqual(e.scene(Entrainement.Choix(exercice: -5, serie: 9))?.serie, 1)
        XCTAssertNotNil(grand(e.scene()))
    }

    func testCombienIlEnRestait() async {
        let (e, avancer) = seance(deux)
        _ = e.valider(0, 0)
        XCTAssertEqual(grand(e.scene())?.rir?.map(\.libelle), ["0", "1", "2", "3", "4", "5+"])
        XCTAssertNil(e.scene()?.rir, "la question est dans le repos")
        e.choisirRir(0, 0, 2)
        XCTAssertEqual(grand(e.scene())?.rir?.first { $0.choisi }?.libelle, "2", "la réponse reste visible")
        // Sans réponse avant la fin du repos : la question suit, en petit.
        avancer(95)
        _ = e.valider(0, 1); avancer(95)
        XCTAssertEqual(e.scene()?.repos, .fini)
        XCTAssertEqual(e.scene()?.rir?.question, e.carnet.trouver("e1")!.nom + ", série 2 : il t'en restait combien ?")
        e.fermerRir()
        XCTAssertNil(e.scene()?.rir)
        // Coupée dans les réglages, ou après un échauffement : pas de question.
        let (sans, _) = seance([["exerciceId": "e1", "supersetSuivant": false, "series": [serie(20, 12, "echauffement"), serie(60, 8)]]])
        _ = sans.valider(0, 0)
        XCTAssertNotNil(grand(sans.scene()))
        XCTAssertNil(grand(sans.scene())?.rir)
        XCTAssertEqual(sans.scene()?.pastilles.first?.titre, "Échauf.")
    }

    func testToutesLesLignes() async {
        let (e, _) = seance(deux)
        XCTAssertEqual(e.lignesDeSeance().map(\.detail), ["60 kg × 8", "10 kg × 12"])
        XCTAssertEqual(e.lignesDeSeance().map(\.enCours), [true, false])
        _ = e.valider(0, 0)
        XCTAssertEqual(e.lignesDeSeance().map(\.detail), ["en cours", "10 kg × 12"])
        _ = e.valider(0, 1)
        let l = e.lignesDeSeance()
        XCTAssertEqual(l.map(\.fini), [true, false])
        XCTAssertEqual(l.map(\.detail), ["62,5 kg × 8", "10 kg × 12"])
        XCTAssertEqual(l.map(\.faites), [2, 0])
        XCTAssertEqual(l.map(\.nombre), [2, 2])
        XCTAssertEqual(l.map(\.enCours), [false, true])
    }

    func testUneSeanceVide() async {
        let depot = Depot(coffre: Coffre()), e = Entrainement(depot: depot)
        XCTAssertNil(e.scene())
        XCTAssertNil(e.compteRepos())
        e.demarrerLibre()
        XCTAssertEqual(e.scene()?.titre, "Séance libre")
        XCTAssertNil(e.scene()?.exercice)
        XCTAssertFalse(e.scene()?.resteAFaire ?? true)
        XCTAssertEqual(e.lignesDeSeance(), [])
    }

    // MARK: Avec l'onglet

    private func onglet() async -> (Application, ModeleSeance, () -> Void) {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-scene-\(UUID().uuidString)")
        let a = await Demonstration.application(dossier: dossier)
        let m = ModeleSeance(application: a)
        m.demarrer(programme: "p-haut")
        return (a, m, { try? FileManager.default.removeItem(at: dossier) })
    }

    func testLOngletSuitLeFil() async {
        let (_, m, finir) = await onglet()
        defer { finir() }
        XCTAssertEqual(m.scene?.place, "1/5")
        m.valider(0, 0)
        XCTAssertNotNil(grand(m.scene))
        // Le chrono avance sans que l'écran se refasse.
        let avant = m.scene
        m.tic()
        XCTAssertEqual(m.scene, avant)
        XCTAssertNotNil(m.compteRepos)
        // Aller voir le quatrième : le repos reste, en petit ; revenir : en grand.
        m.allerA(exercice: m.lignesDeSeance[3].id)
        XCTAssertEqual(m.scene?.place, "4/5")
        XCTAssertEqual(m.scene?.repos, .reduit)
        m.reprendreLeFil()
        XCTAssertEqual(m.scene?.place, "1/5")
        XCTAssertNotNil(grand(m.scene))
        // Y faire une série : la séance continue de là.
        m.allerA(exercice: m.lignesDeSeance[3].id)
        m.valider(3, 0)
        XCTAssertEqual(m.scene?.place, "4/5")
        XCTAssertFalse(m.scene?.ailleurs ?? true)
        XCTAssertNotNil(grand(m.scene))
        m.passerRepos()
        XCTAssertEqual(m.scene?.serie, 1)
        XCTAssertEqual(m.scene?.repos, .aucun)
    }

    func testCorrigerUneSerieFaite() async {
        let (_, m, finir) = await onglet()
        defer { finir() }
        m.valider(0, 0)
        m.passerRepos()
        m.choisir(serie: 0)
        XCTAssertEqual(m.scene?.faite, true)
        XCTAssertEqual(m.scene?.serie, 0)
        m.basculer(0, 0)
        XCTAssertEqual(m.scene?.faite, false)
        XCTAssertEqual(m.scene?.serie, 0, "décochée, c'est elle qu'il faut faire")
        XCTAssertEqual(m.scene?.repos, .aucun)
        m.choisir(serie: 2)
        XCTAssertEqual(m.scene?.serie, 2)
        m.reprendreLeFil()
        XCTAssertEqual(m.scene?.serie, 0)
    }

    func testRemplacerRetirerAnnuler() async {
        let (_, m, finir) = await onglet()
        defer { finir() }
        m.allerA(exercice: m.lignesDeSeance[2].id)
        m.remplacerExercice(2, par: "e4")
        XCTAssertEqual(m.scene?.place, "3/5", "on reste sur le remplaçant")
        XCTAssertEqual(m.scene?.exercice?.exerciceId, "e4")
        let id = m.lignesDeSeance[2].id
        m.retirer(exercice: id)
        XCTAssertEqual(m.scene?.place, "1/4", "parti : la séance suit son cours")
        m.annuler()
        XCTAssertEqual(m.scene?.place, "3/5")
        XCTAssertEqual(m.scene?.exercice?.exerciceId, "e4")
        // Finie ou abandonnée : plus d'écran.
        m.demanderAbandon()
        m.repondre(true)
        XCTAssertNil(m.scene)
        XCTAssertNil(m.compteRepos)
        XCTAssertEqual(m.lignesDeSeance, [])
    }
}
