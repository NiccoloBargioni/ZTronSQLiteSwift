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

class TriggerTests: XCTestCase {

    let labels = Table("LABEL")
    let media = Table("VISUAL_MEDIA")
    let image = SQLite.Expression<String>("image")
    let type = SQLite.Expression<String>("type")
    let mediaName = SQLite.Expression<String>("name")

    private let body = "FOR EACH ROW BEGIN SELECT RAISE(IGNORE); END"

    // MARK: - CREATE TRIGGER

    func test_createTrigger_withExistsCondition_buildsCreateTriggerStatement() {
        let statement = labels.createTrigger(
            "forbid_label_on_video", ifNotExists: true, .before, .insert,
            when: media.filter(media[type] == "video" && media[mediaName] == NEW[image]).exists
        ) {
            raise(.abort, "cannot attach a label to a video")
        }

        XCTAssertEqual(
            "CREATE TRIGGER IF NOT EXISTS \"forbid_label_on_video\" BEFORE INSERT ON \"LABEL\" FOR EACH ROW " +
            "WHEN EXISTS (SELECT * FROM \"VISUAL_MEDIA\" " +
            "WHERE ((\"VISUAL_MEDIA\".\"type\" = 'video') AND (\"VISUAL_MEDIA\".\"name\" = \"NEW\".\"image\"))) " +
            "BEGIN SELECT RAISE(ABORT, 'cannot attach a label to a video'); END",
            statement
        )
    }

    func test_createTrigger_withEachTimingAndEvent_buildsCreateTriggerStatement() {
        let expectations: [(TriggerTiming, TriggerEvent, String)] = [
            (.before, .insert, "BEFORE INSERT"),
            (.before, .delete, "BEFORE DELETE"),
            (.before, .update(), "BEFORE UPDATE"),
            (.after, .insert, "AFTER INSERT"),
            (.after, .delete, "AFTER DELETE"),
            (.after, .update(), "AFTER UPDATE"),
            (.insteadOf, .insert, "INSTEAD OF INSERT"),
            (.insteadOf, .delete, "INSTEAD OF DELETE"),
            (.insteadOf, .update(), "INSTEAD OF UPDATE")
        ]

        for (timing, event, clause) in expectations {
            XCTAssertEqual(
                "CREATE TRIGGER \"trigger\" \(clause) ON \"table\" \(body)",
                table.createTrigger("trigger", timing, event) { raise(.ignore) }
            )
        }
    }

