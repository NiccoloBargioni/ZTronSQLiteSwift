import XCTest
@testable import SQLite

/// F02: the `WindowSpec` overloads of `lag`, `lead`, `value` (`nth_value`), `firstValue` and
/// `lastValue` return `Expression<UnderlyingType>`, but SQLite returns NULL when the row they read
/// does not exist: before the first or after the last row of a partition for `lag` and `lead`
/// without a default, and when the window frame has no such row for `nth_value`, `first_value` and
/// `last_value` (https://www.sqlite.org/windowfunctions.html#builtins, checked with sqlite3 3.54.0).
/// Reading that NULL with `Row.get` throws `QueryError.unexpectedNullValue`, and reading it with the
/// subscript traps in the `try!` of `Row.subscript` (Query.swift:1236).
final class F02Tests: SQLiteTestCase {
    private let pictures = Table("pictures")
    private let gallery = SQLite.Expression<String>("gallery")
    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    /// The rows of `WindowFunctionsIntegrationTests`: gallery "a" holds four pictures, gallery "b" two.
    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.run(pictures.create { builder in
            builder.column(gallery)
            builder.column(position)
            builder.column(size)
        })
        for (name, index, bytes) in [("b", 2, 60), ("a", 3, 30), ("a", 1, 10), ("b", 1, 50), ("a", 4, 40), ("a", 2, 20)] {
            try db.run(pictures.insert(gallery <- name, position <- index, size <- bytes))
        }
    }

    /// Documentation/Index.md, "Window Specifications", builds `size.lag(offset: 1, window)` and says:
    /// "A windowed expression is selected and read like any other expression", with `row[...]`.
    /// The read traps today, so it runs in a child process.
    func test_F02_documentedLagReadsNilThroughTheSubscript() {
        ChildProcessProof.assertNoCrash("F02Tests", "test_F02_documentedLagReadsNilThroughTheSubscript_inChildProcess")
    }

    /// The crash body of the test above; it runs only in the child process.
    func test_F02_documentedLagReadsNilThroughTheSubscript_inChildProcess() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        let window = WindowSpec(partitionBy: [gallery], orderBy: [position])
        let previous = size.lag(offset: 1, window)

        let values = try db.prepare(pictures.select(previous).order(gallery, position)).map { $0[previous] as Int? }

        // SELECT lag(size, 1) OVER (PARTITION BY gallery ORDER BY position) returns NULL, 10, 20, 30, NULL, 50
        XCTAssertEqual([nil, 10, 20, 30, nil, 50], values, "F02: lag(size, 1) must read as nil on the first row of each partition")
    }

    /// Every NULL that SQLite returns for these window functions must read as nil with `Row.get`,
    /// not throw `QueryError.unexpectedNullValue`. The expected values are what sqlite3 3.54.0 returns.
    func test_F02_rowGetReadsNilWhereTheWindowFunctionIsNull() throws {
        let window = WindowSpec(partitionBy: [gallery], orderBy: [position])
        let previous = size.lag(offset: 1, window)
        let next = size.lead(offset: 1, window)
        let third = size.value(3, window)
        // ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING is empty on the first row of a partition.
        let earlier = size.firstValue(WindowSpec(partitionBy: [gallery], orderBy: [position], frame: .rows(.preceding(2), .preceding(1))))
        // ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING EXCLUDE CURRENT ROW is empty on the last row of a partition.
        let later = size.lastValue(WindowSpec(partitionBy: [gallery], orderBy: [position],
                                              frame: .rows(.currentRow, .following(1), excluding: .currentRow)))

        XCTAssertEqual(["a1 nil", "a2 10", "a3 20", "a4 30", "b1 nil", "b2 50"], try readEachPicture(previous) { try $0.get(previous) },
                       "F02: lag(size, 1) must read as nil on the first row of each partition")
        XCTAssertEqual(["a1 20", "a2 30", "a3 40", "a4 nil", "b1 60", "b2 nil"], try readEachPicture(next) { try $0.get(next) },
                       "F02: lead(size, 1) must read as nil on the last row of each partition")
        XCTAssertEqual(["a1 nil", "a2 nil", "a3 30", "a4 30", "b1 nil", "b2 nil"], try readEachPicture(third) { try $0.get(third) },
                       "F02: nth_value(size, 3) must read as nil while the frame holds fewer than 3 rows")
        XCTAssertEqual(["a1 nil", "a2 10", "a3 10", "a4 20", "b1 nil", "b2 50"], try readEachPicture(earlier) { try $0.get(earlier) },
                       "F02: first_value(size) must read as nil when the frame is empty")
        XCTAssertEqual(["a1 20", "a2 30", "a3 40", "a4 nil", "b1 60", "b2 nil"], try readEachPicture(later) { try $0.get(later) },
                       "F02: last_value(size) must read as nil when the frame is empty")
    }

    /// Selects `column` from every picture, in gallery and position order, reads it with `read`, and
    /// describes each read as "<gallery><position> <value>", "<gallery><position> nil" or
    /// "<gallery><position> threw <error>".
    private func readEachPicture<T>(_ column: Expressible, _ read: (Row) throws -> T?) throws -> [String] {
        try db.prepare(pictures.select(gallery, position, column).order(gallery, position)).map { row -> String in
            let picture = "\(row[gallery])\(row[position])"
            do {
                return try read(row).map { "\(picture) \($0)" } ?? "\(picture) nil"
            } catch {
                return "\(picture) threw \(error)"
            }
        }
    }
}
