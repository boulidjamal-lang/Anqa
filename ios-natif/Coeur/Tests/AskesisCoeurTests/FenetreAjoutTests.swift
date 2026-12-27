import XCTest
@testable import AskesisCoeur

/// Ce que la fenêtre d'ajout en tuiles demande de plus à son modèle : les dessins, les textes courts du pied, et le dernier aliment
/// ajouté, dont la quantité se règle sur place.
@MainActor
final class FenetreAjoutTests: XCTestCase {
    private var dossier = FileManager.default.temporaryDirectory

    override func setUp() async throws {
        dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-ajout-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: dossier) }

    private func feuille() async throws -> (Application, ModeleAjout) {
        let a = try await Demonstration.application(dossier: dossier)
        let m = ModeleAjout(application: a, jour: Demonstration.aujourdHui, repas: "dinner")
        m.rechercheAutomatique = false
        return (a, m)
    }

    private func diner(_ a: Application) -> [JSONValeur] { a.depot?.coffre.journees[Demonstration.aujourdHui]?["meals"]?["dinner"]?.liste ?? [] }

    func testLesTuilesEtLesRepasOntLeursDessins() async throws {
        let (_, m) = try await feuille()
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: m.lignes.map { ($0.nom, $0.icone) }), ["Pâtes complètes cuites": "🍝", "Saumon": "🐟", "Courgettes": "🥒"])
        XCTAssertEqual(m.reprises.map(\.comme), ["Comme hier"])
        XCTAssertEqual(m.reprises.map(\.kcal), ["577 kcal"])
        XCTAssertEqual(m.reprises.map(\.icones), [["🍝", "🐟", "🥒"]])
        XCTAssertEqual(m.pied.kcal, "0 kcal")
        XCTAssertTrue(m.pied.reste.hasPrefix("il te reste "))
        XCTAssertEqual(m.pied.icones, [])
        XCTAssertNil(m.dernier)
    }

    func testLeDernierAjoutSeRegleSurPlace() async throws {
        let (a, m) = try await feuille()
        let courgettes = try XCTUnwrap(m.lignes.first { $0.nom == "Courgettes" }?.id), saumon = try XCTUnwrap(m.lignes.first { $0.nom == "Saumon" }?.id)
        m.basculer(courgettes)
        XCTAssertEqual(m.dernier?.nom, "Courgettes")
        XCTAssertEqual(m.dernier?.icone, "🥒")
        XCTAssertEqual(m.dernier?.champ, "200")
        XCTAssertEqual(m.dernier?.meta, "34 kcal · P 2 g · G 6 g · L 1 g")
        XCTAssertEqual(m.dernier?.court, "34 kcal · P 2 · G 6 · L 1", "sur un petit iPhone")
        XCTAssertEqual(m.dernier?.kcal, "34 kcal")
        XCTAssertEqual(m.dernier?.choix, [100, 200, 300, 400])
        XCTAssertEqual(m.pied.icones, ["🥒"])
        m.pasDuDernier(1)
        XCTAssertEqual(m.dernier.map { $0.libelle($0.quantite) }, "210 g")
        XCTAssertEqual(diner(a).count, 1)                                          // réglé, pas ajouté une deuxième fois
        XCTAssertEqual(m.pied.kcal, "36 kcal")
        XCTAssertTrue(try XCTUnwrap(m.lignes.first { $0.id == courgettes }).ajoute)
        // C'est toujours le dernier qu'on règle ; retiré, le précédent redevient le dernier.
        m.basculer(saumon)
        XCTAssertEqual(m.dernier?.nom, "Saumon")
        m.reglerDernier(65)
        XCTAssertEqual(m.dernier?.meta, "135 kcal · P 13 g · G 0 g · L 8 g")
        XCTAssertEqual(diner(a).map { $0["grams"] }, [210, 65])
        m.basculer(saumon)
        XCTAssertEqual(m.dernier?.nom, "Courgettes")
        m.annulerDernier()
        XCTAssertNil(m.dernier)
        m.reglerDernier(50)                                                        // plus rien à régler
        XCTAssertEqual(diner(a), [])
    }

    func testReglerDixFoisRevientExactementAuDepart() async throws {
        let (a, m) = try await feuille()
        m.basculer(try XCTUnwrap(m.lignes.first { $0.nom == "Saumon" }?.id))
        let depart = diner(a)
        for q in [10.0, 333, 7, 1250, 90, 41, 88, 3, 500, 130] { m.reglerDernier(q) }
        XCTAssertEqual(diner(a), depart)
    }

    func testTaperUneQuantite() async throws {
        let (a, m) = try await feuille()
        m.basculer(try XCTUnwrap(m.lignes.first { $0.nom == "Pâtes complètes cuites" }?.id))
        let avant = diner(a)
        // « 2500 » chiffre par chiffre : aucune question avant la fin.
        for q in [2.0, 25, 250, 2500] { m.reglerDernier(q, termine: false); XCTAssertNil(m.question) }
        XCTAssertEqual(m.dernier?.quantite, 2500)
        m.reglerDernier(2500)
        XCTAssertTrue(try XCTUnwrap(m.question?.texte).hasPrefix("3\u{a0}100 kcal pour « Pâtes complètes cuites »"), m.question?.texte ?? "")
        XCTAssertEqual(m.question?.refus, "Annuler")
        m.repondre(garder: false)
        XCTAssertEqual(diner(a), avant)                                            // la quantité d'avant la frappe, l'aliment toujours là
        XCTAssertEqual(m.dernier?.champ, "220")
        // Gardée, elle ne repose pas la question au réglage suivant.
        m.reglerDernier(2500)
        m.repondre(garder: true)
        m.pasDuDernier(1)
        XCTAssertNil(m.question)
        XCTAssertEqual(m.dernier?.champ, "2525")
        // « 2 » tapé puis effacé, le champ laissé vide : la quantité d'avant.
        m.reglerDernier(2, termine: false)
        m.reglerDernier(0, termine: false)
        XCTAssertEqual(m.dernier?.champ, "2")
        m.reglerDernier(0)
        XCTAssertEqual(m.dernier?.champ, "2525")
    }

    func testToucherLeChampSansRienTaperNeChangeRien() async throws {
        let (a, m) = try await feuille()
        var s = Repas.Saisie()
        (s.nom, s.quantite, s.kcal100) = ("Comté", "30,4", "417")
        XCTAssertNil(m.noter(s))
        XCTAssertEqual(m.dernier?.champ, "30")                                     // le champ arrondit
        let avant = diner(a)
        m.finirLaSaisie()
        XCTAssertEqual(diner(a), avant)                                            // les 30,4 g restent
        m.reglerDernier(40, termine: false)
        m.finirLaSaisie()
        XCTAssertEqual(m.dernier?.champ, "40")
        m.finirLaSaisie()                                                          // une frappe déjà finie ne se rejoue pas
        XCTAssertEqual(m.dernier?.champ, "40")
    }

    /// Une tuile touchée, un autre repas choisi, sans quitter le champ : ce qui est tapé reste à l'aliment qu'on réglait, et est jugé.
    func testFaireAutreChosePendantLaFrappe() async throws {
        let (a, m) = try await feuille()
        func cle(_ nom: String) throws -> String { try XCTUnwrap(m.lignes.first { $0.nom == nom }?.id) }
        m.basculer(try cle("Saumon"))
        for q in [1.0, 10, 100] { m.reglerDernier(q, termine: false) }
        m.basculer(try cle("Courgettes"))
        m.finirLaSaisie()                                                          // le champ quitté juste après
        XCTAssertEqual(diner(a).map { $0["grams"] }, [100, 200])
        XCTAssertEqual(m.dernier?.champ, "200")
        // Le champ vidé, puis une tuile touchée : la quantité d'avant.
        m.reglerDernier(2, termine: false)
        m.reglerDernier(0, termine: false)
        m.basculer(try cle("Pâtes complètes cuites"))
        XCTAssertEqual(diner(a).map { $0["grams"] }, [100, 200, 220])
        // L'aliment qu'on tapait retiré : rien à juger. Un autre retiré : la faute de frappe est vue.
        m.reglerDernier(2500, termine: false)
        m.basculer(try cle("Pâtes complètes cuites"))
        XCTAssertNil(m.question)
        m.basculer(try cle("Pâtes complètes cuites"))
        XCTAssertEqual(m.dernier?.champ, "220")
        m.reglerDernier(2500, termine: false)
        m.basculer(try cle("Saumon"))
        XCTAssertNotNil(m.question)
        m.repondre(garder: false)
        XCTAssertEqual(diner(a).map { $0["grams"] }, [200, 220])
        // Un autre repas choisi pendant la frappe.
        m.reglerDernier(3000, termine: false)
        m.choisirRepas("lunch")
        XCTAssertEqual(m.question?.refus, "Annuler")
        m.repondre(garder: false)
        XCTAssertEqual(diner(a).map { $0["grams"] }, [200, 220])
        XCTAssertNil(m.dernier)
    }

    func testLesQuantitesToutesPretesNeBougentPas() async throws {
        let (_, m) = try await feuille()
        m.basculer(try XCTUnwrap(m.lignes.first { $0.nom == "Courgettes" }?.id))
        for q in [400.0, 100, 300] {
            m.reglerDernier(q)
            XCTAssertEqual(m.dernier?.choix, [100, 200, 300, 400])
        }
    }

    func testUnRepasPasseSeDitParSonJour() {
        for (date, dit) in ["2026-12-07": "Comme hier", "2026-12-06": "Comme dimanche", "2026-12-02": "Comme mercredi", "2026-12-01": "Comme le 1er déc.", "2026-11-25": "Comme le 25 nov."] {
            XCTAssertEqual(ModeleAjout.comme(date, jour: "2026-12-08"), dit)
        }
    }

    func testUneBoissonEtUnAlimentTrouveSeReglentAussi() async throws {
        let (a, m) = try await feuille()
        func eau() -> Double { MathJS.nombre(a.depot?.coffre.journees[Demonstration.aujourdHui]?["eauMl"], ou: 0) }
        let depart = eau()
        var the = Repas.Saisie()
        (the.nom, the.quantite, the.unite, the.kcal100) = ("Thé vert", "200", "ml", "1")
        XCTAssertNil(m.noter(the))
        XCTAssertEqual(eau(), depart + 200)
        XCTAssertEqual(m.dernier?.unite, "ml")
        m.reglerDernier(300)
        XCTAssertEqual(eau(), depart + 300)                                        // l'eau bue suit
        // Pesé cuit : le poids cuit suit le poids compté.
        m.chercher("riz")
        await m.chercherEnLigne()
        var riz = try XCTUnwrap(m.portion(try XCTUnwrap(m.groupes.last?.lignes.first?.id)))
        riz.choisir(150)
        riz.basculerCuit()
        m.ajouter(riz)
        XCTAssertEqual(m.dernier?.champ, "54")
        m.reglerDernier(108)
        XCTAssertEqual(diner(a).last?["cuit"], 300)
        XCTAssertEqual(m.pied.icones.count, 2)
    }

    func testChangerDeRepasRepartDeZero() async throws {
        let (_, m) = try await feuille()
        m.basculer(try XCTUnwrap(m.lignes.first?.id))
        XCTAssertNotNil(m.dernier)
        m.choisirRepas("lunch")
        XCTAssertNil(m.dernier)
        XCTAssertEqual(m.pied.icones.count, 3)                                     // le déjeuner déjà noté
        XCTAssertTrue(m.lignes.allSatisfy { !$0.ajoute })
    }
}
