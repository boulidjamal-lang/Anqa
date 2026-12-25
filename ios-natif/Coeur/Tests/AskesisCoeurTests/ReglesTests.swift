import XCTest
@testable import AskesisCoeur

/// Les règles propres à l'app (`Regles.natives`), là où elle s'écarte de l'appli web.
final class ReglesTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    private let homme: [String: JSONValeur] = ["height": 178, "age": 29, "gender": "m", "weight": 74]

    /// Un hasard toujours le même (générateur congruentiel), tiré d'une loi normale.
    private struct Hasard {
        var etat: UInt64
        mutating func uniforme() -> Double { etat = etat &* 6364136223846793005 &+ 1442695040888963407; return Double(etat >> 11) / Double(1 << 53) }
        mutating func normal(_ ecart: Double) -> Double { (-2 * Foundation.log(Swift.max(uniforme(), 1e-12))).squareRoot() * Foundation.cos(2 * .pi * uniforme()) * ecart }
    }

    // MARK: Pas

    func testLesPasNeComptentPlusAuDelaDe10000() {
        func pas(_ n: Double) -> Double {
            Calculs(journees: ["2026-12-01": ["weight": 70, "steps": .nombre(n)]], profil: homme, aujourdHui: "2026-12-10").cibles(jour: "2026-12-01").depensePas
        }
        XCTAssertEqual(pas(4000), 0)
        XCTAssertEqual(pas(8000), 120)
        XCTAssertEqual(pas(10_000), 180)
        XCTAssertEqual(pas(18_000), 180, "une longue sortie n'ajoute plus rien au-delà")
        Regles.natives = false
        XCTAssertEqual(pas(18_000), 420, "la règle du site, elle, ne change pas")
    }

    // MARK: Protéines

    func testLesProteinesNeSautentPas() {
        func proteines(_ poids: Double, gras: Double? = nil, objectif: String, profil: [String: JSONValeur]) -> Double {
            var p = profil
            if let gras { p["mesures"] = ["2026-12-01": ["grassePct": .nombre(gras)]] }
            return Calculs(journees: ["2026-12-01": ["weight": .nombre(poids), "goal": .texte(objectif)]], profil: p, aujourdHui: "2026-12-10").cibles(jour: "2026-12-01").proteines
        }
        // Le jour où la balance donne le % de gras (18,5 %), l'objectif bouge à peine : il chutait de 163 à 133 g.
        XCTAssertEqual(proteines(74, objectif: "seche", profil: homme), 157, accuracy: 3)
        XCTAssertEqual(proteines(74, gras: 18.5, objectif: "seche", profil: homme), 157, accuracy: 1)
        XCTAssertEqual(proteines(74, gras: 18.5, objectif: "maintien", profil: homme), 133, accuracy: 1)
        // En passant un IMC de 30 : il chutait de 213 à 154 g.
        let grand: [String: JSONValeur] = ["height": 180, "age": 35, "gender": "m"]
        XCTAssertEqual(proteines(97.0, objectif: "seche", profil: grand), proteines(97.3, objectif: "seche", profil: grand), accuracy: 1)
        // Jamais sous 1,6 g par kilo de poids tant que la masse grasse reste courante.
        let femme: [String: JSONValeur] = ["height": 165, "age": 30, "gender": "f"]
        XCTAssertGreaterThanOrEqual(proteines(60, gras: 26, objectif: "maintien", profil: femme) / 60, 1.6)
    }

    // MARK: La correction d'après la balance

    /// Une personne qui mange sa cible : le poids bouge selon sa vraie dépense, la balance avec l'eau du corps. Rend la
    /// correction de chaque lundi.
    private func corrections(vraiEcart: Double, graine: UInt64, semaines: Int = 24, invite: Int? = nil) -> [Double] {
        var h = Hasard(etat: graine), eau = 0.0, poids = 75.0
        let debut = "2026-01-05"   // un lundi
        var journees: [String: JSONValeur] = [:], sortie: [Double] = []
        for i in 0..<(7 * semaines) {
            let d = Jours.decaler(debut, i)
            eau = 0.6 * eau + h.normal(0.4)
            let pese = i == invite ? 95 : MathJS.arrondi((poids + eau) * 10) / 10
            journees[d] = ["weight": .nombre(pese), "steps": 4000]
            let c = Calculs(journees: journees, profil: homme, aujourdHui: d)
            let kcal = MathJS.arrondi(c.cibles(jour: d).cible + h.normal(150))
            if i % 7 == 0 { sortie.append(c.correctionMaintenance(d)?.kcal ?? 0) }
            journees[d] = ["weight": .nombre(pese), "steps": 4000, "meals": ["lunch": [["name": "Repas", "grams": 500, "kcal": .nombre(kcal)]]]]
            let formule = c.depenseFormule(journees[d], jour: d, gardee: true).depense
            poids += (kcal - formule - vraiEcart) / 7700
        }
        return sortie
    }

    func testLObjectifNeSautePlusTouteLesSemaines() {
        for graine: UInt64 in [3, 11, 42] {
            let c = corrections(vraiEcart: 0, graine: graine), apres = Array(c.dropFirst(8))
            XCTAssertLessThanOrEqual(apres.map(abs).max() ?? 0, 100, "rien ne change : la correction reste petite (\(c))")
            let sauts = zip(apres, apres.dropFirst()).map { abs($0 - $1) }
            XCTAssertLessThanOrEqual(sauts.reduce(0, +) / Double(sauts.count), 15, "elle ne bouge presque pas d'un lundi à l'autre (\(c))")
        }
    }

    func testLaCorrectionTrouveLaVraieDepense() {
        for (graine, ecart) in [(7, -250.0), (19, 200.0)] {
            let c = corrections(vraiEcart: ecart, graine: UInt64(graine))
            XCTAssertEqual(c.last ?? 0, ecart, accuracy: 60, "\(c)")
        }
    }

    /// Un invité sur la balance (95 kg pour 75) : l'objectif ne bouge pas.
    func testUnePeseeAberranteNeTrompePasLObjectif() {
        let sans = corrections(vraiEcart: 0, graine: 5), avec = corrections(vraiEcart: 0, graine: 5, invite: 7 * 12 + 4)
        for (a, b) in zip(sans, avec) { XCTAssertEqual(a, b, accuracy: 30) }
    }

    func testPasDeCorrectionSansAssezDeDonnees() {
        let j: [String: JSONValeur] = ["2026-12-01": ["weight": 75], "2026-12-03": ["weight": 74]]
        XCTAssertNil(Calculs(journees: j, profil: homme, aujourdHui: "2026-12-14").correctionMaintenance("2026-12-14"))
        XCTAssertNil(Calculs(journees: [:], profil: homme, aujourdHui: "2026-12-14").correctionMaintenance("2026-12-14"))
    }

    // MARK: La semaine équilibrée

    func testEnPriseDeMasseUnExcesNEstPasRepris() {
        func reprise(_ objectif: String) -> Double {
            let lundi = "2026-12-07", mardi = "2026-12-08"
            let j: [String: JSONValeur] = [lundi: ["weight": 75, "goal": .texte(objectif), "meals": ["dinner": [["name": "Fête", "grams": 900, "kcal": 4200]]]], mardi: ["weight": 75]]
            return Calculs(journees: j, profil: homme, aujourdHui: mardi).cibles(jour: mardi).reprise
        }
        XCTAssertGreaterThan(reprise("maintien"), 0)
        XCTAssertEqual(reprise("masse"), 0)
    }
}

