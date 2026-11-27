import Foundation

// see https://www.sqlite.org/windowfunctions.html#builtins
private enum WindowFunction: String, Sendable {
    // swiftlint:disable identifier_name
    case ntile
    case row_number
    case rank
    case dense_rank
    case percent_rank
    case cume_dist
    case lag
    case lead
    case first_value
    case last_value
    case nth_value
    // swiftlint:enable identifier_name

    /// Builds `<function>(<arguments>) OVER (<spec>)`. Every built-in window
    /// function is rendered here.
    func over<T>(_ arguments: [Expressible], _ spec: WindowSpec) -> Expression<T> {
        window(rawValue.wrap(arguments) as Expression<Void>, over: spec)
    }
}

/// Builds `<function> OVER (<spec>)`.
private func window<T>(_ function: Expressible, over spec: WindowSpec) -> Expression<T> {
    Expression(" ".join([function, "OVER ".wrap(spec.expression) as Expression<Void>]).expression)
}

/// The arguments of `lag` and `lead`: the value, the offset and, if given, the default.
private func offsetArguments(_ value: Expressible, _ offset: Int, _ default: Expressible?) -> [Expressible] {
    [value, Expression<Void>(literal: "\(offset)")] + (`default`.map { [Expression<Void>(literal: $0.asSQL())] } ?? [])
}

/// The same for the `WindowSpec` overloads. A default that is not of the value's type is cast to
/// it, so that the function has one type also where it falls back to the default.
private func offsetArguments<V: Value>(_ value: Expressible, _ offset: Int, _ default: Expressible?,
                                       typed _: V.Type) -> [Expressible] {
    guard let fallback = `default` else { return offsetArguments(value, offset, nil) }
    let isTyped = fallback is V || fallback is Expression<V> || fallback is Expression<V?>
    let literal = fallback.asSQL()
    return [value, Expression<Void>(literal: "\(offset)"),
            Expression<Void>(literal: isTyped ? literal : "CAST (\(literal) AS \(V.declaredDatatype))")]
}

// MARK: - Window Specification

/// The frame of a window: the rows around the current row that a window
/// function is computed over.
///
///     WindowFrame.rows(.unboundedPreceding, .currentRow)
///     // ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
///     WindowFrame.groups(.preceding(1), .following(1), excluding: .currentRow)
///     // GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE CURRENT ROW
///
/// See <https://www.sqlite.org/windowfunctions.html#frame_specifications>.
/// SQLite reports a frame it does not accept, such as `CURRENT ROW` to
/// `1 PRECEDING`, when the statement is prepared. A negative offset is reported
/// then too, as a syntax error near `negative_frame_offset`. A frame such as
/// `1 PRECEDING` to `2 PRECEDING` is accepted and is empty.
public struct WindowFrame: Equatable, Sendable {
    /// What the bounds of a frame count.
    public enum Unit: String, Sendable {
        /// Bounds count rows.
        case rows = "ROWS"

        /// Bounds are a difference in the value of the single `ORDER BY` term.
        case range = "RANGE"

        /// Bounds count groups of peers: rows that are equal in every `ORDER BY`
        /// term. Requires SQLite 3.28.0 or later.
        case groups = "GROUPS"
    }

    /// One end of a frame.
    public enum Bound: Equatable, Sendable {
        /// The first row of the partition.
        case unboundedPreceding

        /// The given offset before the current row.
        case preceding(Int)

        /// The current row or, for `range` and `groups` frames, its peers.
        case currentRow

        /// The given offset after the current row.
        case following(Int)

        /// The last row of the partition.
        case unboundedFollowing

        fileprivate var clause: String {
            switch self {
            case .unboundedPreceding:
                return "UNBOUNDED PRECEDING"
            case .preceding(let offset):
                return "\(offset)\(Self.marker(offset)) PRECEDING"
            case .currentRow:
                return "CURRENT ROW"
            case .following(let offset):
                return "\(offset)\(Self.marker(offset)) FOLLOWING"
            case .unboundedFollowing:
                return "UNBOUNDED FOLLOWING"
            }
        }

        /// SQLite checks a frame offset only when the statement runs. A negative offset is followed by a
        /// word that makes the frame a syntax error, so that it is reported when the statement is prepared.
        private static func marker(_ offset: Int) -> String {
            offset < 0 ? " negative_frame_offset" : ""
        }
    }

