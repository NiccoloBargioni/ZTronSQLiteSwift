import XCTest
@testable import SQLite

/// Regression pins for F09: `dropTrigger` without `temporary:` renders as before; with
/// `temporary: true` it names the trigger in `temp`, whatever the database of the table or view.
final class F09RegressionTests: SQLiteTestCase {

    func test_dropTrigger_withoutTemporary_rendersAsBefore() {
        XCTAssertEqual("DROP TRIGGER \"x\"", Table("t").dropTrigger("x"))
        XCTAssertEqual("DROP TRIGGER IF EXISTS \"main\".\"x\"", Table("t", database: "main").dropTrigger("x", ifExists: true))
    }

    func test_dropTrigger_temporary_namesTheTempDatabase() {
        XCTAssertEqual("DROP TRIGGER \"temp\".\"x\"", Table("t", database: "aux").dropTrigger("x", temporary: true))
        XCTAssertEqual("DROP TRIGGER IF EXISTS \"temp\".\"x\"", View("v").dropTrigger("x", temporary: true, ifExists: true))
    }
}
