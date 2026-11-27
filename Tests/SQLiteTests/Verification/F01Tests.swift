import XCTest
@testable import SQLite

/// F01: `String.quote` (Sources/SQLite/Helpers.swift) doubles the quote mark only when the mark
/// is a `Character` of its own. Swift puts U+0600 ARABIC NUMBER SIGN (Grapheme_Cluster_Break
/// Prepend) and the quote after it into one `Character`, and likewise a quote and the
/// U+0301 COMBINING ACUTE ACCENT (Extend) after it, so that quote is copied once and closes
/// the literal or the identifier early.
///
/// SQLite reads bytes, not grapheme clusters: "A single quote within the string can be encoded
/// by putting two single quotes in a row" (https://sqlite.org/lang_expr.html, Literal Values),
/// and a double quote inside a quoted identifier is written twice the same way (SQLite's own
/// `quote()` and `printf('%w')` double every U+0027 and U+0022).
///
/// A `CREATE TRIGGER` statement cannot have parameters, so the trigger builder writes every
/// value into it as a literal quoted by the library: plan G2 ("Strings inside `RAISE` must be
/// escaped by the library's quoting (single quotes doubled), never interpolated raw"), the
/// `createTrigger` doc comment and Documentation/Index.md (Triggers).
final class F01Tests: SQLiteTestCase {

    func test_F01_raiseMessage_withQuoteAfterPrependMark_isRaisedVerbatimAndRunsNoOtherStatement() throws {
        try createTableAndVictims()
        // "\u{0600}'" is a single Character.
        let message = "\u{0600}') WHERE 0; DELETE FROM victims; END; --"
        try db.run(Table("t").createTrigger("check_t", .before, .insert) { raise(.abort, message) })

        var raised: String?
        do {
            try db.run("INSERT INTO t VALUES (1)")
        } catch let Result.error(text, _) {
            raised = text
        }
        let stored = try triggerSQL()
        let left = try victimCount()

        XCTAssertEqual(message, raised,
                       "F01: the INSERT must fail with the RAISE message verbatim, but it raised " +
                       "\(raised.map { String(reflecting: $0) } ?? "no error"); stored trigger: \(stored)")
        XCTAssertEqual(3, left,
                       "F01: the trigger must run only its RAISE, but text of the message ran as SQL " +
                       "and left \(left.map { "\($0)" } ?? "nil") of 3 rows in victims; stored trigger: \(stored)")
    }

    func test_F01_insertValueInBody_withQuoteBeforeCombiningMark_isInsertedVerbatim() throws {
        try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE log (msg TEXT)")
        let log = Table("log")
        let msg = SQLite.Expression<String>("msg")
        // "'\u{301}" is a single Character.
        let value = "l'\u{301}x"
        let statement = Table("t").createTrigger("log_t", .after, .insert) { log.insert(msg <- value) }

        XCTAssertNoThrow(try db.run(statement),
                         "F01: CREATE TRIGGER must accept the value \(String(reflecting: value)); statement: \(statement)")
        try db.run("INSERT INTO t VALUES (1)")
        let logged = try db.prepare(log).map { $0[msg] }

        XCTAssertEqual([value], logged,
                       "F01: the trigger must insert \(String(reflecting: value)) verbatim, but log holds \(logged)")
    }

    func test_F01_triggerName_withDoubleQuoteAfterPrependMark_isStoredVerbatimAndRunsNoOtherStatement() throws {
        try createTableAndVictims()
        // "\u{0600}\"" is a single Character.
        let name = "x\u{0600}\" BEFORE INSERT ON t FOR EACH ROW BEGIN DELETE FROM victims; END; --"
        try db.run(Table("t").createTrigger(name, .before, .insert) { raise(.ignore) })

        let names = try db.prepare("SELECT name FROM sqlite_master WHERE type = 'trigger'").compactMap { $0[0] as? String }
        let stored = try triggerSQL()
        try db.run("INSERT INTO t VALUES (1)")
        let left = try victimCount()

        XCTAssertEqual([name], names,
                       "F01: the trigger must be named verbatim, but sqlite_master names \(names); stored trigger: \(stored)")
        XCTAssertEqual(3, left,
                       "F01: the trigger must run only RAISE(IGNORE), but text of its name ran as SQL " +
                       "and left \(left.map { "\($0)" } ?? "nil") of 3 rows in victims; stored trigger: \(stored)")
    }

    // MARK: -

    private func createTableAndVictims() throws {
        try db.execute("""
            CREATE TABLE t (a INTEGER);
            CREATE TABLE victims (v INTEGER);
            INSERT INTO victims VALUES (1), (2), (3)
            """)
    }

    private func victimCount() throws -> Int64? {
        try db.scalar("SELECT count(*) FROM victims") as? Int64
    }

    private func triggerSQL() throws -> String {
        try db.prepare("SELECT sql FROM sqlite_master WHERE type = 'trigger'")
            .compactMap { $0[0] as? String }
            .joined(separator: " | ")
    }
}
