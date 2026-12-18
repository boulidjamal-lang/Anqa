import XCTest
@testable import AskesisCoeur

/// Les séances en direct et à deux du cœur Swift sont celles de l'appli web (Tests/generer-direct.js).
final class DirectTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLeDirectEstCeluiDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("direct")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        var gardes = 0, duos = 0, programmes = 0, repos = 0, chips = 0
        for (k, a) in (v["cas"]?.liste ?? []).enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""))"
            let sc = try XCTUnwrap(a["sc"])
            let maintenant = a["maintenant"]?.nombre ?? 0
            var profil = m["profil"]?.objet ?? [:]
            if let d = sc["reposDefaut"], MathJS.vrai(d) { profil["reposDefaut"] = d }
            let carnet = Carnet(programmes: [], historique: [], profil: profil, biblio: Bibliotheque())

            // Ma séance : le résumé publié et ce qu'on donne à l'invité.
            var champs = a["session"]?.objet ?? [:]
            let exos = champs.removeValue(forKey: "exercices")?.liste ?? []
            var jeton = 0
            let seance = SeanceEnCours(id: 1, champs: champs, exercices: exos.map { jeton += 1; return SeanceEnCours.exercice($0, id: jeton) })
            var reposMap: [String: Double] = [:]
            for (cle, t) in sc["repos"]?.objet ?? [:] { reposMap[cle] = t.nombre ?? 0 }
            let cible: (Int) -> Double = { ei in
                let propre = MathJS.nombre(seance.exercices[ei].champs["repos"], ou: 0)
                return propre != 0 ? propre : MathJS.nombre(profil["reposDefaut"], ou: 90)
            }
            let inst = Direct.instantane(seance, repos: reposMap, reposCible: cible, carnet: carnet)
            XCTAssertEqual(inst, a["instantane"], "\(ou) : résumé publié")
            if inst["repos"] != nil { repos += 1 }
            XCTAssertEqual(Direct.programmeDuo(seance, carnet: carnet), a["programme"], "\(ou) : exercices donnés à l'invité")

            // Ce que rendent les autres comptes.
            let bruts = sc["bruts"]?.liste ?? [], attendus = a["directs"]?.liste ?? [], resumes = a["resumes"]?.liste ?? []
            for (i, b) in bruts.enumerated() {
                let d = Direct.nettoyer(b, maintenant: maintenant), q = attendus[i]
                XCTAssertEqual(d != nil, q != .nul, "\(ou) direct \(i) : gardé ou refusé")
                guard let d, q != .nul else { continue }
                gardes += 1
                XCTAssertEqual(d.pseudo, q["pseudo"]?.texte, "\(ou) : pseudo")
                XCTAssertEqual(d.nom, q["nom"]?.texte, "\(ou) : nom")
                XCTAssertEqual(d.debut, opt(q["debut"]), "\(ou) : début")
                XCTAssertEqual(d.repos, opt(q["repos"]), "\(ou) : repos")
                XCTAssertEqual(d.reposCible, opt(q["reposCible"]), "\(ou) : repos visé")
                XCTAssertEqual(d.fini, q["fini"] == .bool(true), "\(ou) : fini")
                XCTAssertEqual(d.maj, q["maj"]?.nombre, "\(ou) : mise à jour")
                let ex = q["ex"]?.liste ?? []
                XCTAssertEqual(d.ex.count, ex.count, "\(ou) : exercices")
                for (x, y) in zip(d.ex, ex) {
                    XCTAssertEqual(x.id, y["id"]?.texte, "\(ou) : id de l'exercice")
                    XCTAssertEqual(x.nom, y["nom"]?.texte, "\(ou) : nom de l'exercice")
                    XCTAssertEqual(x.n, Int(y["n"]?.nombre ?? -1), "\(ou) : séries prévues de \(x.nom)")
                    let s = y["s"]?.liste ?? []
                    XCTAssertEqual(x.s.count, s.count, "\(ou) : séries de \(x.nom)")
                    for (p, w) in zip(x.s, s) {
                        XCTAssertEqual(p != nil, w != .nul, "\(ou) : série faite")
                        if let p, w != .nul {
                            XCTAssertEqual(p.poids, w["poids"]?.nombre, "\(ou) : poids")
                            XCTAssertEqual(p.reps, Int(w["reps"]?.nombre ?? -1), "\(ou) : reps")
                            XCTAssertEqual(p.record, w["record"] == .bool(true), "\(ou) : record")
                        }
                    }
                }
                let r = resumes[i]
                let res = Direct.resume(d, maintenant: maintenant), w = r["r"]
                XCTAssertEqual(res.series, Int(w?["series"]?.nombre ?? -1), "\(ou) : séries du résumé")
                XCTAssertEqual(res.volume, Int(w?["volume"]?.nombre ?? -1), "\(ou) : volume du résumé")
                XCTAssertEqual(res.records, Int(w?["records"]?.nombre ?? -1), "\(ou) : records du résumé")
                XCTAssertEqual(res.courant, Int(w?["courant"]?.nombre ?? -2), "\(ou) : exercice en cours")
                XCTAssertEqual(res.minutes, w?["min"] == .nul ? nil : w?["min"]?.nombre.map { Int($0) }, "\(ou) : minutes")
                XCTAssertEqual(Direct.reposEcoule(d, maintenant: maintenant), r["repos"] == .nul ? nil : r["repos"]?.nombre.map { Int($0) }, "\(ou) : repos écoulé")
                // Les séries en pastilles (même texte, aux espaces près).
                let pastilles = r["chips"]?.liste ?? []
                for (e, ligne) in zip(d.ex, pastilles) {
                    let exo = carnet.trouver(.texte(e.id))
                    for (p, c) in zip(e.s, ligne.liste ?? []) {
                        guard let p, let web = c.texte else { continue }
                        func nu(_ t: String) -> String { t.replacingOccurrences(of: " ", with: "") }
                        XCTAssertEqual(nu(Direct.texteSerie(p, exo: exo)), nu(web), "\(ou) : pastille de \(e.nom)")
                        chips += 1
                    }
                }
            }
            // Les invitations.
            let brutsDuo = sc["brutsDuo"]?.liste ?? [], attDuo = a["duos"]?.liste ?? []
            for (i, b) in brutsDuo.enumerated() {
                let d = Direct.nettoyerDuo(b), q = attDuo[i]
                XCTAssertEqual(d != nil, q != .nul, "\(ou) duo \(i) : gardé ou refusé")
                guard let d, q != .nul else { continue }
                duos += 1
                XCTAssertEqual(d.id, q["id"]?.texte); XCTAssertEqual(d.pseudo, q["pseudo"]?.texte)
                XCTAssertEqual(d.statut.rawValue, q["statut"]?.texte, "\(ou) : statut")
                XCTAssertEqual(d.hote, q["hote"] == .bool(true), "\(ou) : hôte")
                XCTAssertEqual(d.creeLe, q["creeLe"]?.nombre, "\(ou) : créé le")
                XCTAssertEqual(d.programme != nil, q["programme"] != .nul, "\(ou) : programme de l'invitation")
                if let p = d.programme, q["programme"] != .nul { comparer(p, q["programme"]!, ou) }
            }
            let brutsProg = sc["brutsProg"]?.liste ?? [], attProg = a["programmes"]?.liste ?? []
            for (i, b) in brutsProg.enumerated() {
                let p = Direct.nettoyerProgramme(b), q = attProg[i]
                XCTAssertEqual(p != nil, q != .nul, "\(ou) programme \(i) : gardé ou refusé")
                if let p, q != .nul { comparer(p, q, ou); programmes += 1 }
            }
            // Les textes.
            let ilya = sc["ilya"]?.liste ?? [], dits = a["ilya"]?.liste ?? []
            for (x, y) in zip(ilya, dits) { XCTAssertEqual(Direct.ilYA(x.nombre ?? 0, maintenant: maintenant), y.texte, "\(ou) : il y a") }
            for (x, y) in zip(sc["durees"]?.liste ?? [], a["durees"]?.liste ?? []) { XCTAssertEqual(Direct.dureeMinSec(Int(x.nombre ?? 0)), y.texte, "\(ou) : durée") }
        }
        print("Direct : \(gardes) séances gardées, \(duos) duos, \(programmes) programmes, \(repos) résumés avec repos, \(chips) pastilles")
        XCTAssertGreaterThan(gardes, 40)
        XCTAssertGreaterThan(duos, 20)
        XCTAssertGreaterThan(programmes, 50)
        XCTAssertGreaterThan(repos, 15)
        XCTAssertGreaterThan(chips, 100)
    }

    /// Un nombre du JSON, ou `nil` quand il vaut `null` (un nombre absent).
    private func opt(_ v: JSONValeur?) -> Double? { v == nil || v == .nul ? nil : v?.nombre }

    private func comparer(_ p: ProgrammeDuo, _ q: JSONValeur, _ ou: String) {
        XCTAssertEqual(p.nom, q["nom"]?.texte, "\(ou) : nom du programme")
        XCTAssertEqual(p.debut, opt(q["debut"]), "\(ou) : début du programme")
        let ex = q["ex"]?.liste ?? []
        XCTAssertEqual(p.ex.count, ex.count, "\(ou) : exercices du programme")
        for (x, y) in zip(p.ex, ex) {
            XCTAssertEqual(x.id, y["id"]?.texte); XCTAssertEqual(x.nom, y["nom"]?.texte)
            XCTAssertEqual(x.n, Int(y["n"]?.nombre ?? -1), "\(ou) : séries de \(x.nom)")
            XCTAssertEqual(x.ss, y["ss"] == .bool(true), "\(ou) : superset")
        }
    }
}