    func test_createTrigger_withUpdateOfColumns_buildsUpdateOfClause() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" AFTER UPDATE OF \"string\" ON \"table\" \(body)",
            table.createTrigger("trigger", .after, .update(of: [string])) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE UPDATE OF \"string\", \"int\" ON \"table\" \(body)",
            table.createTrigger("trigger", .before, .update(of: [string, int])) { raise(.ignore) }
        )
    }

    func test_createTrigger_withTemporaryAndIfNotExists_buildsCreateTriggerStatement() {
        XCTAssertEqual(
            "CREATE TEMPORARY TRIGGER \"trigger\" BEFORE INSERT ON \"table\" \(body)",
            table.createTrigger("trigger", temporary: true, .before, .insert) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER IF NOT EXISTS \"trigger\" BEFORE INSERT ON \"table\" \(body)",
            table.createTrigger("trigger", ifNotExists: true, .before, .insert) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TEMPORARY TRIGGER IF NOT EXISTS \"trigger\" BEFORE INSERT ON \"table\" \(body)",
            table.createTrigger("trigger", temporary: true, ifNotExists: true, .before, .insert) { raise(.ignore) }
        )
    }

    func test_createTrigger_onQualifiedTable_qualifiesTriggerName() {
        XCTAssertEqual(
            "CREATE TRIGGER \"main\".\"trigger\" AFTER DELETE ON \"table\" \(body)",
            qualifiedTable.createTrigger("trigger", .after, .delete) { raise(.ignore) }
        )
    }

    func test_createTrigger_temporaryOnQualifiedTable_qualifiesTableName() {
        XCTAssertEqual(
            "CREATE TEMPORARY TRIGGER \"trigger\" AFTER DELETE ON \"main\".\"table\" \(body)",
            qualifiedTable.createTrigger("trigger", temporary: true, .after, .delete) { raise(.ignore) }
        )
    }

    func test_createTrigger_withCondition_buildsWhenClause() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE INSERT ON \"table\" FOR EACH ROW WHEN (\"NEW\".\"int\" < 0) " +
            "BEGIN SELECT RAISE(IGNORE); END",
            table.createTrigger("trigger", .before, .insert, when: NEW[int] < 0) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE DELETE ON \"table\" FOR EACH ROW WHEN \"OLD\".\"bool\" " +
            "BEGIN SELECT RAISE(IGNORE); END",
            table.createTrigger("trigger", .before, .delete, when: OLD[bool]) { raise(.ignore) }
        )
    }

    func test_createTrigger_withOptionalCondition_buildsWhenClause() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE UPDATE ON \"table\" FOR EACH ROW " +
            "WHEN ((\"NEW\".\"intOptional\" < 0) AND (\"OLD\".\"stringOptional\" = 'it''s')) " +
            "BEGIN SELECT RAISE(IGNORE); END",
            table.createTrigger("trigger", .before, .update(), when: NEW[intOptional] < 0 && OLD[stringOptional] == "it's") {
                raise(.ignore)
            }
        )
    }

    func test_createTrigger_withSelectCondition_buildsSubquery() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE INSERT ON \"table\" FOR EACH ROW " +
            "WHEN (SELECT count(*) > 1 FROM \"table\") BEGIN SELECT RAISE(IGNORE); END",
            table.createTrigger("trigger", .before, .insert, when: Select<Bool>("SELECT count(*) > ? FROM \"table\"", [1])) {
                raise(.ignore)
            }
        )
    }

    // MARK: - Trigger bodies

    func test_createTrigger_withStatementsInBody_writesEachStatementWithItsValues() {
        let statement = table.createTrigger("trigger", .after, .update()) {
            table.insert(string <- NEW[string], int <- 1)
            table.filter(int == OLD[int]).update(string <- "x")
            table.filter(string == "it's").delete()
        }

        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" AFTER UPDATE ON \"table\" FOR EACH ROW BEGIN " +
            "INSERT INTO \"table\" (\"string\", \"int\") VALUES (\"NEW\".\"string\", 1); " +
            "UPDATE \"table\" SET \"string\" = 'x' WHERE (\"int\" = \"OLD\".\"int\"); " +
            "DELETE FROM \"table\" WHERE (\"string\" = 'it''s'); " +
            "END",
            statement
        )
    }

    func test_createTrigger_withQueriesAndExpressionsInBody_selectsThem() {
        let statement = table.createTrigger("trigger", .before, .delete) {
            table.select(raise(.abort, "referenced")).filter(int == OLD[int])
            table.filter(int > 1).exists
            OLD[string].length
            raiseWhen(OLD[int] < 0, .fail, "negative")
        }

        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" BEFORE DELETE ON \"table\" FOR EACH ROW BEGIN " +
            "SELECT RAISE(ABORT, 'referenced') FROM \"table\" WHERE (\"int\" = \"OLD\".\"int\"); " +
            "SELECT EXISTS (SELECT * FROM \"table\" WHERE (\"int\" > 1)); " +
            "SELECT length(\"OLD\".\"string\"); " +
            "SELECT RAISE(FAIL, 'negative') WHERE (\"OLD\".\"int\" < 0); " +
            "END",
            statement
        )
    }

    func test_createTrigger_withControlFlowInBody_collectsStatementsOfTakenBranches() {
        func statement(logging: Bool, columns: [SQLite.Expression<Int>]) -> String {
            table.createTrigger("trigger", .after, .insert) {
                if logging {
                    table.insert(string <- "logged")
                }
                if columns.isEmpty {
                    raise(.ignore)
                } else {
                    raise(.fail, "has columns")
                }
                for column in columns {
                    raiseWhen(NEW[column] < 0, .abort, "negative")
                }
            }
        }

        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" AFTER INSERT ON \"table\" \(body)",
            statement(logging: false, columns: [])
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" AFTER INSERT ON \"table\" FOR EACH ROW BEGIN " +
            "INSERT INTO \"table\" (\"string\") VALUES ('logged'); " +
            "SELECT RAISE(FAIL, 'has columns'); " +
            "SELECT RAISE(ABORT, 'negative') WHERE (\"NEW\".\"int\" < 0); " +
            "SELECT RAISE(ABORT, 'negative') WHERE (\"NEW\".\"int64\" < 0); " +
            "END",
            statement(logging: true, columns: [int, SQLite.Expression<Int>("int64")])
        )
    }

    func test_createTrigger_withListOfStatements_writesThemInOrder() {
        let statements: [any TriggerStatement] = [table.delete(), table.insert(int <- 2)]
        let expected = "CREATE TRIGGER \"trigger\" AFTER INSERT ON \"table\" FOR EACH ROW BEGIN " +
            "DELETE FROM \"table\"; INSERT INTO \"table\" (\"int\") VALUES (2); END"

        XCTAssertEqual(expected, table.createTrigger("trigger", .after, .insert) { statements })
        XCTAssertEqual(expected, table.createTrigger("trigger", .after, .insert) { return statements })
    }

    func test_createTrigger_withEmptyBody_buildsStatementWithoutStatements() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" AFTER INSERT ON \"table\" FOR EACH ROW BEGIN END",
            table.createTrigger("trigger", .after, .insert) {}
        )
    }

    // MARK: - DROP TRIGGER

    func test_dropTrigger_buildsDropTriggerStatement() {
        XCTAssertEqual("DROP TRIGGER \"trigger\"", table.dropTrigger("trigger"))
        XCTAssertEqual("DROP TRIGGER IF EXISTS \"trigger\"", table.dropTrigger("trigger", ifExists: true))
        XCTAssertEqual("DROP TRIGGER \"main\".\"trigger\"", qualifiedTable.dropTrigger("trigger"))
    }

    // MARK: - Views

    func test_createTrigger_onView_buildsInsteadOfTrigger() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" INSTEAD OF INSERT ON \"view\" FOR EACH ROW BEGIN " +
            "INSERT INTO \"table\" (\"int\") VALUES (\"NEW\".\"int\"); END",
            _view.createTrigger("trigger", insteadOf: .insert) { table.insert(int <- NEW[int]) }
        )
        XCTAssertEqual(
            "CREATE TEMPORARY TRIGGER IF NOT EXISTS \"trigger\" INSTEAD OF UPDATE OF \"int\" ON \"view\" \(body)",
            _view.createTrigger("trigger", temporary: true, ifNotExists: true, insteadOf: .update(of: [int])) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"main\".\"trigger\" INSTEAD OF DELETE ON \"view\" \(body)",
            View("view", database: "main").createTrigger("trigger", insteadOf: .delete) { raise(.ignore) }
        )
    }

    func test_createTrigger_onView_withCondition_buildsWhenClause() {
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" INSTEAD OF INSERT ON \"view\" FOR EACH ROW WHEN (\"NEW\".\"int\" < 0) " +
            "BEGIN SELECT RAISE(IGNORE); END",
            _view.createTrigger("trigger", insteadOf: .insert, when: NEW[int] < 0) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" INSTEAD OF INSERT ON \"view\" FOR EACH ROW WHEN (\"NEW\".\"intOptional\" < 0) " +
            "BEGIN SELECT RAISE(IGNORE); END",
            _view.createTrigger("trigger", insteadOf: .insert, when: NEW[intOptional] < 0) { raise(.ignore) }
        )
        XCTAssertEqual(
            "CREATE TRIGGER \"trigger\" INSTEAD OF INSERT ON \"view\" FOR EACH ROW WHEN EXISTS (SELECT * FROM \"table\") " +
            "BEGIN SELECT RAISE(IGNORE); END",
            _view.createTrigger("trigger", insteadOf: .insert, when: table.exists) { raise(.ignore) }
        )
    }

    func test_dropTrigger_onView_buildsDropTriggerStatement() {
        XCTAssertEqual("DROP TRIGGER \"trigger\"", _view.dropTrigger("trigger"))
        XCTAssertEqual("DROP TRIGGER IF EXISTS \"trigger\"", _view.dropTrigger("trigger", ifExists: true))
    }

    // MARK: - RAISE

    func test_raise_buildsRaiseFunctionWithQuotedMessage() {
        assertSQL("RAISE(ABORT, 'message')", raise(.abort, "message"))
        assertSQL("RAISE(ROLLBACK, 'message')", raise(.rollback, "message"))
        assertSQL("RAISE(FAIL, 'message')", raise(.fail, "message"))
        assertSQL("RAISE(ABORT, '')", raise(.abort))
        assertSQL("RAISE(ABORT, 'can''t do that? no')", raise(.abort, "can't do that? no"))
    }

    func test_raise_bindsMessage() {
        let expression = raise(.abort, "can't do that? no")

        XCTAssertEqual("RAISE(ABORT, ?)", expression.template)
        XCTAssertEqual(["can't do that? no"], expression.bindings.map { "\($0!)" })
    }

    func test_raise_withIgnore_buildsRaiseFunctionWithoutMessage() {
        assertSQL("RAISE(IGNORE)", raise(.ignore))
        assertSQL("RAISE(IGNORE)", raise(.ignore, "message"))
        XCTAssertTrue(raise(.ignore, "message").bindings.isEmpty)
    }

    func test_raiseWhen_buildsSelectWithoutTable() {
        assertSQL("SELECT RAISE(ABORT, 'negative') WHERE (\"NEW\".\"int\" < 0)", raiseWhen(NEW[int] < 0, .abort, "negative"))
        assertSQL("SELECT RAISE(FAIL, 'negative') WHERE (\"NEW\".\"intOptional\" < 0)", raiseWhen(NEW[intOptional] < 0, .fail, "negative"))
        assertSQL("SELECT RAISE(IGNORE) WHERE \"OLD\".\"bool\"", raiseWhen(OLD[bool], .ignore))
        assertSQL("SELECT RAISE(IGNORE) WHERE \"OLD\".\"boolOptional\"", raiseWhen(OLD[boolOptional], .ignore))
    }

    func test_raiseWhen_withSelectCondition_buildsSubquery() {
        assertSQL(
            "SELECT RAISE(ABORT, 'in use') WHERE EXISTS (SELECT * FROM \"table\" WHERE (\"int\" = \"OLD\".\"int\"))",
            raiseWhen(table.filter(int == OLD[int]).exists, .abort, "in use")
        )
        assertSQL(
            "SELECT RAISE(IGNORE) WHERE (SELECT 1)",
            raiseWhen(Select<Bool>("SELECT 1", []), .ignore)
        )
    }

    func test_raiseWhen_bindsMessageBeforeCondition() {
        let statement = raiseWhen(NEW[int] < 0, .abort, "negative")

        XCTAssertEqual("SELECT RAISE(ABORT, ?) WHERE (\"NEW\".\"int\" < ?)", statement.expression.template)
        XCTAssertEqual(["negative", "0"], statement.expression.bindings.map { "\($0!)" })
    }

    // MARK: - Subquery conditions

    func test_condition_ofExists_buildsExistsExpression() {
        let condition: SQLite.Expression<Bool> = table.filter(int > 1).exists.condition

        assertSQL("EXISTS (SELECT * FROM \"table\" WHERE (\"int\" > 1))", condition)
        assertSQL("NOT (EXISTS (SELECT * FROM \"table\" WHERE (\"int\" > 1)))", !condition)
        assertSQL("(EXISTS (SELECT * FROM \"table\" WHERE (\"int\" > 1)) AND \"bool\")", condition && bool)
    }

    func test_condition_ofOtherSelect_buildsSubqueryInParentheses() {
        assertSQL("(SELECT count(*) > 1 FROM \"table\")", Select<Bool>("SELECT count(*) > ? FROM \"table\"", [1]).condition)
    }

}

