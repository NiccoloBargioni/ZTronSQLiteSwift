import XCTest
import Foundation
@testable import SQLite

/// A coding key that accepts any column name.
private struct AnyKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        nil
    }
}

private struct Int8Box: Codable { let value: Int8 }
private struct Int16Box: Codable { let value: Int16 }
private struct Int32Box: Codable { let value: Int32 }
private struct UIntBox: Codable { let value: UInt }
private struct UInt8Box: Codable { let value: UInt8 }
private struct UInt16Box: Codable { let value: UInt16 }
private struct UInt32Box: Codable { let value: UInt32 }
private struct UInt64Box: Codable { let value: UInt64 }

private struct Int64Box: Codable, Equatable {
    let value: Int64
    let optional: Int64?
}

private struct DataBox: Codable, Equatable {
    let value: Data
    let optional: Data?
}

private struct Inner: Codable, Equatable {
    let name: String
}

private struct Outer: Codable, Equatable {
    let inner: Inner
}

/// Encodes an explicit `NULL`, which synthesized conformances never do.
private struct ExplicitNil: Encodable {
    enum CodingKeys: String, CodingKey {
        case note
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeNil(forKey: .note)
    }
}

/// Reads what the keyed container reports about the row, instead of the row's values.
private struct KeyInspector: Decodable {
    let keys: [String]
    let containsEmail: Bool
    let containsAge: Bool
    let containsMissing: Bool
    let emailIsNil: Bool
    let ageIsNil: Bool

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyKey.self)
        let email = AnyKey(stringValue: "email")!
        let age = AnyKey(stringValue: "age")!
        keys = container.allKeys.map(\.stringValue)
        containsEmail = container.contains(email)
        containsAge = container.contains(age)
        containsMissing = container.contains(AnyKey(stringValue: "missing")!)
        emailIsNil = try container.decodeNil(forKey: email)
        ageIsNil = try container.decodeNil(forKey: age)
    }
}

/// Asks the decoder for the container named in `userInfo`.
private struct ContainerProbe: Decodable {
    static let request = CodingUserInfoKey(rawValue: "request")!

    init(from decoder: Decoder) throws {
        let key = AnyKey(stringValue: "value")!
        switch decoder.userInfo[ContainerProbe.request] as? String {
        case "nestedKeyed":
            _ = try decoder.container(keyedBy: AnyKey.self).nestedContainer(keyedBy: AnyKey.self, forKey: key)
        case "nestedUnkeyed":
            _ = try decoder.container(keyedBy: AnyKey.self).nestedUnkeyedContainer(forKey: key)
        case "super":
            _ = try decoder.container(keyedBy: AnyKey.self).superDecoder()
        case "superForKey":
            _ = try decoder.container(keyedBy: AnyKey.self).superDecoder(forKey: key)
        case "unkeyed":
            _ = try decoder.unkeyedContainer()
        default:
            _ = try decoder.singleValueContainer()
        }
    }
}

private func row(_ value: Binding?) -> Row {
    Row(["\"value\"": 0], [value])
}

class CodingTests: XCTestCase {
    // MARK: - Encoding

    func test_insert_encodable_withOnConflict_compilesInsertOrExpression() throws {
        let insert = try table.insert(or: .replace, encodable: Int64Box(value: 7, optional: nil),
                                      otherSetters: [SQLite.Expression<Int>("id") <- 1])

        assertSQL("INSERT OR REPLACE INTO \"table\" (\"value\", \"id\") VALUES (7, 1)", insert)
    }

    func test_insert_encodable_encodesInt64() throws {
        let insert = try table.insert(Int64Box(value: 7, optional: 9))

        assertSQL("INSERT INTO \"table\" (\"value\", \"optional\") VALUES (7, 9)", insert)
    }

    func test_insert_encodable_encodesData() throws {
        let insert = try table.insert(DataBox(value: Data([1, 2, 3]), optional: nil))

        assertSQL("INSERT INTO \"table\" (\"value\") VALUES (x'010203')", insert)
    }

