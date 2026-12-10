import XCTest
@testable import AskesisCoeur

/// Le mannequin du cœur Swift est celui de l'appli web : chaque tracé a la longueur, la boîte et les extrémités que le
/// navigateur lui mesure, et le cadrage d'un corps est celui de `cadrageCorps` (Tests/generer-mannequin.js).
final class MannequinTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "mannequin", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesTracesSontCeuxDuNavigateur() throws {
        let v = try releve()
        let chemins = v["chemins"]?.liste ?? []
        XCTAssertEqual(chemins.count, 325)
        var vus = 0
        var ecartLongueur = 0.0
        // Les tracés, dans l'ordre où le relevé les a pris : par sexe et par vue, le contour puis chaque muscle.
        var attendus: [(sexe: String, vue: Mannequin.Vue, slug: String, chemin: CheminSVG)] = []
        for (sexe, femme) in [("homme", false), ("femme", true)] {
            let planche = try XCTUnwrap(Mannequin.planche(femme: femme))
            for vue in Mannequin.Vue.allCases {
                attendus.append((sexe, vue, "contour", try XCTUnwrap(planche.contours[vue])))
                for m in try XCTUnwrap(planche.musclesDansLOrdre[vue]) { for t in m.traces { attendus.append((sexe, vue, m.slug, t)) } }
            }
        }
        XCTAssertEqual(attendus.count, chemins.count, "autant de tracés que dans la planche du navigateur")
        for (a, c) in zip(attendus, chemins) {
            XCTAssertEqual(c["sexe"]?.texte, a.sexe)
            XCTAssertEqual(c["vue"]?.texte, a.vue.rawValue)
            XCTAssertEqual(c["slug"]?.texte, a.slug)
            let longueur = c["longueur"]?.nombre ?? 0
            let b = c["boite"]?.liste?.map { $0.nombre ?? 0 } ?? []
            let debut = c["debut"]?.liste?.map { $0.nombre ?? 0 } ?? []
            let fin = c["fin"]?.liste?.map { $0.nombre ?? 0 } ?? []
            let titre = "\(a.sexe) \(a.vue.rawValue) \(a.slug) n°\(vus + 1)"
            let l = a.chemin.longueur()
            // Le navigateur mesure la longueur d'une courbe par approximation : on tolère 0,3 %.
            XCTAssertEqual(l, longueur, accuracy: max(0.05, longueur * 0.003), "\(titre) : longueur")
            ecartLongueur = max(ecartLongueur, longueur > 0 ? abs(l - longueur) / longueur : 0)
            let boite = a.chemin.boite()
            XCTAssertEqual(boite.x, b[0], accuracy: 0.15, "\(titre) : x")
            XCTAssertEqual(boite.y, b[1], accuracy: 0.15, "\(titre) : y")
            XCTAssertEqual(boite.largeur, b[2], accuracy: 0.3, "\(titre) : largeur")
            XCTAssertEqual(boite.hauteur, b[3], accuracy: 0.3, "\(titre) : hauteur")
            if let e = a.chemin.extremites(), longueur > 0 {
                XCTAssertEqual(e.debut.x, debut[0], accuracy: 0.01, "\(titre) : début x")
                XCTAssertEqual(e.debut.y, debut[1], accuracy: 0.01, "\(titre) : début y")
                // Le dernier point d'un tracé fermé est son début : le navigateur rend la fin du dernier sous-tracé.
                XCTAssertEqual(e.fin.x, fin[0], accuracy: 0.05, "\(titre) : fin x")
                XCTAssertEqual(e.fin.y, fin[1], accuracy: 0.05, "\(titre) : fin y")
            }
            vus += 1
        }
        print("Mannequin : \(vus) tracés, écart de longueur au plus de \(String(format: "%.4f", ecartLongueur * 100)) %")
    }

    func testLesCadragesSontCeuxDeLAppliWeb() throws {
        let v = try releve()
        let cas = v["cadrages"]?.liste ?? []
        XCTAssertEqual(cas.count, 1600)
        var dos = 0, jambes = 0
        for (k, c) in cas.enumerated() {
            let poids = (c["poids"]?.liste ?? []).map { (groupe: $0.liste?[0].texte ?? "", n: $0.liste?[1].nombre ?? 0) }
            let femme = c["femme"] == .bool(true)
            let haut: Mannequin.Haut = c["haut"]?.texte == "torse" ? .torse : .buste
            let r = Mannequin.cadrage(poids: poids, haut: haut, femme: femme)
            XCTAssertEqual(r.vue.rawValue, c["vue"]?.texte, "cas \(k + 1) \(poids) : vue")
            XCTAssertEqual(r.jambes, c["jambes"] == .bool(true), "cas \(k + 1) \(poids) : jambes")
            let vb = (c["vb"]?.texte ?? "").split(separator: " ").compactMap { Double($0) }
            XCTAssertEqual([r.cadre.x, r.cadre.y, r.cadre.largeur, r.cadre.hauteur], vb, "cas \(k + 1) : cadre")
            if r.vue == .dos { dos += 1 }
            if r.jambes { jambes += 1 }
        }
        print("Cadrages : \(cas.count) cas, \(dos) de dos, \(jambes) sur les jambes")
        XCTAssertGreaterThan(dos, 100)
        XCTAssertGreaterThan(jambes, 100)
    }

    func testLesMusclesSontRattachesAuxGroupes() throws {
        for femme in [false, true] {
            let planche = try XCTUnwrap(Mannequin.planche(femme: femme))
            for vue in Mannequin.Vue.allCases {
                let muscles = try XCTUnwrap(planche.muscles[vue])
                XCTAssertEqual(muscles.last?.slug, "trapezius", "les trapèzes sont dessinés en dernier")
                let groupes = Set(muscles.compactMap(\.groupe))
                XCTAssertTrue(groupes.contains("pectoraux") || vue == .dos)
                XCTAssertTrue(groupes.contains("dos") || vue == .face)
                XCTAssertTrue(groupes.isSuperset(of: ["epaules", "triceps", "trapezes"]))
                XCTAssertNotNil(planche.cadres[vue])
            }
        }
    }

    func testLeLecteurDeTraces() {
        // Relatif, absolu, implicite, collés, exposant, arc.
        let c = CheminSVG("m10 10h5v5H10z M 0,0 l-.5.5 L1e1 2")
        XCTAssertEqual(c.segments, [.deplacer(10, 10), .ligne(15, 10), .ligne(15, 15), .ligne(10, 15), .fermer,
                                    .deplacer(0, 0), .ligne(-0.5, 0.5), .ligne(10, 2)])
        let quart = CheminSVG("M0 0 A10 10 0 0 1 10 10")
        XCTAssertEqual(quart.segments.count, 2)
        XCTAssertEqual(quart.longueur(), 10 * Double.pi / 2, accuracy: 0.01)
        let drapeauxCollés = CheminSVG("M0 0a5 5 0 1110 0")
        XCTAssertEqual(drapeauxCollés.longueur(), 5 * Double.pi, accuracy: 0.01)
        XCTAssertEqual(CheminSVG("M1 1 L2").segments, [.deplacer(1, 1)], "illisible : on garde ce qui précède")
        XCTAssertEqual(CheminSVG("").segments, [])
    }
}
