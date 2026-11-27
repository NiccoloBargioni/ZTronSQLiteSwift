/// When a trigger runs, relative to the statement that fires it.
///
/// See SQLite [CREATE TRIGGER](https://www.sqlite.org/lang_createtrigger.html)
public enum TriggerTiming: String, Sendable {
    /// The trigger runs before the row is inserted, updated or deleted.
    case before = "BEFORE"
    /// The trigger runs after the row is inserted, updated or deleted.
    case after = "AFTER"
    /// The trigger runs in place of the statement. SQLite allows it only on
    /// a view, where `View.createTrigger(_:insteadOf:)` uses it.
    case insteadOf = "INSTEAD OF"
}

/// The kind of statement that fires a trigger.
public enum TriggerEvent: Sendable {
    /// An `INSERT`.
    case insert
    /// A `DELETE`.
    case delete
    // swiftlint:disable identifier_name
    /// An `UPDATE`. With columns, an `UPDATE OF` that fires only when the
    /// statement assigns one of them. The column names must not be
    /// namespaced.
    case update(of: [Expressible] = [])
    // swiftlint:enable identifier_name

    fileprivate var clause: Expressible {
        switch self {
        case .insert:
            return Expression<Void>(literal: "INSERT")
        case .delete:
            return Expression<Void>(literal: "DELETE")
        case .update(let columns):
            guard !columns.isEmpty else {
                return Expression<Void>(literal: "UPDATE")
            }
            return " ".join([Expression<Void>(literal: "UPDATE OF"), ", ".join(columns)])
        }
    }
}

/// What the `RAISE` function does to the statement that fired the trigger.
///
/// See SQLite [The RAISE() function](https://www.sqlite.org/lang_createtrigger.html#raise)
public enum RaiseAction: String, Sendable {
    /// Skips the rest of the trigger, and the triggers still to run for the
    /// current row, without an error. In a `BEFORE` trigger it also skips the
    /// change of the current row; in an `AFTER` trigger the row has been
    /// changed already, and the change is kept. No change is undone. It takes
    /// no error message.
    case ignore = "IGNORE"
    /// Fails the statement and rolls back the current transaction.
    case rollback = "ROLLBACK"
    /// Fails the statement and undoes the changes it has made so far.
    case abort = "ABORT"
    /// Fails the statement and keeps the changes it has made so far.
    case fail = "FAIL"
}

/// The row being inserted, or the new values of the row being updated, for
/// use inside a trigger: `NEW[column]` is `"NEW"."column"`.
public let NEW = Table("NEW")

/// The row being deleted, or the old values of the row being updated, for use
/// inside a trigger: `OLD[column]` is `"OLD"."column"`.
public let OLD = Table("OLD")

// MARK: - RAISE

/// Builds a call of the `RAISE` function, which is only allowed inside a
/// trigger.
///
///     raise(.abort, "cannot attach a label to a video")
///     // RAISE(ABORT, 'cannot attach a label to a video')
///
/// The expression is a statement of a trigger body, where it is written as
/// `SELECT RAISE(…)`, or a branch of a `CASE` expression. The message is a
/// binding, so it is quoted by the library.
///
/// - Parameters:
///
///   - action: What happens to the statement that fired the trigger.
///
///   - message: The message of the error the statement fails with. It is
///     not used by `.ignore`, which raises no error.
///
/// - Returns: An expression calling the `RAISE` function.
public func raise(_ action: RaiseAction, _ message: String = "") -> Expression<Void> {
    guard action != .ignore else {
        return Expression(literal: "RAISE(\(action.rawValue))")
    }
    return Expression("RAISE(\(action.rawValue), ?)", [message])
}

/// Builds a statement for a trigger body that calls the `RAISE` function when
/// a condition holds. It needs no table to select from.
///
///     raiseWhen(NEW[position] < 0, .abort, "position must not be negative")
///     // SELECT RAISE(ABORT, 'position must not be negative') WHERE ("NEW"."position" < 0)
///
/// - Parameters:
///
///   - condition: The condition under which the function is called.
///
///   - action: What happens to the statement that fired the trigger.
///
///   - message: The message of the error the statement fails with. It is
///     not used by `.ignore`, which raises no error.
///
/// - Returns: A statement for the body of a trigger.
public func raiseWhen(_ condition: Expression<Bool>, _ action: RaiseAction, _ message: String = "") -> Select<Void> {
    select(raise(action, message), where: condition)
}

/// Builds a statement for a trigger body that calls the `RAISE` function when
/// a condition holds. It needs no table to select from.
///
/// - Parameters:
///
///   - condition: The condition under which the function is called.
///
///   - action: What happens to the statement that fired the trigger.
///
///   - message: The message of the error the statement fails with. It is
///     not used by `.ignore`, which raises no error.
///
/// - Returns: A statement for the body of a trigger.
public func raiseWhen(_ condition: Expression<Bool?>, _ action: RaiseAction, _ message: String = "") -> Select<Void> {
    select(raise(action, message), where: condition)
}

