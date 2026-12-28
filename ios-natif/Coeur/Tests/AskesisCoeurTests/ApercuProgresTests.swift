import XCTest
@testable import AskesisCoeur

/// Un aperçu des pages de Progrès, sans Mac : écrit ce que disent les règles et ce que dessine le cœur, pour `apercu.js`.
/// (`APERCU=dossier`, sinon rien.)
final class ApercuProgresTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    static let mesure: Dessin.Mesure = { t, taille, noir in Double(t.count) * taille * (noir ? 0.575 : 0.54) }

    static func svg(_ d: Dessin, largeur: Double) -> String {
        func f(_ x: Double) -> String { MathJS.fixe(x, 2) }
        var s = ""
        for t in d.traces {
            let c = "var(--d-\(t.teinte.rawValue))", o = t.opacite < 1 ? " opacity=\"\(t.opacite)\"" : ""
            switch t.forme {
            case .plein(let p): if let a = p.first { s += "<path d=\"M\(f(a.x)) \(f(a.y))" + p.dropFirst().map { "L\(f($0.x)) \(f($0.y))" }.joined() + "Z\" fill=\"\(c)\"\(o)/>" }
            case .rond(let p, let r): s += "<circle cx=\"\(f(p.x))\" cy=\"\(f(p.y))\" r=\"\(f(r))\" fill=\"\(c)\"\(o)/>"
            case .barre(let x, let y, let l, let h, let r): s += "<rect x=\"\(f(x))\" y=\"\(f(y))\" width=\"\(f(l))\" height=\"\(f(h))\" rx=\"\(f(r))\" fill=\"\(c)\"\(o)/>"
            case .ligne(let a, let b, let e): s += "<path d=\"M\(f(a.x)) \(f(a.y))L\(f(b.x)) \(f(b.y))\" stroke=\"\(c)\" stroke-width=\"\(e)\" stroke-linecap=\"round\"\(o)/>"
            case .pointilles(let a, let b, let e, let k): s += "<path d=\"M\(f(a.x)) \(f(a.y))L\(f(b.x)) \(f(b.y))\" stroke=\"\(c)\" stroke-width=\"\(e)\" stroke-linecap=\"round\" stroke-dasharray=\"0.1 \(k)\"\(o)/>"
            }
        }
        for t in d.textes {
            s += "<text x=\"\(f(t.x))\" y=\"\(f(t.y))\" text-anchor=\"\(t.ancre == .debut ? "start" : t.ancre == .fin ? "end" : "middle")\" font-size=\"\(t.taille)\" font-weight=\"\(t.noir ? 900 : 700)\" fill=\"var(--d-\(t.teinte.rawValue))\"\(t.detoure ? " style=\"paint-order:stroke;stroke:var(--fond);stroke-width:5px;stroke-linejoin:round\"" : "")>\(t.texte)</text>"
        }
        let h = largeur / d.largeur * d.hauteur
        return "<svg width=\"\(f(largeur))\" height=\"\(f(h))\" viewBox=\"0 \(f(d.haut)) \(f(d.largeur)) \(f(d.hauteur))\" style=\"overflow:visible\">\(s)</svg>"
    }

    private func ligne(_ l: Reperes.Ligne) -> JSONValeur {
        .objet(["nom": .texte(l.sujet.nom), "sujet": .texte(l.sujet.rawValue), "etat": .texte(l.etat.rawValue), "mot": .texte(l.mot), "phrase": .texte(l.phrase), "a": .nombre(l.ideal.lowerBound), "b": .nombre(l.ideal.upperBound),
                "place": l.place.map { .nombre($0) } ?? .nul, "titre": .texte(l.titre), "detail": .texte(l.detail)])
    }

    func testApercu() throws {
        guard let dossier = ProcessInfo.processInfo.environment["APERCU"] else { return }
        var tout: [String: JSONValeur] = [:]
        for (nom, coffre, auj) in Self.personnes() {
            let c = Calculs(coffre: coffre, aujourdHui: auj), s = c.seriesProgres(), carnet = Carnet(coffre: coffre), r = c.reperes(s, carnet: carnet), l = LectureProgres(c, s, carnet)
            let chemin = CheminProgres(r.haut, mesure: Self.mesure)
            var o: [String: JSONValeur] = ["titre": .texte(r.haut.titre), "sous": .texte(r.haut.sous), "fort": .texte(r.haut.fort), "chemin": .texte(Self.svg(chemin.dessin, largeur: 366)),
                "hx": .nombre(chemin.hector.x), "hy": .nombre(chemin.hector.y), "pale": .bool(chemin.pale), "lignes": .liste(r.lignes.map(ligne)),
                "ct": .texte(r.conseil.titre), "cs": .texte(r.conseil.sous), "cb": .texte(r.conseil.bouton)]
            for (cle, p) in [("7", PeriodeProgres.jours7), ("30", .jours30), ("90", .mois3), ("180", .mois6), ("365", .an), ("tout", .tout)] {
                let po = l.detailPoids(p), re = l.detailRepas(p), fo = l.detailForce(p), ca = l.detailCardio(p)
                o["poids" + cle] = .objet(["titre": .texte(po.titre), "sous": .texte(po.sous), "dessin": .texte(po.courbe.map { Self.svg($0.dessin(mesure: Self.mesure), largeur: 366) } ?? ""),
                    "touche": .texte(po.courbe.map { Self.svg($0.dessin(touche: $0.pesees.count / 2, mesure: Self.mesure), largeur: 366) } ?? ""), "vide": .texte(po.vide ?? ""), "evolution": .texte(po.evolution),
                    "liens": .liste([po.but, po.pesees, po.gras, po.taille].map { .texte($0) })])
                o["repas" + cle] = .objet(["titre": .texte(re.titre), "sous": .texte(re.sous), "dessin": .texte(Self.svg(re.batons.dessin(mesure: Self.mesure), largeur: 366)),
                    "touche": .texte(Self.svg(re.batons.dessin(touche: re.batons.batons.count - 4, mesure: Self.mesure), largeur: 366)), "compte": .texte(re.compte), "notes": .liste(re.notes.map { .texte($0) }), "proteines": ligne(re.proteines), "eau": ligne(re.eau)])
                o["force" + cle] = .objet(["titre": .texte(fo.titre), "sous": .texte(fo.sous), "leves": .liste(fo.leves.map { .liste([.texte($0.nom), .texte($0.avant), .texte($0.maintenant), .texte($0.suite), .nombre($0.partAvant), .nombre($0.part), .bool($0.nouveau)]) }),
                    "records": .texte(fo.records), "seances": .texte(fo.seances)])
                o["cardio" + cle] = .objet(["titre": .texte(ca.titre), "sous": .texte(ca.sous), "dessin": .texte(Self.svg(ca.batons.dessin(mesure: Self.mesure), largeur: 366)), "compte": .texte(ca.compte), "semaine": .texte(ca.semaine), "pas": ligne(ca.pas)])
            }
            tout[nom] = .objet(o)
        }
        try Data(JSONValeur.objet(tout).json.utf8).write(to: URL(fileURLWithPath: dossier + "/apercu.json"))
    }

    /// Quelques personnes : le compte de démonstration, et des vies inventées.
    static func personnes() -> [(String, Coffre, String)] {
        typealias C = ReperesTests.Compte
        let auj = ReperesTests.auj
        func vie(_ n: Int, de: Double, r: Double, kcal: Double, but: String = "seche", vise: Double?, seances: Bool = true, tous: Int = 2, eau: Bool = true, pas: Double = 6500, minutes: Double = 45, partiel: Int = 9) -> Coffre {
            var x = C(taille: 178, age: 34, sexe: "m", vise: vise), h = ReperesTests.Hasard(etat: 42)
            for k in stride(from: n, through: 0, by: -1) {
                x.objectif(k, but)
                if k % tous == 0 { x.pesee(k, de + r * Double(n - k) / 7 + h.n(0.35)) }
                if k > 0, k % 6 != 5 { x.mange(k, kcal + h.n(170) + (k % 7 == 2 ? 260 : 0), p: 118 + h.n(14)) }
                if k % partiel == 4 { x.mange(k, 640) }
                x.pas(k, pas + h.n(1500))
                if eau && k % 3 != 0 { x.jour(k) { $0["eauMl"] = .nombre(1750) } }
                if k % 7 == 1 || k % 7 == 4 { x.cardio(k, minutes, intensite: 2) }
                if seances && [0, 2, 5].contains(k % 7) {
                    let c = Double(n - k) / 90
                    x.seance(k, [("e1", (55 + 5 * c).rounded(), 12), ("e24", (45 + 5 * c).rounded(), 12), ("e42", (33 + 2 * c).rounded(), 10), ("e55", (23 + 2 * c).rounded(), 12), ("e39", (80 + 9 * c).rounded(), 8)])
                }
            }
            x.c.profil["mesures"] = .objet([ReperesTests.j(6): ["grassePct": 18, "tailleCm": 84, "muscleKg": 58], ReperesTests.j(40): ["grassePct": 19.2, "tailleCm": 86, "muscleKg": 57.6]])
            return x.c
        }
        var l: [(String, Coffre, String)] = [
            ("normal", vie(200, de: 82, r: -0.3, kcal: 1700, vise: 72), auj),
            ("masse", vie(120, de: 68, r: 0.18, kcal: 2700, but: "masse", vise: 76), auj),
            ("neuf", vie(5, de: 80, r: -0.3, kcal: 1700, vise: 74, seances: false), auj),
            ("garder", vie(150, de: 80, r: 0, kcal: 2300, but: "maintien", vise: nil, pas: 9100, minutes: 90), auj),
            ("vite", vie(90, de: 92, r: -1.25, kcal: 1300, vise: 74, tous: 1), auj),
            ("remonte", vie(90, de: 79, r: 0.35, kcal: 2100, vise: 72, tous: 7), auj),
            ("rien", C().c, auj)
        ]
        for (nom, graine) in [("hasard1", 11), ("hasard2", 23), ("hasard3", 57)] as [(String, UInt64)] { l.append((nom, ReperesTests.vie(graine, jours: 200).c, auj)) }
        return l
    }
}
