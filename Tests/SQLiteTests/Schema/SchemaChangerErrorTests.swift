import XCTest
@testable import SQLite

class SchemaChangerErrorTests: SQLiteTestCase {
    var schemaChanger: SchemaChanger!

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        schemaChanger = SchemaChanger(connection: db)
    }

    private func columnNames() throws -> [String] {
        try db.schema.columnDefinitions(table: "users").map(\.name)
    }

    func test_errorDescription_describesBothKindsOfError() {
        let violation = ForeignKeyError(from: "children", rowId: 3, to: "parents")

        XCTAssertEqual("Foreign key errors: [children [3] => parents]",
                       SchemaChanger.Error.foreignKeyError([violation]).errorDescription)
        XCTAssertEqual("Invalid column definition: no type",
                       SchemaChanger.Error.invalidColumnDefinition("no type").errorDescription)
    }

    func test_description_namesTheConnection() {
        XCTAssertEqual("SQLiteSchemaChanger: \(db.description)", schemaChanger.description)
    }

    func test_alter_addingAColumnWithATimeDefault_throws() throws {
        for value in [LiteralValue.CURRENT_TIME, .CURRENT_DATE, .CURRENT_TIMESTAMP] {
            let column = ColumnDefinition(name: "stamp", type: .TEXT, defaultValue: value)

            XCTAssertThrowsError(try schemaChanger.alter(table: "users") { $0.add(column: column) }) { error in
                guard case SchemaChanger.Error.invalidColumnDefinition(let message) = error else {
                    return XCTFail("unexpected error: \(error)")
                }
                XCTAssertEqual("Invalid default value", message)
            }
        }
        XCTAssertFalse(try columnNames().contains("stamp"))
    }

    func test_alter_addingANotNullColumnWithoutADefault_throws() throws {
        let column = ColumnDefinition(name: "nickname", type: .TEXT, nullable: false)

        XCTAssertThrowsError(try schemaChanger.alter(table: "users") { $0.add(column: column) }) { error in
            guard case SchemaChanger.Error.invalidColumnDefinition(let message) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("NOT NULL columns must have a default value other than NULL", message)
        }
        XCTAssertFalse(try columnNames().contains("nickname"))
    }

    func test_alter_addingANotNullColumnWithADefault_addsIt() throws {
        let column = ColumnDefinition(name: "nickname", type: .TEXT, nullable: false,
                                      defaultValue: .stringLiteral("nobody"))

        try schemaChanger.alter(table: "users") { $0.add(column: column) }

        XCTAssertTrue(try columnNames().contains("nickname"))
    }

    func test_alter_whenTheDatabaseViolatesAForeignKey_throwsAndLeavesTheTableAlone() throws {
        db.foreignKeys = false
        try db.execute("""
            CREATE TABLE parents (id INTEGER PRIMARY KEY);
            CREATE TABLE children (id INTEGER PRIMARY KEY, parent_id INTEGER REFERENCES parents(id));
            INSERT INTO children VALUES (5, 99);
            """)
        // RENAME COLUMN was introduced in 3.25.0: an older version rebuilds the table instead, and
        // checks the foreign keys of the whole database before it commits.
        let legacy = SchemaChanger(connection: db, version: .init(major: 3, minor: 24))

        XCTAssertThrowsError(try legacy.alter(table: "users") { $0.rename(column: "age", to: "years") }) { error in
            guard case SchemaChanger.Error.foreignKeyError(let violations) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual(["children [5] => parents"], violations.map(\.description))
        }
        XCTAssertTrue(try columnNames().contains("age"))
        XCTAssertFalse(try columnNames().contains("years"))
        XCTAssertEqual(1, try db.scalar("SELECT count(*) FROM sqlite_master WHERE name = 'users'") as? Int64)
    }
}

class SchemaDescriptionTests: XCTestCase {
    func test_affinity_description_isItsKeyword() {
        XCTAssertEqual(["INTEGER", "NUMERIC", "REAL", "TEXT", "BLOB"],
                       ColumnDefinition.Affinity.allCases.map(\.description))
        XCTAssertEqual("the type is TEXT", "the type is \(ColumnDefinition.Affinity.TEXT)")
    }