/// Builds a statement for a trigger body that calls the `RAISE` function when
/// a subquery holds. It needs no table to select from.
///
///     raiseWhen(media.filter(type == "video" && name == NEW[image]).exists, .abort, "cannot attach a label to a video")
///     // SELECT RAISE(ABORT, 'cannot attach a label to a video')
///     //   WHERE EXISTS (SELECT * FROM "VISUAL_MEDIA" WHERE (("type" = 'video') AND ("name" = "NEW"."image")))
///
/// - Parameters:
///
///   - condition: The subquery under which the function is called, such as
///     the `exists` of a query.
///
///   - action: What happens to the statement that fired the trigger.
///
///   - message: The message of the error the statement fails with. It is
///     not used by `.ignore`, which raises no error.
///
/// - Returns: A statement for the body of a trigger.
public func raiseWhen(_ condition: Select<Bool>, _ action: RaiseAction, _ message: String = "") -> Select<Void> {
    select(raise(action, message), where: condition.condition)
}

extension Select where T == Bool {

    /// The select as a condition, for a trigger’s `WHEN` clause, for
    /// `raiseWhen` or for a `CASE` expression. The `exists` of a query
    /// becomes `EXISTS (…)`, any other select a subquery in parentheses.
    ///
    ///     !media.filter(name == NEW[image]).exists.condition
    ///     // NOT (EXISTS (SELECT * FROM "VISUAL_MEDIA" WHERE ("name" = "NEW"."image")))
    public var condition: Expression<Bool> {
        // `QueryType.exists` is the statement `SELECT EXISTS (…)`. Without its first keyword it
        // is the expression `EXISTS (…)`. A select that only starts the same way, such as
        // `SELECT EXISTS (…) OR …`, is not one; `isExists` tells them apart.
        let keyword = "SELECT "
        guard isExists, template.hasPrefix("\(keyword)EXISTS ") else {
            return "".wrap(self)
        }
        return Expression(String(template.dropFirst(keyword.count)), bindings)
    }

}

// MARK: - Trigger bodies

/// A statement that is allowed in the body of a trigger: an `INSERT`, an
/// `UPDATE`, a `DELETE` or a `SELECT`.
///
/// SQLite restricts these statements inside a trigger: among other things
/// their table names must not be qualified, and an `INSERT` cannot use
/// `DEFAULT VALUES`. See SQLite
/// [CREATE TRIGGER](https://www.sqlite.org/lang_createtrigger.html)
public protocol TriggerStatement: Expressible {}

extension Insert: TriggerStatement {}

extension Update: TriggerStatement {}

extension Delete: TriggerStatement {}

extension Select: TriggerStatement {}

/// Collects the statements of a trigger body.
///
///     users.createTrigger("log_new_user", .after, .insert) {
///         logs.insert(message <- NEW[email])              // an INSERT, UPDATE or DELETE
///         raiseWhen(NEW[age] < 0, .abort, "invalid age")  // a statement built by `raiseWhen`
///         raise(.ignore)                                  // an expression, selected: SELECT RAISE(IGNORE)
///         users.select(email).filter(age > NEW[age])      // a query: SELECT "email" FROM "users" WHERE …
///     }
@resultBuilder
public enum TriggerBodyBuilder {

    /// An `INSERT`, `UPDATE`, `DELETE` or `SELECT` statement.
    public static func buildExpression<S: TriggerStatement>(_ statement: S) -> [any TriggerStatement] {
        [statement]
    }

    /// A list of statements, built elsewhere.
    public static func buildExpression(_ statements: [any TriggerStatement]) -> [any TriggerStatement] {
        statements
    }

    /// An expression, which becomes the statement `SELECT <expression>`: a
    /// call of `raise`, a `CASE` whose branches call it, or a call of a
    /// custom function.
    public static func buildExpression<T>(_ expression: Expression<T>) -> [any TriggerStatement] {
        [select(expression)]
    }

    /// A query, which becomes its `SELECT` statement.
    public static func buildExpression(_ query: QueryType) -> [any TriggerStatement] {
        [Select<Void>(query.expression)]
    }

    /// The statements of a body, in the order they are written.
    public static func buildBlock(_ components: [any TriggerStatement]...) -> [any TriggerStatement] {
        components.flatMap { $0 }
    }

    /// The statements of an `if` without an `else`.
    public static func buildOptional(_ component: [any TriggerStatement]?) -> [any TriggerStatement] {
        component ?? []
    }

    /// The statements of the first branch of an `if` or a `switch`.
    public static func buildEither(first component: [any TriggerStatement]) -> [any TriggerStatement] {
        component
    }

