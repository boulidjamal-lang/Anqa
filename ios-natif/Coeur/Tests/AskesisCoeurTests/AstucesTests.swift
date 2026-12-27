import XCTest
@testable import AskesisCoeur

/// Les astuces du cœur Swift sont celles de l'appli web (Tests/generer-astuces.js) : mêmes identifiants, écrans, parties,
/// groupes et IA ; mêmes astuces vues, relancées ou coupées, pour des profils tirés au hasard.
final class AstucesTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "astuces", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    func testLesAstucesSontCellesDuSite() throws {
        let v = try releve()
        let web = try XCTUnwrap(v["astuces"]?.liste)
        let app = Astuces.toutes(ia: true)
        XCTAssertEqual(Set(app.map(\.id)), Set(web.compactMap { $0["id"]?.texte }), "les mêmes identifiants")
        for w in web {
            let id = w["id"]?.texte ?? ""
            guard let a = app.first(where: { $0.id == id }) else { continue }
            XCTAssertEqual(a.ecran, w["ecran"]?.texte, "\(id) : écran")
            XCTAssertEqual(a.partie, w["partie"]?.texte, "\(id) : partie")
            XCTAssertEqual(a.groupe, w["groupe"]?.texte, "\(id) : groupe")
            XCTAssertEqual(a.ia, w["ia"]?.bool, "\(id) : IA")
        }
        // L'ordre de chaque écran est celui du site, sauf Profil (l'objectif y vient avant les réglages) et la séance en cours
        // (un exercice à la fois : la série d'abord, puis « Toute la séance » avec ses exercices et le corps).
        let autrement = { (id: String) in id.hasPrefix("profil-") || id.hasPrefix("session-") }
        XCTAssertEqual(app.map(\.id).filter { !autrement($0) }, web.compactMap { $0["id"]?.texte }.filter { !autrement($0) })
        XCTAssertEqual(app.map(\.id).filter { $0.hasPrefix("session-") }, ["session-series", "session-glisser", "session-volume", "session-terminer"])
        XCTAssertEqual(Set(Astuces.applicables(ia: false).map(\.id)), Set((v["applicables"]?["sansIA"]?.liste ?? []).compactMap(\.texte)))
        XCTAssertEqual(Set(Astuces.applicables(ia: true).map(\.id)), Set((v["applicables"]?["avecIA"]?.liste ?? []).compactMap(\.texte)))
    }

    func testVuesRelanceesEtCoupeesCommeSurLeSite() throws {
        let cas = try XCTUnwrap(try releve()["cas"]?.liste)
        var coupees = 0
        for (k, c) in cas.enumerated() {
            var profil = c["avant"]?.objet ?? [:]
            let ia = c["ia"]?.bool ?? false
            switch c["geste"]?.texte {
            case "noter": Astuces.noter((c["ids"]?.liste ?? []).compactMap(\.texte), profil: &profil, ia: ia)
            case "relancer": Astuces.relancer(groupe: c["groupe"]?.texte, profil: &profil)
            default: Astuces.activerSiNouveau(profil: &profil)
            }
            let apres = c["apres"] ?? .nul
            for cle in ["astucesVues", "astucesActives", "tutorielVu"] {
                XCTAssertEqual(profil[cle] ?? .nul, apres[cle] ?? .nul, "cas \(k + 1) (\(c["geste"]?.texte ?? "")) : \(cle)")
            }
            if apres["astucesActives"] == .bool(false) && apres["tutorielVu"] == .bool(true) { coupees += 1 }
        }
        XCTAssertGreaterThan(cas.count, 300)
        XCTAssertGreaterThan(coupees, 20)
    }

    func testLaProchaineAstuceDUnEcran() {
        var profil: [String: JSONValeur] = ["astucesVues": .liste([]), "astucesActives": .bool(true)]
        let repas: Set<String> = ["repas-semaine", "repas-bilan", "repas-stats", "repas-plus"]
        var a = Astuces.suivante(ecran: "repas", presentes: repas, profil: profil, ia: false)
        XCTAssertEqual(a?.astuce.id, "repas-semaine")
        XCTAssertEqual(a?.pied, "Astuce 1 sur 4")
        // L'élément de la première n'est pas affiché : la suivante passe devant, à sa place dans le compte.
        a = Astuces.suivante(ecran: "repas", presentes: ["repas-bilan", "repas-plus"], profil: profil, ia: false)
        XCTAssertEqual(a?.astuce.id, "repas-bilan")
        XCTAssertEqual(a?.pied, "Astuce 2 sur 4")
        Astuces.noter(["repas-semaine", "repas-bilan"], profil: &profil, ia: false)
        XCTAssertEqual(Astuces.suivante(ecran: "repas", presentes: repas, profil: profil, ia: false)?.astuce.id, "repas-stats")
        // L'IA change le texte du bilan, et l'astuce du programme par l'IA ne vient qu'avec elle.
        XCTAssertTrue(Astuces.toutes(ia: true).first { $0.id == "repas-bilan" }!.texte.hasSuffix("par l'IA."))
        let seance: Set<String> = ["seance-mode", "seance-corps", "seance-programmes", "seance-ia"]
        Astuces.noter(["seance-mode", "seance-corps", "seance-programmes"], profil: &profil, ia: false)
        XCTAssertNil(Astuces.suivante(ecran: "seance", presentes: seance, profil: profil, ia: false))
        XCTAssertEqual(Astuces.suivante(ecran: "seance", presentes: seance, profil: profil, ia: true)?.pied, "Astuce 4 sur 4")
        // La séance en cours compte à part.
        XCTAssertEqual(Astuces.suivante(ecran: "seance", partie: "session", presentes: ["session-terminer"], profil: profil, ia: false)?.pied, "Astuce 4 sur 4")
        // Coupées : plus rien.
        profil["astucesActives"] = .bool(false)
        XCTAssertNil(Astuces.suivante(ecran: "repas", presentes: repas, profil: profil, ia: false))
    }

    @MainActor
    func testLaCroixMasqueToutLEcranEtLaRelanceLesRemontre() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-astuces-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dossier) }
        let app = await Demonstration.application(dossier: dossier)
        app.depot?.modifierProfil { $0["astucesVues"] = .liste([]); $0["astucesActives"] = .bool(true) }
        let tout: Set<String> = Set(Astuces.toutes(ia: true).map(\.id))
        let premiere = try XCTUnwrap(app.astuce(ecran: "seance", presentes: tout))
        XCTAssertEqual(premiere.astuce.id, "seance-mode")
        app.noterAstuce(premiere.astuce)
        XCTAssertEqual(app.astuce(ecran: "seance", presentes: tout)?.astuce.id, "seance-corps")
        app.masquerAstuces(comme: try XCTUnwrap(app.astuce(ecran: "seance", presentes: tout)).astuce)
        XCTAssertNil(app.astuce(ecran: "seance", presentes: tout))
        // La séance en cours n'est pas touchée par la croix de Séance.
        XCTAssertEqual(app.astuce(ecran: "seance", partie: "session", presentes: tout)?.astuce.id, "session-series")
        XCTAssertEqual(app.astuce(ecran: "repas", presentes: tout)?.astuce.id, "repas-semaine")
        // « Astuces de la musculation » : Séance revient à sa première astuce et s'ouvre en musculation.
        app.relancerAstuces(groupe: "muscu")
        XCTAssertEqual(app.astuce(ecran: "seance", presentes: tout)?.astuce.id, "seance-mode")
        XCTAssertEqual(app.seanceDemandee, "muscu")
        XCTAssertEqual(app.astucesRelancees, 1)
    }
}
