import XCTest
@testable import SQLite

/// F05: `Row` finds a selected column by the expression's template alone. Bound values
/// are not part of the key (`Connection.columnNamesForQuery`, `Row.get`), so two selected
/// expressions that differ only in bound values share one key, the later column
/// overwrites the earlier one, and `row[first]` silently returns the last one's value.
/// CASE and iif bind every WHEN, THEN and ELSE value, ntile binds its size, and a
/// `WindowSpec` keeps the bindings of its terms, so their ordinary uses run into it.
///
/// Every expected value is what SQLite returns for the hand-written SQL quoted above the
/// assertion (sqlite3 3.54.0). The tests read with `row.get(_:)`, which `row[_:]` calls
/// with `try!`, so that a lookup error fails the test instead of trapping.
final class F05Tests: SQLiteTestCase {

    private let email = SQLite.Expression<String>("email")
    private let age = SQLite.Expression<Int?>("age")

    private let pictures = Table("pictures")
    private let gallery = SQLite.Expression<String>("gallery")
    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    /// Conditional aggregation (a pivot) and per-row labels: the everyday SELECT uses of
    /// CASE and iif. Documentation/Index.md: a CASE result "can be selected".
    func test_F05_caseAndIifColumnsThatDifferOnlyInBoundValues_readTheirOwnValues() throws {
        try createUsersTable()
        try insertUser("alice", age: 10)
        try insertUser("betty", age: 16)
        try insertUser("cathy", age: 40)

        let children = caseWhen(age < 13, then: 1).else(0).sum
        let minors = caseWhen(age < 18, then: 1).else(0).sum
        let counts = try XCTUnwrap(try db.pluck(users.select(children, minors)))
        let readChildren = try counts.get(children)
        let readMinors = try counts.get(minors)

        // SELECT sum(CASE WHEN age < 13 THEN 1 ELSE 0 END), sum(CASE WHEN age < 18 THEN 1 ELSE 0 END) FROM users
        // returns 1|2.
        XCTAssertEqual(1, readChildren,
                       "F05: row[children] read \(text(readChildren)), the minors column's value: " +
                       "\(children.asSQL()) and \(minors.asSQL()) are both keyed by \(children.template)")
        XCTAssertEqual(2, readMinors, "F05: row[minors] read \(text(readMinors))")

        // iif requires SQLite 3.32.0 or later.
        guard db.satisfiesMinimumVersion(minor: 32) else { return }
        let isChild = iif(age < 13, "child", "-")
        let isMinor = iif(age < 18, "minor", "-")
        let labels = try db.prepare(users.select(email, isChild, isMinor).order(email)).map { row in
            try [row.get(email), row.get(isChild), row.get(isMinor)]
        }

        // SELECT email, iif(age < 13, 'child', '-'), iif(age < 18, 'minor', '-') FROM users ORDER BY email
        XCTAssertEqual([["alice@example.com", "child", "minor"],
                        ["betty@example.com", "-", "minor"],
                        ["cathy@example.com", "-", "-"]], labels,
                       "F05: row[isChild] read the isMinor column, \(labels): " +
                       "\(isChild.asSQL()) and \(isMinor.asSQL()) are both keyed by \(isChild.template)")
    }

    /// ntile binds its size, so ntile(2, window) and ntile(4, window) differ only in a
    /// binding. Documentation/Index.md: "A windowed expression is selected and read like any
    /// other expression".
    func test_F05_ntileWithDifferentSizesOverOneWindow_readsEachColumn() throws {
        try createPictures()
        let window = WindowSpec(partitionBy: [gallery], orderBy: [position])
        let halves = ntile(2, window)
        let quarters = ntile(4, window)

        let rows = try db.prepare(pictures.select(gallery, position, halves, quarters).order(gallery, position)).map { row in
            try "\(row.get(gallery))\(row.get(position)):\(row.get(halves))/\(row.get(quarters))"
        }

        // SELECT gallery, position, ntile(2) OVER (PARTITION BY gallery ORDER BY position),
        //        ntile(4) OVER (PARTITION BY gallery ORDER BY position) FROM pictures ORDER BY gallery, position
        XCTAssertEqual(["a1:1/1", "a2:1/2", "a3:2/3", "a4:2/4", "b1:1/1", "b2:2/2"], rows,
                       "F05: row[halves] read the ntile(4) column, \(rows): " +
                       "\(halves.asSQL()) and \(quarters.asSQL()) are both keyed by \(halves.template)")
    }

    /// Two windows whose PARTITION BY terms differ only in a bound value.
    func test_F05_aggregatesOverWindowsThatDifferOnlyInABoundValue_readEachColumn() throws {
        try createPictures()
        let splitAt20 = count(*).over(WindowSpec(partitionBy: [size > 20]))
        let splitAt40 = count(*).over(WindowSpec(partitionBy: [size > 40]))

        let rows = try db.prepare(pictures.select(gallery, position, splitAt20, splitAt40).order(gallery, position)).map { row in
            try "\(row.get(gallery))\(row.get(position)):\(row.get(splitAt20))/\(row.get(splitAt40))"
        }

        // SELECT gallery, position, count(*) OVER (PARTITION BY size > 20),
        //        count(*) OVER (PARTITION BY size > 40) FROM pictures ORDER BY gallery, position
        XCTAssertEqual(["a1:2/4", "a2:2/4", "a3:4/4", "a4:4/4", "b1:4/2", "b2:4/2"], rows,
                       "F05: row[splitAt20] read the splitAt40 column, \(rows): " +
                       "\(splitAt20.asSQL()) and \(splitAt40.asSQL()) are both keyed by \(splitAt20.template)")
    }

    /// Six pictures in two galleries, as in WindowFunctionsIntegrationTests: gallery "a"
    /// holds positions 1 to 4 (sizes 10 to 40), gallery "b" positions 1 and 2 (sizes 50, 60).
    private func createPictures() throws {
        try db.run(pictures.create { builder in
            builder.column(gallery)
            builder.column(position)
            builder.column(size)
        })
        for (name, index, bytes) in [("b", 2, 60), ("a", 3, 30), ("a", 1, 10), ("b", 1, 50), ("a", 4, 40), ("a", 2, 20)] {
            try db.run(pictures.insert(gallery <- name, position <- index, size <- bytes))
        }
    }

    private func text(_ value: Int?) -> String {
        value.map(String.init) ?? "NULL"
    }
}
