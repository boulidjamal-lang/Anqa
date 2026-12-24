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
            // Les trapèzes du dos sont redessinés dans l'app (testLesTrapezesDuDosSontRedessines) : seul leur rang compte ici.
            if a.vue == .dos && a.slug == "trapezius" { vus += 1; continue }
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

    /// Les trapèzes du dos de l'app : symétriques autour de la colonne, dans la silhouette, et par-dessus les rhomboïdes (le
    /// trait de 6 unités qui lisse chaque muscle déborde de 3 : aucun bout de rhomboïde ne dépasse en lamelle).
    func testLesTrapezesDuDosSontRedessines() throws {
        func dedans(_ p: (x: Double, y: Double), _ poly: [(x: Double, y: Double)]) -> Bool {
            var c = false
            var j = poly.count - 1
            for i in poly.indices {
                let a = poly[i], b = poly[j]
                if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { c.toggle() }
                j = i
            }
            return c
        }
        for femme in [false, true] {
            let planche = try XCTUnwrap(Mannequin.planche(femme: femme))
            let dos = try XCTUnwrap(planche.musclesDansLOrdre[.dos])
            let trap = try XCTUnwrap(dos.first { $0.slug == "trapezius" })
            XCTAssertEqual(trap.traces, (Mannequin.trapezes[femme] ?? []).map(CheminSVG.init), "les trapèzes de l'app")
            XCTAssertEqual(trap.traces.count, 2)
            XCTAssertEqual(planche.muscles[.dos]?.last?.slug, "trapezius", "dessinés en dernier")
            let gauche = trap.traces[0].polylignes(pas: 24).flatMap { $0 }, droite = trap.traces[1].polylignes(pas: 24).flatMap { $0 }
            // Le miroir : la colonne passe au milieu des deux pointes du haut.
            let axe = (gauche[0].x + droite[0].x) / 2
            XCTAssertEqual(gauche.count, droite.count)
            for (g, d) in zip(gauche, droite) {
                XCTAssertEqual(g.x, 2 * axe - d.x, accuracy: 0.01)
                XCTAssertEqual(g.y, d.y, accuracy: 0.01)
            }
            // Dans la silhouette (le dessin est découpé au contour : quelques unités de trop au bord du cou ne se voient pas).
            let contour = try XCTUnwrap(planche.contours[.dos]).polylignes(pas: 24)
            var horsDuCorps = 0.0
            for p in gauche + droite where !contour.contains(where: { dedans(p, $0) }) {
                horsDuCorps = max(horsDuCorps, contour.map { distance(p, $0) }.min() ?? .infinity)
            }
            XCTAssertLessThanOrEqual(horsDuCorps, 6, "\(femme ? "femme" : "homme") : les trapèzes restent dans le corps")
            // Par-dessus les rhomboïdes.
            let rhombo = try XCTUnwrap(dos.first { $0.slug == "rhomboids" })
            for (k, t) in rhombo.traces.enumerated() {
                let poly = k == 0 ? gauche : droite
                for p in t.polylignes(pas: 8).flatMap({ $0 }) {
                    XCTAssertTrue(dedans(p, poly) || distance(p, poly) <= 3, "\(femme ? "femme" : "homme") : rhomboïde (\(p.x), \(p.y)) sous le trapèze")
                }
            }
        }
    }

    /// La distance d'un point à une ligne brisée.
    private func distance(_ p: (x: Double, y: Double), _ poly: [(x: Double, y: Double)]) -> Double {
        var d = Double.infinity
        for i in poly.indices.dropFirst() {
            let a = poly[i - 1], b = poly[i]
            let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
            let t = l > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l)) : 0
            d = min(d, hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy)))
        }
        return d
    }

    /// Le nombre de tours du tracé autour d'un point : non nul, le point est rempli (la règle du dessin).
    private func tours(_ lignes: [[(x: Double, y: Double)]], _ x: Double, _ y: Double) -> Int {
        var n = 0
        for l in lignes {
            var a = l[l.count - 1]
            for b in l {
                defer { a = b }
                if (a.y <= y) == (b.y <= y) { continue }
                let cote = (b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)
                if a.y <= y, b.y > y, cote > 0 { n += 1 } else if a.y > y, b.y <= y, cote < 0 { n -= 1 }
            }
        }
        return n
    }

    /// La tête et les cheveux font partie du corps : la silhouette couvre le contour, la tête et les cheveux, sans trou là où ils
    /// se croisent, et rien d'autre ; aucun muscle n'en dépasse.
    func testLaSilhouetteGardeLaTeteEtLesCheveux() throws {
        for femme in [false, true] {
            let planche = try XCTUnwrap(Mannequin.planche(femme: femme))
            for vue in Mannequin.Vue.allCases {
                let nom = "\(femme ? "femme" : "homme") \(vue.rawValue)"
                let muscles = try XCTUnwrap(planche.muscles[vue]), cadre = try XCTUnwrap(planche.cadres[vue]), sommet = try XCTUnwrap(planche.sommets[vue])
                let silhouette = try XCTUnwrap(planche.silhouettes[vue]), contour = try XCTUnwrap(planche.contours[vue])
                XCTAssertTrue(muscles.contains { $0.slug == "hair" }, "\(nom) : des cheveux")
                XCTAssertFalse(muscles.contains { $0.slug == "rhomboids" }, "\(nom) : sous les trapèzes")
                let formes = ([contour] + muscles.filter { $0.slug == "head" || $0.slug == "hair" }.flatMap(\.traces)).map { $0.polylignes(pas: 5) }
                let corps = silhouette.polylignes(pas: 5)
                var dedans = 0
                for y in stride(from: cadre.y + 1.3, to: cadre.y + cadre.hauteur, by: 17) {
                    for x in stride(from: cadre.x + 1.7, to: cadre.x + cadre.largeur, by: 17) {
                        let attendu = formes.contains { tours($0, x, y) != 0 }
                        XCTAssertEqual(tours(corps, x, y) != 0, attendu, "\(nom) en (\(x), \(y))")
                        if attendu { dedans += 1 }
                    }
                }
                XCTAssertGreaterThan(dedans, 500, nom)
                // Toute entière dans la planche, et plus haute que le contour qui coupait la tête.
                XCTAssertGreaterThanOrEqual(sommet.haut, cadre.y - 0.5, nom)
                XCTAssertLessThanOrEqual(sommet.bas, cadre.y + cadre.hauteur + 0.5, nom)
                XCTAssertLessThan(sommet.haut, contour.boite().y - 60, "\(nom) : le haut du crâne")
                for m in muscles where !["trapezius", "head", "hair"].contains(m.slug) {
                    for t in m.traces { for p in t.polylignes(pas: 2).flatMap({ $0 }) where tours(corps, p.x, p.y) == 0 {
                        XCTAssertLessThan(corps.map { distance(p, $0) }.min() ?? .infinity, 4, "\(nom) : \(m.slug) dépasse en (\(p.x), \(p.y))")
                    } }
                }
            }
        }
    }

    func testUnTraceALEnvers() {
        let c = CheminSVG("M0 0L10 0C14 0 14 10 10 10L0 10ZM20 20L30 20L30 30Z")
        XCTAssertEqual(c.inverse.segments, [.deplacer(0, 10), .ligne(10, 10), .cubique(14, 10, 14, 0, 10, 0), .ligne(0, 0), .fermer,
                                            .deplacer(30, 30), .ligne(30, 20), .ligne(20, 20), .fermer])
        XCTAssertEqual(c.inverse.aireOrientee(), -c.aireOrientee(), accuracy: 1e-9)
        XCTAssertEqual(c.premierTrace.segments.count, 5)
        XCTAssertEqual(c.inverse.longueur(), c.longueur(), accuracy: 1e-9)
    }

    /// Les cadres de l'app : le buste montre toute la tête, les jambes les hanches et les pieds, sans les mains.
    func testLesCadresDeLApp() throws {
        for femme in [false, true] {
            let planche = try XCTUnwrap(Mannequin.planche(femme: femme))
            for vue in Mannequin.Vue.allCases {
                let sommet = try XCTUnwrap(planche.sommets[vue]), muscles = try XCTUnwrap(planche.muscles[vue])
                func boites(_ slugs: [String]) -> [(x: Double, y: Double, largeur: Double, hauteur: Double)] { muscles.filter { slugs.contains($0.slug) }.flatMap(\.traces).map { $0.boite(pas: 8) } }
                for haut in [Mannequin.Haut.buste, .torse] {
                    let c = Mannequin.cadreDessine(jambes: false, haut: haut, vue: vue, femme: femme)
                    XCTAssertLessThan(c.y, sommet.haut)
                    for b in boites(["head", "hair", "chest", "upper-back", "biceps", "triceps", "abs", "lower-back", "deltoids"]) {
                        XCTAssertTrue(b.x >= c.x && b.x + b.largeur <= c.x + c.largeur && b.y + b.hauteur <= c.y + c.hauteur, "\(femme) \(vue) \(haut)")
                    }
                }
                let j = Mannequin.cadreDessine(jambes: true, haut: .torse, vue: vue, femme: femme)
                XCTAssertGreaterThan(j.y + j.hauteur, sommet.bas)
                for b in boites(["quadriceps", "hamstring", "gluteal", "calves", "tibialis", "adductors", "feet"]) {
                    XCTAssertTrue(b.x >= j.x && b.x + b.largeur <= j.x + j.largeur && b.y + b.hauteur <= j.y + j.hauteur && b.y >= j.y, "\(femme) \(vue) jambes")
                }
                for b in boites(["hands"]) { XCTAssertTrue(b.x + b.largeur < j.x || b.x > j.x + j.largeur, "\(femme) \(vue) : une main à côté des jambes") }
            }
        }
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
