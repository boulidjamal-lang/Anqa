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

    // MARK: Lipides et glucides

    /// Un jour bas, les lipides prenaient 41 % des calories et il restait 52 g de glucides (signalé sur une capture : 1 631 kcal).
    func testUnJourBasGardeDesGlucides() {
        func cibles(_ poids: Double, gras: Double, objectif: String = "seche", minutes: Double = 0) -> Cibles {
            var p = homme, jour: [String: JSONValeur] = ["weight": .nombre(poids), "goal": .texte(objectif)]
            p["mesures"] = ["2026-12-01": ["grassePct": .nombre(gras)]]
            if minutes > 0 { jour["workouts"] = [["type": "course", "time": .nombre(minutes), "intensite": 3]] }
            return Calculs(journees: ["2026-12-01": .objet(jour)], profil: p, aujourdHui: "2026-12-10").cibles(jour: "2026-12-01")
        }
        func part(_ t: Cibles) -> Double { t.lipides * 9 / t.cible }
        for (poids, gras) in [(94.0, 23.5), (120, 35), (70, 15), (55, 25)] {
            for objectif in ["seche", "maintien", "masse"] {
                for minutes in [0.0, 60, 180] {
                    let t = cibles(poids, gras: gras, objectif: objectif, minutes: minutes), qui = "\(poids) kg, \(objectif), \(minutes) min : \(t.cible) kcal, L \(t.lipides), G \(t.glucides)"
                    XCTAssertLessThanOrEqual(part(t), 0.304, qui)
                    XCTAssertGreaterThanOrEqual(part(t), 0.246, qui)
                    XCTAssertGreaterThanOrEqual(t.glucides, 85, qui)
                    XCTAssertEqual(t.proteines * 4 + t.glucides * 4 + t.lipides * 9, t.cible, accuracy: 4, "les trois font toujours le total (\(qui))")
                }
            }
        }
        // Un jour ordinaire, rien ne change : 0,8 g par kilo ; un jour très haut, 25 % des calories, comme avant.
        let ordinaire = cibles(94, gras: 23.5, objectif: "maintien")
        XCTAssertTrue((2300...2650).contains(ordinaire.cible), "\(ordinaire.cible)")
        XCTAssertEqual(ordinaire.lipides, 75)
        let haut = cibles(94, gras: 23.5, objectif: "maintien", minutes: 180)
        XCTAssertEqual(haut.lipides, MathJS.arrondi(haut.cible * 0.25 / 9))
        // La règle du site, elle, ne change pas.
        let app = cibles(94, gras: 23.5)
        Regles.natives = false
        XCTAssertEqual(cibles(94, gras: 23.5).lipides, 75)
        XCTAssertLessThan(app.lipides, 70)
    }

    // MARK: Le déficit de la sèche

    /// Avant 18 ans et en maigreur, la sèche retirait 20 % comme aux autres.
    func testPasDeDeficitEnMaigreurNiAvant18Ans() {
        func cibles(_ poids: Double, age: Double? = 30, taille: Double? = 170, objectif: String = "seche", surplus: Double = 0) -> (t: Cibles, detail: DetailDepense) {
            var p: [String: JSONValeur] = ["gender": "f"]
            if let age { p["age"] = .nombre(age) }
            if let taille { p["height"] = .nombre(taille) }
            var j: [String: JSONValeur] = ["2026-12-09": ["weight": .nombre(poids), "goal": .texte(objectif), "steps": 9000]]
            if surplus > 0 { j["2026-12-07"] = ["weight": .nombre(poids), "goal": .texte(objectif), "meals": ["dinner": [["name": "Fête", "kcal": .nombre(3000 + surplus)]]]] }
            let c = Calculs(journees: j, profil: p, aujourdHui: "2026-12-09"), t = c.cibles(jour: "2026-12-09")
            return (t, c.detailDepense(t, jour: "2026-12-09"))
        }
        // IMC de 22,5 : le déficit entier, sans rien en dire.
        let normale = cibles(65)
        XCTAssertEqual(normale.t.deficit, 0.2)
        XCTAssertNil(normale.t.noteDeficit)
        XCTAssertTrue(normale.detail.lignes.contains { $0.libelle == "Objectif (sèche −20 %)" })
        // 17,6 : les calories du maintien, et la raison.
        let maigre = cibles(51)
        XCTAssertEqual(maigre.t.deficit, 0)
        XCTAssertEqual(maigre.t.cible, maigre.t.depense)
        XCTAssertEqual(maigre.t.cible, cibles(51, objectif: "maintien").t.cible)
        XCTAssertEqual(maigre.t.noteDeficit, "Ton IMC est de 17,6 : perdre du poids n'est pas conseillé, la sèche garde les calories du maintien.")
        XCTAssertTrue(maigre.detail.lignes.contains { $0.libelle == "Objectif (sèche sans déficit)" })
        XCTAssertEqual(maigre.detail.note, maigre.t.noteDeficit)
        // Entre les deux : il s'éteint peu à peu, l'objectif ne saute pas d'une pesée à l'autre.
        let mince = cibles(56)
        XCTAssertEqual(mince.t.deficit, 0.12)
        XCTAssertEqual(mince.t.noteDeficit, "Tu es déjà mince (IMC de 19,4) : ta sèche est à −12 % au lieu de −20, et s'arrête à un IMC de 18,5.")
        XCTAssertTrue(mince.detail.lignes.contains { $0.libelle == "Objectif (sèche −12 %)" })
        var avant = cibles(50).t.cible
        for dixieme in 501...620 {
            let cible = cibles(Double(dixieme) / 10).t.cible
            XCTAssertLessThan(abs(cible - avant), 45, "\(Double(dixieme) / 10) kg : \(avant) → \(cible)")
            avant = cible
        }
        // 17 ans, quel que soit le poids ; à 18 ans, comme un adulte.
        let mineure = cibles(80, age: 17)
        XCTAssertEqual(mineure.t.cible, mineure.t.depense)
        XCTAssertEqual(mineure.t.noteDeficit, "Avant 18 ans, la sèche garde les calories du maintien : tu grandis encore.")
        XCTAssertEqual(cibles(80, age: 18).t.deficit, 0.2)
        // Sans âge ni taille, on ne sait pas : la règle générale (les valeurs par défaut des calculs feraient une maigreur de 50 kg).
        XCTAssertEqual(cibles(50, age: nil, taille: nil).t.deficit, 0.2)
        // Sans aucune pesée, les calculs prennent 70 kg : une personne de 1,97 m n'est pas maigre pour autant.
        let sansPesee = Calculs(journees: ["2026-12-09": ["goal": "seche"]], profil: ["gender": "m", "age": 30, "height": 197], aujourdHui: "2026-12-09")
        XCTAssertEqual(sansPesee.cibles(jour: "2026-12-09").deficit, 0.2)
        XCTAssertNil(sansPesee.cibles(jour: "2026-12-09").noteDeficit)
        XCTAssertEqual(sansPesee.cibles(jour: "2026-12-09").poids, 70)
        // Un excès de lundi n'est pas repris les jours suivants non plus.
        XCTAssertGreaterThan(cibles(65, objectif: "maintien", surplus: 2000).t.reprise, 0)
        XCTAssertEqual(cibles(51, objectif: "maintien", surplus: 2000).t.reprise, 0)
        XCTAssertEqual(cibles(65, age: 16, objectif: "maintien", surplus: 2000).t.reprise, 0)
        // Ailleurs que dans la sèche, rien n'en parle.
        XCTAssertNil(cibles(51, objectif: "maintien").t.noteDeficit)
        XCTAssertEqual(cibles(51, objectif: "masse").t.cible, MathJS.arrondi(cibles(51, objectif: "masse").t.depense * 1.15), accuracy: 1)
        // Le site, lui, ne change pas.
        Regles.natives = false
        XCTAssertEqual(cibles(51).t.deficit, 0.2)
        XCTAssertNil(cibles(80, age: 17).t.noteDeficit)
    }

    /// Le bilan de la première connexion dit aussi pourquoi la sèche n'a pas de déficit ; la fiche du profil et Hector pareil.
    func testLaRaisonDuDeficitReduitEstDitePartout() {
        let a = BilanInitial.apercu(genre: "m", age: 16, taille: 178, poids: 70, pas: 6000, objectif: "seche", aujourdHui: "2026-12-10")
        XCTAssertEqual(a.plancher, "Avant 18 ans, la sèche garde les calories du maintien : tu grandis encore.")
        XCTAssertNil(BilanInitial.apercu(genre: "m", age: 16, taille: 178, poids: 70, pas: 6000, objectif: "maintien", aujourdHui: "2026-12-10").plancher)
        var c = Coffre()
        c.profil = ["height": 178, "age": 16, "gender": "m"]
        c.journees["2026-12-10"] = ["weight": 70, "goal": "seche"]
        XCTAssertEqual(FicheProfil(coffre: c, aujourdHui: "2026-12-10").noteDeficit, a.plancher)
        XCTAssertTrue(OliveAgent.objectif(c, aujourdHui: "2026-12-10").contains("Avant 18 ans"))
        c.profil["age"] = 30
        XCTAssertNil(FicheProfil(coffre: c, aujourdHui: "2026-12-10").noteDeficit)
        XCTAssertFalse(OliveAgent.objectif(c, aujourdHui: "2026-12-10").contains("Avant 18 ans"))
    }

    /// Ce que la séance prévue ajoute à l'objectif, dit avec le vrai déficit et le vrai plancher.
    func testLaSeancePrevueSuitLeDeficit() {
        func note(_ poids: Double, age: Double = 45, taille: Double = 155) -> String {
            let p: [String: JSONValeur] = ["gender": "f", "age": .nombre(age), "height": .nombre(taille), "seancesPrevues": ["mode": "jours", "jours": [0, 1, 2, 3, 4, 5, 6]]]
            let c = Calculs(journees: ["2026-12-09": ["weight": .nombre(poids), "goal": "seche"]], profil: p, aujourdHui: "2026-12-09")
            XCTAssertNotNil(c.seancePrevueDuJour("2026-12-09"))
            return c.ecranSeancesPrevues().noteAujourdHui
        }
        XCTAssertTrue(note(80).contains("en sèche, il ne descend jamais sous ton métabolisme de base") || note(80).contains("dépense −20\u{a0}%"), note(80))
        XCTAssertTrue(note(52).contains("en sèche, il ne descend jamais sous le minimum conseillé (1\u{202f}200\u{a0}kcal)"), note(52))
        XCTAssertTrue(note(70, age: 30, taille: 190).contains("sèche\u{a0}: dépense −12\u{a0}%"), note(70, age: 30, taille: 190))
        XCTAssertTrue(note(60, age: 30, taille: 190).hasPrefix("Déjà comptée dans ton objectif."), note(60, age: 30, taille: 190))
    }

    // MARK: Ce qui est mal tapé

    /// « 185 » pour 18,5 % de masse grasse : le métabolisme devenait négatif, l'objectif de protéines tombait à 0.
    func testUneMasseGrasseOuUnPoidsImpossibleNeComptePas() {
        func cibles(_ gras: [String: Double] = [:], poids: [String: JSONValeur] = ["2026-12-01": 82]) -> Cibles {
            var p = homme
            p["mesures"] = .objet(gras.mapValues { ["grassePct": .nombre($0)] })
            return Calculs(journees: poids.mapValues { ["weight": $0, "goal": "seche"] }, profil: p, aujourdHui: "2026-12-10").cibles(jour: "2026-12-10")
        }
        let sansMesure = cibles(), juste = cibles(["2026-12-01": 18.5])
        XCTAssertNotEqual(juste.metabolisme, sansMesure.metabolisme)
        for faute in [185, 1850, 99, 85, 0.185, 1.85, 2, -18] {
            XCTAssertEqual(cibles(["2026-12-05": faute]), sansMesure, "\(faute) % seul")
            XCTAssertEqual(cibles(["2026-12-01": 18.5, "2026-12-05": faute]), juste, "\(faute) % après une bonne mesure")
        }
        for vrai in [3.0, 5, 45, 62, 70] { XCTAssertNotEqual(cibles(["2026-12-05": vrai]).metabolisme, sansMesure.metabolisme, "\(vrai) %") }
        for faute: JSONValeur in [820, 8.2, 0, -82, "abc"] {
            let t = cibles(poids: ["2026-12-01": 82, "2026-12-10": faute])
            XCTAssertEqual([t.poids, t.cible, t.proteines], [82, sansMesure.cible, sansMesure.proteines], "\(faute) kg")
            XCTAssertTrue(t.poidsEstime)
        }
    }

    /// La reprise de la semaine, arrondie à la dizaine, passait jusqu'à 5 kcal sous le plancher.
    func testLaRepriseNePassePasSousLePlancher() {
        var vues = 0
        for poids in stride(from: 60.0, through: 100, by: 0.5) {
            let j: [String: JSONValeur] = ["2026-12-07": ["weight": .nombre(poids), "goal": "seche", "meals": ["dinner": [["name": "Fête", "kcal": 6000]]]],
                                           "2026-12-09": ["weight": .nombre(poids), "goal": "seche", "steps": 8000]]
            let t = Calculs(journees: j, profil: homme, aujourdHui: "2026-12-09").cibles(jour: "2026-12-09")
            XCTAssertGreaterThanOrEqual(t.cible, t.plancher, "\(poids) kg")
            if t.reprise > 0 { vues += 1 }
        }
        XCTAssertGreaterThan(vues, 40)
    }

    // MARK: Les pas du matin

    /// Avec 10 000 pas d'habitude, l'objectif perdait 200 kcal d'un coup à la première synchro du matin.
    func testLObjectifNeTombePasAuPremierPas() {
        var p = homme
        p["pasHabituels"] = 10_000
        func cible(_ aujourdHui: Double?, hier: Double? = nil, jour: String = "2026-12-10") -> Double {
            var j: [String: JSONValeur] = ["2026-12-01": ["weight": 80]]
            if let hier { j["2026-12-09"] = ["steps": .nombre(hier)] }
            if let aujourdHui { j["2026-12-10"] = ["steps": .nombre(aujourdHui)] }
            return Calculs(journees: j, profil: p, aujourdHui: "2026-12-10").cibles(jour: jour).cible
        }
        // Qui note ses pas : l'objectif part du bas, puis ne fait que monter.
        var avant = cible(nil, hier: 7000)
        XCTAssertEqual(cible(0, hier: 7000), avant)
        for pas in stride(from: 100.0, through: 12_000, by: 100) {
            let c = cible(pas, hier: 7000)
            XCTAssertGreaterThanOrEqual(c, avant, "\(pas) pas")
            avant = c
        }
        XCTAssertEqual(avant, cible(10_000, hier: 7000))
        // Qui ne les note pas : ses pas habituels, toute la journée ; un jour passé sans pas aussi.
        XCTAssertEqual(cible(nil), avant)
        XCTAssertEqual(cible(nil, hier: 7000, jour: "2026-12-08"), avant)
        XCTAssertEqual(cible(0, hier: 0), avant)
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
        // Rien depuis lundi : la séance à faire reste devant « Ta semaine ». Une série le lundi, et c'est l'inverse.
        XCTAssertFalse(corps.commencee)
        XCTAssertFalse(carnet([seance("2026-12-20", [("e1", [serie(60, 8)])])]).corpsSemaine(aujourdHui: "2026-12-21").commencee, "le dimanche est la semaine d'avant")
        XCTAssertTrue(carnet([seance("2026-12-21", [("e1", [serie(60, 8)])])]).corpsSemaine(aujourdHui: "2026-12-24").commencee)
        XCTAssertFalse(carnet([seance("2026-12-21", [("e1", [serie(60, 8, false)])])]).corpsSemaine(aujourdHui: "2026-12-24").commencee, "aucune série cochée")
        let z = c.progresZones(aujourdHui: "2026-12-21")
        XCTAssertEqual(z.principales.first { $0.groupe == "pectoraux" }?.cases.last?.texte, "3")
        XCTAssertEqual(z.titreSemaine, "7 derniers jours · 15 déc – 21 déc")
    }

    /// Le conseil d'Hector sur les muscles compte comme le corps de Séance : sur 7 jours, le lundi aussi.
    func testHectorCompteLesMusclesCommeSeance() {
        // Chaque samedi depuis quatre semaines, trois séries de développé couché ; le dernier samedi, autant qu'on veut.
        func conseil(_ series: Int) -> (ConstatCoach?, Carnet) {
            let lundi = "2026-12-21"
            let samedis = (0..<4).map { k in seance(Jours.decaler("2026-12-19", -7 * k), [("e1", (0..<(k == 0 ? series : 3)).map { _ in serie(60, 8) })], id: "s\(k)") }
            var c = Coffre()
            c.seances = samedis
            // Ce lundi-là, à 10 h.
            let carnet = Carnet(coffre: c), instant = Date(timeIntervalSince1970: 1_797_811_200 + 10 * 3600)
            let constats = Calculs(coffre: c, aujourdHui: lundi).constatsCoach(ContexteCoach(jour: lundi, carnet: carnet, aliments: [], maintenant: instant))
            return (constats.first { $0.cle.hasPrefix("volume") }, carnet)
        }
        let (peu, carnet) = conseil(3), auSoir = "2026-12-21"
        XCTAssertEqual(carnet.corpsSemaine(aujourdHui: auSoir).series, 3)
        XCTAssertEqual(carnet.series7Jours(auSoir).groupes["epaules"], 1.5)
        func dit(_ c: ConstatCoach?) -> String { (c?.court ?? "rien").replacingOccurrences(of: "\u{a0}", with: " ") }
        XCTAssertEqual(dit(peu), "En 7 jours, tes <b>épaules</b> n'ont eu que 1,5 série.")
        XCTAssertEqual(dit(conseil(30).0), "<b>Pectoraux</b> : 30 séries en 7 jours, c'est trop.")
        XCTAssertTrue(dit(conseil(0).0).hasSuffix("n'ont pas travaillé."), "rien coché samedi : " + dit(conseil(0).0))
        // L'appli web compte depuis lundi, et ne dit rien avant le jeudi.
        Regles.natives = false
        defer { Regles.natives = true }
        XCTAssertNil(conseil(3).0)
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
        XCTAssertEqual(Series.barre(10, barre: 10).texte, "Barre seule")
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
        // Rien de noté : les parts ordinaires, quelle que soit l'heure (signalé le 27 décembre : 760 à midi au lieu de 570, à 13 h).
        for heure in [8.0, 13, 16, 20, 23.5] {
            XCTAssertEqual(f(2000, 0, ["breakfast", "lunch", "snack", "dinner"], heure), ["breakfast": 500, "lunch": 700, "snack": 200, "dinner": 600], "\(heure) h")
        }
        XCTAssertEqual(f(1631, 0, ["breakfast", "lunch", "snack", "dinner"], 13.07), ["breakfast": 410, "lunch": 570, "snack": 160, "dinner": 490])
        // Le petit-déjeuner noté, pas encore le déjeuner à 16 h : les parts de ce qui reste, sans gonfler le dîner.
        XCTAssertEqual(f(2000, 500, ["lunch", "snack", "dinner"], 16), ["lunch": 700, "snack": 200, "dinner": 600])
        // Le déjeuner noté, le petit-déjeuner toujours vide : il a été sauté, ce qui reste va à la collation et au dîner.
        XCTAssertEqual(f(1631, 600, ["breakfast", "snack", "dinner"], 14), ["snack": 260, "dinner": 770])
        // Un déjeuner noté d'avance, à 8 h : le petit-déjeuner est encore à venir.
        XCTAssertEqual(f(2000, 700, ["breakfast", "snack", "dinner"], 8), ["breakfast": 500, "snack": 200, "dinner": 600])
        XCTAssertEqual(f(2000, 700, ["breakfast", "snack", "dinner"], nil), ["breakfast": 500, "snack": 200, "dinner": 600], "un autre jour")
        // Deux repas sautés : pas de dîner de 1 900 kcal.
        XCTAssertEqual(f(2000, 100, ["breakfast", "lunch", "dinner"], 19), ["dinner": 1050])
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

/// Les pesées : la première du matin, une pesée effacée qui ne revient pas, une question quand l'une est loin du poids habituel.
@MainActor
final class ReglesPeseesTests: XCTestCase {
    private let auj = "2026-12-25"
    private let utc = TimeZone(identifier: "UTC")!

    private func depot(_ poids: [String: Double]) -> Depot {
        var c = Coffre()
        for (d, kg) in poids { c.journees[d] = ["weight": .nombre(kg)] }
        let depot = Depot(coffre: c)
        depot.aujourdHui = { "2026-12-25" }
        return depot
    }

    /// Une pesée Withings : l'heure (UTC), le poids, la masse grasse.
    private func groupe(_ jour: String, _ heure: Double, _ kg: Double, gras: Double? = nil) -> JSONValeur {
        let date = Double(Jours.numero(jour)!) * 86400 + heure * 3600
        var m: [JSONValeur] = [["type": 1, "value": .nombre((kg * 1000).rounded()), "unit": -3]]
        if let gras { m.append(["type": 6, "value": .nombre((gras * 100).rounded()), "unit": -2]) }
        return ["date": .nombre(date), "measures": .liste(m)]
    }

    func testLaPremierePeseeDuMatinEstGardee() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot(["2026-12-23": 74.2])
        let r = d.rangerWithings(groupes: [groupe(auj, 0.5, 75.1), groupe(auj, 7.2, 74.0, gras: 15.2), groupe(auj, 22, 75.4, gras: 16.8)], fuseau: utc)
        XCTAssertEqual(r.completes, 1)
        XCTAssertEqual(d.pesee(auj), 74)
        XCTAssertEqual(d.coffre.profil["mesures"]?[auj]?["grassePct"], 15.2, "la composition de la même pesée")
        // Une seule pesée, à 1 h : elle vaut mieux que rien.
        let n = depot([:])
        _ = n.rangerWithings(groupes: [groupe(auj, 1, 74.4)], fuseau: utc)
        XCTAssertEqual(n.pesee(auj), 74.4)
        // Le soir après le matin déjà noté : rien ne change.
        _ = d.rangerWithings(groupes: [groupe(auj, 22, 75.4)], fuseau: utc)
        XCTAssertEqual(d.pesee(auj), 74)
    }

    func testUnePeseeEffaceeNeRevientPas() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot(["2026-12-20": 74.2])
        let groupes = [groupe("2026-12-22", 7, 76.8, gras: 22), groupe("2026-12-23", 7, 74.1, gras: 15)]
        _ = d.rangerWithings(groupes: groupes, fuseau: utc)
        XCTAssertEqual(d.pesee("2026-12-22"), 76.8)
        XCTAssertTrue(d.compositionLe("2026-12-22"))
        d.effacerPesee(jour: "2026-12-22")
        XCTAssertNil(d.pesee("2026-12-22"))
        XCTAssertFalse(d.compositionLe("2026-12-22"))
        XCTAssertEqual(d.rangerWithings(groupes: groupes, fuseau: utc).completes, 0)
        XCTAssertNil(d.pesee("2026-12-22"))
        // L'appli web, elle, l'a relue à la balance : elle repart.
        d.modifierJournee("2026-12-22") { $0["weight"] = 76.8 }
        d.oterLesPeseesRetirees()
        XCTAssertNil(d.pesee("2026-12-22"))
        XCTAssertEqual(d.pesee("2026-12-23"), 74.1)
        // Notée à la main, elle redevient bonne.
        var s = d.saisiePesee(jour: "2026-12-22", aujourdHui: auj)
        XCTAssertEqual(s.champ, "74,2", "le poids connu ce jour-là")
        s.champ = "76,8"
        XCTAssertEqual(d.valider(s, jour: auj, aujourdHui: auj), .faite)
        d.oterLesPeseesRetirees()
        XCTAssertEqual(d.pesee("2026-12-22"), 76.8)
        XCTAssertNil(d.pesee(auj), "une pesée d'un autre jour ne touche pas aujourd'hui")
    }

    func testCorrigerUnePeseeGardeLaBonne() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot(["2026-12-20": 74.2, "2026-12-22": 95])
        var s = d.saisiePesee(jour: "2026-12-22", aujourdHui: auj)
        XCTAssertEqual(s.champ, "95")
        s.champ = "59"
        guard case .question(let q) = d.valider(s, jour: auj, aujourdHui: auj) else { return XCTFail("une question") }
        XCTAssertEqual(q, "59 kg, soit 15,2 kg de moins que ta pesée du 20 déc. (74,2 kg). Tu la gardes ?")
        s.champ = "74"
        XCTAssertEqual(d.valider(s, jour: auj, aujourdHui: auj), .faite)
        d.effacerPesee(jour: "2026-12-22")
        XCTAssertEqual(d.rangerWithings(groupes: [groupe("2026-12-22", 7, 95), groupe("2026-12-22", 7.1, 74)], fuseau: utc).completes, 0, "ni l'ancienne, ni celle-ci")
    }

    func testUnePeseeLoinDuPoidsHabituelEstDemandee() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot(["2026-12-20": 74.2])
        // Quelqu'un d'autre d'abord, puis la personne : la sienne est prise, sans rien demander.
        var r = d.rangerWithings(groupes: [groupe("2026-12-21", 7, 95), groupe("2026-12-21", 7.2, 74)], fuseau: utc)
        XCTAssertEqual(d.pesee("2026-12-21"), 74)
        XCTAssertEqual(r.douteuses, [])
        // Seule ce jour-là : elle attend la réponse.
        r = d.rangerWithings(groupes: [groupe("2026-12-22", 7, 95, gras: 30)], fuseau: utc)
        XCTAssertNil(d.pesee("2026-12-22"))
        XCTAssertEqual(r.completes, 0)
        let q = Pesees.Question(r.douteuses, aujourdHui: auj)!
        XCTAssertEqual(q.titre, "Cette pesée est à toi ?")
        XCTAssertEqual(q.texte, "mar. 22 déc. : 95 kg, soit 21 kg de plus que d'habitude (74 kg).")
        d.repondre(q, garder: false)
        r = d.rangerWithings(groupes: [groupe("2026-12-22", 7, 95, gras: 30)], fuseau: utc)
        XCTAssertEqual(r.douteuses, [], "ignorée : on ne redemande pas")
        XCTAssertNil(d.pesee("2026-12-22"))
        // Gardée : elle remplit son jour, sa composition aussi.
        r = d.rangerWithings(groupes: [groupe("2026-12-23", 7, 80, gras: 20)], fuseau: utc)
        d.repondre(Pesees.Question(r.douteuses, aujourdHui: auj)!, garder: true)
        XCTAssertEqual(d.pesee("2026-12-23"), 80)
        XCTAssertEqual(d.coffre.profil["mesures"]?["2026-12-23"]?["grassePct"], 20)
        // Pesé à la main avant d'avoir répondu : cette pesée-là reste.
        r = d.rangerWithings(groupes: [groupe("2026-12-24", 7, 95, gras: 30)], fuseau: utc)
        let tardive = Pesees.Question(r.douteuses, aujourdHui: auj)!
        var s = d.saisiePesee(jour: "2026-12-24", aujourdHui: auj)
        s.champ = "79"
        XCTAssertEqual(d.valider(s, jour: auj, aujourdHui: auj), .faite)
        d.repondre(tardive, garder: true)
        XCTAssertEqual(d.pesee("2026-12-24"), 79)
        XCTAssertEqual(d.coffre.profil["mesures"]?["2026-12-24"]?["poids"], 79)
        XCTAssertNil(d.coffre.profil["mesures"]?["2026-12-24"]?["grassePct"])
        // Deux mois sans se peser, 7 kg de moins : c'est possible, rien à demander.
        let l = depot(["2026-10-20": 82])
        XCTAssertEqual(l.rangerWithings(groupes: [groupe(auj, 7, 75)], fuseau: utc).douteuses, [])
        XCTAssertEqual(l.pesee(auj), 75)
        // Toute une série d'une autre personne : une seule question.
        let p = depot(["2026-12-20": 74.2])
        let autres = (21...24).map { groupe("2026-12-\($0)", 7, 58 + Double($0 - 21)) }
        XCTAssertEqual(Pesees.Question(p.rangerWithings(groupes: autres, fuseau: utc).douteuses, aujourdHui: auj)?.texte, "4 pesées entre 58 et 61 kg, loin de ton poids habituel (74,2 kg).")
    }

    func testSanteSuitLesMemesRegles() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot(["2026-12-23": 74.2])
        // Santé rend la plus récente d'abord.
        let r = d.rangerSante(pas: [.init(jour: auj, valeur: 6000)], poids: [.init(jour: auj, valeur: 75.4, heure: 22), .init(jour: auj, valeur: 74, heure: 7)],
                              gras: [.init(jour: auj, valeur: 0.17, heure: 22), .init(jour: auj, valeur: 0.152, heure: 7), .init(jour: "2026-12-24", valeur: 0.15, heure: 7)])
        XCTAssertEqual(r.completes, 3)
        XCTAssertEqual(d.pesee(auj), 74)
        XCTAssertEqual(d.coffre.journees[auj]?["steps"], 6000)
        XCTAssertEqual(d.coffre.profil["mesures"]?[auj]?["grassePct"], 15.2)
        XCTAssertEqual(d.coffre.profil["mesures"]?["2026-12-24"]?["grassePct"], 15)
    }

    func testLaListeDesPesees() async {
        let d = depot(["2026-12-25": 74, "2026-12-24": 74.3, "2026-12-20": 74.3, "2026-11-30": 75.1])
        let mois = d.pesees(aujourdHui: auj)
        XCTAssertEqual(mois.map(\.titre), ["Décembre 2026", "Novembre 2026"])
        XCTAssertEqual(mois[0].pesees.map { "\($0.date) \($0.texte) \($0.ecart)" }, ["Aujourd'hui 74\u{a0}kg −0,3", "Hier 74,3\u{a0}kg =", "dim. 20 déc. 74,3\u{a0}kg −0,8"])
        XCTAssertEqual(mois[1].pesees[0].ecart, "")
    }
}

