import XCTest
@testable import SQLite

class CaseExpressionTests: XCTestCase {

    // MARK: - Searched CASE

    func test_caseWhen_withElse_buildsSearchedCaseExpression() {
        let isActive = SQLite.Expression<Int>("isActive")

        let toggled: SQLite.Expression<Int> = caseWhen(isActive == 0, then: 1).else(0)
        assertSQL("CASE WHEN (\"isActive\" = 0) THEN 1 ELSE 0 END", toggled)

        let column: SQLite.Expression<Int> = caseWhen(bool, then: int).else(int64Optional.count)
        assertSQL("CASE WHEN \"bool\" THEN \"int\" ELSE count(\"int64Optional\") END", column)
    }

    func test_caseWhen_withoutElse_buildsOptionalExpression() {
        let value: SQLite.Expression<Int?> = caseWhen(bool, then: 1).end
        assertSQL("CASE WHEN \"bool\" THEN 1 END", value)

        let column: SQLite.Expression<String?> = caseWhen(bool, then: string).end
        assertSQL("CASE WHEN \"bool\" THEN \"string\" END", column)
    }

    func test_caseWhen_withOptionalCondition_buildsSearchedCaseExpression() {
        let value: SQLite.Expression<Int> = caseWhen(boolOptional, then: 1).else(0)
        assertSQL("CASE WHEN \"boolOptional\" THEN 1 ELSE 0 END", value)

        let column: SQLite.Expression<Int> = caseWhen(intOptional > 1, then: int).else(0)
        assertSQL("CASE WHEN (\"intOptional\" > 1) THEN \"int\" ELSE 0 END", column)
    }

    func test_caseWhen_withOptionalResult_buildsOptionalExpression() {
        let column: SQLite.Expression<String?> = caseWhen(bool, then: stringOptional).else("none")
        assertSQL("CASE WHEN \"bool\" THEN \"stringOptional\" ELSE 'none' END", column)

        let optionalCondition: SQLite.Expression<String?> = caseWhen(boolOptional, then: stringOptional).end
        assertSQL("CASE WHEN \"boolOptional\" THEN \"stringOptional\" END", optionalCondition)
    }

    func test_when_addsBranchesInOrder() {
        let age = SQLite.Expression<Int>("age")

        let group = caseWhen(age < 13, then: "child").when(age < 20, then: "teenager").else("adult")
        assertSQL("CASE WHEN (\"age\" < 13) THEN 'child' WHEN (\"age\" < 20) THEN 'teenager' ELSE 'adult' END", group)

        let columns = caseWhen(bool, then: 1)
            .when(int > 2, then: int)
            .when(boolOptional, then: int)
            .when(intOptional > 3, then: 4)
        assertSQL(
            "CASE WHEN \"bool\" THEN 1 WHEN (\"int\" > 2) THEN \"int\" WHEN \"boolOptional\" THEN \"int\" " +
            "WHEN (\"intOptional\" > 3) THEN 4 END",
            columns.end
        )
    }

    func test_when_withOptionalResult_makesExpressionOptional() {
        let builder: CaseBuilder<Int?> = caseWhen(bool, then: 1).when(int > 2, then: intOptional)
        assertSQL("CASE WHEN \"bool\" THEN 1 WHEN (\"int\" > 2) THEN \"intOptional\" END", builder.end)

        let optionalCondition: SQLite.Expression<Int?> = caseWhen(bool, then: 1).when(boolOptional, then: intOptional).else(0)
        assertSQL("CASE WHEN \"bool\" THEN 1 WHEN \"boolOptional\" THEN \"intOptional\" ELSE 0 END", optionalCondition)
    }

    func test_else_withOptionalResult_makesExpressionOptional() {
        let value: SQLite.Expression<Int?> = caseWhen(bool, then: 1).else(intOptional)
        assertSQL("CASE WHEN \"bool\" THEN 1 ELSE \"intOptional\" END", value)
    }

    func test_when_onOptionalBuilder_acceptsOptionalAndNonOptionalResults() {
        let builder = caseWhen(bool, then: intOptional)
            .when(int > 1, then: intOptional)
            .when(intOptional > 2, then: intOptional)
            .when(int > 3, then: int)
            .when(intOptional > 4, then: int)
            .when(int > 5, then: 6)
            .when(intOptional > 7, then: nil)
        assertSQL(
            "CASE WHEN \"bool\" THEN \"intOptional\" WHEN (\"int\" > 1) THEN \"intOptional\" " +
            "WHEN (\"intOptional\" > 2) THEN \"intOptional\" WHEN (\"int\" > 3) THEN \"int\" " +
            "WHEN (\"intOptional\" > 4) THEN \"int\" WHEN (\"int\" > 5) THEN 6 WHEN (\"intOptional\" > 7) THEN NULL END",
            builder.end
        )
    }

