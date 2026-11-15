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

private let galleries = Table("GALLERY")
private let tools = Table("TOOL")
private let nameColumn = SQLite.Expression<String>("name")
private let tool = SQLite.Expression<String>("tool")
private let tab = SQLite.Expression<String>("tab")
private let position = SQLite.Expression<Int>("position")

class SchemaDynamicTests: XCTestCase {
    /// The definition of a single column, as `CREATE TABLE` renders it.
    private func columnDefinition(_ spec: ColumnSpec) -> String {
        let statement = table.create { t in t.column(spec) }
        return String(statement.dropFirst("CREATE TABLE \"table\" (".count).dropLast())
    }

    // MARK: - ColumnSpec

    func test_column_withSpec_compilesNameAndDatatype() {
        XCTAssertEqual("\"name\" TEXT", columnDefinition(ColumnSpec("name", datatype: "TEXT")))
        XCTAssertEqual("\"name\" varchar(30)", columnDefinition(ColumnSpec("name", datatype: "varchar(30)")))
        XCTAssertEqual("\"a \"\"b\"\"\" integer unsigned", columnDefinition(ColumnSpec("a \"b\"", datatype: "integer unsigned")))
    }

    func test_column_withSpec_compilesPrimaryKeyNullAndUnique() {
        XCTAssertEqual("\"id\" integer PRIMARY KEY", columnDefinition(ColumnSpec("id", datatype: "integer", primaryKey: .default)))
        XCTAssertEqual(
            "\"id\" integer PRIMARY KEY AUTOINCREMENT NOT NULL",
            columnDefinition(ColumnSpec("id", datatype: "integer", primaryKey: .autoincrement, null: false))
        )
        XCTAssertEqual("\"name\" TEXT NOT NULL", columnDefinition(ColumnSpec("name", datatype: "TEXT", null: false)))
        XCTAssertEqual("\"name\" TEXT UNIQUE", columnDefinition(ColumnSpec("name", datatype: "TEXT", unique: true)))
    }

    func test_column_withSpec_compilesCheckInParentheses() {
        XCTAssertEqual(
            "\"position\" INTEGER CHECK (\"position\" >= 0)",
            columnDefinition(ColumnSpec("position", datatype: "INTEGER", check: position >= 0))
        )
        XCTAssertEqual(
            "\"position\" INTEGER CHECK ((\"position\" >= 0) AND (\"position\" < 10))",
            columnDefinition(ColumnSpec("position", datatype: "INTEGER", check: position >= 0 && position < 10))
        )
        // a fragment that is not enclosed in parentheses gets them
        XCTAssertEqual(
            "\"position\" INTEGER CHECK (\"position\" >= 0)",
            columnDefinition(ColumnSpec("position", datatype: "INTEGER", check: SQLite.Expression<Bool>(literal: "\"position\" >= 0")))
        )
        XCTAssertEqual(
            "\"position\" INTEGER CHECK ((\"position\" >= 0) AND (\"position\" < 10))",
            columnDefinition(ColumnSpec("position", datatype: "INTEGER",
                                  check: SQLite.Expression<Bool>(literal: "(\"position\" >= 0) AND (\"position\" < 10)")))
        )
        XCTAssertEqual(
            "\"data\" text CHECK (JSON_VALID(\"data\") OR \"data\" IS NULL)",
            columnDefinition(ColumnSpec("data", datatype: "text",
                                  check: SQLite.Expression<Bool>(literal: "JSON_VALID(\"data\") OR \"data\" IS NULL")))
        )
    }

    func test_column_withSpec_leavesParenthesesInsideQuotesAlone() {
        for check in ["(\"name\" != ')')", "(\"na)me\" != 'it''s (')", "([na)me] != '')", "(`na)me` != '')"] {
            XCTAssertEqual(
                "\"name\" TEXT CHECK \(check)",
                columnDefinition(ColumnSpec("name", datatype: "TEXT", check: SQLite.Expression<Bool>(literal: check)))
            )
        }
        XCTAssertEqual(
            "\"name\" TEXT CHECK ((\"name\" != ')') OR (\"name\" != '('))",
            columnDefinition(ColumnSpec("name", datatype: "TEXT",
                                  check: SQLite.Expression<Bool>(literal: "(\"name\" != ')') OR (\"name\" != '(')")))
        )
    }

