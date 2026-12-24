import XCTest
@testable import AskesisCoeur

/// Le cœur Swift rend-il exactement ce que rend l'appli web ? Chaque fichier de `Vecteurs/` vient de l'appli web
/// elle-même (Tests/generer-vecteurs.js) : les arguments d'un appel, et ce qu'elle a rendu.
final class VecteursTests: XCTestCase {

    private func vecteurs(_ nom: String) throws -> [JSONValeur] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Vecteurs"), "fichier \(nom).json absent")
        return try XCTUnwrap(JSONValeur(donnees: Data(contentsOf: url)).liste)
    }

    /// Compare chaque cas ; n'affiche que les trois premiers écarts (un fichier compte des centaines de cas).
    private func comparer(_ nom: String, minimum: Int, _ rendre: ([String: JSONValeur]) -> JSONValeur?, file: StaticString = #filePath, line: UInt = #line) throws {
        let cas = try vecteurs(nom)
        XCTAssertGreaterThanOrEqual(cas.count, minimum, "\(nom) : trop peu de cas", file: file, line: line)
        var ecarts = 0
        for (i, c) in cas.enumerated() {
            let args = c["args"]?.objet ?? [:]
            let attendu = c["attendu"] ?? .nul
            let rendu = rendre(args) ?? .nul
            if rendu != attendu {
                ecarts += 1
                if ecarts <= 3 {
                    XCTFail("\(nom) cas \(i)\n  arguments : \(JSONValeur.objet(args).canonique.prefix(1500))\n  attendu   : \(attendu.canonique.prefix(1500))\n  rendu     : \(rendu.canonique.prefix(1500))", file: file, line: line)
                }
            }
        }
        XCTAssertEqual(ecarts, 0, "\(nom) : \(ecarts) écarts sur \(cas.count) cas", file: file, line: line)
    }

    private func ecrit(_ v: JSONValeur) -> JSONValeur { .texte(v.canonique) }
    private func ecrit(_ l: [JSONValeur]) -> JSONValeur { .texte(JSONValeur.liste(l).canonique) }

    func testOrigine() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "origine", withExtension: "json", subdirectory: "Vecteurs"))
        let o = try JSONValeur(donnees: Data(contentsOf: url))
        XCTAssertNotNil(o["appli_web"]?.texte)
        XCTAssertGreaterThan(o["cas"]?.nombre ?? 0, 3000)
    }

    func testCanonique() throws {
        let cas = try vecteurs("canonique")
        XCTAssertGreaterThanOrEqual(cas.count, 250)
        for (i, c) in cas.enumerated() {
            let v = try JSONValeur(json: XCTUnwrap(c["json"]?.texte))
            XCTAssertEqual(v.canonique, c["attendu"]?.texte, "canonique cas \(i) : \(c["json"]?.texte ?? "")")
            // Relire sa propre écriture redonne la même valeur.
            XCTAssertEqual(try JSONValeur(json: v.canonique), v, "relecture cas \(i)")
        }
    }

    func testNombreCommeJavaScript() throws {
        let cas = try vecteurs("nombre")
        XCTAssertGreaterThanOrEqual(cas.count, 80)
        for (i, c) in cas.enumerated() {
            let source = try XCTUnwrap(c["json"]?.texte)
            let v = try JSONValeur(json: source)
            let n = v.nombreJS
            let rendu = n == 0 && n.sign == .minus ? "-0" : JSONValeur.chaineJS(n)
            XCTAssertEqual(rendu, c["attendu"]?.texte, "Number(\(source)) cas \(i)")
            XCTAssertEqual(JSONValeur.nombre(v.nombreOuZero).canonique, c["ouZero"]?.texte, "Number(\(source)) || 0 cas \(i)")
            XCTAssertEqual(v.chaineJS, c["texte"]?.texte, "String(\(source)) cas \(i)")
        }
    }

    func testAssainirJournee() throws {
        try comparer("assainirJournee", minimum: 250) { a in Assainir.journee(a["j"]).map(ecrit) }
    }

    func testAssainirProfil() throws {
        try comparer("assainirProfil", minimum: 120) { a in Assainir.profil(a["p"]).map(ecrit) }
    }

    func testFusionnerListe() throws {
        try comparer("fusionnerListe", minimum: 250) { a in ecrit(Fusion.fusionnerListe(base: a["base"], local: a["local"], distant: a["distant"])) }
    }

    func testReunirListes() throws {
        try comparer("reunirListes", minimum: 150) { a in ecrit(Fusion.reunirListes(a["a"], a["b"])) }
    }

    func testFusionnerJournee() throws {
        try comparer("fusionnerJournee", minimum: 400) { a in ecrit(Fusion.fusionnerJournee(base: a["base"], local: a["local"], distant: a["distant"])) }
    }

    func testFusionnerSansBase() throws {
        try comparer("fusionnerSansBase", minimum: 300) { a in
            ecrit(Fusion.fusionnerSansBase(local: a["local"], distant: a["distant"], localPlusRecent: a["localPlusRecent"]?.bool ?? false))
        }
    }

    func testMemeJournee() throws {
        try comparer("memeJournee", minimum: 200) { a in .bool(Fusion.memeJournee(a["a"], a["b"])) }
    }

    func testFusionnerProfil() throws {
        try comparer("fusionnerProfil", minimum: 400) { a in
            ecrit(Fusion.fusionnerProfil(base: a["base"], local: a["local"], distant: a["distant"], localPlusRecent: a["localPlusRecent"]?.bool ?? false))
        }
    }

    func testMemeProfil() throws {
        try comparer("memeProfil", minimum: 150) { a in .bool(Fusion.memeProfil(a["a"], a["b"])) }
    }
}
