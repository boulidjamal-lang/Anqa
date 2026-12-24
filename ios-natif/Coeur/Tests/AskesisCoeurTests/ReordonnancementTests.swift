import XCTest
@testable import AskesisCoeur

/// Déplacer et retirer un exercice de la séance en cours : la liste sous le doigt, et ce qui suit son exercice.
final class ReordonnancementTests: XCTestCase {
    private func geste(_ nombre: Int, _ origine: Int, doigt: Double, zone: ClosedRange<Double> = 100...800) throws -> Reordonnancement {
        try XCTUnwrap(Reordonnancement(nombre: nombre, origine: origine, doigt: doigt, zone: zone))
    }

    func testLExerciceTenuPartSousLeDoigtSansBouger() throws {
        for n in 2...9 {
            for i in 0..<n {
                let g = try geste(n, i, doigt: 430)
                XCTAssertEqual(g.cible, i)
                XCTAssertTrue((0..<n).allSatisfy { g.decalage($0) == 0 })
            }
        }
        XCTAssertNil(Reordonnancement(nombre: 1, origine: 0, doigt: 400, zone: 100...800), "seul, rien à déplacer")
        XCTAssertNil(Reordonnancement(nombre: 3, origine: 3, doigt: 400, zone: 100...800))
    }

    func testIlTombeLaOuLeDoigtVa() throws {
        // Du 2e au 5e, puis tout en haut : une place par ligne parcourue, jamais hors de la liste.
        var g = try geste(5, 1, doigt: 400)
        g.suivre(400 + 3 * g.pas)
        XCTAssertEqual(g.cible, 4)
        XCTAssertEqual((0..<5).map { g.decalage($0) }, [0, 3 * g.pas, -g.pas, -g.pas, -g.pas], "ceux qu'il dépasse montent d'un cran")
        g.suivre(5000)
        XCTAssertEqual(g.cible, 4)
        XCTAssertEqual(g.decalage(1), 3 * g.pas, "il ne sort pas de la liste")
        g.suivre(400 - 1 * g.pas)
        XCTAssertEqual(g.cible, 0)
        XCTAssertEqual((0..<5).map { g.decalage($0) }, [g.pas, -g.pas, 0, 0, 0])
        g.suivre(-5000)
        XCTAssertEqual(g.cible, 0)
        // Un petit mouvement ne déplace rien.
        g.suivre(400 + g.pas * 0.4)
        XCTAssertEqual(g.cible, 1)
    }

    func testAuBordLaListeDefileJusquAuBout() throws {
        // Le premier de douze, pris au milieu de l'écran : tenu en bas, la liste monte jusqu'à montrer le dernier.
        var g = try geste(12, 0, doigt: 450)
        for _ in 0..<60 { g.defiler(secondes: 1.0 / 60) }
        XCTAssertEqual(g.haut, 450 - g.hauteur / 2, "au milieu de l'écran, elle ne défile pas")
        g.suivre(790)
        for _ in 0..<300 { g.defiler(secondes: 1.0 / 60) }
        XCTAssertEqual(g.haut + 12 * g.pas - g.ecart, 792, accuracy: 0.001)
        XCTAssertEqual(g.cible, 11)
        // Et retour en haut sans lâcher.
        g.suivre(110)
        for _ in 0..<300 { g.defiler(secondes: 1.0 / 60) }
        XCTAssertEqual(g.haut, 108, accuracy: 0.001)
        XCTAssertEqual(g.cible, 0)
        // Pris déjà près du bord : rien ne défile tant qu'on ne va pas de ce côté.
        var b = try geste(12, 5, doigt: 780)
        b.defiler(secondes: 1)
        XCTAssertEqual(b.haut, 780 - 5 * b.pas - b.hauteur / 2)
    }

    // MARK: La séance

    @MainActor
    private func seance() async throws -> (ModeleSeance, Application, URL) {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-ordre-\(UUID().uuidString)")
        let a = await Demonstration.application(dossier: dossier)
        let m = ModeleSeance(application: a, fuseau: try XCTUnwrap(TimeZone(identifier: "UTC")))
        m.demarrer(programme: "p-haut")
        return (m, a, dossier)
    }

    @MainActor
    func testRetirerRetireLExerciceDesigneMemeQuandLesRangsOntBouge() async throws {
        let (m, _, dossier) = try await seance()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let depart = try XCTUnwrap(m.vue).exercices.map(\.id)
        XCTAssertEqual(Set(depart).count, 5)
        // Deux touchers de suite sur le même bloc : le voisin qui a pris sa place n'est pas retiré.
        m.retirer(exercice: depart[2])
        m.retirer(exercice: depart[2])
        XCTAssertEqual(m.vue?.exercices.map(\.id), [depart[0], depart[1], depart[3], depart[4]], "les autres gardent leur repère")
        XCTAssertEqual(m.vue?.exercices.map(\.rang), [0, 1, 2, 3])
        XCTAssertEqual(m.annulation?.message, "Développé militaire retiré de la séance")
        m.annuler()
        XCTAssertEqual(m.vue?.exercices.map(\.id), depart)
        // Un exercice déjà parti ne se déplace plus.
        m.retirer(exercice: depart[0])
        m.deplacer(exercice: depart[0], de: 1)
        XCTAssertEqual(m.vue?.exercices.map(\.id), Array(depart.dropFirst()))
    }

