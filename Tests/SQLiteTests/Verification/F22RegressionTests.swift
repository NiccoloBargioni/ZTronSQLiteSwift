import XCTest
@testable import SQLite

/// Regression pins for F22: a query or a select, `exists` included, is a subquery in parentheses
/// as an argument of `printf`/`format` and as an element of a `RowValue`; any other operand renders
/// as before.
///
/// `SQLiteTestCase.assertSQL` hides the global `assertSQL(_:_:)` here, so the inlined SQL is
/// compared directly.
final class F22RegressionTests: SQLiteTestCase {

    func test_existsAsAnOperand_isASubquery() throws {
        try db.execute("CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL); INSERT INTO pairs VALUES (1, 2)")
        let pairs = Table("pairs"), a = SQLite.Expression<Int>("a")
        XCTAssertEqual("1", try db.scalar(pairs.select(printf("%d", pairs.exists)).limit(1)))
        XCTAssertEqual(1, try db.scalar(pairs.filter(RowValue(a, pairs.exists) == RowValue(1, 1)).count))
    }

    func test_operandsThatAreNotQueries_renderAsBefore() {
        let a = SQLite.Expression<Int>("a")
        XCTAssertEqual("(\"a\", 1, 'x')", RowValue(a, 1, "x").asSQL())
    }
}