@MainActor
final class ReglesMesuresTests: XCTestCase {
    /// Le poids vidé dans « Mesures » s'efface ; les mensurations tapées en même temps restent.
    func testViderLePoidsDansMesuresLEfface() async {
        Regles.natives = true
        defer { Regles.natives = false }
        var c = Coffre()
        c.journees["2026-12-25"] = ["weight": 47]
        c.profil["mesures"] = ["2026-12-25": ["poids": 47]]
        let d = Depot(coffre: c)
        d.aujourdHui = { "2026-12-25" }
        var s = d.ouvrirMesures(jour: "2026-12-25", aujourdHui: "2026-12-25")
        XCTAssertEqual(s.poids, "47")
        s.poids = ""
        s.champs["tailleCm"] = "82"
        d.enregistrer(s)
        XCTAssertNil(d.pesee("2026-12-25"))
        XCTAssertEqual(d.coffre.profil["mesures"]?["2026-12-25"]?["tailleCm"], 82)
        XCTAssertEqual(d.peseesRetirees, ["2026-12-25": [47]])
        s.poids = "74"
        d.enregistrer(s)
        XCTAssertEqual(d.pesee("2026-12-25"), 74)
    }
}

extension ReglesMesuresTests {
    /// Une valeur impossible est refusée, une valeur qui étonne demande confirmation, le reste s'enregistre sans rien demander.
    func testLaFenetreMesuresArreteLesFautesDeFrappe() {
        Regles.natives = true
        defer { Regles.natives = false }
        let auj = "2026-12-25"
        func essai(_ changer: (inout SaisieMesures) -> Void, avant: Double? = 18.5, verifie: Bool = false) -> (suite: Depot.SuiteSaisie, depot: Depot) {
            var c = Coffre()
            c.profil = ["height": 178, "age": 29, "gender": "m"]
            c.journees["2026-12-20"] = ["weight": 82]
            if let avant { c.profil["mesures"] = ["2026-12-20": ["poids": 82, "grassePct": .nombre(avant)]] }
            let d = Depot(coffre: c)
            d.aujourdHui = { auj }
            var s = d.ouvrirMesures(jour: auj, aujourdHui: auj)
            changer(&s)
            // Les espaces insécables (« 18 % » d'un seul tenant) se lisent ici comme des espaces.
            func lisible(_ t: String) -> String { t.replacingOccurrences(of: "\u{a0}", with: " ") }
            switch d.valider(s, aujourdHui: auj, verifie: verifie) {
            case .refus(let t): XCTAssertFalse(t.contains(" %") || t.contains(" kg"), t); return (.refus(lisible(t)), d)
            case .question(let t): XCTAssertFalse(t.contains(" %") || t.contains(" kg"), t); return (.question(lisible(t)), d)
            case let suite: return (suite, d)
            }
        }
        func refus(_ texte: String, _ changer: (inout SaisieMesures) -> Void, ligne: UInt = #line) {
            let r = essai(changer)
            XCTAssertEqual(r.suite, .refus(texte), line: ligne)
            XCTAssertNil(r.depot.coffre.profil["mesures"]?[auj], "rien n'est noté", line: ligne)
            XCTAssertEqual(essai(changer, verifie: true).suite, .refus(texte), "confirmer n'y change rien", line: ligne)
        }
        refus("Masse grasse : 185 %, ce n'est pas possible. Vérifie la saisie.") { $0.champs["grassePct"] = "185" }
        refus("Masse grasse : 0,2 %, ce n'est pas possible. Vérifie la saisie.") { $0.champs["grassePct"] = "0,185" }
        refus("Masse grasse : « 18,5,2 » n'est pas un nombre.") { $0.champs["grassePct"] = "18,5,2" }
        refus("820 kg, ce n'est pas possible : vérifie la saisie (le poids est en kg).") { $0.poids = "820" }
        refus("0 kg, ce n'est pas possible : vérifie la saisie (le poids est en kg).") { $0.poids = "0" }
        refus("Poids total : « 82,,5 » n'est pas un nombre.") { $0.poids = "82,,5" }
        refus("Muscle : 90 kg, plus que ton poids (82 kg). Vérifie la saisie.") { $0.champs["muscleKg"] = "90" }
        refus("Hydratation : 5,5 %, ce n'est pas possible. Vérifie la saisie.") { $0.champs["eauPct"] = "5,5" }
        refus("Tour de taille : 835 cm, ce n'est pas possible. Vérifie la saisie.") { $0.champs["tailleCm"] = "835" }

        // Loin de la dernière mesure, ou de ce que la taille et le poids laissent attendre.
        let loin = essai { $0.champs["grassePct"] = "28,5" }
        XCTAssertEqual(loin.suite, .question("28,5 % de masse grasse, soit 10 points de plus que ta dernière mesure (18,5 %). Tu la gardes ?"))
        XCTAssertNil(loin.depot.coffre.profil["mesures"]?[auj])
        let garde = essai({ $0.champs["grassePct"] = "28,5" }, verifie: true)
        XCTAssertEqual(garde.suite, .faite)
        XCTAssertEqual(garde.depot.coffre.profil["mesures"]?[auj]?["grassePct"], 28.5)
        XCTAssertEqual(essai({ $0.champs["grassePct"] = "55" }, avant: nil).suite, .question("55 % de masse grasse : avec ta taille et ton poids, on en attend environ 22 %. Tu la gardes ?"))
        // Le poids pose la même question que la pesée rapide ; les deux ensemble, en une fois.
        XCTAssertEqual(essai { $0.poids = "74" }.suite, .question("74 kg, soit 8 kg de moins que ta dernière pesée (82 kg, il y a 5 jours). Tu la gardes ?"))
        guard case .question(let deux) = essai({ $0.poids = "74"; $0.champs["grassePct"] = "28,5" }).suite else { return XCTFail("une question était attendue") }
        XCTAssertTrue(deux.contains("8 kg de moins") && deux.contains("10 points de plus"), deux)

        // Une saisie ordinaire, même musclée, passe sans rien demander ; des champs vides aussi.
        let bonne = essai { $0.poids = "82,4"; $0.champs["grassePct"] = "17,9"; $0.champs["muscleKg"] = "63"; $0.champs["osKg"] = "3,3"; $0.champs["eauPct"] = "58"; $0.champs["tailleCm"] = "83,5" }
        XCTAssertEqual(bonne.suite, .faite)
        XCTAssertEqual(bonne.depot.pesee(auj), 82.4)
        XCTAssertEqual(essai({ $0.champs["grassePct"] = "8" }, avant: nil).suite, .faite)
        XCTAssertEqual(essai { _ in }.suite, .faite)
        // Rouvrir la fenêtre d'un jour déjà confirmé ne repose pas la question.
        var encore = garde.depot.ouvrirMesures(jour: auj, aujourdHui: auj)
        encore.champs["tailleCm"] = "83"
        XCTAssertEqual(garde.depot.valider(encore, aujourdHui: auj), .faite)
    }
}

