import XCTest
@testable import AskesisCoeur

/// Les photos de progression : le dossier du compte sur le serveur, les liens signés, l'avant / après, l'ajout et la suppression.
/// Les demandes sont celles que supabase-js envoie à l'espace de stockage (liste triée du plus récent, liens signés pour une
/// heure, envoi du fichier avec son type, sa durée de cache et sans écraser, suppression par chemin).
final class PhotosProgressionTests: XCTestCase {
    private var racine: URL!

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-photos-\(UUID().uuidString)")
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
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let a = Application(reglages: r, transport: faux, garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        a.aujourdHui = { "2026-12-08" }
        await a.demarrer()
        let erreur = await a.connecter(email: Banc.email, motDePasse: Banc.motDePasse)
        XCTAssertNil(erreur)
        return (a, faux)
    }

    @MainActor
    func testAucunePhoto() async throws {
        let (a, _) = await connecte()
        let m = ModelePhotosProgression(application: a)
        XCTAssertEqual(m.message, "Chargement…")
        await m.charger()
        XCTAssertEqual(m.message, ModelePhotosProgression.aucune)
        XCTAssertTrue(m.photos.isEmpty)
        XCTAssertNil(m.avantApres)
        XCTAssertEqual(m.date, "2026-12-08")
    }

    @MainActor
    func testLaGrilleEtLAvantApres() async throws {
        let (a, faux) = await connecte()
        // Celles d'un autre compte, un autre type de fichier et un nom sans date : seules les images du compte comptent.
        await faux.poserPhotos(["u1/2026-10-01_aaa0.jpg", "u1/2026-12-07_bbb0.png", "u1/2026-11-15_ccc0.JPEG", "u1/notes.txt", "u1/sans-date.webp", "u2/2026-12-01_zzz0.jpg"])
        let m = ModelePhotosProgression(application: a)
        await m.charger()
        XCTAssertNil(m.message)
        // Les plus récentes d'abord (ordre des noms, décroissant).
        XCTAssertEqual(m.photos.map(\.chemin), ["u1/sans-date.webp", "u1/2026-12-07_bbb0.png", "u1/2026-11-15_ccc0.JPEG", "u1/2026-10-01_aaa0.jpg"])
        XCTAssertEqual(m.photos.map(\.date), ["", "2026-12-07", "2026-11-15", "2026-10-01"])
        XCTAssertTrue(m.photos.allSatisfy { $0.url?.absoluteString.contains("/storage/v1/object/sign/photos-progression/u1/") == true })
        XCTAssertEqual(m.dateAffichee(m.photos[1]), "Hier")
        XCTAssertEqual(m.dateAffichee(m.photos[0]), "")
        XCTAssertEqual(m.dateAffichee(m.photos[3]), "jeu. 1 oct.")
        // L'avant / après : la plus ancienne face à la plus récente.
        XCTAssertEqual(m.avantApres?.avant.chemin, "u1/2026-10-01_aaa0.jpg")
        XCTAssertEqual(m.avantApres?.apres.chemin, "u1/sans-date.webp")
        // Choisies par la personne ; celle qui l'était déjà de l'autre côté change de place.
        m.choisir(m.photos[2], avant: true)
        XCTAssertEqual([m.avantApres?.avant.date, m.avantApres?.apres.date], ["2026-11-15", ""])
        m.choisir(m.photos[1], avant: false)
        XCTAssertEqual([m.avantApres?.avant.date, m.avantApres?.apres.date], ["2026-11-15", "2026-12-07"])
        m.choisir(m.photos[2], avant: false)
        XCTAssertEqual([m.avantApres?.avant.date, m.avantApres?.apres.date], ["2026-12-07", "2026-11-15"])
        // Un choix qui n'existe plus (photo effacée) : la plus ancienne et la plus récente.
        m.choixAvant = "u1/partie.jpg"
        m.choixApres = "u1/partie-aussi.jpg"
        XCTAssertEqual([m.avantApres?.avant.date, m.avantApres?.apres.date], ["2026-10-01", ""])
    }

    @MainActor
    func testAjouterDesPhotos() async throws {
        let (a, faux) = await connecte()
        let m = ModelePhotosProgression(application: a)
        m.date = "2026-12-01"
        await m.ajouter([Data([1, 2, 3]), Data(repeating: 9, count: 5)])
        XCTAssertEqual(m.note, "")
        XCTAssertEqual(m.photos.count, 2)
        let envois = await faux.envoisPhotos
        XCTAssertEqual(envois.count, 2)
        for (i, e) in envois.enumerated() {
            // « identifiant/date_horloge en base 36 + rang.jpg » : l'horloge du banc, 1 796 724 000 000 ms.
            XCTAssertEqual(e.chemin, "u1/2026-12-01_" + String(UInt64(1_796_724_000_000), radix: 36) + "\(i).jpg")
            XCTAssertEqual(e.entetes["content-type"], "image/jpeg")
            XCTAssertEqual(e.entetes["cache-control"], "max-age=3600")
            XCTAssertEqual(e.entetes["x-upsert"], "false")
            XCTAssertEqual(e.entetes["authorization"]?.hasPrefix("Bearer "), true)
            XCTAssertNotNil(e.entetes["apikey"])
        }
        XCTAssertEqual(envois.map(\.octets), [3, 5])
        XCTAssertEqual(m.photos.map(\.date), ["2026-12-01", "2026-12-01"])
        XCTAssertNil(m.message)
    }

    @MainActor
    func testSupprimerUnePhoto() async throws {
        let (a, faux) = await connecte()
        await faux.poserPhotos(["u1/2026-10-01_aaa0.jpg", "u1/2026-11-01_bbb0.jpg"])
        let m = ModelePhotosProgression(application: a)
        await m.charger()
        await m.supprimer(m.photos[0])
        XCTAssertEqual(m.photos.map(\.chemin), ["u1/2026-10-01_aaa0.jpg"])
        let restantes = await faux.photos
        XCTAssertEqual(restantes, ["u1/2026-10-01_aaa0.jpg"])
    }

    @MainActor
    func testHorsConnexionEtErreurs() async throws {
        // Pas de session : rien à lire ni à envoyer.
        var r = Reglages(serveur: Banc.base, clePublique: "cle-publique", dossier: racine)
        r.delaiEnvoi = .milliseconds(15)
        let seul = Application(reglages: r, transport: FauxSupabase(), garde: GardeEnMemoire(), maintenant: { 1_796_724_000 })
        let m = ModelePhotosProgression(application: seul)
        await m.charger()
        XCTAssertEqual(m.message, ModelePhotosProgression.hors)
        await m.ajouter([Data([1])])
        XCTAssertEqual(m.note, ModelePhotosProgression.hors)
        // Le stockage pas encore activé sur le serveur : dit comme l'appli web.
        XCTAssertEqual(ModelePhotosProgression.erreur(ErreurServeur.refus(statut: 404, code: "404", message: "Bucket not found")), ModelePhotosProgression.sqlManquant)
        XCTAssertEqual(ModelePhotosProgression.erreur(ErreurServeur.refus(statut: 500, code: "500", message: "panne")), "Erreur : panne")
    }
}
