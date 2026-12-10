import XCTest
@testable import AskesisCoeur

/// Ce qu'un aliment qu'on vient de noter devient pour la base partagée (`addItemToMeal`) : chaque chemin d'ajout (saisie, produit
/// de la recherche, déjà mangé, code-barres) y envoie l'aliment sous sa source, sauf ceux que la base a déjà ; une valeur hors de
/// l'ordinaire attend qu'on la garde. Et la vignette de la photo d'un repas, gardée sur l'iPhone.
final class PartageAjoutTests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-partage-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func connecte() async -> (Application, FauxSupabase) {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        await faux.poser("aliments_base", Demonstration.base())
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        await a.demarrer()
        let erreur = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(erreur)
        return (a, faux)
    }

    /// Laisse le temps à l'envoi, qui ne se fait pas attendre.
    private func partages(_ faux: FauxSupabase, attendus: Int) async -> [[String: JSONValeur]] {
        for _ in 0..<150 where await faux.lignes("aliments_partages").count < attendus { try? await Task.sleep(for: .milliseconds(10)) }
        // Un envoi de trop aurait eu le temps d'arriver.
        try? await Task.sleep(for: .milliseconds(60))
        return await faux.lignes("aliments_partages")
    }

    private func produit(_ nom: String, _ source: String, kcal: Double = 200) -> Produit {
        Produit(nom: nom, source: source, nutriments: ["energy-kcal_100g": kcal, "proteins_100g": 10, "carbohydrates_100g": 20, "fat_100g": 5])
    }

    @MainActor
    func testUneSaisieDeZeroRejointLaBase() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAjout(application: a, jour: jour, repas: "dinner")
        var s = Repas.Saisie()
        (s.nom, s.quantite, s.kcal100, s.proteines100, s.glucides100, s.lipides100) = ("Gâteau de la voisine", "100", "300", "5", "40", "12")
        XCTAssertNil(m.noter(s))
        let l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.count, 1)
        XCTAssertEqual(l.first?["nom"]?.texte, "Gâteau de la voisine")
        XCTAssertEqual(l.first?["source"]?.texte, "manuel")
        XCTAssertEqual(l.first?["kcal100"]?.nombre, 300)
    }

    @MainActor
    func testUnProduitDeLaRechercheEstPartageSelonSaSource() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAjout(application: a, jour: jour, repas: "lunch")
        // Ceux que notre base connaît n'ont rien à y ajouter.
        for source in ["base", "perso", "partage"] { m.ajouter(Portion(produit("Déjà chez nous \(source)", source), cle: "c-\(source)")) }
        var aucun = await partages(faux, attendus: 1)
        XCTAssertEqual(aucun.count, 0)
        // USDA garde sa source, le reste est « manuel ».
        m.ajouter(Portion(produit("Pomme américaine", "usda"), cle: "c-usda"))
        m.ajouter(Portion(produit("Biscuit de supermarché", "off"), cle: "c-off"))
        aucun = await partages(faux, attendus: 2)
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: aucun.map { ($0["nom"]?.texte ?? "", $0["source"]?.texte ?? "") }),
                       ["Pomme américaine": "usda", "Biscuit de supermarché": "manuel"])
    }

    @MainActor
    func testUneSaisieModifieeRejointLaBaseSeulementSiElleChangeDeNom() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAjout(application: a, jour: jour, repas: "lunch")
        // « Modifier les valeurs » d'un produit de notre base, sans changer son nom : rien à envoyer.
        var s = Portion(produit("Skyr nature", "base"), cle: "c1").saisie
        XCTAssertEqual([s.origine, s.nomOrigine], ["base", "Skyr nature"])
        XCTAssertNil(m.noter(s))
        var aucun = await partages(faux, attendus: 1)
        XCTAssertEqual(aucun.count, 0)
        // Les mêmes valeurs corrigées, sous un autre nom : un nouvel aliment.
        s.nom = "Skyr nature maison"
        XCTAssertNil(m.noter(s))
        aucun = await partages(faux, attendus: 1)
        XCTAssertEqual(aucun.map { $0["nom"]?.texte }, ["Skyr nature maison"])
        XCTAssertEqual(aucun.first?["source"]?.texte, "manuel")
        // Même nom écrit autrement (casse, accents) : c'est le même.
        var t = Portion(produit("Crème fraîche", "partage"), cle: "c2").saisie
        t.nom = "  CREME FRAICHE "
        XCTAssertNil(m.noter(t))
        let toujours = await partages(faux, attendus: 2)
        XCTAssertEqual(toujours.count, 1)
        // Un produit d'USDA corrigé garde sa source.
        var u = Portion(produit("Banane américaine", "usda"), cle: "c3").saisie
        u.nom = "Banane américaine"
        XCTAssertNil(m.noter(u))
        let usda = await partages(faux, attendus: 2)
        XCTAssertEqual(usda.last?["source"]?.texte, "usda")
    }

    @MainActor
    func testUneValeurHorsDeLOrdinaireNEnvoieRienAvantDEtreGardee() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAjout(application: a, jour: jour, repas: "dinner")
        var s = Repas.Saisie()
        (s.nom, s.quantite, s.kcal100) = ("Festin de la voisine", "100", "2000")
        XCTAssertNil(m.noter(s))
        XCTAssertNotNil(m.question)
        var l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.count, 0)
        m.repondre(garder: true)
        l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.map { $0["nom"]?.texte }, ["Festin de la voisine"])
        // Retiré : rien n'est envoyé.
        var t = Repas.Saisie()
        (t.nom, t.quantite, t.kcal100) = ("Faute de frappe", "100", "3000")
        XCTAssertNil(m.noter(t))
        m.repondre(garder: false)
        l = await partages(faux, attendus: 2)
        XCTAssertEqual(l.count, 1)
    }

    @MainActor
    func testUnProduitScanneRejointLaBaseSauSiNousLAvons() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAjout(application: a, jour: jour, repas: "snack")
        func scanne(_ nom: String, base: Bool) -> ProduitScanne {
            ProduitScanne(nom: nom, code: base ? "111" : "222", marque: "", kcal100: 250, p100: 6, c100: 30, f100: 10, unite: nil, sansDonnees: false,
                          source: base ? "ta base" : "OpenFoodFacts", dansNotreBase: base)
        }
        XCTAssertEqual(m.ajouter(scanne("Déjà chez nous", base: true), quantite: "50"), .ajoute)
        var l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.count, 0)
        XCTAssertEqual(m.ajouter(scanne("Nouveau produit", base: false), quantite: "50"), .ajoute)
        l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.first?["nom"]?.texte, "Nouveau produit")
        XCTAssertEqual(l.first?["source"]?.texte, "scan")
        XCTAssertEqual(l.first?["code_barre"]?.texte, "222")
    }

    @MainActor
    func testUnAlimentDejaMangeSeRepartageSousSaSource() async throws {
        let (a, faux) = await connecte()
        let depot = try XCTUnwrap(a.depot)
        depot.ajouterAliment(["name": "Taboulé du traiteur", "grams": 200, "kcal": 300, "p": 8, "c": 40, "f": 10], jour: "2026-12-07", repas: "lunch")
        let m = ModeleAjout(application: a, jour: jour, repas: "lunch")
        let cle = try XCTUnwrap(m.lignes.first { $0.nom == "Taboulé du traiteur" }?.id)
        m.basculer(cle)
        let l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.map { $0["nom"]?.texte }, ["Taboulé du traiteur"])
        XCTAssertEqual(l.first?["source"]?.texte, "historique")
    }

    @MainActor
    func testUnePortionDeRecetteNeSePartagePas() async throws {
        let (a, faux) = await connecte()
        let recette: JSONValeur = ["id": "r1", "nom": "Mon gratin", "portions": 1, "ingredients": [["nom": "Pomme de terre", "grammes": 300, "kcal100": 77, "p100": 2, "c100": 17, "f100": 0.1]]]
        let refus = await a.enregistrerRecette(recette)
        XCTAssertNil(refus)
        a.noterPortion(recette: "r1", jour: jour, repas: "dinner")
        let l = await partages(faux, attendus: 1)
        XCTAssertEqual(l.count, 0)
    }

    // MARK: La vignette de la photo

    @MainActor
    func testLaVignetteDUnRepasResteSurLIPhone() async throws {
        let (a, _) = await connecte()
        XCTAssertNil(a.photoRepas(jour: jour, repas: "lunch"))
        let v1 = Data([1, 2, 3]), v2 = Data([9, 9])
        a.garderPhotoRepas(v1, jour: jour, repas: "lunch")
        XCTAssertEqual(a.photoRepas(jour: jour, repas: "lunch"), v1)
        XCTAssertNil(a.photoRepas(jour: jour, repas: "dinner"))
        XCTAssertNil(a.photoRepas(jour: "2026-12-07", repas: "lunch"))
        // Une nouvelle photo du même repas remplace l'ancienne.
        a.garderPhotoRepas(v2, jour: jour, repas: "lunch")
        XCTAssertEqual(a.photoRepas(jour: jour, repas: "lunch"), v2)
        // Elle suit le repas à l'écran.
        let ecran = ModeleRepas(application: a)
        ecran.aller(jour)
        XCTAssertEqual(ecran.sections.first { $0.id == "lunch" }?.photo, v2)
        XCTAssertNil(ecran.sections.first { $0.id == "dinner" }?.photo)
        // Rien à garder : rien n'est gardé.
        a.garderPhotoRepas(Data(), jour: jour, repas: "snack")
        XCTAssertNil(a.photoRepas(jour: jour, repas: "snack"))
    }

    @MainActor
    func testOnNeGardeQueLesQuarantePlusRecentes() async throws {
        let (a, _) = await connecte()
        for k in 0..<45 { a.garderPhotoRepas(Data([UInt8(k)]), jour: Jours.decaler("2026-10-01", k), repas: "lunch") }
        XCTAssertNil(a.photoRepas(jour: "2026-10-01", repas: "lunch"))
        XCTAssertNil(a.photoRepas(jour: Jours.decaler("2026-10-01", 4), repas: "lunch"))
        XCTAssertEqual(a.photoRepas(jour: Jours.decaler("2026-10-01", 5), repas: "lunch"), Data([5]))
        XCTAssertEqual(a.photoRepas(jour: Jours.decaler("2026-10-01", 44), repas: "lunch"), Data([44]))
        // Refaire la photo d'un vieux repas le rajeunit : il survit aux suivants.
        a.garderPhotoRepas(Data([77]), jour: Jours.decaler("2026-10-01", 5), repas: "lunch")
        a.garderPhotoRepas(Data([78]), jour: "2026-12-01", repas: "lunch")
        XCTAssertEqual(a.photoRepas(jour: Jours.decaler("2026-10-01", 5), repas: "lunch"), Data([77]))
        XCTAssertNil(a.photoRepas(jour: Jours.decaler("2026-10-01", 6), repas: "lunch"))
        // Les vignettes sont aussi sur le disque : une autre session les retrouve.
        a.cachePhotosRepas = [:]
        XCTAssertEqual(a.photoRepas(jour: Jours.decaler("2026-10-01", 5), repas: "lunch"), Data([77]))
    }

    @MainActor
    func testLaPhotoAnalyseeRestePourLeRepas() async throws {
        let (a, faux) = await connecte()
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.choisirPhoto(PhotoPourIA(jpeg: Data(repeating: 7, count: 2000), vignette: Data([4, 2])))
        m.description = "du riz"
        let accord = Task { @MainActor in
            for _ in 0..<400 { if a.accordIAEnAttente { a.repondreAccordIA(true); return }; try? await Task.sleep(for: .milliseconds(5)) }
        }
        await faux.scripterIA([(200, ["candidates": [["content": ["parts": [["text": .texte(JSONValeur.objet(["type": "aliment", "aliments": [["name": "Riz", "grams": 100, "marge": 0, "kcal100": 130, "p100": 2.7, "c100": 28, "f100": 0.3]]]).json)]]]]], "pro": false, "restant": 2])])
        await m.analyser()
        await accord.value
        XCTAssertNil(a.photoRepas(jour: jour, repas: "lunch"))
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        XCTAssertEqual(a.photoRepas(jour: jour, repas: "lunch"), Data([4, 2]))
    }
}