    /// Un repos qui s'écoule ne refait pas le bloc de son exercice (un menu ouvert dessus reste en place) ; sa fin, si.
    @MainActor
    func testUnReposQuiSEcouleNeRefaitPasLExercice() async throws {
        let (m, a, dossier) = try await seance()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let sans = try XCTUnwrap(m.vue).exercices[0]
        XCTAssertEqual(sans.fige, sans)
        m.valider(0, 0)
        let debut = try XCTUnwrap(m.vue).exercices[0]
        let depot = try XCTUnwrap(a.depot), t = depot.maintenant(), cible = try XCTUnwrap(a.entrainement).reposCible(0)
        XCTAssertNotEqual(debut.fige, sans.fige, "le repos paraît")
        let ecran = m.ecran, chrono = m.vue?.chrono
        depot.maintenant = { t + 7000 }
        m.tic()
        XCTAssertNotEqual(m.vue?.chrono, chrono, "le chrono avance")
        XCTAssertEqual(m.ecran, ecran, "l'écran, lui, ne se refait pas")
        let apres = try XCTUnwrap(m.vue).exercices[0]
        XCTAssertNotEqual(apres.series[0].repos, debut.series[0].repos)
        XCTAssertNotEqual(apres, debut)
        XCTAssertEqual(apres.fige, debut.fige)
        XCTAssertEqual(m.serie(0, 0), apres.series[0], "le compte à rebours, lui, se lit à l'instant")
        XCTAssertNil(m.serie(9, 0))
        XCTAssertNil(m.serie(0, 99))
        depot.maintenant = { t + (cible + 1) * 1000 }
        m.tic()
        XCTAssertNotEqual(m.ecran, ecran)
        let fini = try XCTUnwrap(m.vue).exercices[0]
        XCTAssertEqual(fini.series[0].repos?.fini, true)
        XCTAssertNotEqual(fini.fige, debut.fige, "« Go ! » change l'écran")
        // Tout ce qui se fait à l'écran s'y voit : une série cochée, une charge changée, un exercice retiré.
        for geste in [{ m.valider(0, 1) }, { m.saisir(0, 2, .poids, "70") }, { m.replierTous(true) }, { m.retirer(exercice: debut.id) }] as [() -> Void] {
            let avant = m.ecran
            geste()
            XCTAssertNotEqual(m.ecran, avant)
            XCTAssertEqual(m.ecran, m.vue?.fige)
        }
    }

    @MainActor
    func testDeplacerDePlusieursPlaces() async throws {
        let (m, _, dossier) = try await seance()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let d = try XCTUnwrap(m.vue).exercices.map(\.id)
        m.valider(0, 0)
        m.deplacer(exercice: d[0], de: 3)
        XCTAssertEqual(m.vue?.exercices.map(\.id), [d[1], d[2], d[3], d[0], d[4]])
        XCTAssertNotNil(m.vue?.exercices[3].series[0].repos, "le repos suit son exercice")
        XCTAssertNotNil(m.vue?.exercices[3].series[0].choixRir)
        m.deplacer(exercice: d[4], de: -4)
        XCTAssertEqual(m.vue?.exercices.map(\.id), [d[4], d[1], d[2], d[3], d[0]])

        m.modifierProgramme("p-haut")
        let p = try XCTUnwrap(m.edition).exercices.map(\.id)
        m.deplacerDansProgramme(exercice: p[0], de: 2)
        XCTAssertEqual(m.edition?.exercices.map(\.id), [p[1], p[2], p[0], p[3], p[4]])
        m.retirerDuProgramme(exercice: p[2])
        m.retirerDuProgramme(exercice: p[2])
        XCTAssertEqual(m.edition?.exercices.map(\.id), [p[1], p[0], p[3], p[4]])
    }

    /// Retirer puis remettre un exercice (ou une série) : chaque repos reste sur sa série, et celui qui était parti revient.
    @MainActor
    func testLeReposResteSurSaSerie() async throws {
        let (m, a, dossier) = try await seance()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let d = try XCTUnwrap(m.vue).exercices.map(\.id)
        m.replierTous(false)
        m.valider(1, 0)
        m.valider(2, 0)
        m.valider(2, 1)
        let avant = try XCTUnwrap(a.entrainement?.repos)
        XCTAssertNotNil(avant["2_1"])
        m.retirer(exercice: d[1])
        XCTAssertNotNil(a.entrainement?.repos["1_1"], "le repos du 3e exercice, passé 2e")
        XCTAssertNil(a.entrainement?.repos["2_1"])
        m.annuler()
        XCTAssertEqual(a.entrainement?.repos, avant)
        m.retirerSerie(2, 0)
        XCTAssertNotNil(a.entrainement?.repos["2_0"])
        m.annuler()
        XCTAssertEqual(a.entrainement?.repos, avant)
    }

    /// Un repos déjà sonné ne resonne pas quand son exercice change de rang.
    @MainActor
    func testUnReposFiniNeSonnePasDeuxFois() throws {
        var horloge = 1_000_000_000_000.0
        let depot = Depot(coffre: Coffre())
        depot.maintenant = { horloge }
        depot.aujourdHui = { "2026-12-22" }
        let e = Entrainement(depot: depot)
        e.demarrerLibre()
        for id in ["e1", "e39", "e56"] { e.ajouterExercice(id) }
        _ = e.valider(2, 0)
        horloge += (e.reposCible(2) + 1) * 1000
        XCTAssertEqual(e.tic(), ["2_0"])
        let a = try XCTUnwrap(e.retirerExercice(0))
        XCTAssertEqual(e.tic(), [])
        e.annuler(a, recaler: true)
        XCTAssertEqual(e.tic(), [])
        XCTAssertNotNil(e.repos["2_0"])
    }
}
