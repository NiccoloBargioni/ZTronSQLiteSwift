import XCTest
@testable import SQLite

/// F14: `RowValue`'s `in(_:)` and `==` builders return `Expression<Bool>`, but SQLite gives a
/// row-value comparison three-valued logic (https://www.sqlite.org/rowvalue.html, 2.1 and 2.2):
/// it is NULL when no pair of elements is unequal and some pair involves NULL. A subquery
/// expression whose SELECT returns no row is NULL (https://www.sqlite.org/lang_expr.html,
/// Subquery Expressions), so `(a, b) = (SELECT ...)` is NULL then even when every column is
/// NOT NULL.
///
/// SQLite.swift types the matching cases as optional: `max`, `min` and `sum` of a non-optional
/// `Expression<Int>` are `Expression<Int?>` because an empty input gives NULL, and `==` or
/// `contains` with an optional operand is `Expression<Bool?>`. (Upstream is not uniform: `lag`,
/// `lead`, `nth_value` and integer `/` stay non-optional although they can give NULL.)
/// `RowValue` erases its element types and `QueryType` erases the subquery's column types and
/// row count, so the builders cannot know that the result is never NULL, and no doc comment,
/// Documentation/Index.md or the plan mentions the gap. In `filter` and `WHERE` it is harmless
/// (NULL drops the row like false), but a selected condition that SQLite evaluates to NULL must
/// read back as nil. Today `row.get` throws `unexpectedNullValue` and `row[...]` traps.
final class F14Tests: SQLiteTestCase {

    private let t = Table("t")
    private let noRows = Table("no_rows")
    private let nullRow = Table("null_row")
    private let a = SQLite.Expression<Int>("a")
    private let b = SQLite.Expression<Int>("b")
    private let x = SQLite.Expression<Int>("x")
    private let y = SQLite.Expression<Int>("y")
    private let optionalY = SQLite.Expression<Int?>("y")
    private let null = SQLite.Expression<Int?>(value: nil)

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.execute("""
            CREATE TABLE "t" ("a" INTEGER NOT NULL, "b" INTEGER NOT NULL);
            INSERT INTO "t" ("a", "b") VALUES (1, 2);
            CREATE TABLE "no_rows" ("x" INTEGER NOT NULL, "y" INTEGER NOT NULL);
            CREATE TABLE "null_row" ("x" INTEGER NOT NULL, "y" INTEGER);
            INSERT INTO "null_row" ("x", "y") VALUES (1, NULL);
            """)
    }

    /// One condition per builder. For the row (1, 2) of "t" SQLite evaluates each to NULL:
    /// sqlite3 :memory: "SELECT quote((1, 2) = (SELECT 1, 2 WHERE 0)), quote((1, 2) IN (SELECT 1, NULL)),
    /// quote((1, 2) IN (VALUES (1, NULL))), quote((1, 2) = (1, NULL))" prints NULL|NULL|NULL|NULL.
    func test_F14_rowValueConditionsThatSQLiteEvaluatesToNull_readBackAsNil() throws {
        let conditions = [
            // Every column is NOT NULL and every expression is non-optional; the subquery returns no row.
            ("== subquery without rows", RowValue(a, b) == noRows.select(x, y).limit(1)),
            ("in(subquery) returning (1, NULL)", RowValue(a, b).in(nullRow.select(x, optionalY))),
            ("in(rows) with the row (1, NULL)", RowValue(a, b).in([RowValue(1, null)])),
            ("== row value (1, NULL)", RowValue(a, b) == RowValue(1, null))
        ]
        for (label, condition) in conditions {
            let row = try XCTUnwrap(try db.pluck(t.select(condition)), "F14: \(label): the select returned no row")
            // Precondition: read without the builder's type, SQLite's value is NULL.
            XCTAssertNil(
                try row.get(SQLite.Expression<Bool?>(condition)),
                "F14: \(label): precondition: SQLite was expected to evaluate \(condition.asSQL()) to NULL"
            )
            XCTAssertNil(
                try row.get(condition),
                "F14: \(label): \(condition.asSQL()) is NULL in SQLite, so reading it must give nil"
            )
        }
    }

    /// `row[condition]` force-tries `row.get`, so a NULL condition kills the process. The crash
    /// body runs in a child process (ChildProcessProof).
    func test_F14_subscriptOfComparisonWithSubqueryWithoutRows_doesNotCrash() {
        ChildProcessProof.assertNoCrash("F14Tests", "test_F14_crashBody_subscriptOfComparisonWithSubqueryWithoutRows")
    }

    func test_F14_crashBody_subscriptOfComparisonWithSubqueryWithoutRows() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        // Every column is NOT NULL and every expression is non-optional; "no_rows" is empty.
        let condition = RowValue(a, b) == noRows.select(x, y).limit(1)
        let row = try XCTUnwrap(try db.pluck(t.select(condition)), "F14: the select returned no row")
        XCTAssertNil(row[condition], "F14: \(condition.asSQL()) is NULL in SQLite, so row[...] must give nil")
    }
}