/// La séance, aux règles de l'app.
@MainActor
final class ReglesSeanceTests: XCTestCase {
    private func serie(_ p: Double, _ r: Double, _ technique: JSONValeur = .nul) -> JSONValeur { ["poids": .nombre(p), "reps": .nombre(r), "technique": technique] }

    private func seance(_ exercices: [JSONValeur]) -> (Entrainement, avancer: (Double) -> Void) {
        var c = Coffre(), horloge = 1_797_000_000_000.0
        c.programmes = [["id": "p", "nom": "Essai", "exercices": .liste(exercices)]]
        let depot = Depot(coffre: c)
        depot.maintenant = { horloge }
        depot.aujourdHui = { "2026-12-16" }
        let e = Entrainement(depot: depot)
        XCTAssertTrue(e.demarrer(programme: "p"))
        return (e, { horloge += $0 * 1000 })
    }

    /// L'écran verrouillé suit la dernière série cochée, pas l'ordre de la liste.
    func testLEcranVerrouilleSuitCeQuOnFait() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let (e, avancer) = seance([
            ["exerciceId": "e1", "supersetSuivant": false, "series": [serie(60, 8), serie(60, 8)]],
            ["exerciceId": "e24", "supersetSuivant": false, "series": [serie(50, 10), serie(50, 10)]],
            ["exerciceId": "e42", "supersetSuivant": false, "series": [serie(10, 12), serie(10, 12)]],
        ])
        let noms = e.seance!.exercices.map { e.carnet.trouver($0.exerciceId)!.nom }
        XCTAssertEqual(e.etatActivite()?.exercice, noms[0], "rien de coché : le premier")
        // Machine prise : on commence par le troisième.
        _ = e.valider(2, 0); avancer(60)
        XCTAssertEqual(e.etatActivite()?.exercice, noms[2])
        XCTAssertEqual(e.etatActivite()?.serie, "Série 2/2")
        XCTAssertEqual(e.vue()?.progression, "1/6 séries · exo 3/3")
        // « Série faite » coche la sienne ; le troisième fini, on reprend au premier qui reste.
        let (ei, si) = e.serieAFaire()!
        XCTAssertEqual([ei, si], [2, 1])
        _ = e.valider(ei, si); avancer(60)
        XCTAssertEqual(e.etatActivite()?.exercice, noms[0])
        // Décochée, la suite repart de la série d'avant.
        _ = e.valider(1, 0); avancer(60)
        XCTAssertEqual(e.etatActivite()?.exercice, noms[1])
        _ = e.basculer(1, 0)
        XCTAssertEqual(e.etatActivite()?.exercice, noms[0])
    }

    func testLEcranVerrouilleAlterneLeSuperset() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let (e, avancer) = seance([
            ["exerciceId": "e1", "supersetSuivant": true, "series": [serie(20, 12, "echauffement"), serie(60, 8), serie(60, 8)]],
            ["exerciceId": "e24", "supersetSuivant": false, "series": [serie(50, 10), serie(50, 10)]],
            ["exerciceId": "e42", "supersetSuivant": false, "series": [serie(10, 12)]],
        ])
        var ordre: [String] = []
        while let (ei, si) = e.serieAFaire() { ordre.append("\(ei)\(si)"); _ = e.valider(ei, si); avancer(45) }
        XCTAssertEqual(ordre, ["00", "01", "10", "02", "11", "20"], "l'échauffement, puis l'un et l'autre")
        // La séance finie ne garde pas l'instant de chaque série.
        guard case .terminee = e.terminer() else { return XCTFail("pas finie") }
        XCTAssertFalse(e.depot.coffre.seances[0].json.contains("faitA"))
    }
}

