import XCTest
@testable import AskesisCoeur

/// Ce que la fiche d'un exercice montre sans dépendre du compte : photos, consignes, faisceaux, niveau de force —
/// comme l'appli web (Tests/generer-seances.js, Vecteurs/fiches.json).
final class FichesTests: XCTestCase {
    private static var garde: JSONValeur?
    private func releve() throws -> JSONValeur {
        if let r = FichesTests.garde { return r }
        let url = try XCTUnwrap(Bundle.module.url(forResource: "fiches", withExtension: "json", subdirectory: "Vecteurs"))
        let r = try JSONValeur(donnees: Data(contentsOf: url))
        FichesTests.garde = r
        return r
    }

    private func textes(_ v: JSONValeur?) -> [String] { (v?.liste ?? []).compactMap(\.texte) }
    private func nombres(_ v: JSONValeur?) -> [Double] { (v?.liste ?? []).compactMap(\.nombre) }

    func testLesPhotosEtLesConsignes() throws {
        let r = try releve(), m = try XCTUnwrap(r["medias"])
        XCTAssertEqual(Double(Bibliotheque.photosBase.count), m["photos"]?.nombre)
        XCTAssertEqual(Double(Bibliotheque.consignesBase.count), m["consignes"]?.nombre)
        XCTAssertEqual(Double(Bibliotheque.consignesBase.values.reduce(0) { $0 + $1.count }), m["etapes"]?.nombre)
        XCTAssertGreaterThan(Bibliotheque.photosBase.count, 400)
        XCTAssertGreaterThan(Bibliotheque.consignesBase.count, 600)
        let biblio = Bibliotheque()
        let exemples = m["exemples"]?.liste ?? []
        XCTAssertGreaterThan(exemples.count, 80)
        for x in exemples {
            let id = x["id"]?.texte ?? ""
            let exo = try XCTUnwrap(biblio.trouver(id), id)
            let media = Bibliotheque.media(exo)
            XCTAssertEqual(media.photos, textes(x["img"]), id)
            XCTAssertEqual(media.consignes, textes(x["ins"]), id)
            let p = media.photos.first.flatMap(Bibliotheque.provenance)
            if let photo = media.photos.first, photo.contains("/free-exercise-db@") {
                // L'appli web ne reconnaît pas ce dépôt quand il est suivi de sa version : l'app dit d'où vient la photo.
                XCTAssertNil(x["source"]?.texte, id)
                XCTAssertEqual(p, Bibliotheque.Provenance(texte: "Photo : free-exercise-db (domaine public)", lien: "https://github.com/yuhonas/free-exercise-db"), id)
            } else {
                XCTAssertEqual(p?.texte, x["source"]?.texte, id)
                XCTAssertEqual(p?.lien, x["lien"]?.texte, id)
            }
        }
        // Les provenances de toutes les photos de la bibliothèque (certaines n'en ont pas à dire), dont aucune ne
        // vient d'une source interdite.
        var vues = Set<String>()
        for (id, photos) in Bibliotheque.photosBase {
            let p = Bibliotheque.provenance(photos[0])
            vues.insert("\(p?.texte ?? "null")|\(p?.lien ?? "null")")
            XCTAssertFalse(photos.contains(where: Bibliotheque.interdite), id)
            XCTAssertTrue(photos.allSatisfy { $0.hasPrefix("https://") }, id)
        }
        // Toutes les photos de la bibliothèque disent d'où elles viennent — y compris celles que l'appli web laisse
        // sans mention (« null|null » dans son relevé).
        XCTAssertEqual(vues, Set(textes(m["provenances"]).filter { $0 != "null|null" } + ["Photo : free-exercise-db (domaine public)|https://github.com/yuhonas/free-exercise-db"]))
        XCTAssertEqual(vues.count, 3)
        let interdits = r["interdits"]?.liste ?? []
        XCTAssertGreaterThan(interdits.count, 5)
        for x in interdits { XCTAssertEqual(Bibliotheque.interdite(x.liste?[0].texte ?? ""), x.liste?[1] == true, x.canonique) }
        // Un exercice créé par quelqu'un : ses photos, sauf d'une source interdite — ses consignes restent.
        let perso = try XCTUnwrap(Exercice(perso: ["id": "perso_1", "nom": "Essai", "img": ["https://exemple.fr/a.jpg", "https://exemple.fr/b.jpg"], "ins": ["Un", "Deux"]]))
        XCTAssertEqual(Bibliotheque.media(perso).photos, ["https://exemple.fr/a.jpg", "https://exemple.fr/b.jpg"])
        XCTAssertEqual(Bibliotheque.media(perso).consignes, ["Un", "Deux"])
        XCTAssertNil(Bibliotheque.provenance("https://exemple.fr/a.jpg"))
        let interdit = try XCTUnwrap(Exercice(perso: ["id": "perso_2", "nom": "Essai", "img": ["https://exemple.fr/a.jpg", "https://WGER.de/b.jpg"], "ins": ["Un"]]))
        XCTAssertEqual(Bibliotheque.media(interdit).photos, [])
        XCTAssertEqual(Bibliotheque.media(interdit).consignes, ["Un"])
        let sansPhoto = try XCTUnwrap(Exercice(perso: ["id": "perso_3", "nom": "Essai", "ins": ["Un"]]))
        XCTAssertEqual(Bibliotheque.media(sansPhoto).consignes, [])
    }

