import XCTest
@testable import AskesisCoeur

/// La fiche d'un gymbro face à moi est celle de l'appli web (Tests/generer-face.js) : le verdict de la semaine, la régularité, ses
/// records, ce qu'il travaille, le duel sur les exercices communs, ses dernières séances et l'en-tête.
final class FaceAFaceTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLaFicheEstCelleDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("face")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        var records = 0, duels = 0, muscles = 0, seances = 0, avecRecord = 0
        for (k, a) in (v["cas"]?.liste ?? []).enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let auj = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj))"
            let sc = try XCTUnwrap(a["sc"])
            let siennes = a["siennes"]?.liste ?? [], miennes = a["miennes"]?.liste ?? []
            let carnet = Carnet(programmes: [], historique: [], profil: m["profil"]?.objet ?? [:], biblio: Bibliotheque())
            let depuis = sc["depuis"]?.nombre ?? 0
            let xp: Double? = sc["xp"] == .nul ? nil : sc["xp"]?.nombre
            let f = Gymbro.faceAFace(pseudo: "ami", siennes: siennes, miennes: miennes, carnet: carnet, aujourdHui: auj,
                                     profil: ProfilAmi(pseudo: "ami", bio: "", avatar: nil, membreDepuis: depuis),
                                     saison: xp.map { SaisonAmie(pseudo: "ami", saisonId: sc["autreSaison"] == .bool(true) ? "1999-1" : Saison.de(auj).id, xp: Int($0), cadre: nil) },
                                     fuseau: try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? "")))
            // L'en-tête.
            var entete: [String] = []
            if !f.depuis.isEmpty { entete.append("Membre depuis " + f.depuis) }
            if !f.palier.isEmpty { entete.append("🏅 " + f.palier) }
            entete += [f.ceMois, "🔥 " + f.serie]
            XCTAssertEqual(entete, (a["entete"]?.liste ?? []).compactMap(\.texte), "\(ou) : en-tête")
            XCTAssertEqual(f.aujourdHui, a["anneau"] == .bool(true), "\(ou) : entraîné aujourd'hui")
            if siennes.isEmpty { continue }
            XCTAssertEqual(f.verdict, a["verdict"]?.texte, "\(ou) : verdict")
            let lignes = (a["lignes"]?.liste ?? []).map { l -> [String] in
                let t = l.liste ?? []
                return [t[1].texte ?? "", t[0].texte ?? "", t[2].texte ?? "", t[3] == .bool(true) ? "1" : "0", t[4] == .bool(true) ? "1" : "0"]
            }
            XCTAssertEqual(f.lignes.map { [$0.libelle, $0.moi, $0.lui, $0.moiGagne ? "1" : "0", $0.luiGagne ? "1" : "0"] }, lignes, "\(ou) : lignes de la semaine")
            // La régularité.
            let chiffres = (a["chiffres"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }
            XCTAssertEqual(f.moyenneLui, chiffres[0][0], "\(ou) : ses séances par semaine")
            XCTAssertEqual(f.moyenneMoi, chiffres[1][0], "\(ou) : mes séances par semaine")
            XCTAssertEqual(f.dureeMoyenne > 0 ? "\(f.dureeMoyenne) min" : nil, chiffres.count > 2 ? chiffres[2][0] : nil, "\(ou) : durée moyenne")
            let colonnes = (a["colonnes"]?.liste ?? []).map { c -> [String] in
                let t = c.liste ?? []
                return [String(Int(t[0].nombre ?? -1)), String(Int(t[1].nombre ?? -1)), t[2].texte ?? "", t[3] == .bool(true) ? "1" : "0"]
            }
            XCTAssertEqual(f.colonnes.map { [String($0.moi), String($0.lui), String($0.jour), $0.courante ? "1" : "0"] }, colonnes, "\(ou) : colonnes")
            // Ses records.
            let recs = (a["records"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }
            XCTAssertEqual(f.records.map { [$0.nom, $0.detail, $0.valeur] }, recs, "\(ou) : records")
            XCTAssertEqual(f.recordsPlus.isEmpty ? nil : f.recordsPlus, a["recordsPlus"]?.texte, "\(ou) : et d'autres records")
            records += recs.count
            // Ce qu'il travaille.
            let mus = (a["muscles"]?.liste ?? []).map { m -> [String] in
                let t = m.liste ?? []
                return [t[0].texte ?? "", String(Int(t[1].nombre ?? -1)), t[2].texte ?? "", t[3].texte ?? ""]
            }
            XCTAssertEqual(f.muscles.map { [$0.nom, String($0.largeur), "\($0.part) %", "\($0.maPart) %"] }, mus, "\(ou) : muscles")
            muscles += mus.count
            // Le duel.
            XCTAssertEqual(f.bilanDuels.isEmpty ? nil : f.bilanDuels, a["bilanDuels"]?.texte, "\(ou) : bilan des duels")
            let ds = (a["duels"]?.liste ?? []).map { d -> [String] in
                let t = d.liste ?? []
                return [t[0].texte ?? "", t[1].texte ?? "", String(Int(t[2].nombre ?? -1)), t[3].texte ?? "", t[4].texte ?? "", t[5] == .bool(true) ? "1" : "0", t[6] == .bool(true) ? "1" : "0"]
            }
            XCTAssertEqual(f.duels.map { [$0.nom, $0.ecart, String($0.part), $0.moi, $0.lui, $0.moiGagne ? "1" : "0", $0.luiGagne ? "1" : "0"] }, ds, "\(ou) : duels")
            duels += ds.count
            // Ses dernières séances.
            let ss = a["seances"]?.liste ?? []
            XCTAssertEqual(f.seances.count, ss.count, "\(ou) : nombre de séances")
            for (x, y) in zip(f.seances, ss) {
                let t = y.liste ?? []
                XCTAssertEqual(x.titre, t[0].texte, "\(ou) : titre")
                XCTAssertEqual(x.record, t[1] == .bool(true), "\(ou) : record de la séance « \(x.titre) »")
                XCTAssertEqual(x.infos, t[2].texte, "\(ou) : infos de « \(x.titre) »")
                XCTAssertEqual(x.exos.map { [$0.nom, $0.meilleure, $0.series] }, (t[3].liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(ou) : exercices de « \(x.titre) »")
                XCTAssertEqual(x.plus.isEmpty ? nil : x.plus, t[4].texte, "\(ou) : exercices en plus de « \(x.titre) »")
                seances += 1
                if x.record { avecRecord += 1 }
            }
        }
        print("Face à face : \(records) records, \(duels) duels, \(muscles) muscles, \(seances) séances (\(avecRecord) avec record)")
        XCTAssertGreaterThan(records, 20)
        XCTAssertGreaterThan(duels, 30)
        XCTAssertGreaterThan(muscles, 30)
        XCTAssertGreaterThan(avecRecord, 10)
    }
}
