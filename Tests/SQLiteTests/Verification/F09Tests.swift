import XCTest
@testable import SQLite

/// F09: `dropTrigger` cannot drop a temporary trigger that `createTrigger(_:temporary: true, …)`
/// created through the same `Table` or `View`, when that `Table` or `View` is qualified with
/// `main` or with an attached database.
///
/// SQLite keeps a TEMP trigger in the `temp` schema, also when the trigger is attached to a
/// table of another database, and it rejects a qualified name for it ("temporary trigger may
/// not have qualified name"). So `createTrigger` writes the name unqualified and qualifies the
/// table: `CREATE TEMPORARY TRIGGER "x" … ON "main"."LABEL"`
/// (https://www.sqlite.org/lang_createtrigger.html). `dropTrigger` always qualifies the name with
/// the database of the `Table` or `View`, `DROP TRIGGER "main"."x"`, and SQLite searches only
/// that schema for a qualified name (https://www.sqlite.org/lang_naming.html). The drop fails
/// with "no such trigger", and with `ifExists: true` it does nothing while the trigger keeps
/// firing.
///
/// The drop calls use today's `dropTrigger(_:ifExists:)`. A fix that gives `dropTrigger` a
/// `temporary:` parameter, as `createTrigger` has, passes `temporary: true` in them.
final class F09Tests: SQLiteTestCase {

    private let label = SQLite.Expression<String>("label")

    private func temporaryTriggerNames() throws -> [String] {
        try db.prepare("SELECT name FROM sqlite_temp_master WHERE type = 'trigger' ORDER BY name").map { $0[0] as! String }
    }

    // Replacing a temporary trigger: dropTrigger(ifExists: true), then
    // createTrigger(ifNotExists: true) with a new body. The new body must be the one that runs.
    func test_F09_dropTriggerIfExists_onMainQualifiedTable_letsTemporaryTriggerBeReplaced() throws {
        let labels = Table("LABEL", database: "main")
        try db.run(labels.create { t in t.column(label) })
        try db.run(labels.createTrigger("guard_labels", temporary: true, .before, .insert) { raise(.abort, "v1") })
        XCTAssertEqual(["guard_labels"], try temporaryTriggerNames(),
                       "F09: setup: createTrigger(temporary: true) did not put the trigger in sqlite_temp_master")

        let drop = labels.dropTrigger("guard_labels", temporary: true, ifExists: true)
        try db.run(drop)
        XCTAssertEqual([], try temporaryTriggerNames(),
                       "F09: \(drop) ran without error and left the temporary trigger in sqlite_temp_master")

        try db.run(labels.createTrigger("guard_labels", temporary: true, ifNotExists: true, .before, .insert) { raise(.abort, "v2") })
        XCTAssertThrowsError(try db.run(labels.insert(label <- "sunset")), "F09: the insert succeeded, no trigger fired") { error in
            guard case Result.error(let message, _) = error else {
                return XCTFail("F09: the insert failed with an unexpected error: \(error)")
            }
            XCTAssertEqual("v2", message,
                           "F09: the insert raised '\(message)': \(drop) left the old trigger, and createTrigger(ifNotExists: true) kept it")
        }
    }

    // Dropping, through an attached view, the temporary INSTEAD OF trigger created through it.
    func test_F09_dropTrigger_onAttachedView_dropsTemporaryTriggerCreatedThroughIt() throws {
        try db.attach(.inMemory, as: "aux")
        let items = Table("ITEM", database: "aux")
        let names = View("ITEM_NAMES", database: "aux")
        try db.run(items.create { t in t.column(label) })
        try db.run(names.create(items.select(label)))
        try db.run(names.createTrigger("insert_item_name", temporary: true, insteadOf: .insert) { raise(.abort, "still here") })
        XCTAssertEqual(["insert_item_name"], try temporaryTriggerNames(),
                       "F09: setup: createTrigger(temporary: true) did not put the trigger in sqlite_temp_master")

        let drop = names.dropTrigger("insert_item_name", temporary: true)
        XCTAssertNoThrow(try db.run(drop), "F09: \(drop) did not find the temporary trigger created through the same view")
        XCTAssertEqual([], try temporaryTriggerNames(),
                       "F09: the temporary trigger is still in sqlite_temp_master after \(drop)")
    }

}
