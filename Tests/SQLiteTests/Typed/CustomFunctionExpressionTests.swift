import XCTest
@testable import SQLite

// https://github.com/stephencelis/SQLite.swift/issues/1071
#if !(os(Linux) || os(Android))

/// `createFunction` returns a closure that builds the call expression. These tests use that
/// closure in typed queries, for every combination of optional arguments and results.
class CustomFunctionExpressionTests: SQLiteTestCase {
    private let id = SQLite.Expression<Int>("id")
    private let email = SQLite.Expression<String>("email")
    private let age = SQLite.Expression<Int?>("age")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try createUsersTable()
        try insertUser("alice", age: 30)
        try insertUser("betsy")
    }

    private func alice<V: Value>(_ expression: SQLite.Expression<V>) throws -> V {
        try db.scalar(users.select(expression).filter(id == 1))
    }

    private func betsy<V: Value>(_ expression: SQLite.Expression<V>) throws -> V {
        try db.scalar(users.select(expression).filter(id == 2))
    }

    private func alice<V: Value>(_ expression: SQLite.Expression<V?>) throws -> V.ValueType? {
        try db.scalar(users.select(expression).filter(id == 1))
    }

    private func betsy<V: Value>(_ expression: SQLite.Expression<V?>) throws -> V.ValueType? {
        try db.scalar(users.select(expression).filter(id == 2))
    }

    // MARK: - No arguments

    func test_createFunction_withNoArguments_returnsACallExpression() throws {
        let answer = try db.createFunction("answer") { () -> Int in 42 }

        XCTAssertEqual("\"answer\"()", answer().asSQL())
        XCTAssertEqual(42, try alice(answer()))
    }

    func test_createFunction_withNoArgumentsAndOptionalResult_returnsACallExpression() throws {
        let nothing = try db.createFunction("nothing") { () -> Int? in nil }

        XCTAssertEqual("\"nothing\"()", nothing().asSQL())
        XCTAssertNil(try alice(nothing()))
    }

    // MARK: - One argument

    func test_createFunction_withOneArgument_returnsACallExpression() throws {
        let shout = try db.createFunction("shout") { (text: String) -> String in text.uppercased() }

        XCTAssertEqual("\"shout\"(\"email\")", shout(email).asSQL())
        XCTAssertEqual("ALICE@EXAMPLE.COM", try alice(shout(email)))
    }

    func test_createFunction_withOneOptionalArgument_returnsACallExpression() throws {
        let orZero = try db.createFunction("or_zero") { (number: Int?) -> Int in number ?? 0 }

        XCTAssertEqual("\"or_zero\"(\"age\")", orZero(age).asSQL())
        XCTAssertEqual(30, try alice(orZero(age)))
        XCTAssertEqual(0, try betsy(orZero(age)))
    }

    func test_createFunction_withOneArgumentAndOptionalResult_returnsACallExpression() throws {
        let aliceOnly = try db.createFunction("alice_only") { (text: String) -> String? in
            text.hasPrefix("alice") ? text : nil
        }

        XCTAssertEqual("\"alice_only\"(\"email\")", aliceOnly(email).asSQL())
        XCTAssertEqual("alice@example.com", try alice(aliceOnly(email)))
        XCTAssertNil(try betsy(aliceOnly(email)))
    }

    func test_createFunction_withOneOptionalArgumentAndOptionalResult_returnsACallExpression() throws {
        let next = try db.createFunction("next") { (number: Int?) -> Int? in number.map { $0 + 1 } }

        XCTAssertEqual("\"next\"(\"age\")", next(age).asSQL())
        XCTAssertEqual(31, try alice(next(age)))
        XCTAssertNil(try betsy(next(age)))
    }

    // MARK: - Two arguments

    func test_createFunction_withTwoArguments_returnsACallExpression() throws {
        let tag = try db.createFunction("tag") { (text: String, number: Int) -> String in "\(text)#\(number)" }

        XCTAssertEqual("\"tag\"(\"email\", \"id\")", tag(email, id).asSQL())
        XCTAssertEqual("betsy@example.com#2", try betsy(tag(email, id)))
    }

    func test_createFunction_withOptionalFirstArgument_returnsACallExpression() throws {
        let plus = try db.createFunction("plus_a") { (first: Int?, second: Int) -> Int in (first ?? 100) + second }

        XCTAssertEqual("\"plus_a\"(\"age\", \"id\")", plus(age, id).asSQL())
        XCTAssertEqual(31, try alice(plus(age, id)))
        XCTAssertEqual(102, try betsy(plus(age, id)))
    }

    func test_createFunction_withOptionalSecondArgument_returnsACallExpression() throws {
        let plus = try db.createFunction("plus_b") { (first: Int, second: Int?) -> Int in first + (second ?? 100) }

        XCTAssertEqual("\"plus_b\"(\"id\", \"age\")", plus(id, age).asSQL())
        XCTAssertEqual(31, try alice(plus(id, age)))
        XCTAssertEqual(102, try betsy(plus(id, age)))
    }

    func test_createFunction_withTwoArgumentsAndOptionalResult_returnsACallExpression() throws {
        let difference = try db.createFunction("difference") { (first: Int, second: Int) -> Int? in
            first == second ? nil : first - second
        }

        XCTAssertEqual("\"difference\"(\"id\", \"id\")", difference(id, id).asSQL())
        XCTAssertNil(try alice(difference(id, id)))
        XCTAssertEqual("\"difference\"((\"id\" + 5), \"id\")", difference(id + 5, id).asSQL())
        XCTAssertEqual(5, try alice(difference(id + 5, id)))
    }

    func test_createFunction_withTwoOptionalArguments_returnsACallExpression() throws {
        let total = try db.createFunction("total_of") { (first: Int?, second: Int?) -> Int in
            (first ?? 0) + (second ?? 0)
        }

        XCTAssertEqual("\"total_of\"(\"age\", \"age\")", total(age, age).asSQL())
        XCTAssertEqual(60, try alice(total(age, age)))
        XCTAssertEqual(0, try betsy(total(age, age)))
    }

    func test_createFunction_withOptionalFirstArgumentAndOptionalResult_returnsACallExpression() throws {
        let plus = try db.createFunction("plus_c") { (first: Int?, second: Int) -> Int? in first.map { $0 + second } }

        XCTAssertEqual("\"plus_c\"(\"age\", \"id\")", plus(age, id).asSQL())
        XCTAssertEqual(31, try alice(plus(age, id)))
        XCTAssertNil(try betsy(plus(age, id)))
    }

    func test_createFunction_withOptionalSecondArgumentAndOptionalResult_returnsACallExpression() throws {
        let plus = try db.createFunction("plus_d") { (first: Int, second: Int?) -> Int? in second.map { $0 + first } }

        XCTAssertEqual("\"plus_d\"(\"id\", \"age\")", plus(id, age).asSQL())
        XCTAssertEqual(31, try alice(plus(id, age)))
        XCTAssertNil(try betsy(plus(id, age)))
    }

    func test_createFunction_withTwoOptionalArgumentsAndOptionalResult_returnsACallExpression() throws {
        let product = try db.createFunction("product") { (first: Int?, second: Int?) -> Int? in
            first.flatMap { value in second.map { value * $0 } }
        }

        XCTAssertEqual("\"product\"(\"age\", \"age\")", product(age, age).asSQL())
        XCTAssertEqual(900, try alice(product(age, age)))
        XCTAssertNil(try betsy(product(age, age)))
    }
}

#endif
