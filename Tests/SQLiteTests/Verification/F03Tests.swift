import XCTest
@testable import SQLite

/// F03: `asSQL()` (Sources/SQLite/Typed/Expression.swift:79) takes every `?` character of a
/// template for a binding placeholder, a `?` inside a quoted identifier or inside a string
/// literal included. SQLite does not: a parameter is a token of its own
/// (https://www.sqlite.org/lang_expr.html#varparam), and a name in double quotes is an
/// identifier and a text in single quotes a string literal, whatever they contain
/// (https://www.sqlite.org/lang_keywords.html). Such a template has more `?` than bindings,
/// so every builder that renders through `asSQL()` stops the process with "Precondition
/// failed: not enough bindings for expression" (Expression.swift:85).
///
/// The crash kills the test process, so each body runs in a child process and the proof
/// fails while the child crashes. Once `asSQL()` leaves quoted text alone, both pass.
final class F03Tests: SQLiteTestCase {

    // MARK: - A '?' inside a quoted identifier

    /// The fork's trigger, column, constraint and index builders take names as Strings and
    /// quote them as identifiers ("It is quoted as an identifier", ColumnSpec.init).
    func test_F03_questionMarkInAQuotedName_isPartOfTheName() {
        ChildProcessProof.assertNoCrash("F03Tests", "test_F03_questionMarkInAQuotedName_childProcess")
    }

    func test_F03_questionMarkInAQuotedName_childProcess() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)

        // G2, Trigger.swift: CREATE TRIGGER "why?" … and DROP TRIGGER "why?".
        let labels = Table("LABEL")
        let label = SQLite.Expression<String>("label")
        try db.run(labels.create { t in t.column(label) })

        try db.run(labels.createTrigger("why?", .before, .insert) { raise(.abort, "no labels") })
        XCTAssertEqual(["why?"], try names("trigger"),
                       "F03: createTrigger(\"why?\") did not leave exactly the trigger \"why?\" in sqlite_master")
        XCTAssertThrowsError(try db.run(labels.insert(label <- "sunset")),
                             "F03: the trigger \"why?\" let the insert through") { error in
            XCTAssertEqual("no labels", sqliteMessage(of: error), "F03: the trigger \"why?\" failed the insert with \(error)")
        }
        try db.run(labels.dropTrigger("why?"))
        XCTAssertEqual([], try names("trigger"), "F03: dropTrigger(\"why?\") left a trigger in sqlite_master")

        // G8, Schema+Dynamic.swift: a column, a constraint and an index whose names contain '?'.
        let items = Table("items")
        let ready = SQLite.Expression<Int>("ready?")
        try db.run(items.create { t in
            t.column(ColumnSpec("ready?", datatype: "INTEGER", null: false))
            t.check(ready >= 0, name: "ready non-negative?")
        })
        try db.run(items.createIndex(named: "items_ready?", on: [ready]))
        XCTAssertEqual(["items_ready?"], try names("index"),
                       "F03: createIndex(named: \"items_ready?\") did not leave exactly that index in sqlite_master")
        try db.run(items.insert(ready <- 1))
        XCTAssertEqual([1], try db.prepare(items.select(ready)).map { $0[ready] },
                       "F03: the column \"ready?\" did not return the inserted value")
        XCTAssertThrowsError(try db.run(items.insert(ready <- -1)),
                             "F03: the CHECK constraint \"ready non-negative?\" let -1 through") { error in
            XCTAssertEqual("CHECK constraint failed: ready non-negative?", sqliteMessage(of: error),
                           "F03: the CHECK constraint \"ready non-negative?\" failed the insert with \(error)")
        }
        try db.run(items.dropIndex(named: "items_ready?"))
        XCTAssertEqual([], try names("index"), "F03: dropIndex(named: \"items_ready?\") left an index in sqlite_master")
    }

    // MARK: - A '?' inside a string literal

    /// lag and lead write their default into the SQL as a literal, and a CHECK can be given
    /// as a literal fragment, as the fork's Schema+Dynamic tests do.
    func test_F03_questionMarkInAStringLiteral_isPartOfTheString() {
        ChildProcessProof.assertNoCrash("F03Tests", "test_F03_questionMarkInAStringLiteral_childProcess")
    }

    func test_F03_questionMarkInAStringLiteral_childProcess() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)

        // G3, WindowFunctions.swift: the String default "?" becomes the literal '?' of the template.
        let pictures = Table("pictures")
        let position = SQLite.Expression<Int>("position")
        let note = SQLite.Expression<String>("note")
        try db.run(pictures.create { t in
            t.column(position)
            t.column(note)
        })
        try db.run(pictures.insert(position <- 1, note <- "x"))
        try db.run(pictures.insert(position <- 2, note <- "y"))
        let previous = note.lag(offset: 1, default: "?", WindowSpec(orderBy: [position]))

        try db.run(View("previous_notes").create(pictures.select(position, previous)))
        XCTAssertEqual(["?", "x"], try db.prepare("SELECT * FROM \"previous_notes\" ORDER BY 1").map { $0[1] as? String },
                       "F03: the view over lag(note, 1, '?') did not return the default for the first row")
        XCTAssertTrue(previous.description.contains("'?'"),
                      "F03: the description of lag with the default \"?\" is \(previous.description)")

        // G8, Schema+Dynamic.swift: a CHECK literal with GLOB's single-character wildcard '?'.
        let codes = Table("codes")
        let code = SQLite.Expression<String>("code")
        try db.run(codes.create { t in
            t.column(ColumnSpec("code", datatype: "TEXT", check: SQLite.Expression<Bool>(literal: #""code" GLOB '??-??'"#)))
        })
        XCTAssertNoThrow(try db.run(codes.insert(code <- "ab-cd")), "F03: the CHECK (\"code\" GLOB '??-??') rejected \"ab-cd\"")
        XCTAssertThrowsError(try db.run(codes.insert(code <- "abc")), "F03: the CHECK (\"code\" GLOB '??-??') accepted \"abc\"")
    }

    // MARK: - Helpers

    /// The names of the schema objects of a type, read from `sqlite_master`.
    private func names(_ type: String) throws -> [String] {
        try db.prepare("SELECT name FROM sqlite_master WHERE type = ? ORDER BY name", type).compactMap { $0[0] as? String }
    }

    /// The message of an SQLite error, or `nil` for any other error.
    private func sqliteMessage(of error: Error) -> String? {
        guard case let Result.error(message, _) = error else { return nil }
        return message
    }
}
