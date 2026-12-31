import XCTest
@testable import AskesisCoeur

/// Les données gardées sur l'appareil : relues telles quelles, et jamais abîmées par une écriture coupée.
final class StockageTests: XCTestCase {
    private var racine: URL!

    override func setUp() async throws {
        racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-stockage-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: racine)
    }

    private func dossier(_ nom: String = "compte") -> URL { racine.appendingPathComponent(nom) }

    private func fichiers(_ d: URL) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: d.path)) ?? []).sorted() }

    /// Une suite d'états d'un compte, chacun un pas après le précédent : repas notés, profil, synchro, suppression.
    private func etats(_ n: Int, jours: Int = 6) -> [Coffre] {
        var c = Coffre()
        var sortie: [Coffre] = []
        for k in 0..<n {
            let jour = Banc.jour(2900 + k % jours)
            var j = c.journees[jour]?.objet ?? Coffre.journeeVide
            let repas = Calculs.repas[k % 4]
            var m = j["meals"]?.objet ?? [:]
            m[repas] = .liste((m[repas]?.liste ?? []) + [["name": .texte("Pâtes « n° \(k) » 🍝 \\ \"al dente\""), "kcal": .nombre(Double(120 + k) + 0.5), "id": .texte("a\(k)")]])
            j["meals"] = .objet(m)
            j["maj"] = .nombre(Double(1_796_724_000_000 + k))
            c.journees[jour] = .objet(j)
            c.marques[jour] = Double(k + 1)
            switch k % 7 {
            case 1: c.profil["weight"] = .nombre(70 + Double(k) / 10)
            case 2:   // une synchro : la journée est partie, sa base et sa version connue sont notées
                c.marques.removeValue(forKey: jour)
                c.bases[jour] = .objet(j)
                c.connus["journees", default: [:]][jour] = Double(1_796_724_000_000 + k)
                c.curseurs["journees"] = Double(1_796_724_000_000 + k)
            case 3: c.programmes.append(["id": .texte("p\(k)"), "nom": "Haut du corps", "exercices": []])
            case 4: c.seances.insert(["id": .texte("s\(k)"), "date": .texte(jour), "exercices": [["series": [["fait": true]]]]], at: 0)
            case 5:   // suppression : la marque datée, et la ligne ôtée
                if !c.programmes.isEmpty {
                    let id = c.programmes.removeFirst()["id"]?.texte ?? ""
                    c.tombes["programmes_musculation", default: [:]][id] = Double(k)
                    c.exercicesSupprimes.insert("exo-\(k)")
                }
            case 6:   // une vieille base sort de la fenêtre ; la table des versions connues est refaite
                // La bibliothèque partagée vient d'être relue : des corrections de plus, les exercices des autres comptes.
                if k % 14 == 6 {
                    c.corrections.append(["id": .texte("e\(k)"), "donnees": ["nom": .texte("Renommé n° \(k)")], "maj": .nombre(Double(k))])
                    c.communaute = [["id": .texte("autre_\(k)"), "nom": "Tirage des autres", "groupe": "dos", "perso": true]]
                } else {
                    c.corrections = []
                    c.communaute = []
                }
                if let vieille = c.bases.keys.sorted().first { c.bases.removeValue(forKey: vieille) }
                c.connus["journees"] = c.connus["journees"]?.filter { $0.value.truncatingRemainder(dividingBy: 2) == 0 }
                c.dernierReset = Double(k)
            default:   // une séance de musculation en cours, qui avance, puis qui se termine
                if k % 21 == 14 {
                    c.seanceEnCours = nil
                    c.reposEnCours = [:]
                } else {
                    c.seanceEnCours = ["programmeId": .nul, "debut": .nombre(Double(k)), "notes": "", "exercices": [["exerciceId": "e1", "series": [["poids": .nombre(Double(k) + 0.5), "reps": 8, "fait": true]]]]]
                    c.reposEnCours = k % 14 == 0 ? [:] : ["0_0": Double(1_796_724_000_000 + k)]
                }
            }
            sortie.append(c)
        }
        return sortie
    }

    @MainActor
    func testCeQuiEstGardeSeRelit() async throws {
        let s = try Stockage(dossier: dossier())
        XCTAssertEqual(s.coffre, Coffre())
        XCTAssertFalse(s.repartiDeZero)
        XCTAssertEqual(fichiers(dossier()), ["instantane-1.json", "journal-1.jsonl"])
        let suite = etats(40)
        for c in suite {
            s.garder(c)
            XCTAssertNil(s.erreur)
            XCTAssertEqual(Stockage.relire(dossier: dossier()), c)
        }
        // L'app rouverte retrouve tout, sans rien réécrire ; ce qu'elle note ensuite s'ajoute à la suite.
        let rouvert = try Stockage(dossier: dossier())
        XCTAssertEqual(rouvert.coffre, suite.last)
        XCTAssertFalse(rouvert.repartiDeZero)
        XCTAssertEqual(fichiers(dossier()), ["instantane-1.json", "journal-1.jsonl"])
        var apres = try XCTUnwrap(suite.last)
        apres.profil["prenom"] = "Zoé"
        rouvert.garder(apres)
        XCTAssertEqual(try Stockage(dossier: dossier()).coffre, apres)
    }

    /// Entre deux états quelconques, ce qui est noté comme « changé » suffit à passer de l'un à l'autre.
    @MainActor
    func testLaDifferenceSuffitARetrouverLEtat() async throws {
        let suite = [Coffre()] + etats(60)
        var paires = 0
        for i in stride(from: 0, to: suite.count, by: 3) {
            for j in stride(from: 0, to: suite.count, by: 7) {
                var c = suite[i]
                if let d = suite[j].difference(depuis: c) { c.appliquer(d) } else { XCTAssertEqual(suite[i], suite[j]) }
                XCTAssertEqual(c, suite[j], "de l'état \(i) à l'état \(j)")
                paires += 1
            }
        }
        XCTAssertGreaterThan(paires, 150)
        // Le coffre entier se relit de son écriture.
        for c in suite { XCTAssertEqual(Coffre(json: c.json), c) }
    }

    /// Un repas noté dans un compte de plusieurs années n'écrit que sa journée, pas le compte entier.
    @MainActor
    func testUnRepasNEcritQueSaJournee() async throws {
        var c = Coffre()
        for k in 0..<1500 {
            c.journees[Banc.jour(k)] = ["meals": ["breakfast": [], "lunch": [["name": "Riz", "kcal": 352.5, "p": 7, "c": 78, "f": 1]], "snack": [], "dinner": []], "weight": 70, "maj": 5]
        }
        let s = try Stockage(dossier: dossier())
        s.garder(c)
        let avant = try Data(contentsOf: dossier().appendingPathComponent("journal-1.jsonl")).count
        XCTAssertGreaterThan(avant, 100_000)

        c.journees[Banc.jour(1499)] = ["meals": ["breakfast": [], "lunch": [], "snack": [], "dinner": [["name": "Soupe", "kcal": 90]]], "maj": 6]
        c.marques[Banc.jour(1499)] = 1
        s.garder(c)

        let ajoute = try Data(contentsOf: dossier().appendingPathComponent("journal-1.jsonl")).count - avant
        XCTAssertLessThan(ajoute, 400, "octets ajoutés pour une journée changée")
        XCTAssertEqual(Stockage.relire(dossier: dossier()), c)
        // Rien n'a changé : rien n'est écrit.
        s.garder(c)
        XCTAssertEqual(try Data(contentsOf: dossier().appendingPathComponent("journal-1.jsonl")).count, avant + ajoute)
    }

    /// L'app tuée pendant qu'elle écrivait : quel que soit l'octet où l'écriture s'est arrêtée, on retrouve un état
    /// entier — celui d'avant l'enregistrement coupé — jamais un mélange. Et ce qui est noté ensuite n'est pas perdu.
    @MainActor
    func testUneEcritureCoupeeNAbimeRien() async throws {
        let source = dossier("source")
        let s = try Stockage(dossier: source)
        let suite = etats(30)
        var fins: [Int] = []   // la taille du journal après chaque enregistrement
        for c in suite {
            s.garder(c)
            fins.append(try Data(contentsOf: source.appendingPathComponent("journal-1.jsonl")).count)
        }
        let journal = try Data(contentsOf: source.appendingPathComponent("journal-1.jsonl"))
        var essais = 0
        for coupe in stride(from: 0, through: journal.count, by: 29) {
            let copie = dossier("coupe-\(coupe)")
            try FileManager.default.createDirectory(at: copie, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source.appendingPathComponent("instantane-1.json"), to: copie.appendingPathComponent("instantane-1.json"))
            try journal.prefix(coupe).write(to: copie.appendingPathComponent("journal-1.jsonl"))
            // L'état attendu : celui du dernier enregistrement écrit en entier.
            let entiers = fins.filter { $0 <= coupe }.count
            let attendu = entiers == 0 ? Coffre() : suite[entiers - 1]
            XCTAssertEqual(Stockage.relire(dossier: copie), attendu, "journal coupé à l'octet \(coupe)")
            // L'app rouverte repart de là, et ce qu'elle note ensuite se relit (rien n'est écrit derrière la ligne coupée).
            let rouvert = try Stockage(dossier: copie)
            XCTAssertEqual(rouvert.coffre, attendu)
            var suivant = attendu
            suivant.profil["note"] = .texte("après la coupure \(coupe)")
            rouvert.garder(suivant)
            XCTAssertEqual(try Stockage(dossier: copie).coffre, suivant, "journal coupé à l'octet \(coupe)")
            essais += 1
        }
        XCTAssertGreaterThan(essais, 100)
    }

    /// Quand le journal a grossi, une photo le remplace : il ne reste qu'une photo et un journal, et rien n'a bougé.
    @MainActor
    func testLaPhotoRemplaceLeJournal() async throws {
        let s = try Stockage(dossier: dossier())
        s.seuil = 3000
        let suite = etats(80)
        for c in suite {
            s.garder(c)
            XCTAssertEqual(Stockage.relire(dossier: dossier()), c)
            let f = fichiers(dossier())
            XCTAssertEqual(f.count, 2, "\(f)")
        }
        let f = fichiers(dossier())
        let generation = try XCTUnwrap(Int(f[0].dropFirst("instantane-".count).dropLast(".json".count)))
        XCTAssertGreaterThan(generation, 5)
        XCTAssertEqual(f, ["instantane-\(generation).json", "journal-\(generation).jsonl"])
        XCTAssertEqual(try Stockage(dossier: dossier()).coffre, suite.last)
    }

    /// L'app tuée pendant la prise d'une photo, à chacun de ses pas : l'état relu est toujours le bon.
    @MainActor
    func testLAppTueePendantUnePhoto() async throws {
        let suite = etats(12)
        let source = dossier("source")
        let s = try Stockage(dossier: source)
        for c in suite.prefix(8) { s.garder(c) }
        let photo1 = try Data(contentsOf: source.appendingPathComponent("instantane-1.json")), journal1 = try Data(contentsOf: source.appendingPathComponent("journal-1.jsonl"))
        try s.photographier()
        for c in suite.suffix(4) { s.garder(c) }
        let photo2 = try Data(contentsOf: source.appendingPathComponent("instantane-2.json")), journal2 = try Data(contentsOf: source.appendingPathComponent("journal-2.jsonl"))
        func monter(_ nom: String, _ contenu: [String: Data]) throws -> URL {
            let d = dossier(nom)
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            for (f, donnees) in contenu { try donnees.write(to: d.appendingPathComponent(f)) }
            return d
        }
        // 1. La nouvelle photo est écrite, l'ancienne pas encore retirée.
        var d = try monter("avant-le-menage", ["instantane-1.json": photo1, "journal-1.jsonl": journal1, "instantane-2.json": photo2, "journal-2.jsonl": journal2])
        XCTAssertEqual(try Stockage(dossier: d).coffre, suite.last)
        XCTAssertEqual(fichiers(d), ["instantane-2.json", "journal-2.jsonl"])
        // 2. La nouvelle photo n'a pas eu le temps d'être écrite, mais le journal d'après a commencé : les deux journaux
        //    se rejouent à la suite sur l'ancienne photo.
        d = try monter("sans-la-photo", ["instantane-1.json": photo1, "journal-1.jsonl": journal1, "journal-2.jsonl": journal2])
        XCTAssertEqual(Stockage.relire(dossier: d), suite.last)
        XCTAssertEqual(try Stockage(dossier: d).coffre, suite.last)
        XCTAssertEqual(fichiers(d), ["instantane-3.json", "journal-3.jsonl"])
        XCTAssertEqual(Stockage.relire(dossier: d), suite.last)
        // 3. La nouvelle photo est abîmée (disque) et l'ancienne est encore là : on repart de l'ancienne et de ses journaux.
        d = try monter("photo-abimee", ["instantane-1.json": photo1, "journal-1.jsonl": journal1, "instantane-2.json": photo2.prefix(photo2.count / 2), "journal-2.jsonl": journal2])
        let repris = try Stockage(dossier: d)
        XCTAssertEqual(repris.coffre, suite.last)
        XCTAssertFalse(repris.repartiDeZero)
        XCTAssertTrue(fichiers(d).contains { $0.hasPrefix("instantane-2.json.illisible-") }, "la photo abîmée est mise de côté, pas effacée : \(fichiers(d))")
        XCTAssertEqual(Stockage.relire(dossier: d), suite.last)
    }

    /// La seule photo est illisible : rien n'est effacé, le compte repart de zéro sur cet appareil (le serveur a tout
    /// ce qui avait été envoyé) et l'app continue d'enregistrer.
    @MainActor
    func testUnePhotoIllisibleEstMiseDeCote() async throws {
        let s = try Stockage(dossier: dossier())
        let suite = etats(10)
        for c in suite { s.garder(c) }
        try Data("ceci n'est plus du JSON".utf8).write(to: dossier().appendingPathComponent("instantane-1.json"))

        let repris = try Stockage(dossier: dossier())

        XCTAssertTrue(repris.repartiDeZero)
        XCTAssertEqual(repris.coffre, Coffre())
        let f = fichiers(dossier())
        XCTAssertTrue(f.contains { $0.hasPrefix("instantane-1.json.illisible-") } && f.contains { $0.hasPrefix("journal-1.jsonl.illisible-") }, "\(f)")
        repris.garder(suite[3])
        let ensuite = try Stockage(dossier: dossier())
        XCTAssertEqual(ensuite.coffre, suite[3])
        XCTAssertFalse(ensuite.repartiDeZero)
    }

    /// Une écriture échoue en route (plus de place) : l'app continue, l'erreur est dite, rien n'est écrit derrière la
    /// ligne coupée ; à la première écriture qui passe, tout ce qui a été noté entre-temps est gardé.
    @MainActor
    func testUneEcritureQuiEchoue() async throws {
        let s = try Stockage(dossier: dossier())
        let suite = etats(9)
        for c in suite.prefix(3) { s.garder(c) }
        struct PlusDePlace: Error {}
        let ligne = s.ecrire, photo = s.ecrirePhoto
        s.ecrire = { f, d in
            try f.write(contentsOf: d.prefix(d.count / 2))   // la moitié de la ligne arrive sur le disque
            throw PlusDePlace()
        }
        s.ecrirePhoto = { _, _ in throw PlusDePlace() }
        s.garder(suite[3])
        XCTAssertNotNil(s.erreur)
        XCTAssertEqual(s.coffre, suite[2], "ce qui est tenu pour gardé reste ce qui l'est vraiment")
        XCTAssertEqual(Stockage.relire(dossier: dossier()), suite[2])
        s.garder(suite[4])
        XCTAssertNotNil(s.erreur)
        XCTAssertEqual(s.coffre, suite[2])
        XCTAssertEqual(Stockage.relire(dossier: dossier()), suite[2])

        // De la place est revenue : le prochain enregistrement garde tout ce qui a été noté entre-temps, par une photo
        // (rien ne s'écrit derrière la ligne coupée).
        s.ecrire = ligne
        s.ecrirePhoto = photo
        s.garder(suite[5])
        XCTAssertNil(s.erreur)
        XCTAssertEqual(Stockage.relire(dossier: dossier()), suite[5])
        XCTAssertEqual(fichiers(dossier()), ["instantane-2.json", "journal-2.jsonl"])
        for c in suite.suffix(3) { s.garder(c) }
        XCTAssertEqual(try Stockage(dossier: dossier()).coffre, suite.last)

        // L'app tuée juste après l'écriture ratée, sans avoir pu réécrire : à la réouverture, l'état d'avant, entier.
        let autre = try Stockage(dossier: dossier("autre"))
        for c in suite.prefix(3) { autre.garder(c) }
        autre.ecrire = { f, d in
            try f.write(contentsOf: d.prefix(d.count / 2))
            throw PlusDePlace()
        }
        autre.garder(suite[3])
        let rouvert = try Stockage(dossier: dossier("autre"))
        XCTAssertEqual(rouvert.coffre, suite[2])
        rouvert.garder(suite[6])
        XCTAssertEqual(try Stockage(dossier: dossier("autre")).coffre, suite[6])
    }

    /// Deux comptes sur le même appareil : chacun son dossier, rien ne passe de l'un à l'autre ; un compte supprimé
    /// ne laisse rien.
    @MainActor
    func testDeuxComptesNeSeMelangentPas() async throws {
        let suite = etats(6)
        let a = try Stockage(dossier: dossier("u1")), b = try Stockage(dossier: dossier("u2"))
        a.garder(suite[5])
        b.garder(suite[1])
        XCTAssertEqual(try Stockage(dossier: dossier("u1")).coffre, suite[5])
        XCTAssertEqual(try Stockage(dossier: dossier("u2")).coffre, suite[1])
        try Stockage.effacer(dossier: dossier("u1"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: dossier("u1").path))
        XCTAssertEqual(try Stockage(dossier: dossier("u1")).coffre, Coffre())
        XCTAssertEqual(try Stockage(dossier: dossier("u2")).coffre, suite[1])
    }
}
