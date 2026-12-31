import XCTest
@testable import AskesisCoeur

/// Le serveur du banc : le compte et ses tables par le faux serveur ; la base d'aliments, les aliments des
/// utilisateurs et USDA par les réponses que l'appli web a reçues (Tests/generer-recherches.js).
final class RelaisRecherches: Transport, @unchecked Sendable {
    private let verrou = NSLock()
    let faux: FauxSupabase
    private var attendues: [JSONValeur] = []
    private var horsLigne = false
    private var faites: Set<Int> = []
    private var ecarts: [String] = []

    init(faux: FauxSupabase) { self.faux = faux }

    private func sousVerrou<T>(_ travail: () -> T) -> T {
        verrou.lock()
        defer { verrou.unlock() }
        return travail()
    }

    func preparer(_ demandes: [JSONValeur], horsLigne: Bool) {
        sousVerrou {
            attendues = demandes
            self.horsLigne = horsLigne
            faites = []
            ecarts = []
        }
    }

    private static func resume(_ a: JSONValeur) -> String {
        let service = a["service"]?.texte ?? "", chemin = a["chemin"]?.texte ?? ""
        return service + " " + chemin + " " + (a["parametres"]?.canonique ?? "")
    }

    /// Les demandes de l'appli web que le client n'a pas faites, et ce qu'il a fait d'inattendu.
    func bilan() -> (manquantes: [String], ecarts: [String]) {
        sousVerrou {
            var manquantes: [String] = []
            for i in attendues.indices where !faites.contains(i) { manquantes.append(RelaisRecherches.resume(attendues[i])) }
            return (manquantes, ecarts)
        }
    }

    /// Range une demande du client : rend la réponse que l'appli web avait reçue à la même, ou `nil`.
    private func ranger(service: String, methode: String, chemin: String, parametres: String, corps: String, entetes: [String: String], delai: Double?) -> (reponse: JSONValeur?, coupe: Bool) {
        let usda = service == "usda"
        return sousVerrou {
            var rang: Int?
            for i in attendues.indices where !faites.contains(i) && rang == nil {
                let a = attendues[i]
                if a["service"]?.texte != service || a["methode"]?.texte != methode || a["chemin"]?.texte != chemin { continue }
                if a["parametres"]?.canonique != parametres { continue }
                let sonCorps = JSONValeur.canonique(a["corps"].flatMap { $0.estNul ? nil : $0 })
                if sonCorps == corps { rang = i }
            }
            if let rang { faites.insert(rang) }
            if usda || service == "off" {
                // USDA et OpenFoodFacts ne reçoivent ni la clé du projet ni le jeton du compte ; six secondes pour l'un,
                // huit pour l'autre.
                if entetes["apikey"] != nil || entetes["authorization"] != nil { ecarts.append(service + " a reçu la clé ou le jeton du compte") }
                if delai != (usda ? 6 : 8) { ecarts.append(service + " sans son délai") }
            } else {
                let jeton = entetes["authorization"] ?? ""
                if entetes["apikey"] != "cle-publique" || !jeton.hasPrefix("Bearer ") || jeton == "Bearer cle-publique" { ecarts.append(chemin + " sans la clé du projet ou sans le jeton du compte") }
                // Nos tables interrogées par code-barres n'ont que six secondes (pas celles de l'aliment qui part vers la base).
                if parametres.contains("\"eq.") && delai != 6 && !(rang.map { attendues[$0]["partage"] == true } ?? false) { ecarts.append(chemin + " par code-barres sans son délai de 6 s") }
            }
            if rang == nil && !horsLigne { ecarts.append("demande que l'appli web ne fait pas : " + methode + " " + chemin + " " + parametres + " " + corps) }
            return (rang.flatMap { attendues[$0]["reponse"] }, horsLigne)
        }
    }