    func test_foreignKeyError_description_namesBothTablesAndTheRow() {
        XCTAssertEqual("children [3] => parents",
                       ForeignKeyError(from: "children", rowId: 3, to: "parents").description)
    }

    func test_foreignKey_toSQL_withActions_addsOnUpdateAndOnDelete() {
        let foreignKey = ColumnDefinition.ForeignKey(toTable: "users", toColumn: "id",
                                                     onUpdate: "CASCADE", onDelete: "SET NULL")

        XCTAssertEqual("REFERENCES \"users\" (\"id\") ON UPDATE CASCADE ON DELETE SET NULL", foreignKey.toSQL())
        XCTAssertEqual(
            "\"manager_id\" INTEGER REFERENCES \"users\" (\"id\") ON UPDATE CASCADE ON DELETE SET NULL",
            ColumnDefinition(name: "manager_id", type: .INTEGER, references: foreignKey).toSQL()
        )
    }

    func test_index_renameTable_fromATemporaryName_removesThePrefix() {
        let index = IndexDefinition(table: "tmp_users", name: "tmp_users_email_idx", unique: true, columns: ["email"])

        let renamed = index.renameTable(to: "users")

        XCTAssertEqual("users", renamed.table)
        XCTAssertEqual("users_email_idx", renamed.name)
        XCTAssertTrue(renamed.unique)
        XCTAssertEqual(["email"], renamed.columns)
    }

    func test_index_renameTable_betweenOrdinaryNames_keepsTheName() {
        let index = IndexDefinition(table: "users", name: "users_email_idx", columns: ["email"])

        let renamed = index.renameTable(to: "people")

        XCTAssertEqual("people", renamed.table)
        XCTAssertEqual("users_email_idx", renamed.name)
    }
}

class ForeignKeyCheckTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        db.foreignKeys = false
        try db.execute("""
            CREATE TABLE parents (id INTEGER PRIMARY KEY);
            CREATE TABLE children (id INTEGER PRIMARY KEY, parent_id INTEGER REFERENCES parents(id));
            INSERT INTO parents VALUES (1);
            INSERT INTO children VALUES (4, 1);
            INSERT INTO children VALUES (5, 99);
            """)
    }

    func test_foreignKeyCheck_reportsTheRowsThatViolateAForeignKey() throws {
        let violations = try db.foreignKeyCheck()

        XCTAssertEqual(["children [5] => parents"], violations.map(\.description))
        XCTAssertEqual("children", violations.first?.from)
        XCTAssertEqual(5, violations.first?.rowId)
        XCTAssertEqual("parents", violations.first?.to)
    }

    func test_foreignKeyCheck_withTable_checksThatTableOnly() throws {
        XCTAssertEqual(["children [5] => parents"], try db.foreignKeyCheck(table: "children").map(\.description))
        XCTAssertEqual([], try db.foreignKeyCheck(table: "parents").map(\.description))
    }
}

class SchemaReaderLegacyTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        // `sqlite_schema` was introduced in 3.33.0. Reporting an older version makes the reader
        // use the names every version understands.
        db.createFunction("sqlite_version", argumentCount: 0) { _ in "3.32.3" }
    }

    func test_objectDefinitions_onAnOlderSQLite_readsTheLegacyMasterTable() throws {
        XCTAssertEqual(SQLiteVersion(major: 3, minor: 32, point: 3), db.sqliteVersion)

        let tables = try db.schema.objectDefinitions(type: .table)

        XCTAssertEqual(["users"], tables.map(\.name))
        assertSQL("SELECT * FROM \"sqlite_master\" WHERE (\"type\" = 'table')")
    }

    func test_objectDefinitions_onAnOlderSQLite_readsTheLegacyTemporaryMasterTable() throws {
        try db.execute("CREATE TEMPORARY TABLE scratch (value INTEGER)")

        let tables = try db.schema.objectDefinitions(type: .table, temp: true)

        XCTAssertEqual(["scratch"], tables.map(\.name))
        assertSQL("SELECT * FROM \"sqlite_temp_master\" WHERE (\"type\" = 'table')")
    }
}