/// Les moyennes, le tonnage, la barre et le conseil du repas, aux règles de l'app.
final class ReglesMoyennesTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    private let auj = "2026-12-25"
    private func serie(_ p: Double, _ r: Double, _ fait: Bool = true) -> JSONValeur { ["poids": .nombre(p), "reps": .nombre(r), "fait": .bool(fait)] }
    private func seance(_ date: String, _ exercices: [(String, [JSONValeur])], id: String = "h", min: Double = 60) -> JSONValeur {
        ["id": .texte(id), "programmeNom": "Haut", "date": .texte(date), "dureeMin": .nombre(min), "exercices": .liste(exercices.map { ["exerciceId": .texte($0.0), "series": .liste($0.1)] })]
    }
    private func carnet(_ seances: [JSONValeur]) -> Carnet { var c = Coffre(); c.seances = seances; return Carnet(coffre: c) }

    // MARK: Séries faites

    func testSeulesLesSeriesFaitesComptent() {
        let h = seance(auj, [("e1", [serie(60, 12), serie(60, 12, false), serie(60, 12, false)]), ("e24", [serie(50, 10, false)])])
        XCTAssertEqual(Carnet.volume(h), 720)
        XCTAssertEqual(carnet([h]).carte(seance: 0, aujourdHui: auj).meta, "1 exercice · 1 série · 60 min")
        let vide = seance(auj, [("e1", [serie(60, 12, false)])])
        XCTAssertEqual(carnet([vide]).carte(seance: 0, aujourdHui: auj).meta, "Aucune série cochée · 60 min")
    }

    func testLesEtirementsNeSontPasDesSeries() {
        let b = Bibliotheque(perso: [], communaute: [], corrections: [])
        XCTAssertTrue(b.trouver("e1256")!.souplesse, "étirement du quadriceps")
        XCTAssertTrue(b.trouver("e1215")!.souplesse, "posture de l'enfant")
        XCTAssertFalse(b.trouver("e1023")!.souplesse, "posture du bateau : un vrai travail d'abdos")
        XCTAssertFalse(b.trouver("e1")!.souplesse)
        let c = carnet([seance(auj, [("e1256", [serie(0, 30), serie(0, 30)]), ("e1", [serie(60, 8)])])])
        XCTAssertNil(c.series(du: auj, au: auj).groupes["quadriceps"])
        XCTAssertEqual(c.series(du: auj, au: auj).groupes["pectoraux"], 1)
        XCTAssertTrue(b.trouver("e1254")!.souplesse, "flexion avant debout : dans les étirements de la bibliothèque")
        XCTAssertFalse(b.trouver("e136")!.souplesse, "le balancement à la kettlebell est une vraie série")
        let nombre = b.exercices.filter(\.souplesse).count
        XCTAssertTrue((38...46).contains(nombre), "\(nombre)")
    }

    // MARK: 7 derniers jours

    func testLeCorpsGardeLesSeptDerniersJours() {
        // Lundi 21 : la séance du samedi 19 compte encore, celle du dimanche 13 non.
        let c = carnet([seance("2026-12-19", [("e1", [serie(60, 8), serie(60, 8), serie(60, 8)])]), seance("2026-12-13", [("e1", [serie(60, 8)])], id: "h2")])
        let corps = c.corpsSemaine(aujourdHui: "2026-12-21")
        XCTAssertEqual(corps.series, 3)
        XCTAssertEqual(corps.seriesPrecedentes, 1)
        XCTAssertEqual(corps.libelle, "7 derniers jours")
        let z = c.progresZones(aujourdHui: "2026-12-21")
        XCTAssertEqual(z.principales.first { $0.groupe == "pectoraux" }?.cases.last?.texte, "3")
        XCTAssertEqual(z.titreSemaine, "7 derniers jours · 15 déc – 21 déc")
    }

    // MARK: Moyennes par semaine

    private func journeeCardio(_ min: Double) -> JSONValeur { ["workouts": [["type": "course", "time": .nombre(min), "intensite": 2]], "meals": ["lunch": [["name": "Riz", "grams": 200, "kcal": 1800]]]] }

    func testUnCompteNeufNEstPasDivisePourRien() {
        // Première semaine : 150 min de cardio.
        let c = Calculs(journees: ["2026-12-20": journeeCardio(50), "2026-12-22": journeeCardio(50), "2026-12-24": journeeCardio(50)], profil: [:], aujourdHui: auj)
        let p = c.progresCardio(c.seriesProgres(), .jours30)
        XCTAssertEqual(p.tuiles[1].valeur, "150")
        XCTAssertEqual(p.tuiles[1].sens, "bon")
    }

    func testToutEstDiviseParToutesLesSemaines() {
        // Deux ans à 150 min par semaine.
        var j: [String: JSONValeur] = [:]
        for s in 0..<104 { j[Jours.decaler(auj, -7 * s)] = journeeCardio(150) }
        let c = Calculs(journees: j, profil: [:], aujourdHui: auj)
        XCTAssertEqual(Double(c.progresCardio(c.seriesProgres(), .tout).tuiles[1].valeur) ?? 0, 150, accuracy: 3)
    }

    func testUnMuscleReguilierNEstPasEnRetraitLeLundi() {
        // Pectoraux : 12 séries par semaine, jusqu'au samedi ; on regarde le lundi, sur 7 jours.
        let series = (0..<12).map { _ in serie(60, 8) }
        let tous = ["e1", "e24", "e42", "e254", "e30", "e55"]   // pectoraux, dos, épaules, quadriceps, ischios, biceps
        let seances = [0, 1, 2].map { seance(Jours.decaler("2026-12-19", -7 * $0), tous.map { ($0, series) }, id: "h\($0)") }
        var coffre = Coffre()
        coffre.seances = seances
        let calculs = Calculs(coffre: coffre, aujourdHui: "2026-12-21")
        let r = calculs.progresResume(calculs.seriesProgres(), .jours30, carnet: Carnet(coffre: coffre))
        let retrait = r.faits.first { $0.suite == " en retrait" }
        XCTAssertFalse(retrait?.gras.contains("Pectoraux") ?? false, retrait?.sous ?? "")
    }

    // MARK: Barre

    func testLaBarreEZPese10kg() {
        let b = Bibliotheque(perso: [], communaute: [], corrections: [])
        let c = carnet([])
        XCTAssertEqual(c.barre(b.trouver("e56")!), 10, "curl à la barre EZ")
        XCTAssertEqual(c.barre(b.trouver("e1")!), 20)
        XCTAssertEqual(Series.barre(30, barre: 10).texte, "Par côté :10")
        XCTAssertEqual(Series.barre(10, barre: 10).texte, "Barre seule (10 kg)")
        XCTAssertEqual(Series.barre(100, barre: 20).disques, ["25", "15"])
        var coffre = Coffre()
        coffre.profil["barres"] = ["e56": 15]
        XCTAssertEqual(Carnet(coffre: coffre).barre(b.trouver("e56")!), 15, "le choix de la personne")
    }

    // MARK: Conseil du repas

    func testLeConseilPartageCeQuiReste() {
        let f = ModeleRepas.conseils
        // Le dernier repas prend ce qui reste.
        XCTAssertEqual(f(1941, 1068, ["dinner"], 19), ["dinner": 870])
        XCTAssertEqual(f(1941, 1741, ["dinner"], 19), ["dinner": 200])
        XCTAssertEqual(f(1941, 2100, ["dinner"], 19), ["dinner": 0])
        // Le matin : les parts ordinaires.
        XCTAssertEqual(f(2000, 0, ["breakfast", "lunch", "snack", "dinner"], 8), ["breakfast": 500, "lunch": 700, "snack": 200, "dinner": 600])
        // Le petit-déjeuner sauté : à 14 h, ce qui reste va au déjeuner, à la collation et au dîner.
        let midi = f(2000, 0, ["breakfast", "lunch", "snack", "dinner"], 14)
        XCTAssertNil(midi["breakfast"])
        XCTAssertEqual(midi.values.reduce(0, +), 2000, accuracy: 15)
        // Rien de noté à 20 h : pas de dîner de 2 000 kcal.
        XCTAssertEqual(f(2000, 0, ["breakfast", "lunch", "snack", "dinner"], 20), ["dinner": 1050])
    }
}

