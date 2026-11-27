import XCTest
#if StandaloneSQLite
import sqlite3
#elseif SQLCipher
import SQLCipher
#elseif SQLiteSwiftCSQLite
import SQLiteSwiftCSQLite
#else
import SQLite3 // SystemSQLite
#endif
@testable import SQLite

/// F17: a `String` with a NUL character is written into a `CREATE TRIGGER`
/// statement as a quoted literal with the NUL byte inside it. SQLite reads the
/// statement only up to that NUL (`sqlite3_prepare_v2` with a length of -1), and
/// its tokenizer accepts no NUL inside a string literal anyway, so the statement
/// fails with `unrecognized token: "'a"` instead of creating the trigger.
///
/// SQLite stores NUL characters inside TEXT values and writes such a value in
/// SQL as `'a' || char(0) || 'b'` (https://www.sqlite.org/nulinstr.html); since
/// SQLite 3.47.0 the message of `RAISE` may be any expression
/// (https://www.sqlite.org/lang_createtrigger.html#raise). Documentation/Index.md
/// (Triggers) says that every value is written into the statement as a quoted
/// literal, and the plan (G2) that strings inside `RAISE` are escaped by the
/// library, never interpolated raw.
final class F17Tests: SQLiteTestCase {

    private let events = Table("events")
    private let log = Table("log")
    private let id = SQLite.Expression<Int64>("id")
    private let message = SQLite.Expression<String>("message")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.execute("CREATE TABLE events (id INTEGER); CREATE TABLE log (message TEXT)")
    }

    func test_F17_createTrigger_withNULInBodyValue_insertsTheWholeString() throws {
        let statement = events.createTrigger("log_event", .after, .insert) {
            log.insert(message <- "a\u{0}b")
        }
        guard created(statement) else { return }

        try db.run(events.insert(id <- 1))

        let stored = try db.prepare("SELECT typeof(message), hex(message) FROM log").map { "\($0[0] ?? "NULL") \($0[1] ?? "NULL")" }
        XCTAssertEqual(["text 610062"], stored,
                       "F17: the trigger should insert the 3 characters of \"a\\0b\" as TEXT (hex 610062), but the log holds \(stored)")
    }

    func test_F17_raise_withNULInMessage_createsTriggerThatAbortsTheInsert() throws {
        try XCTSkipUnless(db.sqliteVersion >= SQLiteVersion(major: 3, minor: 47), "RAISE takes an expression from SQLite 3.47.0")
        let statement = events.createTrigger("forbid_event", .before, .insert) {
            raise(.abort, "a\u{0}b")
        }
        guard created(statement) else { return }

        XCTAssertThrowsError(try db.run(events.insert(id <- 1)),
                             "F17: the RAISE(ABORT, …) trigger should abort the insert, but the insert succeeded") { error in
            guard case Result.error(_, let code) = error else {
                return XCTFail("F17: the insert should fail with an SQLite error, but it threw \(error)")
            }
            XCTAssertEqual(SQLITE_CONSTRAINT, code,
                           "F17: RAISE(ABORT, …) should fail the insert with SQLITE_CONSTRAINT, but it failed with \(error)")
        }
    }

    // MARK: -

    /// Runs a `CREATE TRIGGER` statement, and fails the test when SQLite
    /// cannot prepare it.
    private func created(_ statement: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        do {
            try db.run(statement)
            return true
        } catch {
            XCTFail("F17: \(statement.debugDescription) should create the trigger, but it threw \(error)",
                    file: file, line: line)
            return false
        }
    }
}
