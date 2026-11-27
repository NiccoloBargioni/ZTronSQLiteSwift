import XCTest
import SQLite

/// A `WindowSpec` is not an expression: what it renders is its `expression`.
private func assertSQL(_ expected: String, _ spec: WindowSpec, file: StaticString = #filePath, line: UInt = #line) {
    assertSQL(expected, spec.expression, file: file, line: line)
}

class WindowFunctionsTests: XCTestCase {

    func test_ntile_wrapsExpressionWithOverClause() {
        assertSQL("ntile(1) OVER (ORDER BY \"int\" DESC)", ntile(1, int.desc))
        assertSQL("ntile(20) OVER (ORDER BY \"intOptional\" ASC)", ntile(20, intOptional.asc))
        assertSQL("ntile(20) OVER (ORDER BY \"double\" ASC)", ntile(20, double.asc))
        assertSQL("ntile(1) OVER (ORDER BY \"doubleOptional\" ASC)", ntile(1, doubleOptional.asc))
        assertSQL("ntile(1) OVER (ORDER BY \"int\" DESC)", ntile(1, int.desc))
    }

    func test_row_number_wrapsExpressionWithOverClause() {
        assertSQL("row_number() OVER (ORDER BY \"int\" DESC)", rowNumber(int.desc))
    }

    func test_rank_wrapsExpressionWithOverClause() {
        assertSQL("rank() OVER (ORDER BY \"int\" DESC)", rank(int.desc))
    }

    func test_dense_rank_wrapsExpressionWithOverClause() {
        assertSQL("dense_rank() OVER (ORDER BY \"int\" DESC)", denseRank(int.desc))
    }

    func test_percent_rank_wrapsExpressionWithOverClause() {
        assertSQL("percent_rank() OVER (ORDER BY \"int\" DESC)", percentRank(int.desc))
    }

    func test_cume_dist_wrapsExpressionWithOverClause() {
        assertSQL("cume_dist() OVER (ORDER BY \"int\" DESC)", cumeDist(int.desc))
    }

    func test_lag_wrapsExpressionWithOverClause() {
        assertSQL("lag(\"int\", 0) OVER (ORDER BY \"int\" DESC)", int.lag(int.desc))
        assertSQL("lag(\"int\", 7) OVER (ORDER BY \"int\" DESC)", int.lag(offset: 7, int.desc))
        assertSQL("lag(\"int\", 1, 3) OVER (ORDER BY \"int\" DESC)", int.lag(offset: 1, default: SQLite.Expression<Int>(value: 3), int.desc))
    }

    func test_lead_wrapsExpressionWithOverClause() {
        assertSQL("lead(\"int\", 0) OVER (ORDER BY \"int\" DESC)", int.lead(int.desc))
        assertSQL("lead(\"int\", 7) OVER (ORDER BY \"int\" DESC)", int.lead(offset: 7, int.desc))
        assertSQL("lead(\"int\", 1, 3) OVER (ORDER BY \"int\" DESC)", int.lead(offset: 1, default: SQLite.Expression<Int>(value: 3), int.desc))
    }

    func test_firstValue_wrapsExpressionWithOverClause() {
        assertSQL("first_value(\"int\") OVER (ORDER BY \"int\" DESC)", int.firstValue(int.desc))
        assertSQL("first_value(\"double\") OVER (ORDER BY \"int\" DESC)", double.firstValue(int.desc))
    }

    func test_lastValue_wrapsExpressionWithOverClause() {
        assertSQL("last_value(\"int\") OVER (ORDER BY \"int\" DESC)", int.lastValue(int.desc))
    }

    func test_nth_value_wrapsExpressionWithOverClause() {
        assertSQL("nth_value(\"int\", 3) OVER (ORDER BY \"int\" DESC)", int.value(3, int.desc))
    }