    /// The rows left out of a frame. Requires SQLite 3.28.0 or later.
    public enum Exclusion: String, Sendable {
        /// No row is left out. This is what SQLite does when no exclusion is given.
        case noOthers = "EXCLUDE NO OTHERS"

        /// The current row is left out.
        case currentRow = "EXCLUDE CURRENT ROW"

        /// The current row and its peers are left out.
        case group = "EXCLUDE GROUP"

        /// The peers of the current row are left out, the current row is kept.
        case ties = "EXCLUDE TIES"
    }

    /// What the bounds of the frame count.
    public var unit: Unit

    /// Where the frame starts.
    public var start: Bound

    /// Where the frame ends.
    public var end: Bound

    /// The rows left out of the frame, if any.
    public var exclusion: Exclusion?

    /// Creates a frame.
    ///
    /// - Parameters:
    ///
    ///   - unit: What the bounds count.
    ///
    ///   - start: Where the frame starts.
    ///
    ///   - end: Where the frame ends.
    ///
    ///     Default: `.currentRow`.
    ///
    ///   - exclusion: The rows to leave out of the frame.
    ///
    ///     Default: `nil`.
    public init(_ unit: Unit, from start: Bound, to end: Bound = .currentRow, excluding exclusion: Exclusion? = nil) {
        self.unit = unit
        self.start = start
        self.end = end
        self.exclusion = exclusion
    }

    /// Creates a frame whose bounds count rows.
    ///
    /// - Parameters:
    ///
    ///   - start: Where the frame starts.
    ///
    ///   - end: Where the frame ends.
    ///
    ///     Default: `.currentRow`.
    ///
    ///   - exclusion: The rows to leave out of the frame.
    ///
    ///     Default: `nil`.
    ///
    /// - Returns: A frame rendered as `ROWS BETWEEN {start} AND {end}`.
    public static func rows(_ start: Bound, _ end: Bound = .currentRow, excluding exclusion: Exclusion? = nil) -> WindowFrame {
        WindowFrame(.rows, from: start, to: end, excluding: exclusion)
    }

    /// Creates a frame whose bounds are a difference in the value of the
    /// single `ORDER BY` term of the window.
    ///
    /// - Parameters:
    ///
    ///   - start: Where the frame starts.
    ///
    ///   - end: Where the frame ends.
    ///
    ///     Default: `.currentRow`.
    ///
    ///   - exclusion: The rows to leave out of the frame.
    ///
    ///     Default: `nil`.
    ///
    /// - Returns: A frame rendered as `RANGE BETWEEN {start} AND {end}`.
    public static func range(_ start: Bound, _ end: Bound = .currentRow, excluding exclusion: Exclusion? = nil) -> WindowFrame {
        WindowFrame(.range, from: start, to: end, excluding: exclusion)
    }

    /// Creates a frame whose bounds count groups of peers.
    ///
    /// - Parameters:
    ///
    ///   - start: Where the frame starts.
    ///
    ///   - end: Where the frame ends.
    ///
    ///     Default: `.currentRow`.
    ///
    ///   - exclusion: The rows to leave out of the frame.
    ///
    ///     Default: `nil`.
    ///
    /// - Returns: A frame rendered as `GROUPS BETWEEN {start} AND {end}`.
    public static func groups(_ start: Bound, _ end: Bound = .currentRow, excluding exclusion: Exclusion? = nil) -> WindowFrame {
        WindowFrame(.groups, from: start, to: end, excluding: exclusion)
    }

    fileprivate var expression: Expression<Void> {
        let clauses = ["\(unit.rawValue) BETWEEN \(start.clause) AND \(end.clause)", exclusion?.rawValue]
        return Expression(literal: clauses.compactMap { $0 }.joined(separator: " "))
    }
}

/// The definition of a window: what an `OVER` clause holds between its
/// parentheses.
///
///     let gallery = Expression<String>("gallery")
///     let position = Expression<Int>("position")
///
///     WindowSpec()
///     // (renders nothing: the window is the whole result set)
///     WindowSpec(partitionBy: [gallery], orderBy: [position])
///     // PARTITION BY "gallery" ORDER BY "position"
///     WindowSpec(orderBy: [position.desc], frame: .rows(.unboundedPreceding, .currentRow))
///     // ORDER BY "position" DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
///
/// A specification is not an expression, so it is not `Expressible`: it cannot be
/// passed where an expression goes, such as the ordering expression of
/// `lag(offset:default:_:)`, where it would read `ORDER BY PARTITION BY`.
///
/// See <https://www.sqlite.org/windowfunctions.html>.
public struct WindowSpec: Sendable {
    /// The expressions that split the rows into partitions. A window function
    /// is computed separately for each partition.
    public var partitionBy: [Expressible]

