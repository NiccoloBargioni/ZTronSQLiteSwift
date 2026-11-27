import XCTest
@testable import SQLite

/// F06: `printf` and `format` return `Expression<String>` (plan section 3, G6; Index.md: "The
/// result is an `Expression<String>`"). https://sqlite.org/lang_corefunc.html#format says the
/// result is NULL only "If the FORMAT argument is missing or NULL", and
/// https://sqlite.org/printf.html says %s treats a NULL argument as an empty string. SQLite
/// returns NULL whenever the formatted text is empty, though: the system SQLite 3.54.0 of the
/// default trait for every empty result (`printf('%s', '')`, `printf('%s', NULL)`,
/// `printf('')`), the embedded SQLite 3.53.4 of `--traits SQLiteSwiftCSQLite` for an empty
/// format string (`printf('')`, `format('')`). So reading such a result through the typed API
/// traps, `== ""` matches no row, and a setter writes NULL.
final class F06Tests: SQLiteTestCase {
    private let email = SQLite.Expression<String>("email")
    private let age = SQLite.Expression<Int?>("age")

    /// Crash body. It runs only in the child process that
    /// `test_F06_readingAnEmptyResult_returnsTheEmptyStringWithoutCrashing` starts.
    func test_F06_crashBody_readsEmptyResultsThroughSubscriptAndScalar() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        try insertUserWithEmptyEmailAndNullAge()

        for expression in emptyResults() {
            for row in try db.prepare(users.select(expression)) {
                // Traps today: Query.swift:1236, `try!` on the NULL that SQLite returns.
                let value = row[expression]
                XCTAssertEqual("", value, "F06: row[\(expression.asSQL())] returned \(value.debugDescription)")
            }
            // Traps today: Helpers.swift:130 force-unwraps the NULL that SQLite returns.
            let scalar: String = try db.scalar(users.select(expression))
            XCTAssertEqual("", scalar, "F06: db.scalar(users.select(\(expression.asSQL()))) returned \(scalar.debugDescription)")
        }
    }

    func test_F06_readingAnEmptyResult_returnsTheEmptyStringWithoutCrashing() {
        ChildProcessProof.assertNoCrash("F06Tests", "test_F06_crashBody_readsEmptyResultsThroughSubscriptAndScalar")
    }

    func test_F06_anEmptyResult_isTheEmptyStringInRowsFiltersAndSetters() throws {
        try insertUserWithEmptyEmailAndNullAge()

        for expression in emptyResults() {
            let row = try XCTUnwrap(try db.pluck(users.select(expression)))
            XCTAssertEqual("", try row.get(expression),
                           "F06: SQLite returned \(sqliteResult(expression)) for \(expression.asSQL())")
        }

        let printed = printf("%s", email)
        XCTAssertEqual(1, try db.scalar(users.filter(printed == "").count),
                       "F06: \(printed.asSQL()) == '' matched no row whose email is ''; SQLite returned \(sqliteResult(printed))")
        XCTAssertNoThrow(try db.run(users.update(email <- printed)),
                         "F06: setting the NOT NULL column email to \(printed.asSQL()) wrote \(sqliteResult(printed))")
    }

    // MARK: - Helpers

    private func insertUserWithEmptyEmailAndNullAge() throws {
        try createUsersTable()
        try db.run("INSERT INTO users (email, age) VALUES ('', NULL)")
    }

    /// Expressions whose formatted text is empty on the row that
    /// `insertUserWithEmptyEmailAndNullAge` inserts. Every format string is non-NULL, so by
    /// SQLite's documentation every result is ''.
    private func emptyResults() -> [SQLite.Expression<String>] {
        var expressions = [
            printf("%s", email),    // an empty text argument
            printf("%s", [age]),    // a NULL argument, through the array overload
            printf("")              // an empty format string
        ]
        // https://sqlite.org/lang_corefunc.html#format: format() was added in SQLite 3.38.0.
        if db.sqliteVersion >= .init(major: 3, minor: 38) {
            expressions += [format("%s", email), format("%s", [age]), format("")]
        }
        return expressions
    }

    /// What SQLite returns for `expression` on that row, as `quote()` shows it.
    private func sqliteResult(_ expression: SQLite.Expression<String>) -> String {
        let quoted = SQLite.Expression<String?>("quote(\(expression.template))", expression.bindings)
        return (try? db.scalar(users.select(quoted))) ?? "(unavailable)"
    }
}