    func test_else_onOptionalBuilder_acceptsOptionalAndNonOptionalResults() {
        let builder = caseWhen(bool, then: stringOptional)

        let optional: SQLite.Expression<String?> = builder.else(stringOptional)
        assertSQL("CASE WHEN \"bool\" THEN \"stringOptional\" ELSE \"stringOptional\" END", optional)

        let column: SQLite.Expression<String?> = builder.else(string)
        assertSQL("CASE WHEN \"bool\" THEN \"stringOptional\" ELSE \"string\" END", column)

        let value: SQLite.Expression<String?> = builder.else("none")
        assertSQL("CASE WHEN \"bool\" THEN \"stringOptional\" ELSE 'none' END", value)

        let null: SQLite.Expression<String?> = builder.else(nil)
        assertSQL("CASE WHEN \"bool\" THEN \"stringOptional\" ELSE NULL END", null)
    }

    func test_caseWhen_interleavesBindingsOfConditionsAndResults() {
        let expression = caseWhen(int > 1, then: "big").when(string == "x", then: "small").else("none")

        XCTAssertEqual("CASE WHEN (\"int\" > ?) THEN ? WHEN (\"string\" = ?) THEN ? ELSE ? END", expression.template)
        XCTAssertEqual(["1", "big", "x", "small", "none"], expression.bindings.map { "\($0!)" })
    }

    func test_caseWhen_composesWithOtherExpressions() {
        let nested = caseWhen(bool, then: caseWhen(int > 1, then: 2).else(3)).else(4)
        assertSQL("CASE WHEN \"bool\" THEN CASE WHEN (\"int\" > 1) THEN 2 ELSE 3 END ELSE 4 END", nested)

        assertSQL("(CASE WHEN \"bool\" THEN 1 ELSE 0 END + \"int\")", caseWhen(bool, then: 1).else(0) + int)
        assertSQL(
            "SELECT * FROM \"table\" WHERE (CASE WHEN (\"int\" > 1) THEN 'big' ELSE 'small' END = 'big')",
            table.filter(caseWhen(int > 1, then: "big").else("small") == "big")
        )
    }

    // MARK: - Simple CASE

    func test_case_buildsSimpleCaseExpression() {
        let type = SQLite.Expression<String>("type")

        let rank: SQLite.Expression<Int?> = `case`(type).when("image", then: 1).when("video", then: 2).end
        assertSQL("CASE \"type\" WHEN 'image' THEN 1 WHEN 'video' THEN 2 END", rank)

        let total: SQLite.Expression<Int> = `case`(type).when("image", then: 1).when("video", then: 2).else(0)
        assertSQL("CASE \"type\" WHEN 'image' THEN 1 WHEN 'video' THEN 2 ELSE 0 END", total)
    }

    func test_case_withOptionalSubject_buildsSimpleCaseExpression() {
        let name: SQLite.Expression<String> = `case`(intOptional).when(1, then: "one").else("many")
        assertSQL("CASE \"intOptional\" WHEN 1 THEN 'one' ELSE 'many' END", name)
    }

    func test_case_withColumnResults_buildsSimpleCaseExpression() {
        let column: SQLite.Expression<String> = `case`(int).when(1, then: string).when(2, then: string).else(string)
        assertSQL("CASE \"int\" WHEN 1 THEN \"string\" WHEN 2 THEN \"string\" ELSE \"string\" END", column)

        let optional: SQLite.Expression<String?> = `case`(int).when(1, then: string).end
        assertSQL("CASE \"int\" WHEN 1 THEN \"string\" END", optional)
    }

    func test_case_withOptionalResult_buildsOptionalExpression() {
        let first: SimpleCaseBuilder<Int, String?> = `case`(int).when(1, then: stringOptional)
        assertSQL("CASE \"int\" WHEN 1 THEN \"stringOptional\" END", first.end)

        let later: SimpleCaseBuilder<Int, String?> = `case`(int).when(1, then: "one").when(2, then: stringOptional)
        assertSQL("CASE \"int\" WHEN 1 THEN 'one' WHEN 2 THEN \"stringOptional\" END", later.end)

        let otherwise: SQLite.Expression<String?> = `case`(int).when(1, then: "one").else(stringOptional)
        assertSQL("CASE \"int\" WHEN 1 THEN 'one' ELSE \"stringOptional\" END", otherwise)
    }

