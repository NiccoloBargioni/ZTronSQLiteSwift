import XCTest
@testable import SQLite

/// Regression pins for F03: `asSQL` substitutes a binding only for a `?` that SQLite reads as a
/// parameter, not for one inside a quoted name, a string literal or a comment.
final class F03RegressionTests: SQLiteTestCase {

    func test_asSQL_followsSQLiteTokens() {
        #if os(macOS)
        ChildProcessProof.assertNoCrash("F03RegressionTests", "test_asSQL_followsSQLiteTokens_childProcess")
        #else
        // The harness starts no child process here, so the checks run in this one, where a
        // regression traps the run instead of failing this test.
        assertSQLFollowsSQLiteTokens()
        #endif
    }

    func test_asSQL_followsSQLiteTokens_childProcess() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        assertSQLFollowsSQLiteTokens()
    }

    private func assertSQLFollowsSQLiteTokens() {
        // the opening quote and U+0301 are one grapheme cluster; needs the scalar scan
        let odd = SQLite.Expression<Int>("\u{301}why?")
        XCTAssertEqual("(\"\u{301}why?\" = 1)", (odd == 1).asSQL())
        let quoted = SQLite.Expression<Bool>("[a?] = ? AND `b?` = ? AND 'it''s?' = ?", [1, 2, "x"])
        XCTAssertEqual("[a?] = 1 AND `b?` = 2 AND 'it''s?' = 'x'", quoted.asSQL())
        let commented = SQLite.Expression<Bool>("-- isn't ?\n\"a\" = ? /* why? it's */ AND \"b\" = ? /*/ ? */", [1, 2])
        XCTAssertEqual("-- isn't ?\n\"a\" = 1 /* why? it's */ AND \"b\" = 2 /*/ ? */", commented.asSQL())
        // a template may end in a comment that nothing closes
        XCTAssertEqual("SELECT 1 -- why?", SQLite.Expression<Void>("SELECT ? -- why?", [1]).asSQL())
    }

    func test_asSQL_agreesWithSQLiteOnTheNumberOfParameters() throws {
        // The quoted names must be columns for the statements to prepare.
        try db.execute("CREATE TABLE q (\"why?\", \"a?\", \"b?\")")
        let templates = ["SELECT \"why?\", '?', ? FROM q", "SELECT [a?], `b?`, ? -- ?\n, ? FROM q", "SELECT ? /* ? */, 'x''?' FROM q",
                         "SELECT ? FROM q -- ?"]
        for template in templates {
            let count = try db.prepare(template).parameterCount
            let inlined = SQLite.Expression<Void>(template, Array(repeating: 7, count: count)).asSQL()
            XCTAssertEqual(0, try db.prepare(inlined).parameterCount, inlined)
        }
    }
}
