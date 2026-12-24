import XCTest
@testable import AskesisCoeur

/// Apple Intelligence sur l'iPhone, face au faux serveur : le texte (repas décrit, coach, idées, bilan) se fait sans réseau et
/// sans accord, la photo seulement quand l'iPhone la lit (iOS 27), l'IA en ligne reste le moteur quand on la choisit ou
/// quand Apple Intelligence manque, et les programmes restent en ligne.
final class MoteurLocalTests: XCTestCase {
    private var racine: URL!
    private let jour = "2026-12-08"

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-moteur-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    /// Un faux moteur : ce qu'il sait faire, ce qu'il répond, ce qu'on lui a demandé.
    actor FauxMoteur: MoteurLocalIA {
        var disponible: EtatMoteurLocal
        var repas: Result<String, ErreurMoteurLocal> = .success("{}")
        var choix: Result<String, ErreurMoteurLocal> = .success("{\"choix\": []}")
        var libre: Result<String, ErreurMoteurLocal> = .success("Bravo, continue.")
        private(set) var demandesRepas: [(texte: String, photo: Bool, connus: String)] = []
        private(set) var mesures: [String?] = []
        private(set) var consignesChoix: [String] = []
        private(set) var consignesLibres: [String] = []

        init(_ etat: EtatMoteurLocal) { disponible = etat }

        func regler(repas r: Result<String, ErreurMoteurLocal>? = nil, choix c: Result<String, ErreurMoteurLocal>? = nil, libre l: Result<String, ErreurMoteurLocal>? = nil, etat e: EtatMoteurLocal? = nil) {
            if let r { repas = r }
            if let c { choix = c }
            if let l { libre = l }
            if let e { disponible = e }
        }

        func etat() async -> EtatMoteurLocal { disponible }
        func analyserRepas(texte: String, photo: Data?, connus: String) async throws -> String {
            demandesRepas.append((texte, photo != nil, connus))
            return try repas.get()
        }
        func analyserRepas(texte: String, photo: Data?, connus: String, mesure: String?) async throws -> String {
            mesures.append(mesure)
            return try await analyserRepas(texte: texte, photo: photo, connus: connus)
        }
        func choisir(consigne: String) async throws -> String {
            consignesChoix.append(consigne)
            return try choix.get()
        }
        func repondre(consigne: String) async throws -> String {
            consignesLibres.append(consigne)
            return try libre.get()
        }
    }

    @MainActor
    private func app(_ faux: any Transport, moteur: (any MoteurLocalIA)?) -> Application {
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        a.moteurLocal = moteur
        return a
    }

    private func serveurPret(iaPrete: Bool = true) async -> FauxSupabase {
        let faux = FauxSupabase()
        await faux.ajouterCompte(Banc.email, Banc.motDePasse, id: "u1")
        await faux.poser("pseudos", [["utilisateur": "u1", "pseudo": "moi.fit", "partage_seances": true]])
        await faux.poser("profil", [["utilisateur": "u1", "donnees": ["height": 180, "age": 30, "gender": "m", "weight": 72, "maj": 40], "maj": 40]])
        await faux.poser("aliments_base", Demonstration.base())
        if !iaPrete { await faux.fixerEtatIA(["pret": false]) }
        return faux
    }

    @MainActor
    private func connecte(_ faux: FauxSupabase, moteur: (any MoteurLocalIA)?) async -> Application {
        let a = app(faux, moteur: moteur)
        await a.demarrer()
        let r = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(r)
        // L'IA du compte et celle de l'iPhone ont été lues au lancement.
        if moteur != nil {
            for _ in 0..<300 where a.etatIAIphone == nil { try? await Task.sleep(for: .milliseconds(10)) }
        } else {
            for _ in 0..<30 where a.clientIA?.etat == nil { try? await Task.sleep(for: .milliseconds(10)) }
        }
        return a
    }

    private func repasJSON(_ l: [(String, Double, Double, Double, Double, Double)]) -> String {
        let a: [JSONValeur] = l.map { ["name": .texte($0.0), "grams": .nombre($0.1), "marge": 10, "kcal100": .nombre($0.2), "p100": .nombre($0.3), "c100": .nombre($0.4), "f100": .nombre($0.5), "x": -1, "y": -1] }
        return JSONValeur.objet(["type": "aliment", "nom": "", "aliments": .liste(a)]).json
    }