    func test_when_onOptionalSimpleBuilder_acceptsOptionalAndNonOptionalResults() {
        let builder = `case`(int).when(1, then: stringOptional)
            .when(2, then: stringOptional)
            .when(3, then: string)
            .when(4, then: "four")
            .when(5, then: nil)
        assertSQL(
            "CASE \"int\" WHEN 1 THEN \"stringOptional\" WHEN 2 THEN \"stringOptional\" WHEN 3 THEN \"string\" " +
            "WHEN 4 THEN 'four' WHEN 5 THEN NULL END",
            builder.end
        )

        let optional: SQLite.Expression<String?> = builder.else(stringOptional)
        XCTAssertTrue(optional.asSQL().hasSuffix("WHEN 5 THEN NULL ELSE \"stringOptional\" END"))

        let column: SQLite.Expression<String?> = builder.else(string)
        XCTAssertTrue(column.asSQL().hasSuffix("WHEN 5 THEN NULL ELSE \"string\" END"))

        let value: SQLite.Expression<String?> = builder.else("many")
        XCTAssertTrue(value.asSQL().hasSuffix("WHEN 5 THEN NULL ELSE 'many' END"))
    }

    func test_case_interleavesBindingsOfValuesAndResults() {
        let expression = `case`(string).when("a", then: 1).when("b", then: 2).else(3)

        XCTAssertEqual("CASE \"string\" WHEN ? THEN ? WHEN ? THEN ? ELSE ? END", expression.template)
        XCTAssertEqual(["a", "1", "b", "2", "3"], expression.bindings.map { "\($0!)" })
    }

    // MARK: - CASE … THEN RAISE(…)

    func test_caseWhen_withRaise_buildsExpressionWithoutValue() {
        let check: SQLite.Expression<Void> = caseWhen(NEW[int] < 0, then: raise(.abort, "negative")).end
        assertSQL("CASE WHEN (\"NEW\".\"int\" < 0) THEN RAISE(ABORT, 'negative') END", check)

        let checks: SQLite.Expression<Void> = caseWhen(NEW[intOptional] < 0, then: raise(.abort, "negative"))
            .when(NEW[int] > 9, then: raise(.fail, "too large"))
            .when(NEW[intOptional] > 99, then: raise(.rollback, "far too large"))
            .else(raise(.ignore))
        assertSQL(
            "CASE WHEN (\"NEW\".\"intOptional\" < 0) THEN RAISE(ABORT, 'negative') " +
            "WHEN (\"NEW\".\"int\" > 9) THEN RAISE(FAIL, 'too large') " +
            "WHEN (\"NEW\".\"intOptional\" > 99) THEN RAISE(ROLLBACK, 'far too large') ELSE RAISE(IGNORE) END",
            checks
        )
    }

    func test_case_withRaise_buildsExpressionWithoutValue() {
        let check: SQLite.Expression<Void> = `case`(NEW[string]).when("video", then: raise(.abort, "no videos")).end
        assertSQL("CASE \"NEW\".\"string\" WHEN 'video' THEN RAISE(ABORT, 'no videos') END", check)

        let checks: SQLite.Expression<Void> = `case`(NEW[string])
            .when("video", then: raise(.abort, "no videos"))
            .when("audio", then: raise(.fail, "no audio"))
            .else(raise(.ignore))
        assertSQL(
            "CASE \"NEW\".\"string\" WHEN 'video' THEN RAISE(ABORT, 'no videos') " +
            "WHEN 'audio' THEN RAISE(FAIL, 'no audio') ELSE RAISE(IGNORE) END",
            checks
        )
    }

    func test_caseWhen_withRaise_interleavesBindingsOfConditionsAndMessages() {
        let check = caseWhen(NEW[int] < 0, then: raise(.abort, "negative")).when(NEW[int] > 9, then: raise(.abort, "large")).end

        XCTAssertEqual(
            "CASE WHEN (\"NEW\".\"int\" < ?) THEN RAISE(ABORT, ?) WHEN (\"NEW\".\"int\" > ?) THEN RAISE(ABORT, ?) END",
            check.template
        )
        XCTAssertEqual(["0", "negative", "9", "large"], check.bindings.map { "\($0!)" })
    }

    // MARK: - iif

    func test_iif_buildsExpressionWithIifFunction() {
        let x = SQLite.Expression<Int>("x")

        let size: SQLite.Expression<String> = iif(x > 1, "big", "small")
        assertSQL("iif((\"x\" > 1), 'big', 'small')", size)

        assertSQL("iif(\"bool\", \"int\", \"int\")", iif(bool, int, int))
        assertSQL("iif(\"bool\", \"int\", 0)", iif(bool, int, 0))
        assertSQL("iif(\"bool\", 1, \"int\")", iif(bool, 1, int))

        let optional: SQLite.Expression<Int?> = iif(bool, intOptional, intOptional)
        assertSQL("iif(\"bool\", \"intOptional\", \"intOptional\")", optional)
    }

