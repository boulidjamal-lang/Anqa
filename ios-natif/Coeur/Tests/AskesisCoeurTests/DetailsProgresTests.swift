import XCTest
@testable import AskesisCoeur

/// Le détail de chaque ligne de Progrès, sur toutes les périodes, et ce qu'il dessine : il dit la même chose que la page, rien ne se
/// chevauche, rien ne sort du cadre.
final class DetailsProgresTests: XCTestCase {
    override func setUp() { super.setUp(); Regles.natives = true }
    override func tearDown() { Regles.natives = false; super.tearDown() }

    private typealias Compte = ReperesTests.Compte
    private let auj = ReperesTests.auj
    private static let periodes: [PeriodeProgres] = PeriodeProgres.proposees + [.perso(debut: 200, fin: 260), .perso(debut: 364, fin: 364), .perso(debut: 330, fin: 336)]
    /// La largeur d'un texte, un peu plus large que la vraie police (« 104,5 kg » : 4,2 fois sa taille).
    private static let mesure: Dessin.Mesure = { t, taille, noir in Double(t.count) * taille * 0.55 }

    private func lecture(_ x: Compte, le auj: String? = nil) -> LectureProgres {
        let c = Calculs(coffre: x.c, aujourdHui: auj ?? self.auj)
        return LectureProgres(c, c.seriesProgres(), Carnet(coffre: x.c))
    }
    private func net(_ t: String) -> String { t.replacingOccurrences(of: "\u{a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ").replacingOccurrences(of: "\n", with: " / ") }

    /// Trois mois ordinaires : pesée tous les deux jours, repas notés, trois séances par semaine.
    private func compte(kcal: Double = 1600, vise: Double? = 72, rythme: Double = -0.35) -> Compte {
        var x = Compte(vise: vise)
        for k in stride(from: 100, through: 0, by: -1) {
            x.objectif(k, "seche")
            if k % 2 == 0 { x.pesee(k, 79 + rythme * Double(100 - k) / 7) }
            if k > 0, k % 5 != 0 { x.mange(k, kcal + (k % 2 == 0 ? 40 : -40)) }
            if k % 3 == 0 { x.jour(k) { $0["eauMl"] = 2000 } }
            if k % 7 == 2 { x.cardio(k, 60) }
            if [0, 2, 4].contains(k % 7) {
                let c = Double(100 - k) / 100
                x.seance(k, [("e1", (55 + 6 * c).rounded(), 12), ("e24", (45 + 5 * c).rounded(), 12), ("e42", 33, 10)])
            }
        }
        return x
    }

    func testSurTrenteJoursLeDetailDitCommeLaPage() {
        for g in UInt64(0)..<120 {
            let x = ReperesTests.vie(g, jours: [3, 25, 60, 130][Int(g % 4)], salete: g % 3 == 0 ? 0.04 : 0), l = lecture(x), page = l.page()
            func plat(_ t: String) -> String { t.replacingOccurrences(of: "\n", with: " ") }
            XCTAssertEqual(plat(l.detailPoids(.jours30).titre), page.ligne(.poids).titre)
            XCTAssertEqual(plat(l.detailRepas(.jours30).titre), page.ligne(.repas).titre)
            XCTAssertEqual(plat(l.detailForce(.jours30).titre), page.ligne(.force).titre)
            XCTAssertEqual(plat(l.detailCardio(.jours30).titre), page.ligne(.cardio).titre)
        }
    }

    func testLeDetailDuPoids() throws {
        let l = lecture(compte())
        let d = l.detailPoids(.jours30)
        XCTAssertEqual([net(d.titre), d.sous, net(d.evolution)], ["Tu perds 350 g / par semaine", "**C'est un bon rythme** pour garder tes muscles.", "**1,5 kg de moins** en 30 jours."])
        XCTAssertEqual([net(d.but), d.pesees, d.gras, d.taille], ["72 kg", "15 ce mois-ci", "", ""])
        let c = try XCTUnwrap(d.courbe)
        XCTAssertEqual(c.jours, 30)
        XCTAssertEqual(c.projection?.dans, l.b.arrivee()?.dans, "la courbe et la page disent le même jour")
        XCTAssertEqual(net(c.pesees[0].bulle), "lun. 30 nov. : 75,4 kg")
        // Une semaine : la courbe seule. Une période passée : ce qui a changé, sans parler d'aujourd'hui.
        XCTAssertNil(l.detailPoids(.jours7).courbe?.projection)
        let avant = l.detailPoids(.perso(debut: 280, fin: 320))
        XCTAssertEqual([net(avant.titre), net(avant.sous)], ["2 kg de moins / sur la période", "Du **5 oct.** au **14 nov.**."])
        XCTAssertNil(avant.courbe?.projection)
        // Rien de noté.
        let vide = lecture(Compte()).detailPoids(.jours30)
        XCTAssertNil(vide.courbe)
        XCTAssertEqual([net(vide.titre), vide.vide ?? ""], ["Une pesée par / semaine suffit", "Ta courbe commence à ta première pesée."])
    }

