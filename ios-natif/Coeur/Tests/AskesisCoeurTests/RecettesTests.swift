import XCTest
@testable import AskesisCoeur

/// Les recettes du cœur Swift rendent ce que rendent celles de l'appli web (Tests/generer-recettes.js) : valeurs par
/// portion, aliment noté en mangeant des portions, poids d'un ingrédient changé après coup, fiche d'une recette,
/// et la bibliothèque d'Askēsis (catégories, recherche, affinages, tri).
final class RecettesTests: XCTestCase {
    private func vecteurs() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "recettes", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    /// Ce que JavaScript lit dans une valeur du relevé : « absente », un nombre, un texte, null.
    private func nombreJS(_ v: JSONValeur?) -> Double? {
        guard let v else { return nil }
        if v.texte == "__absent__" { return nil }
        let n = v.nombreJS
        return n.isNaN ? nil : n
    }

    func testLesRecettesLivreesAvecLApp() throws {
        let v = try vecteurs()
        XCTAssertEqual(Recettes.askesis.count, Int(v["nbAskesis"]?.nombre ?? 0))
        XCTAssertGreaterThan(Recettes.askesis.count, 1700)
    }

    func testRecettesPersonnelles() throws {
        let v = try vecteurs()
        var portions = 0, editions = 0, vides = 0
        for p in v["perso"]?.liste ?? [] {
            let r = try XCTUnwrap(p["recette"])
            let ou = r["id"]?.texte ?? ""
            let t = Recettes.totaux(r)
            let w = try XCTUnwrap(p["totaux"])
            XCTAssertEqual(t.totalG, w["totalG"]?.nombre, ou)
            XCTAssertEqual(t.totalKcal, w["totalKcal"]?.nombre, ou)
            XCTAssertEqual(t.totalP, w["totalP"]?.nombre, ou)
            XCTAssertEqual(t.totalC, w["totalC"]?.nombre, ou)
            XCTAssertEqual(t.totalF, w["totalF"]?.nombre, ou)
            XCTAssertEqual(t.portions, w["portions"]?.nombre, ou)
            XCTAssertEqual(t.parPortionKcal, w["parPortionKcal"]?.nombre, ou)
            XCTAssertEqual(t.parPortionP, w["parPortionP"]?.nombre, ou)
            XCTAssertEqual(t.parPortionC, w["parPortionC"]?.nombre, ou)
            XCTAssertEqual(t.parPortionF, w["parPortionF"]?.nombre, ou)
            XCTAssertEqual(t.grammesParPortion, w["grammesParPortion"]?.nombre, ou)
            if (r["ingredients"]?.liste ?? []).isEmpty { vides += 1 }

            for l in p["portions"]?.liste ?? [] {
                let nb = nombreJS(l["nb"])
                XCTAssertEqual(Recettes.portion(r, nb: nb), l["item"], "\(ou), \(l["nb"]?.json ?? "")")
                portions += 1
            }
            // Les poids changés après coup, l'un à la suite de l'autre, sur la portion « 1 ».
            var item = Recettes.portion(r, nb: 1)
            for e in p["editions"]?.liste ?? [] {
                let j = Int(e["j"]?.nombre ?? -1)
                if let changed = Recettes.avecPoids(item, ingredient: j, e["valeur"]?.nombreJS ?? 0) { item = changed }
                XCTAssertEqual(item, e["item"], "\(ou), ingrédient \(j) à \(e["valeur"]?.json ?? "")")
                editions += 1
            }
        }
        print("Recettes personnelles : \(v["perso"]?.liste?.count ?? 0) recettes (\(vides) sans ingrédient), \(portions) portions, \(editions) poids changés")
        XCTAssertGreaterThan(portions, 1000)
        XCTAssertGreaterThan(editions, 400)
    }

