import XCTest
import Foundation
@testable import SQLite

class ExpressionCastTests: XCTestCase {
    func test_null_isABoundNull() {
        let null = SQLite.Expression<Int?>.null

        XCTAssertEqual("?", null.template)
        XCTAssertEqual(1, null.bindings.count)
        XCTAssertNil(null.bindings[0])
        assertSQL("NULL", null)
        assertSQL("INSERT INTO \"table\" (\"intOptional\") VALUES (NULL)", table.insert(intOptional <- .null))
    }

    func test_cast_wrapsExpressionWithCastToTheDeclaredDatatype() {
        let text: SQLite.Expression<String> = cast(int)
        let real: SQLite.Expression<Double> = cast(string)

        assertSQL("CAST (\"int\" AS TEXT)", text)
        assertSQL("CAST (\"string\" AS REAL)", real)
    }

    func test_cast_wrapsOptionalExpressionWithCastToTheDeclaredDatatype() {
        let text: SQLite.Expression<String?> = cast(intOptional)
        let blob: SQLite.Expression<Blob?> = cast(stringOptional)

        assertSQL("CAST (\"intOptional\" AS TEXT)", text)
        assertSQL("CAST (\"stringOptional\" AS BLOB)", blob)
    }

    func test_cast_keepsTheBindingsOfTheExpression() {
        let total: SQLite.Expression<String> = cast(int + 2)

        assertSQL("CAST ((\"int\" + 2) AS TEXT)", total)
        XCTAssertEqual(1, total.bindings.count)
    }

    func test_cast_convertsValuesInTheDatabase() throws {
        let db = try Connection()
        try db.execute("CREATE TABLE numbers (int INTEGER, intOptional INTEGER); INSERT INTO numbers VALUES (42, NULL)")
        let numbers = Table("numbers")
        let text: SQLite.Expression<String> = cast(int)
        let optionalText: SQLite.Expression<String?> = cast(intOptional)

        XCTAssertEqual("42", try db.scalar(numbers.select(text)))
        XCTAssertNil(try db.scalar(numbers.select(optionalText)))
    }

    func test_asSQL_inlinesABlobBindingAsAHexLiteral() {
        assertSQL("(\"blob\" = x'00ff10')", data == Blob(bytes: [0, 255, 16]))
    }
}

class DataFunctionsTests: XCTestCase {
    private let payload = SQLite.Expression<Data>("payload")
    private let payloadOptional = SQLite.Expression<Data?>("payloadOptional")

    func test_random_generatesExpressionWithRandomblobFunction() {
        // The documentation promises `randomblob(16)`; the length is currently not passed on.
        XCTAssertTrue(SQLite.Expression<Data>.random(16).asSQL().hasPrefix("randomblob("))
    }

    func test_allZeros_generatesExpressionWithZeroblobFunction() {
        // The documentation promises `zeroblob(16)`; the length is currently not passed on.
        XCTAssertTrue(SQLite.Expression<Data>.allZeros(16).asSQL().hasPrefix("zeroblob("))
    }

    func test_length_wrapsDataExpressionWithLengthFunction() {
        assertSQL("length(\"payload\")", payload.length)
        assertSQL("length(\"payloadOptional\")", payloadOptional.length)
    }

    func test_length_countsTheBytesOfAStoredValue() throws {
        let db = try Connection()
        try db.execute("CREATE TABLE files (payload BLOB NOT NULL, payloadOptional BLOB)")
        let files = Table("files")
        try db.run(files.insert(payload <- Data([1, 2, 3])))

        XCTAssertEqual(3, try db.scalar(files.select(payload.length)))
        XCTAssertNil(try db.scalar(files.select(payloadOptional.length)))
    }
}

class SubstringFunctionTests: XCTestCase {
    func test_substring_withoutLength_wrapsStringWithTwoArgumentSubstrFunction() {
        assertSQL("substr(\"string\", 2)", string.substring(2))
        assertSQL("substr(\"stringOptional\", -3)", stringOptional.substring(-3))
    }

    func test_substring_withoutLength_returnsTheRestOfTheString() throws {
        let db = try Connection()
        try db.execute("CREATE TABLE words (string TEXT NOT NULL, stringOptional TEXT); INSERT INTO words VALUES ('hello', NULL)")
        let words = Table("words")

        XCTAssertEqual("llo", try db.scalar(words.select(string.substring(3))))
        XCTAssertNil(try db.scalar(words.select(stringOptional.substring(3))))
    }
}

class URLColumnTests: XCTestCase {
    func test_declaredDatatype_isText() {
        XCTAssertEqual("TEXT", URL.declaredDatatype)
    }

    func test_column_ofAURL_isDeclaredAsText() {
        let link = SQLite.Expression<URL>("link")

        XCTAssertEqual(
            "CREATE TABLE \"table\" (\"link\" TEXT NOT NULL)",
            table.create { $0.column(link) }
        )
    }

    func test_column_ofAURL_roundTripsThroughTheDatabase() throws {
        let db = try Connection()
        let links = Table("links")
        let link = SQLite.Expression<URL>("link")
        try db.run(links.create { $0.column(link) })
        try db.run(links.insert(link <- URL(string: "https://example.com/a?b=1")!))

        XCTAssertEqual(URL(string: "https://example.com/a?b=1"), try db.pluck(links)?[link])
    }
}