    func testLeDetailDesRepas() {
        let d = lecture(compte()).detailRepas(.jours30)
        XCTAssertEqual(d.batons.batons.count, 30)
        XCTAssertEqual(d.batons.batons.filter(\.bien).count, 20)
        XCTAssertEqual(net(d.compte), "**20 jours réussis** sur les 24 que tu as notés.")
        XCTAssertEqual(net(d.batons.batons[25].bulle), "jeu. 24 déc. : 1 640 kcal")
        XCTAssertEqual(net(d.batons.batons[29].bulle), "lun. 28 déc. : rien de noté")
        // Trois mois : une semaine par bâton ; un an : un mois.
        XCTAssertEqual(lecture(compte()).detailRepas(.mois3).batons.batons.count, 13)
        XCTAssertEqual(net(lecture(compte()).detailRepas(.mois3).batons.batons[12].bulle), "du 22 au 28 déc. : 1 608 kcal par jour")
        XCTAssertEqual(lecture(compte()).detailRepas(.an).batons.batons.count, 13)
        // Un bâton vert arrive dans la bande, un autre non : la couleur et la hauteur disent pareil.
        for g in UInt64(0)..<16 {
            for p in Self.periodes {
                let b = lecture(ReperesTests.vie(g, jours: 120)).detailRepas(p).batons
                for x in b.batons where x.compte { XCTAssertEqual(x.bien, b.ideal!.contains(x.part!), "\(g) \(p) \(x)") }
            }
        }
    }

    func testLesProteinesEtLEau() {
        func dit(_ l: Reperes.Ligne) -> String { net("\(l.mot) — \(l.phrase)") }
        var x = Compte()
        for k in 0..<30 { x.objectif(k, "seche"); x.pesee(k, 75); x.mange(k, 1600, p: 112); x.jour(k) { $0["eauMl"] = 1900 } }
        var d = lecture(x).detailRepas(.jours30)
        XCTAssertEqual(dit(d.proteines), "Presque — 8 g de plus par jour et c'est bon")
        XCTAssertEqual(d.proteines.sujet, .proteines)
        XCTAssertTrue(dit(d.eau).hasPrefix("Presque — ") && dit(d.eau).hasSuffix("de plus et c'est bon"), dit(d.eau))
        // 119,6 g pour 120 : c'est bon, pas « vise au moins 120 ».
        x = Compte()
        for k in 0..<30 { x.objectif(k, "seche"); x.pesee(k, 75); x.mange(k, 1600, p: 119.6) }
        d = lecture(x).detailRepas(.jours30)
        XCTAssertEqual(dit(d.proteines), "Assez — 120 g par jour : c'est ce qu'il faut")
        XCTAssertEqual(dit(d.eau), "Pas notée — Note ton eau pour la suivre ici")
        XCTAssertNil(d.eau.place)
        // Sa tuile, parmi tous les chiffres : pas « 0 L » sur un objectif de 0.
        let tuile = lecture(x).s.repas(.jours30, journees: x.c.journees).cles.first { $0.titre == "Eau / jour" }
        XCTAssertEqual(tuile.map { [$0.valeur, $0.sous] }, ["—", "Pas notée"])
        XCTAssertEqual(tuile?.ton, .neutre)
    }

