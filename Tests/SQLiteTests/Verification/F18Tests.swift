import Foundation
import XCTest
@testable import SQLite

/// F18: the `///` doc of `RaiseAction.ignore` (Sources/SQLite/Typed/Trigger.swift) says that it "Skips
/// the rest of the trigger and the change of the current row, without an error", whatever the timing of
/// the trigger. That holds only in a BEFORE trigger. SQLite documents that on RAISE(IGNORE) "No database
/// changes are rolled back" (https://www.sqlite.org/lang_createtrigger.html#raise): an AFTER trigger runs
/// once the row has been changed, so the change is kept and only the rest of the trigger is skipped.
///
/// SQLite cannot be made to match the doc, so the doc is what must change. The test first pins what
/// SQLite does for an INSERT, an UPDATE and a DELETE in both timings (those assertions pass today and
/// after the fix), then reads the doc from the source file. A sentence of the doc that speaks of a change
/// of the row must say which triggers it holds for: the doc names a timing (BEFORE or AFTER), or the
/// sentence says whether the change has been made (yet, already). No other wording is required, and a
/// doc that says nothing about the change of the row passes. That assertion fails until the doc is fixed.
final class F18Tests: SQLiteTestCase {

    private enum Event: String, CaseIterable {
        case insert = "INSERT", update = "UPDATE", delete = "DELETE"

        var trigger: TriggerEvent {
            switch self {
            case .insert: .insert
            case .update: .update()
            case .delete: .delete
            }
        }

        /// What LABEL holds when the change of the row is skipped, and when it is made.
        var labels: (skipped: [String], made: [String]) {
            switch self {
            case .insert: ([], ["sunset"])
            case .update: (["sunset"], ["dawn"])
            case .delete: (["sunset"], [])
            }
        }
    }

    private let labels = Table("LABEL")
    private let logs = Table("LOG")
    private let label = SQLite.Expression<String>("label")
    private let message = SQLite.Expression<String>("message")

    func test_F18_docOfIgnore_limitsSkippedRowChangeToBeforeTriggers() throws {
        // What SQLite does: both timings skip the rest of the trigger, but only BEFORE skips the change of the row.
        var observed: [String] = []
        for event in Event.allCases {
            let before = try change(event, underIgnoreTrigger: .before)
            let after = try change(event, underIgnoreTrigger: .after)
            XCTAssertEqual(event.labels.skipped, before.labels,
                           "F18: RAISE(IGNORE) in a BEFORE \(event.rawValue) trigger did not skip the change of the row")
            XCTAssertEqual(event.labels.made, after.labels,
                           "F18: RAISE(IGNORE) in an AFTER \(event.rawValue) trigger undid the change of the row")
            XCTAssertEqual([], before.logs + after.logs,
                           "F18: RAISE(IGNORE) did not skip the rest of a \(event.rawValue) trigger")
            observed.append("\(event.rawValue): LABEL=\(before.labels) under BEFORE, \(after.labels) under AFTER")
        }

        let doc = try docOfIgnore()
        let namesTiming = matches(doc, #"\b(before|after)\b"#)
        let unqualified = sentences(of: doc).filter { sentence in
            matches(sentence, #"\brows?\b"#) && matches(sentence, #"\b(chang|insert|updat|delet)\w*"#)
                && !namesTiming && !matches(sentence, #"\b(yet|already)\b"#)
        }
        XCTAssertEqual(
            [], unqualified,
            "F18: the doc of RaiseAction.ignore says \"\(doc)\" for every trigger, but RAISE(IGNORE) skipped the " +
            "change of the row only in a BEFORE trigger, and an AFTER trigger kept it (\(observed.joined(separator: "; "))). " +
            "The doc must limit the skipped change of the row to BEFORE triggers."
        )
    }

    /// Creates LABEL and LOG afresh (LABEL holds "sunset" unless the event is an INSERT), adds a trigger of
    /// the timing on the event whose body is `SELECT RAISE(IGNORE); INSERT INTO "LOG" …`, runs one statement
    /// of the event on LABEL and returns what both tables hold.
    private func change(_ event: Event, underIgnoreTrigger timing: TriggerTiming) throws -> (labels: [String], logs: [String]) {
        try db.run(labels.drop(ifExists: true))
        try db.run(logs.drop(ifExists: true))
        try db.run(labels.create { t in t.column(label) })
        try db.run(logs.create { t in t.column(message) })
        if event != .insert {
            try db.run(labels.insert(label <- "sunset"))
        }
        try db.run(labels.createTrigger("ignore_row", timing, event.trigger) {
            raise(.ignore)
            logs.insert(message <- "not reached")
        })

        switch event {
        case .insert: try db.run(labels.insert(label <- "sunset"))
        case .update: try db.run(labels.update(label <- "dawn"))
        case .delete: try db.run(labels.delete())
        }
        return (try db.prepare(labels).map { $0[label] }, try db.prepare(logs).map { $0[message] })
    }

    /// The sentences of the doc, split after `.` and `;`.
    private func sentences(of doc: String) -> [String] {
        doc.replacingOccurrences(of: #"[.;](\s+|$)"#, with: "\n", options: .regularExpression)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The `///` lines right above `case ignore` in Sources/SQLite/Typed/Trigger.swift, joined into one.
    private func docOfIgnore() throws -> String {
        let path = "Sources/SQLite/Typed/Trigger.swift"
        let start = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let candidates = (0..<8).map { level in
            (0..<level).reduce(start) { url, _ in url.deletingLastPathComponent() }.appendingPathComponent(path)
        }
        let file = try XCTUnwrap(
            candidates.first { FileManager.default.fileExists(atPath: $0.path) },
            "F18: \(path) is in no folder above \(#filePath)"
        )
        let lines = try String(contentsOf: file, encoding: .utf8)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let caseLine = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("case ignore") }, "F18: \(path) has no `case ignore`")
        return lines[..<caseLine].reversed().prefix { $0.hasPrefix("///") }.reversed()
            .map { $0.dropFirst(3).trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }
}
