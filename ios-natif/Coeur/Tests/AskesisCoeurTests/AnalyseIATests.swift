import XCTest
@testable import AskesisCoeur

/// L'analyse d'un repas par l'IA rend ce que rend celle de l'appli web (Tests/generer-ia.js) : la consigne, la lecture
/// de la réponse, les poids, la médiane des estimations, la marge, le total annoncé, la liste d'aliments à valider,
/// les quantités réglées, l'ajout au repas ou la création de la recette.
final class AnalyseIATests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "ia", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLaConsigneEstCelleDeLAppliWeb() throws {
        XCTAssertEqual(ConsigneIA.aliments, try vecteurs()["consigne"]?.texte)
    }

    func testLectureDuTexte() throws {
        let v = try vecteurs()
        for l in v["lectures"]?.liste ?? [] {
            let texte = l["texte"]?.texte ?? ""
            let attendu = l["resultat"] ?? .nul
            XCTAssertEqual(AnalyseIA.lire(texte) ?? .nul, attendu, "« \(texte) »")
        }
    }

    func testPoidsEstimes() throws {
        let v = try vecteurs()
        var n = 0, rien = 0
        for p in v["poids"]?.liste ?? [] {
            let m = AnalyseIA.poids(p["a"])
            let w = p["m"] ?? .nul
            XCTAssertEqual(m == nil, w == .nul, p["a"]?.json ?? "")
            if let m, w != .nul {
                XCTAssertEqual(m.grammes, w["grams"]?.nombre, p["a"]?.json ?? "")
                let calcul = w["calcul"]?.texte
                XCTAssertEqual(m.calcul == .unites ? "unites" : m.calcul == .volume ? "volume" : "direct", calcul)
                if m.calcul == .unites { XCTAssertEqual(m.unites, w["unites"]?.nombre); XCTAssertEqual(m.poidsUnite, w["poidsUnite"]?.nombre) }
                if m.calcul == .volume { XCTAssertEqual(m.volume, w["volume"]?.nombre); XCTAssertEqual(m.densite, w["densite"]?.nombre) }
            } else { rien += 1 }
            n += 1
        }
        XCTAssertGreaterThan(n, 600)
        XCTAssertGreaterThan(rien, 50)
    }

    func testDetailDuCalculEnClair() throws {
        let v = try vecteurs()
        var n = 0
        for c in v["calculs"]?.liste ?? [] {
            var m: EstimationPoids?
            if let o = c["m"], o != .nul {
                switch o["calcul"]?.texte {
                case "unites": m = EstimationPoids(grammes: 1, calcul: .unites); m?.unites = o["unites"]?.nombre ?? 0; m?.poidsUnite = o["poidsUnite"]?.nombre ?? 0
                case "volume": m = EstimationPoids(grammes: 1, calcul: .volume); m?.volume = o["volume"]?.nombre ?? 0; m?.densite = o["densite"]?.nombre ?? 0
                default: m = EstimationPoids(grammes: o["grams"]?.nombre ?? 0, calcul: .direct)
                }
            }
            XCTAssertEqual(AnalyseIA.texteCalcul(m), c["texte"]?.texte, c["m"]?.json ?? "")
            n += 1
        }
        XCTAssertGreaterThan(n, 400)
    }

    func testTotalAnnonce() throws {
        let v = try vecteurs()
        for t in v["totaux"]?.liste ?? [] {
            XCTAssertEqual(AnalyseIA.totalAnnonce(t["desc"]?.texte ?? ""), t["total"]?.nombre, "« \(t["desc"]?.texte ?? "") »")
        }
    }

    func testLaMarge() {
        XCTAssertEqual(AnalyseIA.marge(nil), 20)
        XCTAssertEqual(AnalyseIA.marge(.nul), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(0)), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(-3)), 20)
        XCTAssertEqual(AnalyseIA.marge(.nombre(2)), 5)
        XCTAssertEqual(AnalyseIA.marge(.nombre(25.5)), 26)
        XCTAssertEqual(AnalyseIA.marge(.texte("30")), 30)
        XCTAssertEqual(AnalyseIA.marge(.nombre(80)), 60)
        XCTAssertEqual(AnalyseIA.marge(.texte("abc")), 20)
    }

    // MARK: Des analyses entières

    private func compare(_ a: AlimentDetecte, _ w: JSONValeur, _ ou: String) {
        XCTAssertEqual(a.nom, w["name"]?.texte, ou)
        XCTAssertEqual(a.grammes, w["grams"]?.nombre, "\(ou) grams")
        // Un aliment ajouté par son nom n'a ni estimation, ni marge, ni place sur la photo.
        if let v = w["estime"] { XCTAssertEqual(a.estime, v.nombre, "\(ou) estime") }
        if let v = w["marge"] { XCTAssertEqual(a.marge, v.nombre, "\(ou) marge") }
        if let v = w["calcul"] { XCTAssertEqual(a.calcul, v.texte, "\(ou) calcul") }
        if let v = w["nbEstimations"] { XCTAssertEqual(a.nbEstimations, Int(v.nombre ?? -1), "\(ou) nb") }
        if let v = w["fourchette"] { XCTAssertEqual(a.fourchette, v.liste?.compactMap(\.nombre), "\(ou) fourchette") }
        XCTAssertEqual(a.kcal100, w["kcal100"]?.nombre, "\(ou) kcal")
        XCTAssertEqual(a.p100, w["p100"]?.nombre, "\(ou) p")
        XCTAssertEqual(a.c100, w["c100"]?.nombre, "\(ou) c")
        XCTAssertEqual(a.f100, w["f100"]?.nombre, "\(ou) f")
        if let v = w["x"] { XCTAssertEqual(a.x, v.nombre, "\(ou) x") }
        if let v = w["y"] { XCTAssertEqual(a.y, v.nombre, "\(ou) y") }
        XCTAssertEqual(a.ramene, w["ramene"]?.bool ?? false, "\(ou) ramené")
        XCTAssertEqual(a.cherche, w["cherche"]?.bool ?? false, "\(ou) cherché")
        // La recherche dans la base : d'où viennent les valeurs, les autres entrées proposées.
        XCTAssertEqual(a.source, w["source"]?.texte, "\(ou) source")
        XCTAssertEqual(a.enLigne, w["enLigne"]?.bool ?? false, "\(ou) en ligne")
        XCTAssertEqual(a.dejaEnBase, w["dejaEnBase"]?.bool ?? false, "\(ou) déjà en base")
        XCTAssertEqual(a.nouveau, w["nouveau"]?.bool ?? false, "\(ou) nouveau")
        XCTAssertEqual(a.choisi, w["choisi"]?.texte, "\(ou) choisi")
        XCTAssertEqual(a.nomIA, w["nomIA"]?.texte, "\(ou) nom de l'IA")
        if let e = w["estimeIA"] {
            XCTAssertEqual(a.estimeIA, ValeursIA(kcal100: e["kcal100"]?.nombre ?? -1, p100: e["p100"]?.nombre ?? -1, c100: e["c100"]?.nombre ?? -1, f100: e["f100"]?.nombre ?? -1), "\(ou) estimé par l'IA")
        } else { XCTAssertNil(a.estimeIA, "\(ou) estimé par l'IA") }
        let propositions = (w["propositions"]?.liste ?? []).map {
            EntreeIA(nom: $0["name"]?.texte ?? "", kcal100: $0["kcal100"]?.nombre ?? -1, p100: $0["p100"]?.nombre ?? -1, c100: $0["c100"]?.nombre ?? -1, f100: $0["f100"]?.nombre ?? -1,
                     source: $0["source"]?.texte ?? "", enLigne: $0["enLigne"]?.bool ?? false, dansTaBase: $0["dansTaBase"]?.bool ?? false)
        }
        XCTAssertEqual(a.propositions, propositions, "\(ou) propositions")
    }

    /// Ce que la recherche a trouvé, par nom, comme l'appli web l'a reçu ; et la réponse de l'IA au choix.
    @MainActor
    private final class FauxIA {
        let recherches: [String: [JSONValeur]]
        let choix: JSONValeur?
        var appels: [String: Int] = [:]
        var consignes: [String] = []
        init(_ a: JSONValeur) {
            var r: [String: [JSONValeur]] = [:]
            for x in a["recherchesApres"]?.liste ?? a["recherches"]?.liste ?? [] { r[x["nom"]?.texte ?? "", default: []].append(x) }
            recherches = r
            choix = a["choix"]
        }

        func entrees(_ nom: String) async -> [EntreeIA] {
            guard let liste = recherches[nom], !liste.isEmpty else { return [] }
            let n = appels[nom, default: 0]
            appels[nom] = n + 1
            let r = liste[Swift.min(n, liste.count - 1)]
            let deja = (r["tous"]?["deja"]?.liste ?? []).map { AnalyseIATests.produitStatique($0) }
            let suite = (r["tous"]?["suite"]?.liste ?? []).map { AnalyseIATests.produitStatique($0) }
            // Open Food Facts n'est cherché qu'une fois (l'appli web a gardé la première réponse).
            let off = (liste[0]["off"]?.liste ?? []).map { AnalyseIATests.produitStatique($0) }
            return await AnalyseIA.candidats(nom: nom, deja: deja, suite: suite) { off }
        }

        func reponse(_ consigne: String) -> JSONValeur? {
            consignes.append(consigne)
            guard let c = choix, c != .nul else { return nil }
            if c["reponse"]?.texte == "__erreur__" { return nil }
            return c["reponse"]
        }
    }

    nonisolated static func produitStatique(_ w: JSONValeur) -> Produit {
        var n: [String: Double] = [:]
        for (c, v) in w["nutriments"]?.objet ?? [:] where ["energy-kcal_100g", "proteins_100g", "carbohydrates_100g", "fat_100g"].contains(c) { n[c] = v.nombreJS }
        var p = Produit(nom: w["name"]?.texte ?? "", source: w["source"]?.texte ?? "", estMien: w["est_mien"]?.bool, valide: w["valide"]?.bool, nutriments: n)
        p.marque = w["marque"]?.texte ?? ""
        return p
    }

    @MainActor
    func testDesAnalysesDeBoutEnBout() async throws {
        let v = try vecteurs()
        var entieres = 0, recettes = 0, ramenees = 0, retirees = 0, redemandees = 0, vides = 0, demandees = 0, ajoutes = 0, partages = 0
        var message = ""
        for (rang, a) in (v["analyses"]?.liste ?? []).enumerated() {
            let ou = "analyse \(rang)"
            let desc = Repas.rogner(a["desc"]?.texte ?? ""), photo = a["photo"]?.bool ?? false
            // Avant tout : une photo, une description, ou les deux.
            if let erreur = AnalyseIA.verifier(description: desc, photo: photo) {
                XCTAssertEqual(erreur, a["erreur"]?.texte, ou)
                XCTAssertEqual(a["envoye"], .nul, ou)
                vides += 1
                continue
            }
            XCTAssertEqual(a["erreur"]?.texte == AnalyseIA.rienAAnalyser, false, ou)
            // La demande : la consigne, avec les aliments qu'on mange souvent, et la photo.
            let journees = a["historique"]?.objet ?? [:]
            let habitudes = Habitudes(journees: journees, profil: [:])
            let connus = AnalyseIA.nomsConnus(habitudes)
            let envoye = try XCTUnwrap(a["envoye"], ou)
            let parts = envoye["parts"]?.liste ?? []
            XCTAssertEqual(parts.count, photo ? 2 : 1, ou)
            XCTAssertEqual(AnalyseIA.consigne(description: desc, photo: photo, connus: connus), parts.first?["text"]?.texte, ou)
            XCTAssertEqual(envoye["contexte"]?["desc"]?.texte, desc, ou)

            // Ce que l'IA a répondu devient la liste à valider.
            let textes = (a["textes"]?.liste ?? []).compactMap(\.texte)
            let faux = FauxIA(a)
            guard var repas = AnalyseIA.presenter(textes: textes, description: desc, photo: photo) else {
                XCTAssertEqual(a["erreur"]?.texte, AnalyseIA.aucunAliment, ou)
                XCTAssertEqual(a["liste"]?.liste?.count, 0, ou)
                continue
            }
            XCTAssertEqual(a["erreur"]?.texte, "", ou)
            // Avec la recherche en ligne : les vraies valeurs de chaque aliment, choisies parmi les entrées de la base.
            if a["web"]?.bool == true {
                await repas.choisirValeurs(description: desc, candidats: { await faux.entrees($0) }, demander: { faux.reponse($0) })
                let attendue = a["choix"]?["consigne"]?.texte
                XCTAssertEqual(faux.consignes.first, attendue, ou)
                if attendue != nil { demandees += 1 }
                XCTAssertLessThanOrEqual(faux.consignes.count, 1, ou)
            } else {
                repas.terminerRecherche()
            }
            XCTAssertEqual(repas.type, a["type"]?.texte, ou)
            XCTAssertEqual(repas.nomRecette, a["nom"]?.texte, ou)
            let liste = a["liste"]?.liste ?? []
            XCTAssertEqual(repas.aliments.count, liste.count, ou)
            for (i, w) in liste.enumerated() where repas.aliments.indices.contains(i) { compare(repas.aliments[i], w, "\(ou), aliment \(i)") }
            if repas.aliments.contains(where: \.ramene) { ramenees += 1 }
            entieres += 1

            // Les quantités réglées à la main, puis un aliment retiré.
            for g in a["reglages"]?.liste ?? [] {
                if let nom = g["ajout"]?.texte {
                    if let id = repas.ajouterAttente(nom: nom) {
                        let entrees = await faux.entrees(Repas.rogner(nom))
                        message = repas.finirAjout(id, propositions: entrees)
                        ajoutes += 1
                    }
                    XCTAssertEqual(message, g["message"]?.texte, "\(ou) message d'ajout")
                    continue
                }
                let i = Int(g["i"]?.nombre ?? -1)
                if let sens = g["pas"]?.nombre { repas.pas(i, sens: Int(sens)) }
                else if let k = g["proposition"]?.nombre { repas.proposer(i, Int(k)) }
                else { repas.regler(i, g["valeur"] ?? .nul) }
            }
            if let r = a["retire"]?.nombre, r >= 0 { repas.retirer(Int(r)); retirees += 1 }
            let avant = a["avant"]?.liste ?? []
            XCTAssertEqual(repas.aliments.count, avant.count, "\(ou) avant")
            for (i, w) in avant.enumerated() where repas.aliments.indices.contains(i) { compare(repas.aliments[i], w, "\(ou), après réglage, aliment \(i)") }

            // Puis l'ajout : au repas, ou une recette.
            let apres = try XCTUnwrap(a["apres"], ou)
            XCTAssertEqual(apres["autres"]?.nombre, 0, ou)
            if repas.estRecette {
                let w = try XCTUnwrap(apres["recettes"]?.liste?.first, ou)
                let id = w["id"]?.texte ?? ""
                XCTAssertEqual(repas.recette(id: id, nom: a["nomSaisi"]?.texte ?? ""), w, ou)
                XCTAssertEqual(apres["loguees"]?.liste, [.objet(["id": .texte(id), "repas": a["repas"] ?? .nul])], ou)
                XCTAssertEqual(apres["repas"]?.liste?.count ?? 0, 0, ou)
                // Les ingrédients que la base ne connaissait pas y sont créés.
                let aCreer = repas.alimentsACreer(recette: true)
                XCTAssertEqual(apres["partages"]?.liste?.map { $0["item"] ?? .nul }, aCreer, ou)
                XCTAssertTrue(apres["partages"]?.liste?.allSatisfy { $0["source"]?.texte == "ia" } ?? true, ou)
                partages += aCreer.count
                recettes += 1
            } else {
                let notes = repas.alimentsNotes
                let total = notes.reduce(0) { $0 + ($1["kcal"]?.nombreOuZero ?? 0) }
                let confirme = a["confirmation"]?.bool ?? true
                if total > AnalyseIA.kcalPhoto {
                    XCTAssertEqual(apres["questions"]?.liste?.compactMap(\.texte), ["La photo donne \(JSONValeur.nombreFr(total, decimales: 0)) kcal en tout : c'est beaucoup pour un repas. Tu gardes ces aliments ?"], ou)
                    XCTAssertEqual(apres["repas"]?.liste ?? [], confirme ? notes : [], ou)
                    XCTAssertEqual(apres["partages"]?.liste?.map { $0["item"] ?? .nul } ?? [], confirme ? repas.alimentsACreer(recette: false) : [], ou)
                    redemandees += 1
                } else {
                    XCTAssertEqual(apres["questions"]?.liste?.count ?? 0, 0, ou)
                    XCTAssertEqual(apres["repas"]?.liste ?? [], notes, ou)
                    XCTAssertEqual(apres["partages"]?.liste?.map { $0["item"] ?? .nul } ?? [], repas.alimentsACreer(recette: false), ou)
                }
                partages += apres["partages"]?.liste?.count ?? 0
            }
        }
        XCTAssertGreaterThan(entieres, 120)
        XCTAssertGreaterThan(recettes, 20)
        XCTAssertGreaterThan(ramenees, 3)
        XCTAssertGreaterThan(retirees, 5)
        XCTAssertGreaterThan(redemandees, 3)
        XCTAssertGreaterThan(vides, 20)
        XCTAssertGreaterThan(demandees, 15)
        XCTAssertGreaterThan(ajoutes, 5)
        XCTAssertGreaterThan(partages, 5)
    }

    // MARK: Open Food Facts, cherché par son nom

    private struct TransportOFF: Transport {
        let statut: Int
        let corps: Data
        let echec: Bool
        func envoyer(_ demande: Demande) async throws -> Reponse {
            if echec { throw ErreurServeur.reseau("réseau coupé") }
            return Reponse(statut: statut, corps: corps)
        }
    }

    func testOpenFoodFactsParNom() async throws {
        let v = try vecteurs()
        var avecProduits = 0
        for o in v["off"]?.liste ?? [] {
            let nom = o["nom"]?.texte ?? ""
            XCTAssertEqual(AnalyseIA.adresseOFF(nom: nom), o["url"]?.texte, nom)
            let mode = o["mode"]?.texte ?? "ok"
            let corps = mode == "json" ? Data("pas du json".utf8) : Data((o["reponse"] ?? .nul).json.utf8)
            let transport = TransportOFF(statut: mode == "http" ? 500 : 200, corps: corps, echec: mode == "reseau")
            let trouves = await AnalyseIA.chercherOFF(nom, transport: transport)
            let attendus = o["resultat"]?.liste ?? []
            XCTAssertEqual(trouves.count, attendus.count, "\(nom) \(mode)")
            for (p, w) in zip(trouves, attendus) {
                XCTAssertEqual(p.nom, w["name"]?.texte)
                XCTAssertEqual(p.marque, w["marque"]?.texte)
                XCTAssertEqual(p.source, "off")
                for (c, x) in w["nutriments"]?.objet ?? [:] where ["energy-kcal_100g", "proteins_100g", "carbohydrates_100g", "fat_100g"].contains(c) {
                    let attendu = x.nombreJS
                    if attendu.isNaN { XCTAssertTrue(p.nutriments[c]?.isNaN ?? false, "\(nom) \(c)") } else { XCTAssertEqual(p.nutriments[c], attendu, "\(nom) \(c)") }
                }
            }
            if !trouves.isEmpty { avecProduits += 1 }
        }
        XCTAssertGreaterThan(avecProduits, 8)
    }

    func testDesValeursQuiTiennentDebout() {
        XCTAssertTrue(AnalyseIA.valeursCoherentes(165, 31, 0, 3.6, nom: "poulet"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(232, 62, 0, 30, nom: "poulet"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(950, 0, 0, 100, nom: "huile"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(100, 60, 60, 0, nom: "x"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(.nan, 1, 1, 1, nom: "x"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(-1, 1, 1, 1, nom: "x"))
        // Rien du tout : seulement pour l'eau, le thé, le café — « thé » seul n'est pas reconnu, comme en JavaScript.
        XCTAssertTrue(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Eau"))
        XCTAssertTrue(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "eaux minérales"))
        XCTAssertTrue(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "The noir"))
        XCTAssertTrue(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Thés verts"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Thé vert"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Café noir"))
        XCTAssertTrue(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Cafe noir"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Eaugazeuse"))
        XCTAssertFalse(AnalyseIA.valeursCoherentes(0, 0, 0, 0, nom: "Pomme"))
    }
}