    func test_insert_encodable_encodesExplicitNil() throws {
        let insert = try table.insert(ExplicitNil())

        assertSQL("INSERT INTO \"table\" (\"note\") VALUES (NULL)", insert)
    }

    func test_insertMany_encodables_withTheSameColumns_compilesOneInsert() throws {
        let insert = try table.insertMany([Int64Box(value: 1, optional: 2), Int64Box(value: 3, optional: 4)])

        assertSQL("INSERT INTO \"table\" (\"value\", \"optional\") VALUES (1, 2), (3, 4)", insert)
    }

    func test_insert_encodable_refusesUnsupportedIntegerWidths() {
        assertEncodingFails("encoding an Int8 is not supported", Int8Box(value: 1))
        assertEncodingFails("encoding an Int16 is not supported", Int16Box(value: 1))
        assertEncodingFails("encoding an Int32 is not supported", Int32Box(value: 1))
        assertEncodingFails("encoding an UInt is not supported", UIntBox(value: 1))
        assertEncodingFails("encoding an UInt8 is not supported", UInt8Box(value: 1))
        assertEncodingFails("encoding an UInt16 is not supported", UInt16Box(value: 1))
        assertEncodingFails("encoding an UInt32 is not supported", UInt32Box(value: 1))
        assertEncodingFails("encoding an UInt64 is not supported", UInt64Box(value: 1))
    }

    private func assertEncodingFails(_ message: String, _ encodable: Encodable,
                                     file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try table.insert(encodable), file: file, line: line) { error in
            guard case EncodingError.invalidValue(_, let context) = error else {
                return XCTFail("unexpected error: \(error)", file: file, line: line)
            }
            XCTAssertEqual(message, context.debugDescription, file: file, line: line)
        }
    }

    // MARK: - Decoding

    func test_decode_readsInt64() throws {
        let row = Row(["\"value\"": 0, "\"optional\"": 1], [Int64(7), Int64(9)])
        XCTAssertEqual(Int64Box(value: 7, optional: 9), try row.decode())
        XCTAssertEqual(Int64Box(value: 7, optional: nil), try Row(["\"value\"": 0], [Int64(7)]).decode())
    }

    func test_decode_readsData() throws {
        let row = Row(["\"value\"": 0, "\"optional\"": 1], [Blob(bytes: [1, 2, 3]), Blob(bytes: [4])])
        XCTAssertEqual(DataBox(value: Data([1, 2, 3]), optional: Data([4])), try row.decode())
        XCTAssertEqual(DataBox(value: Data([1, 2, 3]), optional: nil),
                       try Row(["\"value\"": 0], [Blob(bytes: [1, 2, 3])]).decode())
    }

    func test_decode_readsANestedTypeFromJSON() throws {
        let row = Row(["\"inner\"": 0], ["{\"name\":\"nested\"}"])
        XCTAssertEqual(Outer(inner: Inner(name: "nested")), try row.decode())
    }

    func test_decode_failsWhenANestedTypeIsNull() {
        XCTAssertThrowsError(try Row(["\"inner\"": 0], [nil]).decode() as Outer) { error in
            guard case DecodingError.typeMismatch(_, let context) = error else {
                return XCTFail("unexpected error: \(error)")
            }
            XCTAssertEqual("an unsupported type was found", context.debugDescription)
        }
    }

    func test_decode_refusesUnsupportedIntegerWidths() {
        assertDecodingFails("decoding an Int8 is not supported", Int8Box.self)
        assertDecodingFails("decoding an Int16 is not supported", Int16Box.self)
        assertDecodingFails("decoding an Int32 is not supported", Int32Box.self)
        assertDecodingFails("decoding an UInt is not supported", UIntBox.self)
        assertDecodingFails("decoding an UInt8 is not supported", UInt8Box.self)
        assertDecodingFails("decoding an UInt16 is not supported", UInt16Box.self)
        assertDecodingFails("decoding an UInt32 is not supported", UInt32Box.self)
        assertDecodingFails("decoding an UInt64 is not supported", UInt64Box.self)
    }

    private func assertDecodingFails<T: Decodable>(_ message: String, _ type: T.Type,
                                                   file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try row(Int64(1)).decode() as T, file: file, line: line) { error in
            guard case DecodingError.typeMismatch(_, let context) = error else {
                return XCTFail("unexpected error: \(error)", file: file, line: line)
            }
            XCTAssertEqual(message, context.debugDescription, file: file, line: line)
        }
    }

    func test_decode_reportsWhichColumnsHaveValues() throws {
        let row = Row(["\"email\"": 0, "\"age\"": 1], ["alice@example.com", nil])
        let inspector: KeyInspector = try row.decode()

        XCTAssertEqual(["age", "email"],
                       inspector.keys.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }.sorted())
        XCTAssertTrue(inspector.containsEmail)
        XCTAssertFalse(inspector.containsAge)
        XCTAssertFalse(inspector.containsMissing)
        XCTAssertFalse(inspector.emailIsNil)
        XCTAssertTrue(inspector.ageIsNil)
    }

    func test_decode_refusesContainersOtherThanAKeyedOne() {
        assertContainerFails("decoding nested containers is not supported", "nestedKeyed")
        assertContainerFails("decoding unkeyed containers is not supported", "nestedUnkeyed")
        assertContainerFails("decoding super encoders containers is not supported", "super")
        assertContainerFails("decoding super decoders is not supported", "superForKey")
        assertContainerFails("decoding an unkeyed container is not supported", "unkeyed")
        assertContainerFails("decoding a single value container is not supported", "singleValue")
    }

    private func assertContainerFails(_ message: String, _ request: String,
                                      file: StaticString = #filePath, line: UInt = #line) {
        let userInfo: [CodingUserInfoKey: Any] = [ContainerProbe.request: request]
        XCTAssertThrowsError(try row("x").decode(userInfo: userInfo) as ContainerProbe, file: file, line: line) { error in
            guard case DecodingError.dataCorrupted(let context) = error else {
                return XCTFail("unexpected error: \(error)", file: file, line: line)
            }
            XCTAssertEqual(message, context.debugDescription, file: file, line: line)
        }
    }
}

