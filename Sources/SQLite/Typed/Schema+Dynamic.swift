// MARK: - Column Descriptions

/// When a deferrable foreign key constraint is checked.
///
/// - SeeAlso: <https://www.sqlite.org/foreignkeys.html#fk_deferred>
public enum Deferrable: String, Sendable {
    /// The constraint is checked when the transaction commits.
    case initiallyDeferred = "DEFERRABLE INITIALLY DEFERRED"

    /// The constraint is checked at the end of each statement, unless
    /// `PRAGMA defer_foreign_keys` is on.
    case initiallyImmediate = "DEFERRABLE INITIALLY IMMEDIATE"
}

/// The `REFERENCES` clause of a column that is described at run time.
public struct ColumnReference: Sendable {
    /// The referenced table.
    public let table: QueryType

    /// The referenced column.
    public let column: Expressible

    /// The action taken when the referenced key is updated.
    public let update: TableBuilder.Dependency?

    /// The action taken when the referenced row is deleted.
    public let delete: TableBuilder.Dependency?

    /// When the constraint is checked. `nil` leaves it not deferrable.
    public let deferrable: Deferrable?

    /// Describes a `REFERENCES` clause.
    ///
    /// - Parameters:
    ///
    ///   - table: The referenced table.
    ///
    ///   - column: The referenced column.
    ///
    ///   - update: The action taken when the referenced key is updated.
    ///
    ///     Default: `nil`
    ///
    ///   - delete: The action taken when the referenced row is deleted.
    ///
    ///     Default: `nil`
    ///
    ///   - deferrable: When the constraint is checked.
    ///
    ///     Default: `nil`
    public init(_ table: QueryType, _ column: Expressible, update: TableBuilder.Dependency? = nil,
                delete: TableBuilder.Dependency? = nil, deferrable: Deferrable? = nil) {
        self.table = table
        self.column = column
        self.update = update
        self.delete = delete
        self.deferrable = deferrable
    }
}

/// A column whose name and type are only known at run time.
///
/// The typed `column` and `addColumn` functions take the column's type from
/// an `Expression`. A schema tool that reads its columns from data has a name
/// and a declared type instead, and describes the column with a `ColumnSpec`.
public struct ColumnSpec: Sendable {
    /// The column's name.
    public let name: String

    /// The column's declared type.
    public let datatype: String

    /// The column-level `PRIMARY KEY` constraint, if any.
    public let primaryKey: PrimaryKey?

    /// Whether the column accepts `NULL`.
    public let null: Bool

    /// Whether the column has a `UNIQUE` constraint.
    public let unique: Bool

    /// The condition of the column's `CHECK` constraint, if any.
    public let check: Expressible?

    /// The column's `DEFAULT` value, if any.
    public let defaultValue: Expressible?

    /// The column's collating sequence, if any.
    public let collate: Collation?

    /// The expression of a generated column, or `nil` for an ordinary column.
    public let generatedAs: Expressible?

    /// Whether a generated column is `STORED` rather than `VIRTUAL`.
    public let stored: Bool

    /// The column's `REFERENCES` clause, if any.
    public let references: ColumnReference?

