import XCTest
@testable import AskesisCoeur

/// Ranger l'historique d'un exercice sous un autre : les séries, les charges et les dates ne bougent pas.
final class TransfertHistoriqueTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    private let ancien = "e27", nouveau = "m-rowing-divergent"

    private func coffre() -> Coffre {
        func exo(_ id: String, _ poids: Double, _ fait: Bool = true, nom: String? = nil) -> JSONValeur {
            var o: [String: JSONValeur] = ["exerciceId": .texte(id), "supersetSuivant": false, "notes": "poignée au 3", "series": [["poids": .nombre(poids), "reps": 10, "fait": .bool(fait), "rir": 2], ["poids": .nombre(poids), "reps": 8, "fait": .bool(fait)]]]
            if let nom { o["nom"] = .texte(nom) }
            return .objet(o)
        }
        var c = Coffre()
        c.programmes = [["id": "p1", "nom": "Dos", "maj": 5, "exercices": [exo(ancien, 60), exo("e1", 80)]], ["id": "p2", "nom": "Jambes", "maj": 5, "exercices": [exo("e265", 100)]]]
        c.seances = [["id": "h4", "date": "2026-12-28", "maj": 4, "exercices": [exo(ancien, 70, nom: "Rowing assis à la poulie"), exo("e1", 80)]],
                     ["id": "h3", "date": "2026-12-20", "maj": 3, "exercices": [exo(nouveau, 45), exo(ancien, 65)]],
                     ["id": "h2", "date": "2026-12-12", "maj": 2, "exercices": [exo("e265", 100)]],
                     ["id": "h1", "date": "2026-12-05", "maj": 1, "exercices": [exo(ancien, 60, false)]]]
        c.seanceEnCours = ["programmeId": "p1", "programmeNom": "Dos", "debut": 1_798_200_000_000, "exercices": [exo(ancien, 70, false), exo("e1", 80, false)]]
        return c
    }

    @MainActor
    private func depot() -> Depot {
        let d = Depot(coffre: coffre())
        d.maintenant = { 1_798_200_000_000 }
        d.aujourdHui = { "2026-12-31" }
        return d
    }

    private func ids(_ l: [JSONValeur]) -> [[String]] { l.map { Carnet.exercices($0).compactMap { $0["exerciceId"]?.texte } } }
    /// Tout sauf l'exercice et la version : ce qui ne doit pas bouger.
    private func reste(_ l: [JSONValeur]) -> [String] {
        l.map { x in
            var o = x.objet ?? [:]
            o["maj"] = nil
            o["exercices"] = .liste(Carnet.exercices(x).map { e in var n = e.objet ?? [:]; n["exerciceId"] = nil; n["nom"] = nil; return .objet(n) })
            return JSONValeur.objet(o).canonique
        }
    }

    @MainActor
    func testSeulementLHistorique() async throws {
        let d = depot(), avant = d.coffre
        var envois = 0
        d.auChangementLocal = { envois += 1 }
        let x = try Carnet(coffre: avant).transfert(de: ancien, vers: nouveau).get()
        XCTAssertEqual([x.seances, x.dejaLa, x.programmes], [2, 1, 1], "une séance jamais cochée ne compte pas")
        XCTAssertEqual(x.question, "Tes 2 séances de « Rowing assis à la poulie » passent sur « Rowing assis divergent à la machine », avec leurs charges et leurs dates. Elles s'ajoutent à la séance que tu y as déjà : on ne pourra plus les séparer.")
        XCTAssertEqual([x.boutonProgrammes, x.bouton], ["Transférer, et dans mon programme aussi", "Seulement l'historique"])
        d.transferer(x, programmes: false)
        XCTAssertEqual(ids(d.coffre.seances), [[nouveau, "e1"], [nouveau, nouveau], ["e265"], [nouveau]])
        XCTAssertEqual(d.coffre.seances.map { $0["maj"] }, [1_798_200_000_000, 1_798_200_000_000, 2, 1_798_200_000_000], "seul ce qui a changé repart")
        XCTAssertEqual(reste(d.coffre.seances), reste(avant.seances), "séries, charges, notes et dates intactes")
        XCTAssertEqual(d.coffre.seances[0]["exercices"]?.liste?[0]["nom"], "Rowing assis divergent à la machine")
        XCTAssertNil(d.coffre.seances[1]["exercices"]?.liste?[1]["nom"])
        XCTAssertEqual(d.coffre.programmes, avant.programmes)
        XCTAssertEqual(d.coffre.seanceEnCours, avant.seanceEnCours)
        XCTAssertGreaterThan(envois, 0)
        // Les charges d'avant servent de repère au nouvel exercice ; l'ancien n'en a plus.
        let c = Carnet(coffre: d.coffre)
        XCTAssertEqual(c.dernierePerf(.texte(nouveau))?.series.first?["poids"], 70)
        XCTAssertEqual(c.meilleur(.texte(nouveau))?.poids, 70)
        XCTAssertNil(c.meilleur(.texte(ancien)))
        XCTAssertEqual(c.transfert(de: ancien, vers: nouveau), .failure(Carnet.Refus("Tu n'as encore jamais fait « Rowing assis à la poulie ».")))
    }

    @MainActor
    func testAvecLesProgrammesEtLaSeanceEnCours() async throws {
        let d = depot(), avant = d.coffre
        d.transferer(try Carnet(coffre: avant).transfert(de: ancien, vers: nouveau).get(), programmes: true)
        XCTAssertEqual(ids(d.coffre.programmes), [[nouveau, "e1"], ["e265"]])
        XCTAssertEqual(d.coffre.programmes.map { $0["maj"] }, [1_798_200_000_000, 5])
        XCTAssertEqual(reste(d.coffre.programmes), reste(avant.programmes))
        XCTAssertEqual(ids([try XCTUnwrap(d.coffre.seanceEnCours)]), [[nouveau, "e1"]])
    }

    func testCeQuiNeSeTransferePas() throws {
        let c = Carnet(coffre: coffre())
        XCTAssertThrowsError(try c.transfert(de: ancien, vers: ancien).get())
        XCTAssertThrowsError(try c.transfert(de: ancien, vers: "inconnu").get())
        XCTAssertEqual(c.transfert(de: "e42", vers: nouveau), .failure(Carnet.Refus("Tu n'as encore jamais fait « \(Bibliotheque().trouver("e42")!.nom) ».")))
        // Le gainage se note au chronomètre.
        guard case .failure(let r) = c.transfert(de: ancien, vers: "e115") else { return XCTFail("des répétitions ne deviennent pas des secondes") }
        XCTAssertTrue(r.texte.contains("ne se notent pas pareil"))
    }

    func testLesPhrases() {
        func x(_ n: Int, _ d: Int, _ p: Int) -> TransfertHistorique { TransfertHistorique(source: "a", cible: "b", nomSource: "A", nomCible: "B", seances: n, dejaLa: d, programmes: p) }
        XCTAssertEqual(x(1, 0, 0).question, "Ta séance de « A » passe sur « B », avec ses charges et sa date.")
        XCTAssertEqual(x(1, 4, 0).question, "Ta séance de « A » passe sur « B », avec ses charges et sa date. Elle s'ajoute aux 4 séances que tu y as déjà : on ne pourra plus les séparer.")
        XCTAssertEqual([x(3, 0, 0).boutonProgrammes, x(3, 0, 0).bouton, x(3, 0, 2).boutonProgrammes], [nil, "Transférer", "Transférer, et dans mes 2 programmes aussi"])
    }
}
