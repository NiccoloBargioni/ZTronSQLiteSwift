import XCTest
@testable import SQLite

/// Regression pins for F17: `transcode` writes each NUL of a string as `char(0)` between quoted
/// pieces, because SQLite reads SQL text only up to a NUL.
final class F17RegressionTests: SQLiteTestCase {

    func test_transcode_writesNULAsChar0() {
        XCTAssertEqual("('a' || char(0) || 'b')", transcode("a\u{0}b"))
        XCTAssertEqual("('' || char(0) || '')", transcode("\u{0}"))
        XCTAssertEqual("('it''s' || char(0) || '')", transcode("it's\u{0}"))
    }

    func test_inlinedStringWithNUL_hasTheBytesOfTheString() throws {
        for value in ["a\u{0}b", "\u{0}", "\u{0}\u{0}x", "it's\u{0}"] {
            let hex = try db.scalar("SELECT hex(\(transcode(value)))") as? String
            XCTAssertEqual(value.utf8.map { String(format: "%02X", $0) }.joined(), hex, "\(value.debugDescription)")
        }
    }
}
