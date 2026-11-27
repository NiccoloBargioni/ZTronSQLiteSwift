import XCTest
@testable import SQLite

/// Regression pins for F01: `String.quote` doubles every quote mark scalar, also one that shares a
/// grapheme cluster with a neighbour. Compares UTF-8 bytes, because `==` on `String` is canonical
/// equivalence.
final class F01RegressionTests: SQLiteTestCase {

    private func bytes(_ string: String) -> [UInt8] { Array(string.utf8) }

    func test_quote_doublesAMarkInsideAGraphemeCluster() {
        XCTAssertEqual(bytes("'\u{0600}'''"), bytes("\u{0600}'".quote("'")))
        XCTAssertEqual(bytes("'l''\u{0301}x'"), bytes("l'\u{0301}x".quote("'")))
        XCTAssertEqual(bytes("\"\u{0600}\"\"\""), bytes("\u{0600}\"".quote()))
    }

    func test_quote_isUnchangedForOrdinaryText() {
        XCTAssertEqual(bytes("\"a\"\"b\""), bytes("a\"b".quote()))
        XCTAssertEqual(bytes("'it''s'"), bytes("it's".quote("'")))
        XCTAssertEqual(bytes("''"), bytes("".quote("'")))
        let clusters = "👨‍👩‍👧 e\u{301} 🇮🇹"
        XCTAssertEqual(bytes("'" + clusters + "'"), bytes(clusters.quote("'")))
    }
}