/// Hector : la journée à jour à chaque message, un aliment d'hier, une quantité qui se règle sur sa carte.
@MainActor
final class ReglesHectorTests: XCTestCase {
    /// L'après-midi : 1 kcal de trop n'est pas un dépassement, et un vrai dépassement ne reçoit pas « Bravo ! ».
    func testHectorAuDessusDeLObjectif() {
        Regles.natives = true
        defer { Regles.natives = false }
        func c(_ mange: Double, marge: Double = 0.05) -> OliveParle.Contexte {
            OliveParle.Contexte(pseudo: "alex.fit", heure: 15, kcalMange: mange, kcalCible: 2000, proteinesMange: 100, proteinesCible: 130, repasNotes: ["Déjeuner"], repasTotal: 4,
                                pas: 5000, eauBue: 1000, eauBesoin: 2500, seancePrevue: nil, serie: 0, marge: marge)
        }
        XCTAssertTrue(OliveAgent.etat(c(2060)).contains("objectif atteint, 60 kcal au-dessus, sans le dépasser"))
        XCTAssertTrue(OliveAgent.etat(c(2400)).contains("400 kcal au-dessus de son objectif"))
        XCTAssertTrue(OliveAgent.etat(c(2200, marge: 0.15)).contains("objectif atteint"), "en prise de masse")
        for g in 0..<2 {
            XCTAssertFalse(OliveParle.accueil(c(2060), graine: g).contains("dépassé"))
            let trop = OliveParle.accueil(c(2400), graine: g)
            XCTAssertTrue(trop.contains("dîner léger") && !trop.contains("Bravo"), trop)
        }
    }

