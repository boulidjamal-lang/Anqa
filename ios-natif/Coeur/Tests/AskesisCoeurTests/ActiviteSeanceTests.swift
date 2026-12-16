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
}