    func envoyer(_ d: Demande) async throws -> Reponse {
        let c = URLComponents(url: d.url, resolvingAgainstBaseURL: false)
        let chemin = c?.percentEncodedPath.removingPercentEncoding ?? "", usda = d.url.host == "api.nal.usda.gov", off = d.url.host == "world.openfoodfacts.org"
        guard usda || off || chemin == "/rest/v1/aliments_base" || chemin == "/rest/v1/aliments_partages" || chemin == "/rest/v1/rpc/chercher_aliments" else { return try await faux.envoyer(d) }
        var paires: [JSONValeur] = []
        for item in c?.queryItems ?? [] { paires.append([.texte(item.name), .texte(item.value ?? "")]) }
        let corps = JSONValeur.canonique(d.corps.flatMap { try? JSONValeur(donnees: $0) })
        var entetes: [String: String] = [:]
        for (nom, valeur) in d.entetes { entetes[nom.lowercased()] = valeur }
        let (reponse, coupe) = ranger(service: usda ? "usda" : off ? "off" : "serveur", methode: d.methode, chemin: chemin, parametres: JSONValeur.liste(paires).canonique, corps: corps, entetes: entetes, delai: d.delai)
        guard let reponse, !coupe, reponse["coupee"] != true, reponse["lente"] != true else { throw ErreurServeur.reseau("pas de réponse") }
        return Reponse(statut: Int(reponse["statut"]?.nombre ?? 0), corps: Data((reponse["corps"]?.texte ?? "").utf8))
    }
}