    private final class Fil: ConversationIA {
        var recus: [(message: String, etat: String)] = []
        func repondre(_ message: String) async throws -> String { recus.append((message, "")); return "[Point de l'app, il est 14 h.] D'accord." }
        func repondre(_ message: String, etat: String) async throws -> String { recus.append((message, etat)); return try await repondreEtat() }
        private func repondreEtat() async throws -> String { "[Point de l'app, il est 14 h.] D'accord." }
    }

    private func contexte(_ kcal: Double, heure: Int = 14) -> OliveParle.Contexte {
        .init(pseudo: "alex.fit", heure: heure, kcalMange: kcal, kcalCible: 2000, proteinesMange: 60, proteinesCible: 150, repasNotes: ["Petit-déjeuner"], repasTotal: 4,
              pas: 4200, eauBue: 750, eauBesoin: 2500, seancePrevue: "ce soir", serie: 1)
    }

    func testLaJourneeEstRelueAChaqueMessage() async {
        var kcal = 500.0
        let fil = Fil()
        let m = ModeleOlive(contexte: contexte(kcal), ouvrirConversation: { _, _ in fil }, relire: { self.contexte(kcal) }) { _ in "" }
        await m.envoyer("Il me reste combien ?")
        kcal = 1700
        await m.envoyer("Et maintenant ?")
        XCTAssertEqual(fil.recus.map(\.message), ["Il me reste combien ?", "Et maintenant ?"])
        XCTAssertTrue(fil.recus[0].etat.contains("500 kcal mangées sur un objectif de 2\u{a0}000 kcal (il lui reste 1\u{a0}500 kcal)"), fil.recus[0].etat)
        XCTAssertTrue(fil.recus[1].etat.contains("il lui reste 300 kcal"), fil.recus[1].etat)
        XCTAssertTrue(fil.recus[1].etat.contains("1 jour suivi d'affilée"))
        XCTAssertEqual(m.messages.last?.texte, "D'accord.", "le point de l'app ne se lit jamais")
    }

