import XCTest
@testable import AskesisCoeur

@MainActor
final class ActiviteSeanceTests: XCTestCase {
    func testLActiviteSuitLaSeanceEtSesTroisGestes() async {
        var horloge = 1_000_000_000_000.0
        let depot = Depot(coffre: Coffre())
        depot.maintenant = { horloge }
        depot.aujourdHui = { "2026-12-16" }
        let e = Entrainement(depot: depot)
        XCTAssertNil(e.etatActivite())

        e.demarrerLibre()
        XCTAssertEqual(e.etatActivite()?.exercice, "Ajoute un exercice")
        XCTAssertEqual(e.etatActivite()?.aValider, false)
        e.ajouterExercice("e1")
        guard let avant = e.etatActivite(), let exo = e.seance?.exercices.first else { return XCTFail("pas de séance") }
        let n = exo.series.count
        XCTAssertGreaterThan(n, 1)
        XCTAssertEqual(avant.serie, "Série 1/\(n)")
        XCTAssertEqual(avant.progression, "0/\(n) séries")
        XCTAssertTrue(avant.aValider)
        XCTAssertFalse(avant.cible.isEmpty)
        XCTAssertNil(avant.finRepos)

        // « Série faite » : la série est cochée, le repos part.
        guard let (ei, si) = e.serieAFaire() else { return XCTFail("rien à faire") }
        _ = e.valider(ei, si)
        guard let apres = e.etatActivite() else { return XCTFail("plus d'état") }
        XCTAssertEqual(apres.serie, "Série 2/\(n)")
        XCTAssertEqual(apres.progression, "1/\(n) séries")
        let cible = e.reposCible(0)
        XCTAssertEqual(apres.debutRepos, horloge / 1000)
        XCTAssertEqual(apres.finRepos, (horloge + cible * 1000) / 1000)

        // « +30 s » : le repos s'allonge.
        XCTAssertTrue(e.allongerRepos())
        XCTAssertEqual(e.etatActivite()?.finRepos, (horloge + (cible + 30) * 1000) / 1000)

        // « Passer » : plus de repos.
        XCTAssertTrue(e.passerRepos())
        XCTAssertNil(e.etatActivite()?.finRepos)
        XCTAssertFalse(e.passerRepos())
        XCTAssertFalse(e.allongerRepos())

        // Un repos fini ne s'affiche plus.
        guard let (ei2, si2) = e.serieAFaire() else { return XCTFail("rien à faire") }
        _ = e.valider(ei2, si2)
        XCTAssertNotNil(e.etatActivite()?.finRepos)
        horloge += (e.reposCible(0) + 1) * 1000
        XCTAssertNil(e.etatActivite()?.finRepos)
    }

    /// « Série faite » touché deux fois de suite sur la même carte (l'app endormie met du temps à répondre) : une seule série
    /// est comptée. La carte redessinée, la suivante l'est.
    func testDeuxAppuisSurLaMemeCarteComptentUneSerie() async {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-activite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        guard let utc = TimeZone(identifier: "UTC") else { return XCTFail("UTC") }
        let ecran = ModeleSeance(application: a, fuseau: utc)
        ecran.demarrer(programme: "p-haut")
        guard let carte = ecran.etatActivite() else { return XCTFail("pas de séance") }
        XCTAssertEqual(carte.faites, 0)
        XCTAssertTrue(ecran.validerSerieAFaire(faites: carte.faites))
        XCTAssertFalse(ecran.validerSerieAFaire(faites: carte.faites), "carte dépassée : à redessiner")
        XCTAssertEqual(ecran.etatActivite()?.faites, 1)

        guard let suivante = ecran.etatActivite() else { return XCTFail("plus de séance") }
        XCTAssertTrue(ecran.validerSerieAFaire(faites: suivante.faites))
        XCTAssertEqual(ecran.etatActivite()?.faites, 2)
        // Une carte laissée par une version d'avant ne le dit pas : elle compte, comme avant.
        XCTAssertTrue(ecran.validerSerieAFaire())
        XCTAssertEqual(ecran.etatActivite()?.faites, 3)
    }

    /// L'app est prévenue à chaque changement de la séance : démarrée, série faite (repos), gestes de l'écran verrouillé, finie.
    func testLAppSuitLaSeanceDepuisLEcranVerrouille() async {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-activite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        var recus: [Entrainement.EtatActivite?] = []
        a.surSeance = { recus.append($0) }
        guard let utc = TimeZone(identifier: "UTC") else { return XCTFail("UTC") }
        let ecran = ModeleSeance(application: a, fuseau: utc)
        ecran.demarrer(programme: "p-haut")
        guard let debut = recus.last ?? nil else { return XCTFail("rien reçu au démarrage") }
        XCTAssertEqual(debut.serie.hasPrefix("Série 1/"), true)
        XCTAssertNil(debut.finRepos)

        // « Série faite » depuis l'écran verrouillé : la série 1 est cochée, le repos part.
        ecran.validerSerieAFaire()
        guard let repos = recus.last ?? nil else { return XCTFail("rien reçu après la série") }
        XCTAssertEqual(repos.serie.hasPrefix("Série 2/"), true)
        guard let fin = repos.finRepos, let d = repos.debutRepos else { return XCTFail("pas de repos") }
        ecran.allongerRepos()
        XCTAssertEqual((recus.last ?? nil)?.finRepos, fin + 30)
        ecran.passerRepos()
        XCTAssertNil((recus.last ?? nil)?.finRepos)
        XCTAssertGreaterThan(fin, d)

        // La séance abandonnée : l'activité s'arrête.
        a.entrainement?.abandonner()
        ecran.rafraichir()
        XCTAssertNotNil(recus.last)
        XCTAssertNil(recus.last ?? nil)
    }
}
