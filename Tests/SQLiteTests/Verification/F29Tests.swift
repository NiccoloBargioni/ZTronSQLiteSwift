import Foundation
import XCTest
@testable import SQLite

// https://github.com/stephencelis/SQLite.swift/issues/1071, as for CustomAggregationTests
#if !(os(Linux) || os(Android))

/// F29: `over(_:)` is documented, with no qualifier, to turn an aggregate function into a
/// window function: the `///` comment of both overloads in WindowFunctions.swift ("which
/// turns an aggregate function into a window function") and Documentation/Index.md, Window
/// Specifications ("The `over` function turns an aggregate function into a window
/// function"). The library's own way to make an aggregate, `Connection.createAggregation`
/// (Index.md, Custom Aggregations), registers it with `sqlite3_create_function_v2`, without
/// xValue and xInverse. SQLite windows its built-in aggregates and the aggregate window
/// functions registered with `sqlite3_create_window_function`, not such legacy aggregates
/// (https://www.sqlite.org/windowfunctions.html#udfwinfunc: xValue "is what distinguishes a
/// window aggregate function from a legacy aggregate function";
/// https://www.sqlite.org/c3ref/create_function.html: with xValue and xInverse NULL "a
/// regular aggregate function is created"). So `mysum("value") OVER (...)` fails to prepare
/// with "mysum() may not be used as a window function", and no documentation says so.
///
/// Any correct fix passes:
/// - `createAggregation` registers an aggregate window function, so that the windowed
///   aggregate returns running and sliding sums; or
/// - the documentation says the limit, both in the API reference (the `///` comment of every
///   `over(_:)` overload, or a `///` comment of `createAggregation`) and in Index.md (its
///   Window SQLite Functions section, its Custom Aggregations section, or a paragraph that
///   names `createAggregation` and windows), in any of the usual words for it: built-in,
///   core or SQLite's own aggregates, custom, user-defined or application-defined aggregates,
///   legacy, ordinary or regular aggregates, `createAggregation`,
///   `sqlite3_create_window_function`, or SQLite's error message.
final class F29Tests: SQLiteTestCase {

    private let numbers = Table("numbers")
    private let value = SQLite.Expression<Int>("value")

    func test_F29_over_windowsAnAggregateFromCreateAggregation_orTheDocumentationSaysItCannot() throws {
        try db.run(numbers.create { $0.column(value) })
        for number in 1...3 { try db.run(numbers.insert(value <- number)) }

        db.createAggregation("mysum", argumentCount: 1, initialValue: Int64(0),
                             reduce: { total, arguments in total + (arguments[0] as? Int64 ?? 0) },
                             result: { $0 })
        let mysum = SQLite.Expression<Int>(literal: "mysum(\"value\")")
        XCTAssertEqual(6, try db.scalar(numbers.select(mysum)),
                       "F29: mysum, made with createAggregation, must sum 1, 2 and 3 as an ordinary aggregate")

        let running = mysum.over(WindowSpec(orderBy: [value]))
        let sliding = mysum.over(WindowSpec(orderBy: [value], frame: .rows(.preceding(1))))
        let query = numbers.select(value, running, sliding).order(value)

        let rows: RowIterator
        do {
            rows = try db.prepareRowIterator(query)
        } catch {
            XCTAssertEqual([], try Self.documentationThatLeavesTheLimitOut(), """
                F29: over(_:) is documented to turn an aggregate function into a window function, but for mysum, \
                made with createAggregation, db.prepare threw "\(error)" for \(query.asSQL()), and the places \
                listed do not say that SQLite windows built-in aggregates (and aggregate window functions), not \
                the aggregates made with createAggregation
                """)
            XCTAssertTrue("\(error)".contains("may not be used as a window function"),
                          "F29: SQLite must refuse mysum only as a window function, but db.prepare threw \"\(error)\"")
            return
        }

        let sums = try rows.map { [try $0.get(running), try $0.get(sliding)] }
        XCTAssertEqual([1, 3, 6], sums.map { $0[0] },
                       "F29: mysum(\"value\") OVER (ORDER BY \"value\") must give the running sums 1, 3, 6, " +
                       "but gave \(sums.map { $0[0] })")
        XCTAssertEqual([1, 3, 5], sums.map { $0[1] },
                       "F29: mysum(\"value\") over ROWS BETWEEN 1 PRECEDING AND CURRENT ROW must give 1, 3, 5, " +
                       "but gave \(sums.map { $0[1] })")
    }

    // MARK: -

