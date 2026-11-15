import XCTest
import Foundation
@testable import SQLite

#if StandaloneSQLite
import sqlite3
#elseif SQLCipher
import SQLCipher
#elseif SQLiteSwiftCSQLite
import SQLiteSwiftCSQLite
#else
import SQLite3 // SystemSQLite
#endif

class BackupTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        // Several pages, so that a backup can be taken in more than one step.
        try db.execute("CREATE TABLE pages (id INTEGER PRIMARY KEY, payload BLOB)")
        for _ in 0..<8 {
            try db.run("INSERT INTO pages (payload) VALUES (zeroblob(8192))")
        }
    }

    func test_step_withALimit_copiesThatManyPagesAndReportsProgress() throws {
        let target = try Connection()
        let backup = try db.backup(usingConnection: target)

        try backup.step(pagesToCopy: .limited(number: 1))

        XCTAssertGreaterThan(backup.pageCount, 8)
        XCTAssertEqual(backup.pageCount - 1, backup.remainingPages)
    }

    func test_step_untilDone_copiesEverythingAndReleasesTheBackup() throws {
        let target = try Connection()
        let backup = try db.backup(usingConnection: target)
        try backup.step(pagesToCopy: .limited(number: 2))

        try backup.step()

        XCTAssertEqual(0, backup.pageCount)
        XCTAssertEqual(0, backup.remainingPages)
        XCTAssertEqual(8, try target.scalar("SELECT count(*) FROM pages") as? Int64)
    }

    func test_backup_ofTheTemporaryDatabase_copiesItsTables() throws {
        try db.execute("CREATE TEMPORARY TABLE scratch (value INTEGER); INSERT INTO scratch VALUES (42)")
        let target = try Connection()

        try db.backup(databaseName: .temp, usingConnection: target).step()

        XCTAssertEqual(42, try target.scalar("SELECT value FROM scratch") as? Int64)
    }

    func test_backup_ofAnAttachedDatabase_copiesItsTables() throws {
        try db.attach(.inMemory, as: "extra")
        try db.execute("CREATE TABLE extra.things (value INTEGER); INSERT INTO extra.things VALUES (7)")
        let target = try Connection()

        try db.backup(databaseName: .attached(name: "extra"), usingConnection: target).step()

        XCTAssertEqual(7, try target.scalar("SELECT value FROM things") as? Int64)
        XCTAssertThrowsError(try target.scalar("SELECT count(*) FROM pages"))
    }

    func test_backup_intoTheSourceConnection_throws() {
        XCTAssertThrowsError(try db.backup(usingConnection: db)) { error in
            guard case Result.error(let message, let code) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("source and destination must be distinct", message)
            XCTAssertEqual(SQLITE_ERROR, code)
        }
    }

    func test_step_intoAReadOnlyTarget_throws() throws {
        let path = temporaryFile()
        defer { try? FileManager.default.removeItem(atPath: path) }
        _ = try Connection(path) // creates the file; a read-only connection cannot
        let target = try Connection(path, readonly: true)
        let backup = try db.backup(usingConnection: target)

        XCTAssertThrowsError(try backup.step()) { error in
            guard case Result.error(_, let code) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual(SQLITE_READONLY, code)
        }
    }
}