    /// The order of the rows within a partition.
    public var orderBy: [Expressible]

    /// The rows around the current row that the window function sees. If
    /// `nil`, SQLite applies its default frame.
    public var frame: WindowFrame?

    /// Creates a window specification.
    ///
    /// - Parameters:
    ///
    ///   - partitionBy: The expressions that split the rows into partitions.
    ///
    ///     Default: `[]`, a single partition that holds every row.
    ///
    ///   - orderBy: The order of the rows within a partition.
    ///
    ///     Default: `[]`, no particular order.
    ///
    ///   - frame: The rows around the current row that the window function
    ///     sees.
    ///
    ///     Default: `nil`, SQLite’s default frame.
    public init(partitionBy: [Expressible] = [], orderBy: [Expressible] = [], frame: WindowFrame? = nil) {
        self.partitionBy = partitionBy
        self.orderBy = orderBy
        self.frame = frame
    }

    /// What the specification writes between the parentheses of `OVER`: the
    /// `PARTITION BY` and `ORDER BY` clauses and the frame, or nothing.
    public var expression: Expression<Void> {
        let clauses: [Expressible?] = [
            partitionBy.isEmpty ? nil : " ".join([Expression<Void>(literal: "PARTITION BY"), ", ".join(partitionBy)]),
            orderBy.isEmpty ? nil : " ".join([Expression<Void>(literal: "ORDER BY"), ", ".join(orderBy)]),
            frame?.expression
        ]

        return " ".join(clauses.compactMap { $0 }).expression
    }
}

// MARK: - Aggregates Over Windows

extension ExpressionType where UnderlyingType: Value {
    /// Builds a copy of the expression followed by an `OVER` clause, which
    /// turns a built-in aggregate function into a window function.
    ///
    /// SQLite windows its built-in aggregates and the aggregate window
    /// functions registered with `sqlite3_create_window_function`. An aggregate
    /// made with `Connection.createAggregation` is an ordinary aggregate: SQLite
    /// refuses it under `OVER` with "may not be used as a window function" when
    /// the statement is prepared.
    ///
    ///     let gallery = Expression<String>("gallery")
    ///     count(*).over()
    ///     // count(*) OVER ()
    ///     count(*).over(WindowSpec(partitionBy: [gallery]))
    ///     // count(*) OVER (PARTITION BY "gallery")
    ///
    /// - Parameter spec: The window to compute the aggregate over.
    ///
    ///   Default: an empty specification, the whole result set.
    ///
    /// - Returns: An expression returning `{self} OVER ({spec})`.
    public func over(_ spec: WindowSpec = WindowSpec()) -> Expression<UnderlyingType> {
        window(self, over: spec)
    }
}

extension ExpressionType where UnderlyingType: _OptionalType, UnderlyingType.WrappedType: Value {
    /// Builds a copy of the expression followed by an `OVER` clause, which
    /// turns a built-in aggregate function into a window function.
    ///
    /// SQLite windows its built-in aggregates and the aggregate window
    /// functions registered with `sqlite3_create_window_function`. An aggregate
    /// made with `Connection.createAggregation` is an ordinary aggregate: SQLite
    /// refuses it under `OVER` with "may not be used as a window function" when
    /// the statement is prepared.
    ///
    ///     let position = Expression<Int>("position")
    ///     let size = Expression<Int>("size")
    ///     size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.unboundedPreceding, .currentRow)))
    ///     // sum("size") OVER (ORDER BY "position" ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
    ///
    /// - Parameter spec: The window to compute the aggregate over.
    ///
    ///   Default: an empty specification, the whole result set.
    ///
    /// - Returns: An expression returning `{self} OVER ({spec})`.
    public func over(_ spec: WindowSpec = WindowSpec()) -> Expression<UnderlyingType> {
        window(self, over: spec)
    }
}

// MARK: - Built-in Window Functions

