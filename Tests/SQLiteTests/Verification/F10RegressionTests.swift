import XCTest
@testable import SQLite

/// Regression pins for F10: `transcode` writes infinite doubles as real literals that overflow to
/// an infinity and NaN as NULL, which is how SQLite stores a bound NaN.
final class F10RegressionTests: SQLiteTestCase {

    func test_transcode_writesNonFiniteDoublesAsLiterals() {
        XCTAssertEqual("9e999", transcode(Double.infinity))
        XCTAssertEqual("-9e999", transcode(-Double.infinity))
        XCTAssertEqual("NULL", transcode(Double.nan))
    }

    func test_transcode_isUnchangedForOtherValues() {
        XCTAssertEqual("1.5", transcode(1.5 as Double))
        XCTAssertEqual("-0.25", transcode(-0.25 as Double))
        XCTAssertEqual("3", transcode(Int64(3)))
        XCTAssertEqual("'it''s'", transcode("it's"))
        XCTAssertEqual("NULL", transcode(nil))
    }

    func test_inlinedInfinity_equalsTheBoundValue() throws {
        let inlined = SQLite.Expression<Double>(value: .infinity).asSQL()
        XCTAssertEqual(1, try db.scalar("SELECT \(inlined) = ?", Double.infinity) as? Int64)
    }
}
