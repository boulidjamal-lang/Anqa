import XCTest
@testable import AskesisCoeur

/// « Mes séances prévues » du cœur Swift est celui de l'appli web (Tests/generer-seances-prevues.js) : les mêmes textes, et les mêmes
/// réglages dans le profil après chaque geste.
final class SeancesPrevuesTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLEcranEtLesGestesSontCeuxDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("seances-prevues")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var gestes = 0, avecLigne = 0, exceptionsPosees = 0
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let jour = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(jour), gestes \(a["gestes"]?.canonique ?? ""))"
            let fuseau = TimeZone(identifier: m["fuseau"]?.texte ?? "UTC") ?? .gmt
            var profil = m["profil"]?.objet ?? [:]
            let journees = m["journees"]?.objet ?? [:], programmes = m["programmes"]?.liste ?? [], seances = m["seances"]?.liste ?? []
            let acces = m["accesPro"]?.bool ?? true
            func calculs(_ p: [String: JSONValeur]) -> Calculs {
                Calculs(journees: journees, profil: p, programmes: programmes, seances: seances, aujourdHui: jour, accesPro: acces, fuseau: fuseau)
            }
            // Les gestes, dans l'ordre : chacun relit les habitudes du profil qu'ils viennent de changer.
            for g in a["gestes"]?.liste ?? [] {
                let t = g.liste ?? []
                let c = calculs(profil)
                switch t[0].texte ?? "" {
                case "mode": c.choisirModeSeances(t[1].texte ?? "", profil: &profil)
                case "jour": c.basculerJourSeance(Int(t[1].nombre ?? 0), profil: &profil)
                case "programme": c.choisirProgrammeJour(Int(t[1].nombre ?? 0), t[2].texte ?? "", profil: &profil)
                case "aujourdhui": Calculs.definirSeanceDuJour(t[1] == .bool(true), profil: &profil, aujourdHui: jour) { calculs($0) }
                default: XCTFail("geste inconnu")
                }
                gestes += 1
            }
            // Le profil que le web garde après ces gestes (rien : jamais touché).
            let attenduProfil = a["profil"] ?? .nul
            if attenduProfil == .nul {
                XCTAssertNil(profil["seancesPrevues"], "\(ou) : profil")
            } else {
                XCTAssertEqual(profil["seancesPrevues"], attenduProfil, "\(ou) : profil")
                if attenduProfil["exceptions"] != nil { exceptionsPosees += 1 }
            }
            let c = calculs(profil)
            // Les séances prévues, d'après les nouveaux réglages.
            let prevues = c.prochainesSeances(7).map { "\($0.date)|\($0.source)|\(Int(MathJS.arrondi($0.kcal)))" }
            let attendues = (a["prevues"]?.liste ?? []).map { t in "\(t.liste?[0].texte ?? "")|\(t.liste?[1].texte ?? "")|\(Int(t.liste?[2].nombre ?? -1))" }
            XCTAssertEqual(prevues, attendues, "\(ou) : séances prévues")
            // L'écran.
            let e = c.ecranSeancesPrevues()
            let faite = c.seanceMuscuFaite(jour)
            var titres: [String] = []
            if e.aujourdHui != nil && !faite { titres.append("Aujourd'hui") }
            if !e.avenir.isEmpty { titres.append("À venir") }
            titres.append("Jours de séance")
            if !e.programmesJours.isEmpty { titres.append("Programme de chaque jour") }
            XCTAssertEqual(titres, (a["titres"]?.liste ?? []).compactMap { $0.texte }, "\(ou) : titres")
            var notes = [e.noteAujourdHui]
            if !e.note.isEmpty { notes.append(e.note) }
            if !e.programmesJours.isEmpty { notes.append(EcranSeancesPrevues.notePrograms) }
            XCTAssertEqual(notes, (a["notes"]?.liste ?? []).compactMap { $0.texte }, "\(ou) : notes")
            XCTAssertEqual(e.actionAujourdHui.map { [$0] } ?? [], (a["actions"]?.liste ?? []).compactMap { $0.texte }, "\(ou) : bouton d'aujourd'hui")
            var lignes = e.aujourdHui.map { [$0] } ?? []
            lignes += e.avenir
            let attenduesLignes = a["lignes"]?.liste ?? []
            XCTAssertEqual(lignes.count, attenduesLignes.count, "\(ou) : nombre de séances")
            for (x, y) in zip(lignes, attenduesLignes) {
                XCTAssertEqual(x.jour, y["jour"]?.texte, "\(ou) : jour")
                XCTAssertEqual(x.heure, y["heure"]?.texte, "\(ou) : heure")
                XCTAssertEqual(x.nom, y["nom"]?.texte, "\(ou) : nom")
                XCTAssertEqual(x.detail, y["detail"]?.texte, "\(ou) : détail")
                XCTAssertEqual(x.kcal, y["kcal"]?.texte, "\(ou) : kcal")
                XCTAssertEqual(x.date == jour, y["duJour"] == .bool(true), "\(ou) : séance du jour")
            }
            if !lignes.isEmpty { avecLigne += 1 }
            // Les sept boutons des jours (mode « choisis »), et le programme de chaque jour.
            let boutons = a["jours"]?.liste ?? []
            if e.mode == "jours" {
                XCTAssertEqual(boutons.count, 7, ou)
                let actifs = boutons.enumerated().filter { $0.element["actif"] == .bool(true) }.map { Calculs.ordreJours[$0.offset] }
                XCTAssertEqual(actifs, e.jours, "\(ou) : jours choisis")
            } else {
                XCTAssertTrue(boutons.isEmpty, ou)
            }
            let progs = a["programmes"]?.liste ?? []
            XCTAssertEqual(e.programmesJours.count, progs.count, "\(ou) : menus des programmes")
            for (x, y) in zip(e.programmesJours, progs) {
                XCTAssertEqual(x.nomJour, y["nom"]?.texte, "\(ou) : jour du menu")
                let options = y["options"]?.liste ?? []
                XCTAssertEqual(options.count, e.programmes.count + 1, "\(ou) : options")
                XCTAssertEqual(options.first?["texte"]?.texte, x.libelleAuto, "\(ou) : Auto")
                let choisie = options.first { $0["choisi"] == .bool(true) }?["valeur"]?.texte ?? ""
                // Rien de choisi : le premier choix (Auto) est celui du menu.
                XCTAssertEqual(x.choisi ?? "", choisie, "\(ou) : programme choisi")
                XCTAssertEqual(options.dropFirst().compactMap { $0["valeur"]?.texte }, e.programmes.map(\.id), "\(ou) : programmes proposés")
            }
        }
        print("Séances prévues : \(cas.count) cas, \(gestes) gestes, \(avecLigne) avec des séances, \(exceptionsPosees) avec des exceptions")
        XCTAssertGreaterThan(cas.count, 300)
        XCTAssertGreaterThan(gestes, 300)
        XCTAssertGreaterThan(avecLigne, 100)
    }
}
