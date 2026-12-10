import XCTest
@testable import AskesisCoeur

/// L'assistant « Programme par IA » du cœur Swift est celui de l'appli web (Tests/generer-programme-ia.js).
final class ProgrammeIATests: XCTestCase {
    private func releve(_ nom: String) throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private func lisse(_ t: String) -> String {
        t.replacingOccurrences(of: "\u{a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    private func reponses(_ rep: JSONValeur, charges auto: [[String]]) -> ReponsesProgrammeIA {
        var r = ReponsesProgrammeIA()
        // Les charges pré-remplies, puis ce que la personne a écrit par-dessus.
        for (i, a) in auto.enumerated() where i < r.charges.count { r.charges[i].kg = a[0]; r.charges[i].reps = a[1] }
        for (i, c) in (rep["charges"]?.liste ?? []).enumerated() where i < r.charges.count {
            guard let l = c.liste else { continue }
            r.charges[i].kg = l[0].texte ?? ""
            r.charges[i].reps = l[1].texte ?? ""
        }
        r.objectif = rep["objectif"]?.texte
        r.echeance = rep["echeance"]?.texte ?? ""
        r.phrase = rep["phrase"]?.texte ?? ""
        r.niveau = rep["niveau"]?.texte
        let jours = Set((rep["jours"]?.liste ?? []).compactMap(\.texte))
        r.jours = ProgrammeIA.jours.map(\.cle).filter { jours.contains($0) }
        if let d = rep["duree"], !d.estNul, let n = d.nombre { r.duree = Int(n) }
        r.split = rep["split"]?.texte
        let complet = rep["salleComplete"]?.bool == true
        let materiels = Set((rep["materiels"]?.liste ?? []).compactMap(\.texte))
        r.materiels = complet ? Bibliotheque.materiels.map(\.cle) : Bibliotheque.materiels.map(\.cle).filter { materiels.contains($0) }
        for g in rep["gestes"]?.liste ?? [] { if let l = g.liste, let a = l[0].texte, let b = l[1].texte { r.choisirPriorite(a, b) } }
        r.inclure = rep["inclure"]?.texte ?? ""
        r.exclure = rep["exclure"]?.texte ?? ""
        r.sommeil = rep["sommeil"]?.texte
        r.stress = rep["stress"]?.texte
        let limites = (rep["limites"]?.liste ?? []).compactMap(\.texte)
        r.limites = ProgrammeIA.limitesProposees.filter { limites.contains($0) && $0 != "aucune" }
        r.notes = rep["notes"]?.texte ?? ""
        return r
    }

    func testLAssistantEstCeluiDeLAppliWeb() throws {
        let tous = try releve("calculs"), v = try releve("programme-ia")
        XCTAssertEqual(v["appli_calculs"]?.texte, tous["appli_web"]?.texte, "les comptes viennent de la même version de calculs.json")
        let mondes = try XCTUnwrap(tous["mondes"]?.liste)
        let cas = v["cas"]?.liste ?? []
        var envoyes = 0, avecProgrammes = 0, erreurs = 0, arretes = 0, preremplis = 0, plusieurs = 0
        // La liste d'exercices de la salle complète.
        let plein = try XCTUnwrap(v["catalogue"]?.texte)
        let bibliotheque = Bibliotheque()
        XCTAssertEqual(bibliotheque.exercices.map { "\($0.id)|\($0.nom)|\(Bibliotheque.nomGroupe($0.groupe))|\(Bibliotheque.nomMateriel($0.materiel))" }.joined(separator: "\n"), plein, "la liste d'exercices")
        for (k, c) in cas.enumerated() {
            let m = mondes[Int(c["monde"]?.nombre ?? 0)]
            let fuseau = try XCTUnwrap(TimeZone(identifier: m["fuseau"]?.texte ?? ""))
            let auj = c["auj"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(m["fuseau"]?.texte ?? ""), \(auj))"
            let calculs = Calculs(journees: m["journees"]?.objet ?? [:], profil: m["profil"]?.objet ?? [:], programmes: m["programmes"]?.liste ?? [], seances: m["seances"]?.liste ?? [],
                                  aujourdHui: auj, accesPro: m["accesPro"]?.bool ?? true, fuseau: fuseau)
            let carnet = Carnet(programmes: m["programmes"]?.liste ?? [], historique: m["seances"]?.liste ?? [], profil: m["profil"]?.objet ?? [:], biblio: bibliotheque)

            // Les charges pré-remplies.
            var vides = ProgrammeIA.charges.map { ReponsesProgrammeIA.Charge(cle: $0.cle, nom: $0.nom) }
            let auto = ProgrammeIA.preremplir(&vides, carnet: carnet, aujourdHui: auj)
            let attenduesAuto = (c["chargesAuto"]?.liste ?? []).map { ($0.liste ?? []).map { $0.texte ?? "?" } }
            XCTAssertEqual(vides.map { [$0.kg, $0.reps] }, attenduesAuto, "\(ou) : charges pré-remplies")
            XCTAssertEqual(auto > 0, !(c["chargesAutoNote"]?.texte ?? "").isEmpty, ou)
            if auto > 0 { preremplis += 1 }

            let r = reponses(c["rep"] ?? .nul, charges: attenduesAuto)
            // Ce que le formulaire relit.
            let lues = c["lues"]
            XCTAssertEqual(ProgrammeIA.jours.map(\.cle).filter { r.jours.contains($0) }, (lues?["jours"]?.liste ?? []).compactMap(\.texte), ou)
            XCTAssertEqual(r.priorites, (lues?["priorites"]?.liste ?? []).compactMap(\.texte), "\(ou) : priorités")
            XCTAssertEqual(r.maintenir, (lues?["maintenir"]?.liste ?? []).compactMap(\.texte), "\(ou) : à maintenir")
            XCTAssertEqual(r.limites, (lues?["limites"]?.liste ?? []).compactMap(\.texte), ou)
            XCTAssertEqual(r.duree, lues?["duree"]?.nombre.map { Int($0) }, ou)
            let materielsLus = (lues?["materiels"]?.liste ?? []).compactMap(\.texte)
            XCTAssertEqual(r.materiels, materielsLus, ou)

            // Le récapitulatif.
            let recap = ProgrammeIA.recapitulatif(r)
            let webRecap = c["recap"]?.liste ?? []
            XCTAssertEqual(recap.count, webRecap.count, ou)
            for (b, w) in zip(recap, webRecap) {
                let t = w.liste ?? []
                XCTAssertEqual("iaProgAller(\(b.etape))", t[0].texte, ou)
                XCTAssertEqual(lisse(b.titre), t[1].texte, ou)
                XCTAssertEqual(lisse(b.texte), t[2].texte, "\(ou) : \(b.titre)")
            }

            // La consigne.
            let appel = c["appel"].flatMap { $0.estNul ? nil : $0 }
            let preparation = ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet)
            switch preparation {
            case .failure(let e):
                arretes += 1
                XCTAssertNil(appel, "\(ou) : rien ne devait partir")
                switch e {
                case .manque(let etape, let message):
                    XCTAssertEqual((c["etapeVisible"]?.liste ?? []).compactMap { $0.nombre.map { Int($0) } }, [etape], ou)
                    XCTAssertEqual((c["erreursEtapes"]?.liste ?? [])[etape - 1].texte, message, ou)
                case .aucunExercice:
                    XCTAssertEqual(c["erreur"]?.texte, "Aucun exercice ne correspond au matériel sélectionné.", ou)
                }
            case .success(let p):
                envoyes += 1
                let a = try XCTUnwrap(appel, "\(ou) : une consigne devait partir")
                XCTAssertEqual(a["type"]?.texte, "programme", ou)
                XCTAssertEqual(p.catalogue.map { String($0.split(separator: "|", omittingEmptySubsequences: false)[0]) }, (a["catalogue"]?.liste ?? []).compactMap(\.texte), "\(ou) : exercices permis")
                let sansCatalogue = p.consigne.replacingOccurrences(of: p.catalogue.joined(separator: "\n"), with: "⟦catalogue⟧")
                let attendue = a["consigne"]?.texte ?? ""
                if sansCatalogue != attendue {
                    let x = sansCatalogue.components(separatedBy: "\n"), y = attendue.components(separatedBy: "\n")
                    let i = zip(x, y).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? Swift.min(x.count, y.count)
                    XCTFail("\(ou) : consigne, ligne \(i + 1) :\n  swift « \(i < x.count ? x[i] : "∅") »\n  web   « \(i < y.count ? y[i] : "∅") »")
                }
                // Ce que la page fait de la réponse.
                let reponse = c["reponseEnvoyee"]?.texte ?? ""
                if reponse == "__erreur__" || c["erreur"]?.texte == "Erreur Gemini : boom" {
                    erreurs += 1
                    XCTAssertEqual(c["erreur"]?.texte, "Erreur Gemini : boom", ou)
                    continue
                }
                let lecture = ProgrammeIA.lire(reponse, idsValides: p.idsValides)
                let proposes = c["proposes"].flatMap { $0.estNul ? nil : $0 }
                XCTAssertEqual(lecture != nil, proposes != nil, "\(ou) : programmes lus")
                if lecture == nil {
                    erreurs += 1
                    XCTAssertEqual(c["erreur"]?.texte, "L'IA n'a pas renvoyé de programme exploitable. Réessaie, ou ajuste tes réponses.", ou)
                    continue
                }
                avecProgrammes += 1
                let l = try XCTUnwrap(lecture), web = proposes?.liste ?? []
                XCTAssertEqual(l.propositions.count, web.count, ou)
                for (x, y) in zip(l.propositions, web) {
                    XCTAssertEqual(x.nom, y["nom"]?.texte, ou)
                    let exos = y["exercices"]?.liste ?? []
                    XCTAssertEqual(x.exercices.count, exos.count, "\(ou) : \(x.nom)")
                    for (e, w) in zip(x.exercices, exos) {
                        let s = w["series"]?.liste ?? []
                        XCTAssertEqual(e.exerciceId, w["exerciceId"]?.texte, ou)
                        XCTAssertEqual(e.series, s.count, ou)
                        XCTAssertEqual(Double(e.reps), s.first?["reps"]?.nombre, ou)
                        XCTAssertEqual(e.poids, s.first?["poids"].flatMap { $0.estNul ? nil : $0.nombre }, ou)
                        XCTAssertEqual(e.plage, w["plage"]?.texte, ou)
                    }
                }
                XCTAssertEqual(l.explication, (c["explication"]?.liste ?? []).compactMap(\.texte), "\(ou) : explication")
                XCTAssertEqual((c["pourquoi"]?.liste ?? []).compactMap(\.texte), l.explication, ou)
                if l.propositions.count > 1 { plusieurs += 1 }
                // L'aperçu.
                let apercu = c["apercu"]?.liste ?? []
                for (x, w) in zip(l.propositions, apercu) {
                    let t = w.liste ?? []
                    XCTAssertEqual(lisse(x.nom), t[0].texte, ou)
                    XCTAssertEqual(x.exercices.map { lisse(ProgrammeIA.ligne($0, carnet: carnet)) }, (t[1].liste ?? []).compactMap(\.texte), "\(ou) : aperçu de \(x.nom)")
                }
                // Les séries par semaine, tous les programmes puis sans le premier.
                func compare(_ retenus: [ProgrammeIA.Proposition], _ web: JSONValeur?, _ nom: String) {
                    guard let web, let vol = ProgrammeIA.resumeVolume(retenus, seances: Int(c["seances"]?.nombre ?? 1), carnet: carnet) else { return XCTFail("\(ou) : \(nom)") }
                    XCTAssertEqual(lisse(vol.titre + " " + vol.total), web["titre"]?.texte, "\(ou) : \(nom)")
                    XCTAssertEqual(lisse(vol.note), web["note"]?.texte, "\(ou) : \(nom)")
                    let lignes = web["lignes"]?.liste ?? []
                    XCTAssertEqual(vol.lignes.count, lignes.count, "\(ou) : \(nom)")
                    for (x, w) in zip(vol.lignes, lignes) {
                        let t = w.liste ?? []
                        XCTAssertEqual([lisse(x.nom), lisse(x.resume), lisse(x.phrase)], t.map { $0.texte ?? "?" }, "\(ou) : \(nom)")
                    }
                }
                compare(l.propositions, c["volume"], "volume")
                if l.propositions.count > 1 { compare(Array(l.propositions.dropFirst()), c["volumeSans0"], "volume sans le premier") }
                // L'ajout : les programmes cochés, tels qu'ils rejoignent le compte.
                let decoche = l.propositions.count > 1 && c["rep"]?["decocher"]?.bool == true
                let ajoutes = (decoche ? Array(l.propositions.dropFirst()) : l.propositions).map { ProgrammeIA.programme($0, id: "x", maintenant: 0) }
                let attendus = c["ajoutes"]?.liste ?? []
                XCTAssertEqual(ajoutes.count, attendus.count, ou)
                for (x, w) in zip(ajoutes, attendus) {
                    XCTAssertEqual(x["nom"], w["nom"], ou)
                    XCTAssertEqual(x["exercices"], w["exercices"], "\(ou) : programme ajouté")
                }
            }
        }
        print("Programme par IA : \(cas.count) cas, \(envoyes) consignes, \(avecProgrammes) avec des programmes (\(plusieurs) à plusieurs), \(erreurs) erreurs, \(arretes) arrêtés avant l'envoi, \(preremplis) charges pré-remplies")
        XCTAssertGreaterThanOrEqual(cas.count, 100)
        XCTAssertGreaterThan(avecProgrammes, 25)
        XCTAssertGreaterThan(arretes, 5)
        XCTAssertGreaterThan(plusieurs, 10)
    }

