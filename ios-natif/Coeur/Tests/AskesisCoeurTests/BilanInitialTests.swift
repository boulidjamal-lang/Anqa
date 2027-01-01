import Observation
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
        XCTAssertEqual(modele.erreur, "Choisis ce que tu veux.")
        XCTAssertEqual(modele.etape, 1)
        modele.objectif = "seche"
        modele.aller(2)
        XCTAssertEqual(modele.etape, 2)
        XCTAssertEqual(modele.libelleEtape, "Étape 2 sur 4")
        modele.aller(3)
        XCTAssertEqual(modele.erreur, "Choisis une réponse pour le sexe.")
        XCTAssertNil(modele.auRepos)
        modele.genre = "f"
        XCTAssertEqual(modele.erreur, "", "le reproche s'efface dès qu'on répond")
        modele.age = "31"; modele.taille = "168"; modele.poids = "61,5"
        // Au clavier français, « 61,5 » se lit 61,5 ; ce que le corps brûle au repos se dit aussitôt (Mifflin-St Jeor : 1 349).
        XCTAssertEqual(modele.auRepos?.filter(\.isNumber), "1349")
        // Le poids visé : pas au-dessus pour une sèche, pas maigre (IMC 18,5 : 52,2 kg à 1,68 m), vide permis.
        for (v, dit) in [("64", "vise moins que tes 61,5 kg"), ("50", "vise au moins 53 kg"), ("7", "entre 30 et 300"), ("58,5", ""), ("", "")] {
            let e = BilanInitial.erreurPoidsVise(v, objectif: "seche", taille: "168", poids: "61,5")
            XCTAssertTrue(dit.isEmpty ? e == nil : e?.contains(dit) == true, "« \(v) » : \(e ?? "rien")")
        }
        XCTAssertNotNil(BilanInitial.erreurPoidsVise("60", objectif: "masse", taille: "168", poids: "61,5"))
        XCTAssertNil(BilanInitial.erreurPoidsVise("50", objectif: "masse", taille: "168", poids: "46"), "remonter vers un poids normal est permis")
        XCTAssertNil(BilanInitial.erreurPoidsVise("80", objectif: "maintien", taille: "168", poids: "61,5"), "garder son poids : il ne se demande pas")
        modele.vise = "64"
        modele.aller(3)
        XCTAssertEqual(modele.etape, 2)
        modele.vise = "64"; modele.poids = "61,5"
        XCTAssertTrue(modele.erreur.contains("vise moins"), "le clavier qui se ferme réécrit la même valeur : le reproche reste")
        modele.vise = "58,5"
        modele.aller(3)
        XCTAssertEqual(modele.erreur, "")
        modele.aller(4)
        XCTAssertEqual(modele.erreur, "Choisis la journée qui ressemble à la tienne.")
        modele.pas = 6000
        modele.aller(4)
        modele.interets = []
        modele.aller(5)
        XCTAssertEqual(modele.erreur, "Choisis au moins une chose à suivre.")
        modele.interets = ["nutrition", "muscu"]
        modele.aller(5)
        XCTAssertEqual(modele.etape, 5)
        // Le calcul affiché tombe juste : dépense, moins l'écart, égale l'objectif.
        let compte = try XCTUnwrap(modele.apercu?.compte).map { Double($0.valeur.filter(\.isNumber)) ?? -1 }
        XCTAssertEqual(compte[0] - compte[1], compte[2])
        XCTAssertEqual(modele.apercu?.compte[1].libelle.hasPrefix("Pour perdre environ 0,"), true)
        XCTAssertEqual(modele.apercu?.arrivee?.hasPrefix("À ce rythme, tu arrives à 58,5 kg "), true, modele.apercu?.arrivee ?? "rien")
        XCTAssertFalse(a.bilanInitialAFaire, "le compte de démonstration a déjà été relu et a son profil")
        // « Commencer » referme le questionnaire : l'écran doit apprendre que ce qui l'ouvre a changé (il restait affiché, sans rien faire).
        let temoin = Temoin()
        withObservationTracking { _ = a.bilanInitialAFaire } onChange: { temoin.prevenu = true }
        modele.terminer()
        XCTAssertTrue(temoin.prevenu, "« Commencer » ne referme rien")
        let profil = depot.coffre.profil
        XCTAssertEqual(profil["gender"], .texte("f"))
        XCTAssertEqual(profil["age"], .nombre(31))
        XCTAssertEqual(profil["height"], .nombre(168))
        XCTAssertEqual(profil["pasHabituels"], .nombre(6000))
        XCTAssertEqual(profil["poidsVise"], .nombre(58.5))
        XCTAssertTrue(MathJS.vrai(profil["onboarding"]))
        XCTAssertEqual(profil["premiersPas"]?["interets"], .liste([.texte("nutrition"), .texte("muscu")]))
        let jour = depot.coffre.journees[a.aujourdHui()]
        XCTAssertEqual(jour?["weight"], .nombre(61.5))
        XCTAssertEqual(jour?["goal"], .texte("seche"))
        XCTAssertFalse(a.bilanInitialAFaire)
    }
}

private final class Temoin: @unchecked Sendable { var prevenu = false }