/// La recherche d'aliments en ligne, comme l'appli web (Tests/generer-recherches.js) : mêmes demandes, et aux mêmes
/// réponses la même liste, les mêmes repas renommés, les mêmes noms retenus.
final class RecherchesTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "recherches", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesColonnesReconnuesDansUneTable() throws {
        let tables = try XCTUnwrap(releve()["schemas"]?.liste)
        XCTAssertGreaterThanOrEqual(tables.count, 7)
        for t in tables {
            let colonnes = (t["colonnes"]?.liste ?? []).map { $0.texte ?? "" }
            let s = SchemaAliments(colonnes: colonnes.isEmpty ? nil : colonnes), attendu = t["schema"]
            XCTAssertEqual(s.vide, attendu?["vide"]?.bool, t.canonique)
            if s.vide { continue }
            for (nom, valeur) in [("nom", s.nom), ("kcal", s.kcal), ("prot", s.prot), ("gluc", s.gluc), ("lip", s.lip), ("recherche", s.recherche), ("codeBarre", s.codeBarre), ("cle", s.cle),
                                  ("source", s.source), ("fib", s.fib), ("suc", s.suc), ("sel", s.sel), ("sodium", s.sodium), ("ags", s.ags)] {
                XCTAssertEqual(valeur, attendu?[nom]?.texte, "\(nom) parmi \(colonnes)")
            }
        }
    }

    /// L'aide cru / cuit et l'unité probable d'un aliment, d'après son nom.
    func testLAideCruCuitEtLUniteDApresLeNom() throws {
        let regles = try XCTUnwrap(releve()["regles"]?.liste)
        XCTAssertGreaterThan(regles.count, 80)
        var aides = 0, boissons = 0
        for r in regles {
            let nom = r["nom"]?.texte ?? "", aide = Repas.aideCruCuit(nom)
            XCTAssertEqual(aide?.facteur, r["aide"]?["facteur"]?.nombre, "« \(nom) » : l'aide cru / cuit")
            XCTAssertEqual(aide?.nom, r["aide"]?["nom"]?.texte, "« \(nom) »")
            XCTAssertEqual(Repas.uniteProbable(nom), r["unite"]?.texte, "« \(nom) » : l'unité probable")
            if aide != nil { aides += 1 }
            if Repas.uniteProbable(nom) == "ml" { boissons += 1 }
        }
        XCTAssertGreaterThan(aides, 30)
        XCTAssertGreaterThan(boissons, 20)
    }

    func testLesNombresDeLaTable() {
        for (texte, attendu) in [("12,5", 12.5), ("< 0,5", 0.5), ("traces", 0), ("-", 0), ("", 0), ("1 250,5", 1250.5), ("12abc", 12), (".5", 0.5), ("5.", 5), ("1e3", 1000), ("1.5e", 1.5), ("-3,2", -3.2),
                                 ("+7", 7), ("Infinity", 0), ("0x10", 0), ("5.e2", 500), ("  42  ", 42), ("1,2,3", 1.2)] {
            XCTAssertEqual(RechercheAliments.nombreSouple(.texte(texte)), attendu, "« \(texte) »")
        }
        XCTAssertEqual(RechercheAliments.nombreSouple(.nombre(3.25)), 3.25)
        XCTAssertEqual(RechercheAliments.nombreSouple(nil), 0)
        XCTAssertEqual(RechercheAliments.nombreSouple(.nul), 0)
        XCTAssertEqual(RechercheAliments.nombreSouple(.bool(true)), 0)
    }

    func testLesClesDUnObjetDansLOrdreDuTexte() {
        let texte = #"[{"b":1,"a":{"z":1,"y":2},"10":0,"c":[{"q":1}],"2":0,"a":3},{"autre":1}]"#
        XCTAssertEqual(JSONValeur.clesDuPremierObjet(donnees: Data(texte.utf8)), ["2", "10", "b", "a", "c"])
        XCTAssertNil(JSONValeur.clesDuPremierObjet(donnees: Data("[]".utf8)))
        XCTAssertNil(JSONValeur.clesDuPremierObjet(donnees: Data("[1, 2".utf8)))
    }

    /// Un aliment déjà mangé, sous la forme où la recherche de l'appli web le propose (`entreeVersProduit`).
    private func formeWeb(_ e: AlimentConnu) -> JSONValeur {
        var o: [String: JSONValeur] = ["name": .texte(e.nom), "source": "historique", "cleHistorique": .texte(e.cle), "grammes": .nombre(e.grammes), "fois": .nombre(Double(e.fois)),
                                       "dernierJour": .texte(e.dernierJour),
                                       "nutriments": ["energy-kcal_100g": .nombre(e.kcal100), "proteins_100g": .nombre(e.p100), "carbohydrates_100g": .nombre(e.c100), "fat_100g": .nombre(e.f100)]]
        if let c = e.code { o["code"] = .texte(c) }
        if let u = e.unite { o["unite"] = u }
        return .objet(o)
    }

    private func formeWeb(_ p: Produit) -> JSONValeur {
        var o: [String: JSONValeur] = ["name": .texte(p.nom), "source": .texte(p.source), "code": p.code, "nutriments": .objet(p.nutriments.mapValues { .nombre($0) })]
        if let m = p.estMien { o["est_mien"] = .bool(m) }
        if let v = p.valide { o["valide"] = .bool(v) }
        return .objet(o)
    }

    private func sansVersion(_ v: JSONValeur?) -> String {
        var o = v?.objet ?? [:]
        o["maj"] = nil
        return JSONValeur.objet(o).canonique
    }

    /// La feuille d'ajout de l'appli web sur les résultats d'une recherche : ce qu'elle affiche, puis des aliments
    /// trouvés réglés (quantité, « pesé cuit », saisie détaillée) et ajoutés.
    @MainActor
    private func feuille(_ f: JSONValeur, _ a: Application, _ depot: Depot, _ relais: RelaisRecherches, _ recherches: [JSONValeur], _ jour: String,
                         _ regles: inout Int, _ cuits: inout Int, _ details: inout Int) async throws {
        do {
            let q = f["q"]?.texte ?? "", ou = "feuille « \(q) »"
            let modele = ModeleAjout(application: a, jour: jour, repas: f["repas"]?.texte ?? "?")
            modele.rechercheAutomatique = false
            modele.chercher(q)
            XCTAssertEqual(modele.enLigne, .enCours, ou)
            // L'appli web retrouvait presque tout dans ses réponses gardées ; le client aussi (USDA en panne est redemandé).
            relais.preparer(f["demandes"]?.liste ?? [], horsLigne: false)
            await modele.chercherEnLigne()
            XCTAssertEqual(modele.enLigne, .faite, ou)
            XCTAssertEqual(relais.bilan().ecarts, [], ou)
            XCTAssertEqual(relais.bilan().manquantes, [], ou)

            // Ce que la feuille affiche : « Déjà mangé », puis les sources en ligne.
            var sections: [JSONValeur] = []
            if let titre = modele.titre { sections.append(["titre": .texte(titre), "lignes": .liste(modele.lignes.map { ["nom": .texte(($0.favori ? "★ " : "") + $0.nom), "meta": .texte($0.meta)] })]) }
            for g in modele.groupes { sections.append(["titre": .texte(g.titre), "lignes": .liste(g.lignes.map { ["nom": .texte($0.nom), "meta": .texte($0.meta)] })]) }
            XCTAssertEqual(JSONValeur.liste(sections).canonique, f["vue"]?["sections"]?.canonique, ou + " : les sections")
            let notes = (f["vue"]?["notes"]?.liste ?? []).compactMap(\.texte)
            XCTAssertEqual(modele.probleme.map { [$0] } ?? [], notes, ou + " : ce que la feuille dit quand la base n'a rien donné")

            let trouves = modele.groupes.flatMap(\.lignes)
            for g in f["gestes"]?.liste ?? [] {
                let rang = Int(g["rang"]?.nombre ?? -1), la = ou + ", aliment \(rang)"
                if g["absent"] == true {
                    XCTAssertFalse(trouves.indices.contains(rang), la)
                    continue
                }
                var p = try XCTUnwrap(trouves.indices.contains(rang) ? modele.portion(trouves[rang].id) : nil, la)
                XCTAssertEqual(p.nom, g["nom"]?.texte, la)
                func comparer(_ attendu: JSONValeur?, _ quand: String) {
                    XCTAssertEqual(p.champ, attendu?["champ"]?.texte, quand + " : le champ")
                    XCTAssertEqual(p.unite, attendu?["unite"]?.texte, quand + " : l'unité")
                    XCTAssertEqual(p.kcal, attendu?["kcal"]?.texte, quand + " : les calories")
                    XCTAssertEqual(p.macros, attendu?["macros"]?.texte, quand + " : les macros")
                    XCTAssertEqual(p.choix, (attendu?["choix"]?.liste ?? []).map { $0["q"]?.nombre ?? .nan }, quand + " : les quantités proposées")
                    XCTAssertEqual(p.choix.map(p.libelle), (attendu?["choix"]?.liste ?? []).map { $0["texte"]?.texte ?? "?" }, quand)
                    XCTAssertEqual(p.choix.map { $0 == p.quantite }, (attendu?["choix"]?.liste ?? []).map { $0["actif"] == true }, quand + " : la quantité choisie")
                    XCTAssertEqual(p.possible, attendu?["possible"]?.bool, quand)
                    XCTAssertEqual(p.noteCuit?.texte, attendu?["cuit"]?["texte"]?.texte, quand + " : l'aide cru / cuit")
                    XCTAssertEqual(p.noteCuit?.bouton, attendu?["cuit"]?["bouton"]?.texte, quand + " : le bouton de l'aide")
                }
                comparer(g["ouverte"], la + ", portion ouverte")
                for (k, action) in (g["actions"]?.liste ?? []).enumerated() {
                    let quoi = action["action"]?.texte ?? ""
                    switch quoi {
                    case "cuit":
                        p.basculerCuit()
                        cuits += 1
                    case "+": p.pas(1)
                    case "-": p.pas(-1)
                    case "valider": modele.ajouter(p)
                    case "modifier":
                        let s = p.saisie, d = action["rendu"] ?? g["detail"]
                        _ = d
                        let detail = try XCTUnwrap(g["detail"], la)
                        XCTAssertEqual(s.nom, detail["nom"]?.texte, la)
                        XCTAssertEqual(s.unite, detail["unite"]?.texte, la)
                        XCTAssertEqual(s.code.estVraiJS ? s.code.canonique : "\"\"", detail["code"]?.canonique, la + " : le code-barres")
                        for (champ, cle) in [(s.quantite, "quantite"), (s.kcal100, "kcal100"), (s.proteines100, "p100"), (s.glucides100, "c100"), (s.lipides100, "f100"),
                                             (s.fibres100, "fib100"), (s.sucres100, "suc100"), (s.sel100, "sel100"), (s.grasSatures100, "ags100")] {
                            XCTAssertEqual(champ.replacingOccurrences(of: ",", with: "."), detail[cle]?.texte, la + " : \(cle)")
                        }
                        XCTAssertNil(modele.noter(s), la)
                        details += 1
                    default:
                        if quoi.hasPrefix("choix") { p.choisir(p.choix[Int(quoi.dropFirst(5)) ?? 0]) }
                        else if quoi.hasPrefix("saisie:") { p.saisir(String(quoi.dropFirst(7))) }
                        else { XCTFail(la + " : action inconnue « \(quoi) »") }
                    }
                    if let rendu = action["rendu"], !rendu.estNul { comparer(rendu, la + ", action \(k) (\(quoi))") }
                }
                modele.repondre(garder: true)
                XCTAssertEqual(sansVersion(.objet(Coffre.journeeOuverte(depot.coffre.journees[jour]))), sansVersion(g["journee"]), la + " : la journée")
                regles += 1
            }
        }
    }

    /// Un code-barres lu dans l'appli web : les demandes parties, ce que sa fenêtre affiche (ou la question posée
    /// quand rien n'est trouvé), les repas renommés, puis le produit ajouté au repas.
    @MainActor
    private func codeBarres(_ c: JSONValeur, _ a: Application, _ depot: Depot, _ relais: RelaisRecherches, _ jour: String,
                            _ sources: inout [String: Int], _ introuvables: inout Int, _ ajoutes: inout Int, _ aCompleter: inout Int, _ renommes: inout Int) async throws {
        let lu = c["code"]?.texte ?? "", variante = c["variante"]?.texte ?? "", ou = "code « \(lu) »" + (variante.isEmpty ? "" : " (\(variante))")
        let modele = ModeleAjout(application: a, jour: jour, repas: "snack")
        modele.rechercheAutomatique = false
        let avant = depot.coffre.journees
        relais.preparer(c["demandes"]?.liste ?? [], horsLigne: variante == "hors ligne")
        let suite = await modele.chercherCode(lu)
        // Les demandes de la recherche, puis (après « Ajouter ») celles de l'aliment qui part vers la base des utilisateurs.
        func verifierLesDemandes() {
            let bilan = relais.bilan()
            XCTAssertEqual(bilan.ecarts, [], ou)
            XCTAssertEqual(bilan.manquantes, [], ou + " : des demandes de l'appli web n'ont pas été faites")
        }

        var produit: ProduitScanne?
        switch suite {
        case .trouve(let p):
            produit = p
            let t = try XCTUnwrap(c["trouve"].flatMap { $0.estNul ? nil : $0 }, ou + " : l'appli web n'avait rien trouvé")
            XCTAssertEqual([p.nom, p.code, p.marque, p.source], [t["name"]?.texte ?? "?", t["code"]?.texte ?? "?", t["marque"]?.texte ?? "?", t["source"]?.texte ?? "?"], ou)
            XCTAssertEqual([p.kcal100, p.p100, p.c100, p.f100], [t["kcal100"]?.nombre ?? .nan, t["p100"]?.nombre ?? .nan, t["c100"]?.nombre ?? .nan, t["f100"]?.nombre ?? .nan], ou + " : les valeurs")
            XCTAssertEqual(p.unite, t["unite"]?.texte, ou + " : l'unité")
            XCTAssertEqual(p.sansDonnees, t["sansDonneesNutrition"]?.bool, ou)
            XCTAssertEqual(p.dansNotreBase, t["dansNotreBase"]?.bool ?? false, ou)
            XCTAssertEqual([p.titre, p.provenance, p.uniteMontree], [c["affiche"]?["nom"]?.texte ?? "?", c["affiche"]?["source"]?.texte ?? "?", c["affiche"]?["unite"]?.texte ?? "?"], ou + " : ce que la fenêtre affiche")
            XCTAssertNil(c["question"].flatMap { $0.estNul ? nil : $0 }, ou)
            sources[p.source, default: 0] += 1
        case .introuvable(let question):
            XCTAssertNil(c["trouve"].flatMap { $0.estNul ? nil : $0 }, ou + " : l'appli web avait trouvé le produit")
            XCTAssertEqual(question, c["question"]?["texte"]?.texte, ou)
            XCTAssertEqual(c["question"]?["boutons"]?.liste?.first, "Saisir à la main", ou)
            XCTAssertEqual(modele.saisieAvecCode(lu).code, .texte(Repas.rogner(lu)), ou)
            introuvables += 1
        }

        // Les repas déjà notés avec ce code-barres ont pris le nom de notre base, et eux seuls.
        let modifiees = c["modifiees"]?.objet ?? [:]
        for (d, j) in depot.coffre.journees {
            if let attendue = modifiees[d] {
                XCTAssertEqual(sansVersion(j), sansVersion(attendue), ou + " : la journée \(d) réécrite")
                XCTAssertNotEqual(j["maj"], avant[d]?["maj"], ou + " : la journée \(d) repartira au serveur")
            } else {
                XCTAssertEqual(j, avant[d], ou + " : la journée \(d) ne devait pas changer")
            }
        }
        renommes += modifiees.count
        let noms = Dictionary(a.nomsParCode.map { ($0.code, $0.nom) }, uniquingKeysWith: { _, d in d })
        XCTAssertEqual(JSONValeur.liste(MathJS.ordreDesCles(a.nomsParCode.map(\.code)).map { [.texte($0), .texte(noms[$0] ?? "")] }).canonique, c["nomsParCode"]?.canonique, ou + " : les noms retenus")

        // « Ajouter au repas », avec la quantité tapée.
        guard let ajout = c["ajout"], let p = produit else {
            XCTAssertNil(c["ajout"], ou)
            verifierLesDemandes()
            return
        }
        switch modele.ajouter(p, quantite: ajout["quantite"]?.texte ?? "") {
        case .ajoute:
            XCTAssertNil(ajout["manuel"], ou + " : l'appli web demandait de compléter à la main")
            XCTAssertNil(ajout["question"].flatMap { $0.estNul ? nil : $0 }, ou)
            ajoutes += 1
        case .aCompleter(let s):
            let manuel = try XCTUnwrap(ajout["manuel"], ou + " : l'appli web avait ajouté le produit")
            XCTAssertEqual(ajout["question"]?["texte"]?.texte, RechercheAliments.questionSansCalories, ou)
            XCTAssertEqual(ajout["question"]?["boutons"], ["Compléter à la main", "Revenir au scanner"], ou)
            XCTAssertEqual([s.nom, s.quantite, s.unite, s.kcal100, s.code.chaineJS], [manuel["nom"]?.texte ?? "?", manuel["quantite"]?.texte ?? "?", manuel["unite"]?.texte ?? "?", manuel["kcal100"]?.texte ?? "?", manuel["code"]?.texte ?? "?"], ou)
            aCompleter += 1
        }
        modele.repondre(garder: true)
        XCTAssertEqual(sansVersion(.objet(Coffre.journeeOuverte(depot.coffre.journees[jour]))), sansVersion(ajout["journee"]), ou + " : la journée après l'ajout")
        // L'envoi vers la base ne se fait pas attendre : on le laisse finir (et on guette une demande de trop).
        for _ in 0..<200 where !relais.bilan().manquantes.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(80))
        verifierLesDemandes()
    }

    @MainActor
    func testLesRecherchesCommeLAppliWeb() async throws {
        let releve = try releve()
        let compte = try XCTUnwrap(releve["compte"]), recherches = try XCTUnwrap(releve["recherches"]?.liste)
        XCTAssertGreaterThanOrEqual(recherches.count, 20)
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-recherches-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }

        // Le compte porte l'identifiant de celui de l'appli web : les aliments « à moi » de la base des utilisateurs sont les siens.
        let moi = JSONValeur.texte(try XCTUnwrap(releve["utilisateur"]?.texte))
        let faux = FauxSupabase()
        await faux.ajouterCompte("moi@exemple.test", "mot-de-passe-du-banc", id: moi.texte ?? "")
        await faux.poser("profil", [["utilisateur": moi, "donnees": compte["profil"] ?? .nul, "maj": compte["profil"]?["maj"] ?? 1]])
        await faux.poser("journees", (compte["journees"]?.objet ?? [:]).map { ["utilisateur": moi, "jour": .texte($0.key), "donnees": $0.value, "maj": $0.value["maj"] ?? 1] })
        let relais = RelaisRecherches(faux: faux)
        var r = Reglages(serveur: URL(string: "https://banc.invalid")!, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .seconds(3600)
        let a = Application(reglages: r, transport: relais, garde: nil, maintenant: { 1_796_724_000 })
        let jour = compte["aujourdHui"]?.texte ?? ""
        a.aujourdHui = { jour }
        let refus = await a.connecter(email: "moi@exemple.test", motDePasse: "mot-de-passe-du-banc")
        XCTAssertNil(refus)
        let depot = try XCTUnwrap(a.depot), recherche = try XCTUnwrap(a.recherche)
        recherche.maintenant = { 1_796_724_000_000 }
        for (d, j) in compte["journees"]?.objet ?? [:] {
            XCTAssertEqual(sansVersion(depot.coffre.journees[d]), sansVersion(j), "le compte de départ, \(d)")
        }

        // Les recherches et les feuilles d'ajout, dans l'ordre où l'appli web les a faites (« r0 », « r1 »… « f19 »…) :
        // ce qu'une feuille ajoute aux repas compte dans les recherches suivantes.
        let feuilles = try XCTUnwrap(releve["feuilles"]?.liste)
        XCTAssertGreaterThanOrEqual(feuilles.count, 8)
        func rang(_ c: JSONValeur) -> Int { Int((c["etape"]?.texte ?? "").dropFirst()) ?? -1 }
        let codes = try XCTUnwrap(releve["codes"]?.liste)
        XCTAssertGreaterThanOrEqual(codes.count, 20)
        let etapes = (recherches + feuilles + codes).sorted { rang($0) < rang($1) }
        var variante = "", renommees = 0, sansDemande = 0, enLigne = 0
        var regles = 0, cuits = 0, details = 0
        var sources: [String: Int] = [:], introuvables = 0, ajoutes = 0, aCompleter = 0, renommesParCode = 0
        for c in etapes {
            if (c["etape"]?.texte ?? "").hasPrefix("f") {
                try await feuille(c, a, depot, relais, recherches, jour, &regles, &cuits, &details)
                continue
            }
            if (c["etape"]?.texte ?? "").hasPrefix("c") {
                try await codeBarres(c, a, depot, relais, jour, &sources, &introuvables, &ajoutes, &aCompleter, &renommesParCode)
                continue
            }
            let q = c["q"]?.texte ?? "", cette = c["variante"]?.texte ?? "", ou = "« \(q) »" + (cette.isEmpty ? "" : " (\(cette))")
            // Entre deux séries, l'appli web repart de zéro (colonnes de la base, réponses gardées).
            if cette != variante { recherche.oublier() }
            variante = cette
            let avant = depot.coffre.journees
            let demandes = c["demandes"]?.liste ?? []
            relais.preparer(demandes, horsLigne: cette == "hors ligne")
            let rendu = await recherche.chercher(q)

            let bilan = relais.bilan()
            XCTAssertEqual(bilan.ecarts, [], ou)
            if cette != "hors ligne" { XCTAssertEqual(bilan.manquantes, [], ou + " : des demandes de l'appli web n'ont pas été faites") }
            if demandes.isEmpty { sansDemande += 1 } else { enLigne += 1 }

            XCTAssertEqual(JSONValeur.liste(rendu.deja.map(formeWeb)).canonique, c["deja"]?.canonique, ou + " : déjà mangé")
            XCTAssertEqual(JSONValeur.liste(rendu.suite.map(formeWeb)).canonique, c["suite"]?.canonique, ou + " : la suite")
            XCTAssertEqual(rendu.probleme, c["probleme"]?.texte, ou)

            // Les repas déjà notés que la recherche a renommés, et eux seuls.
            let modifiees = c["modifiees"]?.objet ?? [:]
            for (d, j) in depot.coffre.journees {
                if let attendue = modifiees[d] {
                    XCTAssertEqual(sansVersion(j), sansVersion(attendue), ou + " : la journée \(d) réécrite")
                    XCTAssertNotEqual(j["maj"], avant[d]?["maj"], ou + " : la journée \(d) repartira au serveur")
                } else {
                    XCTAssertEqual(j, avant[d], ou + " : la journée \(d) ne devait pas changer")
                }
            }
            renommees += modifiees.count
            let noms = Dictionary(a.nomsParCode.map { ($0.code, $0.nom) }, uniquingKeysWith: { _, d in d })
            XCTAssertEqual(JSONValeur.liste(MathJS.ordreDesCles(a.nomsParCode.map(\.code)).map { [.texte($0), .texte(noms[$0] ?? "")] }).canonique, c["nomsParCode"]?.canonique, ou + " : les noms retenus")
        }
        XCTAssertGreaterThan(renommees, 5)
        XCTAssertGreaterThanOrEqual(sansDemande, 2, "une recherche déjà faite, et une trop courte, ne demandent rien")
        XCTAssertGreaterThan(enLigne, 15)

        XCTAssertGreaterThan(regles, 12)
        XCTAssertGreaterThan(cuits, 4)
        XCTAssertGreaterThanOrEqual(details, 2)

        // Les codes-barres : chaque source a servi, et chaque issue.
        for source in ["ta base", "ta base perso", "OpenFoodFacts", "ton historique"] { XCTAssertGreaterThan(sources[source] ?? 0, 1, source) }
        XCTAssertGreaterThan(introuvables, 5)
        XCTAssertGreaterThan(ajoutes, 12)
        XCTAssertEqual(aCompleter, 1)
        XCTAssertGreaterThan(renommesParCode, 2)

        // Les noms retenus sont gardés sur l'appareil : une app rouverte sur ce compte les retrouve.
        let retenus = a.nomsParCode.map { $0.code + "=" + $0.nom }
        XCTAssertFalse(retenus.isEmpty)
        await a.deconnecter()
        XCTAssertTrue(a.nomsParCode.isEmpty)
        let encore = await a.connecter(email: "moi@exemple.test", motDePasse: "mot-de-passe-du-banc")
        XCTAssertNil(encore)
        XCTAssertEqual(a.nomsParCode.map { $0.code + "=" + $0.nom }, retenus)
        await a.deconnecter()
    }
}