    func testLeDetailDeLaForce() {
        let d = lecture(compte()).detailForce(.jours30)
        XCTAssertEqual([net(d.titre), net(d.sous)], ["Tu es plus fort / qu'il y a un mois", "**13 séances**, et 2 charges sur 3 ont monté."])
        XCTAssertEqual(d.leves.map { net("\($0.nom) \($0.avant) \($0.maintenant) \($0.suite)") }, ["Développé couché avec barre 59 61 kg × 12", "Rowing barre buste penché 49 50 kg × 12", "Élévation latérale avec haltères  33 kg × 10"])
        XCTAssertTrue(d.leves.allSatisfy { !$0.nouveau && $0.partAvant <= $0.part && $0.part <= 1 })
        XCTAssertEqual([d.records, d.seances], ["2 ce mois-ci", "13 ce mois-ci"])
        // Une semaine ne juge pas la force ; trois mois la comparent à il y a trois mois.
        XCTAssertEqual(net(lecture(compte()).detailForce(.jours7).titre), "3 séances / en 7 jours")
        XCTAssertEqual(net(lecture(compte()).detailForce(.mois3).titre), "Tu es plus fort / qu'il y a 3 mois")
        // Plus de répétitions avec moins lourd : les deux s'écrivent, la charge seule dirait le contraire.
        var x = Compte(sexe: "f")
        for k in [50, 45, 40, 35] { x.seance(k, [("e1", 60, 5)]) }
        for k in [20, 12] { x.seance(k, [("e1", 57.5, 10)]) }
        x.seance(3, [("e1", 57.5, 10), ("e39", 80, 8)])
        let f = lecture(x).detailForce(.jours30)
        XCTAssertEqual(net("\(f.leves[0].avant) \(f.leves[0].maintenant) \(f.leves[0].suite)"), "60 × 5 57,5 kg × 10")
        XCTAssertEqual(net(f.titre), "Tu es plus forte / qu'il y a un mois")
        XCTAssertTrue(f.leves[1].nouveau)
    }

    /// « Tes records » s'ouvre sur ceux que la ligne a comptés.
    func testLesRecords() {
        var x = Compte(vise: nil)
        x.seance(40, [("e1", 60, 8), ("e42", 20, 12)])
        x.seance(20, [("e1", 62, 8), ("e42", 20, 12)])
        x.seance(10, [("e1", 65, 8), ("e24", 50, 10)])
        x.seance(5, [("e1", 65, 8), ("e42", 18, 12)])
        func dit(_ d: DetailForce) -> [String] { d.palmares.map { net("\($0.battu ? "battu " : "")\($0.id) \($0.serie), \($0.quand)") } }
        let d = lecture(x).detailForce(.jours30)
        // Battu deux fois, compté une ; à série égale, la première date reste ; la première fois d'un exercice n'est pas un record.
        XCTAssertEqual(dit(d), ["battu e1 65 kg × 8, ven. 18 déc.", "e42 20 kg × 12, mer. 18 nov.", "e24 50 kg × 10, ven. 18 déc."])
        XCTAssertEqual([d.records, d.titreBattus], ["1 ce mois-ci", "Battus ce mois-ci"])
        // Une faute de frappe n'est pas un record.
        x.seance(2, [("e1", 650, 8)])
        XCTAssertEqual(dit(lecture(x).detailForce(.jours30)).first, "battu e1 65 kg × 8, ven. 18 déc.")
        // Depuis le début : les meilleures séries, rien à battre. Une période passée s'arrête à sa fin.
        XCTAssertTrue(lecture(x).detailForce(.tout).palmares.allSatisfy { !$0.battu })
        XCTAssertEqual(lecture(x).detailForce(.tout).records, "")
        XCTAssertEqual(dit(lecture(x).detailForce(.perso(debut: 334, fin: 349))).first, "battu e1 62 kg × 8, mar. 8 déc.")
        XCTAssertTrue(lecture(Compte()).detailForce(.jours30).palmares.isEmpty)
        // Deux fois le même exercice dans une séance : le meilleur des deux, une fois.
        var y = Compte(vise: nil)
        y.seance(9, [("e1", 60, 8)])
        y.seance(3, [("e1", 70, 8), ("e24", 40, 8), ("e1", 65, 8)])
        XCTAssertEqual(dit(lecture(y).detailForce(.jours7)), ["battu e1 70 kg × 8, ven. 25 déc.", "e24 40 kg × 8, ven. 25 déc."])
    }

    /// Cinq ans de séances : le détail de la force se lit d'un coup, à chaque série cochée.
    func testLaForceSeLitVite() {
        var x = Compte(vise: nil)
        for k in stride(from: 1800, through: 1, by: -3) { x.seance(k, (0..<8).map { ("e\(20 + ($0 + k) % 40)", 40 + Double((1800 - k) % 50), 10) }) }
        let l = lecture(x), debut = Date()
        XCTAssertEqual(l.detailForce(.tout).palmares.count, 40)
        XCTAssertLessThan(Date().timeIntervalSince(debut), 2.5, "sans optimisation du compilateur ; dix fois moins sur l'iPhone")
    }

