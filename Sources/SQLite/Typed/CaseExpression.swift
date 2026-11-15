/// The operand and the `WHEN … THEN …` branches of a `CASE` expression under
/// construction.
struct CaseClauses: Sendable {
    var subject: Expressible?
    var branches = [Expressible]()

    func when(_ condition: Expressible, then result: Expressible) -> CaseClauses {
        var clauses = self
        clauses.branches.append(" ".join([
            Expression<Void>(literal: "WHEN"),
            condition,
            Expression<Void>(literal: "THEN"),
            result
        ]))
        return clauses
    }

    func expression<T>(else result: Expressible? = nil) -> Expression<T> {
        let clauses: [Expressible?] = [
            Expression<Void>(literal: "CASE"),
            subject,
            " ".join(branches),
            result.map { " ".join([Expression<Void>(literal: "ELSE"), $0]) },
            Expression<Void>(literal: "END")
        ]
        return Expression(" ".join(clauses.compactMap { $0 }).expression)
    }
}

// MARK: - Searched CASE

/// A searched `CASE` expression under construction.
///
///     let age = Expression<Int>("age")
///     caseWhen(age < 13, then: "child").when(age < 20, then: "teenager").else("adult")
///     // CASE WHEN ("age" < 13) THEN 'child' WHEN ("age" < 20) THEN 'teenager' ELSE 'adult' END
///
/// A builder is started with `caseWhen(_:then:)`, takes further branches with
/// `when(_:then:)` and is finished with `else(_:)` or with `end`. `T` is the
/// type of the finished expression. It is optional as soon as one branch is.
///
/// See SQLite [CASE expression](https://www.sqlite.org/lang_expr.html#case)
public struct CaseBuilder<T>: Sendable {
    fileprivate let clauses: CaseClauses

    fileprivate init(_ clauses: CaseClauses) {
        self.clauses = clauses
    }

    fileprivate init(_ condition: Expressible, _ result: Expressible) {
        self.init(CaseClauses().when(condition, then: result))
    }

    fileprivate func adding<U>(_ condition: Expressible, _ result: Expressible) -> CaseBuilder<U> {
        CaseBuilder<U>(clauses.when(condition, then: result))
    }
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
///     let isActive = Expression<Bool>("isActive")
///     caseWhen(isActive == false, then: 1).else(0)
///     // CASE WHEN ("isActive" = 0) THEN 1 ELSE 0 END
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool>, then: Expression<T>) -> CaseBuilder<T> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool?>, then: Expression<T>) -> CaseBuilder<T> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool>, then: T) -> CaseBuilder<T> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool?>, then: T) -> CaseBuilder<T> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
///     let isAdmin = Expression<Bool>("isAdmin")
///     let nickname = Expression<String?>("nickname")
///     caseWhen(isAdmin, then: nickname).else("anonymous")
///     // CASE WHEN "isAdmin" THEN "nickname" ELSE 'anonymous' END
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder of an optional expression that takes further branches
///   with `when(_:then:)` and is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool>, then: Expression<T?>) -> CaseBuilder<T?> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression, starting with its first branch.
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The result when `condition` holds.
///
/// - Returns: A builder of an optional expression that takes further branches
///   with `when(_:then:)` and is finished with `else(_:)` or `end`.
public func caseWhen<T: Value>(_ condition: Expression<Bool?>, then: Expression<T?>) -> CaseBuilder<T?> {
    CaseBuilder(condition, then)
}

extension CaseBuilder where T: Value {

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: Expression<T>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: Expression<T>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: T) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: T) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch whose result is optional,
    /// which makes the whole expression optional.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A builder of an optional expression with the branch added.
    public func when(_ condition: Expression<Bool>, then: Expression<T?>) -> CaseBuilder<T?> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch whose result is optional,
    /// which makes the whole expression optional.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A builder of an optional expression with the branch added.
    public func when(_ condition: Expression<Bool?>, then: Expression<T?>) -> CaseBuilder<T?> {
        adding(condition, then)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when no condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when no condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: T) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch whose result is
    /// optional, which makes the whole expression optional.
    ///
    /// - Parameter value: The result when no condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T?>) -> Expression<T?> {
        clauses.expression(else: value)
    }

    /// Finishes the expression without an `ELSE` branch. The result is `NULL`
    /// when no condition holds, so the expression is optional.
    public var end: Expression<T?> {
        clauses.expression()
    }

}

