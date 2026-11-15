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

/// Runs `block` with the path of a database file that is removed afterwards, sidecar files included.
private func withTemporaryDatabase(_ block: (String) throws -> Void) throws {
    let path = temporaryFile()
    defer {
        for sidecar in ["", "-wal", "-shm", "-journal"] {
            try? FileManager.default.removeItem(atPath: path + sidecar)
        }
    }
    try block(path)
}

class ConnectionHandlerTests: XCTestCase {
    var db: Connection!

    override func setUpWithError() throws {
        try super.setUpWithError()
        db = try Connection()
        try db.execute("CREATE TABLE items (name TEXT)")
    }

    func test_busyTimeout_setsTheTimeoutInMilliseconds() throws {
        db.busyTimeout = 0.25

        XCTAssertEqual(0.25, db.busyTimeout)
        XCTAssertEqual(250, try db.scalar("PRAGMA busy_timeout") as? Int64)
    }

    func test_busyHandler_isAskedWhetherToRetryWhileTheDatabaseIsLocked() throws {
        try withTemporaryDatabase { path in
            let writer = try Connection(path)
            let blocked = try Connection(path)
            try writer.execute("CREATE TABLE items (name TEXT)")
            var tries = [Int]()
            blocked.busyHandler { attempt in
                tries.append(attempt)
                return attempt < 2
            }

            try writer.execute("BEGIN EXCLUSIVE")
            XCTAssertThrowsError(try blocked.run("INSERT INTO items VALUES ('a')")) { error in
                guard case Result.error(_, let code) = error else {
                    return XCTFail("unexpected error: \(error)")
                }
                XCTAssertEqual(SQLITE_BUSY, code)
            }
            try writer.execute("COMMIT")

            XCTAssertEqual([0, 1, 2], tries)
        }
    }

    func test_busyHandler_withNil_removesTheHandler() throws {
        try withTemporaryDatabase { path in
            let writer = try Connection(path)
            let blocked = try Connection(path)
            try writer.execute("CREATE TABLE items (name TEXT)")
            var calls = 0
            blocked.busyHandler { _ in
                calls += 1
                return false
            }
            blocked.busyHandler(nil)

            try writer.execute("BEGIN EXCLUSIVE")
            XCTAssertThrowsError(try blocked.run("INSERT INTO items VALUES ('a')"))
            try writer.execute("COMMIT")

            XCTAssertEqual(0, calls)
        }
    }

    func test_trace_withNil_stopsTracing() throws {
        var traced = [String]()
        db.trace { traced.append($0) }
        try db.run("INSERT INTO items VALUES ('a')")

        db.trace(nil)
        try db.run("INSERT INTO items VALUES ('b')")

        XCTAssertEqual(["INSERT INTO items VALUES ('a')"], traced)
    }

    func test_updateHook_withNil_removesTheHook() throws {
        var tables = [String]()
        db.updateHook { _, _, table, _ in tables.append(table) }
        try db.run("INSERT INTO items VALUES ('a')")

        db.updateHook(nil)
        try db.run("INSERT INTO items VALUES ('b')")

        XCTAssertEqual(["items"], tables)
    }

    func test_commitHook_withNil_removesTheHook() throws {
        var commits = 0
        db.commitHook { commits += 1 }
        try db.run("INSERT INTO items VALUES ('a')")

        db.commitHook(nil)
        try db.run("INSERT INTO items VALUES ('b')")

        XCTAssertEqual(1, commits)
    }

    func test_rollbackHook_withNil_removesTheHook() throws {
        var rollbacks = 0
        db.rollbackHook { rollbacks += 1 }
        try db.execute("BEGIN; INSERT INTO items VALUES ('a'); ROLLBACK")

        db.rollbackHook(nil)
        try db.execute("BEGIN; INSERT INTO items VALUES ('b'); ROLLBACK")

        XCTAssertEqual(1, rollbacks)
    }
}

class ConnectionFunctionValueTests: XCTestCase {
    var db: Connection!

    override func setUpWithError() throws {
        try super.setUpWithError()
        db = try Connection()
    }