    func test_orderByVariants_keepTemplateAndBindings() {
        let order = (int + 2).desc

        let tile = ntile(3, order)
        XCTAssertEqual("ntile(?) OVER (ORDER BY (\"int\" + ?) DESC)", tile.template)
        XCTAssertEqual([3, 2], tile.bindings.map { $0 as? Int64 })

        let lagged = (int + 1).lag(offset: 4, default: SQLite.Expression<Int>(value: 9), order)
        XCTAssertEqual("lag((\"int\" + ?), 4, 9) OVER (ORDER BY (\"int\" + ?) DESC)", lagged.template)
        XCTAssertEqual([1, 2], lagged.bindings.map { $0 as? Int64 })

        let led = (int + 1).lead(offset: 4, order)
        XCTAssertEqual("lead((\"int\" + ?), 4) OVER (ORDER BY (\"int\" + ?) DESC)", led.template)
        XCTAssertEqual([1, 2], led.bindings.map { $0 as? Int64 })

        let first = (int + 1).firstValue(order)
        XCTAssertEqual("first_value((\"int\" + ?)) OVER (ORDER BY (\"int\" + ?) DESC)", first.template)
        XCTAssertEqual([1, 2], first.bindings.map { $0 as? Int64 })

        let last = (int + 1).lastValue(order)
        XCTAssertEqual("last_value((\"int\" + ?)) OVER (ORDER BY (\"int\" + ?) DESC)", last.template)
        XCTAssertEqual([1, 2], last.bindings.map { $0 as? Int64 })

        let nth = (int + 1).value(5, order)
        XCTAssertEqual("nth_value((\"int\" + ?), 5) OVER (ORDER BY (\"int\" + ?) DESC)", nth.template)
        XCTAssertEqual([1, 2], nth.bindings.map { $0 as? Int64 })

        XCTAssertEqual("row_number() OVER (ORDER BY (\"int\" + ?) DESC)", rowNumber(order).template)
        XCTAssertEqual("rank() OVER (ORDER BY (\"int\" + ?) DESC)", rank(order).template)
        XCTAssertEqual("dense_rank() OVER (ORDER BY (\"int\" + ?) DESC)", denseRank(order).template)
        XCTAssertEqual("percent_rank() OVER (ORDER BY (\"int\" + ?) DESC)", percentRank(order).template)
        XCTAssertEqual("cume_dist() OVER (ORDER BY (\"int\" + ?) DESC)", cumeDist(order).template)
        XCTAssertEqual([2], rowNumber(order).bindings.map { $0 as? Int64 })
    }

    // MARK: - WindowSpec

    func test_windowSpec_rendersNothingWhenEmpty() {
        assertSQL("", WindowSpec())
        assertSQL("", WindowSpec(partitionBy: [], orderBy: [], frame: nil))
    }

    func test_windowSpec_rendersPartitionOrderAndFrame() {
        assertSQL("PARTITION BY \"string\"", WindowSpec(partitionBy: [string]))
        assertSQL("PARTITION BY \"string\", \"int\"", WindowSpec(partitionBy: [string, int]))
        assertSQL("ORDER BY \"int\" DESC, \"double\"", WindowSpec(orderBy: [int.desc, double]))
        assertSQL("ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW", WindowSpec(frame: .rows(.unboundedPreceding)))
        assertSQL(
            "PARTITION BY \"string\" ORDER BY \"int\" ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING",
            WindowSpec(partitionBy: [string], orderBy: [int], frame: .rows(.preceding(1), .following(1)))
        )
        assertSQL(
            "PARTITION BY \"string\" RANGE BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING",
            WindowSpec(partitionBy: [string], frame: .range(.unboundedPreceding, .unboundedFollowing))
        )
    }

    func test_windowSpec_propertiesCanBeChanged() {
        var spec = WindowSpec(orderBy: [int])
        spec.partitionBy = [string]
        spec.orderBy.append(double.desc)
        spec.frame = .range(.currentRow, .unboundedFollowing)

        assertSQL(
            "PARTITION BY \"string\" ORDER BY \"int\", \"double\" DESC RANGE BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING",
            spec
        )
    }