    /// Describes a column.
    ///
    /// - Parameters:
    ///
    ///   - name: The column's name. It is quoted as an identifier.
    ///
    ///   - datatype: The column's declared type, such as `"INTEGER"` or
    ///     `"varchar(30)"`. It is SQL, not a value: it is written into the
    ///     statement as it is, so it must not come from untrusted input.
    ///
    ///   - primaryKey: Adds a `PRIMARY KEY` constraint to the column.
    ///
    ///     Default: `nil`
    ///
    ///   - null: Whether the column accepts `NULL`.
    ///
    ///     Default: `true`
    ///
    ///   - unique: Adds a `UNIQUE` constraint to the column.
    ///
    ///     Default: `false`
    ///
    ///   - check: The condition of a `CHECK` constraint on the column.
    ///
    ///     Default: `nil`
    ///
    ///   - defaultValue: The column's `DEFAULT` value.
    ///
    ///     Default: `nil`
    ///
    ///   - collate: The column's collating sequence.
    ///
    ///     Default: `nil`
    ///
    ///   - generatedAs: Makes the column a generated column that is computed
    ///     from this expression.
    ///
    ///     Default: `nil`
    ///
    ///   - stored: Whether a generated column is `STORED` rather than
    ///     `VIRTUAL`. Ignored unless `generatedAs` is given.
    ///
    ///     Default: `false`
    ///
    ///   - references: Adds a `REFERENCES` clause to the column.
    ///
    ///     Default: `nil`
    public init(_ name: String, datatype: String, primaryKey: PrimaryKey? = nil, null: Bool = true,
                unique: Bool = false, check: Expressible? = nil, defaultValue: Expressible? = nil,
                collate: Collation? = nil, generatedAs: Expressible? = nil, stored: Bool = false,
                references: ColumnReference? = nil) {
        self.name = name
        self.datatype = datatype
        self.primaryKey = primaryKey
        self.null = null
        self.unique = unique
        self.check = check
        self.defaultValue = defaultValue
        self.collate = collate
        self.generatedAs = generatedAs
        self.stored = stored
        self.references = references
    }

    /// The column definition, as it is written in `CREATE TABLE` and in
    /// `ALTER TABLE … ADD COLUMN`.
    var clause: Expressible {
        definition(
            Expression<Void>(name), datatype, primaryKey, null, unique, check.map(parenthesized), defaultValue,
            references.map { ($0.table, $0.column) }, collate,
            generated: generatedClause, update: references?.update, delete: references?.delete,
            deferrable: references?.deferrable
        )
    }

    // The expression of a generated column has to be enclosed in parentheses.
    //
    // https://www.sqlite.org/gencol.html
    private var generatedClause: Expressible? {
        generatedAs.map {
            " ".join([
                Expression<Void>(literal: "GENERATED ALWAYS AS"),
                parenthesized($0),
                Expression<Void>(literal: stored ? "STORED" : "VIRTUAL")
            ])
        }
    }
}

// MARK: - CREATE TABLE

extension TableBuilder {
    /// Adds a column that is described at run time.
    ///
    /// - Parameter spec: The description of the column.
    public func column(_ spec: ColumnSpec) {
        definitions.append(spec.clause)
    }

    /// Adds a named `CHECK` constraint to the table.
    ///
    /// - Parameters:
    ///
    ///   - condition: The condition every row has to meet.
    ///
    ///   - name: The name of the constraint.
    public func check(_ condition: Expressible, name: String) {
        definitions.append(" ".join([constraint(name), Expression<Void>(literal: "CHECK"), parenthesized(condition)]))
    }

    /// Adds a named `UNIQUE` constraint to the table.
    ///
    /// - Parameters:
    ///
    ///   - columns: The columns that have to be unique together.
    ///
    ///   - name: The name of the constraint.
    public func unique(_ columns: [Expressible], name: String) {
        definitions.append(" ".join([constraint(name), "UNIQUE".prefix(columns)]))
    }

    /// Adds a `FOREIGN KEY` constraint that can be deferred and named.
    ///
    /// - Parameters:
    ///
    ///   - columns: The referencing columns of the table being built.
    ///
    ///   - table: The referenced table.
    ///
    ///   - other: The referenced columns, one for each of `columns` and in
    ///     the same order.
    ///
    ///   - update: The action taken when a referenced key is updated.
    ///
    ///     Default: `nil`
    ///
    ///   - delete: The action taken when a referenced row is deleted.
    ///
    ///     Default: `nil`
    ///
    ///   - deferrable: When the constraint is checked. `nil` leaves it not
    ///     deferrable.
    ///
    ///   - name: The name of the constraint.
    ///
    ///     Default: `nil`
    ///
    /// - Precondition: `columns` and `other` have the same number of elements.
    public func foreignKey(_ columns: [Expressible], references table: QueryType, _ other: [Expressible],
                           update: Dependency? = nil, delete: Dependency? = nil,
                           deferrable: Deferrable?, name: String? = nil) {
        precondition(columns.count == other.count)

        let clauses: [Expressible?] = [
            name.map(constraint),
            "FOREIGN KEY".prefix(columns),
            reference((table, ", ".join(other)), update: update, delete: delete, deferrable: deferrable)
        ]

        definitions.append(" ".join(clauses.compactMap { $0 }))
    }
}

