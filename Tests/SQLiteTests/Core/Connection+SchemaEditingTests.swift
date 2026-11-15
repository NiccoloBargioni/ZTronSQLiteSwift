import XCTest
@testable import SQLite

class ConnectionSchemaEditingTests: SQLiteTestCase {
    private enum TestError: Error {
        case thrown
    }

    // MARK: - legacy_alter_table

    func test_legacyAlterTable_round_trip() {
        db.legacyAlterTable = true
        XCTAssertTrue(db.legacyAlterTable)
        db.legacyAlterTable = false
        XCTAssertFalse(db.legacyAlterTable)
        db.legacyAlterTable = true
        XCTAssertTrue(db.legacyAlterTable)
    }

    func test_legacyAlterTable_runs_expected_pragma() {
        db.legacyAlterTable = false
        assertSQL("PRAGMA legacy_alter_table = 0")
        db.legacyAlterTable = true
        assertSQL("PRAGMA legacy_alter_table = 1")
        _ = db.legacyAlterTable
        assertSQL("PRAGMA legacy_alter_table")
    }

    func test_legacyAlterTable_off_rename_rewrites_dependent_view() throws {
        try createTableWithDependentView()
        db.legacyAlterTable = false

        try db.run(Table("a").rename(Table("b")))

        XCTAssertEqual("CREATE VIEW v AS SELECT x FROM \"b\"", try sql(ofView: "v"))
        XCTAssertEqual(1, try db.scalar("SELECT count(*) FROM v") as? Int64)
    }

    func test_legacyAlterTable_on_rename_leaves_dependent_view_untouched() throws {
        try createTableWithDependentView()
        db.legacyAlterTable = true

        try db.run(Table("a").rename(Table("b")))

        XCTAssertEqual("CREATE VIEW v AS SELECT x FROM a", try sql(ofView: "v"))
        XCTAssertThrowsError(try db.scalar("SELECT count(*) FROM v"))
    }

    // MARK: - isInTransaction

    func test_isInTransaction_is_false_outside_a_transaction() {
        XCTAssertFalse(db.isInTransaction)
    }

    func test_isInTransaction_is_true_inside_a_transaction() throws {
        try db.transaction {
            XCTAssertTrue(db.isInTransaction)
        }
        XCTAssertFalse(db.isInTransaction)
    }

    func test_isInTransaction_is_true_inside_a_savepoint() throws {
        try db.savepoint("outer") {
            XCTAssertTrue(db.isInTransaction)
            try db.savepoint("inner") {
                XCTAssertTrue(db.isInTransaction)
            }
            XCTAssertTrue(db.isInTransaction)
        }
        XCTAssertFalse(db.isInTransaction)
    }

    func test_isInTransaction_is_false_after_a_block_that_threw() {
        XCTAssertThrowsError(try db.transaction {
            XCTAssertTrue(db.isInTransaction)
            throw TestError.thrown
        })
        XCTAssertFalse(db.isInTransaction)

        XCTAssertThrowsError(try db.savepoint {
            XCTAssertTrue(db.isInTransaction)
            throw TestError.thrown
        })
        XCTAssertFalse(db.isInTransaction)
    }

    func test_isInTransaction_stays_true_after_a_nested_savepoint_rolled_back() throws {
        try db.transaction {
            XCTAssertThrowsError(try db.savepoint {
                throw TestError.thrown
            })
            XCTAssertTrue(db.isInTransaction)
        }
        XCTAssertFalse(db.isInTransaction)
    }

    func test_isInTransaction_follows_statements_run_directly() throws {
        try db.execute("BEGIN")
        XCTAssertTrue(db.isInTransaction)
        try db.execute("ROLLBACK")
        XCTAssertFalse(db.isInTransaction)

        try db.run("SAVEPOINT direct")
        XCTAssertTrue(db.isInTransaction)
        try db.run("RELEASE direct")
        XCTAssertFalse(db.isInTransaction)
    }

    // MARK: - foreignKeyViolations

