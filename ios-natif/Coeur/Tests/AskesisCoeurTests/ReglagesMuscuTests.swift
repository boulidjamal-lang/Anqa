import XCTest
@testable import AskesisCoeur

/// Les « Réglages musculation » (zones de volume, RIR, repos, incréments) et la fenêtre d'un programme de Progrès.
final class ReglagesMuscuTests: XCTestCase {
    @MainActor
    private func application() async -> (Application, URL) {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-reglages-\(UUID().uuidString)")
        return (await Demonstration.application(dossier: dossier), dossier)
    }

    @MainActor
    func testLesZonesPersonnalisees() async throws {
        let (a, dossier) = await application()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let m = ModeleReglagesMuscu(application: a)
        XCTAssertEqual(m.zones.count, 14)
        XCTAssertFalse(m.zonesPersonnalisees)
        let pecs = try XCTUnwrap(m.zones.first { $0.groupe == "pectoraux" })
        XCTAssertEqual([pecs.mv, pecs.mev, pecs.mav, pecs.mrv], [4, 8, 12, 22])
        // Un seuil change : le muscle devient « perso » et les jauges le lisent.
        m.modifierZone("pectoraux", "mav", "13")
        XCTAssertEqual(m.erreur, "")
        XCTAssertEqual(m.zones.first { $0.groupe == "pectoraux" }?.mav, 13)
        XCTAssertEqual(m.zones.first { $0.groupe == "pectoraux" }?.perso, true)
        XCTAssertEqual(ZonesVolume.seuils("pectoraux", profil: a.depot!.coffre.profil)?.mav, 13)
        XCTAssertNotNil(a.depot!.coffre.profil["zonesPerso"]?["pectoraux"])
        // Un nombre à virgule est arrondi, comme `Math.round`.
        m.modifierZone("dos", "mv", "6.6")
        XCTAssertEqual(m.zones.first { $0.groupe == "dos" }?.mv, 7)
        // Des seuils qui n'augmentent pas : refusés, rien ne change.
        m.modifierZone("pectoraux", "mev", "14")
        XCTAssertEqual(m.erreur, "Pectoraux : les seuils doivent aller en augmentant (entretien < progression < zone idéale < trop), de 1 à 40 séries.")
        XCTAssertEqual(m.zones.first { $0.groupe == "pectoraux" }?.mev, 8)
        m.modifierZone("pectoraux", "mrv", "41")
        XCTAssertNotEqual(m.erreur, "")
        m.modifierZone("pectoraux", "mv", "0")
        XCTAssertEqual(m.zones.first { $0.groupe == "pectoraux" }?.mv, 4)
        m.modifierZone("pectoraux", "mv", "abc")
        XCTAssertEqual(m.zones.first { $0.groupe == "pectoraux" }?.mv, 4)
        // Revenir aux valeurs par défaut d'un muscle les efface du profil, et le dernier efface la clé.
        m.modifierZone("pectoraux", "mav", "12")
        XCTAssertEqual(m.erreur, "")
        XCTAssertNil(a.depot!.coffre.profil["zonesPerso"]?["pectoraux"])
        XCTAssertNotNil(a.depot!.coffre.profil["zonesPerso"]?["dos"])
        m.reinitialiserZones("dos")
        XCTAssertNil(a.depot!.coffre.profil["zonesPerso"], "plus aucun muscle personnalisé : la clé disparaît")
        m.modifierZone("triceps", "mrv", "20")
        m.modifierZone("abdos", "mv", "3")
        XCTAssertTrue(m.zonesPersonnalisees)
        m.reinitialiserZones()
        XCTAssertFalse(m.zonesPersonnalisees)
        XCTAssertNil(a.depot!.coffre.profil["zonesPerso"])
    }

    @MainActor
    func testLeRirLeReposEtLesIncrements() async throws {
        let (a, dossier) = await application()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let m = ModeleReglagesMuscu(application: a)
        XCTAssertTrue(m.rirDemande)
        XCTAssertEqual(m.reposDefaut, 90)
        m.demanderRir(false)
        XCTAssertFalse(m.rirDemande)
        XCTAssertEqual(a.depot!.coffre.profil["demanderRir"], .bool(false))
        m.demanderRir(true)
        XCTAssertTrue(m.rirDemande)
        XCTAssertNil(a.depot!.coffre.profil["demanderRir"], "l'état par défaut n'est pas écrit")
        m.choisirRepos(120)
        XCTAssertEqual(m.reposDefaut, 120)
        XCTAssertEqual(Carnet(coffre: a.depot!.coffre).reposDefaut, 120)
        let barre = try XCTUnwrap(m.increments.first { $0.materiel == "barre" })
        XCTAssertEqual(barre.valeur, 2.5)
        m.modifierIncrement("barre", "1,25")
        XCTAssertEqual(m.increments.first { $0.materiel == "barre" }?.valeur, 1.25)
        XCTAssertEqual(Bibliotheque.increment("barre", profil: a.depot!.coffre.profil), 1.25)
        m.modifierIncrement("barre", "51")
        XCTAssertEqual(m.increments.first { $0.materiel == "barre" }?.valeur, 1.25, "hors limites : ignoré")
        m.modifierIncrement("barre", "-1")
        XCTAssertEqual(m.increments.first { $0.materiel == "barre" }?.valeur, 1.25)
        m.modifierIncrement("barre", "0")
        XCTAssertEqual(m.increments.first { $0.materiel == "barre" }?.valeur, 0, "0 : pas de proposition")
        m.modifierIncrement("barre", "2.5")
        XCTAssertNil(a.depot!.coffre.profil["incrementsCharge"], "la valeur par défaut n'est pas écrite")
        XCTAssertEqual(m.increments.count, Bibliotheque.materiels.count)
    }

    @MainActor
    func testLaFenetreDUnProgramme() async throws {
        let (a, dossier) = await application()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let p = ModeleProgres(application: a, periode: "tout", fuseau: TimeZone(identifier: "UTC")!)
        let muscu = try XCTUnwrap(p.muscu)
        let programme = try XCTUnwrap(muscu.programmes.first)
        XCTAssertEqual(programme.surtitre, "Fait " + programme.fois.replacingOccurrences(of: " fois", with: "") + " fois")
        XCTAssertTrue(programme.sous.hasPrefix("Dernière fois "))
        XCTAssertEqual(programme.sous, programme.sous.lowercased().prefix(1).uppercased() + programme.sous.dropFirst().lowercased(), "tout en minuscules, sauf la majuscule du début")
        XCTAssertEqual(programme.puces.count, 2)
        XCTAssertTrue(programme.puces[0].hasPrefix("≈ ") && programme.puces[0].hasSuffix(" kg / séance"), programme.puces[0])
        XCTAssertTrue(programme.puces[1].hasSuffix(" min en moyenne"), programme.puces[1])
        XCTAssertTrue(programme.noteDerniere.hasPrefix("Dernière séance · "))
        let d = try XCTUnwrap(p.detailDernierePassage(programme))
        XCTAssertFalse(d.blocs.isEmpty)
        XCTAssertEqual(d.titre.isEmpty, false)
    }
}