@MainActor
final class ReglesHistoriqueTests: XCTestCase {
    /// Une séance supprimée emporte le sport qu'elle avait ajouté à sa journée, et lui seul.
    func testSupprimerUneSeanceRetireSesCalories() async {
        Regles.natives = true
        defer { Regles.natives = false }
        var c = Coffre()
        c.programmes = [["id": "p", "nom": "Haut", "exercices": [["exerciceId": "e1", "supersetSuivant": false, "series": [["poids": 60, "reps": 8, "technique": .nul]]]]]]
        c.journees["2026-12-16"] = ["workouts": [["type": "course", "time": 30], ["type": "musculation", "time": 45, "source": "seance", "nom": "Haut", "seriesFaites": 12]]]
        c.seances = [["id": "ancienne", "programmeNom": "Haut", "date": "2026-12-16", "dureeMin": 45, "exercices": []]]
        let depot = Depot(coffre: c)
        var t = 1_797_408_000_000.0   // le 16/12/2026
        depot.maintenant = { t }
        depot.aujourdHui = { "2026-12-16" }
        let e = Entrainement(depot: depot)
        e.fuseau = TimeZone(identifier: "UTC")!
        XCTAssertTrue(e.demarrer(programme: "p"))
        _ = e.valider(0, 0)
        t += 40 * 60000
        guard case .terminee = e.terminer() else { return XCTFail("pas finie") }
        func sports() -> [JSONValeur] { depot.coffre.journees["2026-12-16"]?["workouts"]?.liste ?? [] }
        XCTAssertEqual(sports().count, 3)
        XCTAssertEqual(depot.sportsOrphelins(jour: "2026-12-16"), [])
        let id = depot.coffre.seances[0]["id"]!.texte!
        XCTAssertEqual(sports()[2]["seance"], .texte(id))
        depot.supprimerSeance(id)
        XCTAssertEqual(sports().count, 2, "la nouvelle, reconnue par son identifiant")
        XCTAssertEqual(depot.coffre.seances.count, 1)
        // Une séance d'avant, sans identifiant dans la journée : par son nom et sa durée.
        depot.supprimerSeance("ancienne")
        XCTAssertEqual(sports().map { $0["type"] }, ["course"], "la course, elle, reste")
        // Une entrée restée d'une séance supprimée par une version d'avant se voit et se retire.
        depot.modifierJournee("2026-12-15") { $0["workouts"] = [["type": "musculation", "time": 50, "source": "seance", "nom": "Jambes"]] }
        let o = depot.sportsOrphelins(jour: "2026-12-15")
        XCTAssertEqual(o.map(\.nom), ["Jambes"])
        depot.retirerSportOrphelin(jour: "2026-12-15", o[0])
        XCTAssertEqual(depot.coffre.journees["2026-12-15"]?["workouts"]?.liste?.count, 0)
    }
}