extension ExpressionType where UnderlyingType: Value {
    /// Builds a copy of the expression with `lag(self, offset, default) OVER (ORDER BY {orderBy})` window function
    ///
    /// - Parameter orderBy: Expression to evaluate window order
    /// - Returns: An expression returning `lag(self, offset, default) OVER (ORDER BY {orderBy})` window function
    public func lag(offset: Int = 0, default: Expressible? = nil, _ orderBy: Expressible) -> Expression<UnderlyingType> {
        WindowFunction.lag.over(offsetArguments(self, offset, `default`), WindowSpec(orderBy: [orderBy]))
    }

    /// Builds a copy of the expression with `lag(self, offset, default) OVER ({spec})` window function
    ///
    /// The offset defaults to 1, the previous row, unlike the `orderBy` overload, which keeps an
    /// offset of 0. The result is optional because SQLite returns NULL where that row does not
    /// exist and no default is given. A default that is not of the expression's type, such as
    /// `0` for a `Double` expression, is cast to that type, so that the result has one type.
    ///
    /// - Parameter spec: The window to evaluate the function over
    /// - Returns: An expression returning `lag(self, offset, default) OVER ({spec})` window function
    public func lag(offset: Int = 1, default: Expressible? = nil, _ spec: WindowSpec) -> Expression<UnderlyingType?> {
        WindowFunction.lag.over(offsetArguments(self, offset, `default`, typed: UnderlyingType.self), spec)
    }

    /// Builds a copy of the expression with `lead(self, offset, default) OVER (ORDER BY {orderBy})` window function
    ///
    /// - Parameter orderBy: Expression to evaluate window order
    /// - Returns: An expression returning `lead(self, offset, default) OVER (ORDER BY {orderBy})` window function
    public func lead(offset: Int = 0, default: Expressible? = nil, _ orderBy: Expressible) -> Expression<UnderlyingType> {
        WindowFunction.lead.over(offsetArguments(self, offset, `default`), WindowSpec(orderBy: [orderBy]))
    }

    /// Builds a copy of the expression with `lead(self, offset, default) OVER ({spec})` window function
    ///
    /// The offset defaults to 1, the next row, unlike the `orderBy` overload, which keeps an
    /// offset of 0. The result is optional because SQLite returns NULL where that row does not
    /// exist and no default is given. A default that is not of the expression's type, such as
    /// `0` for a `Double` expression, is cast to that type, so that the result has one type.
    ///
    /// - Parameter spec: The window to evaluate the function over
    /// - Returns: An expression returning `lead(self, offset, default) OVER ({spec})` window function
    public func lead(offset: Int = 1, default: Expressible? = nil, _ spec: WindowSpec) -> Expression<UnderlyingType?> {
        WindowFunction.lead.over(offsetArguments(self, offset, `default`, typed: UnderlyingType.self), spec)
    }

    /// Builds a copy of the expression with `first_value(self) OVER (ORDER BY {orderBy})` window function
    ///
    /// - Parameter orderBy: Expression to evaluate window order
    /// - Returns: An expression returning `first_value(self) OVER (ORDER BY {orderBy})` window function
    public func firstValue(_ orderBy: Expressible) -> Expression<UnderlyingType> {
        WindowFunction.first_value.over([self], WindowSpec(orderBy: [orderBy]))
    }

    /// Builds a copy of the expression with `first_value(self) OVER ({spec})` window function
    ///
    /// The result is optional because SQLite returns NULL where the frame holds no such row, such
    /// as over an empty frame.
    ///
    /// - Parameter spec: The window to evaluate the function over
    /// - Returns: An expression returning `first_value(self) OVER ({spec})` window function
    public func firstValue(_ spec: WindowSpec) -> Expression<UnderlyingType?> {
        WindowFunction.first_value.over([self], spec)
    }

    /// Builds a copy of the expression with `last_value(self) OVER (ORDER BY {orderBy})` window function
    ///
    /// - Parameter orderBy: Expression to evaluate window order
    /// - Returns: An expression returning `last_value(self) OVER (ORDER BY {orderBy})` window function
    public func lastValue(_ orderBy: Expressible) -> Expression<UnderlyingType> {
        WindowFunction.last_value.over([self], WindowSpec(orderBy: [orderBy]))
    }

