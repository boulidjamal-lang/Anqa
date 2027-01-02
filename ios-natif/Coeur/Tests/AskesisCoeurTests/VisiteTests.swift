import XCTest
@testable import AskesisCoeur

/// La visite guidée : elle ne parle que de ce qui est à l'écran, et chaque écran n'est montré qu'une fois.
final class VisiteTests: XCTestCase {
    func testLeTexteSuitCeQuiEstAffiche() {
        func lu(_ l: [Visite.Etape]) -> String { l.map { $0.titre + " " + $0.texte }.joined(separator: " ") }
        let plein = Visite.jour(palier: true, conseils: 5, bulle: true, sante: true, prevu: "≈ 910")
        XCTAssertEqual(plein.map(\.id), ["palier", "semaine", "anneaux", "reste", "hector", "suivi", "repas", "plus"])
        XCTAssertTrue(lu(plein).contains("mes 5 conseils") && lu(plein).contains("« ≈ 910 »") && lu(plein).contains("La bulle rouge"))
        let nu = Visite.jour(palier: false, conseils: nil, bulle: false, sante: false, prevu: nil)
        XCTAssertEqual(nu.map(\.id), ["semaine", "anneaux", "reste", "suivi", "repas", "plus"])
        XCTAssertFalse(lu(nu).contains("conseils en entier") || lu(nu).contains("≈") || lu(nu).contains("bulle rouge") || lu(nu).contains("arrivent seuls depuis"))
        XCTAssertFalse(lu(Visite.jour(palier: true, conseils: 1, bulle: false, sante: true, prevu: nil)).contains("bulle"))
        XCTAssertEqual(Visite.ajout(reprise: false, tuiles: false, photo: false).map(\.id), ["chercher", "facons", "total"])
        XCTAssertFalse(lu(Visite.ajout(reprise: true, tuiles: true, photo: false)).contains("Photo IA"))
        XCTAssertEqual(Visite.seance(programmee: false, semaine: false, programmes: false, ia: false).map(\.id), ["mode", "reglages", "gymbros", "dujour", "creer"])
        XCTAssertFalse(lu(Visite.seance(programmee: false, semaine: false, programmes: false, ia: false)).contains("propose un programme"))
        XCTAssertEqual(Visite.seance(programmee: true, semaine: true, programmes: true, ia: true).map(\.id), ["mode", "reglages", "gymbros", "dujour", "muscles", "programmes", "creer", "programme-ia"])
        XCTAssertEqual(Visite.seance(muscu: false, programmee: true, semaine: true, programmes: true, ia: true).map(\.id), ["mode", "reglages", "gymbros"])
        XCTAssertFalse(lu(Visite.encours(derniere: false, voisins: false)).contains("La dernière fois »"))
    }

    /// Progrès, dans tous ses cas : pas de drapeau sans poids visé, pas de rond tant qu'il n'y en a pas sur la barre.
    @MainActor
    func testProgresNeMontreQueCeQuiExiste() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dossier) }
        for cas in ["route", "rien", "neuf", "sansbut", "contraire", "oubli", "garder"] {
            let a = await Demonstration.application(dossier: dossier.appendingPathComponent(cas), progres: cas)
            let r = try XCTUnwrap(ModeleProgres(application: a).reperes, cas)
            let l = Visite.progres(r, bouton: false), chemin = l[0].texte
            XCTAssertEqual(chemin.contains("Le drapeau, c'est"), r.haut.but != nil, cas)
            XCTAssertEqual(chemin.contains("Mon casque"), r.haut.actuel != nil, cas)
            XCTAssertEqual(chemin.contains("poids de départ"), r.haut.depart != nil, cas)
            XCTAssertEqual(l.dropFirst().dropLast().map(\.id), r.lignes.map { "ligne-\($0.sujet.rawValue)" }, cas)
            XCTAssertEqual(l[1].texte.contains("le rond, c'est toi"), r.lignes[0].place != nil, cas)
        }
    }

    @MainActor
    func testChaqueEcranUneSeuleFois() async {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        XCTAssertFalse(Visite.ecrans.contains { a.visiteAFaire($0) }, "un compte d'avant la visite ne la voit que s'il la demande")
        a.choisirInterets(["nutrition"])
        XCTAssertEqual(Visite.ecrans.filter { a.visiteAFaire($0) }, ["jour", "ajout", "progres"])
        a.finirVisite("jour")
        XCTAssertFalse(a.visiteAFaire("jour"))
        a.revoirVisites()
        XCTAssertEqual(Visite.ecrans.filter { a.visiteAFaire($0) }, Visite.ecrans)
    }
}