    func test_windowSpec_keepsBindingsInClauseOrder() {
        let spec = WindowSpec(partitionBy: [int % 2], orderBy: [int + 1])

        XCTAssertEqual("PARTITION BY (\"int\" % ?) ORDER BY (\"int\" + ?)", spec.expression.template)
        XCTAssertEqual([2, 1], spec.expression.bindings.map { $0 as? Int64 })
    }

    // MARK: - WindowFrame

    func test_windowFrame_rendersUnitsAndBounds() {
        assertSQL("ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW", WindowSpec(frame: .rows(.unboundedPreceding, .currentRow)))
        assertSQL("ROWS BETWEEN 2 PRECEDING AND 3 FOLLOWING", WindowSpec(frame: .rows(.preceding(2), .following(3))))
        assertSQL("ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING", WindowSpec(frame: .rows(.following(1), .unboundedFollowing)))
        assertSQL("RANGE BETWEEN 7 PRECEDING AND CURRENT ROW", WindowSpec(frame: .range(.preceding(7))))
        assertSQL("RANGE BETWEEN CURRENT ROW AND 7 FOLLOWING", WindowSpec(frame: .range(.currentRow, .following(7))))
        assertSQL("GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW", WindowSpec(frame: .groups(.preceding(1))))
        assertSQL("GROUPS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING", WindowSpec(frame: .groups(.currentRow, .unboundedFollowing)))
    }

    func test_windowFrame_init_rendersUnitsAndBounds() {
        assertSQL("ROWS BETWEEN 2 PRECEDING AND CURRENT ROW", WindowSpec(frame: WindowFrame(.rows, from: .preceding(2))))
        assertSQL("RANGE BETWEEN UNBOUNDED PRECEDING AND 3 FOLLOWING",
                  WindowSpec(frame: WindowFrame(.range, from: .unboundedPreceding, to: .following(3))))
        assertSQL("GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE TIES",
                  WindowSpec(frame: WindowFrame(.groups, from: .preceding(1), to: .following(1), excluding: .ties)))
    }

    func test_windowFrame_rendersExclusion() {
        assertSQL("ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING EXCLUDE NO OTHERS",
                  WindowSpec(frame: .rows(.unboundedPreceding, .unboundedFollowing, excluding: .noOthers)))
        assertSQL("ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE CURRENT ROW",
                  WindowSpec(frame: .rows(.preceding(1), .following(1), excluding: .currentRow)))
        assertSQL("RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE GROUP",
                  WindowSpec(frame: .range(.unboundedPreceding, excluding: .group)))
        assertSQL("GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE TIES",
                  WindowSpec(frame: .groups(.preceding(1), .following(1), excluding: .ties)))
    }

    func test_windowFrame_propertiesCanBeChanged() {
        var frame = WindowFrame.rows(.unboundedPreceding)
        frame.unit = .groups
        frame.start = .preceding(1)
        frame.end = .following(1)
        frame.exclusion = .ties

        XCTAssertEqual(WindowFrame.groups(.preceding(1), .following(1), excluding: .ties), frame)
        assertSQL("GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE TIES", WindowSpec(frame: frame))
    }

    func test_windowFrame_isEquatable() {
        XCTAssertEqual(WindowFrame.rows(.preceding(1)), WindowFrame(.rows, from: .preceding(1), to: .currentRow))
        XCTAssertNotEqual(WindowFrame.rows(.preceding(1)), WindowFrame.range(.preceding(1)))
        XCTAssertNotEqual(WindowFrame.rows(.preceding(1)), WindowFrame.rows(.preceding(2)))
        XCTAssertNotEqual(WindowFrame.rows(.preceding(1)), WindowFrame.rows(.following(1)))
        XCTAssertNotEqual(WindowFrame.rows(.preceding(1)), WindowFrame.rows(.preceding(1), .unboundedFollowing))
        XCTAssertNotEqual(WindowFrame.rows(.preceding(1)), WindowFrame.rows(.preceding(1), excluding: .ties))
    }

    // MARK: - Aggregates over windows