extension Table {
    /// Builds a `CREATE TABLE` statement for a table that can be `STRICT`.
    ///
    /// - Parameters:
    ///
    ///   - temporary: Whether the table is dropped when the connection is
    ///     closed.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when the table
    ///     already exists.
    ///
    ///     Default: `false`
    ///
    ///   - withoutRowid: Whether the table is a `WITHOUT ROWID` table.
    ///
    ///     Default: `false`
    ///
    ///   - strict: Whether the table is a `STRICT` table, which enforces the
    ///     declared types of its columns. Needs SQLite 3.37.
    ///
    ///   - block: A block that adds the columns and constraints of the table
    ///     to the builder it is called with.
    ///
    /// - Returns: The `CREATE TABLE` statement.
    public func create(temporary: Bool = false, ifNotExists: Bool = false, withoutRowid: Bool = false,
                       strict: Bool, block: (TableBuilder) -> Void) -> String {
        let builder = TableBuilder()

        block(builder)

        // Table options are separated by commas.
        //
        // https://www.sqlite.org/syntax/table-options.html
        let options = [withoutRowid ? "WITHOUT ROWID" : nil, strict ? "STRICT" : nil].compactMap { $0 }
        let clauses: [Expressible?] = [
            create(Table.identifier, tableName(), temporary ? .temporary : nil, ifNotExists),
            "".wrap(builder.definitions) as Expression<Void>,
            options.isEmpty ? nil : Expression<Void>(literal: options.joined(separator: ", "))
        ]

        return " ".join(clauses.compactMap { $0 }).asSQL()
    }

    // MARK: - ALTER TABLE … ADD COLUMN

    /// Builds an `ALTER TABLE … ADD COLUMN` statement for a column that is
    /// described at run time.
    ///
    /// - Parameter spec: The description of the column.
    ///
    /// - Returns: The `ALTER TABLE` statement.
    public func addColumn(_ spec: ColumnSpec) -> String {
        alter([Expression<Void>(literal: "ADD COLUMN"), spec.clause])
    }

    // MARK: - ALTER TABLE … RENAME COLUMN

    /// Builds an `ALTER TABLE … RENAME COLUMN` statement. Needs SQLite 3.25.
    ///
    /// - Parameters:
    ///
    ///   - column: The column to rename, without a table namespace.
    ///
    ///   - newName: The column under its new name, without a table namespace.
    ///
    /// - Returns: The `ALTER TABLE` statement.
    public func renameColumn(_ column: Expressible, to newName: Expressible) -> String {
        alter([Expression<Void>(literal: "RENAME COLUMN"), column, Expression<Void>(literal: "TO"), newName])
    }

    // MARK: - ALTER TABLE … DROP COLUMN

    /// Builds an `ALTER TABLE … DROP COLUMN` statement. Needs SQLite 3.35.
    ///
    /// - Parameter column: The column to drop, without a table namespace.
    ///
    /// - Returns: The `ALTER TABLE` statement.
    public func dropColumn(_ column: Expressible) -> String {
        alter([Expression<Void>(literal: "DROP COLUMN"), column])
    }

    private func alter(_ clauses: [Expressible]) -> String {
        " ".join([Expression<Void>(literal: "ALTER TABLE"), tableName()] + clauses).asSQL()
    }

    // MARK: - CREATE INDEX

