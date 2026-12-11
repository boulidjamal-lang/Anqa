import XCTest
@testable import AskesisCoeur

final class SalutTests: XCTestCase {
    private let paris = TimeZone(identifier: "Europe/Paris")!

    private func date(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        f.timeZone = paris
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)!
    }

    func testLaDateEnFrancais() {
        XCTAssertEqual(Salut.date(date("2026-10-22T09:00:00+02:00"), fuseau: paris), "Jeudi 22 octobre")
        XCTAssertEqual(Salut.date(date("2026-12-06T09:00:00+01:00"), fuseau: paris), "Dimanche 6 décembre")
        XCTAssertEqual(Salut.date(date("2026-02-01T23:30:00+01:00"), fuseau: paris), "Dimanche 1 février")
    }

    func testBonjourOuBonsoirSelonLHeure() {
        XCTAssertEqual(Salut.bonjour(date("2026-10-22T03:59:00+02:00"), pseudo: nil, fuseau: paris), "Bonsoir")
        XCTAssertEqual(Salut.bonjour(date("2026-10-22T04:00:00+02:00"), pseudo: nil, fuseau: paris), "Bonjour")
        XCTAssertEqual(Salut.bonjour(date("2026-10-22T17:59:00+02:00"), pseudo: nil, fuseau: paris), "Bonjour")
        XCTAssertEqual(Salut.bonjour(date("2026-10-22T18:00:00+02:00"), pseudo: nil, fuseau: paris), "Bonsoir")
    }

    func testLeNomCommenceParUneMajuscule() {
        let matin = date("2026-10-22T08:00:00+02:00")
        XCTAssertEqual(Salut.bonjour(matin, pseudo: "jambou", fuseau: paris), "Bonjour Jambou")
        XCTAssertEqual(Salut.bonjour(matin, pseudo: "moi.fit", fuseau: paris), "Bonjour Moi.fit")
        XCTAssertEqual(Salut.bonjour(matin, pseudo: "", fuseau: paris), "Bonjour")
        XCTAssertEqual(Salut.bonjour(matin, pseudo: "éloïse", fuseau: paris), "Bonjour Éloïse")
    }
}