    func testLesPrioritesGardentLOrdreDeLaPage() {
        var r = ReponsesProgrammeIA()
        r.choisirPriorite("dos", "priorite")
        r.choisirPriorite("biceps", "maintenir")
        r.choisirPriorite("pectoraux", "priorite")
        XCTAssertEqual(r.priorites, ["dos", "pectoraux"])
        XCTAssertEqual(r.maintenir, ["biceps"])
        // Une troisième priorité : la plus ancienne repasse en normal (sa place ne change pas).
        r.choisirPriorite("epaules", "priorite")
        XCTAssertEqual(r.priorites, ["pectoraux", "epaules"])
        XCTAssertEqual(r.priorite("dos"), "normal")
        // « Normal » retire le muscle ; il revient à la fin.
        r.choisirPriorite("biceps", "normal")
        r.choisirPriorite("biceps", "maintenir")
        XCTAssertEqual(r.niveauxPriorite.map(\.groupe), ["dos", "pectoraux", "epaules", "biceps"])
        XCTAssertEqual(ProgrammeIA.recapitulatif(r)[4].texte, "Priorité : Pectoraux, Épaules · Maintenir : Biceps")
    }

    func testLesErreursDeLaPage() {
        let calculs = Calculs(journees: [:], profil: [:], programmes: [], seances: [], aujourdHui: "2026-12-08", fuseau: TimeZone(identifier: "UTC")!)
        let carnet = Carnet(programmes: [], historique: [], profil: [:], biblio: Bibliotheque())
        var r = ReponsesProgrammeIA()
        XCTAssertEqual(ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet), .failure(.manque(etape: 1, message: "Choisis un objectif.")))
        r.objectif = "force"
        XCTAssertEqual(ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet), .failure(.manque(etape: 2, message: "Choisis ton expérience.")))
        r.niveau = "debutant"
        XCTAssertEqual(ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet), .failure(.manque(etape: 3, message: "Choisis au moins un jour d'entraînement.")))
        r.jours = ["lu", "je"]
        guard case .success(let p) = ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet) else { return XCTFail("une consigne devait partir") }
        XCTAssertTrue(p.consigne.contains("- Jours d'entraînement : lundi, jeudi (2 séances par semaine)"))
        XCTAssertEqual(p.nombreProgrammes, nil)
        XCTAssertEqual(p.seances, 2)
        // Un matériel qui n'a aucun exercice.
        r.materiels = ["inconnu"]
        XCTAssertEqual(ProgrammeIA.preparer(r, calculs: calculs, carnet: carnet), .failure(.aucunExercice))
    }
}
