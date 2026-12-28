import XCTest
@testable import AskesisCoeur

/// La page Progrès (`Reperes`) : ce qu'elle dit dans chaque cas, ce qu'elle ne dit jamais, et qu'elle ne change pas d'avis tous les matins.
final class ReperesTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    static let auj = "2026-12-28"
    static func j(_ k: Int) -> String { Jours.decaler(auj, -k) }

    // MARK: Des comptes inventés

    struct Compte {
        var c = Coffre()
        init(taille: Double? = 178, age: Double? = 34, sexe: String = "m", vise: Double? = nil) {
            var p: [String: JSONValeur] = ["gender": .texte(sexe)]
            if let taille { p["height"] = .nombre(taille) }
            if let age { p["age"] = .nombre(age) }
            if let vise { p["poidsVise"] = .nombre(vise) }
            c.profil = p
        }
        mutating func jour(_ k: Int, _ f: (inout [String: JSONValeur]) -> Void) {
            var o = c.journees[ReperesTests.j(k)]?.objet ?? [:]
            f(&o)
            c.journees[ReperesTests.j(k)] = .objet(o)
        }
        mutating func pesee(_ k: Int, _ w: Double) { jour(k) { $0["weight"] = .nombre((w * 10).rounded() / 10) } }
        mutating func objectif(_ k: Int, _ g: String) { jour(k) { $0["goal"] = .texte(g) } }
        mutating func mange(_ k: Int, _ kcal: Double, p: Double = 120) {
            jour(k) { $0["meals"] = .objet(["lunch": .liste([.objet(["name": "Plat", "kcal": .nombre(kcal), "p": .nombre(p), "c": .nombre(150), "f": .nombre(60)])])]) }
        }
        mutating func pas(_ k: Int, _ n: Double) { jour(k) { $0["steps"] = .nombre(n) } }
        mutating func cardio(_ k: Int, _ minutes: Double, intensite: Double = 2) {
            jour(k) { $0["workouts"] = .liste(($0["workouts"]?.liste ?? []) + [.objet(["type": "course", "time": .nombre(minutes), "intensite": .nombre(intensite)])]) }
        }
        mutating func seance(_ k: Int, _ exos: [(String, Double, Double)]) {
            c.seances.append(.objet(["id": .texte("s\(k)-\(c.seances.count)"), "date": .texte(ReperesTests.j(k)), "programmeNom": "Test", "dureeMin": 60, "exercices": .liste(exos.map { e in
                .objet(["exerciceId": .texte(e.0), "series": .liste([.objet(["poids": .nombre(e.1), "reps": .nombre(e.2), "fait": .bool(true)])])])
            })]))
        }
    }

    /// Une vie ordinaire : une pesée tous les trois jours, des repas notés tous les jours.
    private func compte(jours n: Int = 90, de: Double = 80, parSemaine r: Double = -0.4, kcal: Double? = 1900, but: String = "seche", vise: Double? = 72, sexe: String = "m", taille: Double = 178,
                        age: Double = 34, dernierePesee: Int = 0) -> Compte {
        var x = Compte(taille: taille, age: age, sexe: sexe, vise: vise)
        for k in stride(from: n, through: 0, by: -1) {
            x.objectif(k, but)
            if k % 3 == 0 && k >= dernierePesee { x.pesee(k, de + r * Double(n - k) / 7) }
            if let kcal, k > 0 { x.mange(k, kcal + (k % 2 == 0 ? 80 : -80)) }
        }
        return x
    }

    private func page(_ x: Compte, le auj: String = ReperesTests.auj) -> Reperes {
        let c = Calculs(coffre: x.c, aujourdHui: auj)
        return c.reperes(c.seriesProgres(), carnet: Carnet(coffre: x.c))
    }
    private func net(_ t: String) -> String { t.replacingOccurrences(of: "\u{a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ") }
    private func dit(_ r: Reperes, _ s: Reperes.Sujet) -> String { let l = r.ligne(s); return net("\(l.mot) — \(l.phrase)") }

    // MARK: Quand il manque des valeurs

    func testUnCompteVideDitParQuoiCommencer() {
        let r = page(Compte())
        XCTAssertEqual([r.haut.titre, r.haut.sous, r.haut.cas.rawValue], ["Tout commence ici", "Ta première pesée te place sur le chemin.", "sansPesee"])
        XCTAssertEqual(r.lignes.map(\.sujet), [.poids, .repas, .force, .cardio])
        XCTAssertTrue(r.lignes.allSatisfy { $0.etat == .neutre && $0.place == nil }, "rien n'est jugé, rien n'est en rouge")
        XCTAssertEqual([r.conseil.titre, r.conseil.bouton], ["Commence par te peser", "Me peser"])
        XCTAssertEqual(r.conseil.action, .peser)
        XCTAssertEqual(net(page(Compte(vise: 72)).haut.titre), "Ton but : 72 kg")
    }

    func testLesPremiersJoursNeJugentPas() {
        var x = Compte(vise: 75)
        x.objectif(0, "seche"); x.pesee(0, 82); x.mange(0, 1800)
        var r = page(x)
        XCTAssertEqual([net(r.haut.titre), net(r.haut.sous)], ["Encore 7 kg à perdre", "Dans 28 jours, je te dirai quand tu y seras."])
        XCTAssertEqual([dit(r, .poids), dit(r, .repas)], ["À suivre — 82 kg : c'est ton départ", "C'est parti — Ton premier avis arrive bientôt"])
        // Dix jours, puis dix-huit : toujours pas de verdict, ni de date.
        r = page(compte(jours: 10))
        XCTAssertEqual(r.haut.cas, .neuf)
        XCTAssertEqual(r.ligne(.poids).etat, .neutre)
        r = page(compte(jours: 18))
        XCTAssertEqual(dit(r, .poids), "À confirmer — Environ 300 g de moins par semaine")
        XCTAssertNil(r.ligne(.poids).place)
        XCTAssertEqual(net(r.haut.sous), "Dans 10 jours, je te dirai quand tu y seras.")
        XCTAssertEqual(page(compte(jours: 30)).haut.cas, .route, "au bout de quatre semaines, elle se prononce")
    }

    func testUneVieillePeseeNeFaitPasSemblant() {
        var r = page(compte(dernierePesee: 20))
        XCTAssertEqual([r.haut.titre, net(r.haut.sous), net(r.haut.quand)], ["Ton poids a dû bouger", "Dernière pesée : 76,1 kg, le 7 décembre.", "le 7 déc."])
        XCTAssertEqual(dit(r, .poids), "À mettre à jour — Pas de pesée depuis 21 jours")
        XCTAssertEqual(r.conseil.action, .peser)
        r = page(compte(dernierePesee: 9))
        XCTAssertEqual([r.haut.cas.rawValue, net(r.haut.quand)], ["route", "le 19 déc."])
    }

    /// Une perte parfaitement régulière, une pesée par semaine : la date d'arrivée ne bouge pas d'un matin à l'autre. (Elle glissait du
    /// 22 février au 18 mars entre deux pesées.)
    func testLaDateNeGlissePasEntreDeuxPesees() {
        var x = Compte(vise: 72)
        for k in 0...120 { x.objectif(k, "seche") }
        for k in stride(from: 119, through: 7, by: -7) { x.pesee(k, 76 + 0.5 * Double(k) / 7) }
        let phrases = (0..<7).map { page(x, le: Self.j($0)).haut.sous }
        XCTAssertEqual(Set(phrases), ["À ce rythme, tu y es fin février."])
        // Le détail et le coach suivent le même rythme.
        XCTAssertEqual(Calculs(coffre: x.c, aujourdHui: Self.auj).lecturePoids().connu ?? 0, -0.5, accuracy: 0.05)
    }

    func testLesRepasAMoitieNotes() {
        var x = compte(kcal: nil)
        XCTAssertEqual(dit(page(x), .repas), "Pas noté — Note tes repas pour les voir ici")
        for k in 1...60 { x.mange(k, 700, p: 40) }
        XCTAssertEqual(dit(page(x), .repas), "Incomplet — Il manque des repas dans ton carnet")
        x = compte(kcal: nil)
        for k in [2, 9, 16] { x.mange(k, 1850) }
        XCTAssertEqual(dit(page(x), .repas), "À suivre — Encore 1 jour à noter pour un avis")
        XCTAssertEqual(page(x).conseil.action, .noter)
        x = compte(kcal: nil)
        for k in 12...60 { x.mange(k, 1850) }
        XCTAssertEqual(dit(page(x), .repas), "En pause — Rien de noté depuis 12 jours")
    }

    /// Neuf mille pas par jour et aucun repas noté : l'app disait « Aucun pas noté ».
    func testLesPasComptentSansLesRepas() {
        var x = compte(kcal: nil)
        for k in 0...90 { x.pas(k, 9000) }
        XCTAssertEqual(dit(page(x), .cardio), "Tu marches assez — 9 000 pas par jour, ça compte")
        // Un seul jour noté ne fait pas une moyenne.
        x = compte()
        x.pas(3, 12_000)
        XCTAssertEqual(page(x).ligne(.cardio).etat, .neutre)
        // Rien de fait : jamais en rouge, même le premier jour ou le lundi matin.
        XCTAssertEqual(dit(page(compte()), .cardio), "À commencer — Une marche de 30 min, ça compte")
    }

    // MARK: Quand une valeur n'a pas l'air vraie

    func testQuelquUnDAutreSurLaBalance() {
        var x = compte()
        for k in 0...2 { x.pesee(k, 95) }
        let r = page(x)
        XCTAssertEqual([r.haut.titre, net(r.haut.sous)], ["C'est bien toi ?", "95 kg sur la balance, 75 kg le 25 déc."])
        XCTAssertEqual(dit(r, .poids), "À vérifier — 20 kg de plus en 1 jour")
        XCTAssertEqual(r.conseil.action, .pesees)
        // Une semaine plus tard, le vrai poids est revenu : ces trois pesées ne comptent plus, le départ et le rythme sont ceux d'avant.
        x = compte()
        for k in 14...16 { x.pesee(k, 95) }
        for k in 0...13 { x.pesee(k, 75.3) }
        let apres = page(x)
        XCTAssertEqual([apres.haut.cas.rawValue, String(apres.haut.depart ?? 0)], ["route", "79.9"])
        XCTAssertEqual(apres.ligne(.poids).etat, .bien)
        // Un enfant monté dessus un matin, un zéro de trop : une seule pesée ne fait rien bouger.
        x = compte()
        x.pesee(2, 25)
        XCTAssertEqual(page(x).haut.titre, page(compte()).haut.titre)
        x = compte()
        x.pesee(0, 95)
        XCTAssertEqual(page(x).haut.cas, .route)
        XCTAssertEqual(page(x).conseil.titre, "Cette pesée m'étonne")
    }

    func testUneFauteDeFrappeNeFaussePasLeReste() {
        var x = compte()
        x.mange(5, 25_000)
        var r = page(x)
        XCTAssertEqual([r.conseil.titre, net(r.conseil.sous)], ["Un repas m'étonne", "25 000 kcal le 23 déc."])
        XCTAssertEqual(r.conseil.action, .jour("2026-12-23"))
        XCTAssertEqual(r.ligne(.repas).etat, .bien, "le reste du mois va bien")
        // 600 kg au lieu de 60.
        x = compte()
        for k in stride(from: 58, through: 2, by: -7) { x.seance(k, [("e1", 60, 8)]) }
        x.seance(1, [("e1", 600, 8)])
        r = page(x)
        XCTAssertEqual([r.conseil.titre, net(r.conseil.sous)], ["Une charge m'étonne", "600 kg × 8"])
        XCTAssertEqual(r.conseil.action, .seancePassee(9))
        XCTAssertEqual(dit(r, .force), "Ça tient — Tu soulèves autant qu'avant")
        // 10 000 minutes de course en un jour.
        x = compte()
        x.cardio(2, 10_000)
        r = page(x)
        XCTAssertEqual(r.conseil.titre, "Une séance m'étonne")
        XCTAssertLessThan(Calculs(coffre: x.c, aujourdHui: Self.auj).semaineCardio, 200)
    }

    func testUnPoidsViseImpossibleNEnEstPasUn() {
        for v in [1.0, 700] {
            let r = page(compte(vise: v))
            XCTAssertEqual(r.haut.cas, .sansBut)
            XCTAssertEqual(r.conseil.action, .but)
        }
    }

    // MARK: La balance est le juge

    func testChaqueRythmeASonMot() {
        XCTAssertEqual(dit(page(compte()), .poids), "Bon rythme — Tu perds 400 g par semaine")
        XCTAssertEqual(net(page(compte()).haut.sous), "À ce rythme, tu y es à la mi-février.")
        // Prendre du poids en sèche s'affichait en vert, « rythme durable ».
        var r = page(compte(parSemaine: 0.5))
        XCTAssertEqual(dit(r, .poids), "Ça monte — Tu prends 500 g par semaine")
        XCTAssertEqual([r.haut.cas.rawValue, net(r.haut.sous)], ["eloigne", "Mais tu prends 500 g par semaine."])
        XCTAssertEqual(dit(page(compte(de: 76, parSemaine: 0)), .poids), "Ça stagne — Ton poids ne bouge presque plus")
        r = page(compte(de: 95, parSemaine: -1.3))
        XCTAssertEqual(dit(r, .poids), "Trop vite — Tu perds 1,3 kg par semaine")
        XCTAssertEqual(r.haut.sous, "Tu vas un peu trop vite pour tes muscles.")
        r = page(compte(de: 70, parSemaine: 0.22, kcal: 2500, but: "masse", vise: 76))
        XCTAssertEqual([net(r.haut.titre), dit(r, .poids)], ["Encore 3,2 kg à prendre", "Bon rythme — Tu prends 200 g par semaine"])
        r = page(compte(de: 80, parSemaine: 0, but: "maintien", vise: nil))
        XCTAssertEqual([r.haut.titre, net(r.haut.sous), dit(r, .poids)], ["Ton poids tient bon", "80 kg, stable depuis un mois.", "Stable — Ton poids tient bon"])
        XCTAssertTrue(r.haut.cas.plateau)
        // Très loin du but : ce qui est fait, pas une date dans deux ans.
        r = page(compte(de: 105, vise: 72))
        XCTAssertEqual([net(r.haut.titre), net(r.haut.sous)], ["Encore 28 kg à perdre", "Déjà 5,1 kg de moins : continue comme ça."])
    }

    /// Le poids descend au bon rythme avec 300 kcal de moins que prévu : les repas vont bien. (La page disait « bon rythme » et « mange
    /// plus » en même temps.)
    func testLeCarnetNeContreditPasLaBalance() {
        let x = compte(kcal: 1200), c = Calculs(coffre: x.c, aujourdHui: Self.auj), s = c.seriesProgres(), notes = s.repasNotes(LectureProgres(c, s, Carnet(coffre: x.c)).jours(.jours30))
        XCTAssertEqual(notes.vise - notes.mange, 300, accuracy: 60)
        let r = page(x)
        XCTAssertEqual(r.ligne(.poids).etat, .bien)
        XCTAssertEqual(dit(r, .repas), "Ça marche — Ne change rien, ton poids suit")
        XCTAssertNotEqual(r.conseil.titre, "Mange un peu plus")
        // Il prend du poids et note moins que son objectif : le carnet a des oublis.
        XCTAssertEqual(dit(page(compte(parSemaine: 0.5, kcal: 1250)), .repas), "À vérifier — Il manque des choses dans ton carnet")
    }

    func testLeButAtteintDepasseOuContraire() {
        var r = page(compte(de: 77, parSemaine: -0.39))
        XCTAssertEqual([r.haut.titre, net(r.haut.sous), String(r.haut.avance ?? 0)], ["Tu y es !", "72 kg : à toi de les garder.", "1.0"])
        XCTAssertEqual([dit(r, .poids), r.conseil.titre], ["But atteint — Maintenant, garde ce poids", "Passe en maintien"])
        // Dépassé dans le bon sens : l'app disait « Attention, tu t'éloignes ».
        r = page(compte(vise: 76))
        XCTAssertEqual([r.haut.titre, net(r.haut.sous), String(r.haut.depart ?? 0)], ["Tu y es !", "Tu visais 76 kg, tu es à 74,9 kg.", "79.9"])
        // Atteint, puis un kilo repris : c'est toujours le même chemin, presque au bout.
        var x = compte(jours: 200, de: 80, parSemaine: 0, vise: 72)
        for k in stride(from: 198, through: 0, by: -3) { x.pesee(k, k > 98 ? 80 - Double(198 - k) * 0.082 : k > 60 ? 71.8 : 71.8 + Double(60 - k) * 0.03) }
        r = page(x)
        XCTAssertEqual(r.haut.cas, .eloigne)
        XCTAssertGreaterThan(r.haut.avance ?? 0, 0.7)
        r = page(compte(vise: 90))
        XCTAssertEqual([r.haut.titre, r.haut.sous], ["Ton but ne colle pas", "Tu es en sèche, mais tu vises plus lourd."])
        XCTAssertEqual(r.conseil.action, .objectif)
        r = page(compte(parSemaine: 0, but: "maintien"))
        XCTAssertEqual([net(r.haut.titre), r.haut.sous], ["Encore 8 kg à perdre", "Mais en maintien, ton poids ne bouge pas."])
    }

    /// Trop mince, ou pas encore 18 ans : la page ne pousse jamais à maigrir. (L'app donnait la date d'arrivée.)
    func testOnNePoussePasAMaigrirQuandCestDeconseille() {
        var r = page(compte(de: 52, parSemaine: -0.3, vise: 45, sexe: "f", taille: 165))
        XCTAssertEqual([r.haut.titre, net(r.haut.sous)], ["Tu es déjà mince", "48,1 kg pour 1,65 m : ne descends pas plus."])
        XCTAssertEqual(dit(r, .poids), "Attention — Tu perds 300 g par semaine")
        XCTAssertEqual(r.conseil.titre, "Passe en maintien")
        r = page(compte(de: 70, vise: 60, age: 16))
        XCTAssertEqual([r.haut.titre, r.haut.sous], ["Tu grandis encore", "Avant 18 ans, on ne cherche pas à maigrir."])
        r = page(compte(de: 65, parSemaine: 0.25, but: "masse", vise: 75, age: 16))
        XCTAssertEqual(net(r.haut.titre), "Encore 6,8 kg à prendre", "prendre du poids, lui, reste un but")
    }

    // MARK: La force

    func testLaForceSeCompareAUnMoisDAvant() {
        func force(_ charges: [(Int, Double)]) -> String {
            var x = compte()
            for (k, c) in charges { x.seance(k, [("e1", c, 8)]) }
            return dit(page(x), .force)
        }
        XCTAssertEqual(force([]), "À commencer — Ta première séance t'attend")
        XCTAssertEqual(force([(1, 60)]), "À suivre — Première séance faite, bravo")
        XCTAssertEqual(force([(20, 60), (12, 62.5), (3, 65)]), "Ça monte — Tu soulèves 8 % de plus qu'au début")
        XCTAssertEqual(force(toutesLesSemaines(depuis: 80, jusque: 3, 60, plus: 0.6)), "Ça monte — Tu soulèves 4 % de plus qu'avant")
        XCTAssertEqual(force(toutesLesSemaines(depuis: 80, jusque: 3, 70, plus: -1.2)), "Ça baisse — Tu soulèves 7 % de moins qu'avant")
        // Une semaine légère n'est pas une perte de force (−40 % sur 7 jours, disait l'app) ; ni une reprise.
        XCTAssertEqual(force(toutesLesSemaines(depuis: 58, jusque: 9, 80) + [(2, 48)]), "Ça tient — Tu soulèves autant qu'avant")
        XCTAssertEqual(force([(80, 70), (73, 70), (66, 70), (59, 70), (10, 60), (3, 62.5)]), "Reprise — Tu reprends : ça va revenir")
        XCTAssertEqual(force([(60, 60), (40, 62), (25, 62)]), "En pause — Pas de séance depuis 25 jours")
        XCTAssertEqual(force(toutesLesSemaines(depuis: 58, jusque: 2, 0)), "Pas notée — Note tes charges pour la voir")
    }
    /// Une séance par semaine, la charge qui monte ou descend d'autant à chaque fois.
    private func toutesLesSemaines(depuis: Int, jusque: Int, _ charge: Double, plus: Double = 0) -> [(Int, Double)] {
        var l: [(Int, Double)] = []
        for k in stride(from: depuis, through: jusque, by: -7) { l.append((k, charge + Double(l.count) * plus)) }
        return l
    }

    // MARK: Au hasard

    struct Hasard {
        var etat: UInt64
        mutating func u() -> Double { etat = etat &* 6364136223846793005 &+ 1442695040888963407; return Double(etat >> 11) / Double(1 << 53) }
        mutating func n(_ ecart: Double) -> Double { (-2 * Foundation.log(Swift.max(u(), 1e-12))).squareRoot() * Foundation.cos(2 * .pi * u()) * ecart }
        mutating func un<T>(_ l: [T]) -> T { l[Swift.min(l.count - 1, Int(u() * Double(l.count)))] }
        mutating func pile(_ p: Double) -> Bool { u() < p }
        /// Une valeur qui n'a rien à faire là.
        mutating func sale() -> JSONValeur {
            un([.nul, .texte(""), .texte("abc"), .texte("74,9"), .nombre(-5), .nombre(0), .nombre(1e9), .nombre(1e300), .nombre(.nan), .nombre(.infinity), .bool(true), .liste([]), .liste([.nombre(3)]), .objet([:])])
        }
    }

    /// Une personne qui se pèse, mange, s'entraîne et bouge plus ou moins régulièrement, avec des trous et, si on veut, des valeurs abîmées.
    static func vie(_ graine: UInt64, jours n: Int, salete: Double = 0) -> Compte {
        var h = Hasard(etat: graine &* 104729 &+ 7)
        let but = h.un(["seche", "seche", "seche", "masse", "maintien", "recomposition"]), femme = h.pile(0.5)
        let taille = (femme ? 164 : 178) + h.n(6), imc = h.un([18, 20, 22, 24, 26, 28, 31, 35]) + h.n(1), w0 = imc * taille * taille / 10_000
        var r = (but == "seche" ? -h.un([0.1, 0.3, 0.5, 0.7, 0.9, 1.3]) : but == "masse" ? h.un([0.0, 0.2, 0.35, 0.6]) : h.un([0, 0, 0.1, -0.1, 0.3])) / 100 * w0 / 7
        if h.pile(0.15) { r = -r }
        let vise: Double? = h.pile(0.8) ? (w0 * h.un([0.8, 0.9, 0.94, 0.97, 1, 1.03, 1.06])).rounded() : nil
        var x = Compte(taille: h.pile(0.95) ? taille.rounded() : nil, age: h.pile(0.08) ? 16 : (20 + h.u() * 45).rounded(), sexe: femme ? "f" : "m", vise: vise)
        let pp = h.un([1.0, 0.9, 0.4, 0.15, 0.03, 0]), pr = h.un([1.0, 0.9, 0.5, 0.1, 0]), ps = h.un([0.0, 0.15, 0.4]), pc = h.un([0.0, 0.1, 0.3]), marche = 3000 + h.u() * 9000, ppas = h.un([0.0, 1.0])
        var eau = 0.0, w = w0, charge = 40 + h.u() * 60, trou = 0
        for k in stride(from: n, through: 0, by: -1) {
            x.objectif(k, but)
            if h.pile(1.0 / 70) { trou = Int(h.u() * 40) }
            if h.pile(1.0 / 60) { r *= h.un([0.0, 0.6, 1.0, 1.3, -0.4]) }
            w += r
            eau = eau * 0.7 + h.n(0.42)
            if trou > 0 { trou -= 1; continue }
            if h.pile(pp) { x.pesee(k, h.pile(0.01) ? w * 0.4 : w + eau + h.n(0.15)) }
            if h.pile(pr) { x.mange(k, Swift.max(200, w0 * 32 + r * 7700 + h.n(300) - (h.pile(0.2) ? 900 : 0)).rounded()) }
            if h.pile(ppas) { x.pas(k, Swift.max(0, marche + h.n(2500)).rounded()) }
            if h.pile(pc) { x.cardio(k, (10 + h.u() * 60).rounded(), intensite: h.un([1, 2, 3])) }
            if h.pile(ps) { charge += 0.12 + h.n(0.4); x.seance(k, [(h.un(["e1", "e4", "inconnu"]), charge.rounded(), 8), ("e39", (charge * 1.3).rounded(), 8)]) }
            if h.pile(salete) { let cle = h.un(["weight", "steps", "goal", "meals", "workouts"]), v = h.sale(); x.jour(k) { $0[cle] = v } }
            if h.pile(salete / 2) { x.c.journees[j(k)] = h.sale() }
        }
        if h.pile(salete * 8) { x.c.profil[h.un(["height", "age", "weight", "poidsVise", "gender", "mesures"])] = h.sale() }
        if h.pile(salete * 8), !x.c.seances.isEmpty {
            var o = x.c.seances[0].objet ?? [:]
            o[h.un(["date", "exercices", "id"])] = h.sale()
            x.c.seances[0] = .objet(o)
            x.c.seances.append(h.sale())
        }
        return x
    }

    /// Ce que la page ne doit jamais faire.
    private func defauts(_ r: Reperes, _ c: Calculs) -> [String] {
        var d: [String] = []
        let textes = ([r.haut.titre, r.haut.sous, r.haut.quand, r.conseil.titre, r.conseil.sous, r.conseil.bouton] + r.lignes.flatMap { [$0.mot, $0.phrase] }).map(net)
        for t in textes { for i in ["NaN", "inf ", "nil", "Optional", "Invalid", "  ", "--", "−"] where t.contains(i) { d.append("« \(i) » : \(t)") } }
        for t in textes where t.range(of: #"(^| )(0|1) (jours|séances)"#, options: .regularExpression) != nil { d.append("accord : \(t)") }
        // Ce qui tient sur une ligne, avec la vraie police (mesuré dans `Dessins/progres/mesurer.js`).
        func court(_ t: String, _ n: Int) { if t.count > n { d.append("trop long : \(t)") } }
        court(r.haut.titre, 23); court(r.haut.sous, 54); court(r.conseil.titre, 25); court(r.conseil.sous, 32)
        for l in r.lignes {
            court(l.phrase, 38); court(l.mot, 16)
            if l.mot.isEmpty || l.phrase.isEmpty { d.append("ligne vide : \(l.sujet)") }
            if (l.place == nil) != (l.etat == .neutre) { d.append("un rond sans avis, ou l'inverse : \(l.sujet) \(l.mot)") }
            // Bien, le rond laisse voir la bande de l'idéal des deux côtés.
            if let p = l.place, l.etat == .bien, p < l.ideal.lowerBound + 0.049 || p > l.ideal.upperBound - 0.049 { d.append("le rond au bord de l'idéal : \(l.sujet) \(p)") }
            if let p = l.place { if !(p > 0.02 && p < 0.99) || l.ideal.contains(p) != (l.etat == .bien) { d.append("le rond et le mot ne disent pas pareil : \(l.sujet) \(l.mot) \(p)") } }
        }
        if let a = r.haut.avance, !(a >= 0 && a <= 1) { d.append("hors du chemin : \(a)") }
        let poids = r.ligne(.poids), repas = r.ligne(.repas), tout = textes.joined(separator: " | ")
        if poids.etat == .bien && (repas.etat == .loin || repas.etat == .presque) { d.append("poids bon, repas à changer") }
        let moins = tout.contains("de trop") || tout.contains("Allège"), plus = repas.phrase.contains("Il te manque") || tout.contains("Mange un peu plus")
        if (poids.mot == "Trop vite" || poids.mot == "Ça descend" || poids.mot == "Attention") && moins { d.append("il perd, et on lui dit de manger moins : \(tout)") }
        if poids.mot == "Ça monte" && plus { d.append("il prend, et on lui dit de manger plus : \(tout)") }
        if c.perteDeconseillee(c.lecturePoids().actuel) && (r.haut.titre.contains("à perdre") || moins) { d.append("pousse à maigrir : \(tout)") }
        if r.haut.sous.hasPrefix("À ce rythme") && (r.haut.cas != .route || poids.mot == "Ça monte" && r.haut.titre.contains("perdre")) { d.append("une date alors que ça n'avance pas") }
        if r.conseil.titre == "Continue comme ça" && r.lignes.contains(where: { $0.etat == .loin }) { d.append("« Continue » avec une ligne en rouge") }
        if r.haut.titre.hasPrefix("Encore"), let a = r.haut.actuel, let b = r.haut.but, Mots.ecart(b - a) != String(r.haut.titre.dropFirst(7).prefix { $0 != "à" }.dropLast()) {
            d.append("le reste ne tombe pas juste : \(r.haut.titre), \(a) → \(b)")
        }
        return d
    }

    private func passer(_ graines: Range<UInt64>, salete: Double) {
        var cas = Set<String>()
        for g in graines {
            let x = Self.vie(g, jours: [0, 3, 12, 25, 45, 100, 200][Int(g % 7)], salete: salete), c = Calculs(coffre: x.c, aujourdHui: Self.auj)
            let r = c.reperes(c.seriesProgres(), carnet: Carnet(coffre: x.c))
            cas.insert(r.haut.cas.rawValue)
            for d in defauts(r, c) { XCTFail("compte \(g) : \(d)") }
        }
        XCTAssertGreaterThan(cas.count, 9, "presque tous les cas se sont présentés : \(cas.sorted())")
    }
    func testDesCentainesDeComptesSansContradiction() { passer(0..<260, salete: 0) }
    func testDesComptesAbimesNonPlus() { passer(5000..<5260, salete: 0.05) }

    /// Trente matins de suite : la page ne dit pas blanc un jour et noir le lendemain.
    func testLaPageNeChangePasDAvisTousLesMatins() {
        var bascules = 0, allersRetours = 0, vies = 0
        for g in UInt64(100)..<114 {
            let x = Self.vie(g, jours: 130)
            var avant: [String]?, encoreAvant: [String]?
            vies += 1
            for recul in stride(from: 29, through: 0, by: -1) {
                let auj = Self.j(recul)
                var y = x
                y.c.journees = x.c.journees.filter { $0.key <= auj }
                y.c.seances = x.c.seances.filter { ($0["date"]?.texte ?? "") <= auj }
                let r = page(y, le: auj), ici = [r.haut.cas.rawValue] + r.lignes.map(\.mot)
                for i in ici.indices where avant != nil && avant![i] != ici[i] {
                    bascules += 1
                    if encoreAvant?[i] == ici[i] { allersRetours += 1 }
                }
                encoreAvant = avant
                avant = ici
            }
        }
        XCTAssertLessThan(Double(bascules) / Double(vies), 9, "cinq avis, trente jours : moins de deux changements chacun")
        XCTAssertLessThan(Double(allersRetours) / Double(vies), 1.2)
    }

    /// Le verdict sur le poids, face au vrai rythme (connu dans la simulation) : jamais le contraire de la vérité.
    func testLeVerdictSuitLeVraiRythme() {
        func classe(_ x: Double) -> Int { x < -1 ? 0 : x <= -0.2 ? 1 : x < 0.2 ? 2 : 3 }
        var justes = 0, total = 0
        for g in UInt64(0)..<120 {
            var h = Hasard(etat: g &* 31337 &+ 3)
            let w0 = 60 + h.u() * 40, r = -h.un([0.0, 0.1, 0.3, 0.5, 0.7, 0.9, 1.3, -0.3]) / 100 * w0, tous = h.un([1, 1, 3, 7]), n = 120, cycle = h.pile(0.5) ? 0.6 : 0, phase = h.u() * 28
            var eau = 0.0, pesees: [(jour: String, poids: Double)] = []
            for i in 0...n {
                eau = eau * 0.7 + h.n(0.42)
                if tous == 1 ? h.pile(0.9) : i % tous == Int(g % UInt64(tous)) { pesees.append((Self.j(n - i), w0 + r / 7 * Double(i) + eau + cycle * sin(2 * .pi * (Double(i) + phase) / 28) + h.n(0.15))) }
            }
            guard let l = LecturePoids(pesees: pesees, aujourdHui: Self.auj).connu else { continue }
            let fin = w0 + r / 7 * Double(n), vraie = classe(r / fin * 100), dite = classe(l / fin * 100)
            XCTAssertLessThanOrEqual(abs(vraie - dite), 1, "graine \(g) : \(r) lu \(l)")
            total += 1
            if vraie == dite { justes += 1 }
        }
        XCTAssertGreaterThan(Double(justes) / Double(total), 0.8, "\(justes) sur \(total)")
    }
}

private extension Calculs {
    /// Les minutes de cardio par semaine que lit la page.
    var semaineCardio: Double { LectureProgres(self, seriesProgres(), Carnet(programmes: programmes, historique: seances, profil: profil, biblio: Bibliotheque())).cardio().minutes }
}