    func test_createFunction_receivesBlobAndDoubleArguments() throws {
        db.createFunction("describe", argumentCount: 1) { arguments in
            switch arguments[0] {
            case let blob as Blob:
                return "blob of \(blob.bytes.count): \(blob.toHex())"
            case let double as Double:
                return "double \(double)"
            default:
                return "something else"
            }
        }

        XCTAssertEqual("blob of 3: 0102ff", try db.scalar("SELECT describe(x'0102ff')") as? String)
        XCTAssertEqual("double 1.5", try db.scalar("SELECT describe(1.5)") as? String)
        XCTAssertEqual("something else", try db.scalar("SELECT describe(1)") as? String)
    }

    func test_createFunction_returnsADouble() throws {
        db.createFunction("half", argumentCount: 1) { arguments in
            (arguments[0] as? Double).map { $0 / 2 }
        }

        XCTAssertEqual(0.75, try db.scalar("SELECT half(1.5)") as? Double)
        XCTAssertNil(try db.scalar("SELECT half('text')"))
    }

    func test_createFunction_returnsABlob() throws {
        db.createFunction("three_bytes", argumentCount: 0) { _ in
            Blob(bytes: [1, 2, 3])
        }

        // Only the type and the length are read back: the result is handed to SQLite without a copy.
        XCTAssertEqual("blob", try db.scalar("SELECT typeof(three_bytes())") as? String)
        XCTAssertEqual(3, try db.scalar("SELECT length(three_bytes())") as? Int64)
    }
}

// https://github.com/stephencelis/SQLite.swift/issues/1071
#if !(os(Linux) || os(Android))

class ConnectionAggregationArgumentTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        try insertUser("Alice", age: 30)
        try insertUser("Bob", age: 25)
    }

    func test_createAggregation_withArgumentCount_registersThatArityOnly() throws {
        let step = { (bindings: [Binding?], state: UnsafeMutablePointer<Int64>) in
            if let value = bindings[0] as? Int64 {
                state.pointee += value
            }
        }
        let final = { (state: UnsafeMutablePointer<Int64>) -> Binding? in
            let total = state.pointee
            UnsafeMutableBufferPointer(start: state, count: 1).deallocate()
            return total
        }
        db.createAggregation("total_of", argumentCount: 1, deterministic: true, step: step, final: final) {
            let buffer = UnsafeMutableBufferPointer<Int64>.allocate(capacity: 1)
            buffer[0] = 0
            return buffer.baseAddress!
        }

        XCTAssertEqual(55, try db.scalar("SELECT total_of(age) FROM users") as? Int64)
        XCTAssertThrowsError(try db.scalar("SELECT total_of(age, age) FROM users")) { error in
            XCTAssertTrue("\(error)".contains("wrong number of arguments to function total_of()"), "\(error)")
        }
    }
}

#endif

class ConnectionPragmaSetterTests: XCTestCase {
    func test_userVersion_setToNil_resetsTheVersionToZero() throws {
        let db = try Connection()
        db.userVersion = 7
        XCTAssertEqual(7, db.userVersion)

        db.userVersion = nil

        XCTAssertEqual(0, db.userVersion)
    }

    func test_sqliteVersion_isZeroWhenTheVersionCannotBeParsed() throws {
        let db = try Connection()
        XCTAssertGreaterThan(db.sqliteVersion, SQLiteVersion(major: 3, minor: 0))

        // Releases before 3.9.0 could have four components, such as 3.8.10.2.
        db.createFunction("sqlite_version", argumentCount: 0) { _ in "3.8.10.2" }

        XCTAssertEqual(SQLiteVersion(major: 0, minor: 0), db.sqliteVersion)
    }

    func test_journalMode_setter_changesTheModeOfAFileDatabase() throws {
        try withTemporaryDatabase { path in
            let db = try Connection(path)

            db.journalMode = .truncate
            XCTAssertEqual(.truncate, db.journalMode)

            db.journalMode = .persist
            XCTAssertEqual(.persist, db.journalMode)
        }
    }

    func test_walCheckpoint_withSchema_checkpointsThatDatabase() throws {
        try withTemporaryDatabase { path in
            let db = try Connection(path, journalMode: .wal)
            try db.execute("CREATE TABLE items (name TEXT); INSERT INTO items VALUES ('a')")

            let result = try db.walCheckpoint(mode: .full, schema: "main")

            XCTAssertFalse(result.busy)
            XCTAssertGreaterThan(result.log, 0)
            XCTAssertEqual(result.log, result.checkpointed)
        }
    }
}
