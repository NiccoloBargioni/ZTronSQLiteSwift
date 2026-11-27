import XCTest
@testable import SQLite

/// F19: `Select<Bool>.condition` documents that "the `exists` of a query becomes
/// `EXISTS (…)`, any other select a subquery in parentheses". It only checks that
/// the template starts with "SELECT EXISTS " and then drops "SELECT ", so a raw
/// select that merely starts that way loses its parentheses: combined with `&&`
/// it changes meaning, and with a FROM clause it is no longer valid SQL.
final class F19Tests: SQLiteTestCase {

    private let a = SQLite.Expression<Int>("a")
    private let b = SQLite.Expression<Int>("b")

    func test_F19_conditionOfRawSelectStartingWithExists_keepsItsMeaningUnderAnd() throws {
        try db.execute("CREATE TABLE t (a INTEGER, b INTEGER); CREATE TABLE u (a INTEGER); INSERT INTO t VALUES (2, 0)")
        let either = Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\" WHERE \"a\" = 2) OR EXISTS (SELECT * FROM \"u\")", [])
        XCTAssertTrue(try db.scalar(either), "F19: precondition, the select itself is true OR false")

        // (true OR false) AND ("a" = 99) holds for no row of "t".
        let filtered = either.condition && a == 99
        XCTAssertEqual(0, try db.scalar(Table("t").filter(filtered).count),
                       "F19: (select) AND \"a\" = 99 must match no row, but it rendered as \(filtered.asSQL())")

        // WHEN (select) AND NEW.b > 100 must not fire for b = 1.
        let trigger = Table("t").createTrigger("big_b", .before, .insert, when: either.condition && NEW[b] > 100) {
            raise(.abort, "fired")
        }
        try db.run(trigger)
        XCTAssertNoThrow(try db.run(Table("t").insert(a <- 1, b <- 1)),
                         "F19: the trigger fired for b = 1 although its WHEN is (true) AND 1 > 100: \(trigger)")
    }

    func test_F19_conditionOfRawSelectWithExistsColumnAndFromClause_preparesInWhenAndRaiseWhen() throws {
        try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE u (a INTEGER)")
        let select = Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\") FROM \"u\" WHERE 0", [])
        XCTAssertNoThrow(try db.prepare(select.template), "F19: precondition, the select itself is valid SQL")

        let whenTrigger = Table("t").createTrigger("when_select", .before, .insert, when: select) { raise(.ignore) }
        XCTAssertNoThrow(try db.run(whenTrigger), "F19: a trigger WHEN the select must prepare, but it was: \(whenTrigger)")

        let raiseWhenTrigger = Table("t").createTrigger("raise_when_select", .before, .insert) { raiseWhen(select, .ignore) }
        XCTAssertNoThrow(try db.run(raiseWhenTrigger), "F19: raiseWhen the select must prepare, but it was: \(raiseWhenTrigger)")
    }

}
