import Foundation
import XCTest
@testable import SQLite

/// F13: the `Statement.parameterCount` example of Documentation/Index.md must run with the
/// tables its section declares. "Inspecting Statements and Connection State" is a
/// subsection of "Executing Arbitrary SQL", whose `execute` example creates
/// `users (id, email, name)` and `posts (id, title, body, published_at)`. The example
/// prepares `INSERT INTO users (email, age) VALUES (?, ?)`, and SQLite rejects a column
/// list that names a column the table does not have, so `db.prepare` throws before
/// `stmt.parameterCount // 2` is reached.
///
/// The documentation example is itself the promise, so the setup, the SQL and the count
/// are read from Index.md as written. Setup is every `db.execute` call, and every
/// `db.run` call without bindings, whose argument is a string literal (single-line or
/// multi-line) and which the section shows before the example's `db.prepare`, in the
/// order shown. Any correct fix therefore passes: naming columns the table has, adding
/// the column to the section's table, or giving the example its own table in its code
/// block.
final class F13Tests: SQLiteTestCase {

    func test_F13_parameterCountExample_preparesAgainstTheTablesItsSectionCreates() throws {
        let example = try Self.parameterCountExample()
        for sql in example.setup {
            do {
                try db.execute(sql)
            } catch {
                return XCTFail("F13: SQL that \"Executing Arbitrary SQL\" runs before the parameterCount example " +
                               "threw \(error):\n\(sql)")
            }
        }

        var statement: Statement?
        XCTAssertNoThrow(statement = try db.prepare(example.sql),
                         "F13: the parameterCount example must prepare against the tables that \"Executing Arbitrary SQL\" " +
                         "declares, but db.prepare(\"\(example.sql)\") threw")
        guard let statement else { return }
        XCTAssertEqual(example.parameterCount, statement.parameterCount,
                       "F13: stmt.parameterCount must be \(example.parameterCount), as the example's comment says, " +
                       "but it is \(statement.parameterCount)")
    }

    /// A call to `db.execute`, `db.run` or `db.prepare` whose first argument is a string literal.
    private struct Call {
        let function: String
        let sql: String
        let hasMoreArguments: Bool
        let position: String.Index
    }

    /// The SQL the section runs before the example, the SQL the example passes to
    /// `db.prepare`, and the count after `stmt.parameterCount //`.
    private static func parameterCountExample() throws -> (setup: [String], sql: String, parameterCount: Int) {
        let index = try String(contentsOf: packageRoot().appendingPathComponent("Documentation/Index.md"), encoding: .utf8)
        let heading = try XCTUnwrap(index.range(of: "\n## Executing Arbitrary SQL\n"),
                                    "F13: Index.md has no section \"Executing Arbitrary SQL\"")
        let sectionEnd = index.range(of: "\n## ", range: heading.upperBound..<index.endIndex)?.lowerBound ?? index.endIndex
        let blocks = codeBlocks(in: index[heading.upperBound..<sectionEnd])

        let countPattern = try NSRegularExpression(pattern: #"parameterCount\)?\s*//\s*(?:->\s*)?(\d+)"#)
        var found: (block: Int, comment: Range<String.Index>, count: Int)?
        for (number, block) in blocks.enumerated() {
            guard let match = countPattern.firstMatch(in: block, range: NSRange(block.startIndex..., in: block)),
                  let comment = Range(match.range, in: block),
                  let digits = Range(match.range(at: 1), in: block),
                  let count = Int(block[digits]) else { continue }
            found = (number, comment, count)
            break
        }
        let example = try XCTUnwrap(found, "F13: \"Executing Arbitrary SQL\" has no `stmt.parameterCount // n` example")

        let exampleCalls = try calls(in: blocks[example.block]).filter { $0.position < example.comment.lowerBound }
        let prepare = try XCTUnwrap(exampleCalls.last { $0.function == "prepare" },
                                    "F13: no db.prepare with a string literal precedes `stmt.parameterCount`")
        let earlier = try blocks[..<example.block].flatMap { try calls(in: $0) }
            + exampleCalls.filter { $0.position < prepare.position }
        let setup = earlier.filter { $0.function != "prepare" && !$0.hasMoreArguments }.map(\.sql)
        return (setup, prepare.sql, example.count)
    }

    /// The calls to `db.execute`, `db.run` and `db.prepare` in `block` whose first argument
    /// is a string literal, in order.
    private static func calls(in block: String) throws -> [Call] {
        let pattern = try NSRegularExpression(pattern: #"(?<![A-Za-z0-9_])db\.(execute|run|prepare)\("#)
        return pattern.matches(in: block, range: NSRange(block.startIndex..., in: block)).compactMap { match in
            guard let call = Range(match.range, in: block),
                  let name = Range(match.range(at: 1), in: block),
                  let literal = stringLiteral(at: block[call.upperBound...]) else { return nil }
            let next = literal.rest.drop(while: { $0.isWhitespace }).first
            return Call(function: String(block[name]), sql: literal.value,
                        hasMoreArguments: next != ")", position: call.lowerBound)
        }
    }

    /// The contents of the fenced code blocks in `text`, in order.
    private static func codeBlocks(in text: Substring) -> [String] {
        var blocks: [String] = []
        var lines: [Substring]?
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("```") {
                if let open = lines { blocks.append(open.joined(separator: "\n")) }
                lines = lines == nil ? [] : nil
            } else {
                lines?.append(line)
            }
        }
        return blocks
    }

    /// The value of the Swift string literal, single-line or multi-line, that starts `text`
    /// after any whitespace, and the text after it; nil for anything else, and for
    /// interpolation. A multi-line literal keeps its indentation, which SQL ignores.
    private static func stringLiteral(at text: Substring) -> (value: String, rest: Substring)? {
        var rest = text.drop(while: { $0.isWhitespace })
        let delimiter = rest.hasPrefix("\"\"\"") ? "\"\"\"" : "\""
        guard rest.hasPrefix(delimiter) else { return nil }
        rest = rest.dropFirst(delimiter.count)
        var value = ""
        while let character = rest.first {
            if rest.hasPrefix(delimiter) { return (value, rest.dropFirst(delimiter.count)) }
            if character == "\n" && delimiter == "\"" { return nil }
            rest = rest.dropFirst()
            guard character == "\\" else {
                value.append(character)
                continue
            }
            guard let escaped = rest.first, let resolved = escapes[escaped] else { return nil }
            value.append(resolved)
            rest = rest.dropFirst()
        }
        return nil
    }

    private static let escapes: [Character: Character] = [
        "\\": "\\", "\"": "\"", "'": "'", "n": "\n", "t": "\t", "r": "\r", "0": "\0"
    ]

    /// The nearest directory above this file that holds Package.swift.
    private static func packageRoot(file: String = #filePath) throws -> URL {
        var url = URL(fileURLWithPath: file).deletingLastPathComponent()
        while !FileManager.default.fileExists(atPath: url.appendingPathComponent("Package.swift").path) {
            guard url.pathComponents.count > 1 else { throw CocoaError(.fileNoSuchFile) }
            url.deleteLastPathComponent()
        }
        return url
    }
}