    func test_column_withSpec_compilesDefaultValue() {
        XCTAssertEqual("\"position\" INTEGER DEFAULT (0)", columnDefinition(ColumnSpec("position", datatype: "INTEGER", defaultValue: 0)))
        XCTAssertEqual("\"name\" TEXT DEFAULT ('it''s')", columnDefinition(ColumnSpec("name", datatype: "TEXT", defaultValue: "it's")))
        XCTAssertEqual(
            "\"created\" datetime DEFAULT (CURRENT_TIMESTAMP)",
            columnDefinition(ColumnSpec("created", datatype: "datetime", defaultValue: SQLite.Expression<Void>(literal: "CURRENT_TIMESTAMP")))
        )
    }

    func test_column_withSpec_compilesCollation() {
        XCTAssertEqual("\"name\" TEXT COLLATE NOCASE", columnDefinition(ColumnSpec("name", datatype: "TEXT", collate: .nocase)))
        XCTAssertEqual("\"name\" TEXT COLLATE \"ZTRON\"", columnDefinition(ColumnSpec("name", datatype: "TEXT", collate: .custom("ZTRON"))))
    }

    func test_column_withSpec_compilesGeneratedColumn() {
        XCTAssertEqual(
            "\"code\" TEXT GENERATED ALWAYS AS (upper(\"name\")) STORED",
            columnDefinition(ColumnSpec("code", datatype: "TEXT", generatedAs: nameColumn.uppercaseString, stored: true))
        )
        XCTAssertEqual(
            "\"next\" INTEGER GENERATED ALWAYS AS (\"position\" + 1) VIRTUAL",
            columnDefinition(ColumnSpec("next", datatype: "INTEGER", generatedAs: position + 1))
        )
        // `stored` means nothing for an ordinary column
        XCTAssertEqual("\"name\" TEXT", columnDefinition(ColumnSpec("name", datatype: "TEXT", stored: true)))
    }

    func test_column_withSpec_compilesReference() {
        let id = SQLite.Expression<Int64>("id")
        XCTAssertEqual(
            "\"rating\" REAL REFERENCES \"RATING\" (\"id\")",
            columnDefinition(ColumnSpec("rating", datatype: "REAL", references: ColumnReference(Table("RATING"), id)))
        )
        XCTAssertEqual(
            "\"rating\" REAL REFERENCES \"RATING\" (\"id\") ON UPDATE CASCADE ON DELETE SET NULL DEFERRABLE INITIALLY IMMEDIATE",
            columnDefinition(ColumnSpec("rating", datatype: "REAL", references: ColumnReference(
                Table("RATING"), id, update: .cascade, delete: .setNull, deferrable: .initiallyImmediate
            )))
        )
        XCTAssertEqual(
            "\"int64\" INTEGER REFERENCES \"table\" (\"int64\") DEFERRABLE INITIALLY DEFERRED",
            columnDefinition(ColumnSpec("int64", datatype: "INTEGER", references: ColumnReference(
                qualifiedTable, int64, deferrable: .initiallyDeferred
            )))
        )
    }

    func test_column_withSpec_compilesClausesInTheOrderOfTheTypedBuilder() {
        let code = SQLite.Expression<String>("code")
        XCTAssertEqual(
            "\"code\" varchar(8) PRIMARY KEY NOT NULL UNIQUE CHECK (\"code\" != '') DEFAULT ('x') " +
                "REFERENCES \"CODES\" (\"code\") ON UPDATE CASCADE ON DELETE RESTRICT DEFERRABLE INITIALLY DEFERRED " +
                "COLLATE NOCASE",
            columnDefinition(ColumnSpec(
                "code", datatype: "varchar(8)", primaryKey: .default, null: false, unique: true, check: code != "",
                defaultValue: "x", collate: .nocase,
                references: ColumnReference(Table("CODES"), code, update: .cascade, delete: .restrict, deferrable: .initiallyDeferred)
            ))
        )
        XCTAssertEqual(
            "\"code\" TEXT NOT NULL UNIQUE CHECK (\"code\" != '') GENERATED ALWAYS AS (upper(\"name\")) STORED COLLATE RTRIM",
            columnDefinition(ColumnSpec("code", datatype: "TEXT", null: false, unique: true, check: code != "", collate: .rtrim,
                                  generatedAs: nameColumn.uppercaseString, stored: true))
        )
        // the typed builder renders the same definition
        XCTAssertEqual(
            table.create { t in t.column(int64, unique: true, check: int64 > 0, defaultValue: 1) },
            table.create { t in
                t.column(ColumnSpec("int64", datatype: "INTEGER", null: false, unique: true, check: int64 > 0, defaultValue: 1))
            }
        )
    }

