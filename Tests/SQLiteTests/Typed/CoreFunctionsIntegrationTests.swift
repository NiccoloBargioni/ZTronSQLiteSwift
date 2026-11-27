import XCTest
@testable import SQLite

class CoreFunctionsIntegrationTests: SQLiteTestCase {
    let email = SQLite.Expression<String>("email")
    let age = SQLite.Expression<Int?>("age")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        try insertUser("alice", age: 7)
    }

    // MARK: - printf

    func test_printf_formatsColumnsAndValues() throws {
        let formatted = try db.scalar(users.select(printf("%s is %03d (%s)", email, age, "ok")))

        XCTAssertEqual("alice@example.com is 007 (ok)", formatted)
        assertSQL("SELECT ifnull(printf('%s is %03d (%s)', \"email\", \"age\", 'ok'), '') FROM \"users\"")
    }

    func test_printf_treatsFormatStringAsData() throws {
        let formatted = try db.scalar(users.select(printf("it's %d? '); DROP TABLE users; --", age)))

        XCTAssertEqual("it's 7? '); DROP TABLE users; --", formatted)
        XCTAssertEqual(1, try db.scalar(users.count))
    }

    func test_printf_canBeUsedInAFilter() throws {
        try insertUser("betty", age: 30)

        let padded = printf("%03d", age)
        let emails = try db.prepare(users.filter(padded == "030")).map { $0[email] }

        XCTAssertEqual(["betty@example.com"], emails)
    }

    // MARK: - format

    func test_format_formatsColumnsAndValues() throws {
        // https://sqlite.org/lang_corefunc.html#format
        // The format() function was added in SQLite 3.38.0 (2022-02-22).
        try XCTSkipUnless(db.sqliteVersion >= .init(major: 3, minor: 38))

        let formatted = try db.scalar(users.select(format("%s is %03d (%s)", email, age, "ok")))

        XCTAssertEqual("alice@example.com is 007 (ok)", formatted)
        assertSQL("SELECT ifnull(format('%s is %03d (%s)', \"email\", \"age\", 'ok'), '') FROM \"users\"")
    }
}