class CodingIntegrationTests: SQLiteTestCase {
    private let boxes = Table("boxes")

    override func setUpWithError() throws {
        try super.setUpWithError()
        try db.execute("CREATE TABLE boxes (value BLOB NOT NULL, optional BLOB, inner TEXT)")
    }

    func test_insert_encodable_roundTripsDataThroughTheDatabase() throws {
        let stored = DataBox(value: Data([0, 255, 16]), optional: Data([7]))
        try db.run(boxes.insert(stored))
        try db.run(boxes.insert(DataBox(value: Data([1]), optional: nil)))

        let decoded: [DataBox] = try db.prepare(boxes.order(rowid)).map { try $0.decode() }

        XCTAssertEqual([stored, DataBox(value: Data([1]), optional: nil)], decoded)
    }

    func test_insert_encodable_roundTripsANestedTypeThroughTheDatabase() throws {
        let nested = Table("nested")
        try db.execute("CREATE TABLE nested (inner TEXT NOT NULL)")
        try db.run(nested.insert(Outer(inner: Inner(name: "kept"))))

        let row = try XCTUnwrap(try db.pluck(nested))
        let decoded: Outer = try row.decode()

        XCTAssertEqual("{\"name\":\"kept\"}", try db.scalar("SELECT inner FROM nested") as? String)
        XCTAssertEqual(Outer(inner: Inner(name: "kept")), decoded)
    }

    func test_insert_encodable_withOnConflict_replacesTheConflictingRow() throws {
        let keyed = Table("keyed")
        try db.execute("CREATE TABLE keyed (value INTEGER PRIMARY KEY, optional INTEGER)")
        try db.run(keyed.insert(Int64Box(value: 1, optional: 10)))
        try db.run(keyed.insert(or: .replace, encodable: Int64Box(value: 1, optional: 20)))

        let decoded: [Int64Box] = try db.prepare(keyed).map { try $0.decode() }

        XCTAssertEqual([Int64Box(value: 1, optional: 20)], decoded)
    }
}
