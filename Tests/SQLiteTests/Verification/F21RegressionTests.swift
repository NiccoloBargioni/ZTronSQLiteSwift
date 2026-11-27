import XCTest
@testable import SQLite

/// Regression pins for F21: the generated name of an index on an expression with bound values
/// ends in a digest of the inlined expression; an index on plain columns keeps its name.
final class F21RegressionTests: SQLiteTestCase {

    func test_fnv1a_knownAnswers() {
        XCTAssertEqual("cbf29ce484222325", fnv1a(""))
        XCTAssertEqual("af63dc4c8601ec8c", fnv1a("a"))
        XCTAssertEqual("85944171f73967e8", fnv1a("foobar"))
    }

    func test_indexName_onColumns_isUnchanged() {
        let players = Table("players"), score = SQLite.Expression<Int>("score")
        XCTAssertEqual("CREATE INDEX \"index_players_on_score\" ON \"players\" (\"score\")", players.createIndex(score))
    }

    func test_indexName_onBoundExpression_isPinned() {
        let players = Table("players"), score = SQLite.Expression<Int>("score")
        XCTAssertEqual(
            "CREATE INDEX \"index_players_on_case_when__score______then___else___end_617a619edc402d71\" "
                + "ON \"players\" (CASE WHEN (\"score\" > 1) THEN 1 ELSE 0 END)",
            players.createIndex(caseWhen(score > 1, then: 1).else(0)))
        XCTAssertTrue(players.dropIndex(caseWhen(score > 5, then: 1).else(0)).hasSuffix("_d8643706207f22d5\""))
    }

    func test_createIndex_onValuesThatDifferOnlyInCase_createsBoth() throws {
        let players = Table("players"), name = SQLite.Expression<String>("name")
        try db.run(players.create { $0.column(name) })
        try db.run(players.createIndex(caseWhen(name == "A", then: 1).else(0)))
        try db.run(players.createIndex(caseWhen(name == "a", then: 1).else(0)))
        XCTAssertEqual(2, try db.scalar("SELECT count(*) FROM sqlite_master WHERE type = 'index'") as? Int64)
    }
}