    // MARK: - CREATE TABLE

    func test_create_withStrict_compilesCreateTableExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"table\" (\"int64\" INTEGER NOT NULL) STRICT",
            table.create(strict: true) { t in t.column(int64) }
        )
        XCTAssertEqual(
            "CREATE TEMPORARY TABLE IF NOT EXISTS \"table\" (\"int64\" INTEGER NOT NULL) WITHOUT ROWID, STRICT",
            table.create(temporary: true, ifNotExists: true, withoutRowid: true, strict: true) { t in t.column(int64) }
        )
        XCTAssertEqual(
            "CREATE TABLE \"table\" (\"int64\" INTEGER NOT NULL) WITHOUT ROWID",
            table.create(withoutRowid: true, strict: false) { t in t.column(int64) }
        )
        XCTAssertEqual(
            table.create { t in t.column(int64) },
            table.create(strict: false) { t in t.column(int64) }
        )
    }

    func test_check_withName_compilesNamedCheckExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"table\" (CONSTRAINT \"gallery_position_gte_0\" CHECK (\"position\" >= 0))",
            table.create { t in t.check(position >= 0, name: "gallery_position_gte_0") }
        )
        XCTAssertEqual(
            "CREATE TABLE \"table\" (CONSTRAINT \"has \"\"name\"\"\" CHECK (length(\"name\") > 0))",
            table.create { t in t.check(SQLite.Expression<Bool>(literal: "length(\"name\") > 0"), name: "has \"name\"") }
        )
    }

    func test_unique_withName_compilesNamedUniqueExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"table\" (CONSTRAINT \"gallery_name_tool_uniq\" UNIQUE (\"name\", \"tool\"))",
            table.create { t in t.unique([nameColumn, tool], name: "gallery_name_tool_uniq") }
        )
    }

    func test_foreignKey_withDeferrable_compilesForeignKeyExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"table\" (FOREIGN KEY (\"tool\") REFERENCES \"TOOL\" (\"name\") DEFERRABLE INITIALLY DEFERRED)",
            table.create { t in t.foreignKey([tool], references: tools, [nameColumn], deferrable: .initiallyDeferred) }
        )
        XCTAssertEqual(
            "CREATE TABLE \"table\" (" +
                "FOREIGN KEY (\"tool\", \"tab\") REFERENCES \"TOOL\" (\"name\", \"tab\") " +
                "ON UPDATE NO ACTION ON DELETE CASCADE DEFERRABLE INITIALLY IMMEDIATE" +
            ")",
            table.create { t in
                t.foreignKey([tool, tab], references: tools, [nameColumn, tab], update: .noAction, delete: .cascade,
                             deferrable: .initiallyImmediate)
            }
        )
    }

    func test_foreignKey_withName_compilesNamedForeignKeyExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"table\" (" +
                "CONSTRAINT \"gallery_tool_fk\" FOREIGN KEY (\"tool\", \"tab\") REFERENCES \"TOOL\" (\"name\", \"tab\") " +
                "ON UPDATE CASCADE ON DELETE SET NULL" +
            ")",
            table.create { t in
                t.foreignKey([tool, tab], references: tools, [nameColumn, tab], update: .cascade, delete: .setNull,
                             deferrable: nil, name: "gallery_tool_fk")
            }
        )
    }

    func test_create_withDynamicDefinitions_compilesCreateTableExpression() {
        XCTAssertEqual(
            "CREATE TABLE \"new__GALLERY\" (" +
                "\"name\" TEXT NOT NULL, " +
                "\"position\" INT NOT NULL, " +
                "\"code\" TEXT GENERATED ALWAYS AS (upper(\"name\")) STORED, " +
                "CONSTRAINT \"gallery_position_gte_0\" CHECK (\"position\" >= 0), " +
                "PRIMARY KEY (\"name\", \"tool\"), " +
                "CONSTRAINT \"gallery_tool_fk\" FOREIGN KEY (\"tool\") REFERENCES \"TOOL\" (\"name\") " +
                "ON UPDATE CASCADE ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED" +
            ") STRICT",
            Table("new__GALLERY").create(strict: true) { t in
                t.column(ColumnSpec("name", datatype: "TEXT", null: false))
                t.column(ColumnSpec("position", datatype: "INT", null: false))
                t.column(ColumnSpec("code", datatype: "TEXT", generatedAs: nameColumn.uppercaseString, stored: true))
                t.check(position >= 0, name: "gallery_position_gte_0")
                t.primaryKey([nameColumn, tool])
                t.foreignKey([tool], references: tools, [nameColumn], update: .cascade, delete: .cascade,
                             deferrable: .initiallyDeferred, name: "gallery_tool_fk")
            }
        )
    }

    // MARK: - ALTER TABLE

    func test_addColumn_withSpec_compilesAlterTableExpression() {
        XCTAssertEqual(
            "ALTER TABLE \"GALLERY\" ADD COLUMN \"rating\" REAL REFERENCES \"RATING\" (\"id\") ON DELETE SET NULL DEFERRABLE INITIALLY DEFERRED",
            galleries.addColumn(ColumnSpec("rating", datatype: "REAL", references: ColumnReference(
                Table("RATING"), SQLite.Expression<Int64>("id"), delete: .setNull, deferrable: .initiallyDeferred
            )))
        )
        XCTAssertEqual(
            "ALTER TABLE \"main\".\"table\" ADD COLUMN \"int64\" INTEGER NOT NULL DEFAULT (1)",
            qualifiedTable.addColumn(ColumnSpec("int64", datatype: "INTEGER", null: false, defaultValue: 1))
        )
    }

    func test_renameColumn_compilesAlterTableRenameColumnExpression() {
        XCTAssertEqual(
            "ALTER TABLE \"GALLERY\" RENAME COLUMN \"position\" TO \"ordinal\"",
            galleries.renameColumn(position, to: SQLite.Expression<Int>("ordinal"))
        )
    }

    func test_dropColumn_compilesAlterTableDropColumnExpression() {
        XCTAssertEqual(
            "ALTER TABLE \"GALLERY\" DROP COLUMN \"assetsImageName\"",
            galleries.dropColumn(SQLite.Expression<String?>("assetsImageName"))
        )
    }

    // MARK: - Indexes

    func test_createIndex_withName_compilesCreateIndexExpression() {
        XCTAssertEqual(
            "CREATE UNIQUE INDEX \"gallery_tool_position_uniq\" ON \"GALLERY\" (\"tool\", \"position\" DESC) WHERE (\"position\" >= 0)",
            galleries.createIndex(named: "gallery_tool_position_uniq", on: [tool, position.desc], unique: true, where: position >= 0)
        )
        XCTAssertEqual(
            "CREATE INDEX \"gallery_name_idx\" ON \"GALLERY\" (lower(\"name\"))",
            galleries.createIndex(named: "gallery_name_idx", on: [nameColumn.lowercaseString])
        )
        XCTAssertEqual(
            "CREATE INDEX IF NOT EXISTS \"main\".\"table_int64_idx\" ON \"table\" (\"int64\")",
            qualifiedTable.createIndex(named: "table_int64_idx", on: [int64], ifNotExists: true)
        )
    }

    func test_dropIndex_withName_compilesDropIndexExpression() {
        XCTAssertEqual("DROP INDEX \"gallery_name_idx\"", galleries.dropIndex(named: "gallery_name_idx"))
        XCTAssertEqual(
            "DROP INDEX IF EXISTS \"gallery_tool_position_uniq\"",
            galleries.dropIndex(named: "gallery_tool_position_uniq", ifExists: true)
        )
        XCTAssertEqual("DROP INDEX \"main\".\"table_int64_idx\"", qualifiedTable.dropIndex(named: "table_int64_idx"))
    }

    // MARK: - INSERT … SELECT

    func test_insert_withColumnsAndQuery_compilesInsertExpression() {
        let insert = Table("new__GALLERY").insert(
            columns: [nameColumn, position],
            galleries.select(nameColumn, SQLite.Expression<Int>("coalesce(\"position\", ?)", [0]))
        )

        assertSQL(
            "INSERT INTO \"new__GALLERY\" (\"name\", \"position\") SELECT \"name\", coalesce(\"position\", 0) FROM \"GALLERY\"",
            insert
        )
        XCTAssertEqual(1, insert.bindings.count)
    }

    // MARK: - SQLiteFeature

    func test_isSupported_forGeneratedColumnsAndStrictTables_comparesTheVersion() {
        XCTAssertFalse(SQLiteFeature.generatedColumns.isSupported(by: SQLiteVersion(major: 3, minor: 30, point: 1)))
        XCTAssertTrue(SQLiteFeature.generatedColumns.isSupported(by: SQLiteVersion(major: 3, minor: 31)))
        XCTAssertFalse(SQLiteFeature.strictTables.isSupported(by: SQLiteVersion(major: 3, minor: 36)))
        XCTAssertTrue(SQLiteFeature.strictTables.isSupported(by: SQLiteVersion(major: 3, minor: 37)))
    }
}