    private let texteSeul = EtatMoteurLocal(appareil: true, vision: false)
    private let avecVision = EtatMoteurLocal(appareil: true, vision: true)

    // MARK: Ce qui se propose

    @MainActor
    func testLIAEnLigneQuiNeRepondaitPasAuLancementEstRelue() async throws {
        let faux = await serveurPret(iaPrete: false)
        let a = await connecte(faux, moteur: nil)
        XCTAssertFalse(a.iaPrete)
        XCTAssertFalse(a.iaPourRepas)
        // Elle répond maintenant (le réseau est revenu) : relue à l'ouverture de « Ajouter » ou au retour dans l'app.
        await faux.fixerEtatIA(["pret": true])
        await a.actualiserIA()
        XCTAssertTrue(a.iaPrete)
        XCTAssertTrue(a.iaPourRepas)
    }

    @MainActor
    func testPhotoIASeProposeAvecAppleIntelligenceMemeQuandLIAEnLigneEstChoisie() async throws {
        let faux = await serveurPret(iaPrete: false)
        let a = await connecte(faux, moteur: FauxMoteur(texteSeul))
        a.choisirMoteurIA(.gemini)
        XCTAssertFalse(a.iaSurIphone)
        XCTAssertFalse(a.iaPrete)
        XCTAssertTrue(a.iaPourRepas)
    }

    // MARK: L'IA en ligne coupée