    func testLesFaisceaux() throws {
        let r = try releve()
        let table = try XCTUnwrap(r["tableFaisceaux"]?.objet)
        XCTAssertEqual(Faisceaux.table.count, table.count)
        for (g, liste) in table { XCTAssertEqual(Faisceaux.table[g]?.map { [$0.cle, $0.nom, $0.court] }, liste.liste?.map(textes), g) }
        var manuels = 0, estimes = 0, coiffes = 0
        var regles = Set<String>()
        func verifier(_ exo: Exercice, _ attendu: JSONValeur?, _ coiffe: JSONValeur?, _ ou: String) {
            XCTAssertEqual(Faisceaux.groupes(exo), (attendu?.liste ?? []).compactMap { $0.liste?[0].texte }, ou)
            for x in attendu?.liste ?? [] {
                let g = x.liste?[0].texte ?? ""
                let parts = Faisceaux.repartition(exo, g)
                XCTAssertEqual(parts.map { JSONValeur.objet($0.mapValues { .nombre($0) }).canonique } ?? "null", x.liste?[1].canonique, "\(ou), \(g)")
                let choisis = Faisceaux.manuels(exo, g)
                XCTAssertEqual(choisis != nil, x.liste?[3] == true, "\(ou), \(g)")
                let niveaux = choisis ?? Faisceaux.niveaux(Faisceaux.estimee(exo, g))
                XCTAssertEqual(JSONValeur.objet(niveaux.mapValues { .nombre(Double($0)) }).canonique, x.liste?[2].canonique, "\(ou), \(g)")
                if choisis != nil { manuels += 1 } else { estimes += 1 }
                regles.insert(g + ":" + (x.liste?[1].canonique ?? ""))
            }
            XCTAssertEqual(Carnet.texteCoiffe(exo), coiffe.flatMap { $0.texte }, ou)
            XCTAssertEqual(Carnet.coiffe(exo), coiffe?.texte != nil, ou)
            if coiffe?.texte != nil { coiffes += 1 }
        }
        let biblio = Bibliotheque()
        let tous = r["faisceaux"]?.liste ?? []
        XCTAssertGreaterThan(tous.count, 1100)
        for x in tous {
            let id = x.liste?[0].texte ?? ""
            let exo = try XCTUnwrap(biblio.trouver(id), id)
            verifier(exo, x.liste?[1], x.liste?[2], id)
        }
        for x in r["inventes"]?.liste ?? [] {
            let exo = try XCTUnwrap(Exercice(perso: x["exo"] ?? .nul), x.canonique)
            verifier(exo, x["faisceaux"], x["coiffe"], exo.id)
            // La fiche montre les mêmes faisceaux : ceux qui comptent, le principal en avant.
            let lignes = Faisceaux.lignes(exo)
            XCTAssertEqual(lignes.lignes.map(\.groupe), Faisceaux.groupes(exo).map(Bibliotheque.nomGroupe), exo.id)
            XCTAssertEqual(lignes.estimes, (x["faisceaux"]?.liste ?? []).contains { $0.liste?[3] != true }, exo.id)
        }
        XCTAssertGreaterThanOrEqual(manuels, 3)
        XCTAssertGreaterThan(estimes, 1500)
        XCTAssertGreaterThan(coiffes, 3)
        // Les règles par nom sont bien toutes passées : des dizaines de répartitions différentes.
        XCTAssertGreaterThan(regles.count, 40)
    }

