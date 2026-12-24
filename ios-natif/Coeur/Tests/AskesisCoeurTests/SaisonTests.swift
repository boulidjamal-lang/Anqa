import XCTest
@testable import AskesisCoeur

/// Le passe de saison du cœur Swift est celui de l'appli web (Tests/generer-saison.js).
final class SaisonTests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private func calculs(_ m: JSONValeur, jour: String) throws -> Calculs {
        let fuseau = try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? ""))
        return Calculs(journees: m["journees"]?.objet ?? [:], profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                       aujourdHui: jour, accesPro: m["accesPro"]?.bool ?? true, fuseau: fuseau)
    }

    func testLePasseDeSaisonEstCeluiDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("saison")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        var xp = 0, defis = 0, passees = 0, semaines = 0
        let cas = v["cas"]?.liste ?? []
        for (k, a) in cas.enumerated() {
            let m = mondes[Int(a["monde"]?.nombre ?? 0)]
            let jour = a["aujourdHui"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(jour))"
            let c = try calculs(m, jour: jour)
            let p = c.passeSaison()
            XCTAssertEqual(p.saison.id, a["saison"]?.texte, ou)
            XCTAssertEqual(p.saison.debut, a["debut"]?.texte, ou)
            XCTAssertEqual(p.saison.fin, a["fin"]?.texte, ou)
            XCTAssertEqual(p.saison.nom, a["nom"]?.texte, ou)
            XCTAssertEqual(p.xp, Int(a["xp"]?.nombre ?? -1), "\(ou) : XP")
            XCTAssertEqual(p.palier, Int(a["palier"]?.nombre ?? -1), "\(ou) : palier")
            XCTAssertEqual(p.reste, Int(a["reste"]?.nombre ?? -1), "\(ou) : jours restants")
            let d = a["detail"]
            XCTAssertEqual(p.detail.muscu, Int(d?["muscu"]?.nombre ?? -1), "\(ou) : muscu")
            XCTAssertEqual(p.detail.cardio, Int(d?["cardio"]?.nombre ?? -1), "\(ou) : cardio")
            XCTAssertEqual(p.detail.record, Int(d?["record"]?.nombre ?? -1), "\(ou) : records")
            XCTAssertEqual(p.detail.journee, Int(d?["journee"]?.nombre ?? -1), "\(ou) : journées notées")
            XCTAssertEqual(p.detail.eau, Int(d?["eau"]?.nombre ?? -1), "\(ou) : eau")
            XCTAssertEqual(p.detail.pesee, Int(d?["pesee"]?.nombre ?? -1), "\(ou) : pesées")
            XCTAssertEqual(p.detail.defiSemaine, Int(d?["defiSemaine"]?.nombre ?? -1), "\(ou) : défis de la semaine")
            XCTAssertEqual(p.detail.defiGymbro, 0, ou)
            let attendue = a["semaine"]?.liste
            XCTAssertEqual(p.semaine?.count, attendue?.count, "\(ou) : trois défis")
            for (x, y) in zip(p.semaine ?? [], attendue ?? []) {
                XCTAssertEqual(x.cle, y["cle"]?.texte, ou)
                XCTAssertEqual(x.nom, y["nom"]?.texte, ou)
                XCTAssertEqual(x.but, Int(y["but"]?.nombre ?? -1), ou)
                XCTAssertEqual(x.fait, Int(y["fait"]?.nombre ?? -1), "\(ou) : \(x.cle)")
                XCTAssertEqual(x.ok, y["ok"]?.bool, "\(ou) : \(x.cle) réussi")
                if x.ok { defis += 1 }
            }
            let anciennes = c.saisonsPassees()
            let voulues = a["passees"]?.liste ?? []
            XCTAssertEqual(anciennes.map(\.saison.id), voulues.map { $0["id"]?.texte ?? "" }, "\(ou) : saisons passées")
            for (x, y) in zip(anciennes, voulues) {
                XCTAssertEqual(x.palier, Int(y["palier"]?.nombre ?? -1), "\(ou) : palier de \(x.saison.id)")
                XCTAssertEqual(x.xp, Int(y["xp"]?.nombre ?? -1), "\(ou) : XP de \(x.saison.id)")
            }
            XCTAssertEqual(c.palierMax(p, passees: anciennes), Int(a["palierMax"]?.nombre ?? -1), "\(ou) : meilleur palier")
            xp += p.xp
            passees += anciennes.count
            semaines += p.semaine == nil ? 0 : 1
        }
        print("Passe de saison : \(cas.count) cas, \(xp) XP en tout, \(defis) défis réussis, \(passees) saisons passées")
        XCTAssertGreaterThanOrEqual(cas.count, 300)
        XCTAssertGreaterThan(defis, 30)
        XCTAssertGreaterThan(passees, 200)
        XCTAssertEqual(semaines, cas.count)
    }

    func testLesSaisons() throws {
        let s = Saison.de("2026-12-31")
        XCTAssertEqual(s.id, "2026-6")
        XCTAssertEqual(s.nom, "Forge")
        XCTAssertEqual(s.debut, "2026-11-01")
        XCTAssertEqual(s.fin, "2026-12-31")
        let n = Saison.de("2027-01-01")
        XCTAssertEqual(n.id, "2027-1")
        XCTAssertEqual(n.fin, "2027-02-28")
        XCTAssertEqual(Saison.de("2028-02-29").fin, "2028-02-29", "février d'une année bissextile")
        XCTAssertEqual(Saison.parId("2026-4")?.debut, "2026-07-01")
        XCTAssertEqual(Saison.parId("2026-4")?.nom, "Canicule")
        XCTAssertNil(Saison.parId("2026-7"))
        XCTAssertNil(Saison.parId("26-1"))
        XCTAssertNil(Saison.parId("2026-1-1"))
        XCTAssertNil(Saison.parId(""))
        XCTAssertEqual(PasseSaisonRegles.recompenses.count, 10)
    }

    func testUneSaisonSansRienEstAZero() {
        let c = Calculs(journees: [:], profil: [:], programmes: [], seances: [], aujourdHui: "2026-03-18", fuseau: TimeZone(identifier: "UTC")!)
        let p = c.passeSaison()
        XCTAssertEqual(p.xp, 0)
        XCTAssertEqual(p.palier, 0)
        XCTAssertEqual(p.pourcentage, 2, "la barre garde toujours un trait")
        XCTAssertEqual(p.xpAvantSuivant, 250)
        XCTAssertEqual(p.reste, 44)
        XCTAssertEqual(p.semaine?.count, 3)
        XCTAssertEqual(p.semaine?.prefix(2).map(\.cle), ["muscu", "journees"])
        XCTAssertEqual(p.semaine?.allSatisfy { $0.fait == 0 && !$0.ok }, true)
        XCTAssertTrue(c.saisonsPassees().isEmpty)
        XCTAssertEqual(p.prochaineRecompense?.nom, "Cadre Bronze")
    }
}