    func test_iif_withOptionalCondition_buildsExpressionWithIifFunction() {
        assertSQL("iif(\"boolOptional\", 'big', 'small')", iif(boolOptional, "big", "small"))
        assertSQL("iif(\"boolOptional\", \"int\", \"int\")", iif(boolOptional, int, int))
        assertSQL("iif(\"boolOptional\", \"int\", 0)", iif(boolOptional, int, 0))
        assertSQL("iif(\"boolOptional\", 1, \"int\")", iif(boolOptional, 1, int))

        let optional: SQLite.Expression<Int?> = iif(boolOptional, intOptional, intOptional)
        assertSQL("iif(\"boolOptional\", \"intOptional\", \"intOptional\")", optional)
    }

    func test_iif_bindsConditionBeforeResults() {
        let expression = iif(int > 1, "big", "small")

        XCTAssertEqual("iif((\"int\" > ?), ?, ?)", expression.template)
        XCTAssertEqual(["1", "big", "small"], expression.bindings.map { "\($0!)" })
    }

}

class CaseExpressionIntegrationTests: SQLiteTestCase {

    let email = SQLite.Expression<String>("email")
    let age = SQLite.Expression<Int?>("age")
    let admin = SQLite.Expression<Bool>("admin")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        try insertUser("alice", age: 10)
        try insertUser("betty", age: 16, admin: true)
        try insertUser("cathy", age: 40)
        try insertUser("dave")
    }

    private func value<V: Value>(_ expression: SQLite.Expression<V>, of name: String) throws -> V {
        try db.scalar(users.select(expression).filter(email == "\(name)@example.com"))
    }

    private func value<V: Value>(_ expression: SQLite.Expression<V?>, of name: String) throws -> V.ValueType? {
        try db.scalar(users.select(expression).filter(email == "\(name)@example.com"))
    }

    func test_caseWhen_selectsFirstBranchThatHolds() throws {
        let group = caseWhen(age < 13, then: "child").when(age < 20, then: "teenager").else("adult")

        XCTAssertEqual("child", try value(group, of: "alice"))
        XCTAssertEqual("teenager", try value(group, of: "betty"))
        XCTAssertEqual("adult", try value(group, of: "cathy"))
        XCTAssertEqual("adult", try value(group, of: "dave"))
    }

    func test_caseWhen_withoutElse_isNullWhenNoBranchHolds() throws {
        let group = caseWhen(age < 13, then: "child").end

        XCTAssertEqual("child", try value(group, of: "alice"))
        XCTAssertNil(try value(group, of: "cathy"))
    }

    func test_caseWhen_withOptionalResult_selectsNull() throws {
        let years = caseWhen(admin, then: age).else(0)

        XCTAssertEqual(16, try value(years, of: "betty"))
        XCTAssertEqual(0, try value(years, of: "cathy"))
        XCTAssertNil(try value(caseWhen(email == "dave@example.com", then: age).else(0), of: "dave"))
    }

    func test_case_comparesSubjectWithEachValue() throws {
        let name = `case`(age).when(10, then: "ten").when(16, then: "sixteen").else("other")

        XCTAssertEqual("ten", try value(name, of: "alice"))
        XCTAssertEqual("sixteen", try value(name, of: "betty"))
        XCTAssertEqual("other", try value(name, of: "cathy"))
        XCTAssertEqual("other", try value(name, of: "dave"))
        XCTAssertNil(try value(`case`(age).when(10, then: "ten").end, of: "betty"))
    }

    func test_caseWhen_inSetter_updatesEachRowByItsOwnBranch() throws {
        try db.run(users.update(admin <- caseWhen(admin == true, then: false).else(true)))

        XCTAssertEqual(
            ["alice@example.com", "cathy@example.com", "dave@example.com"],
            try db.prepare(users.filter(admin).order(email)).map { $0[email] }
        )
    }

    func test_caseWhen_inFilter_bindsParametersInOrder() throws {
        let group = caseWhen(age < 13, then: "child").when(age < 20, then: "teenager").else("adult")

        XCTAssertEqual(
            ["betty@example.com"],
            try db.prepare(users.filter(group == "teenager" && email != "nobody@example.com")).map { $0[email] }
        )
    }

    func test_iif_selectsByCondition() throws {
        try XCTSkipUnless(db.satisfiesMinimumVersion(minor: 32))
        let size = iif(age > 12, "big", "small")

        XCTAssertEqual("small", try value(size, of: "alice"))
        XCTAssertEqual("big", try value(size, of: "cathy"))
        XCTAssertEqual("small", try value(size, of: "dave"))
        XCTAssertEqual(40, try value(iif(admin, 0, age ?? -1), of: "cathy"))
    }

}
