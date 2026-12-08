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

    /// « Modifier la quantité », changer d'unité, dupliquer : la fiche de l'appli web, sur 220 aliments, avec la
    /// question d'une quantité hors de l'ordinaire et ce que donne « Annuler ».
    @MainActor
    func testModifierLaQuantitePuisDupliquer() async throws {
        let cas = try XCTUnwrap(releve()["quantites"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 200)
        func sansVersion(_ v: JSONValeur?) -> String {
            var j = v?.objet ?? [:]
            j["maj"] = nil
            return JSONValeur.objet(j).canonique
        }
        let jour = "2026-12-08"
        var changees = 0, bascules = 0, dupliquees = 0, refusees = 0, questions = 0, annulees = 0
        for c in cas {
            var coffre = Coffre()
            coffre.journees[jour] = try XCTUnwrap(c["depart"])
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_727_600_000 }
            let repas = c["repas"]?.texte ?? "", rang = Int(c["rang"]?.nombre ?? -1), ou = String(c.canonique.prefix(400))
            var fiche = try XCTUnwrap(depot.edition(jour: jour, repas: repas, rang: rang), ou)
            XCTAssertEqual(fiche.champ, c["ouverte"]?["champ"]?.texte, "la quantité montrée : " + ou)
            XCTAssertEqual(fiche.unite, c["ouverte"]?["unite"]?.texte, "l'unité montrée : " + ou)
            XCTAssertEqual(fiche.nom, c["ouverte"]?["nom"]?.texte, ou)
            for u in c["bascules"]?.liste ?? [] { fiche.choisirUnite(u.texte ?? "") }
            if !(c["bascules"]?.liste ?? []).isEmpty { bascules += 1 }
            XCTAssertEqual(fiche.unite, c["unite"]?.texte, ou)
            // Ce qui est tapé : un nombre, ou rien.
            fiche.champ = c["saisie"].map { $0.texte ?? JSONValeur.chaineJS($0.nombreJS) } ?? ""
            let apercu = (c["apercu"]?.liste ?? []).map { $0.texte ?? "" }
            if let a = fiche.apercu {
                XCTAssertEqual([a.kcal, a.p, a.c, a.f].enumerated().map { JSONValeur.chaineJS($1) + ($0 == 0 ? " kcal" : " g") }, apercu, "l'aperçu : " + ou)
            } else {
                XCTAssertEqual(apercu, ["—", "—", "—", "—"], ou)
                refusees += 1
            }
            let avant = depot.changerQuantite(fiche, jour: jour)
            XCTAssertEqual(avant == nil, fiche.quantite == nil, ou)
            XCTAssertEqual(sansVersion(depot.coffre.journees[jour]), sansVersion(c["rendu"]), "après la quantité : " + ou)
            if sansVersion(c["rendu"]) != sansVersion(c["depart"]) { changees += 1 }
            // Hors de l'ordinaire : la question de l'appli web, et ce que donne « Annuler ».
            let liste = depot.coffre.journees[jour]?["meals"]?[repas]?.liste ?? []
            let apres: JSONValeur? = liste.indices.contains(rang) ? liste[rang] : nil
            let question = avant.flatMap { a in apres.flatMap { Repas.questionQuantite(avant: a, apres: $0) } }
            XCTAssertEqual(question, c["question"]?.texte, "la question : " + ou)
            if question != nil { questions += 1 }
            if let annule = c["annule"], let avant {
                depot.retablirAliment(avant, jour: jour, repas: repas, rang: rang)
                XCTAssertEqual(sansVersion(depot.coffre.journees[jour]), sansVersion(annule), "après « Annuler » : " + ou)
                XCTAssertEqual(depot.coffre.journees[jour]?["meals"]?.canonique, c["depart"]?["meals"]?.canonique, "les repas d'avant : " + ou)
                annulees += 1
            }
            if let d = c["duplique"] {
                depot.dupliquerAliment(jour: jour, repas: repas, rang: rang)
                XCTAssertEqual(sansVersion(depot.coffre.journees[jour]), sansVersion(d), "après la copie : " + ou)
                dupliquees += 1
            }
        }
        XCTAssertGreaterThan(changees, 120)
        XCTAssertGreaterThan(bascules, 100)
        XCTAssertGreaterThan(dupliquees, 70)
        XCTAssertGreaterThan(refusees, 20)
        XCTAssertGreaterThan(questions, 60)
        XCTAssertGreaterThan(annulees, 30)
        XCTAssertEqual(cas.first?["boutons"] ?? cas.first(where: { $0["boutons"] != nil })?["boutons"], ["Garder", "Annuler"])
        // Un aliment qui n'existe pas, un rang hors du repas : pas de fiche, rien ne bouge.
        var coffre = Coffre()
        coffre.journees[jour] = try XCTUnwrap(cas.first?["depart"])
        let depot = Depot(coffre: coffre)
        XCTAssertNil(depot.edition(jour: jour, repas: "lunch", rang: 9))
        XCTAssertNil(depot.edition(jour: jour, repas: "dinner", rang: 0))
        XCTAssertNil(depot.edition(jour: "2026-12-09", repas: "lunch", rang: 0))
        let telle = depot.coffre.journees[jour]?.canonique
        depot.dupliquerAliment(jour: jour, repas: "lunch", rang: 9)
        depot.dupliquerAliment(jour: jour, repas: "dinner", rang: 0)
        XCTAssertEqual(depot.coffre.journees[jour]?.canonique, telle)
    }
}