/// Le passe de saison à l'écran : les bilans, et le bilan d'une saison qui vient de se terminer.
final class ModeleSaisonTests: XCTestCase {
    @MainActor
    func testLeBilanDUneSaison() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-saison-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let m = ModeleSaison(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(m.passe.saison.id, Saison.de(a.aujourdHui()).id)
        XCTAssertEqual(m.passe.semaine?.count, 3)
        let b = try XCTUnwrap(m.bilan(m.passe.saison))
        XCTAssertTrue(b.enCours)
        XCTAssertEqual(b.chiffres.map(\.libelle).count, 6)
        XCTAssertEqual(b.xp, m.passe.xp)
        XCTAssertEqual(b.recompenses.count, m.passe.palier / 5)
        // Chaque chiffre est l'XP d'un geste divisée par son gain.
        let d = m.passe.detail
        XCTAssertEqual(b.chiffres[0].valeur, String(Int(MathJS.arrondi(Double(d.muscu) / 100))))
        XCTAssertTrue(b.chiffres[4].valeur.hasPrefix("\(d.defiSemaine / 150) / "), b.chiffres[4].valeur)
        XCTAssertEqual(b.prochaine?.hasPrefix("Prochaine : "), true)
        let ancienne = Saison.de(Jours.decaler(m.passe.saison.debut, -1))
        let bp = try XCTUnwrap(m.bilan(ancienne))
        XCTAssertFalse(bp.enCours)
        XCTAssertNil(bp.prochaine)
        XCTAssertFalse(bp.periode.isEmpty)
    }

    @MainActor
    func testLeBilanDeLaSaisonPasseeSAfficheUneFois() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-saison-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let premiere = ModeleSaison(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertNil(premiere.bilanAMontrer, "la toute première fois, rien n'est fêté")
        // L'appli a été vue pour la dernière fois pendant la saison d'avant.
        let avant = Saison.de(Jours.decaler(premiere.passe.saison.debut, -1))
        a.ecrireFichierTexte(avant.id, a.fichierSaisonVue)
        let m = ModeleSaison(application: a, fuseau: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(m.bilanAMontrer?.id, avant.id)
        // Rouvert sans l'avoir vu : il attend toujours.
        XCTAssertEqual(ModeleSaison(application: a, fuseau: TimeZone(identifier: "UTC")!).bilanAMontrer?.id, avant.id)
        m.bilanVu()
        XCTAssertNil(m.bilanAMontrer)
        XCTAssertNil(ModeleSaison(application: a, fuseau: TimeZone(identifier: "UTC")!).bilanAMontrer)
    }

    /// Le détail d'un défi dit ce qu'il reste à faire, au singulier comme au pluriel.
    func testCeQuIlResteAUnDefi() {
        func suite(_ cle: String, _ fait: Int, _ but: Int) -> String { DefiSemaine(cle: cle, nom: "", court: "", but: but, fait: fait).suite }
        XCTAssertEqual(suite("muscu", 0, 3), "Encore 3 séances d'ici dimanche soir")
        XCTAssertEqual(suite("muscu", 2, 3), "Encore 1 séance d'ici dimanche soir")
        XCTAssertEqual(suite("cardio", 1, 2), "Encore 1 séance d'ici dimanche soir")
        XCTAssertEqual(suite("journees", 2, 5), "Encore 3 journées à noter d'ici dimanche soir")
        XCTAssertEqual(suite("eau", 3, 4), "Encore 1 jour avec ton eau atteinte d'ici dimanche soir")
        XCTAssertEqual(suite("pesee", 1, 3), "Encore 2 pesées d'ici dimanche soir")
        XCTAssertEqual(suite("eau", 4, 4), "Relevé cette semaine, bravo\u{a0}!")
        XCTAssertEqual(suite("eau", 6, 4), "Relevé cette semaine, bravo\u{a0}!")
    }
}