    private static let windowFunctions = "Sources/SQLite/Typed/WindowFunctions.swift"
    private static let aggregation = "Sources/SQLite/Core/Connection+Aggregation.swift"

    /// The documentation that does not say which aggregates `over(_:)` can window. The API
    /// reference says it if the `///` comment of every `over(_:)` overload names the limit, or
    /// if a `///` comment of `createAggregation` mentions windows. Index.md says it if its
    /// Window SQLite Functions section names the limit, if its Custom Aggregations section
    /// mentions windows, or if a paragraph names both `createAggregation` and windows.
    private static func documentationThatLeavesTheLimitOut() throws -> [String] {
        let root = try packageRoot()
        var places: [String] = []

        let overComments = try docComments(of: "public func over(", in: root.appendingPathComponent(windowFunctions))
        XCTAssertFalse(overComments.isEmpty, "F29: WindowFunctions.swift declares no over(_:)")
        let aggregationComments = try docComments(of: "public func createAggregation",
                                                  in: root.appendingPathComponent(aggregation))
        let silentOverComments = overComments.filter { !namesTheLimit($0.comment) }
        if !silentOverComments.isEmpty && !aggregationComments.contains(where: { mentionsWindows($0.comment) }) {
            places += silentOverComments.map { "the /// comment of over(_:) at \(windowFunctions):\($0.line)" }
            places.append("the /// comments of createAggregation in \(aggregation)")
        }

        let index = try String(contentsOf: root.appendingPathComponent("Documentation/Index.md"), encoding: .utf8)
        let windowSection = section("## Window SQLite Functions", of: index)
        let aggregationSection = section("## Custom Aggregations", of: index)
        XCTAssertFalse(windowSection.isEmpty, "F29: Index.md has no Window SQLite Functions section")
        let paragraphs = index.components(separatedBy: "\n\n")
        if !namesTheLimit(windowSection) && !mentionsWindows(aggregationSection)
            && !paragraphs.contains(where: { $0.contains("createAggregation") && mentionsWindows($0) }) {
            places.append("Documentation/Index.md, sections Window SQLite Functions and Custom Aggregations")
        }
        return places
    }

    /// The words that say which aggregates SQLite windows, or which it does not.
    private static let limitWords = [
        "built-in", "builtin", "built in", "core aggregate", "sqlite's own", "sqlite’s own",
        "createaggregation", "custom aggregat", "user-defined", "user defined", "application-defined",
        "application defined", "app-defined", "create_window_function", "legacy aggregate",
        "ordinary aggregate", "regular aggregate", "aggregate window function",
        "may not be used as a window function"
    ]

    /// Whether the text says which aggregates SQLite windows, or which it does not.
    private static func namesTheLimit<S: StringProtocol>(_ text: S) -> Bool {
        let lowered = text.lowercased()
        return limitWords.contains { lowered.contains($0) }
    }

    /// Whether the text mentions windows or the `OVER` clause.
    private static func mentionsWindows<S: StringProtocol>(_ text: S) -> Bool {
        text.range(of: "window", options: .caseInsensitive) != nil || text.contains("OVER") || text.contains("over(")
    }

    /// The text of the Markdown section under the given `## ` heading, up to the next one.
    private static func section(_ heading: String, of text: String) -> Substring {
        guard let start = text.range(of: "\n\(heading)\n") else { return "" }
        let end = text.range(of: "\n## ", range: start.upperBound..<text.endIndex)
        return text[start.upperBound..<(end?.lowerBound ?? text.endIndex)]
    }

    /// The documentation comment (`///` lines or a `/** */` block, above any attributes) of
    /// every line of the file that contains the declaration, with that line's number.
    private static func docComments(of declaration: String, in file: URL) throws -> [(line: Int, comment: String)] {
        let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
        func trimmed(_ index: Int) -> String { lines[index].trimmingCharacters(in: .whitespaces) }
        return lines.indices.filter { lines[$0].contains(declaration) }.map { number in
            var index = number - 1
            while index >= 0 && trimmed(index).hasPrefix("@") { index -= 1 }
            var comment: [String] = []
            if index >= 0 && trimmed(index).hasSuffix("*/") {
                while index >= 0 {
                    comment.append(lines[index])
                    if lines[index].contains("/**") { break }
                    index -= 1
                }
            } else {
                while index >= 0 && trimmed(index).hasPrefix("///") {
                    comment.append(lines[index])
                    index -= 1
                }
            }
            return (number + 1, comment.reversed().joined(separator: "\n"))
        }
    }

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

#endif
