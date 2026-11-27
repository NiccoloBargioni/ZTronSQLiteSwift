import XCTest
@testable import SQLite

/// F21: `createIndex(_:)` and `dropIndex(_:)` name an index after the
/// templates of the indexed expressions, in which every bound value is a `?`.
/// A `CASE` expression binds all of its values, so two `CASE` expressions that
/// differ only in their values get the same index name. SQLite accepts an
/// index on each of them, but the second `createIndex` fails with
/// "index … already exists", with `ifNotExists: true` it is skipped without a
/// word, and `dropIndex` of one expression drops the index built on the other.
///
/// Documentation/Index.md (Indexes) says that `createIndex` generates the name
/// from the table and the indexed columns, and that `dropIndex` with the same
/// columns drops that index. SQLite indexes expressions as it indexes columns
/// (https://www.sqlite.org/expridx.html), and IF NOT EXISTS turns CREATE INDEX
/// into a no-op only when an index with the same name already exists
/// (https://www.sqlite.org/lang_createindex.html).
final class F21Tests: SQLiteTestCase {

    private let players = Table("players")
    private let score = SQLite.Expression<Int>("score")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.run(players.create { $0.column(score) })
    }

    func test_F21_createIndex_onCaseExpressionsThatDifferOnlyInValues_createsBothIndexes() throws {
        try db.run(players.createIndex(caseWhen(score > 1, then: 1).else(0)))

        do {
            try db.run(players.createIndex(caseWhen(score > 5, then: 1).else(0)))
        } catch {
            XCTFail("F21: an index on CASE WHEN score > 5 should be created next to the one on CASE WHEN score > 1, "
                    + "but createIndex threw \(error)")
        }

        let stored = try indexSQL()
        XCTAssertEqual(2, stored.count, "F21: players should have 2 indexes, but sqlite_master holds \(stored)")
    }

    func test_F21_createIndex_ifNotExists_onASecondCaseExpression_createsIt() throws {
        try db.run(players.createIndex(caseWhen(score > 1, then: 1).else(0), ifNotExists: true))
        try db.run(players.createIndex(caseWhen(score > 5, then: 1).else(0), ifNotExists: true))

        let stored = try indexSQL()
        XCTAssertEqual(2, stored.count,
                       "F21: no index on CASE WHEN score > 5 exists, so IF NOT EXISTS should create it next to the one on "
                       + "CASE WHEN score > 1, but sqlite_master holds \(stored)")
    }

    func test_F21_dropIndex_ifExists_onCaseExpressionWithoutIndex_keepsTheIndexOnAnotherOne() throws {
        try db.run(players.createIndex(caseWhen(score > 1, then: 1).else(0)))

        try db.run(players.dropIndex(caseWhen(score > 5, then: 1).else(0), ifExists: true))

        let stored = try indexSQL()
        XCTAssertEqual(1, stored.count,
                       "F21: no index on CASE WHEN score > 5 exists, so dropping it with IF EXISTS should keep the index on "
                       + "CASE WHEN score > 1, but sqlite_master holds \(stored)")
    }

    // MARK: -

    /// The `CREATE INDEX` statements of the indexes on `players`, as SQLite
    /// stores them.
    private func indexSQL() throws -> [String] {
        try db.prepare("SELECT sql FROM sqlite_master WHERE type = 'index' AND tbl_name = 'players' ORDER BY name")
            .map { $0[0] as? String ?? "NULL" }
    }
}
