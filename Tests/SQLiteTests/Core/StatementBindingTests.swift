import XCTest
@testable import SQLite

class StatementBindingTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.execute("CREATE TABLE items (name TEXT, payload BLOB, flag INTEGER)")
    }

    func test_bind_blob_storesItsBytes() throws {
        try db.run("INSERT INTO items (payload) VALUES (?)", Blob(bytes: [1, 2, 255]))

        XCTAssertEqual(Blob(bytes: [1, 2, 255]), try db.scalar("SELECT payload FROM items") as? Blob)
    }

    func test_bind_bool_storesAnInteger() throws {
        try db.run("INSERT INTO items (flag) VALUES (?), (?)", true, false)

        let flags = try db.prepare("SELECT flag FROM items ORDER BY rowid").map { $0[0] as? Int64 }
        XCTAssertEqual([1, 0], flags)
    }

    func test_run_withVariadicBindings_bindsThemBeforeRunning() throws {
        let statement = try db.prepare("INSERT INTO items (name, flag) VALUES (?, ?)")

        try statement.run("first", 1)
        try statement.run("second", 2)

        let names = try db.prepare("SELECT name FROM items ORDER BY flag").map { $0[0] as? String }
        XCTAssertEqual(["first", "second"], names)
    }

    func test_description_isTheSQLOfTheStatement() throws {
        let statement = try db.prepare("SELECT name FROM items WHERE flag = ?")

        XCTAssertEqual("SELECT name FROM items WHERE flag = ?", statement.description)
    }

    func test_cursor_readsAnIntegerColumnAsBool() throws {
        let statement = try db.prepare("SELECT 1, 0")
        XCTAssertTrue(try statement.step())

        XCTAssertTrue(statement.row[0] as Bool)
        XCTAssertFalse(statement.row[1] as Bool)
    }

    func test_array_init_collectsTheRowsOfAFailableIterator() throws {
        try db.run("INSERT INTO items (name) VALUES ('a'), ('b')")

        let rows = try Array(db.prepareRowIterator("SELECT name FROM items ORDER BY name"))

        XCTAssertEqual(["a", "b"], rows.map { $0[SQLite.Expression<String>("name")] })
    }

    func test_array_init_rethrowsTheErrorOfAFailableIterator() throws {
        try db.run("INSERT INTO items (name) VALUES ('a'), ('b')")
        // abs() overflows for the second row only, so the failure happens while stepping.
        let iterator = try db.prepareRowIterator(
            "SELECT abs(-9223372036854775807 - (name = 'b')) FROM items ORDER BY name"
        )

        XCTAssertThrowsError(try Array(iterator)) { error in
            XCTAssertTrue("\(error)".contains("integer overflow"), "\(error)")
        }
    }
}
