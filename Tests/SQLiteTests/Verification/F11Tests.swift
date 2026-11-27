import XCTest
@testable import SQLite

/// F11. WindowFrame's documentation (Sources/SQLite/Typed/WindowFunctions.swift:47-48) says:
/// "SQLite reports a frame it does not accept, such as one that ends before it starts, when
/// the statement is prepared."
///
/// SQLite does not accept a negative offset ("<expr> must be a non-negative constant numeric
/// expression", sqlite.org/windowfunctions.html#frame_specifications), but it checks offsets
/// only when the statement steps: EXPLAIN shows MustBeInt and Ge, then Halt with "frame
/// starting offset must be a non-negative integer". `Bound.preceding(Int)` and
/// `Bound.following(Int)` render any Int as written, so `db.prepare` succeeds, the first step
/// throws, and the `for row in try db.prepare(query)` loop that Documentation/Index.md shows
/// for windowed queries traps in the `try!` of `FailableIterator.next` (Statement.swift:233).
/// When no row is computed, as on an empty table, nothing is reported at all.
///
/// Not asserted here: `.rows(.preceding(1), .preceding(2))`, which matches the comment's "ends
/// before it starts" wording, prepares and runs as an empty frame. SQLite and the SQL standard
/// allow such a frame. SQLite rejects only bounds whose kinds are out of order, such as
/// `.rows(.currentRow, .preceding(1))`, and it does reject those at prepare. So that example is
/// a wording error in the comment, not behaviour the library should change.
final class F11Tests: SQLiteTestCase {
    private let pictures = Table("pictures")
    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.run(pictures.create { builder in
            builder.column(position)
            builder.column(size)
        })
        for (index, bytes) in [(1, 10), (2, 20), (3, 30)] {
            try db.run(pictures.insert(position <- index, size <- bytes))
        }
    }

    /// `sum(size)` over the frame, selected for each picture in position order.
    private func sizes(over frame: WindowFrame) -> (query: Table, sum: SQLite.Expression<Int?>) {
        let sum = size.sum.over(WindowSpec(orderBy: [position], frame: frame))
        return (pictures.select(sum).order(position), sum)
    }

    /// What running the query does, read with the throwing iterator so that an error from
    /// stepping is reported instead of trapping.
    private func outcome(of query: Table, _ sum: SQLite.Expression<Int?>) -> String {
        do {
            return "it ran without error, returning \(try db.prepareRowIterator(query).map { $0[sum] })"
        } catch {
            return "stepping it threw \"\(error)\""
        }
    }

    /// SQLite does not accept a negative offset, at either end of the frame, so by the
    /// documentation `db.prepare` reports it, and the documented loop gets the error in its
    /// `catch` instead of trapping.
    func test_F11_negativeOffset_isReportedWhenTheStatementIsPrepared() {
        let frames: [WindowFrame] = [.rows(.preceding(-1)), .rows(.currentRow, .following(-1))]
        for frame in frames {
            let (query, sum) = sizes(over: frame)

            XCTAssertThrowsError(
                try db.prepare(query),
                "F11: a frame with a negative offset must be reported when the statement is prepared; " +
                "db.prepare succeeded for \(query.asSQL()) and \(outcome(of: query, sum))"
            )
        }
        ChildProcessProof.assertNoCrash("F11Tests", "test_F11_negativeOffset_crashBody_iteratesAsDocumented")
    }

    /// The crash body of the test above; it runs only in the child process.
    func test_F11_negativeOffset_crashBody_iteratesAsDocumented() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        let (query, sum) = sizes(over: .rows(.preceding(-1)))

        do {
            // Traps today: Statement.swift:233, `try!` on the error from sqlite3_step.
            for row in try db.prepare(query) {
                _ = row[sum]
            }
        } catch {
            // Reported when the statement is prepared, as the documentation says.
        }
    }
}
