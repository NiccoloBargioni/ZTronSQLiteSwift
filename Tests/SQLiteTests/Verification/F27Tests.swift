import XCTest
@testable import SQLite

/// F27: `lag` and `lead` over a `WindowSpec`, called without an offset, must read the
/// previous and the next row of the partition, as SQLite's `lag(expr)` and `lead(expr)` do.
///
/// https://www.sqlite.org/windowfunctions.html (built-in window functions): lag(expr) and
/// lead(expr) evaluate expr against the previous and the next row of the partition, NULL when
/// there is none. An offset of 0 evaluates expr against the current row. A default replaces
/// NULL only when the row the offset points to does not exist.
///
/// The `WindowSpec` overloads are new in the fork (G3), so ground rule 2 of the plan does not
/// freeze their defaults. The upstream `orderBy` overloads have the same `offset: Int = 0`,
/// pinned by upstream's own tests; ground rule 2 keeps them as they are, so they are not
/// tested here.
///
/// Only the values SQLite returns are checked, not the SQL text, so rendering `lag("size")`
/// or `lag("size", 1)` both pass. The values are read through an optional copy of the
/// expression, so the test compiles and means the same whether `lag` and `lead` return
/// `Expression<Int>` (today) or `Expression<Int?>` (a possible fix of the separate finding
/// about non-optional window results).
final class F27Tests: SQLiteTestCase {
    private let pictures = Table("pictures")
    private let gallery = SQLite.Expression<String>("gallery")
    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    /// Gallery "a" holds sizes 10, 20, 30 and gallery "b" sizes 50, 60, in position order.
    override func setUpWithError() throws {
        try super.setUpWithError()

        try db.run(pictures.create { builder in
            builder.column(gallery)
            builder.column(position)
            builder.column(size)
        })
        for (name, index, bytes) in [("b", 2, 60), ("a", 3, 30), ("a", 1, 10), ("b", 1, 50), ("a", 2, 20)] {
            try db.run(pictures.insert(gallery <- name, position <- index, size <- bytes))
        }
    }

    private var window: WindowSpec {
        WindowSpec(partitionBy: [gallery], orderBy: [position])
    }

    /// The value of `expression` for every row, in gallery and position order. NULL reads as nil.
    private func values<E: ExpressionType>(_ expression: E) throws -> [Int?] {
        let nullable = SQLite.Expression<Int?>(expression)
        return try db.prepare(pictures.select(nullable).order(gallery, position)).map { try $0.get(nullable) }
    }

    func test_F27_lagAndLeadOverWindowSpec_withoutOffset_readThePreviousAndNextRow() throws {
        let previous = size.lag(window)
        let next = size.lead(window)

        XCTAssertEqual([nil, 10, 20, nil, 50], try values(previous),
                       "F27: size.lag(window) rendered \(previous.asSQL()) and did not read the previous row of each gallery")
        XCTAssertEqual([20, 30, nil, 60, nil], try values(next),
                       "F27: size.lead(window) rendered \(next.asSQL()) and did not read the next row of each gallery")
    }

    func test_F27_lagAndLeadOverWindowSpec_withDefaultButNoOffset_returnTheDefaultAtPartitionEdges() throws {
        let missing = SQLite.Expression<Int>(value: -1)
        let previous = size.lag(default: missing, window)
        let next = size.lead(default: missing, window)

        XCTAssertEqual([-1, 10, 20, -1, 50], try values(previous),
                       "F27: size.lag(default: -1, window) rendered \(previous.asSQL()) and did not return the previous row or -1")
        XCTAssertEqual([20, 30, -1, 60, -1], try values(next),
                       "F27: size.lead(default: -1, window) rendered \(next.asSQL()) and did not return the next row or -1")
    }
}
