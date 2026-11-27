import XCTest
@testable import SQLite

/// Regression pins for F19: only the `exists` of a query loses its `SELECT ` as a condition; any
/// other select, also one written by hand as `SELECT EXISTS (…)`, becomes a subquery.
///
/// `SQLiteTestCase.assertSQL` hides the global `assertSQL(_:_:)` here, so the inlined SQL is
/// compared directly.
final class F19RegressionTests: SQLiteTestCase {

    func test_condition_ofExists_isUnchanged() {
        XCTAssertEqual("EXISTS (SELECT * FROM \"t\")", Table("t").exists.condition.asSQL())
    }

    func test_condition_ofAHandWrittenExistsSelect_isASubquery() {
        XCTAssertEqual("(SELECT EXISTS (SELECT * FROM \"t\"))",
                       Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\")", []).condition.asSQL())
    }
}
