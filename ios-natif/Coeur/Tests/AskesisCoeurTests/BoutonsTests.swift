import XCTest
@testable import AskesisCoeur

/// Ce que fait vraiment un bouton : les défauts relevés en touchant tous les boutons de l'app, chacun gardé par un test.
final class BoutonsTests: XCTestCase {
    private var dossier: URL!

    override func setUp() async throws {
        dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-boutons-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: dossier) }

    /// L'app restée ouverte la nuit : au matin, l'écran Repas est au nouveau jour, et « + » note le petit-déjeuner à ce jour.
    @MainActor
    func testApresMinuitLEcranRepasPasseAuNouveauJour() async throws {
        let a = await Demonstration.application(dossier: dossier)
        a.aujourdHui = { "2026-12-08" }
        a.suivreLeJour()
        let ecran = ModeleRepas(application: a), avant = a.version
        a.suivreLeJour()
        XCTAssertEqual(a.version, avant, "le même jour : rien ne se relit")
        a.aujourdHui = { "2026-12-09" }
        a.suivreLeJour()
        XCTAssertEqual(a.version, avant + 1, "les écrans se relisent")
        ecran.rafraichir()
        XCTAssertEqual(ecran.jour, "2026-12-09")
        XCTAssertTrue(ecran.estAujourdHui)
        XCTAssertTrue(ecran.sections.allSatisfy(\.aliments.isEmpty), "une journée neuve")

        // Un autre jour, choisi exprès, reste affiché.
        ecran.aller("2026-12-07")
        a.aujourdHui = { "2026-12-10" }
        ecran.rafraichir()
        XCTAssertEqual(ecran.jour, "2026-12-07")

        // Une feuille ouverte à minuit garde son jour ; l'écran suit quand elle se ferme.
        ecran.revenirAujourdHui()
        ecran.feuilleOuverte = true
        a.aujourdHui = { "2026-12-11" }
        ecran.rafraichir()
        XCTAssertEqual(ecran.jour, "2026-12-10")
        ecran.feuilleOuverte = false
        XCTAssertEqual(ecran.jour, "2026-12-11")
    }

    /// Retirer un aliment : les suivants gardent leur repère (sinon la ligne retirée reste à l'écran et la suivante part).
    @MainActor
    func testRetirerUnAlimentNeChangePasLesAutres() async throws {
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleRepas(application: a)
        ecran.dupliquer(repas: "lunch", rang: 0)
        let avant = try XCTUnwrap(ecran.sections.first { $0.id == "lunch" }?.aliments)
        XCTAssertGreaterThanOrEqual(avant.count, 3)
        XCTAssertEqual(Set(avant.map(\.id)).count, avant.count, "deux aliments identiques restent deux lignes")
        ecran.retirer(repas: "lunch", rang: 1)
        let apres = try XCTUnwrap(ecran.sections.first { $0.id == "lunch" }?.aliments)
        var attendus = avant.map(\.id)
        attendus.remove(at: 1)
        XCTAssertEqual(apres.map(\.id), attendus)
        XCTAssertEqual(apres.map(\.rang), Array(apres.indices))
    }

    /// Une réponse n'ouvre la séance en cours que si elle vient de démarrer, ou si on choisit de la reprendre.
    @MainActor
    func testRepondreNOuvreLaSeanceQuAProposDElle() async throws {
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertFalse(ecran.repondre(true), "aucune question posée")
        ecran.demarrer(programme: "p-haut")
        XCTAssertNotNil(ecran.vue)

        let passee = try XCTUnwrap(ecran.detail(0)?.id), nombre = ecran.seances.count
        ecran.demanderSuppression(seance: passee)
        XCTAssertFalse(ecran.repondre(false))
        XCTAssertEqual(ecran.seances.count, nombre)
        ecran.demanderSuppression(seance: passee)
        XCTAssertFalse(ecran.repondre(true), "supprimer une séance passée n'ouvre pas celle en cours")
        XCTAssertEqual(ecran.seances.count, nombre - 1)

        ecran.demarrer(programme: "p-jambes")
        XCTAssertFalse(ecran.repondre(false), "« Annuler » : rien ne bouge")
        XCTAssertEqual(ecran.vue?.titre, "Haut du corps")
        ecran.demarrer(programme: "p-jambes")
        XCTAssertTrue(ecran.repondre(true))
        XCTAssertNotEqual(ecran.vue?.titre, "Haut du corps")

        ecran.demanderAbandon()
        XCTAssertFalse(ecran.repondre(true), "abandonnée : plus rien à montrer")
        XCTAssertNil(ecran.vue)
    }

    /// Un tempo ou une plage illisible : la feuille de saisie le dit elle-même, une seule fois.
    @MainActor
    func testUneValeurIllisibleSeDitUneFois() async throws {
        let a = await Demonstration.application(dossier: dossier)
        let ecran = ModeleSeance(application: a, fuseau: TimeZone(identifier: "UTC")!)
        ecran.modifierProgramme("p-haut")
        XCTAssertNotNil(ecran.edition)
        ecran.changerTempoDuProgramme(0, "3")
        XCTAssertTrue(try XCTUnwrap(ecran.prendreMessage()).contains("4 caractères"))
        XCTAssertNil(ecran.prendreMessage())
        ecran.changerTempoDuProgramme(0, "3010")
        XCTAssertNil(ecran.prendreMessage())
    }
}
