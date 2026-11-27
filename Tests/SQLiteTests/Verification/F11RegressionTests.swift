import XCTest
@testable import SQLite

/// Regression pins for F11: a frame offset of 0 or more renders as before; a negative offset
/// renders so that SQLite rejects the statement when it is prepared, naming the offset; a frame
/// that ends before it starts in offsets only stays a legal, empty frame.
///
/// `SQLiteTestCase.assertSQL` hides the global `assertSQL(_:_:)` here, so the inlined SQL is
/// compared directly.
final class F11RegressionTests: SQLiteTestCase {

    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    func test_nonNegativeOffsets_renderAsBefore() {
        XCTAssertEqual("sum(\"size\") OVER (ORDER BY \"position\" ROWS BETWEEN 0 PRECEDING AND 2 FOLLOWING)",
                       size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.preceding(0), .following(2)))).asSQL())
    }

    func test_frameThatEndsBeforeItStarts_inOffsetsOnly_isAnEmptyFrame() throws {
        try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER); INSERT INTO pictures VALUES (1, 10), (2, 20)")
        let sum = size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.preceding(1), .preceding(2))))
        XCTAssertEqual([nil, nil], try db.prepareRowIterator(Table("pictures").select(sum)).map { try $0.get(sum) })
    }

    func test_negativeOffset_namesItselfInTheError() throws {
        try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER)")
        let sum = size.sum.over(WindowSpec(orderBy: [position], frame: .range(.currentRow, .following(-3))))
        XCTAssertThrowsError(try db.prepare(Table("pictures").select(sum))) {
            XCTAssertTrue("\($0)".contains("negative_frame_offset"), "\($0)")
        }
    }
}
