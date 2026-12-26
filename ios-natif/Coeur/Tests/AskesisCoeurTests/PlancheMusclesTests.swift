import XCTest
@testable import AskesisCoeur

/// La planche du corps : quels muscles ont leur nom, de quel côté, dans quel ordre, et ce qu'ils disent.
final class PlancheMusclesTests: XCTestCase {
    private func planche(_ muscles: [(String, Double)], autres: Int = 0, femme: Bool = false, profil: [String: JSONValeur] = [:]) -> PlancheMuscles {
        PlancheMuscles(muscles.map { Carnet.PoidsGroupe(groupe: $0.0, n: $0.1) }, autres: autres, profil: profil, femme: femme)
    }

    private func noms(_ l: [PlancheMuscles.Nom]) -> [String] { l.map(\.nom) }

    func testUneSeancePecsTriceps() {
        let p = planche([("triceps", 17), ("dos", 16), ("pectoraux", 8.5), ("epaules", 8)], autres: 3)
        XCTAssertEqual(noms(p.gauche), ["Épaules", "Pectoraux"])
        XCTAssertEqual(noms(p.droite), ["Triceps", "Dos"])
        XCTAssertEqual(p.autres, 3)
        XCTAssertEqual(p.gauche.map(\.series), ["8", "8,5"])
        XCTAssertEqual(p.gauche.map(\.etat), [.avant("16"), .avant("12")])
        XCTAssertEqual(p.droite.map(\.etat), [.dedans, .dedans])
        XCTAssertEqual(p.gauche.last?.lu, "Pectoraux : 8,5 séries en 7 jours, zone idéale à partir de 12")
        XCTAssertEqual(p.droite.first?.lu, "Triceps : 17 séries en 7 jours, zone idéale")
    }

    func testUneSeanceCorpsEntier() {
        let tous: [(String, Double)] = [("quadriceps", 13), ("pectoraux", 14), ("dos", 17), ("epaules", 18), ("triceps", 15), ("fessiers", 12), ("biceps", 15), ("ischios", 11), ("mollets", 13), ("abdos", 17)]
        let p = planche(tous)
        // Trois de chaque côté, les premiers de la liste ; les autres se voient à leur couleur.
        XCTAssertEqual(noms(p.gauche), ["Épaules", "Pectoraux", "Quadriceps"])
        XCTAssertEqual(noms(p.droite), ["Triceps", "Dos", "Fessiers"])
        XCTAssertEqual(p.autres, 4)
        XCTAssertTrue((p.gauche + p.droite).allSatisfy { $0.etat == .dedans })
    }

    func testUnMuscleVisibleDesDeuxCotesPrendLaPlaceLibre() {
        // La semaine d'une personne qui ne fait que le haut : l'épaule passe au dos, où il reste une place.
        let p = planche([("triceps", 17), ("dos", 16), ("biceps", 11.5), ("avant_bras", 9), ("pectoraux", 8.5), ("epaules", 8), ("abdos", 2)])
        XCTAssertEqual(noms(p.gauche), ["Pectoraux", "Biceps", "Avant-bras"])
        XCTAssertEqual(noms(p.droite), ["Épaules", "Triceps", "Dos"])
        XCTAssertEqual(p.autres, 1)
        // Un côté plein : son muscle visible des deux passe en face pour laisser entrer celui qui n'a qu'un côté.
        let q = planche([("epaules", 10), ("pectoraux", 9), ("biceps", 8), ("quadriceps", 7)])
        XCTAssertEqual(noms(q.gauche), ["Pectoraux", "Biceps", "Quadriceps"])
        XCTAssertEqual(noms(q.droite), ["Épaules"])
        XCTAssertEqual(q.autres, 0)
        // Trois d'un côté, un de l'autre : la planche s'équilibre.
        let r = planche([("epaules", 10), ("pectoraux", 9), ("biceps", 8)])
        XCTAssertEqual([r.gauche.count, r.droite.count], [2, 1])
        // Un muscle d'un seul côté ne bouge jamais.
        XCTAssertEqual(noms(planche([("pectoraux", 9), ("biceps", 8), ("quadriceps", 7)]).gauche), ["Pectoraux", "Biceps", "Quadriceps"])
    }

    func testTropEtSeuilsPersonnels() {
        XCTAssertEqual(planche([("triceps", 18)]).droite.first?.etat, .trop)
        XCTAssertEqual(planche([("triceps", 18)]).droite.first?.lu, "Triceps : 18 séries en 7 jours, trop")
        XCTAssertEqual(planche([("triceps", 0)]).droite.first?.lu, "Triceps : 0 série en 7 jours, zone idéale à partir de 10")
        // Ses propres seuils : la zone idéale des pectoraux commence à 20.
        XCTAssertEqual(planche([("pectoraux", 14)], profil: ["zonesPerso": ["pectoraux": ["mav": 20]]]).gauche.first?.etat, .avant("20"))
        XCTAssertTrue(planche([("cardio", 3)]).estVide, "le cardio n'est pas un muscle")
    }

    /// Chaque muscle suivi a son point, sur le bon dessin et du bon côté ; de haut en bas, les noms suivent le corps.
    func testChaqueMuscleASonPoint() throws {
        for femme in [false, true] {
            let cadres = try XCTUnwrap(Mannequin.planche(femme: femme)?.cadres)
            for g in ZonesVolume.defauts.keys {
                for v in Mannequin.vues(g) {
                    let c = try XCTUnwrap(cadres[v]), p = try XCTUnwrap(Mannequin.reperes[femme]?[v]?[g], "\(g) \(v)")
                    XCTAssertTrue(p.y > c.y && p.y < c.y + c.hauteur, "\(g) \(v)")
                    let milieu = c.x + c.largeur / 2
                    XCTAssertTrue(v == .face ? p.x > c.x && p.x < milieu : p.x > milieu && p.x < c.x + c.largeur, "\(g) \(v)")
                }
            }
            let p = planche([("ischios", 1), ("fessiers", 1), ("triceps", 1), ("quadriceps", 1), ("pectoraux", 1), ("epaules", 1)], femme: femme)
            XCTAssertEqual(noms(p.gauche), ["Épaules", "Pectoraux", "Quadriceps"])
            XCTAssertEqual(noms(p.droite), ["Triceps", "Fessiers", "Ischio-jambiers"])
            for cote in [p.gauche, p.droite] { XCTAssertEqual(cote.map(\.y), cote.map(\.y).sorted()) }
        }
    }
}
