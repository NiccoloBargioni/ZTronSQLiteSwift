#if StandaloneSQLite
import sqlite3
#elseif SQLCipher
import SQLCipher
#elseif SQLiteSwiftCSQLite
import SQLiteSwiftCSQLite
#else
import SQLite3 // SystemSQLite
#endif

public extension Connection {
    // MARK: - Pragmas

    // "This pragma sets or queries the value of the legacy_alter_table flag. When
    // this flag is on, the ALTER TABLE RENAME command (for changing the name of a
    // table) works as it did in SQLite 3.24.0 (2018-06-04) and earlier. More
    // specifically, when this flag is on the ALTER TABLE RENAME command only
    // rewrites the initial occurrence of the table name in its CREATE TABLE
    // statement and in any associated CREATE INDEX and CREATE TRIGGER statements.
    // Other references to the table are unmodified and may be broken by the table
    // rename."
    //
    // https://sqlite.org/pragma.html#pragma_legacy_alter_table
    /// Whether `ALTER TABLE … RENAME TO` leaves the references that views and
    /// the bodies of triggers make to the renamed table as they are.
    /// See SQLite [PRAGMA legacy_alter_table](https://sqlite.org/pragma.html#pragma_legacy_alter_table)
    ///
    /// The default depends on how SQLite was built (Apple’s system SQLite
    /// switches the flag on, a stock build leaves it off), so set the value a
    /// schema change needs instead of relying on one. The setting belongs to
    /// the connection and is not stored in the database file.
    var legacyAlterTable: Bool {
        get { ((try? scalar("PRAGMA legacy_alter_table")) as? Int64) == 1 }
        set { _ = try? run("PRAGMA legacy_alter_table = \(newValue ? 1 : 0)") }
    }

    // MARK: - Transaction State

    // "Autocommit mode is on by default. Autocommit mode is disabled by a BEGIN
    // statement. Autocommit mode is re-enabled by a COMMIT or ROLLBACK."
    //
    // "If certain kinds of errors occur on a statement within a multi-statement
    // transaction (errors including SQLITE_FULL, SQLITE_IOERR, SQLITE_NOMEM,
    // SQLITE_BUSY, and SQLITE_INTERRUPT) then the transaction might be rolled
    // back automatically. The only way to find out whether SQLite automatically
    // rolled back the transaction after an error is to use this function."
    //
    // https://sqlite.org/c3ref/get_autocommit.html
    /// Whether a transaction or a savepoint is open on the connection.
    ///
    /// A savepoint that is opened outside of a transaction starts one, so the
    /// value is `true` inside the blocks of both `transaction(_:block:)` and
    /// `savepoint(_:block:)`.
    var isInTransaction: Bool {
        sync { sqlite3_get_autocommit(handle) == 0 }
    }

    // MARK: - Foreign Keys

    // "There are four columns in each result row. The first column is the name of
    // the table that contains the REFERENCES clause. The second column is the
    // rowid of the row that contains the invalid REFERENCES clause, or NULL if
    // the child table is a WITHOUT ROWID table. The third column is the name of
    // the table that is referred to. The fourth column is the index of the
    // specific foreign key constraint that failed. The fourth column in the
    // output of the foreign_key_check pragma is the same integer as the first
    // column in the output of the foreign_key_list pragma."
    //
    // https://sqlite.org/pragma.html#pragma_foreign_key_check
    /// Runs `PRAGMA foreign_key_check` and returns every violation it reports.
    ///
    /// Unlike `foreignKeyCheck(table:)`, the result includes the violations
    /// found in `WITHOUT ROWID` tables, which have no row id to report, and the
    /// index of the foreign key that each violating row breaks.
    ///
    /// - Parameter table: The name of the table whose foreign keys are
    ///   checked. If `nil`, every table of the database is checked.
    ///
    ///   Default: `nil`.
    ///
    /// - Returns: The violations, in the order SQLite reports them. The array
    ///   is empty when every foreign key is satisfied.
    ///
    /// - Throws: `Result.Error` if the check cannot be run, for example
    ///   because `table` does not exist.
    func foreignKeyViolations(table: String? = nil) throws -> [ForeignKeyViolation] {
        let statement = try prepare("PRAGMA foreign_key_check" + (table.map { "(\($0.quote()))" } ?? ""))
        var violations = [ForeignKeyViolation]()
        while try statement.step() {
            let row = statement.row
            let rowId: Binding? = row[1]
            violations.append(ForeignKeyViolation(table: row[0], rowId: rowId as? Int64, referencedTable: row[2],
                                                  foreignKeyIndex: row[3]))
        }
        return violations
    }

    // MARK: - Statements

    // "These routines return 1 if the input string appears to be a complete SQL
    // statement. A statement is judged to be complete if it ends with a semicolon
    // token and is not a prefix of a well-formed CREATE TRIGGER statement.
    // Semicolons that are embedded within string literals or quoted identifier
    // names or comments are not independent tokens (they are part of the token in
    // which they are embedded) and thus do not count as a statement terminator.
    // Whitespace and comments that follow the final semicolon are ignored."
    //
    // "These routines do not parse the SQL statements thus will not detect
    // syntactically incorrect SQL."
    //
    // https://sqlite.org/c3ref/complete.html
    /// Whether the given SQL text ends with a complete statement.
    ///
    /// A `CREATE TRIGGER` statement is complete only after the `END;` that
    /// closes its body, so a caller can split a script into statements the way
    /// SQLite itself would. The text is not parsed: a complete statement can
    /// still be invalid SQL.
    ///
    /// - Parameter sql: The SQL text to examine.
    ///
    /// - Returns: `true` if `sql` ends with a semicolon that terminates a
    ///   statement, ignoring any whitespace and comments after it.
    static func isComplete(_ sql: String) -> Bool {
        sqlite3_complete(sql) == 1
    }
}

/// A row of `PRAGMA foreign_key_check`: a row of a child table that refers to
/// a row its parent table does not contain.
public struct ForeignKeyViolation: Equatable, CustomStringConvertible, Sendable {
    /// The name of the table that contains the `REFERENCES` clause (the child table).
    public let table: String

    /// The row id of the violating row, or `nil` if the child table is a `WITHOUT ROWID` table.
    public let rowId: Int64?

    /// The name of the table that is referred to (the parent table).
    public let referencedTable: String

    /// The index of the violated foreign key: its `id` in `PRAGMA foreign_key_list` for `table`.
    public let foreignKeyIndex: Int

    /// Creates a violation.
    ///
    /// - Parameters:
    ///
    ///   - table: The name of the child table.
    ///
    ///   - rowId: The row id of the violating row, or `nil` for a row of a
    ///     `WITHOUT ROWID` table.
    ///
    ///   - referencedTable: The name of the parent table.
    ///
    ///   - foreignKeyIndex: The `id` of the violated foreign key in
    ///     `PRAGMA foreign_key_list` for `table`.
    public init(table: String, rowId: Int64?, referencedTable: String, foreignKeyIndex: Int) {
        self.table = table
        self.rowId = rowId
        self.referencedTable = referencedTable
        self.foreignKeyIndex = foreignKeyIndex
    }

    public var description: String {
        "\(table) [\(rowId.map { String($0) } ?? "NULL")] => \(referencedTable) (foreign key \(foreignKeyIndex))"
    }
}
