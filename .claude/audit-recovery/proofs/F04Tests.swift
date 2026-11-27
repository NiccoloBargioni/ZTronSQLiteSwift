import XCTest
@testable import SQLite

/// F04: `lag` and `lead` take their default as an untyped `Expressible?`. On a `Double`
/// expression, `default: 0` is the Swift `Int` 0 and is pasted into the SQL as the integer
/// literal `0`. Where the row at the offset does not exist, SQLite returns the default as
/// given, so typeof() is `integer` (https://www.sqlite.org/windowfunctions.html#builtins).
/// The result is declared `Expression<Double>`, but `Row.get` cannot decode an INTEGER as a
/// `Double`. The non-optional subscript traps with "Unexpected null value", and an optional
/// read gives nil instead of 0.
final class F04Tests: SQLiteTestCase {
    private let pictures = Table("pictures")
    private let position = SQLite.Expression<Int>("position")
    private let ratio = SQLite.Expression<Double>("ratio")

    /// Three rows in one partition. `ratio` is a REAL column.
    override func setUpWithError() throws {
        try super.setUpWithError()

        try db.run(pictures.create { builder in
            builder.column(position)
            builder.column(ratio)
        })
        for (index, value) in [(1, 0.5), (2, 1.5), (3, 2.5)] {
            try db.run(pictures.insert(position <- index, ratio <- value))
        }
    }

    /// `row[previous]` must give the default, 0, for the first row. Today the read traps in
    /// `Row.subscript` and kills the process, so it runs in a child process.
    func test_F04_lagWithIntegerDefaultOnRealColumn_subscriptReadGivesZero() {
        ChildProcessProof.assertNoCrash("F04Tests", "test_F04_lagWithIntegerDefaultOnRealColumn_subscriptReadGivesZero_crashBody")
    }

    func test_F04_lagWithIntegerDefaultOnRealColumn_subscriptReadGivesZero_crashBody() throws {
        try XCTSkipUnless(ChildProcessProof.isChild)
        let previous = ratio.lag(offset: 1, default: 0, WindowSpec(orderBy: [position]))

        let values = try db.prepare(pictures.select(previous).order(position)).map { $0[previous] }

        XCTAssertEqual([0, 0.5, 1.5], values,
                       "F04: \(previous.template) must read the default as the Double 0 where there is no previous row; read \(values)")
    }

    /// Read through `Expression<Double?>`, the rows that fall back to the default must give
    /// 0, not nil, for `lag` and for `lead`.
    func test_F04_lagAndLeadWithIntegerDefaultOnRealColumn_optionalReadGivesZeroNotNil() throws {
        let spec = WindowSpec(orderBy: [position])
        let previous = SQLite.Expression<Double?>(ratio.lag(offset: 1, default: 0, spec))
        let next = SQLite.Expression<Double?>(ratio.lead(offset: 1, default: 0, spec))

        let rows = Array(try db.prepare(pictures.select(previous, next).order(position)))
        let previousValues = rows.map { $0[previous] }
        let nextValues = rows.map { $0[next] }

        XCTAssertEqual([0, 0.5, 1.5], previousValues,
                       "F04: \(previous.template) must give 0, not nil, where there is no previous row; read \(previousValues)")
        XCTAssertEqual([1.5, 2.5, 0], nextValues,
                       "F04: \(next.template) must give 0, not nil, where there is no next row; read \(nextValues)")
    }
}