    func test_foreignKeyViolations_is_empty_without_violations() throws {
        try createForeignKeyTables()
        try db.run("INSERT INTO artists (id) VALUES (1)")
        try db.run("INSERT INTO labels (id) VALUES (2)")
        try db.run("INSERT INTO albums (id, artist_id, label_id) VALUES (7, 1, 2)")
        try db.run("INSERT INTO albums (id, artist_id, label_id) VALUES (8, NULL, NULL)")
        try db.run("INSERT INTO tracks (album, position, artist_id) VALUES ('seven', 1, 1)")

        XCTAssertEqual([], try db.foreignKeyViolations())
        XCTAssertEqual([], try db.foreignKeyViolations(table: "albums"))
    }

    func test_foreignKeyViolations_reports_row_id_and_index_of_second_foreign_key() throws {
        try createForeignKeyTables()
        try db.run("INSERT INTO artists (id) VALUES (1)")
        try db.run("INSERT INTO albums (id, artist_id, label_id) VALUES (7, 1, 99)")

        let artistKey = try foreignKeyIndex(of: "albums", from: "artist_id")
        let labelKey = try foreignKeyIndex(of: "albums", from: "label_id")
        XCTAssertNotEqual(artistKey, labelKey)

        XCTAssertEqual(
            [ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "labels", foreignKeyIndex: labelKey)],
            try db.foreignKeyViolations()
        )
    }

    func test_foreignKeyViolations_reports_one_violation_per_broken_foreign_key() throws {
        try createForeignKeyTables()
        try db.run("INSERT INTO albums (id, artist_id, label_id) VALUES (7, 98, 99)")

        let violations = try db.foreignKeyViolations()

        XCTAssertEqual(2, violations.count)
        XCTAssertEqual([7, 7], violations.map(\.rowId))
        XCTAssertEqual(["artists", "labels"], violations.map(\.referencedTable).sorted())
        XCTAssertEqual(
            [try foreignKeyIndex(of: "albums", from: "artist_id")],
            violations.filter { $0.referencedTable == "artists" }.map(\.foreignKeyIndex)
        )
        XCTAssertEqual(
            [try foreignKeyIndex(of: "albums", from: "label_id")],
            violations.filter { $0.referencedTable == "labels" }.map(\.foreignKeyIndex)
        )
    }

    func test_foreignKeyViolations_reports_without_rowid_table_that_foreignKeyCheck_misses() throws {
        try createForeignKeyTables()
        try db.run("INSERT INTO tracks (album, position, artist_id) VALUES ('seven', 1, 42)")

        XCTAssertEqual(
            [ForeignKeyViolation(table: "tracks", rowId: nil, referencedTable: "artists", foreignKeyIndex: 0)],
            try db.foreignKeyViolations()
        )
        XCTAssertTrue(try db.foreignKeyCheck().isEmpty)
    }

    func test_foreignKeyViolations_checks_only_the_given_table() throws {
        try createForeignKeyTables()
        try db.run("INSERT INTO albums (id, artist_id, label_id) VALUES (7, 98, NULL)")
        try db.run("INSERT INTO tracks (album, position, artist_id) VALUES ('seven', 1, 42)")

        XCTAssertEqual(2, try db.foreignKeyViolations().count)
        XCTAssertEqual(["tracks"], try db.foreignKeyViolations(table: "tracks").map(\.table))
        XCTAssertEqual(["albums"], try db.foreignKeyViolations(table: "albums").map(\.table))
    }

    func test_foreignKeyViolations_runs_expected_pragma() throws {
        try createForeignKeyTables()
        try db.execute("CREATE TABLE \"my \"\"GALLERY\"\"\" (id INTEGER PRIMARY KEY, artist_id INTEGER REFERENCES artists (id))")

        _ = try db.foreignKeyViolations()
        assertSQL("PRAGMA foreign_key_check")

        _ = try db.foreignKeyViolations(table: "albums")
        assertSQL("PRAGMA foreign_key_check(\"albums\")")

        _ = try db.foreignKeyViolations(table: "my \"GALLERY\"")
        assertSQL("PRAGMA foreign_key_check(\"my \"\"GALLERY\"\"\")")
    }

    func test_foreignKeyViolations_throws_for_unknown_table() throws {
        try createForeignKeyTables()

        XCTAssertThrowsError(try db.foreignKeyViolations(table: "missing")) { error in
            guard case Result.error(let message, _) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("no such table: missing", message)
        }
    }

    func test_foreignKeyViolation_description() {
        XCTAssertEqual(
            "albums [7] => labels (foreign key 1)",
            ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "labels", foreignKeyIndex: 1).description
        )
        XCTAssertEqual(
            "tracks [NULL] => artists (foreign key 0)",
            ForeignKeyViolation(table: "tracks", rowId: nil, referencedTable: "artists", foreignKeyIndex: 0).description
        )
    }

    func test_foreignKeyViolation_equality() {
        let violation = ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "labels", foreignKeyIndex: 1)

        XCTAssertEqual(violation, ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "labels", foreignKeyIndex: 1))
        XCTAssertNotEqual(violation, ForeignKeyViolation(table: "tracks", rowId: 7, referencedTable: "labels", foreignKeyIndex: 1))
        XCTAssertNotEqual(violation, ForeignKeyViolation(table: "albums", rowId: nil, referencedTable: "labels", foreignKeyIndex: 1))
        XCTAssertNotEqual(violation, ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "artists", foreignKeyIndex: 1))
        XCTAssertNotEqual(violation, ForeignKeyViolation(table: "albums", rowId: 7, referencedTable: "labels", foreignKeyIndex: 0))
    }

    // MARK: - isComplete

    func test_isComplete_is_true_for_a_terminated_statement() {
        XCTAssertTrue(Connection.isComplete("SELECT 1;"))
        XCTAssertTrue(Connection.isComplete("SELECT 1; SELECT 2;"))
        XCTAssertTrue(Connection.isComplete("SELECT 1;  \n-- trailing comment\n/* and another */ "))
    }

    func test_isComplete_is_false_without_the_final_semicolon() {
        XCTAssertFalse(Connection.isComplete("SELECT 1"))
        XCTAssertFalse(Connection.isComplete("SELECT 1; SELECT 2"))
        XCTAssertFalse(Connection.isComplete(""))
        XCTAssertFalse(Connection.isComplete("  \n"))
    }

    func test_isComplete_ignores_a_semicolon_inside_a_literal_identifier_or_comment() {
        XCTAssertFalse(Connection.isComplete("SELECT ';'"))
        XCTAssertFalse(Connection.isComplete("SELECT \"a;\""))
        XCTAssertFalse(Connection.isComplete("SELECT [a;]"))
        XCTAssertFalse(Connection.isComplete("SELECT `a;`"))
        XCTAssertFalse(Connection.isComplete("SELECT 1 -- ;"))
        XCTAssertFalse(Connection.isComplete("SELECT 1 /* ; */"))
        XCTAssertTrue(Connection.isComplete("SELECT ';';"))
    }

    func test_isComplete_is_true_for_a_trigger_only_after_its_end() {
        let header = "CREATE TRIGGER audit AFTER INSERT ON albums BEGIN"
        let body = " INSERT INTO log (album) VALUES (NEW.id);"

        XCTAssertFalse(Connection.isComplete(header))
        XCTAssertFalse(Connection.isComplete(header + body))
        XCTAssertFalse(Connection.isComplete(header + body + " DELETE FROM log WHERE album IS NULL;"))
        XCTAssertFalse(Connection.isComplete(header + body + " END"))
        XCTAssertTrue(Connection.isComplete(header + body + " END;"))
        XCTAssertTrue(Connection.isComplete("CREATE TEMP TRIGGER audit AFTER INSERT ON albums BEGIN" + body + " END;"))
    }

    // MARK: - Statement.parameterCount

    func test_parameterCount_is_zero_without_parameters() throws {
        XCTAssertEqual(0, try db.prepare("SELECT 1").parameterCount)
        XCTAssertEqual(0, try db.prepare("SELECT '?', \":name\"").parameterCount)
    }

    func test_parameterCount_counts_positional_parameters() throws {
        XCTAssertEqual(1, try db.prepare("SELECT ?").parameterCount)
        XCTAssertEqual(3, try db.prepare("SELECT ?, ?, ?").parameterCount)
    }

    func test_parameterCount_counts_named_parameters_once() throws {
        XCTAssertEqual(3, try db.prepare("SELECT :a, @b, $c").parameterCount)
        XCTAssertEqual(1, try db.prepare("SELECT :a, :a").parameterCount)
    }

    func test_parameterCount_is_the_largest_index_for_numbered_parameters() throws {
        XCTAssertEqual(5, try db.prepare("SELECT ?5").parameterCount)
        XCTAssertEqual(2, try db.prepare("SELECT ?1, ?2, ?1").parameterCount)
    }

    func test_parameterCount_is_unchanged_by_binding() throws {
        let statement = try db.prepare("SELECT ?, ?")
        XCTAssertEqual(2, statement.parameterCount)

        XCTAssertEqual(1, try statement.bind(1, 2).scalar() as? Int64)
        XCTAssertEqual(2, statement.parameterCount)
    }

    // MARK: - SQLiteVersion

    func test_sqliteVersion_init_defaults_point_to_zero() {
        let version = SQLiteVersion(major: 3, minor: 35)

        XCTAssertEqual(3, version.major)
        XCTAssertEqual(35, version.minor)
        XCTAssertEqual(0, version.point)
        XCTAssertEqual(version, SQLiteVersion(major: 3, minor: 35, point: 0))
        XCTAssertEqual("SQLite 3.35.5", SQLiteVersion(major: 3, minor: 35, point: 5).description)
    }

    func test_sqliteVersion_init_orders_by_major_then_minor_then_point() {
        XCTAssertTrue(SQLiteVersion(major: 3, minor: 35, point: 5) < SQLiteVersion(major: 3, minor: 36))
        XCTAssertTrue(SQLiteVersion(major: 3, minor: 35, point: 5) > SQLiteVersion(major: 3, minor: 35, point: 4))
        XCTAssertTrue(SQLiteVersion(major: 4, minor: 0) > SQLiteVersion(major: 3, minor: 99, point: 99))
    }

    func test_sqliteVersion_init_compares_with_connection_version() {
        let current = db.sqliteVersion

        XCTAssertEqual(current, SQLiteVersion(major: current.major, minor: current.minor, point: current.point))
        XCTAssertTrue(current >= SQLiteVersion(major: 3, minor: 0))
        XCTAssertTrue(current < SQLiteVersion(major: current.major, minor: current.minor, point: current.point + 1))
        XCTAssertTrue(current > SQLiteVersion(major: current.major, minor: current.minor - 1, point: 99))
        XCTAssertTrue(current < SQLiteVersion(major: current.major + 1, minor: 0))
    }

    // MARK: - Helpers

    private func createTableWithDependentView() throws {
        try db.execute("""
            CREATE TABLE a (x INTEGER);
            CREATE VIEW v AS SELECT x FROM a;
            INSERT INTO a (x) VALUES (1);
            """)
    }

    private func sql(ofView name: String) throws -> String? {
        try db.scalar("SELECT sql FROM sqlite_master WHERE type = 'view' AND name = ?", name) as? String
    }

    private func createForeignKeyTables() throws {
        db.foreignKeys = false
        try db.execute("""
            CREATE TABLE artists (id INTEGER PRIMARY KEY);
            CREATE TABLE labels (id INTEGER PRIMARY KEY);
            CREATE TABLE albums (
                id INTEGER PRIMARY KEY,
                artist_id INTEGER REFERENCES artists (id),
                label_id INTEGER REFERENCES labels (id)
            );
            CREATE TABLE tracks (
                album TEXT NOT NULL,
                position INTEGER NOT NULL,
                artist_id INTEGER REFERENCES artists (id),
                PRIMARY KEY (album, position)
            ) WITHOUT ROWID;
            """)
    }

    /// The `id` that `PRAGMA foreign_key_list` gives the foreign key declared on `column`.
    private func foreignKeyIndex(of table: String, from column: String) throws -> Int {
        let statement = try db.prepare("PRAGMA foreign_key_list(\(table.quote()))")
        while try statement.step() {
            if statement.row[3] as String == column {
                return statement.row[0]
            }
        }
        throw TestError.thrown
    }
}
