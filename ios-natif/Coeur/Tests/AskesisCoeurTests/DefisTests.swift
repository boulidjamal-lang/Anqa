import XCTest
@testable import AskesisCoeur

/// Les défis entre gymbros du cœur Swift sont ceux de l'appli web (Tests/generer-defis.js) : ce que le serveur rend, mon score, le
/// classement, les textes, les défis montrés, le rang et la victoire, les exercices proposés, l'XP de saison et les badges.
final class DefisTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private func degrade(_ couleurs: [UInt32]) -> String {
        "linear-gradient(135deg," + couleurs.map { "#" + String(format: "%06x", $0) }.joined(separator: ",") + ")"
    }

    func testLesDefisSontCeuxDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("defis")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        var defisVus = 0, victoires = 0, depasses = 0, badgesSaison = 0, badgesVictoire = 0, avecScore = 0
        for (k, a) in (v["cas"]?.liste ?? []).enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let auj = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj))"
            let sc = try XCTUnwrap(a["sc"])
            let seances = m["seances"]?.liste ?? []
            let active: JSONValeur? = (a["active"] ?? .nul) == .nul ? nil : a["active"]
            let moi = sc["monPseudo"]?.texte
            // Ce que le serveur rend.
            let bruts = sc["bruts"]?.liste ?? [], attendus = a["nettoyes"]?.liste ?? []
            for (i, b) in bruts.enumerated() {
                let n = Defis.nettoyer(b), q = attendus[i]
                XCTAssertEqual(n != nil, q != .nul, "\(ou) défi \(i) : nettoyé ou refusé")
                guard let n, q != .nul else { continue }
                XCTAssertEqual(n.id, q["id"]?.texte, "\(ou) : id")
                XCTAssertEqual(n.createur, q["createur"]?.texte, "\(ou) : créateur")
                XCTAssertEqual(n.exerciceId, q["exercice_id"]?.texte, "\(ou) : exercice")
                XCTAssertEqual(n.exerciceNom, q["exercice_nom"]?.texte, "\(ou) : nom de l'exercice")
                XCTAssertEqual(n.critere.rawValue, q["critere"]?.texte, "\(ou) : critère")
                XCTAssertEqual(n.debut, q["debut"]?.texte, "\(ou) : début")
                XCTAssertEqual(n.fin, q["fin"]?.texte, "\(ou) : fin")
                XCTAssertEqual(n.moiAccepte, q["monStatut"]?.texte == "accepte", "\(ou) : mon statut")
                let membres = q["membres"]?.liste ?? []
                XCTAssertEqual(n.membres.count, membres.count, "\(ou) : nombre de membres")
                for (x, y) in zip(n.membres, membres) {
                    XCTAssertEqual(x.pseudo, y["pseudo"]?.texte, "\(ou) : membre")
                    XCTAssertEqual(x.accepte, y["statut"]?.texte == "accepte", "\(ou) : statut de \(x.pseudo)")
                    XCTAssertEqual(x.score, y["score"]?.nombre ?? .nan, "\(ou) : score de \(x.pseudo)")
                }
            }
            let defis = bruts.compactMap(Defis.nettoyer)
            let attendusDefis = a["defis"]?.liste ?? []
            XCTAssertEqual(defis.count, attendusDefis.count, "\(ou) : nombre de défis")
            func monScore(_ d: DefiGymbro) -> Double { Defis.score(d, seances: seances, seanceEnCours: active, aujourdHui: auj) }
            func classement(_ d: DefiGymbro) -> [LigneDefi] { Defis.classement(d, monPseudo: moi, monScore: monScore(d)) }
            for (d, q) in zip(defis, attendusDefis) {
                defisVus += 1
                XCTAssertEqual(d.id, q["id"]?.texte)
                let s = monScore(d)
                XCTAssertEqual(s, q["score"]?.nombre ?? .nan, "\(ou) défi \(d.id) : mon score (\(d.critere.rawValue))")
                if s > 0 { avecScore += 1 }
                let cl = classement(d), qcl = q["classement"]?.liste ?? []
                XCTAssertEqual(cl.map(\.pseudo), qcl.compactMap { $0["pseudo"]?.texte }, "\(ou) défi \(d.id) : ordre du classement")
                XCTAssertEqual(cl.map(\.moi), qcl.map { $0["moi"] == .bool(true) }, "\(ou) défi \(d.id) : qui est moi")
                XCTAssertEqual(cl.map(\.score), qcl.map { $0["score"]?.nombre ?? .nan }, "\(ou) défi \(d.id) : scores du classement")
                XCTAssertEqual(Defis.quand(d, aujourdHui: auj), q["quand"]?.texte, "\(ou) défi \(d.id) : quand")
                XCTAssertEqual(Defis.duree(d), Int(q["duree"]?.nombre ?? -1), "\(ou) défi \(d.id) : durée")
                XCTAssertEqual(Defis.invitation(d), q["invitation"]?.texte, "\(ou) défi \(d.id) : invitation")
                for (x, y) in zip(sc["valeurs"]?.liste ?? [], q["valeurs"]?.liste ?? []) {
                    let r = Defis.valeur(d, x.nombre ?? 0), t = y.liste ?? []
                    XCTAssertEqual([r.valeur, r.unite], t.compactMap(\.texte), "\(ou) défi \(d.id) : valeur de \(x.nombre ?? 0)")
                }
            }
            XCTAssertEqual(Defis.affiches(defis, aujourdHui: auj).map(\.id), (a["montres"]?.liste ?? []).compactMap(\.texte), "\(ou) : défis montrés")
            XCTAssertEqual(Defis.invitations(defis, aujourdHui: auj).map(\.id), (a["invitations"]?.liste ?? []).compactMap(\.texte), "\(ou) : invitations")
            // Le rang et la victoire.
            var rangsVus: [String: Double] = [:]
            for (id, r) in sc["rangsVus"]?.objet ?? [:] { rangsVus[id] = r.nombre ?? 0 }
            let avant = (sc["gagnesAvant"]?.liste ?? []).compactMap(DefiGagne.init(json:))
            let verdict = Defis.verifier(defis, rangsVus: rangsVus, gagnes: avant, aujourdHui: auj, classement: classement)
            let w = a["verdict"]
            var rangsAttendus: [String: Double] = [:]
            for (id, r) in w?["rangs"]?.objet ?? [:] { rangsAttendus[id] = r.nombre ?? -1 }
            XCTAssertEqual(verdict.rangs, rangsAttendus, "\(ou) : rangs")
            XCTAssertEqual(verdict.gagnes.map(\.json), w?["gagnes"]?.liste ?? [], "\(ou) : défis gagnés")
            XCTAssertEqual(verdict.victoire != nil ? 1 : 0, (w?["fetes"]?.liste ?? []).count, "\(ou) : victoire fêtée")
            if let f = (w?["fetes"]?.liste ?? []).first?.liste {
                XCTAssertEqual("Défi gagné !", f[0].texte)
                victoires += 1
            }
            let dep = (w?["depasses"]?.liste ?? []).first?.liste
            XCTAssertEqual(verdict.depasse?.defi.id, dep?[0].texte, "\(ou) : défi où je suis dépassé")
            XCTAssertEqual(verdict.depasse?.devant, dep?[1].texte, "\(ou) : qui m'a dépassé")
            if dep != nil { depasses += 1 }
            // Les exercices proposés et l'explication.
            let biblio = Bibliotheque()
            let choisi = sc["choisi"]?.texte
            let ids = Defis.propositions(recherche: sc["recherche"]?.texte ?? "", choisi: choisi, seances: seances, biblio: biblio).map(\.id)
            XCTAssertEqual(ids, (a["propositions"]?.liste ?? []).compactMap(\.texte), "\(ou) : exercices proposés pour « \(sc["recherche"]?.texte ?? "") »")
            let critere = CritereDefi(rawValue: sc["critere"]?.texte ?? "") ?? .charge
            XCTAssertEqual(Defis.explication(exercice: choisi.flatMap { biblio.trouver($0)?.nom }, critere: critere, jours: Int(sc["jours"]?.nombre ?? 0)), a["explication"]?.texte, "\(ou) : explication")
            // L'XP de saison et les badges.
            let fuseau = try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? ""))
            var c = Calculs(journees: m["journees"]?.objet ?? [:], profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: seances,
                            aujourdHui: auj, accesPro: m["accesPro"]?.bool ?? true, fuseau: fuseau)
            c.defisGagnes = (sc["gagnes"]?.liste ?? []).compactMap(DefiGagne.init(json:))
            let p = c.passeSaison(), s = a["saison"]
            XCTAssertEqual(p.xp, Int(s?["xp"]?.nombre ?? -1), "\(ou) : XP de saison")
            XCTAssertEqual(p.palier, Int(s?["palier"]?.nombre ?? -1), "\(ou) : palier")
            XCTAssertEqual(p.detail.defiGymbro, Int(s?["defiGymbro"]?.nombre ?? -1), "\(ou) : XP des défis")
            let extra = c.badgesDeSaison() + c.badgesDeVictoire(), qextra = a["extra"]?.liste ?? []
            XCTAssertEqual(extra.count, qextra.count, "\(ou) : nombre de badges en plus")
            for (b, q) in zip(extra, qextra) {
                XCTAssertEqual(b.nom, q["nom"]?.texte, "\(ou) : nom du badge")
                XCTAssertEqual(b.detail, q["detail"]?.texte, "\(ou) : détail du badge \(b.nom)")
                XCTAssertEqual(b.valeur, q["valeur"]?.texte, "\(ou) : valeur du badge \(b.nom)")
                XCTAssertEqual(b.explication, q["explication"]?.texte, "\(ou) : explication du badge \(b.nom)")
                XCTAssertEqual(degrade(b.couleurs), q["g"]?.texte, "\(ou) : couleurs du badge \(b.nom)")
                if b.nom == "Vainqueur" { badgesVictoire += 1 } else { badgesSaison += 1 }
            }
        }
        print("Défis : \(defisVus) défis (\(avecScore) avec un score), \(victoires) victoires, \(depasses) dépassements, \(badgesSaison) badges de saison, \(badgesVictoire) badges Vainqueur")
        XCTAssertGreaterThan(defisVus, 300)
        XCTAssertGreaterThan(avecScore, 50)
        XCTAssertGreaterThan(victoires, 2)
        XCTAssertGreaterThan(depasses, 2)
        XCTAssertGreaterThan(badgesSaison, 10)
        XCTAssertGreaterThan(badgesVictoire, 50)
    }

    func testLesRegles() {
        func defi(_ critere: CritereDefi, fin: String = "2026-12-14", membres: [MembreDefi]) -> DefiGymbro {
            DefiGymbro(id: "id", createur: "alex", exerciceId: "squat", exerciceNom: "Squat", critere: critere, debut: "2026-12-08", fin: fin, moiAccepte: true, membres: membres)
        }
        let seances: [JSONValeur] = [
            ["date": "2026-12-09", "exercices": [["exerciceId": "squat", "series": [
                ["poids": 100, "reps": 5, "fait": true], ["poids": 60, "reps": 10, "fait": true, "technique": "echauffement"], ["poids": 120, "reps": 3, "fait": false]]]]],
            ["date": "2026-12-01", "exercices": [["exerciceId": "squat", "series": [["poids": 200, "reps": 5, "fait": true]]]]],
        ]
        let enCours: JSONValeur = ["exercices": [["exerciceId": "squat", "series": [["poids": 90, "reps": 8, "fait": true]]]]]
        XCTAssertEqual(Defis.score(defi(.charge, membres: []), seances: seances, seanceEnCours: nil, aujourdHui: "2026-12-10"), 100, "ni l'échauffement, ni la série non faite, ni la séance d'avant le défi")
        XCTAssertEqual(Defis.score(defi(.reps, membres: []), seances: seances, seanceEnCours: enCours, aujourdHui: "2026-12-10"), 13, "5 + 8, la séance en cours comprise")
        XCTAssertEqual(Defis.score(defi(.tonnage, membres: []), seances: seances, seanceEnCours: enCours, aujourdHui: "2026-12-10"), 1220)
        XCTAssertEqual(Defis.score(defi(.reps, membres: []), seances: seances, seanceEnCours: enCours, aujourdHui: "2026-12-20"), 5, "la séance en cours est d'aujourd'hui : après la fin du défi, elle ne compte pas")
        let membres = [MembreDefi(pseudo: "zoe", accepte: true, score: 50), MembreDefi(pseudo: "Moi", accepte: true, score: 10), MembreDefi(pseudo: "bob", accepte: false, score: 999)]
        let cl = Defis.classement(defi(.charge, membres: membres), monPseudo: "moi", monScore: 50)
        XCTAssertEqual(cl.map(\.pseudo), ["Moi", "zoe"], "à égalité, moi d'abord ; un invité n'est pas classé")
        XCTAssertEqual(Defis.valeur(defi(.tonnage, membres: []), 12500).unite, "t")
        XCTAssertEqual(Defis.valeur(defi(.reps, membres: []), 12).unite, "reps")
        XCTAssertNil(Defis.nettoyer(["id": "pas-un-id", "debut": "2026-12-01", "fin": "2026-12-08"]))
        XCTAssertEqual(Defis.quand(defi(.charge, membres: []), aujourdHui: "2026-12-14"), "dernier jour")
        XCTAssertEqual(Defis.quand(defi(.charge, membres: []), aujourdHui: "2026-12-10"), "encore 5 j")
    }
}