    func test_over_wrapsAggregateWithOverClause() {
        assertSQL("count(*) OVER ()", count(*).over())
        assertSQL("count(*) OVER (PARTITION BY \"string\")", count(*).over(WindowSpec(partitionBy: [string])))
        assertSQL("count(\"int\") OVER ()", int.count.over())
        assertSQL("count(\"intOptional\") OVER (ORDER BY \"int\")", intOptional.count.over(WindowSpec(orderBy: [int])))
        assertSQL("total(\"double\") OVER (ORDER BY \"int\")", double.total.over(WindowSpec(orderBy: [int])))
    }

    func test_over_wrapsOptionalAggregateWithOverClause() {
        assertSQL("sum(\"int\") OVER ()", int.sum.over())
        assertSQL("avg(\"intOptional\") OVER (PARTITION BY \"string\")", intOptional.average.over(WindowSpec(partitionBy: [string])))
        assertSQL("max(\"int\") OVER (PARTITION BY \"string\")", int.max.over(WindowSpec(partitionBy: [string])))
        assertSQL("min(\"doubleOptional\") OVER (ORDER BY \"int\" DESC)", doubleOptional.min.over(WindowSpec(orderBy: [int.desc])))
        assertSQL(
            "sum(\"double\") OVER (ORDER BY \"int\" ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING)",
            double.sum.over(WindowSpec(orderBy: [int], frame: .rows(.preceding(1), .following(1))))
        )
    }

    func test_over_rendersPlannedStatements() {
        let gallery = SQLite.Expression<String>("gallery")
        let position = SQLite.Expression<Int>("position")
        let x = SQLite.Expression<Int>("x")
        let d = SQLite.Expression<Date>("d")

        assertSQL("count(*) OVER ()", count(*).over())
        assertSQL("row_number() OVER (PARTITION BY \"gallery\" ORDER BY \"position\")",
                  rowNumber(WindowSpec(partitionBy: [gallery], orderBy: [position])))
        assertSQL("sum(\"x\") OVER (ORDER BY \"d\" ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)",
                  x.sum.over(WindowSpec(orderBy: [d], frame: .rows(.unboundedPreceding, .currentRow))))
    }

    func test_over_keepsBindingsInOrder() {
        let spec = WindowSpec(partitionBy: [int % 2], orderBy: [int + 1])
        let summed = (int + 5).sum.over(spec)

        XCTAssertEqual("sum((\"int\" + ?)) OVER (PARTITION BY (\"int\" % ?) ORDER BY (\"int\" + ?))", summed.template)
        XCTAssertEqual([5, 2, 1], summed.bindings.map { $0 as? Int64 })
    }

    // MARK: - Built-in window functions with a WindowSpec

