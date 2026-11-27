import XCTest
@testable import SQLite

class RowValueTests: XCTestCase {

    let galleries = Table("GALLERY")
    let subgalleries = Table("HAS_SUBGALLERY")
    let galleryName = SQLite.Expression<String>("name")
    let tool = SQLite.Expression<String>("tool")
    let master = SQLite.Expression<String>("master")
    let slave = SQLite.Expression<String>("slave")

    func test_init_withColumns_buildsParenthesizedList() {
        assertSQL("(\"name\", \"tool\")", RowValue(galleryName, tool))
        assertSQL("(\"name\", \"tool\")", RowValue([galleryName, tool]))
        assertSQL("(\"name\")", RowValue(galleryName))
    }

    func test_init_withValuesAndExpressions_buildsParenthesizedList() {
        assertSQL("('a', 1, NULL)", RowValue("a", 1, SQLite.Expression<String?>(value: nil)))
        assertSQL("(\"name\", upper(\"tool\"), 2)", RowValue(galleryName, tool.uppercaseString, 2))
    }

    func test_in_withQuery_buildsExpressionWithInOperator() {
        let old = Table("OLD")
        let condition: SQLite.Expression<Bool?> = RowValue(galleryName, tool)
            .in(subgalleries.select(slave, tool).filter(master == old[galleryName]))

        assertSQL(
            "((\"name\", \"tool\") IN (SELECT \"slave\", \"tool\" FROM \"HAS_SUBGALLERY\" WHERE (\"master\" = \"OLD\".\"name\")))",
            condition
        )
    }

    func test_in_withRows_buildsExpressionWithValuesClause() {
        let condition: SQLite.Expression<Bool?> = RowValue(galleryName, tool).in([RowValue("a", "x"), RowValue("b", "y")])

        assertSQL("((\"name\", \"tool\") IN (VALUES ('a', 'x'), ('b', 'y')))", condition)
        assertSQL("((\"name\", \"tool\") IN (VALUES ('a', 'x')))", RowValue(galleryName, tool).in([RowValue("a", "x")]))
    }

    func test_in_withNoRows_buildsExpressionWithEmptyList() {
        assertSQL("((\"name\", \"tool\") IN ())", RowValue(galleryName, tool).in([]))
    }

    func test_equals_withRowValue_buildsExpressionWithEqualsOperator() {
        let condition: SQLite.Expression<Bool?> = RowValue(galleryName, tool) == RowValue("a", "x")

        assertSQL("((\"name\", \"tool\") = ('a', 'x'))", condition)
        assertSQL("((\"name\", \"tool\") = (\"master\", \"slave\"))", RowValue(galleryName, tool) == RowValue(master, slave))
    }

    func test_equals_withQuery_buildsExpressionWithSubquery() {
        let condition: SQLite.Expression<Bool?> = RowValue(galleryName, tool) == galleries.select(galleryName, tool).limit(1)

        assertSQL("((\"name\", \"tool\") = (SELECT \"name\", \"tool\" FROM \"GALLERY\" LIMIT 1))", condition)
    }

    func test_in_bindsElementsBeforeSubquery() {
        let condition = RowValue(galleryName, "x").in(subgalleries.select(slave, tool).filter(master == "main"))

        XCTAssertEqual(
            "((\"name\", ?) IN (SELECT \"slave\", \"tool\" FROM \"HAS_SUBGALLERY\" WHERE (\"master\" = ?)))",
            condition.template
        )
        XCTAssertEqual(["x", "main"], condition.bindings.map { "\($0!)" })
    }

    func test_in_bindsRowsInOrder() {
        let condition = RowValue(galleryName, 1).in([RowValue("a", 2), RowValue("b", 3)])

        XCTAssertEqual("((\"name\", ?) IN (VALUES (?, ?), (?, ?)))", condition.template)
        XCTAssertEqual(["1", "a", "2", "b", "3"], condition.bindings.map { "\($0!)" })
    }

