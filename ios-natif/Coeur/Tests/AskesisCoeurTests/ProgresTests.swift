import XCTest
@testable import AskesisCoeur

/// Progrès : les séries des 365 derniers jours, la période, son bilan, l'onglet Corps — comme l'appli web
/// (Tests/generer-progres.js).
final class ProgresTests: XCTestCase {
    private static var garde: JSONValeur?
    private func releve() throws -> JSONValeur {
        if let r = ProgresTests.garde { return r }
        let url = try XCTUnwrap(Bundle.module.url(forResource: "progres", withExtension: "json", subdirectory: "Vecteurs"))
        let r = try JSONValeur(donnees: Data(contentsOf: url))
        ProgresTests.garde = r
        return r
    }

    /// Les textes relevés à l'écran de l'appli web ont leurs espaces réunis en une seule : même traitement des deux côtés.
    private func lisse(_ t: String) -> String {
        var s = "", blanc = false
        for u in t.unicodeScalars {
            if JSONValeur.estBlancJS(u) { blanc = true } else {
                if blanc && !s.isEmpty { s.append(" ") }
                blanc = false
                s.unicodeScalars.append(u)
            }
        }
        return s
    }
    private func textes(_ v: JSONValeur?) -> [String] { (v?.liste ?? []).map { $0.texte ?? "?" } }
    private func ouNul(_ v: JSONValeur?) -> JSONValeur? { v.flatMap { $0.estNul ? nil : $0 } }

