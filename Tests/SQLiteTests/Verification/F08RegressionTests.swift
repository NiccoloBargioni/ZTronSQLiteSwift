import XCTest
#if StandaloneSQLite
import sqlite3
#elseif SQLCipher
import SQLCipher
#elseif SQLiteSwiftCSQLite
import SQLiteSwiftCSQLite
#else
import SQLite3 // SystemSQLite
#endif
@testable import SQLite

/// Regression pins for F08: `transaction` and `savepoint` roll back only while a transaction is
/// open, so an error after which SQLite has already rolled back reaches the caller unchanged, and
/// an ordinary error is still rolled back as before.
final class F08RegressionTests: SQLiteTestCase {

    private let labels = Table("LABEL")
    private let label = SQLite.Expression<String>("label")

    func test_raiseRollback_inSavepointInsideTransaction_rethrowsTheTriggerError() throws {
        try db.run(labels.create { t in t.column(label) })
        try db.run(labels.createTrigger("forbid_labels", .before, .insert) {
            raise(.rollback, "no labels")
        })

        XCTAssertThrowsError(try db.transaction {
            try db.savepoint("inner") {
                try db.run(labels.insert(label <- "dusk"))
            }
        }) { error in
            guard case let Result.error(message, code) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual("no labels", message)
            XCTAssertEqual(SQLITE_CONSTRAINT, code)
        }
        XCTAssertFalse(db.isInTransaction)
        XCTAssertEqual(0, try db.scalar(labels.count))
    }

    func test_ordinaryError_inTransaction_stillRollsBackAndRethrows() throws {
        struct Boom: Error {}
        try db.execute("CREATE TABLE plain (x INTEGER)")
        XCTAssertThrowsError(try db.transaction {
            try db.run("INSERT INTO plain VALUES (1)")
            throw Boom()
        }) { XCTAssertTrue($0 is Boom) }
        XCTAssertEqual(0, try db.scalar("SELECT count(*) FROM plain") as? Int64)
        XCTAssertFalse(db.isInTransaction)
    }

    func test_ordinaryError_inNestedSavepoint_keepsTheOuterTransactionOpen() throws {
        struct Boom: Error {}
        try db.execute("CREATE TABLE plain (x INTEGER)")
        try db.transaction {
            try db.run("INSERT INTO plain VALUES (1)")
            XCTAssertThrowsError(try db.savepoint("inner") {
                try db.run("INSERT INTO plain VALUES (2)")
                throw Boom()
            })
            XCTAssertTrue(db.isInTransaction)
        }
        XCTAssertEqual(1, try db.scalar("SELECT count(*) FROM plain") as? Int64)
    }
}