class SchemaDynamicIntegrationTests: SQLiteTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()

        db.foreignKeys = true
        try db.run(tools.create { t in
            t.column(ColumnSpec("name", datatype: "varchar(30)", primaryKey: .default, null: false))
        })
    }

    private func columnNames(_ table: String) throws -> [String] {
        try db.prepare("PRAGMA table_info(\(table.quote()))").compactMap { $0[1] as? String }
    }

    private func assertFails<T>(_ message: String, _ block: @autoclosure () throws -> T,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try block(), file: file, line: line) { error in
            guard case let Result.error(actual, code) = error else {
                return XCTFail("unexpected error: \(error)", file: file, line: line)
            }
            XCTAssertEqual(SQLITE_CONSTRAINT, code, file: file, line: line)
            XCTAssertTrue(actual.hasPrefix(message), "\(actual) does not start with \(message)", file: file, line: line)
        }
    }

    func test_column_withSpec_createsColumnsThatEnforceTheirConstraints() throws {
        let toolOptional = SQLite.Expression<String?>("tool")
        try db.run(galleries.create { t in
            t.column(ColumnSpec("id", datatype: "integer", primaryKey: .autoincrement, null: false))
            t.column(ColumnSpec("name", datatype: "varchar(30)", null: false, unique: true, collate: .nocase))
            t.column(ColumnSpec("position", datatype: "integer", null: false, check: position >= 0, defaultValue: 7))
            t.column(ColumnSpec("created", datatype: "datetime", null: false,
                                defaultValue: SQLite.Expression<Void>(literal: "CURRENT_TIMESTAMP")))
            t.column(ColumnSpec("tool", datatype: "varchar(30)", references: ColumnReference(
                tools, nameColumn, update: .cascade, delete: .setNull, deferrable: .initiallyDeferred
            )))
        })
        try db.run(tools.insert(nameColumn <- "wrench"))

        XCTAssertEqual(1, try db.run(galleries.insert(nameColumn <- "Attic", toolOptional <- "wrench")))
        XCTAssertEqual(2, try db.run(galleries.insert(nameColumn <- "Cellar", position <- 3)))
        XCTAssertEqual(2, try db.scalar("SELECT seq FROM sqlite_sequence WHERE name = 'GALLERY'") as? Int64)
        XCTAssertEqual(7, try db.scalar(galleries.filter(nameColumn == "Attic").select(position)))
        XCTAssertNotNil(try db.scalar("SELECT created FROM \"GALLERY\" WHERE id = 1") as? String)

        assertFails("UNIQUE constraint failed: GALLERY.name", try db.run(galleries.insert(nameColumn <- "ATTIC")))
        assertFails("CHECK constraint failed", try db.run(galleries.insert(nameColumn <- "Roof", position <- -1)))
        assertFails("NOT NULL constraint failed: GALLERY.name", try db.run("INSERT INTO \"GALLERY\" (\"position\") VALUES (1)"))
        assertFails("FOREIGN KEY constraint failed", try db.run(galleries.insert(nameColumn <- "Roof", toolOptional <- "hammer")))

        try db.run(tools.update(nameColumn <- "spanner"))
        XCTAssertEqual("spanner", try db.scalar(galleries.filter(nameColumn == "Attic").select(toolOptional)))
        try db.run(tools.delete())
        XCTAssertNil(try db.scalar(galleries.filter(nameColumn == "Attic").select(toolOptional)))
    }

    func test_column_withGeneratedSpec_createsColumnsThatCanBeRead() throws {
        try XCTSkipUnless(db.supports(.generatedColumns))

        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER", null: false))
            t.column(ColumnSpec("code", datatype: "TEXT", generatedAs: nameColumn.uppercaseString, stored: true))
            t.column(ColumnSpec("next", datatype: "INTEGER", generatedAs: position + 1))
        })
        try db.run(galleries.insert(nameColumn <- "attic", position <- 4))

        let row = try XCTUnwrap(db.pluck(galleries))
        XCTAssertEqual("ATTIC", row[SQLite.Expression<String>("code")])
        XCTAssertEqual(5, row[SQLite.Expression<Int>("next")])
        // hidden is 3 for a stored and 2 for a virtual generated column
        XCTAssertEqual([0, 0, 3, 2], try db.prepare("PRAGMA table_xinfo(\"GALLERY\")").compactMap { $0[6] as? Int64 })
    }

    func test_foreignKey_withDeferrable_toleratesAViolationUntilCommit() throws {
        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("tool", datatype: "TEXT", null: false))
            t.foreignKey([tool], references: tools, [nameColumn], deferrable: .initiallyDeferred, name: "gallery_tool_fk")
        })

        // the referenced row arrives after the referencing one
        try db.transaction {
            try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench"))
            try db.run(tools.insert(nameColumn <- "wrench"))
        }
        XCTAssertEqual(1, try db.scalar(galleries.count))

        // a violation that is still there at commit fails the commit
        assertFails("FOREIGN KEY constraint failed", try db.transaction {
            try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "hammer"))
            XCTAssertEqual(2, try db.scalar(galleries.count))
        })
        XCTAssertEqual(1, try db.scalar(galleries.count))
    }

    func test_foreignKey_withoutDeferrable_failsAtTheStatement() throws {
        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("tool", datatype: "TEXT", null: false))
            t.foreignKey([tool], references: tools, [nameColumn], deferrable: nil, name: "gallery_tool_fk")
        })

        try db.transaction {
            assertFails("FOREIGN KEY constraint failed", try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench")))
            try db.run(tools.insert(nameColumn <- "wrench"))
        }
        XCTAssertEqual(0, try db.scalar(galleries.count))
    }

    func test_namedConstraints_areEnforcedAndKeepTheirNames() throws {
        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("tool", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER", null: false))
            t.check(position >= 0, name: "gallery_position_gte_0")
            t.unique([nameColumn, tool], name: "gallery_name_tool_uniq")
            t.foreignKey([tool], references: tools, [nameColumn], update: .cascade, deferrable: nil, name: "gallery_tool_fk")
        })
        try db.run(tools.insert(nameColumn <- "wrench"))
        try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench", position <- 0))

        assertFails("CHECK constraint failed: gallery_position_gte_0",
                    try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "wrench", position <- -1)))
        assertFails("UNIQUE constraint failed: GALLERY.name, GALLERY.tool",
                    try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench", position <- 1)))
        assertFails("FOREIGN KEY constraint failed",
                    try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "hammer", position <- 1)))
        try db.run(tools.update(nameColumn <- "spanner"))
        XCTAssertEqual("spanner", try db.scalar(galleries.select(tool)))

        let sql = try XCTUnwrap(db.scalar("SELECT sql FROM sqlite_master WHERE name = 'GALLERY'") as? String)
        for constraint in ["gallery_position_gte_0", "gallery_name_tool_uniq", "gallery_tool_fk"] {
            XCTAssertTrue(sql.contains("CONSTRAINT \"\(constraint)\""), sql)
        }
    }

    func test_create_withStrict_rejectsAValueOfTheWrongType() throws {
        try XCTSkipUnless(db.supports(.strictTables))

        try db.run(galleries.create(withoutRowid: true, strict: true) { t in
            t.column(ColumnSpec("name", datatype: "TEXT", primaryKey: .default, null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER"))
        })
        try db.run("INSERT INTO \"GALLERY\" (\"name\", \"position\") VALUES (?, ?)", "Attic", 1)

        assertFails("cannot store TEXT value in INTEGER column GALLERY.position",
                    try db.run("INSERT INTO \"GALLERY\" (\"name\", \"position\") VALUES (?, ?)", "Cellar", "low"))
        XCTAssertEqual(1, try db.scalar(galleries.count))
    }

    func test_addColumn_withSpec_addsTheColumn() throws {
        let rating = SQLite.Expression<Double>("rating")
        try db.run(galleries.create { t in t.column(ColumnSpec("name", datatype: "TEXT", null: false)) })
        try db.run(galleries.insert(nameColumn <- "Attic"))

        try db.run(galleries.addColumn(ColumnSpec("rating", datatype: "REAL", null: false, defaultValue: 2.5)))
        try db.run(galleries.addColumn(ColumnSpec("tool", datatype: "varchar(30)", references: ColumnReference(
            tools, nameColumn, delete: .setNull, deferrable: .initiallyDeferred
        ))))

        XCTAssertEqual(["name", "rating", "tool"], try columnNames("GALLERY"))
        XCTAssertEqual(2.5, try db.scalar(galleries.select(rating)))
        assertFails("FOREIGN KEY constraint failed", try db.run(galleries.update(tool <- "hammer")))
    }

    func test_renameColumn_andDropColumn_changeTheColumnsOfTheTable() throws {
        try XCTSkipUnless(db.supports(.renameColumn) && db.supports(.dropColumn))

        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER"))
            t.column(ColumnSpec("assetsImageName", datatype: "TEXT"))
        })

        try db.run(galleries.renameColumn(position, to: SQLite.Expression<Int>("ordinal")))
        XCTAssertEqual(["name", "ordinal", "assetsImageName"], try columnNames("GALLERY"))

        try db.run(galleries.dropColumn(SQLite.Expression<String?>("assetsImageName")))
        XCTAssertEqual(["name", "ordinal"], try columnNames("GALLERY"))
    }

    func test_createIndex_withCondition_rejectsADuplicateOnlyWhereTheConditionHolds() throws {
        let index = "gallery_tool_position_uniq"
        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("tool", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER", null: false))
        })
        try db.run(galleries.createIndex(named: index, on: [tool, position.desc], unique: true, where: position >= 0))
        XCTAssertEqual(1, try db.scalar("SELECT count(*) FROM sqlite_master WHERE type = 'index' AND name = ?", index) as? Int64)

        try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench", position <- 1))
        assertFails("UNIQUE constraint failed: GALLERY.tool, GALLERY.position",
                    try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "wrench", position <- 1)))
        try db.run(galleries.insert(nameColumn <- "Roof", tool <- "wrench", position <- -1))
        try db.run(galleries.insert(nameColumn <- "Yard", tool <- "wrench", position <- -1))

        try db.run(galleries.dropIndex(named: index))
        try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "wrench", position <- 1))
        try db.run(galleries.dropIndex(named: index, ifExists: true))
        XCTAssertThrowsError(try db.run(galleries.dropIndex(named: index)))
    }

    func test_insert_withColumnsAndQuery_copiesRows() throws {
        let positionOptional = SQLite.Expression<Int?>("position")
        let copies = Table("new__GALLERY")
        try db.run(galleries.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER"))
        })
        try db.run(copies.create { t in
            t.column(ColumnSpec("name", datatype: "TEXT", null: false))
            t.column(ColumnSpec("position", datatype: "INTEGER", null: false))
            t.column(ColumnSpec("tool", datatype: "TEXT", null: false, defaultValue: "none"))
        })
        try db.run(galleries.insert(nameColumn <- "Attic", positionOptional <- 4))
        try db.run(galleries.insert(nameColumn <- "Cellar", positionOptional <- nil))

        let copied = try db.run(copies.insert(
            columns: [nameColumn, position],
            galleries.select(nameColumn, SQLite.Expression<Int>("coalesce(\"position\", ?)", [0]))
        ))

        XCTAssertEqual(2, copied)
        XCTAssertEqual(
            ["Attic 4 none", "Cellar 0 none"],
            try db.prepare(copies.order(nameColumn)).map { "\($0[nameColumn]) \($0[position]) \($0[tool])" }
        )
    }
}
