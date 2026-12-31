import XCTest
@testable import AskesisCoeur

/// Ce que le cœur Swift dit des séances d'un gymbro est ce que dit l'appli web (Tests/generer-gymbro.js).
final class GymbroTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLeFilDesGymbrosEstCeluiDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("gymbro")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        var records = 0, meilleures = 0
        for (k, a) in (v["cas"]?.liste ?? []).enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let auj = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj))"
            let seances = m["seances"]?.liste ?? []
            let carnet = Carnet(programmes: [], historique: [], profil: m["profil"]?.objet ?? [:], biblio: Bibliotheque())
            let d = try XCTUnwrap(a["seance"])
            // Le résumé du fil.
            let r = Gymbro.resume(d, carnet: carnet), q = a["resume"]
            XCTAssertEqual(r.series, Int(q?["series"]?.nombre ?? -1), "\(ou) : séries")
            XCTAssertEqual(r.volume, Int(q?["volume"]?.nombre ?? -1), "\(ou) : volume")
            XCTAssertEqual(r.duree, Int(q?["duree"]?.nombre ?? -1), "\(ou) : durée")
            XCTAssertEqual(r.muscles, (q?["muscles"]?.liste ?? []).compactMap(\.texte), "\(ou) : muscles")
            XCTAssertEqual(r.titre, q?["titre"]?.texte, "\(ou) : titre")
            let mq = q?["meilleure"] ?? .nul
            XCTAssertEqual(r.meilleure != nil, mq != .nul, "\(ou) : meilleure série présente")
            if let x = r.meilleure, mq != .nul {
                XCTAssertEqual(x.poids, mq["poids"]?.nombre ?? .nan, "\(ou) : poids de la meilleure")
                XCTAssertEqual(x.reps, Int(mq["reps"]?.nombre ?? -1), "\(ou) : reps de la meilleure")
                XCTAssertEqual(x.nom, mq["nom"]?.texte, "\(ou) : exercice de la meilleure")
                meilleures += 1
            }
            // Le record.
            let rec = Gymbro.record(d, historique: seances, carnet: carnet), attendu = a["record"] ?? .nul
            XCTAssertEqual(rec != nil, attendu != .nul, "\(ou) : record présent")
            if let rec, attendu != .nul {
                XCTAssertEqual(rec.nom, attendu["nom"]?.texte, "\(ou) : exercice du record")
                XCTAssertEqual(rec.poids, attendu["poids"]?.nombre ?? .nan, "\(ou) : poids du record")
                XCTAssertEqual(rec.reps, Int(attendu["reps"]?.nombre ?? -1), "\(ou) : reps du record")
                records += 1
            }
            // Les dates et les semaines d'affilée.
            for p in a["dates"]?.liste ?? [] {
                let t = p.liste ?? []
                XCTAssertEqual(Gymbro.dateRelative(t[0].texte ?? "", aujourdHui: auj), t[1].texte, "\(ou) : date relative de \(t[0].texte ?? "")")
            }
            XCTAssertEqual(Gymbro.semainesDAffilee(seances, aujourdHui: auj), Int(a["semaines"]?.nombre ?? -1), "\(ou) : semaines d'affilée")
        }
        print("Gymbro : \(meilleures) meilleures séries, \(records) records")
        XCTAssertGreaterThan(meilleures, 30)
        XCTAssertGreaterThan(records, 10)
    }

    func testLesMessagesDuServeur() {
        XCTAssertEqual(Gymbro.message(ErreurServeur.refus(statut: 400, code: "P0001", message: "pseudo_inconnu")), "Ce nom d'utilisateur n'existe plus.")
        XCTAssertEqual(Gymbro.message(ErreurServeur.refus(statut: 400, code: "P0001", message: "trop_de_demandes")), "Tu as déjà 30 demandes en attente : attends qu'elles soient acceptées ou annule-en.")
        XCTAssertEqual(Gymbro.message(ErreurServeur.refus(statut: 500, code: "x", message: "boum")), "Erreur : boum")
        let liens = Gymbro.liens([["pseudo": "alex", "sens": "recue", "statut": "attente"], ["pseudo": "", "sens": "recue", "statut": "attente"], ["pseudo": "zoe", "sens": "autre", "statut": "acceptee"]])
        XCTAssertEqual(liens, [LienGymbro(pseudo: "alex", recue: true, acceptee: false), LienGymbro(pseudo: "zoe", recue: false, acceptee: true)])
        let classement = Gymbro.classementSaison(moi: "moi", xp: 300, cadre: nil, saisonId: "2026-6", amies: [
            SaisonAmie(pseudo: "alex", saisonId: "2026-6", xp: 300, cadre: nil), SaisonAmie(pseudo: "zoe", saisonId: "2026-6", xp: 900, cadre: "or"),
            SaisonAmie(pseudo: "vieux", saisonId: "2026-5", xp: 5000, cadre: nil), SaisonAmie(pseudo: "inconnu", saisonId: "2026-6", xp: 5000, cadre: nil)
        ], liens: [LienGymbro(pseudo: "alex", recue: false, acceptee: true), LienGymbro(pseudo: "Zoe", recue: true, acceptee: true), LienGymbro(pseudo: "vieux", recue: false, acceptee: true)])
        XCTAssertEqual(classement.map(\.pseudo), ["zoe", "moi", "alex"], "par XP, moi avant un ami à égalité ; ni une autre saison ni un inconnu")
        XCTAssertEqual(Gymbro.valeurClassement(1200, mesure: "volume").valeur, "1,2")
        XCTAssertEqual(Gymbro.valeurClassement(1200, mesure: "volume").unite, "t")
        XCTAssertEqual(Gymbro.valeurClassement(1, mesure: "seances").unite, "séance")
    }

    /// La rangée de Séance : qui s'entraîne d'abord, puis du plus récemment entraîné au plus ancien ; ni les demandes, ni les envois.
    func testLaRangeeDeSeance() {
        func lien(_ p: String, acceptee: Bool = true) -> LienGymbro { LienGymbro(pseudo: p, recue: false, acceptee: acceptee) }
        let ronds = Gymbro.ronds([lien("zoe"), lien("Bob"), lien("Lea.Muscu"), lien("ana"), lien("sam", acceptee: false), lien("tom")],
                                 photos: ["lea.muscu": "data:image/jpeg;base64,AA=="], dernieres: ["bob": "2026-12-05", "tom": "2026-12-07", "lea.muscu": "2026-11-28"],
                                 enSeance: ["lea.muscu"], aujourdHui: "2026-12-08")
        XCTAssertEqual(ronds.map(\.pseudo), ["Lea.Muscu", "tom", "Bob", "ana", "zoe"])
        XCTAssertEqual(ronds.map(\.quand), ["en séance", "hier", "samedi", "", ""])
        XCTAssertEqual(ronds.map(\.enSeance), [true, false, false, false, false])
        XCTAssertEqual(ronds[0].photo, "data:image/jpeg;base64,AA==")
        XCTAssertNil(ronds[1].photo)
        XCTAssertEqual(["2026-12-08", "2026-12-07", "2026-12-02", "2026-12-01", "2026-11-28"].map { Gymbro.quand($0, aujourdHui: "2026-12-08") },
                       ["aujourd'hui", "hier", "mercredi", "1 déc.", "28 nov."])
    }
}