    /// Builds a `CREATE INDEX` statement for an index with a given name.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the index.
    ///
    ///   - columns: The indexed columns. Each can be a column, an ordered
    ///     column such as `position.desc`, or any other expression.
    ///
    ///   - unique: Whether the index is a `UNIQUE` index.
    ///
    ///     Default: `false`
    ///
    ///   - ifNotExists: Whether the statement does nothing when an index of
    ///     that name already exists.
    ///
    ///     Default: `false`
    ///
    ///   - condition: Makes the index a partial index over the rows that
    ///     meet this condition.
    ///
    ///     Default: `nil`
    ///
    /// - Returns: The `CREATE INDEX` statement.
    public func createIndex(named name: String, on columns: [Expressible], unique: Bool = false,
                            ifNotExists: Bool = false, where condition: Expressible? = nil) -> String {
        let clauses: [Expressible?] = [
            create("INDEX", database(namespace: name), unique ? .unique : nil, ifNotExists),
            Expression<Void>(literal: "ON"),
            tableName(qualified: false),
            "".wrap(columns) as Expression<Void>,
            condition.map { " ".join([Expression<Void>(literal: "WHERE"), $0]) }
        ]

        return " ".join(clauses.compactMap { $0 }).asSQL()
    }

    // MARK: - DROP INDEX

    /// Builds a `DROP INDEX` statement for an index with a given name.
    ///
    /// - Parameters:
    ///
    ///   - name: The name of the index.
    ///
    ///   - ifExists: Whether the statement does nothing when no index of that
    ///     name exists.
    ///
    ///     Default: `false`
    ///
    /// - Returns: The `DROP INDEX` statement.
    public func dropIndex(named name: String, ifExists: Bool = false) -> String {
        drop("INDEX", database(namespace: name), ifExists)
    }
}

// MARK: - INSERT … SELECT

extension QueryType {
    /// Runs an `INSERT` statement against the query with the results of
    /// another query, naming the columns that receive them.
    ///
    /// - Parameters:
    ///
    ///   - columns: The columns to insert into, without a table namespace and
    ///     in the order in which `query` selects their values.
    ///
    ///   - query: A query to `SELECT` results from.
    ///
    /// - Returns: The number of updated rows and statement.
    public func insert(columns: [Expressible], _ query: QueryType) -> Update {
        Update(" ".join([
            Expression<Void>(literal: "INSERT INTO"),
            tableName(),
            "".wrap(columns) as Expression<Void>,
            query.expression
        ]).expression)
    }
}

// MARK: - Private

private func constraint(_ name: String) -> Expressible {
    " ".join([Expression<Void>(literal: "CONSTRAINT"), Expression<Void>(name)])
}

// `CHECK` and `GENERATED ALWAYS AS` take their expression in parentheses. The
// operators of this library already enclose their result, a function call or
// a literal fragment does not, so the parentheses are added only when they
// are missing.
func parenthesized(_ expressible: Expressible) -> Expressible {
    let expression = expressible.expression

    return expression.template.isParenthesized ? expression : "".wrap(expression) as Expression<Void>
}

private extension String {
    /// Whether the string is one parenthesized group, such as `("a" > ?)`,
    /// as opposed to `("a") OR ("b")` or `upper("a")`.
    var isParenthesized: Bool {
        guard hasPrefix("("), hasSuffix(")") else { return false }

        // Scalars, not Characters: a quote that shares a grapheme cluster with a combining mark
        // after it still opens or closes a quoted text for SQLite.
        let last = unicodeScalars.count - 1
        var depth = 0
        var closingQuote: Unicode.Scalar?

        for (offset, character) in unicodeScalars.enumerated() {
            if let quote = closingQuote {
                // a doubled quote closes the literal and opens it again
                if character == quote { closingQuote = nil }
                continue
            }
            switch character {
            case "'", "\"", "`":
                closingQuote = character
            case "[":
                closingQuote = "]"
            case "(":
                depth += 1
            case ")":
                depth -= 1
                if depth == 0 && offset < last { return false }
            default:
                break
            }
        }

        return depth == 0
    }
}
