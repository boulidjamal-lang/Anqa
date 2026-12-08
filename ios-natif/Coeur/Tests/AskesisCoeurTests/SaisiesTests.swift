import XCTest
@testable import AskesisCoeur

/// Noter et retirer un aliment, lire un nombre tapé, dire une erreur : comme l'appli web (Tests/generer-saisies.js).
final class SaisiesTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "saisies", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesNombresTapes() throws {
        let cas = try XCTUnwrap(releve()["nombres"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 25)
        for c in cas {
            XCTAssertEqual(Repas.nombreSaisi(c["texte"]?.texte ?? ""), c["rendu"]?.nombre, "« \(c["texte"]?.texte ?? "") »")
        }
    }

    func testLesLiquidesEtLAlcool() throws {
        let r = try releve()
        let densites = try XCTUnwrap(r["densites"]?.liste), alcools = try XCTUnwrap(r["alcools"]?.liste)
        XCTAssertGreaterThanOrEqual(densites.count, 60)
        // Un nom absent ou qui n'est pas un texte : l'appli web le lit comme un texte (« 42 »), ou comme rien.
        func nom(_ v: JSONValeur?) -> String { MathJS.vrai(v) ? (v?.chaineJS ?? "") : "" }
        for c in densites { XCTAssertEqual(Repas.densiteLiquide(nom(c["nom"])), c["rendu"]?.nombre, c.canonique) }
        for c in alcools { XCTAssertEqual(Repas.estAlcool(nom(c["nom"])), c["rendu"]?.bool, c.canonique) }
        XCTAssertGreaterThan(alcools.filter { $0["rendu"] == true }.count, 15)
    }

    /// La fenêtre « Ajouter à la main » de l'appli web, puis le retrait : même aliment, même eau comptée, même
    /// journée à l'arrivée.
    @MainActor
    func testNoterALaMainPuisRetirer() async throws {
        let cas = try XCTUnwrap(releve()["manuels"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 150)
        var notes = 0, boissons = 0
        for c in cas {
            var s = Repas.Saisie()
            s.nom = c["nom"]?.texte ?? ""
            s.quantite = c["quantite"]?.texte ?? ""
            s.unite = c["unite"]?.texte ?? "g"
            s.kcal100 = c["kcal100"]?.texte ?? ""
            s.proteines100 = c["p100"]?.texte ?? ""
            s.glucides100 = c["c100"]?.texte ?? ""
            s.lipides100 = c["f100"]?.texte ?? ""
            s.fibres100 = c["fib100"]?.texte ?? ""
            s.sucres100 = c["suc100"]?.texte ?? ""
            s.sel100 = c["sel100"]?.texte ?? ""
            s.grasSatures100 = c["ags100"]?.texte ?? ""
            s.code = .texte(c["code"]?.texte ?? "")
            let aliment = Repas.alimentManuel(s)
            let attendu = c["rendu"]?["aliment"].flatMap { $0.estNul ? nil : $0 }
            XCTAssertEqual(aliment?.canonique, attendu?.canonique, c.canonique)
            guard let a = aliment, attendu != nil else { continue }
            notes += 1
            if a["eauMl"] != nil { boissons += 1 }

            // La même journée de départ que dans l'appli web, puis les deux gestes.
            var depart = Coffre.journeeVide
            if let eau = c["eauAvant"], !eau.estNul { depart["eauMl"] = eau }
            var coffre = Coffre()
            coffre.journees["2026-12-08"] = .objet(depart)
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_727_600_000 }
            let repas = c["repas"]?.texte ?? "lunch"
            func journee() -> JSONValeur {
                var j = depot.coffre.journees["2026-12-08"]?.objet ?? [:]
                j["maj"] = nil   // la version dépend de l'heure du geste, pas de la règle
                return .objet(j)
            }
            func sansVersion(_ v: JSONValeur?) -> JSONValeur {
                var j = v?.objet ?? [:]
                j["maj"] = nil
                return .objet(j)
            }
            depot.ajouterAliment(a, jour: "2026-12-08", repas: repas)
            XCTAssertEqual(journee().canonique, sansVersion(c["rendu"]?["journee"]).canonique, "après l'ajout : \(c.canonique.prefix(300))")
            let retire = depot.retirerAliment(jour: "2026-12-08", repas: repas, rang: 0)
            XCTAssertEqual(retire, a)
            XCTAssertEqual(journee().canonique, sansVersion(c["rendu"]?["retire"]).canonique, "après le retrait : \(c.canonique.prefix(300))")
            // « Annuler » remet l'aliment à sa place et son eau avec lui.
            depot.remettreAliment(a, jour: "2026-12-08", repas: repas, rang: 0)
            XCTAssertEqual(depot.coffre.journees["2026-12-08"]?["meals"]?[repas], [a])
            XCTAssertNotNil(depot.coffre.marques["2026-12-08"], "la journée est marquée : elle partira au serveur")
        }
        XCTAssertGreaterThan(notes, 100)
        XCTAssertGreaterThan(boissons, 15)
    }

    func testLesErreursDuCompteSontDitesEnFrancais() throws {
        let cas = try XCTUnwrap(releve()["messages"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 20)
        for c in cas {
            XCTAssertEqual(Messages.compte(code: c["code"]?.texte ?? "", message: c["message"]?.texte ?? "", statut: Int(c["statut"]?.nombre ?? 0)), c["rendu"]?.texte, c.canonique)
        }
        XCTAssertEqual(Messages.compte(ErreurServeur.reseau("délai dépassé")), "Connexion impossible : pas de réponse du serveur (réseau lent ou coupé). Réessaie dans un instant.")
        XCTAssertEqual(Messages.compte(ErreurServeur.refus(statut: 400, code: "invalid_credentials", message: "Invalid login credentials")), "Email ou mot de passe incorrect.")
        XCTAssertEqual(Messages.compte(ErreurServeur.illisible("session")), "Une erreur est survenue, réessaie.")
    }
}