    func testLeDetailDuCardio() {
        let d = lecture(compte()).detailCardio(.jours30)
        XCTAssertEqual([net(d.titre), net(d.sous), net(d.compte)], ["Il te manque / 94 min par semaine", "**56 min** par semaine : l'idéal commence à 150.", "**Pas encore de semaine réussie** sur 4."])
        XCTAssertEqual(d.batons.batons.count, 4)
        XCTAssertEqual(net(d.semaine), "Cette semaine : **0 min** sur 150.")
        XCTAssertEqual(net(d.batons.batons[3].bulle), "du 22 au 28 déc. : 60 min")
        XCTAssertEqual(d.pas.mot, "Pas notés")
        XCTAssertEqual(lecture(compte()).detailCardio(.jours7).batons.batons.count, 7)
        XCTAssertNil(lecture(compte()).detailCardio(.jours7).batons.ideal, "l'objectif est celui d'une semaine, pas d'un jour")
    }

    // MARK: Les dessins

    /// Ce qui ne va pas dans un dessin : un texte hors du cadre, deux textes l'un sur l'autre, une coordonnée qui n'en est pas une.
    private func defauts(_ d: Dessin, marge: Double = 1) -> [String] {
        var l: [String] = []
        func boite(_ t: Dessin.Texte) -> (x0: Double, x1: Double, y0: Double, y1: Double) {
            let b = Dessin.bords(t, Self.mesure)
            return (b.gauche, b.droite, t.y - t.taille * 0.72, t.y + 1)
        }
        for (i, t) in d.textes.enumerated() {
            let a = boite(t)
            if a.x0 < -marge || a.x1 > d.largeur + marge || a.y0 < d.haut - 1 || a.y1 > d.haut + d.hauteur + 1 { l.append("hors du cadre : \(t.texte) \(a)") }
            for u in d.textes.dropFirst(i + 1) {
                let b = boite(u)
                if a.x0 < b.x1 - 1 && b.x0 < a.x1 - 1 && a.y0 < b.y1 - 2 && b.y0 < a.y1 - 2 { l.append("l'un sur l'autre : \(t.texte) / \(u.texte)") }
            }
        }
        for t in d.traces {
            let points: [Dessin.Point]
            switch t.forme {
            case .plein(let p): points = p
            case .rond(let p, _): points = [p]
            case .barre(let x, let y, let w, let h, _): points = [.init(x, y), .init(x + w, y + h)]; if w < 0 || h < 0 { l.append("une barre à l'envers") }
            case .ligne(let a, let b, _), .pointilles(let a, let b, _, _): points = [a, b]
            }
            if points.contains(where: { !$0.x.isFinite || !$0.y.isFinite || abs($0.x) > 1000 || abs($0.y) > 1000 }) { l.append("un point nulle part : \(t.teinte)") }
        }
        return l
    }

    func testLeCheminNeSeChevaucheJamais() {
        // Toutes les places d'Hector, avec des nombres courts et longs.
        for cas in [Reperes.Cas.route, .atteint, .maintien, .tropBas, .saut, .contraire, .sansPesee, .sansBut, .ancienne, .eloigne, .neuf, .stable] {
            for (depart, actuel, but) in [(82.0, 78.4, 72.0), (126.5, 118.3, 104.5), (60, 64.2, 70)] {
                for k in 0...50 {
                    let sans = cas == .sansPesee
                    let h = Reperes.Haut(cas: cas, titre: "", sous: "", fort: "", depart: sans ? nil : depart, actuel: sans ? nil : actuel, but: cas == .sansBut || cas == .maintien ? nil : but, avance: Double(k) / 50 * 0.97, quand: k % 2 == 0 ? "en ce moment" : "le 28 sept.")
                    let c = CheminProgres(h, mesure: Self.mesure)
                    // La page a seize points de marge de chaque côté.
                    XCTAssertEqual(defauts(c.dessin, marge: 15.5), [], "\(cas) \(k) \(depart)")
                    // Aucun texte sur la tête d'Hector (elle fait 32 de large).
                    for t in c.dessin.textes {
                        let b = Dessin.bords(t, Self.mesure)
                        XCTAssertFalse(b.gauche < c.hector.x + 13 && b.droite > c.hector.x - 13 && t.y > c.hector.y - CheminProgres.tete + 6 && t.y - t.taille * 0.72 < c.hector.y - 4, "\(cas) \(k) : « \(t.texte) » sur Hector")
                    }
                    XCTAssertTrue(c.hector.x >= 14 && c.hector.x <= 360 && c.hector.y - CheminProgres.tete > c.dessin.haut - 2, "\(cas) \(k) : \(c.hector)")
                }
            }
        }
    }

