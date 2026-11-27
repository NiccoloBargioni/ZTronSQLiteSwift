import XCTest
@testable import SQLite

/// Regression pins for F12: a column-level `check:` is written as `CHECK (expr)`, without a second
/// pair of parentheses when the expression is already one parenthesized group.
final class F12RegressionTests: SQLiteTestCase {

    func test_columnCheck_thatIsOneGroup_isNotWrappedAgain() {
        let x = SQLite.Expression<Int>("x")
        XCTAssertEqual("CREATE TABLE \"t\" (\"x\" INTEGER NOT NULL CHECK (\"x\" > 0))",
                       Table("t").create { $0.column(x, check: x > 0) })
    }

    func test_columnCheck_withQuotesJoinedToCombiningMarks_isWrapped() {
        let x = SQLite.Expression<Int>("x")
        let check = SQLite.Expression<Bool>(literal: "(\"\u{301}a\") OR (\"\u{301}b\")")
        let sql = Table("t").create { $0.column(x, check: check) }
        XCTAssertTrue(sql.contains("CHECK ((\"\u{301}a\") OR (\"\u{301}b\"))"), sql)
    }
}
