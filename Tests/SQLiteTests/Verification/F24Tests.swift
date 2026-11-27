import Foundation
import XCTest
@testable import SQLite

// F24: the fork documents its new `Statement.parameterCount` by saying that `bind` traps
// when it is given a different number of values than the statement expects. The list
// form of `bind` is upstream's, frozen by ground rule 2 of the fork plan, and it returns
// early for an empty list (`if values.isEmpty { return self }`): it neither traps nor
// binds, so the statement runs with the values bound before, and NULL for a parameter
// that was never bound (https://sqlite.org/c3ref/bind_blob.html: "Unbound parameters are
// interpreted as NULL." and "Bindings are not cleared by the sqlite3_reset() routine.").
// Only a non-empty list of a different length traps. The documentation text is the
// promise under test here, so each test checks the behaviour first and then reads one of
// the two texts. A text passes when it makes no trap claim, or when it names the
// exception in any common wording ("an empty list", "a non-empty list", "without values",
// "one or more values", ...), wherever in the doc comment or the Markdown item it does so.
final class F24Tests: SQLiteTestCase {

    func test_F24_parameterCountDocComment_saysThatAnEmptyListDoesNotTrap() throws {
        let happened = try bindAnEmptyList()
        let comment = try Self.docComment(above: "var parameterCount", in: "Sources/SQLite/Core/Statement.swift")
        XCTAssertTrue(Self.allowsForTheEmptyList(comment),
                      "F24: the parameterCount doc comment says bind traps on a different number of values "
                        + "and does not name the empty-list exception, but \(happened). The comment reads: \(comment)")
    }

    func test_F24_indexMarkdown_saysThatAnEmptyListDoesNotTrap() throws {
        let happened = try bindAnEmptyList()
        let item = try Self.markdownItem(startingWith: "`Statement.parameterCount`", in: "Documentation/Index.md")
        XCTAssertTrue(Self.allowsForTheEmptyList(item),
                      "F24: Documentation/Index.md says bind traps on a different number of values "
                        + "and does not name the empty-list exception, but \(happened). The item reads: \(item)")
    }

    // MARK: - Helpers

    /// Runs upstream's `bind(_ values: [Binding?])` with an empty list on statements that
    /// expect two parameters, as a caller would whose SQL and bindings come from data.
    private func bindAnEmptyList() throws -> String {
        let noValues: [Binding?] = []

        let fresh = try db.prepare("SELECT ? IS NULL AND ? IS NULL")
        XCTAssertEqual(2, fresh.parameterCount,
                       "F24: `SELECT ? IS NULL AND ? IS NULL` expects 2 parameters, parameterCount is \(fresh.parameterCount)")
        let bothNull = try fresh.bind(noValues).scalar() as? Int64
        XCTAssertEqual(1, bothNull,
                       "F24: after bind([]) on a new statement both parameters are NULL, "
                         + "`? IS NULL AND ? IS NULL` gave \(String(describing: bothNull))")

        let reused = try db.prepare("SELECT ?, ?")
        XCTAssertEqual(2, reused.parameterCount)
        XCTAssertEqual(1, try reused.bind(1, 2).scalar() as? Int64)
        let kept = try reused.bind(noValues).scalar() as? Int64
        XCTAssertEqual(1, kept,
                       "F24: after bind(1, 2), bind([]) keeps the earlier values, `SELECT ?, ?` gave \(String(describing: kept))")

        return "bind([]) on statements with parameterCount 2 returned without trapping: on a new statement both "
            + "parameters were NULL (`? IS NULL AND ? IS NULL` gave \(bothNull.map { "\($0)" } ?? "nil")), and after "
            + "bind(1, 2) the earlier values stayed bound (`SELECT ?, ?` gave \(kept.map { "\($0)" } ?? "nil"))"
    }

    /// A text that says `bind` traps on a different number of values is accurate only when
    /// it also names the exception: an empty list neither traps nor binds.
    private static func allowsForTheEmptyList(_ text: String) -> Bool {
        let lowered = text.lowercased()
        let claimsATrap = ["trap", "fatalerror", "fatal error", "crash"].contains { lowered.contains($0) }
        let namesTheException = [
            "empty", // an empty list, a non-empty list, nonempty, isEmpty
            "no value", "zero value", "0 value", "without value", "without any value",
            "no argument", "zero argument", "without argument", "without any argument",
            "no binding", "zero binding",
            "one or more", "at least one", "non-zero", "nonzero",
            "[]",
        ].contains { lowered.contains($0) }
        return !claimsATrap || namesTheException
    }

    /// The `///` comment directly above the line that contains `declaration` (skipping
    /// attributes such as `@available`), on one line.
    private static func docComment(above declaration: String, in path: String) throws -> String {
        let lines = try contents(of: path).components(separatedBy: "\n")
        let declarationLine = try XCTUnwrap(lines.firstIndex { $0.contains(declaration) },
                                            "F24: \(path) no longer contains \(declaration)")
        var end = declarationLine
        while end > 0, lines[end - 1].trimmingCharacters(in: .whitespaces).hasPrefix("@") { end -= 1 }
        var start = end
        while start > 0, lines[start - 1].trimmingCharacters(in: .whitespaces).hasPrefix("///") { start -= 1 }
        return normalized(lines[start..<end].joined(separator: " ").replacingOccurrences(of: "///", with: " "))
    }

    /// The whole Markdown list item that starts with `opening`, including its code block and
    /// any text after it, up to the next item of the same list or the next heading, on one line.
    private static func markdownItem(startingWith opening: String, in path: String) throws -> String {
        let text = try contents(of: path)
        let start = try XCTUnwrap(text.range(of: opening), "F24: \(path) no longer contains \(opening)")
        let rest = start.upperBound..<text.endIndex
        let end = ["\n  - ", "\n#"].compactMap { text.range(of: $0, range: rest)?.lowerBound }.min() ?? text.endIndex
        return normalized(String(text[start.lowerBound..<end]))
    }

    private static func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Reads a file of this repository, found by walking up from this test file.
    private static func contents(of path: String, testFile: String = #filePath) throws -> String {
        var directory = URL(fileURLWithPath: testFile).deletingLastPathComponent()
        while !FileManager.default.fileExists(atPath: directory.appendingPathComponent(path).path) {
            guard directory.pathComponents.count > 1 else { throw CocoaError(.fileNoSuchFile) }
            directory.deleteLastPathComponent()
        }
        return try String(contentsOf: directory.appendingPathComponent(path), encoding: .utf8)
    }
}