class TriggerIntegrationTests: SQLiteTestCase {

    let media = Table("VISUAL_MEDIA")
    let labels = Table("LABEL")
    let galleries = Table("GALLERY")
    let subgalleries = Table("HAS_SUBGALLERY")
    let logs = Table("LOG")

    let itemName = SQLite.Expression<String>("name")
    let type = SQLite.Expression<String>("type")
    let label = SQLite.Expression<String>("label")
    let image = SQLite.Expression<String>("image")
    let tool = SQLite.Expression<String>("tool")
    let position = SQLite.Expression<Int>("position")
    let master = SQLite.Expression<String>("master")
    let slave = SQLite.Expression<String>("slave")
    let message = SQLite.Expression<String>("message")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.run(media.create { t in
            t.column(itemName, primaryKey: true)
            t.column(type)
        })
        try db.run(labels.create { t in
            t.column(label)
            t.column(image)
        })
        try db.run(galleries.create { t in
            t.column(itemName)
            t.column(tool)
            t.column(position, defaultValue: 0)
            t.primaryKey(itemName, tool)
        })
        try db.run(subgalleries.create { t in
            t.column(master)
            t.column(slave)
            t.column(tool)
        })
        try db.run(logs.create { t in
            t.column(message)
        })
        try db.run(media.insert(itemName <- "photo", type <- "image"))
        try db.run(media.insert(itemName <- "clip", type <- "video"))
    }

    // MARK: -

    private func assertRaises(_ expected: String, file: StaticString = #filePath, line: UInt = #line, _ block: () throws -> Void) {
        XCTAssertThrowsError(try block(), file: file, line: line) { error in
            guard case Result.error(let text, let code) = error else {
                return XCTFail("unexpected error: \(error)", file: file, line: line)
            }
            XCTAssertEqual(expected, text, file: file, line: line)
            XCTAssertEqual(SQLITE_CONSTRAINT, code, file: file, line: line)
        }
    }

    private func triggerNames(in schema: String = "sqlite_master") throws -> [String] {
        try db.prepare("SELECT name FROM \(schema) WHERE type = 'trigger' ORDER BY name").map { $0[0] as! String }
    }

    private func labelNames() throws -> [String] {
        try db.prepare(labels.order(rowid)).map { $0[label] }
    }

    private func galleryNames() throws -> [String] {
        try db.prepare(galleries.order(itemName, tool)).map { "\($0[itemName])/\($0[tool])/\($0[position])" }
    }

    private func logged() throws -> [String] {
        try db.prepare(logs.order(rowid)).map { $0[message] }
    }

    // MARK: - RAISE

    func test_createTrigger_withExistsCondition_abortsViolatingInsert() throws {
        try db.run(labels.createTrigger(
            "forbid_label_on_video", ifNotExists: true, .before, .insert,
            when: media.filter(media[type] == "video" && media[itemName] == NEW[image]).exists
        ) {
            raise(.abort, "cannot attach a label to a video")
        })

        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        assertRaises("cannot attach a label to a video") {
            try db.run(labels.insert(label <- "intro", image <- "clip"))
        }
        XCTAssertEqual(["sunset"], try labelNames())
    }

    func test_raise_withQuoteAndQuestionMarkInMessage_raisesMessageVerbatim() throws {
        let text = "can't label that? no"
        let statement = labels.createTrigger("forbid_labels", .before, .insert) { raise(.abort, text) }

        XCTAssertEqual(
            "CREATE TRIGGER \"forbid_labels\" BEFORE INSERT ON \"LABEL\" FOR EACH ROW " +
            "BEGIN SELECT RAISE(ABORT, 'can''t label that? no'); END",
            statement
        )
        try db.run(statement)
        assertRaises(text) {
            try db.run(labels.insert(label <- "sunset", image <- "photo"))
        }
    }

    func test_raiseWhen_withNegatedExists_abortsOrphanInsert() throws {
        try db.run(labels.createTrigger("require_image", .before, .insert) {
            raiseWhen(!media.filter(itemName == NEW[image]).exists.condition, .abort, "unknown image")
        })

        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        assertRaises("unknown image") {
            try db.run(labels.insert(label <- "ghost", image <- "missing"))
        }
        XCTAssertEqual(["sunset"], try labelNames())
    }

    func test_raise_withIgnore_skipsRowWithoutError() throws {
        try db.run(labels.createTrigger("skip_videos", .before, .insert, when: NEW[image] == "clip") {
            raise(.ignore)
        })

        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        try db.run(labels.insert(label <- "intro", image <- "clip"))
        XCTAssertEqual(["sunset"], try labelNames())
    }

    func test_raise_withFailAndAbort_keepsOrUndoesEarlierRowsOfStatement() throws {
        let rows = [
            [label <- "first", image <- "photo"],
            [label <- "second", image <- "clip"],
            [label <- "third", image <- "photo"]
        ]

        try db.run(labels.createTrigger("forbid_videos", .before, .insert, when: NEW[image] == "clip") {
            raise(.fail, "videos fail")
        })
        assertRaises("videos fail") {
            try db.run(labels.insertMany(rows))
        }
        XCTAssertEqual(["first"], try labelNames())

        try db.run(labels.dropTrigger("forbid_videos"))
        try db.run(labels.createTrigger("forbid_videos", .before, .insert, when: NEW[image] == "clip") {
            raise(.abort, "videos abort")
        })
        assertRaises("videos abort") {
            try db.run(labels.insertMany(rows))
        }
        XCTAssertEqual(["first"], try labelNames())
    }

    func test_raise_withRollback_rollsBackTransaction() throws {
        try db.run(labels.createTrigger("forbid_videos", .before, .insert, when: NEW[image] == "clip") {
            raise(.rollback, "videos roll back")
        })

        try db.execute("BEGIN")
        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        assertRaises("videos roll back") {
            try db.run(labels.insert(label <- "intro", image <- "clip"))
        }
        XCTAssertEqual([], try labelNames())
        XCTAssertThrowsError(try db.execute("COMMIT"))
    }

    // MARK: - Statements

    func test_createTrigger_withCaseThenRaiseInBody_abortsViolatingInsert() throws {
        try db.run(galleries.createTrigger("check_position", .before, .insert) {
            caseWhen(NEW[position] < 0, then: raise(.abort, "position must not be negative"))
                .when(NEW[position] > 100, then: raise(.abort, "position is too large"))
                .end
        })

        try db.run(galleries.insert(itemName <- "main", tool <- "x", position <- 3))
        assertRaises("position must not be negative") {
            try db.run(galleries.insert(itemName <- "first", tool <- "x", position <- -1))
        }
        assertRaises("position is too large") {
            try db.run(galleries.insert(itemName <- "second", tool <- "x", position <- 101))
        }
        XCTAssertEqual(["main/x/3"], try galleryNames())
    }

    func test_createTrigger_withRowValueInSubqueryInBody_deletesMatchingRows() throws {
        for (eachName, eachTool) in [("main", "x"), ("first", "x"), ("second", "x"), ("first", "y")] {
            try db.run(galleries.insert(itemName <- eachName, tool <- eachTool))
        }
        for subgallery in ["first", "second"] {
            try db.run(subgalleries.insert(master <- "main", slave <- subgallery, tool <- "x"))
        }
        let statement = galleries.createTrigger("cascade_master_delete", .after, .delete) {
            galleries.filter(RowValue(itemName, tool).in(subgalleries.select(slave, tool).filter(master == OLD[itemName]))).delete()
            subgalleries.filter(master == OLD[itemName]).delete()
        }

        XCTAssertEqual(
            "CREATE TRIGGER \"cascade_master_delete\" AFTER DELETE ON \"GALLERY\" FOR EACH ROW BEGIN " +
            "DELETE FROM \"GALLERY\" WHERE ((\"name\", \"tool\") IN " +
            "(SELECT \"slave\", \"tool\" FROM \"HAS_SUBGALLERY\" WHERE (\"master\" = \"OLD\".\"name\"))); " +
            "DELETE FROM \"HAS_SUBGALLERY\" WHERE (\"master\" = \"OLD\".\"name\"); " +
            "END",
            statement
        )
        try db.run(statement)
        try db.run(galleries.filter(itemName == "main").delete())

        XCTAssertEqual(["first/y/0"], try galleryNames())
        XCTAssertEqual(0, try db.scalar(subgalleries.count))
    }

    func test_createTrigger_afterUpdateOfColumn_runsOnlyWhenColumnIsAssigned() throws {
        try db.run(galleries.insert(itemName <- "main", tool <- "x", position <- 1))
        try db.run(galleries.createTrigger("log_moves", .after, .update(of: [position])) {
            logs.insert(message <- OLD[itemName] + " moved to " + NEW[tool])
        })

        try db.run(galleries.update(tool <- "y"))
        XCTAssertEqual([], try logged())

        try db.run(galleries.update(position <- 2))
        XCTAssertEqual(["main moved to y"], try logged())
    }

    func test_createTrigger_withSeveralStatements_runsThemInOrder() throws {
        try db.run(galleries.insert(itemName <- "main", tool <- "x"))
        try db.run(subgalleries.createTrigger("count_subgalleries", .after, .insert) {
            galleries.filter(itemName == NEW[master] && tool == NEW[tool]).update(position += 1)
            logs.insert(message <- NEW[slave])
            logs.filter(message == "first").delete()
        })

        for subgallery in ["first", "second"] {
            try db.run(subgalleries.insert(master <- "main", slave <- subgallery, tool <- "x"))
        }
        XCTAssertEqual(["main/x/2"], try galleryNames())
        XCTAssertEqual(["second"], try logged())
    }

    func test_createTrigger_withQueryInBody_raisesForEachSelectedRow() throws {
        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        try db.run(labels.insert(label <- "intro", image <- "clip"))
        try db.run(labels.createTrigger("keep_video_labels", .before, .delete) {
            media.select(raise(.abort, "video labels are permanent")).filter(itemName == OLD[image] && type == "video")
        })

        try db.run(labels.filter(label == "sunset").delete())
        assertRaises("video labels are permanent") {
            try db.run(labels.filter(label == "intro").delete())
        }
        XCTAssertEqual(["intro"], try labelNames())
    }

    func test_createTrigger_withExpressionInBody_evaluatesIt() throws {
        final class Recorder {
            var labels = [String]()
        }
        let recorder = Recorder()
        let record: (SQLite.Expression<String>) -> SQLite.Expression<Int> = try db.createFunction("record") { (value: String) -> Int in
            recorder.labels.append(value)
            return recorder.labels.count
        }
        try db.run(labels.createTrigger("record_labels", .after, .insert) {
            record(NEW[label])
        })

        try db.run(labels.insert(label <- "sunset", image <- "photo"))
        try db.run(labels.insert(label <- "dawn", image <- "photo"))
        XCTAssertEqual(["sunset", "dawn"], recorder.labels)
    }

    // MARK: - Views

    func test_createTrigger_insteadOfInsertOnView_runsBodyInPlaceOfInsert() throws {
        let names = View("GALLERY_NAMES")
        try db.run(names.create(galleries.select(itemName)))
        try db.run(names.createTrigger("insert_gallery_name", insteadOf: .insert) {
            galleries.insert(itemName <- NEW[itemName], tool <- "default")
        })

        try db.run(names.insert(itemName <- "main"))
        XCTAssertEqual(["main/default/0"], try galleryNames())

        try db.run(names.dropTrigger("insert_gallery_name"))
        XCTAssertThrowsError(try db.run(names.insert(itemName <- "other")))
    }

    // MARK: - Schema

    func test_dropTrigger_removesTriggerFromSchema() throws {
        try db.run(labels.createTrigger("forbid_labels", .before, .insert) { raise(.abort, "no labels") })
        XCTAssertEqual(["forbid_labels"], try triggerNames())
        assertRaises("no labels") {
            try db.run(labels.insert(label <- "sunset", image <- "photo"))
        }

        try db.run(labels.dropTrigger("forbid_labels"))
        XCTAssertEqual([], try triggerNames())
        try db.run(labels.insert(label <- "sunset", image <- "photo"))

        XCTAssertThrowsError(try db.run(labels.dropTrigger("forbid_labels")))
        try db.run(labels.dropTrigger("forbid_labels", ifExists: true))
    }

    func test_createTrigger_withIfNotExists_keepsExistingTrigger() throws {
        try db.run(labels.createTrigger("forbid_labels", .before, .insert) { raise(.abort, "no labels") })

        XCTAssertThrowsError(try db.run(labels.createTrigger("forbid_labels", .before, .insert) { raise(.ignore) }))
        try db.run(labels.createTrigger("forbid_labels", ifNotExists: true, .before, .insert) { raise(.ignore) })
        assertRaises("no labels") {
            try db.run(labels.insert(label <- "sunset", image <- "photo"))
        }
    }

    func test_createTrigger_temporary_createsTriggerInTempSchema() throws {
        try db.run(labels.createTrigger("forbid_labels", temporary: true, .before, .insert) { raise(.abort, "no labels") })

        XCTAssertEqual([], try triggerNames())
        XCTAssertEqual(["forbid_labels"], try triggerNames(in: "sqlite_temp_master"))
        assertRaises("no labels") {
            try db.run(labels.insert(label <- "sunset", image <- "photo"))
        }
    }

    func test_createTrigger_onQualifiedTable_createsAndDropsTrigger() throws {
        let qualified = Table("LABEL", database: "main")

        try db.run(qualified.createTrigger("forbid_labels", .before, .insert) { raise(.abort, "no labels") })
        XCTAssertEqual(["forbid_labels"], try triggerNames())

        try db.run(qualified.createTrigger("forbid_labels_temporarily", temporary: true, .before, .insert) { raise(.ignore) })
        XCTAssertEqual(["forbid_labels_temporarily"], try triggerNames(in: "sqlite_temp_master"))

        try db.run(qualified.dropTrigger("forbid_labels"))
        XCTAssertEqual([], try triggerNames())
    }

}
