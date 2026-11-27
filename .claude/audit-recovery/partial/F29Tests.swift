import Foundation
import XCTest
@testable import SQLite

// https://github.com/stephencelis/SQLite.swift/issues/1071, as for CustomAggregationTests
#if !(os(Linux) || os(Android))

/// F29: `over(_:)` is documented, with no qualifier, to turn an aggregate function into a
/// window function: the `///` comment of both overloads in WindowFunctions.swift ("which
/// turns an aggregate function into a window function"), Documentation/Index.md, Window
/// Specifications ("The `over` function turns an aggregate function into a window
/// function"), and the CHANGELOG. The library's own way to make an aggregate is
/// `Connection.createAggregation` (Index.md, Custom Aggregations), which registers it with
/// `sqlite3_create_function_v2`, without xValue and xInverse. SQLite windows only its
/// built-in aggregates and the aggregate window functions an application registers with
/// `sqlite3_create_window_function` (https://www.sqlite.org/windowfunctions.html,
/// "User-Defined Aggregate Window Functions": xValue "is what distinguishes a window
/// aggregate function from a legacy aggregate function"). So `mysum("value") OVER (ORDER BY
/// "value")` fails to prepare with "mysum() may not be used as a window function", and no
/// documentation says so.
///
/// Any correct fix passes: making `createAggregation` register an aggregate window
/// function, so that the windowed aggregate returns running and sliding sums, or saying in
/// the documentation of `over(_:)` which aggregates it can window. The test reads the
/// second as: the `///` comment of each `over(_:)` overload names built-in aggregates or
/// `createAggregation`, and so does Index.md, in its Window Specifications section or in a
/// paragraph that names both `createAggregation` and window functions.
final class F29Tests: SQLiteTestCase {

    private let numbers = Table("numbers")
    private let value = SQLite.Expression<Int>("value")

    func test_F29_over_windowsAnAggregateFromCreateAggregation_orDocumentsThatItCannot() throws {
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
            XCTAssertEqual([], try Self.overDocumentationWithoutItsLimit(), """
                F29: over(_:) is documented to turn an aggregate function into a window function, but for mysum, \
                made with createAggregation, db.prepare threw "\(error)" for \(query.asSQL()), and the places \
                listed, which document over(_:), do not say that it windows built-in aggregates, not those made \
                with createAggregation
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

    /// The places that document `over(_:)` without saying which aggregates it can window:
    /// the `///` comment of each `over(_:)` overload in WindowFunctions.swift, and Index.md.
    private static func overDocumentationWithoutItsLimit() throws -> [String] {
        let root = try packageRoot()
        var places: [String] = []

        let source = try String(contentsOf: root.appendingPathComponent("Sources/SQLite/Typed/WindowFunctions.swift"),
                                encoding: .utf8)
        let lines = source.components(separatedBy: "\n")
        let overloads = lines.indices.filter { lines[$0].contains("public func over(") }
        XCTAssertFalse(overloads.isEmpty, "F29: WindowFunctions.swift declares no over(_:)")
        for number in overloads {
            let comment = lines[..<number].reversed()
                .prefix { $0.trimmingCharacters(in: .whitespaces).hasPrefix("///") }
                .joined(separator: "\n")
            if !namesTheLimit(comment) {
                places.append("the /// comment of over(_:) at Sources/SQLite/Typed/WindowFunctions.swift:\(number + 1)")
            }
        }

        let index = try String(contentsOf: root.appendingPathComponent("Documentation/Index.md"), encoding: .utf8)
        var section: Substring = ""
        if let heading = index.range(of: "\n### Window Specifications\n") {
            let end = index.range(of: "\n#{2,3} ", options: .regularExpression, range: heading.upperBound..<index.endIndex)
            section = index[heading.upperBound..<(end?.lowerBound ?? index.endIndex)]
        }
        let paragraphs = index.components(separatedBy: "\n\n")
        if !namesTheLimit(section) && !paragraphs.contains(where: {
            $0.contains("createAggregation") && $0.range(of: "window", options: .caseInsensitive) != nil
        }) {
            places.append("Documentation/Index.md")
        }
        return places
    }

    /// Whether the text names built-in aggregates or `createAggregation`.
    private static func namesTheLimit<S: StringProtocol>(_ text: S) -> Bool {
        text.contains("createAggregation") || text.range(of: "built-in", options: .caseInsensitive) != nil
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
