import XCTest
@testable import AskesisCoeur

/// Les exercices des machines de salle que l'app ajoute à la bibliothèque de l'appli web.
final class BibliothequeMachinesTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    func testChaqueLigneEstEntiere() {
        let lignes = BibliothequeMachines.exercices.split(separator: "\n").count
        XCTAssertEqual(Bibliotheque.machines.count, lignes)
        XCTAssertEqual(lignes, 37)
        let groupes = Set(Bibliotheque.groupes.map(\.cle)), materiels = Set(Bibliotheque.materiels.map(\.cle)), deja = Set(Bibliotheque.base.map(\.id))
        XCTAssertEqual(Set(Bibliotheque.machines.map(\.id)).count, lignes)
        for e in Bibliotheque.machines {
            XCTAssertFalse(deja.contains(e.id), e.id)
            XCTAssertTrue(groupes.contains(e.groupe), "\(e.id) : groupe \(e.groupe)")
            XCTAssertTrue(e.secondaires.allSatisfy { groupes.contains($0) && $0 != e.groupe }, "\(e.id) : \(e.secondaires)")
            XCTAssertTrue(materiels.contains(e.materiel), "\(e.id) : matériel \(e.materiel)")
            XCTAssertFalse(e.nom.isEmpty || e.nomEn.isEmpty, e.id)
            XCTAssertEqual(Bibliotheque.media(e).consignes.count, 3, "\(e.id) : consignes")
            XCTAssertFalse(e.souplesse, e.id)
            if Faisceaux.table[e.groupe] != nil { XCTAssertFalse((Faisceaux.repartition(e, e.groupe) ?? [:]).isEmpty, "\(e.id) : aucun faisceau") }
            if let choisis = e.faisceaux?.objet?[e.groupe]?.objet { XCTAssertTrue(choisis.keys.allSatisfy { k in Faisceaux.table[e.groupe]?.contains { $0.cle == k } == true }, "\(e.id) : \(choisis.keys)") }
        }
        // Aucun nom déjà pris : deux lignes pareilles dans la liste ne se distingueraient pas.
        let noms = (Bibliotheque.base + Bibliotheque.machines).map(\.cle)
        XCTAssertEqual(Set(Bibliotheque.machines.map(\.cle)).count, lignes)
        XCTAssertTrue(Bibliotheque.machines.allSatisfy { e in noms.filter { $0 == e.cle }.count == 1 })
    }

    func testDansLaBibliothequeDeLApp() {
        let b = Bibliotheque()
        XCTAssertEqual(b.exercices.count, Bibliotheque.base.count + 37)
        for e in Bibliotheque.machines { XCTAssertEqual(b.trouver(e.id)?.nom, e.nom) }
        // Rangés à leur place dans l'ordre alphabétique, jamais deux au même rang.
        let tries = b.exercices.sorted { $0.ordre < $1.ordre }
        XCTAssertEqual(Set(b.exercices.map(\.ordre)).count, b.exercices.count)
        for e in Bibliotheque.machines {
            guard let i = tries.firstIndex(where: { $0.id == e.id }) else { return XCTFail(e.id) }
            if i > 0 { XCTAssertNotEqual(tries[i - 1].cle.compare(e.cle, options: .numeric), .orderedDescending, "\(tries[i - 1].cle) avant \(e.cle)") }
            if i + 1 < tries.count { XCTAssertNotEqual(e.cle.compare(tries[i + 1].cle, options: .numeric), .orderedDescending, "\(e.cle) avant \(tries[i + 1].cle)") }
        }
        // Le squat pendulaire est une machine : on y note une charge ; les machines aussi ; le vélo, un temps.
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.materiel, "machine")
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.mesure.sansCharge, false)
        XCTAssertEqual(b.trouver("m-rowing-divergent")?.mesure.aPart, false)
        XCTAssertEqual(b.trouver("m-velo-a-bras")?.mesure.temps, true)
        XCTAssertEqual(b.trouver("m-velo-a-bras")?.mesure.sansCharge, true)
        // Le glute ham raise au banc, retiré de l'appli web, revient ici, une seule fois.
        XCTAssertEqual(b.exercices.filter { $0.id == "e189" }.map(\.materiel), ["poids_corps"])
    }

    func testAvecLesDecisionsDeLAdministration() {
        let b = Bibliotheque(corrections: [.objet(["id": .texte("m-v-squat"), "donnees": .objet(["nom": .texte("V-squat")])]), .objet(["id": .texte("m-tibias"), "donnees": .objet(["supprime": .bool(true)])])])
        XCTAssertEqual(b.trouver("m-v-squat")?.nom, "V-squat")
        XCTAssertFalse(b.exercices.contains { $0.id == "m-tibias" })
        XCTAssertNotNil(b.trouver("m-tibias"))
        XCTAssertEqual(Set(b.exercices.map(\.ordre)).count, b.exercices.count)
    }

    func testLAppliWebGardeSaBibliotheque() {
        Regles.natives = false
        let b = Bibliotheque()
        XCTAssertEqual(b.exercices.count, Bibliotheque.base.count)
        XCTAssertNil(b.trouver("m-v-squat"))
        XCTAssertEqual(b.trouver("sw-squat-pendulaire")?.materiel, "poids_corps")
    }
}