    func testLaFicheDUneRecette() throws {
        let v = try vecteurs()
        let parId = Dictionary(Recettes.askesis.map { (Recettes.id($0), $0) }, uniquingKeysWith: { a, _ in a })
        let persos = Dictionary((v["perso"]?.liste ?? []).compactMap { p in p["recette"].map { (Recettes.id($0), $0) } }, uniquingKeysWith: { a, _ in a })
        var etats = 0
        for f in v["fiches"]?.liste ?? [] {
            let id = f["id"]?.texte ?? ""
            let r = try XCTUnwrap(f["source"]?.texte == "perso" ? persos[id] : parId[id], id)
            let repas = f["repas"]?.texte ?? ""
            XCTAssertEqual(Recettes.nom(r), f["titre"]?.texte, id)
            XCTAssertEqual(Recettes.lignes(r), (f["lignes"]?.liste ?? []).compactMap(\.texte), id)
            XCTAssertEqual((r["etapes"]?.liste ?? []).compactMap(\.texte), (f["etapes"]?.liste ?? []).compactMap(\.texte), id)
            let source = Recettes.source(r)
            XCTAssertEqual(source.texte, f["source_texte"]?.texte, id)
            XCTAssertEqual(source.lien, f["lien"]?.texte, id)
            var nb = 1.0
            for e in f["etats"]?.liste ?? [] {
                if let pas = e["pas"]?.nombre { nb = Recettes.portionsApres(nb, pas: pas) }
                let macros = Recettes.macrosFiche(r, nb: nb)
                XCTAssertEqual(macros.map { [$0.valeur, $0.libelle] }, (e["macros"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(id) à \(nb)")
                XCTAssertEqual(Recettes.notePortions(r, nb: nb), e["note"]?.texte, "\(id) à \(nb)")
                XCTAssertEqual(Recettes.textePortions(nb), e["nb"]?.texte, "\(id) à \(nb)")
                XCTAssertEqual(Recettes.texteAjout(nb: nb, repas: repas), e["bouton"]?.texte, "\(id) à \(nb)")
                XCTAssertEqual(nb <= 0.5, e["moinsDesactive"] == .bool(true), "\(id) à \(nb)")
                etats += 1
            }
        }
        print("Fiches de recette : \(v["fiches"]?.liste?.count ?? 0) fiches, \(etats) états")
        XCTAssertGreaterThan(etats, 2000)
    }

    /// Le même calcul d'empreinte que le relevé : FNV sur les unités UTF-16 du texte.
    private func empreinte(_ s: String) -> Double {
        var h: UInt32 = 2166136261
        for u in s.utf16 { h = (h ^ UInt32(u)) &* 16777619 }
        return Double(h)
    }

    func testLaBibliothequeDAskesis() throws {
        let v = try vecteurs()
        let b = BibliothequeRecettes.askesis
        var recherches = 0, vides = 0
        for l in v["bibliotheque"]?.liste ?? [] {
            let categorie = l["categorie"]?.texte ?? "", recherche = l["recherche"]?.texte ?? ""
            let a = (l["affinages"]?.liste ?? []).map { $0 == .bool(true) }
            let reste = l["reste"]?.nombre ?? 0
            let tri = BibliothequeRecettes.Tri(rawValue: l["tri"]?.texte ?? "") ?? .nom
            let affinages = BibliothequeRecettes.Affinages(proteinees: a[0], reste: a[1], vege: a[2])
            let ou = "\(categorie) « \(recherche) » \(a) reste \(reste) tri \(tri)"
            let liste = b.liste(categorie: categorie, recherche: recherche, affinages: affinages, reste: reste, tri: tri)
            let q = Calculs.normaliserRecherche(.texte(recherche))
            let avecCategorie = !q.isEmpty || categorie == "toutes"
            XCTAssertEqual(liste.count, Int(l["total"]?.nombre ?? -1), ou)
            let noms = liste.map(Recettes.nom)
            let metas = liste.map { BibliothequeRecettes.resume($0, avecCategorie: avecCategorie) }
            XCTAssertEqual(Array(zip(noms, metas).prefix(25)).map { [$0.0, $0.1] }, (l["premiers"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, ou)
            XCTAssertEqual(empreinte(noms.joined(separator: "\n")), l["hash"]?.nombre, "ordre des noms : \(ou)")
            XCTAssertEqual(empreinte(metas.joined(separator: "\n")), l["hashMetas"]?.nombre, "valeurs : \(ou)")
            XCTAssertEqual(BibliothequeRecettes.compte(liste.count, recherche: !q.isEmpty), l["compte"]?.texte, ou)

            // Les boutons : catégories (celle du moment enfoncée, sauf pendant une recherche), affinages, tris.
            let chips = b.categoriesPresentes.map { [$0.nom, $0.cle == categorie && q.isEmpty ? "true" : "false"] }
            XCTAssertEqual(chips, (l["chips"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, ou)
            let resteActif = affinages.reste && reste > 0
            let aff = BibliothequeRecettes.libellesAffinages(reste: reste).map { e -> [JSONValeur] in
                let actif = e.cle == "reste" ? resteActif : e.cle == "proteinees" ? affinages.proteinees : affinages.vege
                return [.texte(e.libelle), .texte(actif ? "true" : "false"), .bool(e.grise)]
            }
            XCTAssertEqual(aff, (l["aff"]?.liste ?? []).map { $0.liste ?? [] }, ou)
            XCTAssertEqual(BibliothequeRecettes.Tri.allCases.map { $0 == tri ? "true" : "false" }, (l["tris"]?.liste ?? []).compactMap(\.texte), ou)
            if liste.isEmpty {
                vides += 1
                XCTAssertEqual(BibliothequeRecettes.aucune(filtres: resteActif || affinages.proteinees || affinages.vege), l["vide"]?.texte, ou)
            }
            if !q.isEmpty { recherches += 1 }
        }
        print("Bibliothèque : \(v["bibliotheque"]?.liste?.count ?? 0) listes, \(recherches) recherches, \(vides) vides")
        XCTAssertGreaterThan(recherches, 250)
        XCTAssertGreaterThan(vides, 40)
    }

    func testLesRecettesNeSontPasLentes() {
        // La bibliothèque se construit une fois (normalisation de tous les textes) puis chaque frappe filtre vite.
        let debut = Date()
        let b = BibliothequeRecettes.askesis
        _ = b.liste(categorie: "toutes", recherche: "poulet", affinages: .init(), reste: 0, tri: .nom)
        let construction = Date().timeIntervalSince(debut)
        let suite = Date()
        for mot in ["riz", "tarte aux pommes", "saumon citron", "chocolat"] { _ = b.liste(categorie: "toutes", recherche: mot, affinages: .init(vege: true), reste: 0, tri: .proteines) }
        print("Bibliothèque : construite en \(Int(construction * 1000)) ms, 4 recherches en \(Int(Date().timeIntervalSince(suite) * 1000)) ms")
        XCTAssertLessThan(construction, 20)
    }
}