extension CaseBuilder where T: _OptionalType, T.WrappedType: Value {

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: Expression<T>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: Expression<T>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: Expression<T.WrappedType>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: Expression<T.WrappedType>) -> CaseBuilder<T> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold. `nil`
    ///     is `NULL`.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: T.WrappedType?) -> CaseBuilder<T> {
        adding(condition, Expression<T>(value: then))
    }

    /// Adds a `WHEN condition THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The result when `condition` is the first one to hold. `nil`
    ///     is `NULL`.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: T.WrappedType?) -> CaseBuilder<T> {
        adding(condition, Expression<T>(value: then))
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when no condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when no condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T.WrappedType>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when no condition holds. `nil` is `NULL`.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: T.WrappedType?) -> Expression<T> {
        clauses.expression(else: Expression<T>(value: value))
    }

    /// Finishes the expression without an `ELSE` branch. The result is `NULL`
    /// when no condition holds.
    public var end: Expression<T> {
        clauses.expression()
    }

}

// MARK: - Simple CASE

/// A simple `CASE` expression under construction, which compares one operand
/// with the value of each branch.
///
///     let type = Expression<String>("type")
///     `case`(type).when("image", then: 1).when("video", then: 2).end
///     // CASE "type" WHEN 'image' THEN 1 WHEN 'video' THEN 2 END
///
/// A builder is started with `` `case`(_:) ``, takes branches with
/// `when(_:then:)` and is finished with `else(_:)` or with `end`. `E` is the
/// type of the operand. `T` is the type of the finished expression: it is
/// `Never` until the first branch is added, and optional as soon as one
/// branch is.
///
/// See SQLite [CASE expression](https://www.sqlite.org/lang_expr.html#case)
public struct SimpleCaseBuilder<E: Value, T>: Sendable {
    fileprivate let clauses: CaseClauses

    fileprivate init(_ clauses: CaseClauses) {
        self.clauses = clauses
    }

    fileprivate func adding<U>(_ value: Expressible, _ result: Expressible) -> SimpleCaseBuilder<E, U> {
        SimpleCaseBuilder<E, U>(clauses.when(value, then: result))
    }
}

/// Builds a simple `CASE` expression, which compares `subject` with the value
/// of each branch.
///
///     let type = Expression<String>("type")
///     `case`(type).when("image", then: 1).when("video", then: 2).else(0)
///     // CASE "type" WHEN 'image' THEN 1 WHEN 'video' THEN 2 ELSE 0 END
///
/// - Parameter subject: The operand that the branches are compared with.
///
/// - Returns: A builder that takes branches with `when(_:then:)` and, once it
///   has one, is finished with `else(_:)` or `end`.
public func `case`<E: Value>(_ subject: Expression<E>) -> SimpleCaseBuilder<E, Never> {
    SimpleCaseBuilder(CaseClauses(subject: subject))
}

/// Builds a simple `CASE` expression, which compares `subject` with the value
/// of each branch. A `NULL` operand matches no branch.
///
/// - Parameter subject: The operand that the branches are compared with.
///
/// - Returns: A builder that takes branches with `when(_:then:)` and, once it
///   has one, is finished with `else(_:)` or `end`.
public func `case`<E: Value>(_ subject: Expression<E?>) -> SimpleCaseBuilder<E, Never> {
    SimpleCaseBuilder(CaseClauses(subject: subject))
}

extension SimpleCaseBuilder where T == Never {

    /// Adds the first `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when the operand equals `value`.
    ///
    /// - Returns: A builder with the branch added.
    public func when<R: Value>(_ value: E, then: Expression<R>) -> SimpleCaseBuilder<E, R> {
        adding(value, then)
    }

