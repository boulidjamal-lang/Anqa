import XCTest
@testable import AskesisCoeur

/// Le coach du jour du cœur Swift dit ce que dit celui de l'appli web, mot pour mot (Tests/generer-coach.js).
final class CoachTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLeTexteDuCoachSeLitAvecSonGras() {
        let c = ConstatCoach(cle: "x", prio: 1, icone: "repas", texte: "Il te reste <b>1\u{202f}854\u{a0}kcal</b> &amp; <b>Poulet &lt;rôti&gt;</b> d&#39;hier.", action: nil)
        XCTAssertEqual(c.segments, [.init(texte: "Il te reste ", gras: false), .init(texte: "1\u{202f}854\u{a0}kcal", gras: true), .init(texte: " & ", gras: false),
                                    .init(texte: "Poulet <rôti>", gras: true), .init(texte: " d'hier.", gras: false)])
        XCTAssertEqual(c.texteBrut, "Il te reste 1\u{202f}854\u{a0}kcal & Poulet <rôti> d'hier.")
    }

    /// Le bouton de la carte de l'écran Jour : deux mots, et rien quand l'écran l'a déjà (ajouter un repas, boire).
    func testLeRaccourciDeLaCarte() {
        XCTAssertNil(ActionCoach(libelle: "Ajouter un repas", geste: .ajouterAuRepas("lunch")).raccourci)
        XCTAssertNil(ActionCoach(libelle: "+250 ml d'eau", geste: .boireEau(250)).raccourci)
        XCTAssertEqual(ActionCoach(libelle: "Voir la séance Haut du corps", geste: .apercuProgramme(.nombre(1))).raccourci, "Voir la séance")
        XCTAssertEqual(ActionCoach(libelle: "Pas de séance aujourd'hui", geste: .retirerSeanceDuJour).raccourci, "Retirer la séance")
        XCTAssertEqual(ActionCoach(libelle: "Me peser", geste: .peser).raccourci, "Me peser")
        let sansCourt = ConstatCoach(cle: "eau", prio: 1, icone: "eau", texte: "Pense à boire.", action: nil)
        XCTAssertEqual(sansCourt.enBref, sansCourt, "un texte déjà court reste tel quel")
    }

    func testLeCoachDuJourEstCeluiDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("coach")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var constats = 0, parRegle: [String: Int] = [:], echecs = 0, enBref: [String: String] = [:]
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let auj = a["aujourdHui"]?.texte ?? "", jour = a["jour"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj), jour affiché \(jour), \(Int(a["heure"]?.nombre ?? 0)) h)"
            let scenario = a["scenario"] ?? .nul
            var journees = m["journees"]?.objet ?? [:]
            // Ce que le relevé a posé sur les jours (eau, pas, repas) : `Object.assign(getDay(d), …)`.
            for (d, ajout) in scenario["injections"]?.objet ?? [:] {
                var j = journees[d]?.objet ?? ["weight": .nul, "goal": .nul, "steps": 0, "workouts": [], "meals": ["breakfast": [], "lunch": [], "snack": [], "dinner": []]]
                for (cle, valeur) in ajout.objet ?? [:] { j[cle] = valeur }
                journees[d] = .objet(j)
            }
            // Les repas du jour remis à l'échelle par le relevé.
            if let finaux = a["repasFinaux"], finaux != .nul, var j = journees[jour]?.objet ?? Optional(["weight": .nul, "goal": .nul, "steps": 0, "workouts": [], "meals": .nul]) {
                j["meals"] = finaux
                journees[jour] = .objet(j)
            }
            var profil = m["profil"]?.objet ?? [:]
            if let vise = scenario["poidsVise"]?.nombre, vise > 0 { profil["poidsVise"] = .nombre(vise) }
            let fuseau = TimeZone(identifier: m["fuseau"]?.texte ?? "UTC") ?? .gmt
            let programmes = m["programmes"]?.liste ?? [], seances = (scenario["clones"]?.liste ?? []) + (m["seances"]?.liste ?? [])
            let c = Calculs(journees: journees, profil: profil, programmes: programmes, seances: seances, aujourdHui: auj, accesPro: m["accesPro"]?.bool ?? true, fuseau: fuseau)
            let carnet = Carnet(programmes: programmes, historique: seances, profil: profil, biblio: Bibliotheque())
            let aliments = Habitudes(journees: journees, profil: profil).aliments
            let active = scenario["seanceActive"].flatMap { $0 == .nul ? nil : $0 }
            let contexte = ContexteCoach(jour: jour, carnet: carnet, aliments: aliments, recettesPerso: scenario["recettesPerso"]?.liste ?? [],
                                         maintenant: Date(timeIntervalSince1970: (a["instant"]?.nombre ?? 0) / 1000),
                                         pseudo: scenario["pseudo"]?.texte, seanceActive: active)
            let obtenus = c.constatsCoach(contexte), attendus = a["constats"]?.liste ?? []
            var ok = obtenus.count == attendus.count
            if !ok { XCTFail("\(ou) : \(obtenus.map(\.cle)) au lieu de \(attendus.compactMap { $0["cle"]?.texte })"); echecs += 1; continue }
            for (x, y) in zip(obtenus, attendus) {
                let attenduAction = y["action"] ?? .nul
                if x.cle != y["cle"]?.texte || x.prio != Int(y["prio"]?.nombre ?? -1) || x.icone != y["icone"]?.texte || x.texte != y["texte"]?.texte
                    || x.action?.libelle != attenduAction["libelle"]?.texte || x.action?.faire != attenduAction["faire"]?.texte {
                    var ecart = ""
                    if x.cle != y["cle"]?.texte { ecart += " clé" }
                    if x.prio != Int(y["prio"]?.nombre ?? -1) { ecart += " priorité \(x.prio) au lieu de \(y["prio"]?.nombre ?? -1)" }
                    if x.icone != y["icone"]?.texte { ecart += " icône" }
                    if x.texte != y["texte"]?.texte {
                        let a = Array(x.texte.unicodeScalars), b = Array((y["texte"]?.texte ?? "").unicodeScalars)
                        let i = (0..<Swift.min(a.count, b.count)).first { a[$0] != b[$0] } ?? Swift.min(a.count, b.count)
                        ecart += " texte (1re différence au signe \(i) : \(i < a.count ? String(format: "U+%04X", a[i].value) : "fin") au lieu de \(i < b.count ? String(format: "U+%04X", b[i].value) : "fin"))"
                    }
                    if x.action?.libelle != attenduAction["libelle"]?.texte || x.action?.faire != attenduAction["faire"]?.texte { ecart += " action" }
                    XCTFail("\(ou), \(x.cle) :\(ecart)\n  obtenu  \(x.texte) | \(x.action?.libelle ?? "-") | \(x.action?.faire ?? "-")\n  attendu \(y["texte"]?.texte ?? "?") | \(attenduAction["libelle"]?.texte ?? "-") | \(attenduAction["faire"]?.texte ?? "-")")
                    ok = false
                }
                constats += 1
                parRegle[x.cle, default: 0] += 1
                // Sa version courte, celle de la carte de l'écran Jour : la même idée, deux lignes au plus.
                let bref = x.enBref, dit = bref.texteBrut
                XCTAssertLessThanOrEqual(dit.count, x.texteBrut.count, "\(ou), \(x.cle) : \(dit)")
                XCTAssertEqual(bref.texte.components(separatedBy: "<b>").count, bref.texte.components(separatedBy: "</b>").count, dit)
                XCTAssertTrue(".!?".contains(dit.last ?? " "), "\(x.cle) : \(dit)")
                XCTAssertFalse(dit.contains("undefined") || dit.contains("  ") || dit.contains("<"), "\(x.cle) : \(dit)")
                XCTAssertEqual(bref.action, x.action)
                if dit.count > (enBref[x.cle]?.count ?? 0) { enBref[x.cle] = dit }
            }
            if !ok { echecs += 1; if echecs >= 12 { break } }
        }
        print("Coach : \(cas.count) cas, \(constats) constats — " + parRegle.keys.sorted().map { "\($0) \(parRegle[$0]!)" }.joined(separator: ", "))
        print("En bref, le plus long de chaque règle :\n" + enBref.sorted { $0.value.count > $1.value.count }.map { "  \($0.value.count) \($0.key) : \($0.value)" }.joined(separator: "\n"))
        XCTAssertLessThanOrEqual(enBref.values.map(\.count).max() ?? 0, 100, "la carte tient en deux ou trois lignes, noms compris")
        XCTAssertGreaterThan(cas.count, 300)
        for regle in ["vide", "eau", "proteines", "seance", "seance-faite", "reprise", "poids", "pesee", "cardio", "volume", "pas", "depassement", "rythme", "serie"] {
            XCTAssertGreaterThan(parRegle[regle] ?? 0, 3, "la règle « \(regle) » n'est pas assez couverte")
        }
    }
}
