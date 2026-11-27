import XCTest
@testable import SQLite

// F12: a CASE or iif expression given as the `check:` of a single column
// (`TableBuilder.column`, `Table.addColumn`) must become a CHECK constraint
// that SQLite accepts and enforces.
//
// SQLite's column-constraint grammar is `CHECK ( expr )`
// (https://www.sqlite.org/lang_createtable.html). `check:` takes any
// `Expression<Bool>`, Documentation/Index.md calls the result of a CASE "an
// expression like any other", and the same CASE already works through
// `t.check(_:)`, `t.check(_:name:)` and `ColumnSpec(check:)`. Upstream fixed
// the same failure for BETWEEN in #1371 (commit 42c271d).
final class F12Tests: SQLiteTestCase {

    func test_F12_columnCheckWithCase_createsTableThatEnforcesIt() {
        let amount = SQLite.Expression<Int>("amount")
        let kind = SQLite.Expression<String>("kind")
        let media = Table("f12_media")

        let create = media.create { t in
            t.column(amount, check: caseWhen(amount > 0, then: true).else(false))
            t.column(kind, check: `case`(kind).when("image", then: true).when("video", then: true).else(false))
        }
        guard sqliteAccepts(create, "F12: SQLite should accept a CREATE TABLE whose column check: is a CASE") else { return }

        assertInserts(media.insert(amount <- 1, kind <- "image"),
                      "F12: both CASE checks yield 1 for amount = 1, kind = 'image', so the insert should succeed")
        assertFailsCheck(media.insert(amount <- 0, kind <- "image"),
                         "F12: amount = 0 makes the searched CASE yield 0, so the insert should fail its CHECK")
        assertFailsCheck(media.insert(amount <- 1, kind <- "audio"),
                         "F12: kind = 'audio' makes the simple CASE yield 0, so the insert should fail its CHECK")
    }

    func test_F12_columnCheckWithIif_createsTableThatEnforcesIt() throws {
        try XCTSkipUnless(db.sqliteVersion >= SQLiteVersion(major: 3, minor: 32), "iif requires SQLite 3.32.0")
        let amount = SQLite.Expression<Int>("amount")
        let counts = Table("f12_counts")

        let create = counts.create { t in
            t.column(amount, check: iif(amount >= 0, true, false))
        }
        guard sqliteAccepts(create, "F12: SQLite should accept a CREATE TABLE whose column check: is an iif") else { return }

        assertInserts(counts.insert(amount <- 0),
                      "F12: amount = 0 makes iif yield 1, so the insert should succeed")
        assertFailsCheck(counts.insert(amount <- -1),
                         "F12: amount = -1 makes iif yield 0, so the insert should fail its CHECK")
    }

    func test_F12_addColumnCheckWithCase_addsColumnThatEnforcesIt() throws {
        let amount = SQLite.Expression<Int>("amount")
        let score = SQLite.Expression<Int?>("score")
        let numbers = Table("f12_numbers")
        try db.run(numbers.create { t in t.column(amount) })

        let alter = numbers.addColumn(score, check: caseWhen(score < 0, then: false).else(true))
        guard sqliteAccepts(alter, "F12: SQLite should accept an ALTER TABLE whose addColumn check: is a CASE") else { return }

        assertInserts(numbers.insert(amount <- 1, score <- 1),
                      "F12: score = 1 makes the CASE yield 1, so the insert should succeed")
        assertFailsCheck(numbers.insert(amount <- 2, score <- -1),
                         "F12: score = -1 makes the CASE yield 0, so the insert should fail its CHECK")
    }

    // MARK: - Helpers

    /// Runs a schema statement. When SQLite rejects it, records a failure that
    /// shows SQLite's error and the statement, and returns `false`.
    private func sqliteAccepts(_ statement: String, _ message: String,
                               file: StaticString = #filePath, line: UInt = #line) -> Bool {
        do {
            try db.run(statement)
            return true
        } catch {
            XCTFail("\(message), but it was rejected with \"\(error)\": \(statement)", file: file, line: line)
            return false
        }
    }

    private func assertInserts(_ insert: Insert, _ message: String,
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNoThrow(try db.run(insert), message, file: file, line: line)
    }

    /// Asserts that the insert fails, and that it fails because of a CHECK
    /// constraint, the error SQLite reports as "CHECK constraint failed: …".
    private func assertFailsCheck(_ insert: Insert, _ message: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try db.run(insert), message, file: file, line: line) { error in
            XCTAssertTrue("\(error)".hasPrefix("CHECK constraint failed"),
                          "\(message), but it threw \"\(error)\"", file: file, line: line)
        }
    }
}
