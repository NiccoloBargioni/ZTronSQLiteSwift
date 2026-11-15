import XCTest
@testable import SQLite

class QueryVariadicTests: XCTestCase {
    let users = Table("users")
    let email = SQLite.Expression<String>("email")
    let age = SQLite.Expression<Int?>("age")

    func test_insertMany_withOnConflictAndVariadicRows_compilesInsertManyOrOnConflictExpression() {
        assertSQL(
            """
            INSERT OR IGNORE INTO \"users\" (\"email\", \"age\") VALUES ('alice@example.com', 30),
             ('geoff@example.com', 32)
            """.replacingOccurrences(of: "\n", with: ""),
            users.insertMany(or: .ignore,
                             [email <- "alice@example.com", age <- 30],
                             [email <- "geoff@example.com", age <- 32])
        )
    }

    func test_upsert_withVariadicValuesAndSetters_compilesOnConflictDoUpdateExpression() {
        assertSQL(
            """
            INSERT INTO \"users\" (\"email\", \"age\") VALUES ('alice@example.com', 30) ON CONFLICT (\"email\")
             DO UPDATE SET \"age\" = 42
            """.replacingOccurrences(of: "\n", with: ""),
            users.upsert(email <- "alice@example.com", age <- 30, onConflictOf: email, set: [age <- 42])
        )
    }

    func test_tableName_whenQualified_includesTheDatabase() {
        assertSQL("\"table\"", table.tableName(qualified: true))
        assertSQL("\"main\".\"table\"", qualifiedTable.tableName(qualified: true))
        assertSQL("\"table\"", qualifiedTable.tableName(qualified: false))
        assertSQL("\"alias\"", qualifiedTable.alias("alias").tableName(qualified: false))
    }
}

class QueryScalarIntegrationTests: SQLiteTestCase {
    private let email = SQLite.Expression<String>("email")
    private let age = SQLite.Expression<Int?>("age")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        try insertUser("alice", age: 30)
        try insertUser("betsy")
    }

    func test_scalar_withOptionalSelect_returnsTheValueOrNil() throws {
        let oldest = Select<Int?>("SELECT max(age) FROM users WHERE email LIKE ?", ["alice%"])
        let nobody = Select<Int?>("SELECT max(age) FROM users WHERE email LIKE ?", ["nobody%"])

        XCTAssertEqual(30, try db.scalar(oldest))
        XCTAssertNil(try db.scalar(nobody))
    }

    func test_prepareRowIterator_withStatementAndBindingsArray_bindsThem() throws {
        let iterator = try db.prepareRowIterator("SELECT email FROM users WHERE age IS ? OR email = ?",
                                                 bindings: [30, "betsy@example.com"])

        let emails = try iterator.map { $0[email] }

        XCTAssertEqual(["alice@example.com", "betsy@example.com"], emails)
    }

    func test_prepare_withStarOfATableSpelledUnlikeTheQuery_throwsNoSuchTable() {
        // SQLite matches identifiers without regard to case; the column lookup of a row does not.
        let query = users.select(Table("USERS")[*])

        XCTAssertThrowsError(try db.prepareRowIterator(query)) { error in
            guard case QueryError.noSuchTable(let name) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("\"USERS\"", name)
        }
    }

    func test_row_hasValue_isFalseForNullAndUnknownColumns() throws {
        let row = try XCTUnwrap(try db.pluck(users.filter(email == "betsy@example.com")))

        XCTAssertTrue(row.hasValue(for: "email"))
        XCTAssertFalse(row.hasValue(for: "age"))
        XCTAssertFalse(row.hasValue(for: "height"))
    }
}