    func testLesDessinsTiennentDansLeurCadre() {
        for g in UInt64(0)..<90 {
            let l = lecture(ReperesTests.vie(g, jours: [0, 2, 9, 40, 100, 300][Int(g % 6)], salete: g % 4 == 0 ? 0.05 : 0))
            for p in Self.periodes {
                let ou = "compte \(g), \(p.cle)"
                if let c = l.detailPoids(p).courbe {
                    XCTAssertEqual(defauts(c.dessin(mesure: Self.mesure)), [], ou)
                    for k in [0, c.pesees.count / 2, c.pesees.count - 1] where c.pesees.indices.contains(k) { XCTAssertEqual(defauts(c.dessin(touche: k, mesure: Self.mesure)), [], ou) }
                }
                for b in [l.detailRepas(p).batons, l.detailCardio(p).batons] {
                    XCTAssertEqual(defauts(b.dessin(mesure: Self.mesure)), [], ou)
                    XCTAssertEqual(defauts(b.dessin(touche: b.batons.count - 1, mesure: Self.mesure)), [], ou)
                    XCTAssertEqual(b.rang(0), b.batons.isEmpty ? nil : 0)
                    XCTAssertEqual(b.rang(Batons.largeur), b.batons.isEmpty ? nil : b.batons.count - 1)
                }
            }
        }
    }

    /// Tous les textes des détails, sur des comptes de toutes sortes : ni « NaN », ni « undefined », ni faute d'accord, et ils tiennent.
    func testLesTextesDesDetails() {
        for g in UInt64(0)..<110 {
            let l = lecture(ReperesTests.vie(g &+ 900, jours: [0, 2, 9, 40, 100, 300][Int(g % 6)], salete: g % 2 == 0 ? 0.05 : 0))
            for p in Self.periodes {
                let po = l.detailPoids(p), re = l.detailRepas(p), fo = l.detailForce(p), ca = l.detailCardio(p)
                let grands = [po.titre, re.titre, fo.titre, ca.titre]
                let petits = [po.sous, po.evolution, po.vide ?? "", re.sous, re.compte, fo.sous, ca.sous, ca.compte, ca.semaine] + re.notes
                let bulles = (po.courbe?.pesees.map(\.bulle) ?? []) + re.batons.batons.map(\.bulle) + ca.batons.batons.map(\.bulle)
                let lignes = [re.proteines, re.eau, ca.pas]
                var tout: [String] = grands
                tout += petits
                tout += bulles
                for x in lignes { tout += [x.mot, x.phrase] }
                for x in fo.leves { tout += [x.nom, x.avant, x.maintenant, x.suite] }
                for x in fo.palmares { tout += [x.nom, x.serie, x.quand] }
                XCTAssertEqual(fo.palmares.filter(\.battu).count, Int(fo.records.prefix { $0.isNumber }) ?? 0, "« \(fo.records) »")
                XCTAssertEqual(Set(fo.palmares.map(\.id)).count, fo.palmares.count, "un exercice, un record")
                tout += [po.but, po.pesees, po.gras, po.taille, fo.records, fo.seances]
                for brut in tout {
                    let t = net(brut)
                    for i in ["NaN", "inf ", "nil", "Optional", "Invalid", "undefined", "null", "  ", "--"] where t.contains(i) { XCTFail("compte \(g), \(p.cle), « \(i) » : \(t)") }
                    if t.range(of: #"(^|[ *])(0|1) (jours|séances|semaines|charges)"#, options: .regularExpression) != nil { XCTFail("accord : \(t)") }
                    XCTAssertEqual(t.components(separatedBy: "**").count % 2, 1, "des étoiles qui restent : \(t)")
                }
                for t in grands { XCTAssertTrue(t.components(separatedBy: "\n").allSatisfy { $0.count <= 24 } && !t.isEmpty, "trop long : \(t)") }
                for t in petits { XCTAssertLessThanOrEqual(t.replacingOccurrences(of: "**", with: "").count, 78, t) }
                for t in bulles { XCTAssertLessThanOrEqual(t.count, 46, t) }
                for x in lignes { XCTAssertTrue(x.phrase.count <= 38 && !x.phrase.isEmpty && (x.place == nil) == (x.etat == .neutre), "\(x)") }
            }
        }
    }

    func testUneGrandePhraseSeCoupeEnDeux() {
        func dit(_ t: String) -> String { net(Mots.deuxLignes(t)) }
        XCTAssertEqual(dit("Tu perds 300\u{a0}g par semaine"), "Tu perds 300 g / par semaine")
        XCTAssertEqual(dit("Tu manges un peu trop"), "Tu manges / un peu trop")
        XCTAssertEqual(dit("Tu y es"), "Tu y es")
        XCTAssertEqual(dit("Tu reprends : ça va revenir"), "Tu reprends : / ça va revenir", "jamais une ligne qui commence par « : »")
    }
}
