/// A row value: an ordered list of expressions that SQLite compares as a
/// unit.
///
///     let name = Expression<String>("name")
///     let tool = Expression<String>("tool")
///     RowValue(name, tool)
///     // ("name", "tool")
///
/// The elements are column expressions, values, or any other expression.
/// SQLite requires both sides of a comparison to have the same number of
/// elements. That cannot be checked when the expression is built: SQLite
/// reports a mismatch when the statement is prepared (`row value misused`, or
/// `sub-select returns 2 columns - expected 3` for a subquery).
///
/// See SQLite [Row Values](https://www.sqlite.org/rowvalue.html)
public struct RowValue: Expressible, Sendable {
    fileprivate let columns: [Expressible]

    /// Creates a row value from a list of expressions.
    ///
    /// - Parameter columns: The elements of the row value, in order.
    public init(_ columns: [Expressible]) {
        self.columns = columns
    }

    /// Creates a row value from a list of expressions.
    ///
    /// - Parameter columns: The elements of the row value, in order.
    public init(_ columns: Expressible...) {
        self.init(columns)
    }

    /// The row value as a parenthesized, comma-separated list of its
    /// elements. An element that is a query is written as a subquery, in
    /// parentheses of its own.
    public var expression: Expression<Void> {
        "".wrap(columns.map(operand))
    }
}

extension RowValue {

    // MARK: - IN

    /// Builds an expression that checks whether the row value is one of the
    /// rows a subquery returns.
    ///
    ///     let subgalleries = Table("HAS_SUBGALLERY")
    ///     RowValue(name, tool).in(subgalleries.select(slave, tool).filter(master == "main"))
    ///     // (("name", "tool") IN (SELECT "slave", "tool" FROM "HAS_SUBGALLERY" WHERE ("master" = 'main')))
    ///
    /// - Parameter query: A subquery that selects as many columns as the row
    ///   value has elements.
    ///
    /// - Returns: An expression checking the row value against the subquery
    ///   with the `IN` operator.
    public func `in`(_ query: QueryType) -> Expression<Bool?> {
        "IN".infix(self, "".wrap(query) as Expression<Void>)
    }

    /// Builds an expression that checks whether the row value is one of the
    /// given rows.
    ///
    ///     RowValue(name, tool).in([RowValue("a", "x"), RowValue("b", "y")])
    ///     // (("name", "tool") IN (VALUES ('a', 'x'), ('b', 'y')))
    ///
    /// - Parameter rows: The rows to look the row value up in, each with as
    ///   many elements as the row value has.
    ///
    /// - Returns: An expression checking the row value against the rows with
    ///   the `IN` operator. It is false when `rows` is empty.
    public func `in`(_ rows: [RowValue]) -> Expression<Bool?> {
        guard !rows.isEmpty else {
            return "IN".infix(self, Expression<Void>(literal: "()"))
        }
        // "the right-hand side (hereafter "RHS") must be a subquery expression", so the rows are
        // written as a VALUES clause. Only recent versions of SQLite also accept a plain list of
        // row values.
        //
        // https://www.sqlite.org/rowvalue.html (2.2, Row Value IN Operators)
        let values = " ".join([Expression<Void>(literal: "VALUES"), ", ".join(rows)])
        return "IN".infix(self, "".wrap(values) as Expression<Void>)
    }

    // MARK: - Comparison

    /// Builds an expression that compares two row values element by element.
    ///
    ///     RowValue(name, tool) == RowValue("a", "x")
    ///     // (("name", "tool") = ('a', 'x'))
    ///
    /// - Parameters:
    ///
    ///   - lhs: A row value.
    ///
    ///   - rhs: A row value with as many elements as `lhs`.
    ///
    /// - Returns: An expression comparing the row values with the `=`
    ///   operator.
    public static func == (lhs: RowValue, rhs: RowValue) -> Expression<Bool?> {
        "=".infix(lhs, rhs)
    }

    /// Builds an expression that compares a row value with the single row a
    /// subquery returns.
    ///
    ///     RowValue(name, tool) == galleries.select(name, tool).limit(1)
    ///     // (("name", "tool") = (SELECT "name", "tool" FROM "GALLERY" LIMIT 1))
    ///
    /// - Parameters:
    ///
    ///   - lhs: A row value.
    ///
    ///   - rhs: A subquery that selects as many columns as `lhs` has elements.
    ///     Only its first row is compared.
    ///
    /// - Returns: An expression comparing the row value and the subquery with
    ///   the `=` operator.
    public static func == (lhs: RowValue, rhs: QueryType) -> Expression<Bool?> {
        "=".infix(lhs, "".wrap(rhs) as Expression<Void>)
    }

}
