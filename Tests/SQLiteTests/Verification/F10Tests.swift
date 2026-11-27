import XCTest
@testable import SQLite

/// F10: `transcode` (Helpers.swift) writes a `Double` infinity or NaN as the bare words `inf`,
/// `-inf` and `nan`. SQLite has no such literals and reads them as column names.
///
/// Statements that cannot have parameters (CREATE TRIGGER, CREATE VIEW, a DEFAULT, a CHECK, a
/// partial-index WHERE) get their values written in as literals, and a literal must mean what the
/// same value means when it is bound. Bound with sqlite3_bind_double, ±infinity is stored as an
/// infinite REAL and NaN as NULL. SQLite reads the literal 9e999 as infinity (its own `quote()`
/// writes infinity as 9.0e+999), and NULL is the literal for what a bound NaN becomes.
final class F10Tests: SQLiteTestCase {

    /// Trigger.swift (createTrigger) and Documentation/Index.md (Triggers): the statement "cannot have
    /// parameters, so every value in the condition and in the body is written into it as a literal,
    /// quoted by the library".
    func test_F10_trigger_withNonFiniteDoubles_firesAndStoresTheBoundValues() throws {
        let scores = Table("SCORE")
        let logs = Table("LOG")
        let score = SQLite.Expression<Double>("score")
        let logged = SQLite.Expression<Double?>("logged")
        try db.run(scores.create { t in t.column(score) })
        try db.run(logs.create { t in t.column(logged) })

        let trigger = scores.createTrigger("log_finite_scores", .after, .insert,
                                           when: NEW[score] < Double.infinity && NEW[score] > -Double.infinity) {
            logs.insert(logged <- Double.infinity)
            logs.insert(logged <- -Double.infinity)
            logs.insert(logged <- Double.nan)
        }
        // SQLite accepts the trigger today: it resolves the names in a trigger only when it fires.
        guard accepts(trigger) else { return }

        XCTAssertNoThrow(try db.run(scores.insert(score <- 1.5)),
                         "F10: an INSERT into SCORE should fire the trigger, but SQLite cannot run it: \(trigger)")
        let rows = try db.prepare(logs.order(rowid)).map { $0[logged] }
        XCTAssertEqual([.infinity, -.infinity, nil], rows,
                       "F10: the trigger should store what the values store when bound (a bound NaN is NULL); LOG holds \(rows)")
    }

    /// A view cannot have parameters either, so `View.create` writes the CASE values of its query in.
    func test_F10_view_withInfiniteCaseValue_returnsInfinity() throws {
        let numbers = Table("NUMBER")
        let number = SQLite.Expression<Int>("number")
        try db.run(numbers.create { t in t.column(number) })
        try db.run(numbers.insert(number <- 1))

        let limit = caseWhen(number > 0, then: Double.infinity).else(-Double.infinity)
        let bound = try db.prepare(numbers.select(limit)).map { $0[limit] }
        let view = SQLite.View("LIMIT_OF_NUMBER")
        let create = view.create(numbers.select(limit))
        // SQLite accepts the view today: it resolves the names in a view only when it is queried.
        guard accepts(create) else { return }

        XCTAssertEqual(Double.infinity, try db.scalar("SELECT * FROM \"LIMIT_OF_NUMBER\"") as? Double,
                       "F10: the view should return infinity, as its query does with the values bound (\(bound)), " +
                       "but SQLite cannot run it: \(create)")
    }

    /// A DEFAULT, a CHECK and the WHERE of a partial index cannot have parameters, so their values are
    /// written in as literals.
    func test_F10_schema_withNonFiniteDoublesInDefaultCheckAndIndex_isAccepted() throws {
        let value = SQLite.Expression<Double>("value")
        let ceiling = SQLite.Expression<Double?>("ceiling")
        let floor = SQLite.Expression<Double?>("floor")
        let undefined = SQLite.Expression<Double?>("undefined")

        let defaults = Table("DEFAULTS")
        let createDefaults = defaults.create { t in
            t.column(ColumnSpec("ceiling", datatype: "REAL", defaultValue: Double.infinity))
            t.column(ColumnSpec("floor", datatype: "REAL", defaultValue: -Double.infinity))
            t.column(ColumnSpec("undefined", datatype: "REAL", defaultValue: Double.nan))
        }
        if accepts(createDefaults) {
            try db.run("INSERT INTO \"DEFAULTS\" DEFAULT VALUES")
            let row = try XCTUnwrap(db.pluck(defaults))
            let stored = [row[ceiling], row[floor], row[undefined]]
            XCTAssertEqual([.infinity, -.infinity, nil], stored,
                           "F10: the defaults should store what the values store when bound (a bound NaN is NULL); got \(stored)")
        }

        let measures = Table("MEASURE")
        let createMeasures = measures.create { t in
            t.column(ColumnSpec("value", datatype: "REAL", null: false))
            t.check(value < Double.infinity, name: "value_is_finite")
        }
        if accepts(createMeasures) {
            XCTAssertNoThrow(try db.run(measures.insert(value <- 1.5)),
                             "F10: the CHECK should accept a finite value: \(createMeasures)")
            XCTAssertThrowsError(try db.run(measures.insert(value <- Double.infinity)),
                                 "F10: the CHECK should reject an infinite value: \(createMeasures)")
        }

        let readings = Table("READING")
        try db.run(readings.create { t in t.column(value) })
        accepts(readings.createIndex(named: "finite_readings", on: [value], where: value > -Double.infinity))
    }

    /// Runs a statement the library built, and records an F10 failure when SQLite rejects it.
    @discardableResult
    private func accepts(_ statement: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        do {
            try db.run(statement)
            return true
        } catch {
            XCTFail("F10: SQLite should accept the statement, but reports \"\(error)\" for: \(statement)",
                    file: file, line: line)
            return false
        }
    }
}
