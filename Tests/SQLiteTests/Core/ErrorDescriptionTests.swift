import XCTest
import Foundation
@testable import SQLite

class QueryErrorTests: XCTestCase {
    func test_description_namesTheMissingTable() {
        XCTAssertEqual("No such table: users", QueryError.noSuchTable(name: "users").description)
    }

    func test_description_namesTheMissingColumnAndTheKnownOnes() {
        XCTAssertEqual("No such column `age` in columns [\"email\", \"id\"]",
                       QueryError.noSuchColumn(name: "age", columns: ["email", "id"]).description)
    }

    func test_description_namesTheAmbiguousColumnAndItsCandidates() {
        XCTAssertEqual("Ambiguous column `id` (please disambiguate: [\"a.id\", \"b.id\"])",
                       QueryError.ambiguousColumn(name: "id", similar: ["a.id", "b.id"]).description)
    }

    func test_description_namesTheColumnThatWasNull() {
        XCTAssertEqual("Unexpected null value for column `age`",
                       QueryError.unexpectedNullValue(name: "age").description)
    }

    func test_description_isWhatAFailedRowLookupReports() throws {
        let db = try Connection()
        try db.execute("CREATE TABLE users (id INTEGER PRIMARY KEY, age INTEGER); INSERT INTO users (id) VALUES (1)")
        let row = try XCTUnwrap(try db.pluck(Table("users")))

        XCTAssertThrowsError(try row.get(SQLite.Expression<Int>("age"))) { error in
            XCTAssertEqual("Unexpected null value for column `\"age\"`", "\(error)")
        }
        XCTAssertThrowsError(try row.get(SQLite.Expression<Int>("height"))) { error in
            XCTAssertEqual("No such column `\"height\"` in columns [\"\\\"age\\\"\", \"\\\"id\\\"\"]", "\(error)")
        }
    }
}

class ResultDescriptionTests: XCTestCase {
    func test_description_ofAnExtendedError_containsTheExtendedCode() throws {
        let db = try Connection()
        db.usesExtendedErrorCodes = true
        try db.execute("CREATE TABLE items (id INTEGER PRIMARY KEY); INSERT INTO items VALUES (1)")

        XCTAssertThrowsError(try db.run("INSERT INTO items VALUES (1)")) { error in
            // SQLITE_CONSTRAINT_PRIMARYKEY
            XCTAssertEqual("UNIQUE constraint failed: items.id (extended code: 1555)", "\(error)")
        }
    }

    func test_description_ofAnExtendedErrorValue_containsItsMessageAndCode() {
        XCTAssertEqual("disk I/O error (extended code: 266)",
                       Result.extendedError(message: "disk I/O error", extendedCode: 266).description)
    }
}

class URIQueryParameterTests: XCTestCase {
    func test_description_isTheQueryItem() {
        XCTAssertEqual("cache=shared", URIQueryParameter.cache(.shared).description)
        XCTAssertEqual("immutable=1", URIQueryParameter.immutable(true).description)
        XCTAssertEqual("modeOf=other.sqlite3", URIQueryParameter.modeOf("other.sqlite3").description)
        XCTAssertEqual("mode=ro", URIQueryParameter.mode(.readOnly).description)
        XCTAssertEqual("nolock=0", URIQueryParameter.nolock(false).description)
        XCTAssertEqual("psow=1", URIQueryParameter.powersafeOverwrite(true).description)
        XCTAssertEqual("vfs=unix-none", URIQueryParameter.vfs("unix-none").description)
    }
}