    func testLesInstructionsNOntPlusLaJourneeDuPremierMessage() {
        let i = OliveAgent.instructions(contexte(500), etatAPart: true)
        XCTAssertFalse(i.contains("500 kcal"))
        XCTAssertTrue(i.contains("point de l'app entre crochets"))
        XCTAssertTrue(OliveAgent.instructions(contexte(500)).contains("Ce que tu sais déjà (il est 14 h) : aujourd'hui, 500 kcal mangées"))
    }

    func testUnAlimentDHierSeRegleSurSaCarte() async {
        let demande = DemandeAjout(nom: "Frites", grammes: 150, repas: "dîner", kcal100: 312, proteines100: 3.4, glucides100: 41, lipides100: 15, ilYa: 1)
        let p = OliveAgent.proposition(demande, habitudes: nil, heure: 13, id: 1)!
        XCTAssertEqual(p.destination, "dîner d'hier")
        var note: PropositionAjout?
        let m = ModeleOlive(contexte: contexte(500), ouvrirConversation: { _, proposer in proposer(p); return Fil() }, noter: { note = $0; return true }) { _ in "" }
        await m.envoyer("ajoute mes frites d'hier soir")
        m.ajusterProposition(1, 1)
        XCTAssertEqual(m.propositions[0].quantite, "160 g · 499 kcal")
        m.changerProposition(1, grammes: 47)
        XCTAssertEqual(m.propositions[0].quantite, "47 g · 147 kcal")
        m.ajusterProposition(1, 1)
        XCTAssertEqual(m.propositions[0].grammes, 50, "sur un nombre rond")
        m.ajusterProposition(1, -1)
        XCTAssertEqual(m.propositions[0].grammes, 40)
        m.confirmerProposition(1)
        XCTAssertEqual(note?.ilYa, 1)
        XCTAssertEqual(m.messages.last?.texte, "C'est noté : Frites, 40 g au dîner d'hier (125 kcal).")
    }
}

/// Corriger une séance finie, en noter une déjà faite : l'historique, et le sport de sa journée, suivent.
@MainActor
final class ReglesEditionSeanceTests: XCTestCase {
    private func depot() -> Depot {
        var c = Coffre()
        c.programmes = [["id": "p", "nom": "Haut", "exercices": [["exerciceId": "e1", "supersetSuivant": false, "plage": ["min": 8, "max": 12], "series": [["poids": 60, "reps": 8, "technique": .nul], ["poids": 60, "reps": 8, "technique": .nul]]],
                                                                 ["exerciceId": "e24", "supersetSuivant": false, "series": [["poids": .nul, "reps": .nul, "technique": .nul]]]]]]
        c.seances = [["id": "h1", "programmeId": "p", "programmeNom": "Haut", "date": "2026-12-20", "debut": 1_797_760_800_000, "fin": 1_797_764_400_000, "dureeMin": 60, "notes": "", "maj": 1,
                      "exercices": [["exerciceId": "e1", "supersetSuivant": false, "series": [["poids": 60, "reps": 8, "fait": true, "technique": "echauffement"], ["poids": 80, "reps": 6, "fait": true, "record": true, "rir": 2], ["poids": 80, "reps": 6, "fait": false]]]]]]
        c.journees["2026-12-20"] = ["workouts": [["type": "course", "time": 30], ["type": "musculation", "time": 60, "source": "seance", "nom": "Haut", "seriesFaites": 2, "seance": "h1"]]]
        let d = Depot(coffre: c)
        d.maintenant = { 1_798_200_000_000 }
        d.aujourdHui = { "2026-12-25" }
        return d
    }

    func testCorrigerUneSeance() async {
        let d = depot(), carnet = Carnet(coffre: d.coffre)
        var e = carnet.edition(seance: 0)!
        XCTAssertEqual(e.exercices[0].series.map { "\($0.lettre ?? "") \($0.poids)×\($0.reps) \($0.faite)" }, ["W 60×8 true", " 80×6 true", " 80×6 false"])
        XCTAssertEqual(e.duree, "60")
        e.exercices[0].series[1].poids = "62,5"
        e.exercices[0].series[2].faite = true
        e.duree = "45"
        XCTAssertNil(d.enregistrer(e))
        let h = d.coffre.seances[0]
        let series = h["exercices"]!.liste![0]["series"]!.liste!
        XCTAssertEqual(series[1]["poids"], 62.5)
        XCTAssertEqual(series[1]["rir"], 2, "ce que l'éditeur ne montre pas reste")
        XCTAssertNil(series[1]["record"], "un record noté sur une charge corrigée ne vaut plus")
        XCTAssertEqual(series[0]["technique"], "echauffement")
        XCTAssertEqual(h["dureeMin"], 45)
        XCTAssertEqual(h["fin"], 1_797_763_500_000, "la fin suit la durée")
        let sports = d.coffre.journees["2026-12-20"]!["workouts"]!.liste!
        XCTAssertEqual(sports.count, 2)
        XCTAssertEqual(sports[1]["time"], 45)
        XCTAssertEqual(sports[1]["seriesFaites"], 3)
        XCTAssertEqual(sports[0]["type"], "course", "la course ne bouge pas")
    }

    func testChangerLeJourDeplaceSesCalories() async {
        let d = depot()
        var e = Carnet(coffre: d.coffre).edition(seance: 0)!
        e.jour = "2026-12-22"
        XCTAssertNil(d.enregistrer(e))
        XCTAssertEqual(d.coffre.seances[0]["date"], "2026-12-22")
        XCTAssertEqual(d.coffre.seances[0]["debut"], 1_797_933_600_000)
        XCTAssertEqual(d.coffre.journees["2026-12-20"]!["workouts"]!.liste!.map { $0["type"] }, ["course"])
        XCTAssertEqual(d.coffre.journees["2026-12-22"]!["workouts"]!.liste![0]["time"], 60)
    }

    func testNoterUneSeanceDejaFaite() async {
        let d = depot(), carnet = Carnet(coffre: d.coffre)
        var e = carnet.seancePassee(programme: "p", jour: "2026-12-18")
        XCTAssertEqual(e.exercices.map(\.nom).count, 2)
        XCTAssertEqual(e.exercices[0].series.count, 3, "comme la dernière fois")
        XCTAssertTrue(e.exercices[0].series.allSatisfy(\.faite))
        XCTAssertEqual(e.exercices[1].series[0].reps, "10", "jamais fait, sans plage")
        carnet.ajouter(exercice: "e42", a: &e)
        XCTAssertEqual(e.exercices.count, 3)
        e.retirerExercice(e.exercices[1].id)
        e.ajouterSerie(e.exercices[0].id)
        XCTAssertEqual(e.exercices[0].series.count, 4)
        e.exercices[1].series.forEach { _ in }
        XCTAssertNil(d.enregistrer(e))
        XCTAssertEqual(d.coffre.seances.map { $0["date"] }, ["2026-12-20", "2026-12-18"], "rangée à sa date, pas en tête")
        XCTAssertNil(d.coffre.seances[1]["debut"], "ses heures ne sont pas connues")
        XCTAssertEqual(d.coffre.journees["2026-12-18"]!["workouts"]!.liste!.count, 1)
        let id = d.coffre.seances[1]["id"]!.texte!
        d.supprimerSeance(id)
        XCTAssertEqual(d.coffre.journees["2026-12-18"]!["workouts"]!.liste!.count, 0)
    }

    func testCeQuiNeVaPasSeDit() async {
        let d = depot()
        var e = Carnet(coffre: d.coffre).edition(seance: 0)!
        e.duree = "0"
        XCTAssertEqual(d.enregistrer(e), "La durée se note en minutes, de 1 à 600.")
        e.duree = "60"
        for i in e.exercices[0].series.indices { e.exercices[0].series[i].faite = false }
        XCTAssertEqual(d.enregistrer(e), "Coche au moins une série faite.")
        e.exercices[0].series[0].faite = true
        e.exercices[0].series[0].reps = ""
        XCTAssertTrue(d.enregistrer(e)?.contains("il manque les répétitions") == true)
        XCTAssertEqual(d.coffre.seances[0]["maj"], 1, "rien n'a changé")
    }
}

