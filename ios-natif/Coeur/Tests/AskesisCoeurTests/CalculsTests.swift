import XCTest
@testable import AskesisCoeur

// Les résultats du cœur, dans la forme où l'appli web rend les siens (Tests/generer-calculs.js).

extension Totaux {
    var formeWeb: JSONValeur {
        ["kcal": .nombre(kcal), "p": .nombre(proteines), "c": .nombre(glucides), "f": .nombre(lipides), "fib": .nombre(fibres), "suc": .nombre(sucres),
         "sel": .nombre(sel), "ags": .nombre(grasSatures), "renseignes": .nombre(Double(renseignes)), "aliments": .nombre(Double(aliments))]
    }
}

extension SeancePrevue {
    var formeWeb: JSONValeur {
        ["date": .texte(date), "source": .texte(source), "programmeDuJour": .bool(programmeDuJour), "programmeFixe": .bool(programmeFixe),
         "programme": aProgramme ? ["id": programmeId ?? .nul, "nom": programmeNom ?? .nul] : .nul,
         "nom": aProgramme ? (programmeNom ?? .nul) : "Séance",
         "series": .nombre(series), "duree": .nombre(duree), "kcal": .nombre(kcal), "origine": .texte(origine), "nbBase": .nombre(Double(nbBase)),
         "heure": heure.map { .nombre($0) } ?? .nul]
    }
}

extension Ajustement {
    var formeWeb: JSONValeur {
        var o: [String: JSONValeur] = ["jours": .nombre(Double(jours)), "pesees": .nombre(Double(pesees)), "kcal": .nombre(kcal), "lundi": .texte(lundi),
                                       "ref": ref.map { .nombre($0) } ?? .nul, "facteur": .nombre(facteur)]
        if let v = reelle { o["reelle"] = .nombre(v) }
        if let v = conso { o["conso"] = .nombre(v) }
        if let v = formule { o["formule"] = .nombre(v) }
        if let v = pente { o["pente"] = .nombre(v) }
        if let v = confiance { o["confiance"] = .nombre(v) }
        if let v = gras { o["gras"] = .bool(v) }
        return .objet(o)
    }
}

extension Cibles {
    var formeWeb: JSONValeur {
        ["target": .nombre(cible), "protein": .nombre(proteines), "carbs": .nombre(glucides), "fat": .nombre(lipides), "cibleBase": .nombre(cibleBase),
         "reprise": .nombre(reprise), "workoutKcal": .nombre(depenseSeances), "seancePrevue": seancePrevue?.formeWeb ?? .nul, "prevueKcal": .nombre(prevueKcal),
         "prevueObjectif": .nombre(prevueObjectif), "bmr": .nombre(metabolisme), "plancher": .nombre(plancher), "tdee": .nombre(depense),
         "tdeeFormule": .nombre(depenseFormule), "correction": .nombre(correction), "ajustement": ajustement?.formeWeb ?? .nul, "stepsKcal": .nombre(depensePas),
         "poids": .nombre(poids), "poidsEstime": .bool(poidsEstime), "goal": objectif, "sousPlancher": .bool(sousPlancher),
         "plancherRaison": .texte(plancherRaison), "estime": .bool(estime)]
    }
}