    /// Un nombre du relevé : ceux que JSON ne sait pas noter (NaN, infini) y sont écrits en toutes lettres.
    private func nombre(_ v: JSONValeur?) -> Double? {
        switch v {
        case .nombre(let x)?: return x
        case .texte("NaN")?: return .nan
        case .texte("Infinity")?: return .infinity
        case .texte("-Infinity")?: return -.infinity
        default: return nil
        }
    }
    private func pareils(_ a: Double?, _ b: Double?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case (let x?, let y?): return x == y || (x.isNaN && y.isNaN)
        default: return false
        }
    }
    private func ecrit(_ a: [Double?]) -> String { a.map { $0.map { JSONValeur.chaineJS($0) } ?? "null" }.joined(separator: ",") }

    private func coffre(_ c: JSONValeur) -> Coffre {
        var k = Coffre()
        k.journees = c["journees"]?.objet ?? [:]
        k.profil = c["profil"]?.objet ?? [:]
        k.programmes = c["programmes"]?.liste ?? []
        k.seances = c["seances"]?.liste ?? []
        return k
    }
    /// Les séries d'un compte du relevé. Comme au lancement de l'appli, la journée d'aujourd'hui est ouverte d'abord
    /// (l'écran Repas du jour la crée, vide, si elle manque).
    private func series(_ c: JSONValeur) throws -> SeriesProgres { try calculs(c).seriesProgres() }
    private func calculs(_ c: JSONValeur) throws -> Calculs {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC")), auj = c["aujourdHui"]?.texte ?? ""
        var k = coffre(c)
        k.journees[auj] = .objet(Coffre.journeeOuverte(k.journees[auj]))
        return Calculs(coffre: k, aujourdHui: auj, fuseau: utc)
    }
    private func nombres(_ v: JSONValeur?) -> [Double?] { (v?.liste ?? []).map(nombre) }
    private func periode(_ p: JSONValeur?) -> PeriodeProgres {
        if let bornes = p?.liste, bornes.count == 2 { return .perso(debut: Int(bornes[0].nombre ?? 0), fin: Int(bornes[1].nombre ?? 0)) }
        return PeriodeProgres(cle: p?.texte ?? "?")
    }

    /// Une plage donnée de travers reste dans les 365 jours, et son début ne dépasse jamais sa fin (dans l'appli web,
    /// le curseur de début est ramené sur celui de fin).
    func testUnePlageDeTravers() throws {
        let c = try XCTUnwrap(releve()["comptes"]?.liste?.first), s = try series(c), n = SeriesProgres.profondeur
        func bornes(_ debut: Int, _ fin: Int) -> [Int] { let b = s.bornes(.perso(debut: debut, fin: fin)); return [b.s, b.e] }
        XCTAssertEqual(bornes(300, 200), [200, 200])
        XCTAssertEqual(bornes(-5, 40), [0, 40])
        XCTAssertEqual(bornes(10, 9999), [10, n - 1])
        XCTAssertEqual(bornes(9999, 9999), [n - 1, n - 1])
        XCTAssertEqual(bornes(-9, -3), [0, 0])
        // La période d'avant d'une plage de travers se compte sur la plage redressée.
        XCTAssertEqual(s.precedente(.perso(debut: 300, fin: 200)).map { [$0.s, $0.e] }, [199, 199])
        XCTAssertNil(s.precedente(.perso(debut: -9, fin: -3)))
    }

    func testLesPeriodesDeProgres() throws {
        let t = try XCTUnwrap(releve()["tables"])
        XCTAssertEqual(SeriesProgres.profondeur, Int(t["profondeur"]?.nombre ?? 0))
        let periodes = try XCTUnwrap(t["periodes"]?.liste)
        XCTAssertEqual(periodes.count, 7)
        for (k, p) in periodes.enumerated() {
            let cle = p.liste?.first?.texte ?? "?", jours = Int(p.liste?.last?.nombre ?? -1)
            let mienne = PeriodeProgres(cle: cle)
            XCTAssertEqual(mienne.cle, cle)
            XCTAssertEqual(mienne.libelle, t["libelles"]?[cle]?.texte, cle)
            XCTAssertEqual(mienne.jours ?? 0, jours, cle)
            XCTAssertEqual(mienne.pro, t["pro"]?.liste?[k].bool, cle)
        }
        XCTAssertEqual(PeriodeProgres.proposees.map(\.cle) + ["perso"], periodes.map { $0.liste?.first?.texte ?? "?" })
        XCTAssertEqual(PeriodeProgres(cle: "n'importe quoi"), .jours30)
        XCTAssertEqual(ProgresCorps.mensurations.map { [$0.cle, $0.nom] }, (t["mensurations"]?.liste ?? []).map(textes))
    }

    func testLesSeriesDeProgres() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        XCTAssertGreaterThanOrEqual(comptes.count, 40)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var jours = 0, pesees = 0, mesures = 0, sport = 0, anciens = 0
        for (k, c) in comptes.enumerated() {
            let ou = "compte \(k) (graine \(c["graine"]?.canonique ?? "?"))"
            XCTAssertEqual(DatesFr.jour(c["t"]?.nombre ?? 0, fuseau: utc), c["aujourdHui"]?.texte, ou)
            let s = try series(c), a = try XCTUnwrap(c["series"])
            let taille = Int(a["taille"]?.nombre ?? 0), premier = Int(a["premier"]?.nombre ?? 0)
            XCTAssertEqual(s.taille, taille, ou)
            XCTAssertEqual([s.etiquettes.first ?? "", s.etiquettes.last ?? ""], textes(a["etiquettes"]), ou)
            XCTAssertEqual(s.jour(taille - 1), c["aujourdHui"]?.texte, ou)
            XCTAssertEqual(s.eauObjectif, (a["eauObjectif"]?.liste ?? []).map { nombre($0) ?? -1 }, ou)
            XCTAssertTrue(pareils(s.dernierPoids, nombre(c["dernierPoids"])), ou)
            // Les premiers jours, où rien n'est noté, ne sont pas écrits dans le relevé.
            func attendus(_ cle: String) -> [Double?] { Array(repeating: nil, count: premier) + (a[cle]?.liste ?? []).map { nombre($0) } }
            func comparer(_ miens: [Double?], _ cle: String) {
                let leurs = attendus(cle)
                XCTAssertEqual(miens.count, leurs.count, cle + " : " + ou)
                if let i = zip(miens, leurs).enumerated().first(where: { !pareils($0.element.0, $0.element.1) })?.offset {
                    XCTFail("\(cle), jour \(i) (\(s.jour(i))) : \(miens[i].map { JSONValeur.chaineJS($0) } ?? "rien") au lieu de \(leurs[i].map { JSONValeur.chaineJS($0) } ?? "rien") — \(ou)")
                }
            }
            comparer(s.consomme, "consomme")
            comparer(s.cible, "cible")
            comparer(s.cibleP, "cibleP")
            comparer(s.cibleC, "cibleC")
            comparer(s.cibleF, "cibleF")
            comparer(s.proteines, "proteines")
            comparer(s.glucides, "glucides")
            comparer(s.lipides, "lipides")
            comparer(s.pas, "pas")
            comparer(s.eauBue, "eauBue")
            comparer(s.poids, "poids")
            comparer(s.muscle, "muscle")
            comparer(s.os, "os")
            comparer(s.sportMin.enumerated().map { $0.offset < premier && $0.element == 0 ? nil : $0.element }, "sportMin")
            for (cle, minutes) in s.sports { comparer(minutes.enumerated().map { $0.offset < premier && $0.element == 0 ? nil : $0.element }, "sport:" + cle) }
            XCTAssertEqual(Set(s.sports.keys), Set(Cardio.noms.keys), ou)
            XCTAssertEqual(s.rempli, Array(repeating: false, count: premier) + (a["rempli"]?.liste ?? []).map { $0 == .bool(true) }, ou)
            // Le gras et l'eau du corps sont gardés tels qu'ils sont notés.
            for (cle, miennes) in [("grasse", s.grasse), ("eau", s.eau)] {
                let leurs: [JSONValeur?] = Array(repeating: nil, count: premier) + (a[cle]?.liste ?? []).map { ouNul($0) }
                XCTAssertEqual(miennes, leurs, cle + " : " + ou)
            }
            jours += s.rempli.filter { $0 }.count
            pesees += s.poids.compactMap { $0 }.count
            mesures += s.grasse.compactMap { $0 }.count
            sport += s.sportMin.filter { $0 > 0 }.count
            if premier == 0 { anciens += 1 }
        }
        XCTAssertGreaterThan(jours, 1500)
        XCTAssertGreaterThan(pesees, 500)
        XCTAssertGreaterThan(mesures, 200)
        XCTAssertGreaterThan(sport, 300)
        XCTAssertGreaterThan(anciens, 1, "des comptes ont plus d'un an de données")
    }

    func testLeBilanDUnePeriode() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var periodes = 0, rythmes = 0, tout = 0, perso = 0
        for (k, c) in comptes.enumerated() {
            let s = try series(c)
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), ou = "compte \(k), période \(p["periode"]?.canonique ?? "?")"
                let (debut, fin) = s.bornes(periode)
                XCTAssertEqual([debut, fin], [Int(p["s"]?.nombre ?? -1), Int(p["e"]?.nombre ?? -1)], ou)
                XCTAssertEqual(lisse(s.resume(periode)), p["resume"]?.texte, ou)
                XCTAssertEqual(s.duree(periode), p["duree"]?.texte, ou)
                XCTAssertEqual([s.etiquettes[debut], s.etiquettes[fin], periode.libelle], [p["du"]?.texte ?? "?", p["au"]?.texte ?? "?", p["libelle"]?.texte ?? "?"], ou)
                let b = s.bilan(periode), a = try XCTUnwrap(p["bilan"])
                XCTAssertEqual(b, s.bilan(debut, fin), ou)
                let miens: [(String, Double?)] = [
                    ("jours", Double(b.jours)), ("semaines", b.semaines), ("joursRemplis", Double(b.joursRemplis)), ("pesees", Double(b.pesees)), ("moyConso", b.moyConso), ("moyCible", b.moyCible),
                    ("ecartMoyen", b.ecartMoyen), ("ecartCumule", b.ecartCumule), ("deltaPrevu", b.deltaPrevu), ("deltaPoids", b.deltaPoids), ("rythmeSemaine", b.rythmeSemaine),
                    ("poidsDebut", b.poidsDebut), ("poidsFin", b.poidsFin), ("poidsRef", b.poidsRef), ("protParKg", b.protParKg), ("moyPas", b.moyPas), ("moyEau", b.moyEau),
                    ("moyEauObjectif", b.moyEauObjectif), ("dansLaCible", Double(b.dansLaCible)), ("partCible", b.partCible), ("minutesSport", b.minutesSport),
                    ("joursSport", Double(b.joursSport)), ("minutesParSemaine", b.minutesParSemaine)
                ]
                XCTAssertEqual(miens.count, a.objet?.count, ou)
                for (cle, v) in miens where !pareils(v, nombre(a[cle])) {
                    XCTFail("\(cle) : \(v.map { JSONValeur.chaineJS($0) } ?? "rien") au lieu de \(a[cle]?.canonique ?? "?") — \(ou)")
                }
                periodes += 1
                if b.rythmeSemaine != nil { rythmes += 1 }
                if periode == .tout { tout += 1 }
                if case .perso = periode { perso += 1 }
                // La période d'avant : de même durée, juste avant — rien pour « Tout », ni quand elle sort des 365 jours.
                if let avant = s.precedente(periode) {
                    XCTAssertEqual(avant.e, debut - 1, ou)
                    XCTAssertEqual(avant.e - avant.s, fin - debut, ou)
                    XCTAssertGreaterThanOrEqual(avant.s, 0, ou)
                    XCTAssertNotEqual(periode, .tout, ou)
                } else {
                    XCTAssertTrue(periode == .tout || debut - (fin - debut + 1) < 0, ou)
                }
            }
        }
        XCTAssertGreaterThanOrEqual(periodes, 400)
        XCTAssertGreaterThan(rythmes, 150)
        XCTAssertGreaterThanOrEqual(tout, 40)
        XCTAssertGreaterThanOrEqual(perso, 150)
    }

    func testProgresCorps() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var sansPesee = 0, durables = 0, rapides = 0, stables = 0, projections = Set<String>(), mensurations = 0, compos = 0, ecarts = 0
        for (k, c) in comptes.enumerated() {
            let s = try series(c)
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), ou = "compte \(k), période \(p["periode"]?.canonique ?? "?")"
                let corps = s.corps(periode), a = try XCTUnwrap(p["corps"])
                // Les chiffres clés.
                let cles: [JSONValeur] = corps.cles.map { ["titre": .texte($0.titre), "valeur": .texte(lisse($0.valeur)), "ton": .texte($0.ton.rawValue), "sous": .texte(lisse($0.sous))] }
                XCTAssertEqual(JSONValeur.liste(cles).canonique, a["cles"]?.canonique, ou)
                XCTAssertEqual(corps.vide, ouNul(a["vide"])?.texte, ou)
                XCTAssertEqual(corps.vide == nil, !corps.cles.isEmpty, ou)
                XCTAssertEqual(corps.note, a["note"]?.texte, ou)
                XCTAssertEqual([corps.noteToujoursVisible, corps.sansGraphique], [a["noteToujoursVisible"] == .bool(true), a["sansGraphique"] == .bool(true)], ou)
                // La courbe : la moyenne sur 7 jours, et les pesées (celles des séries).
                let (debut, fin) = s.bornes(periode)
                XCTAssertEqual(ecrit(corps.tendance), ecrit((a["tendance"]?.liste ?? []).map { nombre($0) }), ou)
                XCTAssertEqual(corps.etiquettes, Array(s.etiquettes[debut...fin]), ou)
                XCTAssertEqual(ecrit(corps.pesees), ecrit(Array(s.poids[debut...fin])), ou)
                // La composition.
                let compo: [JSONValeur] = corps.compo.map { ["nom": .texte($0.nom), "texte": .texte(lisse($0.texte + ($0.ecart.map { " " + $0 } ?? ""))), "vide": .bool($0.vide)] }
                XCTAssertEqual(JSONValeur.liste(compo).canonique, a["compo"]?.canonique, ou)
                for x in corps.compo { XCTAssertEqual(x.valeurs.count, fin - debut + 1, ou) }
                XCTAssertEqual(corps.noteCompo, a["noteCompo"]?.texte, ou)
                XCTAssertEqual(corps.sansCompo, a["sansCompo"] == .bool(true), ou)
                // La projection vers le poids visé, et ce qu'on peut y faire.
                let projection = !corps.projection.isEmpty ? corps.projection + " " + (corps.actionProjection ?? "?") : corps.actionProjection.map { $0 + " " + corps.suiteProjection } ?? ""
                XCTAssertEqual(lisse(projection), a["projection"]?.texte ?? "", ou)
                // Les mensurations.
                XCTAssertEqual(corps.mensurations.map { [$0.nom, lisse($0.valeur), lisse($0.ecart), $0.sens] }, (a["mensurations"]?.liste ?? []).map(textes), ou)
                XCTAssertEqual(corps.mensurationsVide.map { $0 + " Ajouter" }, ouNul(a["mensurationsVide"])?.texte, ou)
                XCTAssertEqual(corps.mensurations.isEmpty ? nil : ProgresCorps.legendeMensurations, ouNul(a["legendeMensurations"])?.texte, ou)

                if corps.vide != nil { sansPesee += 1 }
                if let rythme = corps.cles.last {
                    if rythme.ton == .bon { durables += 1 }
                    if rythme.ton == .attention { rapides += 1 }
                    if rythme.sous == "poids stable" { stables += 1 }
                }
                if !corps.projection.isEmpty { projections.insert(String(corps.projection.prefix(14))) }
                mensurations += corps.mensurations.count
                ecarts += corps.mensurations.filter { !$0.ecart.isEmpty }.count
                compos += corps.compo.filter { !$0.vide }.count
            }
        }
        XCTAssertGreaterThan(sansPesee, 50)
        XCTAssertGreaterThan(durables, 30)
        XCTAssertGreaterThan(rapides, 5)
        XCTAssertGreaterThan(stables, 5)
        XCTAssertGreaterThanOrEqual(projections.count, 5, "atteint, éloigné, stable, loin, daté : \(projections)")
        XCTAssertGreaterThan(mensurations, 300)
        XCTAssertGreaterThan(ecarts, 100)
        XCTAssertGreaterThan(compos, 150)
    }

    func testProgresRepas() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var renseignees = 0, comparees = 0, hausses = 0, baisses = 0, stables = 0, constats = 0, fragiles = 0, tons = Set<String>(), aliments = 0, avecWeekEnds = 0, sansRepas = 0
        for (k, c) in comptes.enumerated() {
            let s = try series(c), auj = c["aujourdHui"]?.texte ?? ""
            var journees = c["journees"]?.objet ?? [:]
            journees[auj] = .objet(Coffre.journeeOuverte(journees[auj]))
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), ou = "compte \(k), période \(p["periode"]?.canonique ?? "?")"
                let repas = s.repas(periode, journees: journees), a = try XCTUnwrap(p["repas"])
                // Les chiffres clés, et leur évolution face à la période d'avant.
                let cles: [JSONValeur] = repas.cles.map { cle in
                    ["titre": .texte(cle.titre), "valeur": .texte(lisse(cle.valeur)), "ton": .texte(cle.ton.rawValue), "sous": .texte(lisse(cle.sous)),
                     "evolution": cle.evolution.map { ["texte": .texte($0.texte), "sens": .texte($0.sens)] } ?? .nul, "large": .bool(cle.large)]
                }
                XCTAssertEqual(JSONValeur.liste(cles).canonique, a["cles"]?.canonique, ou)
                XCTAssertEqual(repas.vide, ouNul(a["vide"])?.texte, ou)
                XCTAssertEqual(repas.vide == nil, !repas.cles.isEmpty, ou)
                // Le week-end.
                XCTAssertEqual(repas.constat.map { [lisse($0.titre), $0.texte] }, ouNul(a["constat"]).map { [$0["titre"]?.texte ?? "?", $0["texte"]?.texte ?? "?"] }, ou)
                // Les courbes : les séries de la période, sous les noms que l'appli web leur donne.
                let (debut, fin) = s.bornes(periode)
                XCTAssertEqual(repas.courbes.map { [$0.nom, "Objectif"] }, (a["courbes"]?.liste ?? []).map(textes), ou)
                XCTAssertEqual(repas.courbes.map(\.cle), ["kcal", "p", "c", "f", "eau"], ou)
                let attendues: [([Double?], [Double?])] = [(s.consomme, s.cible), (s.proteines, s.cibleP), (s.glucides, s.cibleC), (s.lipides, s.cibleF), (s.eauBue, s.eauObjectif.map { Optional($0) })]
                for (courbe, (valeurs, objectifs)) in zip(repas.courbes, attendues) {
                    XCTAssertEqual(ecrit(courbe.valeurs), ecrit(Array(valeurs[debut...fin])), courbe.cle + " : " + ou)
                    XCTAssertEqual(ecrit(courbe.objectifs), ecrit(Array(objectifs[debut...fin])), courbe.cle + " : " + ou)
                }
                XCTAssertEqual(repas.etiquettes, Array(s.etiquettes[debut...fin]), ou)
                XCTAssertEqual(repas.weekEnds, (a["weekEnds"]?.liste ?? []).map { $0 == .bool(true) }, ou)
                // La répartition moyenne des macros.
                XCTAssertEqual(repas.repartitionVide, ouNul(a["repartitionVide"])?.texte, ou)
                if let r = ouNul(a["repartition"]) {
                    XCTAssertEqual(repas.repartition.map(\.court).joined(separator: ", "), r["dit"]?.texte, ou)
                    XCTAssertEqual(repas.repartition.map(\.texte), textes(r["legende"]), ou)
                    XCTAssertEqual(repas.repartition.map { MathJS.fixe($0.kcal, 1) }, textes(r["parts"]).map { MathJS.fixe(JSONValeur.nombreDepuisTexte($0), 1) }, ou)
                } else {
                    XCTAssertTrue(repas.repartition.isEmpty, ou)
                }
                // Les aliments les plus mangés.
                XCTAssertEqual(repas.alimentsVide, ouNul(a["alimentsVide"])?.texte, ou)
                let miens: [JSONValeur] = repas.aliments.map { [.texte($0.nom), .nombre(Double($0.fois)), .texte($0.part)] }
                XCTAssertEqual(JSONValeur.liste(miens).canonique, a["aliments"]?.canonique, ou)

                if repas.vide == nil { renseignees += 1 } else { sansRepas += 1 }
                for cle in repas.cles {
                    tons.insert(cle.titre + ":" + cle.ton.rawValue)
                    guard let ev = cle.evolution else { continue }
                    comparees += 1
                    if ev.sens == "hausse" { hausses += 1 } else if ev.sens == "baisse" { baisses += 1 } else { stables += 1 }
                }
                if repas.constat != nil { constats += 1 }
                if repas.cles.contains(where: { $0.large }) { fragiles += 1 }
                aliments += repas.aliments.count
                if repas.weekEnds.contains(true) { avecWeekEnds += 1 }
            }
        }
        XCTAssertGreaterThan(renseignees, 200)
        XCTAssertGreaterThan(sansRepas, 30)
        XCTAssertGreaterThan(comparees, 200)
        XCTAssertGreaterThan(hausses, 50)
        XCTAssertGreaterThan(baisses, 50)
        XCTAssertGreaterThan(stables, 3)
        XCTAssertGreaterThan(constats, 20)
        XCTAssertGreaterThan(fragiles, 40)
        XCTAssertGreaterThan(aliments, 500)
        XCTAssertGreaterThan(avecWeekEnds, 150)
        // Chaque jugement possible d'un chiffre clé a été rencontré.
        for attendu in ["Dans la cible:pos", "Dans la cible:att", "Dans la cible:neg", "Protéines:pos", "Protéines:att", "Eau / jour:pos", "Eau / jour:", "Jours notés:att"] {
            XCTAssertTrue(tons.contains(attendu), attendu + " — " + tons.sorted().joined(separator: ", "))
        }
    }

    /// Progrès › Cardio, période par période, avec le sport que l'appli propose puis avec un sport demandé : la
    /// semaine en cours, le total et la moyenne, les minutes par semaine, l'allure, les records, les pas.
    func testProgresCardio() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var avecSeances = 0, courbes = 0, enMinutes = 0, enKmh = 0, trouves = 0, remplaces = 0, avecPas = 0, comparees = 0, vus = 0
        var notes = Set<String>(), titres = Set<String>(), conseils = Set<String>(), sens = Set<String>()
        func sorte(_ t: String) -> String { String(t.unicodeScalars.filter { !("0"..."9").contains($0) }) }
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c), s = calculs.seriesProgres()
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), (debut, fin) = s.bornes(periode)
                for a in p["cardio"]?.liste ?? [] {
                    let voulu = ouNul(a["voulu"])?.texte, ou = "compte \(k), période \(p["periode"]?.canonique ?? "?"), sport demandé : \(voulu ?? "aucun")"
                    let mien = calculs.progresCardio(s, periode, sport: voulu)
                    vus += 1
                    XCTAssertEqual(mien.sport, ouNul(a["sport"])?.texte, ou)

                    // La semaine en cours.
                    let sem = a["semaine"]
                    XCTAssertEqual([mien.semaine.pourcent, ProgresCardio.titreSemaine, lisse(mien.semaine.minutes), mien.semaine.sur, mien.semaine.conseil],
                                   ["pourcent", "titre", "minutes", "sur", "conseil"].map { sem?[$0]?.texte ?? "?" }, ou)
                    XCTAssertEqual(MathJS.fixe(2 * Double.pi * 31 * mien.semaine.part, 1), sem?["arc"]?.texte, ou)
                    conseils.insert(sorte(mien.semaine.conseil))

                    // Le total de la période et la moyenne par semaine.
                    let tuiles: [JSONValeur] = mien.tuiles.map { ["titre": .texte($0.titre), "valeur": .texte(lisse($0.valeur)), "unite": .texte($0.unite), "evolution": .texte($0.evolution), "sens": .texte($0.sens)] }
                    XCTAssertEqual(JSONValeur.liste(tuiles).canonique, a["tuiles"]?.canonique, ou)
                    for t in mien.tuiles { sens.insert(t.titre + ":" + t.sens + ":" + sorte(t.evolution)) }

                    // Les minutes semaine par semaine.
                    let sm = a["semaines"], piles = sm?["piles"]?.liste ?? []
                    XCTAssertEqual(mien.barres.map(\.etiquette), textes(sm?["etiquettes"]), ou)
                    XCTAssertEqual(ProgresCardio.legende, textes(sm?["noms"]), ou)
                    XCTAssertEqual(piles.count, 3, ou)
                    if piles.count == 3 {
                        XCTAssertEqual(ecrit(mien.barres.map { $0.facile }), ecrit(nombres(piles[0])), ou)
                        XCTAssertEqual(ecrit(mien.barres.map { $0.moderee }), ecrit(nombres(piles[1])), ou)
                        XCTAssertEqual(ecrit(mien.barres.map { $0.intense }), ecrit(nombres(piles[2])), ou)
                    }
                    XCTAssertEqual(ecrit(mien.barres.map { _ in mien.objectif }), ecrit(nombres(sm?["objectif"])), ou)
                    XCTAssertEqual(Set(mien.barres.map(\.lundi)).count, mien.barres.count, ou)
                    // L'onglet s'appelle « Séance » dans l'app, « Activité » dans l'appli web.
                    XCTAssertEqual(mien.noteSemaines.replacingOccurrences(of: "Séance › Cardio", with: "Activité › Cardio"), a["noteSemaines"]?.texte, ou)
                    if mien.barres.contains(where: { $0.total > 0 }) { avecSeances += 1 }

                    // L'allure.
                    let proposes = a["sports"]?.liste ?? []
                    XCTAssertEqual(mien.sports.map { [$0.cle, $0.nom] }, proposes.map { Array(textes($0).prefix(2)) }, ou)
                    XCTAssertEqual(mien.sports.map { $0.cle == mien.sport }, proposes.map { $0.liste?.last == .bool(true) }, ou)
                    XCTAssertEqual(mien.sports.count < 2, a["choixCache"] == .bool(true), ou)
                    let al = a["allure"]
                    XCTAssertEqual(mien.allure.map(\.etiquette), textes(al?["etiquettes"]), ou)
                    XCTAssertEqual(mien.nomAllure, al?["nom"]?.texte, ou)
                    XCTAssertEqual(ecrit(mien.allure.map { $0.valeur }), ecrit(nombres(al?["valeurs"])), ou)
                    XCTAssertEqual(mien.allureEnMinutes, al?["aLEnvers"] == .bool(true), ou)
                    XCTAssertEqual(mien.allure.map { lisse($0.texte) }, textes(al?["bulles"]).map(lisse), ou)
                    XCTAssertEqual(mien.allure.map { lisse(ProgresCardio.ecrire($0.valeur, enMinutes: mien.allureEnMinutes)) }, textes(al?["axe"]).map(lisse), ou)
                    XCTAssertEqual(mien.allureRepliee, al?["repliee"] == .bool(true), ou)
                    XCTAssertEqual(mien.allureRepliee, a["noteAllureVide"] == .bool(true), ou)
                    XCTAssertEqual(lisse(mien.noteAllure), a["noteAllure"]?.texte, ou)
                    XCTAssertEqual(mien.allure.map(\.id), Array(mien.allure.indices), ou)
                    notes.insert(sorte(mien.noteAllure))
                    if !mien.allureRepliee { courbes += 1; if mien.allureEnMinutes { enMinutes += 1 } else { enKmh += 1 } }
                    if let voulu { if mien.sport == voulu { trouves += 1 } else { remplaces += 1 } }

                    // Les records.
                    XCTAssertEqual(mien.records.map { [lisse($0.valeur), $0.titre, lisse($0.sous)] }, (a["records"]?.liste ?? []).map(textes), ou)
                    for r in mien.records { titres.insert(r.titre + (r.valeur == "—" ? " (rien)" : "")) }

                    // Les pas.
                    let pas = a["pas"]
                    XCTAssertEqual(mien.pas.map(lisse), ouNul(pas?["valeur"])?.texte, ou)
                    XCTAssertEqual(mien.pas == nil ? mien.pasVide : ProgresCardio.legendePas, pas?["legende"]?.texte, ou)
                    XCTAssertEqual([lisse(mien.evolutionPas), mien.sensPas], [pas?["evolution"]?.texte ?? "?", pas?["sens"]?.texte ?? "?"], ou)
                    XCTAssertEqual(mien.etiquettes, Array(s.etiquettes[debut...fin]), ou)
                    XCTAssertEqual(ecrit(mien.pasParJour), ecrit(Array(s.pas[debut...fin])), ou)
                    if mien.pas != nil { avecPas += 1 }
                    if !mien.evolutionPas.isEmpty { comparees += 1 }
                }
            }
        }
        print("Progrès › Cardio : \(vus) relevés, \(avecSeances) avec des séances, \(courbes) courbes d'allure (\(enMinutes) en minutes, \(enKmh) en km/h), \(trouves) sports trouvés, \(remplaces) remplacés, \(avecPas) avec des pas, \(comparees) comparés")
        print("  notes d'allure :", notes.sorted())
        print("  records :", titres.sorted())
        print("  conseils :", conseils.sorted())
        print("  tuiles :", sens.sorted())
    }

    /// Progrès › Muscu, période par période, avec l'exercice que l'appli propose puis un autre : les chiffres de la
    /// période, ta force, les records, le niveau de force, les séances par mois et par groupe, les programmes, la
    /// progression d'un exercice.
    /// « Analyser ma période » : la consigne envoyée à l'IA, mot pour mot celle de l'appli web, ou la phrase qui dit qu'il n'y
    /// a rien à analyser.
    func testAnalyserMaPeriode() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var consignes = 0, riens = 0, pluriels = 0, singuliers = 0, inconnus = 0
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c), s = calculs.seriesProgres()
            let carnet = Carnet(coffre: coffre(c))
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), (premier, dernier) = s.bornes(periode)
                let debut = periode == .tout ? "0000-01-01" : s.jour(premier), fin = s.jour(dernier)
                let ou = "compte \(k), période \(p["periode"]?.canonique ?? "?")"
                let web = try XCTUnwrap(p["analyse"], ou)
                let muscu = carnet.comptePeriode(debut: debut, fin: fin)
                switch AnalysePeriode.preparer(s, de: premier, a: dernier, seances: muscu.seances, seriesFaites: muscu.series) {
                case .consigne(let texte):
                    let appel = try XCTUnwrap(ouNul(web["appel"]), ou + " : l'appli web n'a rien envoyé")
                    XCTAssertEqual(appel["type"]?.texte, "periode", ou)
                    XCTAssertEqual(appel["parts"]?.liste?.count, 1, ou)
                    XCTAssertEqual(texte, appel["parts"]?.liste?.first?["text"]?.texte, ou)
                    XCTAssertEqual(web["boite"]?.texte, "Une analyse de test.", ou)
                    consignes += 1
                    if muscu.seances > 1 { pluriels += 1 } else { singuliers += 1 }
                    if texte.contains("inconnu") { inconnus += 1 }
                case .rien(let phrase):
                    XCTAssertNil(ouNul(web["appel"]), ou + " : l'appli web a envoyé quelque chose")
                    XCTAssertEqual(phrase, web["boite"]?.texte, ou)
                    riens += 1
                }
                XCTAssertEqual(web["chargeur"]?.bool, false, ou)
            }
        }
        XCTAssertGreaterThan(consignes, 250)
        XCTAssertGreaterThan(riens, 150)
        XCTAssertGreaterThan(pluriels, 50)
        XCTAssertGreaterThan(singuliers, 20)
        XCTAssertGreaterThan(inconnus, 20)
    }

    /// « Analyser ma journée » : la consigne envoyée à l'IA, mot pour mot celle de l'appli web.
    func testAnalyserMaJournee() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var jours = 0, avecMuscu = 0, avecPrevue = 0, avecSports = 0, sansNom = 0
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c)
            let carnet = Carnet(coffre: coffre(c))
            for a in c["analysesJour"]?.liste ?? [] {
                let jour = a["date"]?.texte ?? "?", ou = "compte \(k), jour \(jour)"
                let appel = try XCTUnwrap(ouNul(a["appel"]), ou)
                XCTAssertEqual(appel["type"]?.texte, "journee", ou)
                let attendu = appel["parts"]?.liste?.first?["text"]?.texte
                XCTAssertEqual(AnalyseJournee.consigne(calculs, carnet: carnet, jour: jour), attendu, ou)
                XCTAssertEqual(a["boite"]?.texte, "Une analyse de test.", ou)
                jours += 1
                if attendu?.contains("Détail de la séance de musculation") == true { avecMuscu += 1 }
                if attendu?.contains("prévue") == true { avecPrevue += 1 }
                if attendu?.contains("Sports: aucun") == false { avecSports += 1 }
                if attendu?.contains("undefined") == true { sansNom += 1 }
            }
        }
        XCTAssertGreaterThan(jours, 250)
        XCTAssertGreaterThan(avecMuscu, 20)
        XCTAssertGreaterThanOrEqual(avecPrevue, 1)
        XCTAssertGreaterThan(avecSports, 50)
        XCTAssertGreaterThan(sansNom, 5)
    }

    /// « Idées de l'IA selon mes macros » : la consigne, la phrase quand l'objectif est atteint, et la lecture de la réponse.
    func testIdeesDeRepas() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var consignes = 0, atteints = 0, cartes = 0, bruts = 0, pannes = 0, ouverts = 0
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c)
            for i in c["idees"]?.liste ?? [] {
                let jour = i["date"]?.texte ?? "?", repas = ouNul(i["repas"])?.texte, ou = "compte \(k), jour \(jour), repas \(repas ?? "aucun")"
                switch IdeesRepas.preparer(calculs, jour: jour, repas: repas) {
                case .rien(let phrase):
                    XCTAssertNil(ouNul(i["appel"]), ou)
                    XCTAssertEqual(phrase, i["boite"]?.texte, ou)
                    atteints += 1
                    continue
                case .consigne(let texte):
                    let appel = try XCTUnwrap(ouNul(i["appel"]), ou + " : l'appli web n'a rien envoyé")
                    XCTAssertEqual(appel["type"]?.texte, "recettes", ou)
                    XCTAssertEqual(texte, appel["parts"]?.liste?.first?["text"]?.texte, ou)
                    consignes += 1
                }
                let reponse = i["reponse"]?.texte ?? "?"
                if reponse == "__erreur__" {
                    XCTAssertEqual(ErreurIA("panne").affiche, i["boite"]?.texte, ou)
                    pannes += 1
                    continue
                }
                let web = i["cartes"]?.liste ?? []
                switch IdeesRepas.lire(reponse) {
                case .idees(let idees):
                    XCTAssertEqual(idees.count, web.count, ou)
                    XCTAssertNil(ouNul(i["boite"]), ou)
                    for (idee, carte) in zip(idees, web) {
                        XCTAssertEqual([idee.nom, idee.meta, idee.boutonIngredients], ["nom", "meta", "bouton"].map { carte[$0]?.texte ?? "?" }, ou)
                        if idee.id == 0 { XCTAssertEqual(idee.ingredients, (carte["ingredients"]?.liste ?? []).map { $0.texte ?? "?" }, ou); ouverts += 1 }
                        cartes += 1
                    }
                case .brut(let texte):
                    XCTAssertTrue(web.isEmpty, ou)
                    XCTAssertEqual(texte, i["boite"]?.texte, ou)
                    bruts += 1
                }
            }
        }
        XCTAssertGreaterThan(consignes, 400)
        XCTAssertGreaterThan(atteints, 60)
        XCTAssertGreaterThan(cartes, 400)
        XCTAssertGreaterThan(bruts, 200)
        XCTAssertGreaterThan(pannes, 60)
        XCTAssertGreaterThan(ouverts, 150)
    }

    func testProgresMuscu() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var vus = 0, avecSeances = 0, comparees = 0, forces = 0, records = 0, niveaux = 0, sansRepere = 0, progressions = 0, autres = 0, sorte = Set<String>()
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c), s = calculs.seriesProgres(), auj = c["aujourdHui"]?.texte ?? ""
            let carnet = Carnet(coffre: coffre(c)), poidsCorps = calculs.dernierPoidsConnu(auj)
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), (premier, dernier) = s.bornes(periode)
                let debut = periode == .tout ? "0000-01-01" : s.jour(premier), fin = s.jour(dernier)
                for a in p["muscu"]?.liste ?? [] {
                    let choix = a["choix"]?.nombre ?? 0, ou = "compte \(k), période \(p["periode"]?.canonique ?? "?"), choix \(Int(choix))"
                    XCTAssertEqual([debut, fin], [a["debut"]?.texte ?? "?", a["fin"]?.texte ?? "?"], ou)
                    // L'exercice suivi : le premier de la liste, ou celui que l'appli web avait retenu.
                    let voulu = choix == 0 ? nil : ouNul(a["exercice"])?.texte
                    let m = carnet.progresMuscu(debut: debut, fin: fin, exercice: voulu, poidsCorps: poidsCorps, aujourdHui: auj)
                    vus += 1
                    XCTAssertEqual(m.exercice, ouNul(a["exercice"])?.texte, ou)
                    XCTAssertEqual(m.exercices.map { [$0.id, lisse($0.nom)] }, (a["exercices"]?.liste ?? []).map { textes($0).map(lisse) }, ou)

                    // Les trois chiffres de la période.
                    let cles: [JSONValeur] = m.cles.map { ["titre": .texte($0.titre), "valeur": .texte(lisse($0.valeur)), "evolution": .texte($0.evolution), "sens": .texte($0.sens)] }
                    XCTAssertEqual(JSONValeur.liste(cles).canonique, a["cles"]?.canonique, ou)
                    for c in m.cles where !c.evolution.isEmpty { sorte.insert(c.titre + ":" + c.sens) }
                    if m.cles.first?.valeur != "0" { avecSeances += 1 }
                    if m.cles.contains(where: { !$0.evolution.isEmpty && $0.titre != "Force" }) { comparees += 1 }

                    // Ta force.
                    XCTAssertEqual(m.forceVide, ouNul(a["forceVide"])?.texte, ou)
                    let lifts = a["force"]?.liste ?? []
                    XCTAssertEqual(m.force.count, lifts.count, ou)
                    for (mien, web) in zip(m.force, lifts) {
                        XCTAssertEqual([mien.nom, lisse(mien.serie), lisse(mien.valeur), mien.evolution, mien.sens],
                                       ["nom", "serie", "valeur", "evolution", "sens"].map { lisse(web[$0]?.texte ?? "?") }, ou + " : " + mien.nom)
                        // La petite courbe : ses points, à la même échelle (le tracé n'écrit qu'un dixième de pixel).
                        let tracé = ouNul(web["spark"])?.texte
                        XCTAssertEqual(tracé != nil, mien.courbe.count >= 2, ou)
                        if let tracé, mien.courbe.count >= 2 {
                            let ys = tracé.split(whereSeparator: { "ML ".contains($0) }).enumerated().filter { $0.offset % 2 == 1 }.compactMap { Double($0.element) }
                            let (bas, haut) = (mien.courbe.min() ?? 0, mien.courbe.max() ?? 0)
                            XCTAssertEqual(ys.count, mien.courbe.count, ou)
                            for (y, v) in zip(ys, mien.courbe) { XCTAssertEqual(34 - 3 - (v - bas) / ((haut - bas) == 0 ? 1 : (haut - bas)) * (34 - 8), y, accuracy: 0.06, ou) }
                        }
                    }
                    XCTAssertEqual(!m.force.isEmpty ? ProgresMuscu.legendeForce : nil, ouNul(a["legendeForce"])?.texte, ou)
                    forces += m.force.count

                    // Les records.
                    XCTAssertEqual(m.recordsVide, ouNul(a["recordsVide"])?.texte, ou)
                    XCTAssertEqual(m.records.map { [lisse($0.nom), lisse($0.valeur)] }, (a["records"]?.liste ?? []).map { textes($0).map(lisse) }, ou)
                    records += m.records.count

                    // Le niveau de force.
                    let notes = textes(a["niveauxNotes"])
                    XCTAssertEqual([m.niveauxIntro] + (m.niveauxVide.map { [$0] } ?? []), notes.map(lisse).map { $0 }, ou)
                    let cartes = a["niveaux"]?.liste ?? []
                    XCTAssertEqual(m.niveaux.count, cartes.count, ou)
                    for (mien, web) in zip(m.niveaux, cartes) {
                        XCTAssertEqual(mien.nom, web["nom"]?.texte, ou)
                        XCTAssertEqual(mien.jauge.titre ?? "", web["titre"]?.texte ?? "?", ou)
                        XCTAssertEqual([mien.jauge.note], textes(web["notes"]), ou)
                        XCTAssertEqual(mien.jauge.paliers.map { [$0.nom, $0.charge] }, (web["paliers"]?.liste ?? []).map(textes), ou)
                        // Le navigateur écrit « 100% » pour « 100.0% » : les deux se comparent en nombres.
                        XCTAssertEqual(mien.jauge.position.flatMap { Double(MathJS.fixe($0, 1)) }, ouNul(web["position"])?.texte.flatMap { Double($0.dropLast()) }, ou)
                    }
                    niveaux += m.niveaux.count
                    if m.niveauxVide != nil { sansRepere += 1 }

                    // Les séances par mois et par groupe.
                    XCTAssertEqual(m.mois.map(\.etiquette), textes(a["mois"]?["etiquettes"]), ou)
                    XCTAssertEqual(ecrit(m.mois.map { Double($0.n) }), ecrit(nombres(a["mois"]?["valeurs"])), ou)
                    XCTAssertEqual(m.groupes.map(\.etiquette), textes(ouNul(a["groupes"])?["etiquettes"]), ou)
                    XCTAssertEqual(ecrit(m.groupes.map { Double($0.n) }), ecrit(nombres(ouNul(a["groupes"])?["valeurs"])), ou)

                    // Les programmes.
                    XCTAssertEqual(m.programmesVide, ouNul(a["programmesVide"])?.texte, ou)
                    XCTAssertEqual(m.programmes.map { [$0.id, $0.nom, $0.fois, lisse($0.meta)] }, (a["programmes"]?.liste ?? []).map { textes($0).map(lisse) }, ou)

                    // La progression de l'exercice suivi.
                    XCTAssertEqual(m.progressionVide, ouNul(a["progressionVide"])?.texte, ou)
                    let pg = ouNul(a["progression"])
                    XCTAssertEqual(m.progression.map(\.etiquette), textes(pg?["etiquettes"]), ou)
                    XCTAssertEqual(ecrit(m.progression.map { $0.valeur }), ecrit(nombres(pg?["valeurs"])), ou)
                    if pg != nil { XCTAssertEqual(m.mesure, pg?["nom"]?.texte, ou) }
                    if !m.progression.isEmpty { progressions += 1 }
                    if choix != 0 && m.exercices.count > 1 && m.exercice != m.exercices.first?.id { autres += 1 }
                }
            }
        }
        print("Progrès › Muscu : \(vus) relevés, \(avecSeances) avec des séances, \(comparees) comparés à la période d'avant, \(forces) exercices de force, \(records) records, \(niveaux) niveaux (\(sansRepere) sans grand mouvement), \(progressions) progressions, \(autres) autres exercices suivis")
        print("  évolutions :", sorte.sorted())
    }

    /// Progrès › Muscu › séries par muscle sur 8 semaines et semaine en cours muscle par muscle : la grille (cases,
    /// zones, légendes), les barres, les faisceaux et leurs points à surveiller, les zones personnalisées.
    func testProgresZones() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var avecGrille = 0, cases = 0, actifs = 0, avecDetail = 0, alertes = 0, inactifs = 0, replis = 0, zones = Set<String>(), perso = 0
        for (k, c) in comptes.enumerated() {
            let auj = c["aujourdHui"]?.texte ?? "", ou = "compte \(k)"
            let carnet = Carnet(coffre: coffre(c)), mien = carnet.progresZones(aujourdHui: auj), web = try XCTUnwrap(c["zones"])
            if c["profil"]?["zonesPerso"]?.objet != nil { perso += 1 }

            // La grille : les grands muscles d'abord, les autres derrière un bouton.
            let repli = !mien.principales.isEmpty && !mien.autres.isEmpty
            func lire(_ l: ProgresZones.LigneGrille) -> JSONValeur { ["nom": .texte(l.nom), "cases": .liste(l.cases.map { ["texte": .texte($0.texte), "zone": .texte($0.zone), "aria": .texte($0.aria)] })] }
            for (g, montrees, bouton) in [(web["grille"], repli ? mien.principales : mien.principales + mien.autres, repli ? ProgresZones.boutonAutres(mien.autres.count) : ""),
                                          (web["grilleComplete"], mien.principales + mien.autres, repli ? ProgresZones.boutonGrands : "")] {
                XCTAssertEqual(mien.grilleVide, ouNul(g?["vide"])?.texte, ou)
                XCTAssertEqual(g?["lignes"]?.canonique, JSONValeur.liste(montrees.map(lire)).canonique, ou)
                if mien.grilleVide == nil {
                    XCTAssertEqual(textes(g?["tete"]), ["Muscle"] + mien.colonnes, ou)
                    XCTAssertEqual(g?["encours"]?.nombre, 1, ou)
                    XCTAssertEqual(g?["bouton"]?.texte ?? "", bouton, ou)
                    XCTAssertEqual(textes(g?["legende"]), ProgresZones.legende.map { ZonesVolume.infos[$0]?.nom ?? "?" }, ou)
                    XCTAssertEqual(g?["note"]?.texte, ProgresZones.legendeGrille, ou)
                }
            }
            if mien.grilleVide == nil { avecGrille += 1 }
            if repli { replis += 1 }
            for l in mien.principales + mien.autres { for x in l.cases { cases += x.zone == "vide" ? 0 : 1; zones.insert(x.zone) } }

            // La semaine en cours.
            XCTAssertEqual([mien.titreSemaine, ProgresZones.noteSemaine], [web["titre"]?.texte ?? "?", web["note"]?.texte ?? "?"], ou)
            XCTAssertEqual(textes(web["titres"]), [mien.titreSemaine, ProgresZones.titreZones], ou)
            XCTAssertEqual(mien.semaineVide, ouNul(web["aucun"])?.texte, ou)
            func segments(_ l: ProgresZones.LigneSemaine, _ web: JSONValeur?, _ ou: String) {
                let segs = web?["segs"]?.liste ?? []
                // Des seuils personnalisés qui se croisent ou ne sont pas des nombres donnent une largeur que le navigateur refuse.
                guard l.troncons.allSatisfy({ $0.poids.isFinite && $0.poids >= 0 && $0.remplissage.isFinite }) else { return }
                XCTAssertEqual(segs.count, l.troncons.count, ou)
                for (t, w) in zip(l.troncons, segs) {
                    XCTAssertEqual(Double(w.liste?.first?.texte ?? "") ?? -1, t.poids, accuracy: 1e-9, ou)
                    XCTAssertEqual(Double((w.liste?.last?.texte ?? "").dropLast()) ?? -1, t.remplissage * 100, accuracy: 1e-4, ou)
                }
            }
            let lignes = web["actifs"]?.liste ?? []
            XCTAssertEqual(mien.actifs.count, lignes.count, ou)
            for (l, w) in zip(mien.actifs, lignes) {
                let ou = ou + " : " + l.nom, ligne = w["ligne"]
                XCTAssertEqual([l.nom, l.resume, l.phrase], ["nom", "resume", "phrase"].map { ligne?[$0]?.texte ?? "?" }, ou)
                segments(l, ligne, ou)
                let d = ouNul(w["detail"])
                XCTAssertEqual(l.faisceaux != nil, d != nil, ou)
                if let f = l.faisceaux, let d {
                    XCTAssertEqual(f.titre, d["titre"]?.texte, ou)
                    XCTAssertEqual(f.alertes, textes(d["alertes"]), ou)
                    XCTAssertEqual((f.avis.map { [$0] } ?? []) + [f.note], textes(d["notes"]), ou)
                    let web = d["lignes"]?.liste ?? []
                    XCTAssertEqual(f.lignes.count, web.count, ou)
                    for (x, y) in zip(f.lignes, web) {
                        XCTAssertEqual([x.nom, x.texte], Array(textes(y).prefix(2)), ou)
                        XCTAssertEqual(Double((textes(y).last ?? "").dropLast()) ?? -1, Double(MathJS.fixe(x.part, 1)) ?? -2, accuracy: 1e-9, ou)
                    }
                    avecDetail += 1
                    alertes += f.alertes.count
                }
            }
            actifs += mien.actifs.count
            let reposes = ouNul(web["inactifs"])
            XCTAssertEqual(!mien.inactifs.isEmpty, reposes != nil, ou)
            if let reposes {
                XCTAssertEqual(reposes["titre"]?.texte, ProgresZones.titreInactifs(mien.inactifs.count), ou)
                let web = reposes["lignes"]?.liste ?? []
                XCTAssertEqual(mien.inactifs.count, web.count, ou)
                for (l, w) in zip(mien.inactifs, web) {
                    XCTAssertEqual([l.nom, l.resume, l.phrase], ["nom", "resume", "phrase"].map { w[$0]?.texte ?? "?" }, ou)
                    segments(l, w, ou + " : " + l.nom)
                    XCTAssertNil(l.faisceaux, ou)
                }
            }
            inactifs += mien.inactifs.count
            // La légende des quatre zones.
            XCTAssertEqual((web["legendeZones"]?.liste ?? []).map(textes), ZonesVolume.ordre.map { [ZonesVolume.infos[$0]?.nom ?? "?", ZonesVolume.infos[$0]?.sigle ?? "?", ZonesVolume.infos[$0]?.desc ?? "?"] }, ou)
        }
        XCTAssertGreaterThan(avecGrille, 15)
        XCTAssertGreaterThan(actifs, 20)
        print("Progrès › Zones : \(comptes.count) comptes, \(avecGrille) avec une grille (\(replis) avec les autres muscles repliés), \(cases) cases, zones \(zones.sorted()), \(actifs) muscles travaillés cette semaine, \(avecDetail) détails de faisceaux, \(alertes) points à surveiller, \(inactifs) au repos, \(perso) comptes à zones personnalisées")
    }

    /// Progrès › Résumé, période par période : la phrase et la courbe de poids avec sa projection, les quatre tuiles et
    /// leurs petits dessins, la maintenance réelle, ce qui a bougé, la régularité.
    func testProgresResume() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        func f1(_ x: Double) -> String { MathJS.fixe(x, 1) }
        /// `pgSpark` : le tracé de la ligne.
        func spark(_ vals: [Double]) -> String {
            let (w, h) = (150.0, 34.0), mn = vals.min() ?? 0, mx = vals.max() ?? 0, dx = w / Double(vals.count - 1)
            return vals.enumerated().map { i, y in (i > 0 ? "L" : "M") + f1(Double(i) * dx) + " " + f1(h - 3 - (y - mn) / ((mx - mn) == 0 ? 1 : (mx - mn)) * (h - 8)) }.joined(separator: " ")
        }
        /// `pgBarres` : chaque rectangle (x, y, largeur, hauteur, opacité) et la ligne d'objectif.
        func barres(_ vals: [Double], _ objectif: Double?) -> (rects: [[String]], ligne: String?) {
            let (w, h) = (150.0, 34.0), mx = Swift.max(vals.max() ?? 0, objectif ?? 0, 1), bw = w / Double(vals.count)
            let rects = vals.enumerated().map { i, v in [f1(Double(i) * bw + 2), f1(h - v / mx * (h - 2)), f1(Swift.max(2, bw - 4)), f1(v / mx * (h - 2)), i == vals.count - 1 ? "1" : "0.45"] }
            return (rects, objectif.flatMap { $0 != 0 ? f1(h - $0 / mx * (h - 2)) : nil })
        }
        var phrases = Set<String>(), avecCourbe = 0, avecProjection = 0, calculees = 0, bientot = 0, nbFaits = 0, teintes = Set<String>(), minis = Set<String>(), avecSerie = 0, relevés = 0, explications = 0, explicationsCalculees = 0
        for (k, c) in comptes.enumerated() {
            let calculs = try calculs(c), s = calculs.seriesProgres(), auj = c["aujourdHui"]?.texte ?? "", carnet = Carnet(coffre: coffre(c))
            for p in c["periodes"]?.liste ?? [] {
                let periode = periode(p["periode"]), r = try XCTUnwrap(p["synthese"]), ou = "compte \(k), période \(p["periode"]?.canonique ?? "?")"
                let mien = calculs.progresResume(s, periode, carnet: carnet)
                relevés += 1

                // « Ta maintenance réelle » expliquée.
                let mx = try XCTUnwrap(p["maintenance"]), ex = mien.maintenance.explication
                XCTAssertEqual(ex.calculee, mien.maintenance.calculee, ou)
                XCTAssertEqual(lisse(ex.valeur), lisse(mx["valeur"]?.texte ?? "?"), ou)
                XCTAssertEqual(lisse(ex.intro), lisse(mx["intro"]?.texte ?? "?"), ou)
                let sections = mx["sections"]?.liste ?? []
                XCTAssertEqual(ex.sections.count, sections.count, ou)
                for (x, y) in zip(ex.sections, sections) {
                    let ou = ou + " : « \(x.titre) »"
                    XCTAssertEqual(lisse(x.titre), y["titre"]?.texte, ou)
                    let lignes = y["lignes"]?.liste ?? []
                    XCTAssertEqual(x.lignes.count, lignes.count, ou)
                    for (l, w) in zip(x.lignes, lignes) {
                        XCTAssertEqual([lisse(l.libelle), lisse(l.detail), lisse(l.valeur)], ["libelle", "detail", "valeur"].map { w[$0]?.texte ?? "?" }, ou)
                        XCTAssertEqual(l.total, w["total"]?.bool, ou)
                        XCTAssertEqual(l.fait, w["fait"]?.bool, ou)
                    }
                    let echelle = ouNul(y["echelle"])
                    XCTAssertEqual(x.echelle != nil, echelle != nil, ou)
                    if let e = x.echelle, let w = echelle {
                        XCTAssertEqual(lisse("\(e.pct) %"), w["pct"]?.texte, ou)
                        XCTAssertEqual(e.zone, Int(w["zone"]?.nombre ?? -1), ou)
                        XCTAssertEqual(Double(MathJS.fixe(e.position, 1)), w["position"]?.texte.flatMap { Double($0.dropLast()) }, ou)
                        XCTAssertEqual(e.zones.map { [lisse($0.nom), lisse($0.plage)] }, (w["zones"]?.liste ?? []).map(textes), ou)
                    }
                    XCTAssertEqual(x.paragraphes.map(lisse), (y["paragraphes"]?.liste ?? []).map { $0.texte ?? "?" }, ou)
                    XCTAssertEqual(x.conseils.map(lisse), (y["conseils"]?.liste ?? []).map { $0.texte ?? "?" }, ou)
                }
                explications += 1
                if ex.calculee { explicationsCalculees += 1 }

                // Le héros.
                XCTAssertEqual([mien.titre, mien.phrase], [r["titre"]?.texte ?? "?", r["phrase"]?.texte ?? "?"], ou)
                XCTAssertEqual(lisse(mien.texteAction + mien.sous), lisse(r["sous"]?.texte ?? "?"), ou)
                XCTAssertEqual(mien.action.map { [mien.texteAction, "ouvrirSaisieRapide('\($0.rawValue)')"] }, ouNul(r["bouton"]).map { textes($0) }, ou)
                XCTAssertEqual([mien.force, mien.joursDansLaCible].map(lisse), (r["puces"]?.liste ?? []).map { lisse($0.liste?.first?.texte ?? "?") }, ou)
                phrases.insert(String(mien.phrase.unicodeScalars.filter { !("0"..."9").contains($0) }))
                let web = ouNul(r["courbe"])
                XCTAssertEqual(mien.courbe != nil, web != nil, ou)
                if let courbe = mien.courbe, let web {
                    avecCourbe += 1
                    XCTAssertEqual(courbe.description, web["aria"]?.texte, ou)
                    XCTAssertEqual(courbe.pesees.map { [f1($0.x), f1($0.y)] }, (web["pesees"]?.liste ?? []).map(textes), ou)
                    XCTAssertEqual(courbe.tendance.enumerated().map { ($0.offset > 0 ? "L" : "M") + f1($0.element.x) + " " + f1($0.element.y) }.joined(separator: " "), web["tendance"]?.texte, ou)
                    XCTAssertEqual(textes(web["derniere"]), [f1(courbe.derniere.x), f1(courbe.derniere.y)], ou)
                    let textesWeb = (web["textes"]?.liste ?? []).map { $0.liste ?? [] }
                    var attendus: [[String?]] = [["4", "129", nil, courbe.debut], [f1(courbe.abscisseFin), "129", courbe.avecProjection ? "middle" : "end", courbe.fin]]
                    if let bout = courbe.projection {
                        avecProjection += 1
                        XCTAssertEqual(web["projection"]?.texte, "M" + f1(courbe.derniere.x) + " " + f1(courbe.derniere.y) + " L" + f1(bout.x) + " " + f1(bout.y), ou)
                        XCTAssertEqual(textes(web["cible"]), [f1(bout.x), f1(bout.y)], ou)
                        attendus.append([f1(bout.x + 9), f1(bout.y + 4), nil, courbe.valeurProjection])
                        attendus.append([f1(bout.x + 4), "129", "middle", courbe.dateProjection])
                    } else {
                        XCTAssertNil(ouNul(web["projection"]), ou)
                    }
                    XCTAssertEqual(textesWeb.map { $0.map { $0.estNul ? nil : $0.texte } }, attendus, ou)
                }

                // Les quatre tuiles.
                let tuiles = r["tuiles"]?.liste ?? []
                XCTAssertEqual(mien.tuiles.count, tuiles.count, ou)
                for (t, w) in zip(mien.tuiles, tuiles) {
                    let ou = ou + " : " + t.titre
                    XCTAssertEqual([t.titre, lisse(t.valeur), t.unite, lisse(t.evolution), t.sens, t.onglet], ["titre", "valeur", "unite", "evolution", "sens", "onglet"].map { lisse(w[$0]?.texte ?? "?") }, ou)
                    switch t.mini {
                    case .rien:
                        XCTAssertTrue(ouNul(w["spark"]) == nil && ouNul(w["barres"]) == nil && ouNul(w["jauge"]) == nil, ou)
                        minis.insert("rien")
                    case .courbe(let v):
                        XCTAssertEqual(spark(v), ouNul(w["spark"])?.texte, ou)
                        minis.insert("courbe")
                    case .jauge(let part):
                        XCTAssertEqual(Double(f1(part * 100)), ouNul(w["jauge"])?.texte.flatMap { Double($0.dropLast()) }, ou)
                        minis.insert("jauge")
                    case .barres(let v, let objectif):
                        let attendu = barres(v, objectif)
                        XCTAssertEqual(attendu.rects, (w["barres"]?.liste ?? []).map(textes), ou)
                        XCTAssertEqual(attendu.ligne, ouNul(w["ligne"])?.texte, ou)
                        minis.insert("barres")
                    }
                }

                // La maintenance réelle.
                let m = r["maintenance"]
                XCTAssertEqual(!mien.maintenance.calculee, m?["vide"] == .bool(true), ou)
                XCTAssertEqual([mien.maintenance.titre, lisse(mien.maintenance.valeur), lisse(mien.maintenance.texte), mien.maintenance.anneau],
                               ["titre", "valeur", "texte", "anneau"].map { lisse(m?[$0]?.texte ?? "?") }, ou)
                XCTAssertEqual(MathJS.fixe(2 * Double.pi * 31 * mien.maintenance.part, 1), m?["arc"]?.texte, ou)
                if mien.maintenance.calculee { calculees += 1 } else { bientot += 1 }

                // Ce qui a bougé.
                XCTAssertEqual(mien.faits.isEmpty ? nil : ProgresResume.titreFaits, ouNul(r["titreFaits"])?.texte, ou)
                let faits = r["faits"]?.liste ?? []
                XCTAssertEqual(mien.faits.count, faits.count, ou)
                for (x, w) in zip(mien.faits, faits) {
                    XCTAssertEqual([x.icone, x.teinte, x.gras, lisse(x.suite), lisse(x.sous)], ["icone", "teinte", "gras", "suite", "sous"].map { lisse(w[$0]?.texte ?? "?") }, ou)
                    teintes.insert(x.teinte)
                }
                nbFaits += mien.faits.count

                // La régularité.
                XCTAssertEqual(ouNul(r["serie"]?["flamme"])?.texte, mien.serie.isEmpty ? nil : mien.serie, ou)
                XCTAssertEqual(lisse(mien.serieSuite), lisse(r["serie"]?["texte"]?.texte ?? "?"), ou)
                if !mien.serie.isEmpty { avecSerie += 1 }
                XCTAssertEqual(mien.calendrier.map { [($0.repas && $0.seance ? "rm" : $0.repas ? "r" : $0.seance ? "m" : ""), $0.texte] }, (r["calendrier"]?.liste ?? []).map { textes($0).map { $0 } }, ou)
                XCTAssertEqual([mien.legendeRepas, mien.legendeSeance, ProgresResume.legendeRien], textes(r["legende"]), ou)
                XCTAssertEqual(mien.noteCalendrier, ouNul(r["noteCalendrier"])?.texte ?? "", ou)
                XCTAssertEqual(mien.calendrier.last?.jour, s.jour(s.bornes(periode).e), ou)
            }
            XCTAssertFalse(auj.isEmpty)
        }
        print("Progrès › Résumé : \(relevés) relevés, \(avecCourbe) courbes dont \(avecProjection) avec projection, \(calculees) maintenances calculées et \(bientot) à venir, \(nbFaits) faits (\(teintes.sorted())), \(avecSerie) séries en cours, dessins \(minis.sorted()), \(explications) explications de la maintenance dont \(explicationsCalculees) calculées")
        XCTAssertGreaterThan(explicationsCalculees, 30)
        XCTAssertGreaterThan(explications - explicationsCalculees, 5)
        print("  phrases :", phrases.sorted())
    }
}