/// Un aliment qui change de repas, dont on corrige les valeurs ; la quantité proposée pour un produit scanné.
@MainActor
final class ReglesAlimentsTests: XCTestCase {
    private func depot() -> Depot {
        var c = Coffre()
        c.journees["2026-12-25"] = ["meals": ["lunch": [["name": "Yaourt", "grams": 125, "unite": "g", "kcal": 100, "p": 5, "c": 15, "f": 2, "fib": 1.25], ["name": "Pomme", "grams": 150, "kcal": 80]]]]
        return Depot(coffre: c)
    }

    func testDeplacerUnAliment() async {
        let d = depot()
        d.deplacerAliment(jour: "2026-12-25", repas: "lunch", rang: 0, vers: "snack")
        let m = d.coffre.journees["2026-12-25"]!["meals"]!
        XCTAssertEqual(m["lunch"]?.liste?.map { $0["name"] }, ["Pomme"])
        XCTAssertEqual(m["snack"]?.liste?.map { $0["name"] }, ["Yaourt"])
        d.deplacerAliment(jour: "2026-12-25", repas: "lunch", rang: 4, vers: "snack")
        XCTAssertEqual(d.coffre.journees["2026-12-25"]!["meals"]!["snack"]?.liste?.count, 1, "un rang qui n'existe pas ne fait rien")
    }

    func testCorrigerSesValeurs() async {
        let d = depot()
        var e = d.edition(jour: "2026-12-25", repas: "lunch", rang: 0)!
        XCTAssertFalse(e.modifiee)
        XCTAssertEqual(ValeurAliment.allCases.map { e.pour100($0) }, ["80", "4", "12", "1,6"])
        e.corriger(.kcal, "62")
        e.corriger(.proteines, "8,5")
        XCTAssertEqual(e.pour100(.proteines), "8,5")
        XCTAssertNil(e.erreurValeurs)
        XCTAssertEqual(e.apercu?.kcal, 78)
        e.corriger(.proteines, "")
        XCTAssertEqual(e.pour100(.proteines), "", "le champ vidé reste vide, le temps de taper l'autre")
        XCTAssertEqual(e.notee(.proteines), "4", "laissée vide, elle garde ce qui était noté")
        d.changerQuantite(e, jour: "2026-12-25")
        let a = d.coffre.journees["2026-12-25"]!["meals"]!["lunch"]!.liste![0]
        XCTAssertEqual(MathJS.nombre(a["kcal"]), 77.5, accuracy: 0.001)
        XCTAssertEqual(MathJS.nombre(a["p"]), 5, accuracy: 0.001)
        XCTAssertEqual(a["fib"], 1.25)
        e.corriger(.kcal, "1200")
        XCTAssertNotNil(e.erreurValeurs)
        e.corriger(.kcal, "400")
        e.corriger(.glucides, "102")
        XCTAssertNotNil(e.erreurValeurs, "plus de 100 g pour 100 g")
        // Corrigée, puis l'unité changée et remise : la correction tient, et compte toujours comme une modification.
        var u = d.edition(jour: "2026-12-25", repas: "lunch", rang: 0)!
        u.corriger(.kcal, "50")
        u.choisirUnite("ml")
        u.choisirUnite("g")
        XCTAssertEqual(u.pour100(.kcal), "50")
        XCTAssertTrue(u.modifiee)
        u.corriger(.kcal, "")
        XCTAssertEqual(u.notee(.kcal), "62")
    }

    func testLaPortionDeLEtiquette() {
        func produit(_ q: JSONValeur) -> Double? { RechercheAliments.portionOFF(["serving_quantity": q]) }
        XCTAssertEqual(produit(30), 30)
        XCTAssertEqual(produit("125"), 125)
        XCTAssertNil(produit(0))
        XCTAssertNil(produit("une tasse"))
        XCTAssertNil(RechercheAliments.portionOFF([:]))
    }
}

/// La tendance du poids, et la seule limite au-dessus de l'objectif.
final class ReglesTendanceTests: XCTestCase {
    private func natives(_ essai: () -> Void) {
        Regles.natives = true
        defer { Regles.natives = false }
        essai()
    }

    /// Du bruit toujours pareil, d'une demi-livre en gros.
    private func bruit(_ i: Int) -> Double { 0.35 * sin(Double(i) * 1.9) + 0.25 * sin(Double(i) * 0.83 + 1) }

    func testLaTendanceNEstPlusEnRetard() {
        // 100 g de moins par jour, pendant deux mois.
        let poids: [Double?] = (0..<60).map { 80 - 0.1 * Double($0) + bruit($0) }
        let vrai = 80 - 0.1 * 59.0
        XCTAssertGreaterThan(moyenneGlissante(poids, 7).last!! - vrai, 0.2, "l'appli web : trois jours de retard")
        natives {
            let t = moyenneGlissante(poids, 7)
            XCTAssertEqual(t.last!!, vrai, accuracy: 0.2)
            for i in 14..<50 { XCTAssertEqual(t[i]!, 80 - 0.1 * Double(i), accuracy: 0.2, "jour \(i)") }
            // Les deux dernières semaines, la ligne passe au milieu des points, plus au-dessus.
            let ecarts = (46..<60).map { poids[$0]! - t[$0]! }
            XCTAssertEqual(ecarts.reduce(0, +) / 14, 0, accuracy: 0.1)
            XCTAssertEqual(rythmeTendance(Array(t.suffix(30)))!, -0.7, accuracy: 0.08)
        }
    }

    func testUnPoidsStableResteStable() {
        natives {
            let t = moyenneGlissante((0..<60).map { 74 + bruit($0) }, 7).compactMap { $0 }
            XCTAssertEqual(t.count, 60)
            XCTAssertLessThan(t.suffix(45).max()! - t.suffix(45).min()!, 0.5)
        }
    }

    func testLesTrousEtLesPeseesFausses() {
        natives {
            XCTAssertEqual(moyenneGlissante([nil, 75, nil], 7), [nil, nil, nil], "une seule pesée ne fait pas une tendance")
            // Une balance d'un autre, un jour : la ligne ne la suit pas.
            var poids: [Double?] = (0..<30).map { 75 + bruit($0) }
            poids[15] = 91
            let t = moyenneGlissante(poids, 7)
            XCTAssertEqual(t[15]!, 75, accuracy: 0.5)
            // Trois de suite : le poids a vraiment changé, la ligne repart de là.
            for i in 24..<30 { poids[i] = 82 + bruit(i) }
            let u = moyenneGlissante(poids, 7)
            XCTAssertEqual(u[23]!, 75, accuracy: 0.5)
            XCTAssertEqual(u[29]!, 82, accuracy: 0.5)
            // Une pesée par semaine suffit ; un mois et demi sans rien coupe la ligne ; après la dernière, elle tient six jours.
            var rares = [Double?](repeating: nil, count: 120)
            for i in stride(from: 0, through: 42, by: 7) { rares[i] = 80 - 0.05 * Double(i) }
            for i in stride(from: 90, through: 104, by: 7) { rares[i] = 74 }
            let v = moyenneGlissante(rares, 7)
            XCTAssertEqual(v[24]!, 78.8, accuracy: 0.2)
            XCTAssertEqual(v[48], v[42])
            XCTAssertNil(v[60])
            XCTAssertEqual(v[97]!, 74, accuracy: 0.2)
            XCTAssertNotNil(v[110])
            XCTAssertNil(v[111])
        }
    }

    func testUneSeuleLimiteAuDessusDeLObjectif() {
        var cibles = Calculs(coffre: Coffre(), aujourdHui: "2026-12-25").cibles(jour: "2026-12-25")
        cibles.cible = 2000
        cibles.objectif = "seche"
        XCTAssertEqual([1500, 2000.4, 2001, 2100, 2101].map { cibles.etat(mange: $0) }, [.reste, .reste, .atteint, .atteint, .depasse])
        XCTAssertEqual([1799, 1800, 2100, 2101].map { cibles.dansLaCible(mange: $0) }, [false, true, true, false])
        // En prise de masse, un peu plus n'est pas un écart.
        cibles.objectif = "masse"
        XCTAssertEqual([2101, 2300, 2301].map { cibles.etat(mange: $0) }, [.atteint, .atteint, .depasse])
    }

    func testLeJourDepasseAuDelaDe5() {
        func coffre(_ plus: Double, _ objectif: JSONValeur) -> Coffre {
            var c = Coffre()
            c.journees["2026-12-24"] = ["goal": objectif, "weight": 74, "meals": ["lunch": [["name": "Riz", "grams": 100, "kcal": 1]]]]
            let cible = Calculs(coffre: c, aujourdHui: "2026-12-25").cibles(jour: "2026-12-24").cible
            c.journees["2026-12-24"]!["meals"]!["lunch"] = [["name": "Riz", "grams": 100, "kcal": .nombre(cible * (1 + plus))]]
            return c
        }
        func depasse(_ plus: Double, _ objectif: JSONValeur) -> Bool { Calculs(coffre: coffre(plus, objectif), aujourdHui: "2026-12-25").depasseLeJour("2026-12-24") }
        XCTAssertTrue(depasse(0.03, "maintien"), "l'appli web : 2 %")
        natives {
            XCTAssertFalse(depasse(0.04, "maintien"))
            XCTAssertTrue(depasse(0.06, "maintien"))
            XCTAssertFalse(depasse(0.1, "masse"))
            XCTAssertTrue(depasse(0.2, "masse"))
            // Progrès compte pareil.
            func dans(_ plus: Double) -> Int { Calculs(coffre: coffre(plus, "maintien"), aujourdHui: "2026-12-25").seriesProgres().bilan(.jours7).dansLaCible }
            XCTAssertEqual([-0.12, -0.08, 0.04, 0.08].map(dans), [0, 1, 1, 0])
        }
    }

