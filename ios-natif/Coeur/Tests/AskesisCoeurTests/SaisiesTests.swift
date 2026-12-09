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

    /// Les nombres écrits à la française et les litres de la jauge d'eau, comme l'appli web les écrit.
    func testLesNombresALaFrancaise() throws {
        let r = try releve()
        let nombres = try XCTUnwrap(r["nombresFr"]?.liste)
        XCTAssertGreaterThan(nombres.count, 150)
        for c in nombres {
            let v = c["v"]?.nombre ?? .nan, dec = c["dec"].flatMap { $0.estNul ? nil : $0.nombre }.map { Int($0) }
            XCTAssertEqual(dec.map { JSONValeur.nombreFr(v, decimales: $0) } ?? JSONValeur.nombreFr(v), c["rendu"]?.texte, "\(v) à \(dec.map(String.init) ?? "une") décimale(s)")
        }
        let litres = try XCTUnwrap(r["litres"]?.liste)
        XCTAssertGreaterThan(litres.count, 12)
        for c in litres { XCTAssertEqual(Repas.texteLitres(c["ml"]?.nombre ?? .nan), c["rendu"]?.texte, c.canonique) }
        // La jauge des pas : sa phrase et sa zone (les espaces de toutes sortes comptent pour une espace).
        let jauges = try XCTUnwrap(r["jaugesPas"]?.liste)
        XCTAssertGreaterThan(jauges.count, 12)
        func espaces(_ t: String?) -> String { (t ?? "?").replacingOccurrences(of: "\u{202f}", with: " ").replacingOccurrences(of: "\u{a0}", with: " ") }
        for c in jauges {
            let j = Repas.jaugePas(MathJS.nombre(c["v"]))
            XCTAssertEqual(espaces(j.phrase), espaces(c["phrase"]?.texte), c.canonique)
            XCTAssertEqual(j.zone, c["zone"]?.texte, c.canonique)
        }
        XCTAssertEqual(JSONValeur.nombreFr(-1234.56), "-1\u{a0}234,6")
        XCTAssertEqual(ModeleRepas.nombre(-1234.56, decimales: 1), "−1\u{a0}234,6")
        XCTAssertEqual(ModeleRepas.nombre(-0.04, decimales: 1), "0")
        XCTAssertEqual(ModeleRepas.nombre(.nan), "–")
    }

    /// L'eau bue, la pesée et les pas du jour : la carte « Eau » de l'appli web et sa feuille de saisie rapide, sur
    /// 420 comptes — le besoin en eau, les boutons, « − » et « + », les refus, les questions et ce qui est noté.
    @MainActor
    func testLEauLaPeseeEtLesPasDuJour() async throws {
        let cas = try XCTUnwrap(releve()["rapides"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 400)
        func sansVersion(_ o: [String: JSONValeur]) -> String {
            var j = o
            j["maj"] = nil
            return JSONValeur.objet(j).canonique
        }
        var pesees = 0, questions = 0, refus = 0, sixLitres = 0, aBoutons = 0, corrigees = 0, quotas = Set<Double>(), vises = 0, maigreurs = 0, effaces = 0
        for c in cas {
            var coffre = Coffre()
            coffre.journees = c["journees"]?.objet ?? [:]
            coffre.profil = c["profil"]?.objet ?? [:]
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_727_600_000 }
            let auj = c["aujourdHui"]?.texte ?? "", jour = c["jour"]?.texte ?? "", ou = String((c["saisie"] ?? c["boutons"] ?? .nul).canonique.prefix(500)) + " le " + jour
            func comparerEtat(_ attendu: JSONValeur?, _ quand: String) {
                let quota = Calculs(coffre: depot.coffre, aujourdHui: auj).quotaEau(jour)
                let bu = MathJS.max(0, MathJS.nombre(depot.coffre.journees[jour]?["eauMl"], ou: 0))
                XCTAssertEqual(quota, attendu?["quota"]?.nombre, "le besoin en eau " + quand + " : " + ou)
                XCTAssertEqual([Repas.texteLitres(bu), Repas.texteLitres(quota)], (attendu?["litres"]?.liste ?? []).map { $0.texte ?? "" }, "les litres " + quand + " : " + ou)
                XCTAssertEqual(bu >= quota, attendu?["atteint"]?.bool, ou)
                quotas.insert(quota)
            }
            comparerEtat(c["avant"], "avant")
            if let boutons = c["boutons"]?.liste {
                aBoutons += 1
                for b in boutons {
                    let g = b["geste"]?.nombre ?? 0
                    var dit: String?
                    if g > 0 { dit = depot.ajouterEau(g, jour: jour) } else { depot.retirerEau(jour: jour) }
                    XCTAssertEqual(depot.coffre.journees[jour]?["eauMl"], b["eau"], "l'eau après \(g) : " + ou)
                    XCTAssertEqual(dit, b["dit"]?["texte"]?.texte, "ce qui est dit après \(g) : " + ou)
                    if dit != nil { sixLitres += 1 }
                }
            } else if let s = c["saisie"] {
                let mode = try XCTUnwrap(SaisieRapide.Mode(rawValue: s["mode"]?.texte ?? ""))
                var fiche = depot.saisieRapide(mode, jour: jour, aujourdHui: auj)
                func virgule(_ v: JSONValeur?) -> String { (v?.texte ?? "?").replacingOccurrences(of: ".", with: ",") }
                XCTAssertEqual([fiche.titre, fiche.unite, fiche.note, fiche.champ], [s["ouverte"]?["titre"]?.texte ?? "", s["ouverte"]?["unite"]?.texte ?? "", s["ouverte"]?["note"]?.texte ?? "", virgule(s["ouverte"]?["champ"])], ou)
                for (k, g) in (s["gestes"]?.liste ?? []).enumerated() {
                    switch g["quoi"]?.texte {
                    case "+": fiche.plus()
                    case "-": fiche.moins()
                    // Tapé au clavier : avec la virgule du clavier français, ou le point.
                    default: fiche.champ = k % 2 == 0 ? virgule(g["champ"]) : (g["champ"]?.texte ?? "")
                    }
                    XCTAssertEqual(fiche.champ.replacingOccurrences(of: ".", with: ","), virgule(g["champ"]), "le champ après « \(g["quoi"]?.texte ?? "") » : " + ou)
                }
                var suite = depot.valider(fiche, jour: jour, aujourdHui: auj)
                let dit = s["dit"].flatMap { $0.estNul ? nil : $0 }
                switch suite {
                case .question(let texte):
                    XCTAssertEqual(texte, dit?["texte"]?.texte, ou)
                    if texte.contains("IMC") { maigreurs += 1 }
                    XCTAssertEqual(dit?["boutons"], ["Garder", "Corriger"], ou)
                    questions += 1
                    if s["garde"] == true { suite = depot.valider(fiche, jour: jour, aujourdHui: auj, verifie: true) } else { corrigees += 1 }
                case .refus(let texte):
                    XCTAssertEqual(texte, dit?["texte"]?.texte, ou)
                    XCTAssertNil(dit?["boutons"], ou)
                    refus += 1
                case .faite, .invalide:
                    XCTAssertNil(dit, "rien n'était à dire : " + ou)
                }
                XCTAssertEqual(suite == .faite, s["fermee"]?.bool, "la feuille se ferme : " + ou)
                if mode == .poids && suite == .faite { pesees += 1 }
                // Le poids visé va au profil ; 0 l'efface.
                if mode == .poidsVise && suite == .faite {
                    vises += 1
                    if depot.coffre.profil["poidsVise"] == .nul { effaces += 1 }
                }
            }
            // Les journées (une journée absente vaut une journée vide) et le profil.
            let attendues = c["rendu"]?["journees"]?.objet ?? [:]
            for jourla in Set(attendues.keys).union(depot.coffre.journees.keys) {
                XCTAssertEqual(sansVersion(Coffre.journeeOuverte(depot.coffre.journees[jourla])), sansVersion(Coffre.journeeOuverte(attendues[jourla])), "la journée du " + jourla + " : " + ou)
                let change = sansVersion(Coffre.journeeOuverte(c["journees"]?[jourla])) != sansVersion(Coffre.journeeOuverte(attendues[jourla]))
                if change { XCTAssertEqual(depot.coffre.journees[jourla]?["maj"], attendues[jourla]?["maj"], "la version du " + jourla + " : " + ou) }
            }
            XCTAssertEqual(sansVersion(depot.coffre.profil), sansVersion(c["rendu"]?["profil"]?.objet ?? [:]), "le profil : " + ou)
            comparerEtat(c["apres"], "après")
        }
        XCTAssertGreaterThan(aBoutons, 100)
        XCTAssertGreaterThan(pesees, 30)
        XCTAssertGreaterThan(vises, 40)
        XCTAssertGreaterThan(maigreurs, 5)
        XCTAssertGreaterThan(effaces, 3)
        XCTAssertGreaterThan(questions, 50)
        XCTAssertGreaterThan(corrigees, 15)
        XCTAssertGreaterThan(refus, 10)
        XCTAssertGreaterThan(sixLitres, 20)
        XCTAssertGreaterThan(quotas.count, 8)
    }

    /// La fenêtre « Mesures » : ce qu'elle montre à l'ouverture, puis les mesures gardées au profil et le poids copié
    /// sur la journée.
    @MainActor
    func testLaFenetreDesMesures() async throws {
        let cas = try XCTUnwrap(releve()["mesures"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 180)
        func sansVersion(_ o: [String: JSONValeur]) -> String {
            var j = o
            j["maj"] = nil
            return JSONValeur.objet(j).canonique
        }
        func virgule(_ t: String) -> String { t.replacingOccurrences(of: ".", with: ",") }
        var pesees = 0, mensurations = 0, remplacees = 0, creees = 0
        for (k, c) in cas.enumerated() {
            var coffre = Coffre()
            coffre.journees = c["journees"]?.objet ?? [:]
            coffre.profil = c["profil"]?.objet ?? [:]
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_727_600_000 }
            let auj = c["aujourdHui"]?.texte ?? "", jour = c["jour"]?.texte ?? "", ou = "cas \(k) : " + (c["tape"]?.canonique ?? "?") + " le " + jour
            var s = depot.ouvrirMesures(jour: jour, aujourdHui: auj)
            // À l'ouverture : le titre, les champs, et la journée ouverte (créée vide si elle manquait).
            XCTAssertEqual(s.titre, c["ouverte"]?["titre"]?.texte, ou)
            let cles = ["grassePct", "muscleKg", "osKg", "eauPct", "tailleCm", "hanchesCm", "poitrineCm", "brasCm", "cuisseCm"]
            XCTAssertEqual((SaisieMesures.composition + SaisieMesures.mensurations).map(\.cle), cles)
            XCTAssertEqual([s.poids] + cles.map { s.champs[$0] ?? "?" }, (["poids"] + cles).map { virgule(c["ouverte"]?["champs"]?[$0]?.texte ?? "?") }, ou)
            let ouvertes = c["ouverte"]?["journees"]?.objet ?? [:]
            XCTAssertEqual(Set(depot.coffre.journees.keys), Set(ouvertes.keys), ou)
            if coffre.journees[jour] == nil { creees += 1 }
            XCTAssertEqual(depot.coffre.journees[jour], ouvertes[jour], ou)
            XCTAssertNil(depot.coffre.marques[jour], "ouvrir la fenêtre ne marque pas la journée : " + ou)
            // Ce qui est tapé : avec la virgule du clavier français une fois sur deux.
            let tape = try XCTUnwrap(c["tape"])
            func texte(_ cle: String) -> String { k % 2 == 0 ? virgule(tape[cle]?.texte ?? "") : (tape[cle]?.texte ?? "") }
            s.poids = texte("poids")
            for cle in cles { s.champs[cle] = texte(cle) }
            depot.enregistrer(s)
            let attendues = c["rendu"]?["journees"]?.objet ?? [:]
            // Les journées, telles qu'on les ouvre : en enregistrant, l'appli web rouvre toutes les journées du compte
            // (elle refait ses séries de Progrès), ce qui complète celles qui n'avaient pas encore leur liste de sports.
            for jourla in Set(attendues.keys).union(depot.coffre.journees.keys) {
                XCTAssertEqual(sansVersion(Coffre.journeeOuverte(depot.coffre.journees[jourla])), sansVersion(Coffre.journeeOuverte(attendues[jourla])), "la journée du " + jourla + " : " + ou)
                if jourla != jour { XCTAssertEqual(depot.coffre.journees[jourla], c["journees"]?[jourla], "les autres journées ne bougent pas : " + ou) }
            }
            XCTAssertEqual(depot.coffre.journees[jour]?["maj"], attendues[jour]?["maj"], "la version de la journée : " + ou)
            XCTAssertEqual(sansVersion(depot.coffre.profil), sansVersion(c["rendu"]?["profil"]?.objet ?? [:]), "le profil : " + ou)
            if !(tape["poids"]?.texte ?? "").isEmpty {
                pesees += 1
                XCTAssertNotNil(depot.coffre.marques[jour], "la journée pesée partira au serveur : " + ou)
            }
            let gardees = depot.coffre.profil["mesures"]?[jour]?.objet ?? [:]
            mensurations += gardees.keys.filter { $0.hasSuffix("Cm") }.count
            if c["profil"]?["mesures"]?[jour]?["tour"] != nil {
                remplacees += 1
                XCTAssertNil(gardees["tour"], ou)
            }
        }
        XCTAssertGreaterThan(pesees, 80)
        XCTAssertGreaterThan(mensurations, 150)
        XCTAssertGreaterThan(remplacees, 5)
        XCTAssertGreaterThan(creees, 20)
    }

    /// Le profil : l'objectif (à partir d'aujourd'hui), l'ajustement d'après la balance, le sexe, l'âge et la taille —
    /// les gestes de l'appli web sur 180 comptes, et ce que ses champs montrent ensuite.
    @MainActor
    func testLObjectifEtLeCorpsDuProfil() async throws {
        let cas = try XCTUnwrap(releve()["profils"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 150)
        // La clé Gemini que l'appli web recopie de son champ à chaque enregistrement : l'app native n'y touche pas.
        func sansVersion(_ o: [String: JSONValeur], _ sauf: [String] = ["maj"]) -> String {
            var j = o
            for cle in sauf { j[cle] = nil }
            return JSONValeur.objet(j).canonique
        }
        var objectifs = 0, reglages = 0, corps = 0, refuses = 0
        for c in cas {
            var coffre = Coffre()
            coffre.journees = c["journees"]?.objet ?? [:]
            coffre.profil = c["profil"]?.objet ?? [:]
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_727_600_000 }
            let auj = c["aujourdHui"]?.texte ?? ""
            var connus = (age: coffre.profil["age"].map { !$0.estNul } ?? false, taille: coffre.profil["height"].map { !$0.estNul } ?? false)
            func comparer(_ attendu: JSONValeur?, _ ou: String) {
                let fiche = FicheProfil(coffre: depot.coffre, aujourdHui: auj)
                XCTAssertEqual(fiche.objectif, attendu?["objectif"]?.texte, "l'objectif : " + ou)
                XCTAssertEqual(fiche.suitLaBalance, attendu?["balance"]?.bool, "l'ajustement : " + ou)
                let champs = (attendu?["champs"]?.liste ?? []).map { ($0.texte ?? "").replacingOccurrences(of: ".", with: ",") }
                XCTAssertEqual(fiche.sexe, champs.first, "le sexe : " + ou)
                // Un âge ou une taille qui manque au profil : l'appli web laisse dans le champ ce qui y traînait.
                if connus.age { XCTAssertEqual(fiche.age, champs.dropFirst().first, "l'âge montré : " + ou) } else { XCTAssertEqual(fiche.age, "25", ou) }
                if connus.taille { XCTAssertEqual(fiche.taille, champs.last, "la taille montrée : " + ou) } else { XCTAssertEqual(fiche.taille, "175", ou) }
            }
            comparer(c["avant"], "au départ " + String(c.canonique.prefix(300)))
            for (k, g) in (c["gestes"]?.liste ?? []).enumerated() {
                let ou = "geste \(k) " + String(g.canonique.prefix(420))
                switch g["quoi"]?.texte {
                case "objectif":
                    depot.changerObjectif(g["valeur"]?.texte ?? "", aujourdHui: auj)
                    objectifs += 1
                case "balance":
                    depot.suivreLaBalance(g["valeur"]?.bool ?? true)
                    reglages += 1
                default:
                    // Tapé au clavier français (la virgule), une fois sur deux.
                    let age = g["age"]?.texte ?? "", taille = g["taille"]?.texte ?? ""
                    let avant = (depot.coffre.profil["age"], depot.coffre.profil["height"])
                    depot.noterCorps(sexe: g["sexe"]?.texte ?? "", age: k % 2 == 0 ? age.replacingOccurrences(of: ".", with: ",") : age, taille: k % 2 == 0 ? taille.replacingOccurrences(of: ".", with: ",") : taille)
                    corps += 1
                    if avant.0 == depot.coffre.profil["age"] || avant.1 == depot.coffre.profil["height"] { refuses += 1 }
                    connus = (connus.age || depot.coffre.profil["age"] != avant.0, connus.taille || depot.coffre.profil["height"] != avant.1)
                }
                let attendues = g["journees"]?.objet ?? [:]
                for jour in Set(attendues.keys).union(depot.coffre.journees.keys) {
                    XCTAssertEqual(sansVersion(Coffre.journeeOuverte(depot.coffre.journees[jour])), sansVersion(Coffre.journeeOuverte(attendues[jour])), "la journée du " + jour + " : " + ou)
                    XCTAssertEqual(depot.coffre.journees[jour]?["maj"], attendues[jour]?["maj"], "la version du " + jour + " : " + ou)
                }
                XCTAssertEqual(sansVersion(depot.coffre.profil, ["maj", "geminiKey"]), sansVersion(g["profil"]?.objet ?? [:], ["maj", "geminiKey"]), "le profil : " + ou)
                XCTAssertEqual(depot.coffre.profil["maj"], g["profil"]?["maj"], "la version du profil : " + ou)
                comparer(g, ou)
            }
        }
        XCTAssertGreaterThan(objectifs, 80)
        XCTAssertGreaterThan(reglages, 70)
        XCTAssertGreaterThan(corps, 150)
        XCTAssertGreaterThan(refuses, 60)
        XCTAssertEqual(FicheProfil.objectifs.map(\.id), ["maintien", "recomposition", "seche", "masse"])
    }
}