    func test_rowValue_composesWithOtherConditions() {
        let isSubgallery = RowValue(galleryName, tool).in(subgalleries.select(slave, tool))

        assertSQL(
            "SELECT * FROM \"GALLERY\" WHERE (NOT (((\"name\", \"tool\") IN (SELECT \"slave\", \"tool\" FROM \"HAS_SUBGALLERY\"))) " +
            "AND (\"tool\" = 'x'))",
            galleries.filter(!isSubgallery && tool == "x")
        )
        assertSQL(
            "DELETE FROM \"GALLERY\" WHERE ((\"name\", \"tool\") IN (SELECT \"slave\", \"tool\" FROM \"HAS_SUBGALLERY\"))",
            galleries.filter(isSubgallery).delete()
        )
    }

}

class RowValueIntegrationTests: SQLiteTestCase {

    let galleries = Table("GALLERY")
    let subgalleries = Table("HAS_SUBGALLERY")
    let galleryName = SQLite.Expression<String>("name")
    let tool = SQLite.Expression<String>("tool")
    let master = SQLite.Expression<String>("master")
    let slave = SQLite.Expression<String>("slave")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.run(galleries.create { t in
            t.column(galleryName)
            t.column(tool)
            t.primaryKey(galleryName, tool)
        })
        try db.run(subgalleries.create { t in
            t.column(master)
            t.column(slave)
            t.column(tool)
        })
        for (eachName, eachTool) in [("main", "x"), ("first", "x"), ("second", "x"), ("first", "y"), ("other", "x")] {
            try db.run(galleries.insert(galleryName <- eachName, tool <- eachTool))
        }
        for subgallery in ["first", "second"] {
            try db.run(subgalleries.insert(master <- "main", slave <- subgallery, tool <- "x"))
        }
    }

    private func names(_ condition: SQLite.Expression<Bool?>) throws -> [String] {
        try db.prepare(galleries.filter(condition).order(galleryName, tool)).map { "\($0[galleryName])/\($0[tool])" }
    }

    func test_in_withQuery_matchesWholeRows() throws {
        let isSubgallery = RowValue(galleryName, tool).in(subgalleries.select(slave, tool).filter(master == "main"))

        XCTAssertEqual(["first/x", "second/x"], try names(isSubgallery))
        XCTAssertEqual(["first/y", "main/x", "other/x"], try names(!isSubgallery))
    }

    func test_in_withRows_matchesWholeRows() throws {
        XCTAssertEqual(
            ["first/y", "other/x"],
            try names(RowValue(galleryName, tool).in([RowValue("first", "y"), RowValue("other", "x"), RowValue("main", "y")]))
        )
    }

    func test_in_withNoRows_matchesNothing() throws {
        XCTAssertEqual([], try names(RowValue(galleryName, tool).in([])))
        XCTAssertEqual(5, try names(!RowValue(galleryName, tool).in([])).count)
    }

    func test_equals_withRowValue_matchesWholeRow() throws {
        XCTAssertEqual(["first/y"], try names(RowValue(galleryName, tool) == RowValue("first", "y")))
        XCTAssertEqual([], try names(RowValue(galleryName, tool) == RowValue("main", "y")))
    }

    func test_equals_withQuery_comparesWithFirstRowOfSubquery() throws {
        let first = subgalleries.select(slave, tool).order(slave.desc).limit(1)

        XCTAssertEqual(["second/x"], try names(RowValue(galleryName, tool) == first))
    }

    func test_in_withQuery_inDelete_deletesMatchingRows() throws {
        let isSubgallery = RowValue(galleryName, tool).in(subgalleries.select(slave, tool).filter(master == "main"))

        XCTAssertEqual(2, try db.run(galleries.filter(isSubgallery).delete()))
        XCTAssertEqual(3, try db.scalar(galleries.count))
    }

    func test_in_withMismatchedSubquery_throwsWhenPrepared() throws {
        let mismatched = RowValue(galleryName, tool).in(subgalleries.select(slave))

        XCTAssertThrowsError(try db.prepare(galleries.filter(mismatched))) { error in
            guard case Result.error(let message, _) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("sub-select returns 1 columns - expected 2", message)
        }
    }

}