enum Comparer {
    /// Le premier écart entre ce que rend l'appli web et ce que rend le cœur, ou `nil`. Les nombres doivent être
    /// les mêmes jusqu'au dernier chiffre : les deux font les mêmes opérations, dans le même ordre.
    static func ecart(_ attendu: JSONValeur, _ rendu: JSONValeur, _ chemin: String = "") -> String? {
        switch (attendu, rendu) {
        case (.nombre(let a), .nombre(let b)):
            return a == b ? nil : "\(chemin) : attendu \(a), rendu \(b)"
        case (.texte(let t), .nombre(let b)) where ["NaN", "Infinity", "-Infinity"].contains(t):
            let ok = t == "NaN" ? b.isNaN : (b.isInfinite && (b < 0) == (t == "-Infinity"))
            return ok ? nil : "\(chemin) : attendu \(t), rendu \(b)"
        case (.objet(let a), .objet(let b)):
            for k in JSONValeur.clesTriees(a.merging(b) { x, _ in x }) {
                guard let x = a[k] else { return "\(chemin).\(k) : en trop (\(b[k]?.canonique ?? ""))" }
                guard let y = b[k] else { return "\(chemin).\(k) : manque (attendu \(x.canonique))" }
                if let e = ecart(x, y, chemin + "." + k) { return e }
            }
            return nil
        case (.liste(let a), .liste(let b)):
            if a.count != b.count { return "\(chemin) : \(a.count) éléments attendus, \(b.count) rendus\n  attendu : \(attendu.canonique.prefix(600))\n  rendu   : \(rendu.canonique.prefix(600))" }
            for (i, (x, y)) in zip(a, b).enumerated() {
                if let e = ecart(x, y, chemin + "[\(i)]") { return e }
            }
            return nil
        default:
            return attendu == rendu ? nil : "\(chemin) : attendu \(attendu.canonique.prefix(300)), rendu \(rendu.canonique.prefix(300))"
        }
    }
}