    /// The statements of a later branch of an `if` or a `switch`.
    public static func buildEither(second component: [any TriggerStatement]) -> [any TriggerStatement] {
        component
    }

    /// The statements of a `for` loop.
    public static func buildArray(_ components: [[any TriggerStatement]]) -> [any TriggerStatement] {
        components.flatMap { $0 }
    }

}

// MARK: - CREATE TRIGGER / DROP TRIGGER

extension Table {

    /// Builds a `CREATE TRIGGER` statement for the table.
    ///
    ///     labels.createTrigger("forbid_label_on_video", ifNotExists: true, .before, .insert,
    ///                          when: media.filter(type == "video" && name == NEW[image]).exists) {
    ///         raise(.abort, "cannot attach a label to a video")
    ///     }
    ///     // CREATE TRIGGER IF NOT EXISTS "forbid_label_on_video" BEFORE INSERT ON "LABEL" FOR EACH ROW
    ///     //   WHEN EXISTS (SELECT * FROM "VISUAL_MEDIA" WHERE (("type" = 'video') AND ("name" = "NEW"."image")))
    ///     //   BEGIN SELECT RAISE(ABORT, 'cannot attach a label to a video'); END
    ///
    /// The statement cannot have parameters, so every value in the condition
    /// and in the body is written into it as a literal, quoted by the
    /// library.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the table, if the table has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - timing: Whether the trigger runs before or after the statement
    ///     that fires it.
    ///
    ///   - event: The kind of statement that fires the trigger.
    ///
    ///   - when: A condition that restricts the rows the trigger runs for. It
    ///     may refer to `NEW` and `OLD`.
    ///
    ///     Default: `nil`
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              _ timing: TriggerTiming, _ event: TriggerEvent, when: Expression<Bool>? = nil,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, timing, event, when, body())
    }

    /// Builds a `CREATE TRIGGER` statement for the table.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the table, if the table has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - timing: Whether the trigger runs before or after the statement
    ///     that fires it.
    ///
    ///   - event: The kind of statement that fires the trigger.
    ///
    ///   - when: A condition that restricts the rows the trigger runs for. It
    ///     may refer to `NEW` and `OLD`.
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              _ timing: TriggerTiming, _ event: TriggerEvent, when: Expression<Bool?>,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, timing, event, when, body())
    }

    /// Builds a `CREATE TRIGGER` statement for the table.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the table, if the table has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - timing: Whether the trigger runs before or after the statement
    ///     that fires it.
    ///
    ///   - event: The kind of statement that fires the trigger.
    ///
    ///   - when: A subquery that restricts the rows the trigger runs for,
    ///     such as the `exists` of a query. It may refer to `NEW` and `OLD`.
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              _ timing: TriggerTiming, _ event: TriggerEvent, when: Select<Bool>,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, timing, event, when.condition, body())
    }

    /// Builds a `DROP TRIGGER` statement.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the table, if the table has one, or with `temp` for a
    ///     temporary trigger.
    ///
    ///   - temporary: Whether the trigger is a temporary one, which is in the
    ///     `temp` database whatever the database of the table.
    ///
    ///     Default: `false`
    ///
    ///   - ifExists: Whether the statement does nothing when there is no
    ///     trigger of that name.
    ///
    ///     Default: `false`
    ///
    /// - Returns: A `DROP TRIGGER` statement.
    public func dropTrigger(_ name: String, temporary: Bool = false, ifExists: Bool = false) -> String {
        dropTrigger(name, temporary, ifExists)
    }

}

extension View {

