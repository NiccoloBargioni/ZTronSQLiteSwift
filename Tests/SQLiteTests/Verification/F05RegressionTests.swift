import XCTest
@testable import SQLite

/// Regression pins for F05: a read with bound values finds the column selected with its template
/// and values, which compare byte for byte. When its values match no selected column, it falls
/// back to the only column with its template, and is ambiguous when several columns have it. A
/// column selected under its table's name, as in a joined query, is found the same way.
///
/// Everything else is as upstream: a read without bound values finds its column by template,
/// errors name columns by template, adding values only where several columns share a template,
/// and the decoder lists the selected columns by template.
final class F05RegressionTests: SQLiteTestCase {

    private let age = SQLite.Expression<Int?>("age")
    private let email = SQLite.Expression<String>("email")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
    }

    func test_readWithOtherValues_whenOneColumnHasTheTemplate_readsThatColumn() throws {
        try insertUser("alice", age: 10)
        let row = try XCTUnwrap(try db.pluck(users.select(caseWhen(age < 13, then: 1).else(0).sum)))
        XCTAssertEqual(1, try row.get(caseWhen(age < 99, then: 1).else(0).sum))
    }

    func test_readWithOtherValues_whenSeveralColumnsHaveTheTemplate_isAmbiguous() throws {
        try insertUser("alice", age: 10)
        let children = caseWhen(age < 13, then: 1).else(0).sum
        let minors = caseWhen(age < 18, then: 1).else(0).sum
        let row = try XCTUnwrap(try db.pluck(users.select(children, minors)))
        XCTAssertThrowsError(try row.get(caseWhen(age < 99, then: 1).else(0).sum)) { error in
            guard case let QueryError.ambiguousColumn(_, similar) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual(["sum(CASE WHEN (\"age\" < ?) THEN ? ELSE ? END) /* 13, 1, 0 */",
                            "sum(CASE WHEN (\"age\" < ?) THEN ? ELSE ? END) /* 18, 1, 0 */"], similar)
        }
    }

    func test_noSuchColumn_namesColumnsByTemplate_asUpstreamDoes() throws {
        try insertUser("alice", age: 10)
        let row = try XCTUnwrap(try db.pluck(users.select(email, caseWhen(age < 13, then: 1).else(0).sum)))
        for missing in [SQLite.Expression<Int?>("missing"), SQLite.Expression<Int?>("missing + ?", [1])] {
            XCTAssertThrowsError(try row.get(missing)) { error in
                guard case let QueryError.noSuchColumn(_, columns) = error else { return XCTFail("threw \(error)") }
                XCTAssertEqual(["\"email\"", "sum(CASE WHEN (\"age\" < ?) THEN ? ELSE ? END)"], columns)
            }
        }
    }

    func test_readWithoutValues_isNotMatchedByTheValuesOfAColumn() throws {
        try insertUser("alice", age: 20)
        // The values of `age * 1.5` end in `.5`, but a read of `5` names no column.
        let row = try XCTUnwrap(try db.pluck(users.select(SQLite.Expression<Double?>("age * ?", [1.5]),
                                                          SQLite.Expression<Double?>("age + ?", [2.5]))))
        XCTAssertThrowsError(try row.get(SQLite.Expression<Double?>(literal: "5"))) { error in
            guard case let QueryError.noSuchColumn(_, columns) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual(["age * ?", "age + ?"], columns)
        }
    }

    func test_decoder_listsColumnsByTemplate_asUpstreamDoes() throws {
        try insertUser("alice", age: 10)
        let row = try XCTUnwrap(try db.pluck(users.select(email, age + 1)))
        XCTAssertEqual(["\"email\"", "(\"age\" + ?)"], try (row.decode() as SelectedKeys).keys)
    }

    func test_valuesThatDifferOnlyInUnicodeNormalization_readTheirOwnColumn() throws {
        try insertUser("Jos\u{E9}")
        let composed = email == "Jos\u{E9}@example.com", decomposed = email == "Jose\u{301}@example.com"
        for columns in [[composed, decomposed], [decomposed, composed]] {
            let row = try XCTUnwrap(try db.pluck(users.select(columns)))
            // SQLite compares the bytes: SELECT email = 'José@example.com' with each spelling of é.
            XCTAssertEqual(true, try row.get(composed))
            XCTAssertEqual(false, try row.get(decomposed))
        }
    }

    func test_readOfAColumnSelectedUnderItsTableName_findsItByTemplateAndValues() throws {
        try insertUser("alice", age: 10)
        let plusOne = SQLite.Expression<Int?>("age + ?", [1]), plusTwo = SQLite.Expression<Int?>("age + ?", [2])
        let row = try XCTUnwrap(try db.pluck(users.select(users[plusOne], users[plusTwo])))
        XCTAssertEqual(11, try row.get(plusOne))
        XCTAssertEqual(12, try row.get(plusTwo))
        XCTAssertThrowsError(try row.get(SQLite.Expression<Int?>("age + ?", [3]))) { error in
            guard case let QueryError.ambiguousColumn(_, similar) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual(["\"users\".age + ? /* 1 */", "\"users\".age + ? /* 2 */"], similar)
        }
    }

    func test_readWithOtherValues_ofTheOnlyColumnSelectedUnderItsTableName_readsThatColumn() throws {
        try insertUser("alice", age: 10)
        let row = try XCTUnwrap(try db.pluck(users.select(users[SQLite.Expression<Int?>("age + ?", [1])])))
        XCTAssertEqual(11, try row.get(SQLite.Expression<Int?>("age + ?", [5])))
    }

    func test_readOfColumnsSelectedUnderTwoTablesNames_findsItsValues_orNamesTheTemplates() throws {
        try insertUser("alice", age: 10)
        try insertUser("betty", age: 40)
        try db.run("UPDATE users SET manager_id = 2 WHERE id = 1")
        let managers = users.alias("managers")
        let query = users.join(managers, on: managers[SQLite.Expression<Int64>("id")] == users[SQLite.Expression<Int64?>("manager_id")])
        let row = try XCTUnwrap(try db.pluck(query.select(users[SQLite.Expression<Int?>("age + ?", [1])],
                                                          managers[SQLite.Expression<Int?>("age + ?", [2])])))
        XCTAssertEqual(11, try row.get(SQLite.Expression<Int?>("age + ?", [1])))
        XCTAssertEqual(42, try row.get(SQLite.Expression<Int?>("age + ?", [2])))
        // Two templates match and neither has these values: the error names the templates, as upstream's does.
        XCTAssertThrowsError(try row.get(SQLite.Expression<Int?>("age + ?", [3]))) { error in
            guard case let QueryError.ambiguousColumn(_, similar) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual(["\"managers\".age + ?", "\"users\".age + ?"], similar)
        }
    }

    func test_ambiguityBetweenTemplates_isReportedAsUpstreamReportsIt() throws {
        try insertUser("alice", age: 10)
        try insertUser("betty", age: 40)
        try db.run("UPDATE users SET manager_id = 2 WHERE id = 1")
        let managers = users.alias("managers")
        let query = users.join(managers, on: managers[SQLite.Expression<Int64>("id")] == users[SQLite.Expression<Int64?>("manager_id")])
        let row = try XCTUnwrap(try db.pluck(query.select(users[SQLite.Expression<Int?>("age + ?", [1])],
                                                          users[SQLite.Expression<Int?>("age + ?", [2])],
                                                          managers[SQLite.Expression<Int?>("age + ?", [3])])))
        XCTAssertThrowsError(try row.get(SQLite.Expression<Int?>("age + ?", [4]))) { error in
            guard case let QueryError.ambiguousColumn(_, similar) = error else { return XCTFail("threw \(error)") }
            XCTAssertEqual(["\"managers\".age + ?", "\"users\".age + ?"], similar)
        }
    }

    func test_boolValue_matchesTheIntegerSQLiteGets() throws {
        try insertUser("alice", age: 10)
        // Statement binds true as 1, so `age * ?` with true and with 1 is the same column.
        for columns in [[SQLite.Expression<Int?>("age * ?", [2]), SQLite.Expression<Int?>("age * ?", [true])],
                        [SQLite.Expression<Int?>("age * ?", [true]), SQLite.Expression<Int?>("age * ?", [2])]] {
            let row = try XCTUnwrap(try db.pluck(users.select(columns)))
            XCTAssertEqual(10, try row.get(SQLite.Expression<Int?>("age * ?", [Int64(1)])))
            XCTAssertEqual(10, try row.get(SQLite.Expression<Int?>("age * ?", [1])))
            XCTAssertEqual(20, try row.get(SQLite.Expression<Int?>("age * ?", [2])))
        }
    }
}

/// Decodes the keys the decoder lists for a row.
private struct SelectedKeys: Decodable {
    struct Key: CodingKey {
        let stringValue: String
        init?(stringValue: String) { self.stringValue = stringValue }
        var intValue: Int? { nil }
        init?(intValue: Int) { nil }
    }

    let keys: [String]

    init(from decoder: Decoder) throws {
        keys = try decoder.container(keyedBy: Key.self).allKeys.map(\.stringValue).sorted()
    }
}
