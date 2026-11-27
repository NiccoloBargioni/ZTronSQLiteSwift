import XCTest
@testable import SQLite

/// F22: `RowValue`, `printf` and `format` take their elements and arguments as `Expressible`, and
/// every query (`Table`, `ScalarQuery`) is one. Used there, a query is a scalar subquery, and SQLite
/// accepts a subquery only in parentheses: "A SELECT statement enclosed in parentheses is a
/// subquery. [...] A subquery that returns a single column is a scalar subquery and can be used
/// most anywhere." (https://www.sqlite.org/lang_expr.html, 11. Subquery Expressions)
final class F22Tests: SQLiteTestCase {

    private let pairs = Table("pairs")
    private let a = SQLite.Expression<Int>("a")
    private let b = SQLite.Expression<Int>("b")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.execute("""
            CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL);
            INSERT INTO pairs (a, b) VALUES (1, 2), (3, 4);
            """)
    }

    // SELECT * FROM "pairs" WHERE (("a", (SELECT max("b") FROM "pairs")) = (3, 4)) returns the row
    // a = 3: max("b") is 4, so only the row (3, 4) matches.
    func test_F22_rowValueWithAScalarSubqueryElement_matchesRows() throws {
        let query = pairs.filter(RowValue(a, pairs.select(b.max)) == RowValue(3, 4))

        XCTAssertEqual(
            try db.prepare(query).map { $0[a] }, [3],
            "F22: RowValue(a, pairs.select(b.max)) == RowValue(3, 4) should match the row a = 3; the library wrote \(query.asSQL())"
        )
    }

    // printf('%d rows', (SELECT count(*) FROM "pairs")) is '2 rows'.
    func test_F22_printfWithAScalarSubqueryArgument_formatsItsValue() throws {
        let calls = [
            ("printf(_:_: Expressible...)", printf("%d rows", pairs.count)),
            ("printf(_:_: [Expressible])", printf("%d rows", [pairs.count]))
        ]
        for (overload, call) in calls {
            let query: ScalarQuery<String> = pairs.select(call).limit(1)

            XCTAssertEqual(
                try db.scalar(query), "2 rows",
                "F22: \(overload) with the argument pairs.count should give '2 rows'; the library wrote \(query.asSQL())"
            )
        }
    }

    // format('%d rows', (SELECT count(*) FROM "pairs")) is '2 rows'.
    func test_F22_formatWithAScalarSubqueryArgument_formatsItsValue() throws {
        // https://sqlite.org/lang_corefunc.html#format
        // The format() function was added in SQLite 3.38.0 (2022-02-22).
        try XCTSkipUnless(db.sqliteVersion >= .init(major: 3, minor: 38))

        let calls = [
            ("format(_:_: Expressible...)", format("%d rows", pairs.count)),
            ("format(_:_: [Expressible])", format("%d rows", [pairs.count]))
        ]
        for (overload, call) in calls {
            let query: ScalarQuery<String> = pairs.select(call).limit(1)

            XCTAssertEqual(
                try db.scalar(query), "2 rows",
                "F22: \(overload) with the argument pairs.count should give '2 rows'; the library wrote \(query.asSQL())"
            )
        }
    }

}