    /// Coupée (l'app native pour l'instant) : rien ne part au serveur, même s'il répond ; le texte se fait sur l'iPhone, ce qui
    /// devait partir en ligne est refusé sans demander l'accord, et sans Apple Intelligence la photo IA le dit.
    @MainActor
    func testIAEnLigneCoupeeRienNePartAuServeur() async throws {
        let faux = await serveurPret()
        let moteur = FauxMoteur(texteSeul)
        let a = app(faux, moteur: moteur)
        a.iaEnLigneCoupee = true
        await a.demarrer()
        let r = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(r)
        for _ in 0..<300 where a.etatIAIphone == nil { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(a.iaPrete, "le serveur répondrait, mais on ne lui demande rien")
        XCTAssertTrue(a.iaSurIphone)
        XCTAssertTrue(a.iaPourRepas)
        a.choisirMoteurIA(.gemini)
        XCTAssertEqual(a.moteurIAChoisi, .apple)
        XCTAssertEqual(a.clientIA?.moteurActif(), .apple)

        let bilan = try await a.clientIA?.generer("Bilan de la semaine", tache: "periode")
        XCTAssertEqual(bilan, "Bravo, continue.")
        // Les programmes aussi : sur l'iPhone, sans accord.
        let programme = try await a.clientIA?.generer("Un programme", tache: "programme")
        XCTAssertEqual(programme, "Bravo, continue.")
        XCTAssertTrue(a.iaPourProgramme)
        XCTAssertFalse(a.accordIAEnAttente)

        // Sans Apple Intelligence : pas de photo IA, et l'analyse dit pourquoi.
        await moteur.regler(etat: .absent)
        await a.majMoteurIA()
        XCTAssertFalse(a.iaPourRepas)
        XCTAssertFalse(a.iaPourProgramme)
        do {
            _ = try await a.clientIA?.generer("Un programme", tache: "programme")
            XCTFail("sans IA sur l'iPhone, rien ne part en ligne")
        } catch let e as ErreurIA {
            XCTAssertEqual(e.affiche, ClientIA.iaEnLigneCoupee)
        }
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Pomme et riz"
        await m.analyser()
        XCTAssertEqual(m.erreur, EtatMoteurLocal.absent.raison + ". " + ClientIA.iaEnLigneCoupee)

        let appels = await faux.compter("/functions/v1/ia")
        XCTAssertEqual(appels, 0)
        let demandes = await faux.demandesRecues()
        XCTAssertTrue(demandes.isEmpty)
    }

    // MARK: Un repas décrit

    @MainActor
    func testUnRepasDecritSeFaitSurLIPhoneSansReseauNiAccord() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(repas: .success(repasJSON([("Pomme", 150, 52, 0.3, 14, 0.2), ("Riz basmati", 100, 130, 2.7, 28, 0.3)])),
                            choix: .success("{\"choix\": [{\"aliment\": 1, \"entree\": 1}]}"))
        let a = await connecte(faux, moteur: moteur)
        XCTAssertTrue(a.iaSurIphone)
        XCTAssertFalse(a.iaPrete)
        XCTAssertTrue(a.iaPourTexte)
        XCTAssertEqual(a.etatIAIphone, texteSeul)

        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Pomme et riz basmati"
        XCTAssertNil(m.essais)
        await m.analyser()
        XCTAssertNil(m.erreur)
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertEqual(m.moteur, .apple)
        // Rien n'est parti vers l'IA en ligne, et aucun accord n'a été demandé.
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 0)
        XCTAssertFalse(a.accordIAEnAttente)
        XCTAssertNil(a.accordIADonne)
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 1)
        XCTAssertEqual(vues[0].texte, "Pomme et riz basmati")
        XCTAssertFalse(vues[0].photo)
        // Le même résultat que pour l'IA en ligne : le poids estimé, ta base au même nom, sinon CIQUAL ; plus de second
        // appel au moteur pour choisir parmi les entrées.
        XCTAssertEqual(m.detecte.aliments.count, 2)
        XCTAssertEqual(m.detecte.aliments[0].nom, "Pomme")
        XCTAssertEqual(m.detecte.aliments[0].source, "Ta base")
        XCTAssertEqual(m.detecte.aliments[1].nom, "Riz basmati")
        XCTAssertEqual(m.detecte.aliments[1].source, "CIQUAL (Anses)")
        XCTAssertEqual(m.detecte.aliments[1].grammes, 100)   // les 100 g estimés, sans la marge de 10 %
        let choix = await moteur.consignesChoix
        XCTAssertEqual(choix.count, 0)
        // Les aliments se notent au repas comme avec l'IA en ligne.
        let suite = await m.ajouter()
        XCTAssertEqual(suite, .fini)
        XCTAssertEqual((a.depot?.coffre.journees[jour]?["meals"]?["lunch"]?.liste ?? []).count, 2)
    }

    @MainActor
    /// Les aliments habituels ne sont plus donnés au moteur de l'iPhone : il recopiait leurs noms sur des assiettes qui
    /// n'en avaient pas (banc d'essai, `ia-entrainement/liaison/`).
    func testLesAlimentsHabituelsNeSontPlusDonnesAuMoteur() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(repas: .success(repasJSON([("Pomme", 150, 52, 0.3, 14, 0.2)])))
        let a = await connecte(faux, moteur: moteur)
        a.depot?.ajouterAliment(["name": "Yaourt grec", "grams": 125, "kcal": 120, "p": 10, "c": 5, "f": 6], jour: jour, repas: "snack")
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Une pomme"
        await m.analyser()
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 1)
        XCTAssertEqual(vues[0].connus, "")
    }

    // MARK: La photo

    @MainActor
    func testUnePhotoSansVisionDemandeUneDescription() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.choisirPhoto(PhotoPourIA(jpeg: Data(repeating: 7, count: 2000), vignette: Data([4, 2])))
        await m.analyser()
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertEqual(m.erreur, "Sur cet iPhone, Apple Intelligence lit le texte mais pas encore les photos (iOS 27). Décris ton repas en quelques mots.")
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 0)
    }

    @MainActor
    func testUnePhotoAvecDescriptionSansVisionNEnvoieQueLeTexte() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(repas: .success(repasJSON([("Pomme", 150, 52, 0.3, 14, 0.2)])))
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Une pomme"
        m.choisirPhoto(PhotoPourIA(jpeg: Data(repeating: 7, count: 2000), vignette: Data([4, 2])))
        await m.analyser()
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertFalse(m.photoAnalysee)
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 1)
        XCTAssertFalse(vues[0].photo)
    }

    @MainActor
    func testUnePhotoEstLueQuandLIPhoneLaLit() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(avecVision)
        await moteur.regler(repas: .success(repasJSON([("Pomme", 150, 52, 0.3, 14, 0.2)])))
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.choisirPhoto(PhotoPourIA(jpeg: Data(repeating: 7, count: 2000), vignette: Data([4, 2])))
        await m.analyser()
        XCTAssertEqual(m.etat, .resultat)
        XCTAssertTrue(m.photoAnalysee)
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 1)
        XCTAssertTrue(vues[0].photo)
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 0)

        // La mesure du capteur de profondeur part avec la photo ; sans photo lue, elle ne part pas.
        let mesure = MesurePhoto.texte(distance: 0.35, focale35: 26, largeur: 3024, hauteur: 4032)
        m.choisirPhoto(PhotoPourIA(jpeg: Data(repeating: 7, count: 2000), mesure: mesure))
        await m.analyser()
        await moteur.regler(etat: texteSeul)
        m.description = "Une pomme"
        await m.analyser()
        let mesures = await moteur.mesures
        XCTAssertEqual(mesures, [nil, mesure, nil])
    }

    /// À 35 cm, avec l'objectif principal d'un iPhone (26 mm), une photo en portrait couvre environ 35 × 47 cm ; trop près,
    /// trop loin ou sans focale, pas de mesure.
    func testLaMesureDeLaPhoto() {
        XCTAssertEqual(MesurePhoto.texte(distance: 0.35, focale35: 26, largeur: 3024, hauteur: 4032),
                       "Mesure de l'iPhone (capteur de profondeur) : le centre de la photo est à 35 cm de l'objectif ; à cette distance, la photo couvre environ 35 cm de large sur 47 cm de haut. Sers-t'en pour estimer la taille de l'assiette et des portions.")
        XCTAssertNil(MesurePhoto.texte(distance: 0.05, focale35: 26, largeur: 3024, hauteur: 4032))
        XCTAssertNil(MesurePhoto.texte(distance: 3, focale35: 26, largeur: 3024, hauteur: 4032))
        XCTAssertNil(MesurePhoto.texte(distance: 0.35, focale35: 0, largeur: 3024, hauteur: 4032))
    }

    // MARK: Un échec, un autre moteur

    @MainActor
    func testUnEchecEstDitSousLeNomDuMoteurSansRepriseEnLigne() async throws {
        let faux = await serveurPret()
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(repas: .failure(ErreurMoteurLocal("Demande trop longue pour l'IA de l'iPhone.")))
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Un grand banquet"
        await m.analyser()
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertEqual(m.erreur, "Apple Intelligence : Demande trop longue pour l'IA de l'iPhone.")
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 0)
    }

    @MainActor
    func testUneReponseSansAlimentDitQuAucunAlimentNEstDetecte() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(repas: .success("{\"type\": \"aliment\", \"nom\": \"\", \"aliments\": []}"))
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Rien"
        await m.analyser()
        XCTAssertEqual(m.etat, .saisie)
        XCTAssertEqual(m.erreur, AnalyseIA.aucunAliment)
    }

    @MainActor
    func testLIAEnLigneResteLeMoteurQuandOnLaChoisit() async throws {
        let faux = await serveurPret()
        let moteur = FauxMoteur(texteSeul)
        let a = await connecte(faux, moteur: moteur)
        XCTAssertEqual(a.moteurIAChoisi, .apple)
        XCTAssertEqual(a.clientIA?.moteurActif(), .apple)
        a.choisirMoteurIA(.gemini)
        XCTAssertEqual(a.moteurIAChoisi, .gemini)
        XCTAssertEqual(a.clientIA?.moteurActif(), .gemini)
        XCTAssertFalse(a.iaSurIphone)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Une pomme"
        let accord = Task { @MainActor in
            for _ in 0..<400 {
                if a.accordIAEnAttente { a.repondreAccordIA(true); return }
                try? await Task.sleep(for: .milliseconds(5))
            }
        }
        await m.analyser()
        await accord.value
        XCTAssertEqual(m.moteur, .gemini)
        XCTAssertEqual(m.etat, .resultat)
        let demandes = await faux.demandesRecues()
        XCTAssertGreaterThan(demandes.count, 0)
        let vues = await moteur.demandesRepas
        XCTAssertEqual(vues.count, 0)
        // Le choix survit à un nouveau lancement ; revenir à Apple Intelligence l'efface.
        a.choisirMoteurIA(.apple)
        XCTAssertEqual(a.moteurIAChoisi, .apple)
        XCTAssertTrue(a.iaSurIphone)
    }

    @MainActor
    func testSansAppleIntelligenceLIAEnLigneRepond() async throws {
        let faux = await serveurPret()
        let moteur = FauxMoteur(EtatMoteurLocal(appareil: false, vision: false, raison: "Apple Intelligence est désactivée dans Réglages"))
        let a = await connecte(faux, moteur: moteur)
        XCTAssertFalse(a.iaSurIphone)
        XCTAssertTrue(a.iaPrete)
        XCTAssertEqual(a.etatIAIphone?.raison, "Apple Intelligence est désactivée dans Réglages")
        XCTAssertEqual(a.clientIA?.moteurActif(), .gemini)
    }

    @MainActor
    func testSansMoteurBranche() async throws {
        let faux = await serveurPret(iaPrete: false)
        let a = await connecte(faux, moteur: nil)
        XCTAssertFalse(a.iaSurIphone)
        XCTAssertFalse(a.iaPourTexte)
        XCTAssertNil(a.etatIAIphone)
        let m = ModeleAnalyseIA(application: a, jour: jour, repas: "lunch")
        m.description = "Une pomme"
        await m.analyser()
        XCTAssertEqual(m.erreur, "L'IA n'est pas activée sur ton compte.")
    }

    // MARK: Coach, idées, bilan, programmes

    @MainActor
    func testLeCoachLesIdeesEtLeBilanSeFontSurLIPhone() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        let a = await connecte(faux, moteur: moteur)
        let client = try XCTUnwrap(a.clientIA)
        let t = try await client.generer("Analyse ma journée", tache: "journee")
        XCTAssertEqual(t, "Bravo, continue.")
        let p = try await client.generer("Analyse ma période", tache: "periode")
        XCTAssertEqual(p, "Bravo, continue.")
        let r = try await client.generer("Des idées", tache: "recettes")
        XCTAssertEqual(r, "Bravo, continue.")
        let libres = await moteur.consignesLibres
        XCTAssertEqual(libres, ["Analyse ma journée", "Analyse ma période", "Des idées"])
        let demandes = await faux.demandesRecues()
        XCTAssertEqual(demandes.count, 0)
        // Les programmes restent en ligne : sans IA du compte, ils ne partent pas.
        let pret = await client.pretPour(tache: "programme")
        XCTAssertFalse(pret)
        let pretJournee = await client.pretPour(tache: "journee")
        XCTAssertTrue(pretJournee)
    }

    @MainActor
    func testLAnalyseDeLaJourneeParAppleIntelligence() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        let a = await connecte(faux, moteur: moteur)
        let m = ModeleRepas(application: a)
        m.aller(jour)
        await m.analyserJour()
        XCTAssertNil(m.alerteIA)
        XCTAssertEqual(m.analyseJour, .texte("Bravo, continue."))
        let libres = await moteur.consignesLibres
        XCTAssertEqual(libres.count, 1)
    }

    @MainActor
    func testUnEchecDuCoachEstReprisEnLigneQuandLIADuCompteEstLa() async throws {
        let faux = await serveurPret()
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(libre: .failure(ErreurMoteurLocal("Demande trop longue pour l'IA de l'iPhone.")))
        let a = await connecte(faux, moteur: moteur)
        let client = try XCTUnwrap(a.clientIA)
        let accord = Task { @MainActor in
            for _ in 0..<400 {
                if a.accordIAEnAttente { a.repondreAccordIA(true); return }
                try? await Task.sleep(for: .milliseconds(5))
            }
        }
        await faux.scripterIA([(200, ["candidates": [["content": ["parts": [["text": "Réponse en ligne."]]]]], "pro": false, "restant": 2])])
        let t = try await client.generer("Analyse ma journée", tache: "journee")
        await accord.value
        XCTAssertEqual(t, "Réponse en ligne.")
    }

    @MainActor
    func testUnEchecDuCoachEstDitSansIADuCompte() async throws {
        let faux = await serveurPret(iaPrete: false)
        let moteur = FauxMoteur(texteSeul)
        await moteur.regler(libre: .failure(ErreurMoteurLocal("Demande trop longue pour l'IA de l'iPhone.")))
        let a = await connecte(faux, moteur: moteur)
        do {
            _ = try await a.clientIA?.generer("Analyse ma journée", tache: "journee")
            XCTFail("L'échec aurait dû être dit")
        } catch let e as ErreurIA {
            XCTAssertEqual(e.affiche, "Apple Intelligence : Demande trop longue pour l'IA de l'iPhone.")
        }
    }
}