    /// Adds the first `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when the operand equals `value`.
    ///
    /// - Returns: A builder with the branch added.
    public func when<R: Value>(_ value: E, then: R) -> SimpleCaseBuilder<E, R> {
        adding(value, then)
    }

    /// Adds the first `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when the operand equals `value`.
    ///
    /// - Returns: A builder of an optional expression with the branch added.
    public func when<R: Value>(_ value: E, then: Expression<R?>) -> SimpleCaseBuilder<E, R?> {
        adding(value, then)
    }

}

extension SimpleCaseBuilder where T: Value {

    /// Adds a `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: Expression<T>) -> SimpleCaseBuilder<E, T> {
        adding(value, then)
    }

    /// Adds a `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: T) -> SimpleCaseBuilder<E, T> {
        adding(value, then)
    }

    /// Adds a `WHEN value THEN result` branch whose result is optional, which
    /// makes the whole expression optional.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///
    /// - Returns: A builder of an optional expression with the branch added.
    public func when(_ value: E, then: Expression<T?>) -> SimpleCaseBuilder<E, T?> {
        adding(value, then)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when the operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when the operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: T) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch whose result is
    /// optional, which makes the whole expression optional.
    ///
    /// - Parameter value: The result when the operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T?>) -> Expression<T?> {
        clauses.expression(else: value)
    }

    /// Finishes the expression without an `ELSE` branch. The result is `NULL`
    /// when the operand equals no value, so the expression is optional.
    public var end: Expression<T?> {
        clauses.expression()
    }

}

extension SimpleCaseBuilder where T: _OptionalType, T.WrappedType: Value {

    /// Adds a `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: Expression<T>) -> SimpleCaseBuilder<E, T> {
        adding(value, then)
    }

    /// Adds a `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: Expression<T.WrappedType>) -> SimpleCaseBuilder<E, T> {
        adding(value, then)
    }

    /// Adds a `WHEN value THEN result` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The result when `value` is the first one the operand equals.
    ///     `nil` is `NULL`.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: T.WrappedType?) -> SimpleCaseBuilder<E, T> {
        adding(value, Expression<T>(value: then))
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when the operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when the operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: Expression<T.WrappedType>) -> Expression<T> {
        clauses.expression(else: value)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter value: The result when the operand equals no value. `nil`
    ///   is `NULL`.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ value: T.WrappedType?) -> Expression<T> {
        clauses.expression(else: Expression<T>(value: value))
    }

    /// Finishes the expression without an `ELSE` branch. The result is `NULL`
    /// when the operand equals no value.
    public var end: Expression<T> {
        clauses.expression()
    }

}

// MARK: - CASE … THEN RAISE(…)

/// Builds a searched `CASE` expression whose branches have no value, as a call
/// of `raise` has none. In a trigger body the finished expression is the
/// statement `SELECT CASE … END`.
///
///     caseWhen(NEW[position] < 0, then: raise(.abort, "position must not be negative")).end
///     // CASE WHEN ("NEW"."position" < 0) THEN RAISE(ABORT, 'position must not be negative') END
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The expression that is evaluated when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen(_ condition: Expression<Bool>, then: Expression<Void>) -> CaseBuilder<Void> {
    CaseBuilder(condition, then)
}

/// Builds a searched `CASE` expression whose branches have no value, as a call
/// of `raise` has none. In a trigger body the finished expression is the
/// statement `SELECT CASE … END`.
///
/// - Parameters:
///
///   - condition: The condition of the first branch.
///
///   - then: The expression that is evaluated when `condition` holds.
///
/// - Returns: A builder that takes further branches with `when(_:then:)` and
///   is finished with `else(_:)` or `end`.
public func caseWhen(_ condition: Expression<Bool?>, then: Expression<Void>) -> CaseBuilder<Void> {
    CaseBuilder(condition, then)
}

extension CaseBuilder where T == Void {