    func test_ntile_wrapsExpressionWithWindowSpec() {
        assertSQL("ntile(4) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  ntile(4, WindowSpec(partitionBy: [string], orderBy: [int.desc])))
        assertSQL("ntile(4) OVER ()", ntile(4, WindowSpec()))
    }

    func test_row_number_wrapsExpressionWithWindowSpec() {
        assertSQL("row_number() OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  rowNumber(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
        assertSQL("row_number() OVER ()", rowNumber(WindowSpec()))
    }

    func test_rank_wrapsExpressionWithWindowSpec() {
        assertSQL("rank() OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  rank(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_dense_rank_wrapsExpressionWithWindowSpec() {
        assertSQL("dense_rank() OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  denseRank(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_percent_rank_wrapsExpressionWithWindowSpec() {
        assertSQL("percent_rank() OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  percentRank(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_cume_dist_wrapsExpressionWithWindowSpec() {
        assertSQL("cume_dist() OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  cumeDist(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_lag_wrapsExpressionWithWindowSpec() {
        let spec = WindowSpec(partitionBy: [string], orderBy: [int.desc])

        assertSQL("lag(\"int\", 1) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)", int.lag(spec))
        assertSQL("lag(\"int\", 7) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)", int.lag(offset: 7, spec))
        assertSQL("lag(\"int\", 1, 3) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  int.lag(offset: 1, default: SQLite.Expression<Int>(value: 3), spec))
    }

    func test_lead_wrapsExpressionWithWindowSpec() {
        let spec = WindowSpec(partitionBy: [string], orderBy: [int.desc])

        assertSQL("lead(\"int\", 1) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)", int.lead(spec))
        assertSQL("lead(\"int\", 7) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)", int.lead(offset: 7, spec))
        assertSQL("lead(\"int\", 1, 3) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  int.lead(offset: 1, default: SQLite.Expression<Int>(value: 3), spec))
    }

    func test_firstValue_wrapsExpressionWithWindowSpec() {
        assertSQL("first_value(\"double\") OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  double.firstValue(WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_lastValue_wrapsExpressionWithWindowSpec() {
        assertSQL(
            "last_value(\"int\") OVER (ORDER BY \"int\" ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)",
            int.lastValue(WindowSpec(orderBy: [int], frame: .rows(.unboundedPreceding, .unboundedFollowing)))
        )
    }

    func test_nth_value_wrapsExpressionWithWindowSpec() {
        assertSQL("nth_value(\"int\", 3) OVER (PARTITION BY \"string\" ORDER BY \"int\" DESC)",
                  int.value(3, WindowSpec(partitionBy: [string], orderBy: [int.desc])))
    }

    func test_windowFunctions_keepBindingsInOrder() {
        let spec = WindowSpec(partitionBy: [int % 2], orderBy: [int + 1])

        let tile = ntile(4, spec)
        XCTAssertEqual("ntile(?) OVER (PARTITION BY (\"int\" % ?) ORDER BY (\"int\" + ?))", tile.template)
        XCTAssertEqual([4, 2, 1], tile.bindings.map { $0 as? Int64 })

        let lagged = (int + 5).lag(offset: 1, spec)
        XCTAssertEqual("lag((\"int\" + ?), 1) OVER (PARTITION BY (\"int\" % ?) ORDER BY (\"int\" + ?))", lagged.template)
        XCTAssertEqual([5, 2, 1], lagged.bindings.map { $0 as? Int64 })

        let nth = (int + 5).value(2, spec)
        XCTAssertEqual("nth_value((\"int\" + ?), 2) OVER (PARTITION BY (\"int\" % ?) ORDER BY (\"int\" + ?))", nth.template)
        XCTAssertEqual([5, 2, 1], nth.bindings.map { $0 as? Int64 })
    }
}

class WindowFunctionsIntegrationTests: SQLiteTestCase {
    private let pictures = Table("pictures")
    private let gallery = SQLite.Expression<String>("gallery")
    private let position = SQLite.Expression<Int>("position")
    private let size = SQLite.Expression<Int>("size")

    /// Six rows in two partitions: gallery "a" holds four pictures, gallery "b" two.
    override func setUpWithError() throws {
        try super.setUpWithError()

        try db.run(pictures.create { builder in
            builder.column(gallery)
            builder.column(position)
            builder.column(size)
        })
        for (name, index, bytes) in [("b", 2, 60), ("a", 3, 30), ("a", 1, 10), ("b", 1, 50), ("a", 4, 40), ("a", 2, 20)] {
            try db.run(pictures.insert(gallery <- name, position <- index, size <- bytes))
        }
    }

    func test_rowNumber_numbersRowsWithinEachPartition() throws {
        let number = rowNumber(WindowSpec(partitionBy: [gallery], orderBy: [position.desc]))

        let rows = try db.prepare(pictures.select(gallery, position, number).order(gallery, position))

        XCTAssertEqual(["a1:4", "a2:3", "a3:2", "a4:1", "b1:2", "b2:1"], rows.map { "\($0[gallery])\($0[position]):\($0[number])" })
        assertSQL(
            "SELECT \"gallery\", \"position\", row_number() OVER (PARTITION BY \"gallery\" ORDER BY \"position\" DESC) " +
            "FROM \"pictures\" ORDER BY \"gallery\", \"position\""
        )
    }

    func test_over_countsRowsOfTheResultSetAndOfEachPartition() throws {
        let total = count(*).over()
        let perGallery = count(*).over(WindowSpec(partitionBy: [gallery]))

        let rows = try db.prepare(pictures.select(gallery, position, total, perGallery).order(gallery, position))

        XCTAssertEqual(
            ["a1:6:4", "a2:6:4", "a3:6:4", "a4:6:4", "b1:6:2", "b2:6:2"],
            rows.map { "\($0[gallery])\($0[position]):\($0[total]):\($0[perGallery])" }
        )
        assertSQL(
            "SELECT \"gallery\", \"position\", count(*) OVER (), count(*) OVER (PARTITION BY \"gallery\") " +
            "FROM \"pictures\" ORDER BY \"gallery\", \"position\""
        )
    }

    func test_over_sumsRunningTotalWithinFrame() throws {
        let running = size.sum.over(WindowSpec(partitionBy: [gallery], orderBy: [position], frame: .rows(.unboundedPreceding, .currentRow)))
        let neighbours = size.sum.over(WindowSpec(partitionBy: [gallery], orderBy: [position],
                                                  frame: .rows(.preceding(1), .following(1), excluding: .currentRow)))

        let rows = try db.prepare(pictures.select(gallery, position, running, neighbours).order(gallery, position))
        let result = rows.map { [$0[running], $0[neighbours]] }

        XCTAssertEqual([[10, 20], [30, 40], [60, 60], [100, 30], [50, 60], [110, 50]], result)
    }

    func test_builtInWindowFunctions_acceptWindowSpec() throws {
        let ordered = WindowSpec(partitionBy: [gallery], orderBy: [position])
        let whole = WindowSpec(partitionBy: [gallery], orderBy: [position], frame: .rows(.unboundedPreceding, .unboundedFollowing))
        let previous = size.lag(offset: 1, default: SQLite.Expression<Int>(value: 0), ordered)
        let next = size.lead(offset: 1, default: SQLite.Expression<Int>(value: 0), ordered)
        let first = size.firstValue(whole)
        let last = size.lastValue(whole)
        let second = size.value(2, whole)
        let half = ntile(2, ordered)

        let rows = try db.prepare(pictures.select(previous, next, first, last, second, half).order(gallery, position))
        let result = rows.map { [$0[previous], $0[next], $0[first], $0[last], $0[second], $0[half]] }

        XCTAssertEqual([
            [0, 20, 10, 40, 20, 1],
            [10, 30, 10, 40, 20, 1],
            [20, 40, 10, 40, 20, 2],
            [30, 0, 10, 40, 20, 2],
            [0, 60, 50, 60, 60, 1],
            [50, 0, 50, 60, 60, 2]
        ], result)
    }

    func test_rankingWindowFunctions_acceptWindowSpec() throws {
        let byGallery = WindowSpec(orderBy: [gallery])
        let rankOverGallery = rank(byGallery)
        let denseRankOverGallery = denseRank(byGallery)
        let percentRankOverGallery = percentRank(byGallery)
        let cumeDistOverGallery = cumeDist(byGallery)

        let rows = try db.prepare(
            pictures.select(gallery, rankOverGallery, denseRankOverGallery, percentRankOverGallery, cumeDistOverGallery)
                .order(gallery, position)
        )
        let result = rows.map { "\($0[gallery]):\($0[rankOverGallery]):\($0[denseRankOverGallery])" }
        let percentRanks = try db.prepare(pictures.select(percentRankOverGallery).order(gallery, position)).map { $0[percentRankOverGallery] }
        let cumeDists = try db.prepare(pictures.select(cumeDistOverGallery).order(gallery, position)).map { $0[cumeDistOverGallery] }

        XCTAssertEqual(["a:1:1", "a:1:1", "a:1:1", "a:1:1", "b:5:2", "b:5:2"], result)
        XCTAssertEqual([0, 0, 0, 0, 0.8, 0.8], percentRanks)
        XCTAssertEqual([4.0 / 6.0, 4.0 / 6.0, 4.0 / 6.0, 4.0 / 6.0, 1, 1], cumeDists)
    }
}