    /// La même limite partout : la moyenne, le badge « Pile poil », la grille de régularité, le week-end, et ce que lit Hector.
    func testLaMemeCiblePartout() {
        Regles.natives = true
        defer { Regles.natives = false }
        let auj = "2026-12-25"
        // Un compte sans pesée ni pas : l'objectif est le même tous les jours. Chaque jour noté dépasse de `plus` (en part de l'objectif).
        func compte(_ plus: Double, _ objectif: String) -> Coffre {
            var c = Coffre()
            c.profil = ["height": 178, "age": 29, "gender": "m", "weight": 75]
            c.journees = ["2026-12-01": ["goal": .texte(objectif), "meals": [:]]]
            let cible = Calculs(coffre: c, aujourdHui: auj).cibles(jour: "2026-12-20").cible
            for k in 1...9 {
                c.journees[Jours.decaler(auj, -k)] = ["meals": ["lunch": [["name": "Repas", "grams": 100, "kcal": .nombre(cible * (1 + plus)), "p": 0, "c": 0, "f": 0]]]]
            }
            return c
        }
        func dedans(_ plus: Double, _ objectif: String) -> [Bool] {
            let coffre = compte(plus, objectif), c = Calculs(coffre: coffre, aujourdHui: auj), s = c.seriesProgres()
            let cases = c.regularite().cases.filter { $0.niveau > 0 }
            return [s.bilan(.jours7).partCible > 50, c.badges(carnet: Carnet(coffre: coffre)).first { $0.cle == "cible" }!.ok,
                    cases.contains { $0.niveau == 3 }, (s.ecartWeekEnd(s.taille - 10, s.taille - 1)?.horsCible ?? 0) == 0]
        }
        XCTAssertEqual(dedans(0.04, "maintien"), [true, true, true, true])
        XCTAssertEqual(dedans(0.08, "maintien"), [false, false, false, false], "8 % de trop : hors de la cible partout")
        XCTAssertEqual(dedans(0.08, "masse"), [true, true, true, true], "en prise de masse, 8 % de plus y restent")
        XCTAssertTrue(OliveAgent.semaine(compte(0.08, "masse"), aujourdHui: auj).contains("6 dans la cible (au plus 10 % en dessous et 15 % au-dessus"))
    }

    /// Le poids visé tombe à la même date dans Progrès et dans le conseil d'Hector.
    func testLaMemeDateDuPoidsVise() throws {
        Regles.natives = true
        defer { Regles.natives = false }
        let auj = "2026-12-25"
        for (graine, pente) in [(1, 0.05), (2, 0.08), (3, 0.03)] {
            var c = Coffre()
            c.profil = ["height": 178, "age": 29, "gender": "m", "weight": 78, "poidsVise": 72]
            c.journees = ["2026-10-01": ["goal": "seche", "meals": [:]]]
            for k in 0..<80 where k % 3 != 1 {
                // La balance bouge de 700 g d'un jour à l'autre, sans rien dire de vrai.
                let bruit = Double((k * 37 + graine * 11) % 15 - 7) / 10
                c.journees[Jours.decaler(auj, -k)] = ["weight": .nombre(MathJS.arrondi((75 + Double(k) * pente + bruit) * 10) / 10)]
            }
            let calculs = Calculs(coffre: c, aujourdHui: auj), page = calculs.reperes(calculs.seriesProgres(), carnet: Carnet(coffre: c)).haut
            XCTAssertTrue(["fin février", "début février", "mars"].contains(page.fort), page.sous)
            let maintenant = Date(timeIntervalSince1970: 1_798_200_000)
            let poids = try XCTUnwrap(calculs.constatsCoach(ContexteCoach(jour: auj, carnet: Carnet(coffre: c), aliments: [], maintenant: maintenant)).first { $0.cle == "poids" })
            XCTAssertTrue(poids.texte.contains("À ce rythme, <b>72\u{a0}kg</b> ") && poids.texte.contains("<b>\(page.fort)</b>."), "\(poids.texte) — Progrès dit \(page.sous)")
        }
    }

    /// Perdre du poids n'est ni félicité ni conseillé à une personne déjà maigre, ou mineure.
    func testLeCoachNePoussePasAMaigrirQuiNeDoitPas() throws {
        Regles.natives = true
        defer { Regles.natives = false }
        let auj = "2026-12-25"
        func lu(_ poids: Double, age: Double, pente: Double, ajustement: Bool = true) -> (coach: String?, tuile: String?) {
            var c = Coffre()
            c.profil = ["height": 178, "age": .nombre(age), "gender": "m", "weight": .nombre(poids)]
            if !ajustement { c.profil["ajustementBalance"] = .bool(false) }
            c.journees = ["2026-10-01": ["goal": "seche", "meals": [:]]]
            for k in 0..<60 { c.journees[Jours.decaler(auj, -k)] = ["weight": .nombre(MathJS.arrondi((poids + Double(k) * pente) * 10) / 10)] }
            let calculs = Calculs(coffre: c, aujourdHui: auj), carnet = Carnet(coffre: c)
            let coach = calculs.constatsCoach(ContexteCoach(jour: auj, carnet: carnet, aliments: [], maintenant: Date(timeIntervalSince1970: 1_798_200_000))).first { $0.cle == "poids" }
            return (coach?.texte, calculs.progresResume(calculs.seriesProgres(), .jours30, carnet: carnet).tuiles.first { $0.titre == "Poids" }?.sens)
        }
        let adulte = lu(75, age: 29, pente: 0.05)
        XCTAssertTrue(try XCTUnwrap(adulte.coach).contains("Tu perds"))
        XCTAssertFalse(try XCTUnwrap(adulte.coach).contains("conseillé"))
        XCTAssertEqual(adulte.tuile, "bon")
        let maigre = lu(55, age: 29, pente: 0.05)
        XCTAssertTrue(try XCTUnwrap(maigre.coach).hasSuffix("ce n'est pas conseillé à ton poids. Remonte un peu tes calories."), maigre.coach ?? "")
        XCTAssertEqual(maigre.tuile, "")
        let mineur = lu(75, age: 16, pente: 0.05)
        XCTAssertTrue(try XCTUnwrap(mineur.coach).hasSuffix("ce n'est pas conseillé avant 18 ans. Remonte un peu tes calories."), mineur.coach ?? "")
        XCTAssertEqual(mineur.tuile, "")
        // Un poids qui ne bouge plus : « 100 à 150 kcal de moins par jour » ne vaut que pour l'adulte de poids normal.
        XCTAssertTrue(try XCTUnwrap(lu(75, age: 29, pente: 0, ajustement: false).coach).contains("kcal de moins par jour"))
        XCTAssertNil(lu(55, age: 29, pente: 0, ajustement: false).coach)
        XCTAssertNil(lu(75, age: 16, pente: 0, ajustement: false).coach)
    }

    func testLePremierDuMoisSEcrit1er() {
        XCTAssertEqual(DatesFr.apresLe("1 févr. 2027"), "1 févr. 2027", "comme l'appli web")
        Regles.natives = true
        defer { Regles.natives = false }
        func dit(_ date: String) -> String { DatesFr.apresLe(date).replacingOccurrences(of: "\u{a0}", with: " ") }
        XCTAssertEqual(DatesFr.apresLe("1 févr. 2027"), "1er\u{a0}févr.\u{a0}2027", "d'un seul tenant")
        XCTAssertEqual(dit("mar. 1 déc."), "mar. 1er déc.")
        XCTAssertEqual(dit("11 févr. 2027"), "11 févr. 2027")
        XCTAssertEqual(dit("lun. 21 déc."), "lun. 21 déc.")
        // La projection de Progrès, jusqu'au 1er février.
        var c = Coffre()
        c.profil = ["height": 178, "age": 29, "gender": "m", "weight": 74, "poidsVise": 72]
        var vus = 0
        for graine in 0..<60 {
            c.journees = [:]
            for k in 0..<30 { c.journees[Jours.decaler("2026-12-08", -k)] = ["weight": .nombre(74 + Double(k) * (0.02 + Double(graine) * 0.001))] }
            let s = Calculs(coffre: c, aujourdHui: "2026-12-08").seriesProgres(), p = s.projection(s.bilan(.jours30))
            if p?.date?.hasSuffix("-01") == true { vus += 1; XCTAssertTrue(s.texte(p).contains("vers le 1er\u{a0}"), s.texte(p)) }
        }
        XCTAssertGreaterThan(vus, 0, "aucun premier du mois parmi les essais")
    }
}

/// Les séances de sport lues dans Apple Santé.
@MainActor
final class ReglesSeancesSanteTests: XCTestCase {
    private let auj = "2026-12-25"
    /// Minuit du 24 décembre 2026, plus tant d'heures.
    private func le24(_ heure: Double) -> Double { 1_798_070_400 + heure * 3600 }

    private func course(_ id: String, _ heure: Double, _ minutes: Double, km: Double? = nil, bpm: Double? = nil) -> Sante.Seance {
        Sante.Seance(id: id, type: "course", jour: "2026-12-24", debut: le24(heure), minutes: minutes, km: km, bpm: bpm)
    }

    private func depot(_ sports: [JSONValeur] = []) -> Depot {
        var c = Coffre()
        c.profil = ["age": 30]
        c.journees["2026-12-24"] = ["workouts": .liste(sports)]
        let d = Depot(coffre: c)
        d.aujourdHui = { "2026-12-25" }
        return d
    }