    /// Adds a `WHEN condition THEN expression` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The expression that is evaluated when `condition` is the
    ///     first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool>, then: Expression<Void>) -> CaseBuilder<Void> {
        adding(condition, then)
    }

    /// Adds a `WHEN condition THEN expression` branch.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition of the branch.
    ///
    ///   - then: The expression that is evaluated when `condition` is the
    ///     first one to hold.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ condition: Expression<Bool?>, then: Expression<Void>) -> CaseBuilder<Void> {
        adding(condition, then)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter expression: The expression that is evaluated when no
    ///   condition holds.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ expression: Expression<Void>) -> Expression<Void> {
        clauses.expression(else: expression)
    }

    /// Finishes the expression without an `ELSE` branch.
    public var end: Expression<Void> {
        clauses.expression()
    }

}

extension SimpleCaseBuilder where T == Never {

    /// Adds the first `WHEN value THEN expression` branch, for an expression
    /// that has no value, as a call of `raise` has none.
    ///
    ///     `case`(NEW[type]).when("video", then: raise(.abort, "cannot attach a label to a video")).end
    ///     // CASE "NEW"."type" WHEN 'video' THEN RAISE(ABORT, 'cannot attach a label to a video') END
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The expression that is evaluated when the operand equals
    ///     `value`.
    ///
    /// - Returns: A builder with the branch added.
    public func when(_ value: E, then: Expression<Void>) -> SimpleCaseBuilder<E, Void> {
        adding(value, then)
    }

}

extension SimpleCaseBuilder where T == Void {

    /// Adds a `WHEN value THEN expression` branch.
    ///
    /// - Parameters:
    ///
    ///   - value: The value the operand is compared with.
    ///
    ///   - then: The expression that is evaluated when `value` is the first
    ///     one the operand equals.
    ///
    /// - Returns: A copy of the builder with the branch added.
    public func when(_ value: E, then: Expression<Void>) -> SimpleCaseBuilder<E, Void> {
        adding(value, then)
    }

    /// Finishes the expression with an `ELSE` branch.
    ///
    /// - Parameter expression: The expression that is evaluated when the
    ///   operand equals no value.
    ///
    /// - Returns: The `CASE` expression.
    public func `else`(_ expression: Expression<Void>) -> Expression<Void> {
        clauses.expression(else: expression)
    }

    /// Finishes the expression without an `ELSE` branch.
    public var end: Expression<Void> {
        clauses.expression()
    }

}

// MARK: - iif

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
///     let x = Expression<Int>("x")
///     iif(x > 1, "big", "small")
///     // iif(("x" > 1), 'big', 'small')
///
/// The function requires SQLite 3.32.0 or later. `caseWhen(_:then:)` builds
/// the same expression for any version.
///
/// See SQLite [iif()](https://www.sqlite.org/lang_corefunc.html#iif)
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool>, _ then: Expression<T>, _ otherwise: Expression<T>) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool?>, _ then: Expression<T>, _ otherwise: Expression<T>) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool>, _ then: T, _ otherwise: T) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool?>, _ then: T, _ otherwise: T) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool>, _ then: Expression<T>, _ otherwise: T) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool?>, _ then: Expression<T>, _ otherwise: T) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool>, _ then: T, _ otherwise: Expression<T>) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool?>, _ then: T, _ otherwise: Expression<T>) -> Expression<T> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An optional expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool>, _ then: Expression<T?>, _ otherwise: Expression<T?>) -> Expression<T?> {
    "iif".wrap([condition, then, otherwise])
}

/// Builds an expression that calls the `iif` function, a two-way `CASE`.
///
/// - Parameters:
///
///   - condition: The condition to test.
///
///   - then: The result when `condition` holds.
///
///   - otherwise: The result when `condition` does not hold.
///
/// - Returns: An optional expression calling the `iif` function.
public func iif<T: Value>(_ condition: Expression<Bool?>, _ then: Expression<T?>, _ otherwise: Expression<T?>) -> Expression<T?> {
    "iif".wrap([condition, then, otherwise])
}
