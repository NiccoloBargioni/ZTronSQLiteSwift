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

// F08: "the ROLLBACK resolution algorithm aborts the current SQL statement with
// an SQLITE_CONSTRAINT error and rolls back the current transaction"
// (sqlite.org/lang_conflict.html), and for RAISE "an error code of
// SQLITE_CONSTRAINT is returned to the application, along with the specified
// error message" (sqlite.org/lang_createtrigger.html#raise). So when a
// RAISE(ROLLBACK) trigger rejects a row inside `transaction(_:block:)` or
// `savepoint(_:block:)`, SQLite has already ended the transaction when the
// block throws, and the library, documented as "Throws: Result.Error, and
// rethrows", must rethrow the block's error and leave no transaction open.
final class F08Tests: SQLiteTestCase {

    private let labels = Table("LABEL")
    private let label = SQLite.Expression<String>("label")
    private let raiseMessage = "no labels"

    func test_F08_raiseRollbackInsideTransaction_rethrowsTriggerError() throws {
        try createTableWithRollbackTrigger()

        // Outside a block, the same insert throws the trigger's own error.
        assertThrowsTriggerError(from: "db.run") {
            try db.run(labels.insert(label <- "sunset"))
        }

        assertThrowsTriggerError(from: "db.transaction") {
            try db.transaction {
                try db.run(labels.insert(label <- "sunset"))
            }
        }
        XCTAssertFalse(db.isInTransaction, "F08: a transaction is still open after db.transaction threw")
        XCTAssertEqual(0, try db.scalar(labels.count), "F08: the row the trigger rejected was stored")
    }

    func test_F08_raiseRollbackInsideSavepoint_rethrowsTriggerError() throws {
        try createTableWithRollbackTrigger()

        assertThrowsTriggerError(from: "db.savepoint") {
            try db.savepoint("insert_labels") {
                try db.run(labels.insert(label <- "dawn"))
            }
        }
        XCTAssertFalse(db.isInTransaction, "F08: a transaction is still open after db.savepoint threw")
        XCTAssertEqual(0, try db.scalar(labels.count), "F08: the row the trigger rejected was stored")
    }

    private func createTableWithRollbackTrigger() throws {
        try db.run(labels.create { t in t.column(label) })
        try db.run(labels.createTrigger("forbid_labels", .before, .insert) {
            raise(.rollback, raiseMessage)
        })
    }

    private func assertThrowsTriggerError(from api: String, file: StaticString = #filePath, line: UInt = #line,
                                          _ block: () throws -> Void) {
        XCTAssertThrowsError(try block(), "F08: \(api) returned without throwing the RAISE(ROLLBACK) error",
                             file: file, line: line) { error in
            guard case let Result.error(message, code) = error else {
                return XCTFail("F08: \(api) threw \(error), which is not a Result.error", file: file, line: line)
            }
            XCTAssertEqual(raiseMessage, message,
                           "F08: \(api) must throw the RAISE message, but threw \"\(error)\"",
                           file: file, line: line)
            XCTAssertEqual(SQLITE_CONSTRAINT, code,
                           "F08: \(api) must throw SQLITE_CONSTRAINT (19), but threw \"\(error)\"",
                           file: file, line: line)
        }
    }
}
