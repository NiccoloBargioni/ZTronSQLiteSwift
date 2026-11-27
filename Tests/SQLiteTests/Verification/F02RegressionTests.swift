import XCTest
@testable import SQLite

/// Regression pins for F02, F27 and F04: the `orderBy` overloads of `lag` and `lead` keep upstream's
/// SQL and offset of 0; the `WindowSpec` overloads default the offset to 1, cast a default of
/// another type to the type of the value, and are the only ones that take a `WindowSpec`.
///
/// `SQLiteTestCase.assertSQL` hides the global `assertSQL(_:_:)` here, so the inlined SQL is
/// compared directly.
final class F02RegressionTests: SQLiteTestCase {

    private let int = SQLite.Expression<Int>("int")
    private let double = SQLite.Expression<Double>("double")
    private let spec = WindowSpec(orderBy: [SQLite.Expression<Int>("int")])

    func test_orderByOverloads_keepUpstreamSQLAndOffset() {
        XCTAssertEqual("lag(\"int\", 0) OVER (ORDER BY \"int\")", int.lag(int).asSQL())
        XCTAssertEqual("lead(\"double\", 2, 0) OVER (ORDER BY \"int\")", double.lead(offset: 2, default: 0, int).asSQL())
    }

    func test_specOverloads_defaultToTheNeighbouringRow() {
        XCTAssertEqual("lag(\"int\", 1) OVER (ORDER BY \"int\")", int.lag(spec).asSQL())
        XCTAssertEqual("lead(\"int\", 1) OVER (ORDER BY \"int\")", int.lead(spec).asSQL())
    }

    func test_specOverloads_castADefaultOfAnotherType() {
        XCTAssertEqual("lag(\"double\", 1, CAST (0 AS REAL)) OVER (ORDER BY \"int\")", double.lag(default: 0, spec).asSQL())
        XCTAssertEqual("lag(\"double\", 1, 0.0) OVER (ORDER BY \"int\")", double.lag(default: 0.0, spec).asSQL())
        XCTAssertEqual("lag(\"int\", 1, \"int\") OVER (ORDER BY \"int\")", int.lag(default: int, spec).asSQL())
        XCTAssertEqual("lag(\"double\", 1, CAST (\"int\" AS REAL)) OVER (ORDER BY \"int\")", double.lag(default: int, spec).asSQL())
    }

    /// Were `WindowSpec` an `Expressible`, a context that needs `Expression<Int>` would quietly
    /// pass the spec to the `orderBy` overload, which writes `OVER (ORDER BY ORDER BY "int")`,
    /// instead of failing to compile.
    func test_specIsNotAnExpression_soOnlyTheOptionalOverloadsTakeIt() {
        XCTAssertFalse((spec as Any) is Expressible)
        let results: [Any] = [int.lag(spec), int.lead(spec), int.firstValue(spec), int.lastValue(spec), int.value(2, spec)]
        XCTAssertTrue(results.allSatisfy { $0 is SQLite.Expression<Int?> })
        XCTAssertEqual("PARTITION BY \"double\" ORDER BY \"int\"", WindowSpec(partitionBy: [double], orderBy: [int]).expression.asSQL())
    }
}