/// Les calculs du cœur contre ceux de l'appli web, sur des comptes tirés au hasard (Tests/generer-calculs.js).
final class CalculsTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "calculs", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private func nombreOuNul(_ x: Double?) -> JSONValeur { x.map { .nombre($0) } ?? .nul }

    func testLesComptesDonnentLesMemesChiffresQueLAppliWeb() throws {
        let mondes = try XCTUnwrap(releve()["mondes"]?.liste)
        XCTAssertGreaterThanOrEqual(mondes.count, 60)
        var faits = 0, mauvais = 0
        var vus: [String: Int] = [:]
        for m in mondes {
            let journees = m["journees"]?.objet ?? [:]
            let calculs = Calculs(journees: journees, profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                                  aujourdHui: m["aujourdHui"]?.texte ?? "", accesPro: m["accesPro"]?.bool ?? true,
                                  fuseau: try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? "")))
            for a in m["appels"]?.liste ?? [] {
                let f = a["f"]?.texte ?? "", jour = a["jour"]?.texte
                let rendu: JSONValeur
                switch f {
                case "habitudes":
                    let h = calculs.habitudesSeance()
                    rendu = ["jours": .liste(h.jours.map { .nombre(Double($0)) }), "semaines": .nombre(Double(h.semaines)), "pause": .bool(h.pause)]
                case "prochaines": rendu = .liste(calculs.prochainesSeances(Int(a["n"]?.nombre ?? 0)).map(\.formeWeb))
                case "poids": rendu = .nombre(calculs.dernierPoidsConnu(jour ?? ""))
                case "grasse": rendu = nombreOuNul(calculs.derniereGrassePctConnue(jour ?? ""))
                case "objectif": rendu = calculs.dernierObjectifConnu(jour ?? "")
                case "correction": rendu = calculs.correctionMaintenance(jour ?? "")?.formeWeb ?? .nul
                case "eau": rendu = .nombre(calculs.quotaEau(jour ?? ""))
                case "detail":
                    var avec = calculs
                    if let sport = a["avec"], let j = jour {
                        // La même journée avec une séance de plus, déjà faite.
                        var modifiees = journees
                        var journee = Coffre.journeeOuverte(journees[j])
                        journee["workouts"] = .liste((journee["workouts"]?.liste ?? []) + [sport])
                        modifiees[j] = .objet(journee)
                        avec = Calculs(journees: modifiees, profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                                       aujourdHui: m["aujourdHui"]?.texte ?? "", accesPro: m["accesPro"]?.bool ?? true, fuseau: calculs.fuseau)
                    }
                    let d = avec.detailDepense(jour ?? "")
                    let lignes = d.lignes + [d.eau]
                    rendu = ["lignes": .liste(lignes.map { [.texte($0.libelle), .texte($0.valeur)] }), "gras": .liste(lignes.map { .bool($0.total) }),
                             "note": d.note.map { .texte($0) } ?? .nul, "poids": .texte(d.notePoids)]
                case "texteAjustement":
                    if a["coupe"] == true {
                        var profil = m["profil"]?.objet ?? [:]
                        profil["ajustementBalance"] = false
                        rendu = .texte(Calculs(journees: journees, profil: profil, programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [], aujourdHui: m["aujourdHui"]?.texte ?? "",
                                               accesPro: m["accesPro"]?.bool ?? true, fuseau: calculs.fuseau).texteAjustement())
                    } else {
                        rendu = .texte(calculs.texteAjustement())
                    }
                case "cibles":
                    let brut = a["brut"]?.bool ?? false, sansSemaine = a["sansSemaine"]?.bool ?? false
                    if let fabriquee = a["journee"] {
                        rendu = calculs.cibles(journee: fabriquee, jour: jour, gardee: false, brut: brut, sansSemaine: sansSemaine).formeWeb
                    } else {
                        let j = try XCTUnwrap(jour)
                        rendu = calculs.cibles(journee: journees[j] ?? .objet(Coffre.journeeVide), jour: j, gardee: true, brut: brut, sansSemaine: sansSemaine).formeWeb
                        if !brut && !sansSemaine { XCTAssertEqual(calculs.cibles(jour: j).formeWeb, rendu) }
                    }
                case "totaux": rendu = Calculs.totaux(journees[jour ?? ""]).formeWeb
                case "repas": rendu = .liste(Calculs.repas.map { .nombre(Calculs.kcalRepas(journees[jour ?? ""], $0)) })
                default:
                    XCTFail("calcul inconnu : \(f)")
                    continue
                }
                faits += 1
                vus[f, default: 0] += 1
                if let e = Comparer.ecart(a["rendu"] ?? .nul, rendu) {
                    mauvais += 1
                    if mauvais <= 6 { XCTFail("compte \(m["graine"]?.canonique ?? "?") (\(m["fuseau"]?.texte ?? ""), aujourd'hui \(m["aujourdHui"]?.texte ?? "")) — \(f) \(jour ?? "") \(a["journee"] != nil ? "(journée fabriquée)" : "")\(e)") }
                }
            }
        }
        XCTAssertEqual(mauvais, 0, "\(mauvais) calculs sur \(faits) s'écartent de l'appli web")
        XCTAssertGreaterThan(faits, 4000)
        for f in ["habitudes", "prochaines", "poids", "grasse", "objectif", "correction", "cibles", "totaux", "repas", "eau", "texteAjustement", "detail"] { XCTAssertGreaterThan(vus[f] ?? 0, 0, f) }
    }

    func testLaDepenseDUneSeance() throws {
        let cas = try XCTUnwrap(releve()["seules"]?["kcalSeance"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 300)
        func present(_ v: JSONValeur?) -> JSONValeur? { v.flatMap { $0.estNul ? nil : $0 } }   // « null » dans le relevé : argument absent
        for c in cas {
            let rendu = Calculs.kcalSeance(type: present(c["type"]), minutes: present(c["minutes"]), poids: c["poids"]?.nombre ?? 0, seriesFaites: present(c["seriesFaites"]),
                                           intensite: present(c["intensite"]), distance: present(c["distance"]), metabolisme: present(c["bmr"]).map { MathJS.nombre($0) })
            XCTAssertNil(Comparer.ecart(c["rendu"] ?? .nul, .nombre(rendu)), c.canonique)
        }
    }

    func testLesTextesNormalises() throws {
        let cas = try XCTUnwrap(releve()["seules"]?["normaliser"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 20)
        for c in cas {
            XCTAssertEqual(Calculs.normaliserRecherche(c["texte"]), c["rendu"]?.texte, c.canonique)
        }
    }

    func testLesReperesDuJour() throws {
        for c in try XCTUnwrap(releve()["seules"]?["reperes"]?.liste) {
            let r = Calculs.reperesDetails(kcalObjectif: MathJS.nombre(c["kcal"]))
            let rendu: JSONValeur = ["fib": .nombre(r.fibres), "suc": .nombre(r.sucres), "sel": .nombre(r.sel), "ags": .nombre(r.grasSatures)]
            XCTAssertNil(Comparer.ecart(c["rendu"] ?? .nul, rendu), c.canonique)
        }
    }

    func testGrasOuMuscle() throws {
        let cas = try XCTUnwrap(releve()["seules"]?["partGrasMaigre"]?.liste)
        var comptes = 0
        for c in cas {
            let points: [(Double, Double?, Double)] = (c["points"]?.liste ?? []).map { p in
                let l = p.liste ?? []
                return (l[0].nombre ?? 0, l[1].estNul ? nil : l[1].nombre, l[2].nombre ?? 0)
            }
            let rendu = Calculs.partGrasMaigre(pentePoids: c["pente"]?.nombre ?? 0, points: points, fenetre: c["fenetre"]?.nombre ?? 28)
            if let attendu = c["rendu"]?["kcalJour"] {
                comptes += 1
                XCTAssertNil(Comparer.ecart(attendu, nombreOuNul(rendu)), c.canonique)
            } else {
                XCTAssertNil(rendu, "l'appli web garde 7 700 kcal par kilo (\(c["rendu"]?["raison"]?.texte ?? "")) : \(c.canonique.prefix(300))")
            }
        }
        XCTAssertGreaterThan(comptes, 5, "des cas où la masse grasse est suivie")
    }

    /// Une très vieille journée, où le sport est écrit à plat (un seul par jour) : il compte dans l'objectif comme
    /// dans l'appli web, qui la remet en forme en l'ouvrant.
    func testLeSportALAncienneCompte() {
        let ancienne: JSONValeur = ["hasWorkout": "oui", "workoutType": "course", "workoutTime": "40", "weight": 70, "meals": ["lunch": []]]
        let moderne: JSONValeur = ["workouts": [["type": "course", "time": 40]], "weight": 70, "meals": ["lunch": []]]
        let profil: [String: JSONValeur] = ["height": 175, "age": 30, "gender": "m", "weight": 70]
        let a = Calculs(journees: ["2026-12-01": ancienne], profil: profil, aujourdHui: "2026-12-08").cibles(jour: "2026-12-01")
        let m = Calculs(journees: ["2026-12-01": moderne], profil: profil, aujourdHui: "2026-12-08").cibles(jour: "2026-12-01")
        XCTAssertGreaterThan(a.depenseSeances, 300)
        XCTAssertEqual(a, m)
        // Une journée qui n'existe pas encore : l'objectif d'une journée vide, sans rien créer.
        let vide = Calculs(journees: [:], profil: profil, aujourdHui: "2026-12-08").cibles(jour: "2026-12-08")
        XCTAssertEqual(vide.depenseSeances, 0)
        let mifflin = 700.0 + 1093.75 - 150.0 + 5.0   // 10 × 70 kg + 6,25 × 175 cm − 5 × 30 ans + 5
        XCTAssertEqual(vide.cible, MathJS.arrondi(mifflin * 1.2))
        XCTAssertTrue(vide.poidsEstime)
    }

    /// `Math.round` de JavaScript : la moitié vers le haut, y compris pour les négatifs.
    func testLArrondiDeJavaScript() {
        XCTAssertEqual(MathJS.arrondi(2.5), 3)
        XCTAssertEqual(MathJS.arrondi(-2.5), -2)
        XCTAssertEqual(MathJS.arrondi(-2.51), -3)
        XCTAssertEqual(MathJS.arrondi(0.49999999999999994), 0)
        XCTAssertEqual(MathJS.arrondi(4503599627370497), 4503599627370497)
        XCTAssertTrue(MathJS.arrondi(.nan).isNaN)
        XCTAssertEqual(MathJS.ordreDesCles(["b", "10", "a", "2", "01", "4294967295"]), ["2", "10", "b", "a", "01", "4294967295"])
    }
}
