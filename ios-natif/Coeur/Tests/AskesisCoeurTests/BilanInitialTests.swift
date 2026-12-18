import XCTest
@testable import AskesisCoeur

/// Le bilan initial du cœur Swift est celui de l'appli web (Tests/generer-bilan-initial.js).
final class BilanInitialTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "bilan-initial", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesErreursEtLObjectifSontCeuxDeLAppliWeb() throws {
        let v = try releve()
        let jour = v["aujourdHui"]?.texte ?? ""
        var erreurs = 0, apercus = 0, planchers = 0
        for (k, c) in (v["cas"]?.liste ?? []).enumerated() {
            let genre = c["genre"]?.texte
            let age = c["age"]?.texte ?? "", taille = c["taille"]?.texte ?? "", poids = c["poids"]?.texte ?? ""
            let ou = "cas \(k + 1) (\(genre ?? "-"), \(age) ans, \(taille) cm, \(poids) kg)"
            let erreur = BilanInitial.erreurIdentite(genre: genre, age: age, taille: taille, poids: poids)
            XCTAssertEqual(erreur ?? "", c["erreur"]?.texte, "\(ou) : erreur")
            if erreur != nil { erreurs += 1; continue }
            let a = BilanInitial.apercu(genre: genre ?? "m", age: BilanInitial.nombre(age), taille: BilanInitial.nombre(taille), poids: BilanInitial.nombre(poids),
                                        pas: Int(c["pas"]?.nombre ?? 0), objectif: c["objectif"]?.texte ?? "", aujourdHui: jour)
            let attendu = c["apercu"]
            XCTAssertEqual(a.cible, attendu?["cible"]?.texte, "\(ou) : objectif")
            let lignes = (attendu?["lignes"]?.liste ?? []).map { ($0.liste?[0].texte ?? "", $0.liste?[1].texte ?? "") }
            XCTAssertEqual(a.lignes.map { "\($0.libelle)=\($0.valeur)" }, lignes.map { "\($0.0)=\($0.1)" }, "\(ou) : détail")
            XCTAssertEqual(a.plancher, attendu?["plancher"]?.texte, "\(ou) : plancher")
            apercus += 1
            if a.plancher != nil { planchers += 1 }
        }
        print("Bilan initial : \((v["cas"]?.liste ?? []).count) cas, \(erreurs) erreurs, \(apercus) aperçus dont \(planchers) au plancher")
        XCTAssertGreaterThan(apercus, 300)
        XCTAssertGreaterThan(erreurs, 50)
    }

    @MainActor
    func testTerminerLeBilanEcritLeProfilEtLaJournee() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-bilan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let a = await Demonstration.application(dossier: dossier)
        let depot = try XCTUnwrap(a.depot)
        let modele = ModeleBilanInitial(application: a)
        // Les étapes se refusent tant que la précédente est fausse.
        modele.aller(2)
        XCTAssertEqual(modele.erreur, "Choisis une réponse pour le sexe.")
        XCTAssertEqual(modele.etape, 1)
        modele.genre = "f"; modele.age = "31"; modele.taille = "168"; modele.poids = "61,5"
        // Au clavier français, « 61,5 » se lit 61,5.
        modele.aller(2)
        XCTAssertEqual(modele.erreur, "")
        XCTAssertEqual(modele.etape, 2)
        modele.aller(3)
        XCTAssertEqual(modele.erreur, "Choisis ton niveau d'activité.")
        modele.pas = 6000
        modele.aller(3)
        modele.aller(4)
        XCTAssertEqual(modele.erreur, "Choisis un objectif.")
        modele.objectif = "seche"
        modele.aller(4)
        XCTAssertEqual(modele.etape, 4)
        XCTAssertNotNil(modele.apercu)
        XCTAssertFalse(a.bilanInitialAFaire, "le compte de démonstration a déjà été relu et a son profil")
        modele.terminer()
        let profil = depot.coffre.profil
        XCTAssertEqual(profil["gender"], .texte("f"))
        XCTAssertEqual(profil["age"], .nombre(31))
        XCTAssertEqual(profil["height"], .nombre(168))
        XCTAssertEqual(profil["pasHabituels"], .nombre(6000))
        XCTAssertTrue(MathJS.vrai(profil["onboarding"]))
        XCTAssertEqual(profil["premiersPas"]?["interets"], .liste([.texte("nutrition"), .texte("muscu"), .texte("cardio")]))
        let jour = depot.coffre.journees[a.aujourdHui()]
        XCTAssertEqual(jour?["weight"], .nombre(61.5))
        XCTAssertEqual(jour?["goal"], .texte("seche"))
        XCTAssertFalse(a.bilanInitialAFaire)
    }
}