    /// Builds a copy of the expression with `last_value(self) OVER ({spec})` window function
    ///
    /// The result is optional because SQLite returns NULL where the frame holds no such row, such
    /// as over an empty frame.
    ///
    /// - Parameter spec: The window to evaluate the function over
    /// - Returns: An expression returning `last_value(self) OVER ({spec})` window function
    public func lastValue(_ spec: WindowSpec) -> Expression<UnderlyingType?> {
        WindowFunction.last_value.over([self], spec)
    }

    /// Builds a copy of the expression with `nth_value(self) OVER (ORDER BY {orderBy})` window function
    ///
    /// - Parameter index: Row N of the window frame to return
    /// - Parameter orderBy: Expression to evaluate window order
    /// - Returns: An expression returning `nth_value(self) OVER (ORDER BY {orderBy})` window function
    public func value(_ index: Int, _ orderBy: Expressible) -> Expression<UnderlyingType> {
        WindowFunction.nth_value.over([self, Expression<Void>(literal: "\(index)")], WindowSpec(orderBy: [orderBy]))
    }

    /// Builds a copy of the expression with `nth_value(self) OVER ({spec})` window function
    ///
    /// The result is optional because SQLite returns NULL where the frame holds fewer than
    /// `index` rows, such as over an empty frame.
    ///
    /// - Parameter index: Row N of the window frame to return
    /// - Parameter spec: The window to evaluate the function over
    /// - Returns: An expression returning `nth_value(self) OVER ({spec})` window function
    public func value(_ index: Int, _ spec: WindowSpec) -> Expression<UnderlyingType?> {
        WindowFunction.nth_value.over([self, Expression<Void>(literal: "\(index)")], spec)
    }
}

/// Builds an expression representing `ntile(size) OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning  `ntile(size) OVER (ORDER BY {orderBy})`
public func ntile(_ size: Int, _ orderBy: Expressible) -> Expression<Int> {
    ntile(size, WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `ntile(size) OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning  `ntile(size) OVER ({spec})`
public func ntile(_ size: Int, _ spec: WindowSpec) -> Expression<Int> {
    WindowFunction.ntile.over([Expression<Int>(value: size)], spec)
}

/// Builds an expression representing `row_count() OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning `row_count() OVER (ORDER BY {orderBy})`
public func rowNumber(_ orderBy: Expressible) -> Expression<Int> {
    rowNumber(WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `row_number() OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning `row_number() OVER ({spec})`
public func rowNumber(_ spec: WindowSpec) -> Expression<Int> {
    WindowFunction.row_number.over([], spec)
}

/// Builds an expression representing `rank() OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning `rank() OVER (ORDER BY {orderBy})`
public func rank(_ orderBy: Expressible) -> Expression<Int> {
    rank(WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `rank() OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning `rank() OVER ({spec})`
public func rank(_ spec: WindowSpec) -> Expression<Int> {
    WindowFunction.rank.over([], spec)
}

/// Builds an expression representing `dense_rank() OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning `dense_rank() OVER ('over')`
public func denseRank(_ orderBy: Expressible) -> Expression<Int> {
    denseRank(WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `dense_rank() OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning `dense_rank() OVER ({spec})`
public func denseRank(_ spec: WindowSpec) -> Expression<Int> {
    WindowFunction.dense_rank.over([], spec)
}

/// Builds an expression representing `percent_rank() OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning `percent_rank() OVER (ORDER BY {orderBy})`
public func percentRank(_ orderBy: Expressible) -> Expression<Double> {
    percentRank(WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `percent_rank() OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning `percent_rank() OVER ({spec})`
public func percentRank(_ spec: WindowSpec) -> Expression<Double> {
    WindowFunction.percent_rank.over([], spec)
}

/// Builds an expression representing `cume_dist() OVER (ORDER BY {orderBy})`
///
/// - Parameter orderBy: Expression to evaluate window order
/// - Returns: An expression returning `cume_dist() OVER (ORDER BY {orderBy})`
public func cumeDist(_ orderBy: Expressible) -> Expression<Double> {
    cumeDist(WindowSpec(orderBy: [orderBy]))
}

/// Builds an expression representing `cume_dist() OVER ({spec})`
///
/// - Parameter spec: The window to evaluate the function over
/// - Returns: An expression returning `cume_dist() OVER ({spec})`
public func cumeDist(_ spec: WindowSpec) -> Expression<Double> {
    WindowFunction.cume_dist.over([], spec)
}