    private func sports(_ d: Depot, _ jour: String = "2026-12-24") -> [JSONValeur] { d.coffre.journees[jour]?["workouts"]?.liste ?? [] }

    func testUneSeanceDeLaMontreSeNoteUneFois() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot()
        // La montre et Strava ont écrit la même sortie : une seule compte, celle qui a la distance.
        let lues = [course("strava", 7.02, 49, km: 9.98, bpm: 158), course("montre", 7, 50)]
        XCTAssertEqual(d.rangerSeances(lues, aujourdHui: auj), ["2026-12-24"])
        XCTAssertEqual(sports(d), [["type": "course", "time": 49, "intensite": 3, "distance": 9.98, "sante": "strava"]])
        XCTAssertEqual(d.rangerSeances(lues, aujourdHui: auj), [], "relue, elle ne se double pas")
        // La même, dont Strava disparaît : la montre ne la remet pas une deuxième fois… et une autre sortie du soir s'ajoute.
        XCTAssertEqual(d.rangerSeances(lues + [course("soir", 18, 31.4, km: 5)], aujourdHui: auj), ["2026-12-24"])
        XCTAssertEqual(sports(d).map { $0["sante"] }, ["strava", "soir"])
        XCTAssertEqual(sports(d)[1]["intensite"], 2, "sans le cœur : modérée")
    }

    func testUneSeanceDejaTapeeNEstPasDoublee() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot([["type": "course", "time": 50, "intensite": 1, "note": "Avec Léa"], ["type": "musculation", "time": 60, "source": "seance", "seance": 1]])
        d.rangerSeances([course("a", 7, 47, km: 8.2)], aujourdHui: auj)
        XCTAssertEqual(sports(d).count, 2)
        XCTAssertEqual(sports(d)[0], ["type": "course", "time": 50, "intensite": 1, "note": "Avec Léa", "distance": 8.2, "sante": "a"], "ce qui est écrit reste, la distance se complète")
        // Une deuxième course du même jour, bien plus longue, est une autre séance.
        d.rangerSeances([course("a", 7, 47, km: 8.2), course("b", 17, 120, km: 21.1)], aujourdHui: auj)
        XCTAssertEqual(sports(d).count, 3)
    }

    func testLaMemeSortieDUneAutreSource() async {
        Regles.natives = true
        defer { Regles.natives = false }
        // Strava est débranché : il ne reste que la montre, pour la même sortie.
        let d = depot()
        d.rangerSeances([course("strava", 7, 49, km: 9.98)], aujourdHui: auj)
        d.rangerSeances([course("montre", 7, 50)], aujourdHui: auj)
        XCTAssertEqual(sports(d), [["type": "course", "time": 49, "intensite": 2, "distance": 9.98, "sante": "montre"]])
        XCTAssertEqual(d.rangerSeances([course("montre", 7, 50)], aujourdHui: auj), [])
        // Deux trajets pareils le même jour restent deux séances, même lus l'un après l'autre.
        let v = depot()
        v.rangerSeances([course("matin", 8, 30)], aujourdHui: auj)
        v.rangerSeances([course("matin", 8, 30), course("soir", 18, 31)], aujourdHui: auj)
        XCTAssertEqual(sports(v).map { $0["sante"] }, ["matin", "soir"])
    }

    func testUneSeanceSupprimeeNeRevientPas() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot()
        let lues = [course("a", 7, 47, km: 8.2), course("double", 7.1, 40)]
        d.rangerSeances(lues, aujourdHui: auj)
        let retiree = d.supprimerCardio(d.ouvrirCardio(jour: "2026-12-24", index: 0, aujourdHui: auj))
        XCTAssertEqual(sports(d), [])
        XCTAssertEqual(d.rangerSeances(lues, aujourdHui: auj), [], "ni elle, ni son double")
        d.annuler(retiree!)
        XCTAssertEqual(sports(d).count, 1)
        XCTAssertEqual(d.seancesRetirees, [:])
        d.rangerSeances(lues, aujourdHui: auj)
        XCTAssertEqual(sports(d).count, 1)
    }

    func testCeQuiNEstPasUneSeance() async {
        Regles.natives = true
        defer { Regles.natives = false }
        let d = depot()
        var marche = course("m", 8, 60)
        marche.type = "marche"
        var demain = course("d", 40, 30)
        demain.jour = "2026-12-26"
        d.rangerSeances([course("faux départ", 9, 2), marche, demain], aujourdHui: auj)
        XCTAssertEqual(sports(d), [])
        // Un trajet en voiture oublié : la durée seule. Un sport voisin garde son nom.
        d.rangerSeances([course("voiture", 9, 30, km: 40), Sante.Seance(id: "t", type: "foot", note: "Tennis", jour: "2026-12-24", debut: le24(15), minutes: 60, bpm: 110)], aujourdHui: auj)
        XCTAssertEqual(sports(d), [["type": "course", "time": 30, "intensite": 2, "sante": "voiture"], ["type": "foot", "time": 60, "intensite": 1, "note": "Tennis", "sante": "t"]])
    }
}

final class EtudesSanteTests: XCTestCase {
    func testChaqueEtudeAUnLienQuiSOuvre() {
        let etudes = EtudesSante.sections.flatMap(\.etudes)
        XCTAssertEqual(Set(etudes.map(\.lien)).count, etudes.count)
        for e in etudes {
            let u = URL(string: e.lien)
            XCTAssertEqual(u?.scheme, "https", e.sujet)
            XCTAssertFalse(e.usage.isEmpty || e.reference.isEmpty)
        }
    }

    /// Les images que leur licence ne laisse pas montrer telles quelles ne se montrent plus ; les autres restent.
    func testLesImagesSansDroitNeSeMontrentPlus() {
        func exemple(_ depot: String) -> Exercice { Exercice(id: Bibliotheque.photosBase.first { $0.value.contains { $0.contains(depot) } }!.key, nom: "Exemple") }
        XCTAssertFalse(Bibliotheque.media(exemple("/RepDB/")).photos.isEmpty, "l'appli web les montre")
        Regles.natives = true
        defer { Regles.natives = false }
        XCTAssertTrue(Bibliotheque.media(exemple("/free-exercise-db")).photos.isEmpty)
        XCTAssertTrue(Bibliotheque.media(exemple("/RepDB/")).photos.isEmpty)
        XCTAssertFalse(Bibliotheque.media(exemple("/workout-guide/")).photos.isEmpty)
    }
}

/// Sa part d'une recette, pesée ; ce qu'une photo de repas ne montre pas.
final class ReglesRecettesTests: XCTestCase {
    private let chili: JSONValeur = ["id": "chili", "nom": "Chili", "portions": 4, "ingredients": [
        ["nom": "Bœuf haché", "grammes": 500, "kcal100": 200, "p100": 20, "c100": 0, "f100": 13], ["nom": "Haricots rouges", "grammes": 500, "kcal100": 100, "p100": 8, "c100": 15, "f100": 1]]]

    func testSaPartAuPoids() {
        var f = ModeleRecettes.Fiche(recette: chili, repas: "dinner")
        XCTAssertEqual(f.portions, 1)
        XCTAssertEqual(f.bouton, "Ajouter une portion au dîner")
        f.auPoids = true
        XCTAssertNil(f.portions)
        XCTAssertEqual(f.bouton, "Ajouter ma part au dîner")
        XCTAssertEqual(f.macros.first?.valeur, "0")
        // Le plat a perdu de l'eau en cuisant : 800 g finis pour un kilo d'ingrédients. 200 g, c'est un quart.
        f.part = "200"
        f.plat = "800"
        XCTAssertEqual(f.portions, 1)
        XCTAssertEqual(f.macros.first?.valeur, "375")
        XCTAssertEqual(f.note, "Ta part : 25 % du plat, environ 1 portion.")
        XCTAssertEqual(f.bouton, "Ajouter 200\u{a0}g au dîner")
        f.part = "350,5"
        XCTAssertEqual(f.portions!, 1.7525, accuracy: 0.0001)
        XCTAssertEqual(Recettes.portion(chili, nb: f.portions)["kcal"].map { MathJS.arrondi(MathJS.nombre($0)) }, 657)
        f.part = "900"
        XCTAssertNil(f.portions)
        XCTAssertEqual(f.note, "Ta part pèse plus que le plat entier.")
    }

    func testLesOublisDUnePhoto() {
        var r = RepasDetecte()
        r.aliments = [("Saumon grillé", 150.0, 200.0), ("Sauce au beurre", 30, 300)].enumerated().map { i, x in
            var a = AlimentDetecte(nom: x.0, grammes: x.1, estime: x.1, marge: 0, calcul: "", nbEstimations: 1, fourchette: nil, kcal100: x.2, p100: 0, c100: 0, f100: 0)
            a.id = i
            return a
        }
        r.prochainId = 2
        XCTAssertEqual(r.oublis.map(\.nom), ["Huile d'olive", "Vinaigrette", "Pain", "Fromage"], "la sauce et le beurre sont déjà là")
        let huile = r.oublis[0], n = r.aliments.count
        XCTAssertEqual(huile.kcal, 90)
        r.ajouter(huile)
        XCTAssertEqual(r.aliments.count, n + 1)
        let a = r.aliments[n]
        XCTAssertEqual([a.grammes, a.kcal100, a.f100], [10, 900, 99.9])
        XCTAssertFalse(a.nouveau, "rien à créer dans la base")
        XCTAssertEqual(r.lignes[n].source, "CIQUAL (Anses)")
        XCTAssertFalse(r.oublis.contains(huile))
        // Chaque oubli a ses valeurs dans la table.
        XCTAssertEqual(OubliRepas.tous.map(\.kcal), [90, 75, 79, 74, 144, 101])
        XCTAssertEqual(Set(r.aliments.map(\.id)).count, r.aliments.count)
    }
}
