import XCTest
@testable import AskesisCoeur

/// Les recettes d'un compte, de bout en bout face au faux serveur : en créer, les manger, ajuster un ingrédient, les
/// retrouver hors ligne, supprimer ; les recettes d'Askēsis et celles que l'administration partage.
final class RecettesCompteTests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-recettes-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    @MainActor
    private func app(_ faux: any Transport, _ garde: GardeEnMemoire = GardeEnMemoire()) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: garde, maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        return a
    }

    private func serveurPret() async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.ajouterCompte("autre@exemple.test", "autre-mot-de-passe", id: "u2")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        return faux
    }

    private let porridge: JSONValeur = ["id": "r1", "nom": "Porridge", "portions": 2, "ingredients": [
        ["nom": "Flocons d'avoine", "grammes": 80, "kcal100": 370, "p100": 13, "c100": 60, "f100": 7],
        ["nom": "Lait", "grammes": 300, "kcal100": 46, "p100": 3.2, "c100": 4.8, "f100": 1.5],
    ]]

    @MainActor
    private func connecte(_ faux: any Transport, _ garde: GardeEnMemoire = GardeEnMemoire()) async -> Application {
        let a = app(faux, garde)
        await a.demarrer()
        let r = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(r)
        return a
    }

    @MainActor
    func testCreerUneRecettePuisLaManger() async throws {
        let faux = await serveurPret()
        let garde = GardeEnMemoire()
        let a = await connecte(faux, garde)
        XCTAssertEqual(a.recettesPerso.count, 0)

        let e = ModeleEditionRecette(application: a)
        XCTAssertEqual(e.titre, "Nouvelle recette")
        let sansNom = await e.enregistrer()
        XCTAssertEqual(sansNom, "Donne un nom à la recette.")
        e.nom = "  Porridge protéiné "
        let sansIngredient = await e.enregistrer()
        XCTAssertEqual(sansIngredient, "Ajoute au moins un ingrédient.")

        // Deux ingrédients, et un nombre de portions qui n'en est pas un (compte pour 1) ; puis 2.
        e.ajouter(.init(id: 0, nom: "Flocons", meta: "", ingredient: ModeleEditionRecette.ingredient(nom: "Flocons d'avoine", grammes: 0, kcal: 370, p: 13.04, c: 60, f: 7)))
        e.ajouter(.init(id: 1, nom: "Lait", meta: "", ingredient: ModeleEditionRecette.ingredient(nom: "Lait", grammes: 300, kcal: 46, p: 3.2, c: 4.8, f: 1.5)))
        e.portions = "abc"
        XCTAssertEqual(e.total.kcal, "508 kcal")
        e.portions = "2"
        e.changerGrammes(0, "80")
        XCTAssertEqual(e.lignes.map(\.grammes), ["80", "300"])
        XCTAssertEqual(e.lignes.map(\.meta), ["370 kcal/100 g", "46 kcal/100 g"])
        XCTAssertEqual(e.total.kcal, "217 kcal")
        XCTAssertEqual(e.total.macros, "Protéines 10 g · Glucides 31 g · Lipides 5 g")
        let ok = await e.enregistrer()
        XCTAssertNil(ok)

        // Sur le serveur, tel que le site le garde ; et sur l'appareil.
        let lignes = await faux.lignes("recettes_perso")
        XCTAssertEqual(lignes.count, 1)
        XCTAssertEqual(lignes.first?["utilisateur"], "u1")
        let enregistree = try XCTUnwrap(lignes.first?["donnees"])
        XCTAssertEqual(enregistree["nom"], "Porridge protéiné")
        XCTAssertEqual(enregistree["portions"], 2)
        XCTAssertEqual(enregistree["id"], lignes.first?["id"])
        XCTAssertEqual(enregistree["ingredients"]?.liste?.first?["p100"], 13)
        XCTAssertEqual(a.recettesPerso.count, 1)

        // La feuille : la recette est la première, et un toucher en note une portion dans le repas visé.
        let m = ModeleRecettes(application: a, jour: jour, repas: "breakfast")
        XCTAssertEqual(m.siennes.map(\.titre), ["Porridge protéiné"])
        XCTAssertEqual(m.siennes.first?.meta, "217 kcal · P 10 g · G 31 g · L 5 g — par portion")
        XCTAssertEqual(m.siennes.first?.ingredients, ["Flocons d'avoine — 40 g", "Lait — 150 g"])
        XCTAssertTrue(m.ajouterUnePortion(Recettes.id(enregistree)))
        let ecran = ModeleRepas(application: a)
        XCTAssertEqual(ecran.sections[0].aliments.map(\.nom), ["Porridge protéiné"])
        XCTAssertEqual(ecran.sections[0].aliments.first?.quantite, "190\u{a0}g")
        XCTAssertEqual(ecran.sections[0].aliments.first?.ingredients.map(\.grammes), ["40", "150"])
        XCTAssertEqual(ecran.sections[0].aliments.first?.kcal, 217)

        // Le poids d'un ingrédient change : le poids de l'aliment et ses calories suivent.
        ecran.changerIngredient(repas: "breakfast", rang: 0, ingredient: 1, texte: "200,5")
        XCTAssertEqual(ecran.sections[0].aliments.first?.quantite, "240,5\u{a0}g")
        XCTAssertEqual(ecran.sections[0].aliments.first?.ingredients.map(\.grammes), ["40", "200,5"])
        XCTAssertEqual(ecran.sections[0].aliments.first?.kcal, 240)   // 40 × 3,7 + 200,5 × 0,46 = 240,2
        ecran.changerIngredient(repas: "breakfast", rang: 0, ingredient: 0, texte: "abc")
        XCTAssertEqual(ecran.sections[0].aliments.first?.ingredients.map(\.grammes), ["0", "200,5"])
        ecran.changerIngredient(repas: "breakfast", rang: 0, ingredient: 7, texte: "50")   // pas d'ingrédient 7 : rien ne change
        XCTAssertEqual(ecran.sections[0].aliments.first?.ingredients.map(\.grammes), ["0", "200,5"])

        // Hors ligne, au lancement suivant : la recette est là, gardée sur l'appareil.
        await faux.couper(true)
        let b = app(faux, garde)
        await b.demarrer()
        XCTAssertEqual(b.etat, .connectee)
        XCTAssertEqual(b.recettesPerso.map(Recettes.nom), ["Porridge protéiné"])
    }

    @MainActor
    func testModifierPuisSupprimerUneRecette() async throws {
        let faux = await serveurPret()
        await faux.poser("recettes_perso", [["utilisateur": "u1", "id": "r1", "donnees": porridge, "maj": 5], ["utilisateur": "u2", "id": "r9", "donnees": ["id": "r9", "nom": "Celle d'un autre", "portions": 1, "ingredients": []], "maj": 5]])
        let a = await connecte(faux)
        // Seules les siennes sont lues à la connexion.
        XCTAssertEqual(a.recettesPerso.map(Recettes.id), ["r1"])

        let e = ModeleEditionRecette(application: a, recette: a.recettesPerso[0])
        XCTAssertEqual(e.titre, "Modifier la recette")
        XCTAssertEqual(e.nom, "Porridge")
        XCTAssertEqual(e.portions, "2")
        e.nom = "Porridge du matin"
        e.portions = "2,5"
        e.retirer(1)
        XCTAssertEqual(e.lignes.map(\.nom), ["Flocons d'avoine"])
        e.changerGrammes(0, "100")
        let enregistre = await e.enregistrer()
        XCTAssertNil(enregistre)
        let apres = await faux.lignes("recettes_perso").first { $0["id"] == "r1" }
        XCTAssertEqual(apres?["donnees"]?["nom"], "Porridge du matin")
        XCTAssertEqual(apres?["donnees"]?["portions"], 2.5)
        XCTAssertEqual(apres?["donnees"]?["ingredients"]?.liste?.count, 1)
        XCTAssertEqual(a.recettesPerso.count, 1, "elle est remplacée, pas ajoutée")

        // Le serveur refuse : rien ne change sur l'appareil.
        await faux.tablesEnErreur(500, "XX000")
        e.nom = "Autre nom"
        let refus = await e.enregistrer()
        XCTAssertEqual(refus, "Enregistrement de la recette impossible : erreur du faux serveur")
        XCTAssertEqual(Recettes.nom(a.recettesPerso[0]), "Porridge du matin")
        let refusSuppression = await e.supprimer()
        XCTAssertEqual(refusSuppression, "Suppression de la recette impossible : erreur du faux serveur")
        XCTAssertEqual(a.recettesPerso.count, 1)
        await faux.tablesEnErreur(nil)

        let supprime = await e.supprimer()
        XCTAssertNil(supprime)
        XCTAssertEqual(a.recettesPerso.count, 0)
        let restantes = await faux.lignes("recettes_perso").map { $0["id"]?.texte }
        XCTAssertEqual(restantes, ["r9"], "celle d'un autre compte reste")
    }

    @MainActor
    func testLesRecettesPartageesParLAdministration() async throws {
        let faux = await serveurPret()
        let partagee: JSONValeur = ["id": "p1", "nom": "Bowl de l'équipe", "portions": 1, "partagee": true, "ingredients": [["nom": "Riz", "grammes": 150, "kcal100": 130, "p100": 2.7, "c100": 28, "f100": 0.3]]]
        await faux.poser("recettes_perso", [
            ["utilisateur": "u2", "id": "p1", "donnees": partagee, "maj": 5],
            ["utilisateur": "u2", "id": "p2", "donnees": ["id": "p2", "nom": "Privée", "portions": 1, "ingredients": []], "maj": 5],
            ["utilisateur": "u1", "id": "p3", "donnees": ["id": "p3", "nom": "Partagée mais à moi", "portions": 1, "partagee": true, "ingredients": []], "maj": 5],
        ])
        let a = await connecte(faux)
        XCTAssertEqual(a.recettesPartagees.map(Recettes.id), ["p1"])
        XCTAssertEqual(a.recettesPartagees.first?["partageePar"], "u2")
        let m = ModeleRecettes(application: a, jour: jour, repas: "lunch")
        XCTAssertEqual(m.siennes.map(\.titre), ["Partagée mais à moi", "Bowl de l'équipe · partagée"])
        XCTAssertTrue(m.ajouterUnePortion("p1"))
        XCTAssertEqual(ModeleRepas(application: a).sections[1].aliments.map(\.nom), ["Bowl de l'équipe"])
    }

    @MainActor
    func testLaFicheEtLaBibliothequeDAskesis() async throws {
        let faux = await serveurPret()
        let a = await connecte(faux)
        let m = ModeleRecettes(application: a, jour: jour, repas: "dinner")
        // Le repas du soir ouvre la catégorie « Plats ».
        XCTAssertEqual(m.categories.filter(\.choisie).map(\.cle), ["plat"])
        XCTAssertGreaterThan(m.askesis.count, 600)
        XCTAssertEqual(m.compte, "\(m.askesis.count)\u{a0}recettes")

        m.chercher("saumon")
        XCTAssertTrue(m.compte.hasSuffix("trouvées"))
        XCTAssertTrue(m.categories.allSatisfy { !$0.choisie }, "pendant une recherche, aucune catégorie n'est enfoncée")
        XCTAssertTrue(m.askesis.allSatisfy { $0.meta.contains(" · ") && $0.meta.contains("par portion") })
        m.chercher("azertyuiop")
        XCTAssertEqual(m.askesis.count, 0)
        XCTAssertEqual(m.vide, "Aucune recette ne correspond.")
        m.basculer(affinage: "vege")
        XCTAssertEqual(m.vide, "Aucune recette ne correspond : retire un filtre pour en voir plus.")
        m.chercher("")
        m.choisir(categorie: "dessert")
        XCTAssertTrue(m.askesis.allSatisfy { $0.meta.contains("kcal") && !$0.meta.hasPrefix("Dessert") })

        // Les affinages et le tri sont gardés d'une ouverture à l'autre.
        m.choisir(tri: .proteines)
        let b = ModeleRecettes(application: a, jour: jour, repas: "lunch")
        XCTAssertEqual(b.tri, .proteines)
        XCTAssertEqual(b.affinages.vege, true)

        // La fiche : de ½ à 4 portions, puis ajoutée au repas.
        let id = try XCTUnwrap(Recettes.askesis.first { $0["id"]?.texte?.hasPrefix("ak-") == true }.map(Recettes.id))
        b.ouvrirFiche(id)
        XCTAssertEqual(b.fiche?.nbTexte, "1\u{a0}portion")
        XCTAssertEqual(b.fiche?.peutDiminuer, true)
        b.changerPortions(-0.5)
        XCTAssertEqual(b.fiche?.nbTexte, "½\u{a0}portion")
        XCTAssertEqual(b.fiche?.peutDiminuer, false)
        b.changerPortions(-0.5)
        XCTAssertEqual(b.fiche?.nb, 0.5)
        for _ in 0..<9 { b.changerPortions(0.5) }
        XCTAssertEqual(b.fiche?.nb, 4)
        XCTAssertEqual(b.fiche?.peutAugmenter, false)
        XCTAssertEqual(b.fiche?.bouton, "4\u{a0}portions au déjeuner".replacingOccurrences(of: "4\u{a0}portions", with: "Ajouter 4\u{a0}portions"))
        XCTAssertTrue(b.ajouterLaFiche())
        let r = try XCTUnwrap(a.recette(id))
        let item = try XCTUnwrap(a.depot?.coffre.journees[jour]?["meals"]?["lunch"]?.liste?.first)
        XCTAssertEqual(item, Recettes.portion(r, nb: 4))
        XCTAssertEqual(item["name"], r["nom"])
    }
}