    /// Builds a `CREATE TRIGGER` statement for the view. A trigger on a view
    /// runs instead of the statement that fires it.
    ///
    ///     names.createTrigger("insert_name", insteadOf: .insert) {
    ///         users.insert(name <- NEW[name])
    ///     }
    ///     // CREATE TRIGGER "insert_name" INSTEAD OF INSERT ON "names" FOR EACH ROW
    ///     //   BEGIN INSERT INTO "users" ("name") VALUES ("NEW"."name"); END
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the view, if the view has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - event: The kind of statement that the trigger replaces.
    ///
    ///   - when: A condition that restricts the rows the trigger runs for. It
    ///     may refer to `NEW` and `OLD`.
    ///
    ///     Default: `nil`
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              insteadOf event: TriggerEvent, when: Expression<Bool>? = nil,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, .insteadOf, event, when, body())
    }

    /// Builds a `CREATE TRIGGER` statement for the view. A trigger on a view
    /// runs instead of the statement that fires it.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the view, if the view has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - event: The kind of statement that the trigger replaces.
    ///
    ///   - when: A condition that restricts the rows the trigger runs for. It
    ///     may refer to `NEW` and `OLD`.
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              insteadOf event: TriggerEvent, when: Expression<Bool?>,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, .insteadOf, event, when, body())
    }

    /// Builds a `CREATE TRIGGER` statement for the view. A trigger on a view
    /// runs instead of the statement that fires it.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the view, if the view has one, unless the trigger is
    ///     temporary: SQLite does not allow a qualified name for it.
    ///
    ///   - temporary: Whether the trigger is created in the `temp` database
    ///     and dropped when the connection closes. Drop it earlier with
    ///     `dropTrigger(_:temporary: true)`.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when a trigger of
    ///     that name exists already.
    ///
    ///     Default: `false`
    ///
    ///   - event: The kind of statement that the trigger replaces.
    ///
    ///   - when: A subquery that restricts the rows the trigger runs for,
    ///     such as the `exists` of a query. It may refer to `NEW` and `OLD`.
    ///
    ///   - body: The statements the trigger runs for each row. SQLite
    ///     requires at least one.
    ///
    /// - Returns: A `CREATE TRIGGER` statement.
    public func createTrigger(_ name: String, temporary: Bool = false, ifNotExists: Bool = false,
                              insteadOf event: TriggerEvent, when: Select<Bool>,
                              @TriggerBodyBuilder body: () -> [any TriggerStatement]) -> String {
        createTrigger(name, temporary, ifNotExists, .insteadOf, event, when.condition, body())
    }

    /// Builds a `DROP TRIGGER` statement.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the trigger. It is qualified with the database
    ///     of the view, if the view has one, or with `temp` for a
    ///     temporary trigger.
    ///
    ///   - temporary: Whether the trigger is a temporary one, which is in the
    ///     `temp` database whatever the database of the view.
    ///
    ///     Default: `false`
    ///
    ///   - ifExists: Whether the statement does nothing when there is no
    ///     trigger of that name.
    ///
    ///     Default: `false`
    ///
    /// - Returns: A `DROP TRIGGER` statement.
    public func dropTrigger(_ name: String, temporary: Bool = false, ifExists: Bool = false) -> String {
        dropTrigger(name, temporary, ifExists)
    }

}

// MARK: - Private

private extension SchemaType {

    // swiftlint:disable:next function_parameter_count
    func createTrigger(_ name: String, _ temporary: Bool, _ ifNotExists: Bool, _ timing: TriggerTiming,
                       _ event: TriggerEvent, _ when: Expressible?, _ body: [any TriggerStatement]) -> String {
        // "A trigger normally exists in the same database as the table named after the "ON"
        // keyword in the CREATE TRIGGER statement. Except, it is possible to create a TEMP TRIGGER
        // on a table in another database."
        //
        // So a temporary trigger keeps its name unqualified, as SQLite requires, and qualifies the
        // table. Any other trigger carries the database in its name, like an index does.
        //
        // https://www.sqlite.org/lang_createtrigger.html
        let clauses: [Expressible?] = [
            Expression<Void>(literal: temporary ? "CREATE TEMPORARY TRIGGER" : "CREATE TRIGGER"),
            ifNotExists ? Expression<Void>(literal: "IF NOT EXISTS") : nil,
            temporary ? Expression<Void>(name) : database(namespace: name),
            Expression<Void>(literal: timing.rawValue),
            event.clause,
            Expression<Void>(literal: "ON"),
            temporary ? tableName() : tableName(qualified: false),
            Expression<Void>(literal: "FOR EACH ROW"),
            when.map { " ".join([Expression<Void>(literal: "WHEN"), $0]) },
            Expression<Void>(literal: "BEGIN"),
            body.isEmpty ? nil : " ".join(body.map { "".join([$0, Expression<Void>(literal: ";")]) }),
            Expression<Void>(literal: "END")
        ]

        return " ".join(clauses.compactMap { $0 }).asSQL()
    }

    func dropTrigger(_ name: String, _ temporary: Bool, _ ifExists: Bool) -> String {
        // A temporary trigger lives in `temp`, whatever the database of its table.
        let clauses: [Expressible?] = [
            Expression<Void>(literal: "DROP TRIGGER"),
            ifExists ? Expression<Void>(literal: "IF EXISTS") : nil,
            temporary ? ".".join([Expression<Void>("temp"), Expression<Void>(name)]) : database(namespace: name)
        ]

        return " ".join(clauses.compactMap { $0 }).asSQL()
    }

}

/// `SELECT <expression> [WHERE <condition>]`, the only form of `SELECT` that
/// needs no table.
private func select(_ expression: Expressible, where condition: Expressible? = nil) -> Select<Void> {
    let clauses: [Expressible?] = [
        Expression<Void>(literal: "SELECT"),
        expression,
        condition.map { " ".join([Expression<Void>(literal: "WHERE"), $0]) }
    ]

    return Select(" ".join(clauses.compactMap { $0 }).expression)
}
