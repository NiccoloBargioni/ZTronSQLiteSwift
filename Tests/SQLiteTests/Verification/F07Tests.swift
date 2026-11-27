import XCTest
@testable import SQLite

/// F07: Documentation/Index.md, "Describing a Schema at Run Time", says that `insert(columns:_:)`
/// "copies the rows of a query into the named columns". Its example copies GALLERY into
/// "new__GALLERY", the table that the section creates one block earlier, and names only "name"
/// and "position". In that table "tool" is NOT NULL, has no default and is part of the primary
/// key. A column that the column list leaves out gets its default, NULL here
/// (https://www.sqlite.org/lang_insert.html), so the documented copy throws
/// "NOT NULL constraint failed: new__GALLERY.tool" on every GALLERY that has rows.
///
/// The test reads the SQL comments of the section (each is the SQL that the Swift call above it
/// builds), creates the copy's target as the section documents it, and runs the documented copy
/// on a GALLERY with the columns the section uses (name, tool, position, assetsImageName) and
/// two galleries of one tool. It checks the promise as written: the rows of the copy's query end
/// up in the named columns. It passes once the copy works against the documented table, whether
/// the fix names "tool" in the copy or gives "tool" a default. Each other example of the section
/// shows one call on GALLERY as it starts out (the block creates an index and drops it right
/// away), so the test does not run the examples one after another.
final class F07Tests: SQLiteTestCase {
    private let galleries = Table("GALLERY")
    private let tools = Table("TOOL")
    private let nameColumn = SQLite.Expression<String>("name")
    private let tool = SQLite.Expression<String>("tool")
    private let position = SQLite.Expression<Int>("position")
    private let assetsImageName = SQLite.Expression<String?>("assetsImageName")

    override func setUpWithError() throws {
        try super.setUpWithError()

        try db.run(tools.create { t in t.column(nameColumn, primaryKey: true) })
        try db.run(galleries.create { t in
            t.column(nameColumn)
            t.column(tool)
            t.column(position)
            t.column(assetsImageName)
        })
        try db.run(tools.insert(nameColumn <- "wrench"))
        try db.run(galleries.insert(nameColumn <- "Attic", tool <- "wrench", position <- 1, assetsImageName <- "attic.png"))
        try db.run(galleries.insert(nameColumn <- "Cellar", tool <- "wrench", position <- 2, assetsImageName <- nil))
    }

    /// Run on the table that the section creates for it, the documented copy must copy the rows
    /// of its query. Today it throws "NOT NULL constraint failed: new__GALLERY.tool".
    func test_F07_documentedCopy_copiesTheRowsOfItsQueryIntoTheDocumentedTable() throws {
        let statements = try documentedStatements()
        let copy = try XCTUnwrap(statements.first { $0.hasPrefix("INSERT INTO ") && $0.contains(" SELECT ") },
                                 "F07: the section must show insert(columns:_:); it shows \(statements)")
        let (target, columns, query) = try parts(ofCopy: copy)
        guard let create = statements.first(where: { creates(target, $0) }) else {
            return // The copy goes into a table that the section does not define, so it cannot contradict it.
        }
        try db.run(create)

        let selected = try rows(query)
        XCTAssertFalse(selected.isEmpty, "F07: the query of \(copy) must select rows of GALLERY")
        do {
            try db.run(copy)
        } catch {
            return XCTFail("F07: the documented copy must copy the \(selected.count) rows of its query into the table "
                           + "that the section creates as \(create); \(copy) threw \(error)")
        }
        XCTAssertEqual(selected.sorted(), try rows("SELECT \(columns) FROM \(target)").sorted(),
                       "F07: after \(copy), the columns \(columns) of \(target) must hold the rows of its query")
    }

    // MARK: - Helpers

    /// The SQL that the comments in the code blocks of the section show, one string per
    /// statement, in the order written. A statement starts at a comment that begins with an
    /// SQL keyword. Indented comment lines under it, one that begins with ")", and the SELECT
    /// of an INSERT continue it.
    private func documentedStatements() throws -> [String] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Verification
            .deletingLastPathComponent() // SQLiteTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repository root
            .appendingPathComponent("Documentation/Index.md")
        let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
        let heading = "### Describing a Schema at Run Time"
        let start = try XCTUnwrap(lines.firstIndex(of: heading), "F07: \(url.path) has no section \(heading)")
        let keywords = ["ALTER", "CREATE", "DELETE", "DROP", "INSERT", "PRAGMA", "REPLACE", "SELECT", "UPDATE", "WITH"]

        var statements: [String] = []
        var inCode = false
        var continuing = false
        for line in lines[(start + 1)...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !inCode && (line.hasPrefix("## ") || line.hasPrefix("### ")) { break }
            if trimmed.hasPrefix("```") {
                inCode.toggle()
                continuing = false
                continue
            }
            guard inCode, trimmed.hasPrefix("// ") else {
                continuing = false
                continue
            }
            let comment = String(trimmed.dropFirst(3))
            let selectOfInsert = continuing && comment.hasPrefix("SELECT ")
                && statements[statements.count - 1].hasPrefix("INSERT ")
                && !statements[statements.count - 1].contains(" SELECT ")
            if !selectOfInsert && keywords.contains(where: { comment.hasPrefix($0 + " ") }) {
                statements.append(comment)
                continuing = true
            } else if continuing && (selectOfInsert || comment.hasPrefix(" ") || comment.hasPrefix(")")) {
                statements[statements.count - 1] += " " + comment.trimmingCharacters(in: .whitespaces)
            } else {
                continuing = false
            }
        }
        return statements
    }

    /// The target table, the column list and the query of `INSERT INTO t (columns) SELECT ...`.
    private func parts(ofCopy copy: String) throws -> (target: String, columns: String, query: String) {
        let afterInto = copy.dropFirst("INSERT INTO ".count)
        let open = try XCTUnwrap(afterInto.firstIndex(of: "("), "F07: \(copy) names no columns")
        let close = try XCTUnwrap(afterInto[open...].firstIndex(of: ")"), "F07: \(copy) names no columns")
        return (afterInto[..<open].trimmingCharacters(in: .whitespaces),
                String(afterInto[afterInto.index(after: open)..<close]),
                afterInto[afterInto.index(after: close)...].trimmingCharacters(in: .whitespaces))
    }

    /// Whether `statement` is the CREATE TABLE of `table`.
    private func creates(_ table: String, _ statement: String) -> Bool {
        guard statement.hasPrefix("CREATE "), let open = statement.firstIndex(of: "(") else { return false }
        let head = statement[..<open]
        return head.contains(" TABLE ") && head.hasSuffix(" \(table) ")
    }

    /// The rows of `query`, each as its values joined by "|".
    private func rows(_ query: String) throws -> [String] {
        try db.prepare(query).map { row in
            row.map { $0.map { "\($0)" } ?? "NULL" }.joined(separator: "|")
        }
    }
}