    func testLeNiveauDeForce() throws {
        let r = try releve()
        let standards = try XCTUnwrap(r["standards"]?.objet)
        XCTAssertEqual(NiveauForce.standards.count, standards.count)
        for (cle, s) in standards {
            XCTAssertEqual(NiveauForce.standards[cle]?.h, nombres(s["h"]), cle)
            XCTAssertEqual(NiveauForce.standards[cle]?.f, nombres(s["f"]), cle)
        }
        XCTAssertEqual(JSONValeur.objet(NiveauForce.parExercice.mapValues { .texte($0) }).canonique, r["standardParExercice"]?.canonique)
        XCTAssertEqual(NiveauForce.noms, textes(r["nomsNiveaux"]))
        XCTAssertEqual(NiveauForce.centiles, nombres(r["centiles"]))
        let auj = try XCTUnwrap(r["aujourdHui"]?.texte)
        let cas = r["niveaux"]?.liste ?? []
        XCTAssertGreaterThan(cas.count, 150)
        var sans = 0, sansSerie = 0, rangs = Set<Int>()
        for (k, x) in cas.enumerated() {
            let id = x["id"]?.texte ?? "", pc = x["pc"]?.nombre ?? 0, genre = x["genre"]?.texte ?? "", ou = "cas \(k) (\(id), \(pc) kg, « \(genre) »)"
            let carnet = Carnet(programmes: [], historique: x["historique"]?.liste ?? [], profil: ["gender": .texte(genre), "weight": .nombre(pc)], biblio: Bibliotheque())
            // Le sexe donné, ou celui du profil : le même niveau.
            let n = carnet.niveauForce(id, poidsCorps: pc, genre: k % 2 == 0 ? genre : nil)
            let brut = x["brut"] ?? .nul
            guard brut.objet != nil else {
                XCTAssertNil(n, ou)
                XCTAssertEqual(x["jauge"]?["sans"]?.texte, Carnet.FicheExercice.sansRepereDeForce, ou)
                sans += 1
                continue
            }
            let niveau = try XCTUnwrap(n, ou)
            XCTAssertEqual(niveau.seuilsKg, nombres(brut["seuilsKg"]), ou)
            XCTAssertEqual(niveau.poidsCorps, brut["poidsCorps"]?.nombre, ou)
            XCTAssertEqual(niveau.ratio, brut["ratio"]?.nombre, ou)
            XCTAssertEqual(niveau.position, brut["position"]?.nombre, ou)
            XCTAssertEqual(niveau.centile, brut["centile"]?.nombre, ou)
            XCTAssertEqual(niveau.rang.map(Double.init), brut["indexNiveau"]?.nombre, ou)
            XCTAssertEqual(niveau.nom, brut["niveau"]?.texte, ou)
            XCTAssertEqual(niveau.best?.valeur, brut["best"]?["valeur"]?.nombre, ou)
            XCTAssertEqual(niveau.best?.poids?.canonique, brut["best"]?["poids"]?.canonique, ou)
            XCTAssertEqual(niveau.best?.reps?.canonique, brut["best"]?["reps"]?.canonique, ou)
            if let rang = niveau.rang { rangs.insert(rang) } else { sansSerie += 1 }
            let j = carnet.jauge(niveau, aujourdHui: auj), web = try XCTUnwrap(x["jauge"], ou)
            XCTAssertEqual(JSONValeur.liste(j.paliers.map { [.texte($0.nom), .texte(lisse($0.charge))] }).canonique, web["legende"]?.canonique, ou)
            // Le repère sur la jauge : au dixième de pour cent (le navigateur réécrit « 9.0% » en « 9% »).
            XCTAssertEqual(j.position.flatMap { Double(MathJS.fixe($0, 1)) }, web["marqueur"]?.texte.flatMap { Double($0.dropLast()) }, ou)
            XCTAssertEqual(j.titre.map(lisse), web["titre"]?.texte, ou)
            XCTAssertEqual(lisse(j.note), web["note"]?.texte, ou)
            XCTAssertEqual(j.rang, niveau.rang, ou)
        }
        XCTAssertGreaterThan(sans, 10)
        XCTAssertGreaterThan(sansSerie, 10)
        // Tous les niveaux sont passés : en dessous du premier seuil, puis de Débutant à Élite.
        XCTAssertEqual(rangs, [-1, 0, 1, 2, 3, 4])
    }

    /// `toFixed` : l'arrondi sur la valeur exacte du nombre.
    func testUnNombreADecimalesFixes() throws {
        let cas = try XCTUnwrap(releve()["fixes"]?.liste)
        XCTAssertGreaterThan(cas.count, 30)
        for x in cas {
            let v = try XCTUnwrap(x.liste?[0].nombre)
            for d in 0...3 { XCTAssertEqual(MathJS.fixe(v, d), x.liste?[d + 1].texte, "\(v) à \(d) décimales") }
        }
        XCTAssertEqual(MathJS.fixe(-0.0, 2), "0.00")
        XCTAssertEqual(MathJS.fixe(1.005, 2), "1.00")
        XCTAssertEqual(MathJS.fixe(2.5, 0), "3")
    }

    /// Les textes relevés à l'écran de l'appli web ont leurs espaces réunis en une seule : même traitement des deux côtés.
    private func lisse(_ t: String) -> String {
        var s = "", blanc = false
        for u in t.unicodeScalars {
            if JSONValeur.estBlancJS(u) { blanc = true } else {
                if blanc && !s.isEmpty { s.append(" ") }
                blanc = false
                s.unicodeScalars.append(u)
            }
        }
        return s
    }
}
