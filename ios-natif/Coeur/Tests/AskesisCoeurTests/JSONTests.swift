import XCTest
@testable import AskesisCoeur

final class JSONTests: XCTestCase {
    func testLectureEtEcriture() throws {
        let v = try JSONValeur(json: #"{"b":[1,2.5,-0,1e21,1e-7,"é\né😀"],"a":{"z":null,"y":true},"10":1,"9":2}"#)
        XCTAssertEqual(v.canonique, #"{"10":1,"9":2,"a":{"y":true,"z":null},"b":[1,2.5,0,1e+21,1e-7,"é\né😀"]}"#)
    }

    func testNombresCommeJavaScript() {
        let cas: [(Double, String)] = [(1, "1"), (1.5, "1.5"), (100, "100"), (0.1 + 0.2, "0.30000000000000004"), (1e21, "1e+21"), (123456789012345680000, "123456789012345680000"),
            (1e-7, "1e-7"), (0.000001, "0.000001"), (-2.5e-9, "-2.5e-9"), (1796715049142, "1796715049142"), (61.5, "61.5"), (.nan, "null"), (.infinity, "null")]
        for (n, attendu) in cas { XCTAssertEqual(JSONValeur.texteJS(n), attendu) }
    }

    func testClesTrieesParUnitesUTF16() throws {
        let v = try JSONValeur(json: #"{"é":1,"z":2,"Z":3,"a":4,"😀":5,"ﬀ":6}"#)
        XCTAssertEqual(v.canonique, #"{"Z":3,"a":4,"z":2,"é":1,"😀":5,"ﬀ":6}"#)
    }
}
