# SQLite.swift Documentation

- [SQLite.swift Documentation](#sqliteswift-documentation)
  - [Installation](#installation)
    - [Swift Package Manager](#swift-package-manager)
        - [Using SQLite.swift with SQLCipher](#using-sqliteswift-with-sqlcipher)
    - [Carthage](#carthage)
    - [CocoaPods](#cocoapods)
      - [Requiring a specific version of SQLite](#requiring-a-specific-version-of-sqlite)
    - [Manual](#manual)
  - [Getting Started](#getting-started)
    - [Connecting to a Database](#connecting-to-a-database)
      - [Read-Write Databases](#read-write-databases)
      - [Read-Only Databases](#read-only-databases)
      - [In a shared group container](#in-a-shared-group-container)
      - [In-Memory Databases](#in-memory-databases)
      - [URI parameters](#uri-parameters)
      - [Thread-Safety](#thread-safety)
      - [Closing a Connection](#closing-a-connection)
  - [Building Type-Safe SQL](#building-type-safe-sql)
    - [Expressions](#expressions)
    - [Compound Expressions](#compound-expressions)
    - [Queries](#queries)
  - [Creating a Table](#creating-a-table)
    - [Create Table Options](#create-table-options)
    - [Column Constraints](#column-constraints)
    - [Table Constraints](#table-constraints)
    - [Composite Keys](#composite-keys)
  - [Inserting Rows](#inserting-rows)
    - [Handling SQLite errors](#handling-sqlite-errors)
    - [Setters](#setters)
          - [Infix Setters](#infix-setters)
          - [Postfix Setters](#postfix-setters)
  - [Selecting Rows](#selecting-rows)
    - [Iterating and Accessing Values](#iterating-and-accessing-values)
      - [Failable iteration](#failable-iteration)
    - [Plucking Rows](#plucking-rows)
    - [Building Complex Queries](#building-complex-queries)
      - [Selecting Columns](#selecting-columns)
      - [Joining Other Tables](#joining-other-tables)
        - [Column Namespacing](#column-namespacing)
        - [Table Aliasing](#table-aliasing)
      - [Filtering Rows](#filtering-rows)
        - [Filter Operators and Functions](#filter-operators-and-functions)
          - [Infix Filter Operators](#infix-filter-operators)
          - [Prefix Filter Operators](#prefix-filter-operators)
          - [Filtering Functions](#filtering-functions)
        - [Row Values](#row-values)
      - [Sorting Rows](#sorting-rows)
      - [Limiting and Paging Results](#limiting-and-paging-results)
      - [Recursive and Hierarchical Queries](#recursive-and-hierarchical-queries)
      - [Aggregation](#aggregation)
  - [Upserting Rows](#upserting-rows)
  - [Updating Rows](#updating-rows)
  - [Deleting Rows](#deleting-rows)
  - [Transactions and Savepoints](#transactions-and-savepoints)
  - [Querying the Schema](#querying-the-schema)
    - [Indexes and Columns](#indexes-and-columns)
  - [Altering the Schema](#altering-the-schema)
    - [Renaming Tables](#renaming-tables)
    - [Dropping Tables](#dropping-tables)
    - [Adding Columns](#adding-columns)
      - [Added Column Constraints](#added-column-constraints)
    - [SchemaChanger](#schemachanger)
      - [Adding Columns](#adding-columns-1)
      - [Renaming Columns](#renaming-columns)
      - [Dropping Columns](#dropping-columns)
      - [Renaming/Dropping Tables](#renamingdropping-tables)
      - [Creating Tables](#creating-tables)      
    - [Indexes](#indexes)
      - [Creating Indexes](#creating-indexes)
      - [Dropping Indexes](#dropping-indexes)
    - [Describing a Schema at Run Time](#describing-a-schema-at-run-time)
    - [Triggers](#triggers)
    - [Migrations and Schema Versioning](#migrations-and-schema-versioning)
  - [Custom Types](#custom-types)
    - [Date-Time Values](#date-time-values)
    - [Binary Data](#binary-data)
  - [Codable Types](#codable-types)
    - [Inserting Codable Types](#inserting-codable-types)
    - [Updating Codable Types](#updating-codable-types)
    - [Retrieving Codable Types](#retrieving-codable-types)
    - [Restrictions](#restrictions)
  - [Other Operators](#other-operators)
          - [Other Infix Operators](#other-infix-operators)
          - [Other Prefix Operators](#other-prefix-operators)
  - [Conditional Expressions](#conditional-expressions)
  - [Core SQLite Functions](#core-sqlite-functions)
    - [Formatting with printf](#formatting-with-printf)
  - [Aggregate SQLite Functions](#aggregate-sqlite-functions)
  - [Window SQLite Functions](#window-sqlite-functions)
    - [Window Specifications](#window-specifications)
  - [Date and Time functions](#date-and-time-functions)
  - [Custom SQL Functions](#custom-sql-functions)
  - [Custom Aggregations](#custom-aggregations)
  - [Custom Collations](#custom-collations)
  - [Full-text Search](#full-text-search)
    - [FTS5](#fts5)
  - [Executing Arbitrary SQL](#executing-arbitrary-sql)
    - [Inspecting Statements and Connection State](#inspecting-statements-and-connection-state)
  - [Online Database Backup](#online-database-backup)
  - [Attaching and detaching databases](#attaching-and-detaching-databases)
  - [Logging](#logging)
  - [Vacuum](#vacuum)
  - [Pragmas and WAL Mode](#pragmas-and-wal-mode)
    - [Enabling WAL](#enabling-wal)
    - [Why WAL](#why-wal)
    - [Auto-skip rules](#auto-skip-rules)
    - [Other journal modes](#other-journal-modes)
    - [`synchronous`](#synchronous)
    - [Checkpointing](#checkpointing)
    - [Sidecar files](#sidecar-files)
    - [File system caveats](#file-system-caveats)
    - [`recursive_triggers`](#recursive_triggers)

[↩]: #sqliteswift-documentation


## Installation

### Swift Package Manager

The [Swift Package Manager][] is a tool for managing the distribution of
Swift code. It’s integrated with the Swift build system to automate the
process of downloading, compiling, and linking dependencies.

 1. Add the following to your `Package.swift` file:

  ```swift
  dependencies: [
    .package(url: "https://github.com/stephencelis/SQLite.swift.git", from: "0.17.0")
  ]
  ```

 2. Build your project:

  ```sh
  $ swift build
  ```

#### Available traits

The Swift package manager supports [traits][], which can be used to configure
SQLite.swift for different use cases.

  ```swift
  dependencies: [
    .package(url: "https://github.com/stephencelis/SQLite.swift.git", 
             from: "0.17.0",
             traits: ["XXX"])
  ]
  ```

| Trait                    | Description                                                                           | SQLite version                                                                             |
|--------------------------|---------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------------|
| `SystemSQLite` (default) | Uses the system SQLite (provided by Apple)                                            | macOS 15.7.x: `3.43.2`<br/> 26: `3.50.2`,  26.5: `3.51.0`, 26.7: `3.51.0`                  |
| `SQLiteSwiftCSQLite`     | Embeds a [SQLite repackage][] based on [swift-toolchain][]                            | `3.50.4` (2025-07-30), `3.53.2` (2026-06-03), `3.53.3` (2026-06-26), `3.53.4` (2026-07-24) |
| `StandaloneSQLite`       | Only used by CocoaPods                                                                |                                                                                            |
| `SQLCipher`              | Embeds [SQLCipher][] (see below)                                                      | 4.13.0: `3.51.2`                                                                           |
| `FTS5`                   | Enables [FTS5](https://sqlite.org/fts5.html), only works with `SQLiteSwiftCSQLite`    |                                                                                            |
| `RTree`                  | Enables [R*Tree](https://sqlite.org/rtree.html), only works with `SQLiteSwiftCSQLite` |                                                                                            |

[traits]: https://docs.swift.org/swiftpm/documentation/packagemanagerdocs/packagetraits/
[SQLite repackage]: https://github.com/stephencelis/CSQLite/tree/SQLite.swift
[swift-toolchain]: https://github.com/swiftlang/swift-toolchain-sqlite 

#### Using SQLite.swift with SQLCipher

If you want to use [SQLCipher][] with SQLite.swift you can specify the `SQLCipher` trait when consuming SQLite.swift.

```swift
depdencies: [
  .package(url: "https://github.com/stephencelis/SQLite.swift.git", from: "0.17.0", traits: ["SQLCipher"])
]
```

Using the `SQLCipher` trait will cause SQLite.swift to include a dependency on SQLCipher.swift and enable `Connection` methods to set and change the database key:

```swift
import SQLite

let db = try Connection("path/to/encrypted.sqlite3")
try db.key("secret")
try db.rekey("new secret") // changes encryption key on already encrypted db
```

To encrypt an existing database:

```swift
let db = try Connection("path/to/unencrypted.sqlite3")
try db.sqlcipher_export(.uri("encrypted.sqlite3"), key: "secret")
```

[Swift Package Manager]: https://swift.org/package-manager
[SQLCipher]: https://www.zetetic.net/sqlcipher/

### CocoaPods

⚠️ CocoaPods is no longer developed an will go into read-only
mode end of 2026. The recommended installation method is SPM.

[CocoaPods][] is a dependency manager for Cocoa projects. To install SQLite.swift with CocoaPods:

 1. Make sure CocoaPods is [installed][CocoaPods Installation] (SQLite.swift
    requires version 1.6.1 or greater).

    ```sh
    # Using the default Ruby install will require you to use sudo when
    # installing and updating gems.
    [sudo] gem install cocoapods
    ```

 2. Update your Podfile to include the following:

    ```ruby
    use_frameworks!

    target 'YourAppTargetName' do
        pod 'SQLite.swift', '~> 0.17.0'
    end
    ```

 3. Run `pod install --repo-update`.


#### Requiring a specific version of SQLite

If you want to use a more recent version of SQLite than what is provided
with the OS you can require the `standalone` subspec:

```ruby
target 'YourAppTargetName' do
  pod 'SQLite.swift/standalone', '~> 0.17.0'
end
```

By default this will use the most recent version of SQLite without any
extras. If you want you can further customize this by adding another
dependency to sqlite3 or one of its subspecs:

```ruby
target 'YourAppTargetName' do
  pod 'SQLite.swift/standalone', '~> 0.17.0'
  pod 'sqlite3/fts5', '= 3.15.0'  # SQLite 3.15.0 with FTS5 enabled
end
```

See the [sqlite3 podspec][sqlite3pod] for more details.

[CocoaPods]: https://cocoapods.org
[CocoaPods Installation]: https://guides.cocoapods.org/using/getting-started.html#getting-started
[sqlite3pod]: https://github.com/clemensg/sqlite3pod

### Carthage

[Carthage][] is a simple, decentralized dependency manager for Cocoa. To
install SQLite.swift with Carthage:
1. Make sure Carthage is [installed][Carthage Installation].

2. Update your Cartfile to include the following:

   ```ruby
   github "stephencelis/SQLite.swift" ~> 0.17.0
   ```

3. Run `carthage update` and [add the appropriate framework][Carthage Usage].


[Carthage]: https://github.com/Carthage/Carthage
[Carthage Installation]: https://github.com/Carthage/Carthage#installing-carthage
[Carthage Usage]: https://github.com/Carthage/Carthage#adding-frameworks-to-an-application

### Manual

To install SQLite.swift as an Xcode sub-project:

 1. Drag the **SQLite.xcodeproj** file into your own project.
    ([Submodule](http://git-scm.com/book/en/Git-Tools-Submodules), clone, or
    [download](https://github.com/stephencelis/SQLite.swift/archive/master.zip)
    the project first.)

    ![Installation Screen Shot](Resources/installation@2x.png)

 2. In your target’s **General** tab, click the **+** button under **Linked
    Frameworks and Libraries**.

 3. Select the appropriate **SQLite.framework** for your platform.

 4. **Add**.

You should now be able to `import SQLite` from any of your target’s source
files and begin using SQLite.swift.

Some additional steps are required to install the application on an actual
device:

 5. In the **General** tab, click the **+** button under **Embedded
    Binaries**.

 6. Select the appropriate **SQLite.framework** for your platform.

 7. **Add**.

## Getting Started

To use SQLite.swift classes or structures in your target’s source file, first
import the `SQLite` module.

```swift
import SQLite
```


### Connecting to a Database

Database connections are established using the `Connection` class. A
connection is initialized with a path to a database. SQLite will attempt to
create the database file if it does not already exist.

```swift
let db = try Connection("path/to/db.sqlite3")
```


#### Read-Write Databases

On iOS, you can create a writable database in your app’s **Documents**
directory.

```swift
let path = NSSearchPathForDirectoriesInDomains(
    .documentDirectory, .userDomainMask, true
).first!

let db = try Connection("\(path)/db.sqlite3")
```

If you have bundled it in your application, you can use FileManager to copy it to the Documents directory:

```swift
func copyDatabaseIfNeeded(sourcePath: String) -> Bool {
    let documents = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first!
    let destinationPath = documents + "/db.sqlite3"
    let exists = FileManager.default.fileExists(atPath: destinationPath)
    guard !exists else { return false }
    do {
        try FileManager.default.copyItem(atPath: sourcePath, toPath: destinationPath)
        return true
    } catch {
      print("error during file copy: \(error)")
	    return false
    }
}
```

On macOS, you can use your app’s **Application Support** directory:


```swift
// set the path corresponding to application support
var path = NSSearchPathForDirectoriesInDomains(
    .applicationSupportDirectory, .userDomainMask, true
).first! + "/" + Bundle.main.bundleIdentifier!

// create parent directory inside application support if it doesn’t exist
try FileManager.default.createDirectory(
atPath: path, withIntermediateDirectories: true, attributes: nil
)

let db = try Connection("\(path)/db.sqlite3")
```

#### Read-Only Databases

If you bundle a database with your app (_i.e._, you’ve copied a database file
into your Xcode project and added it to your application target), you can
establish a _read-only_ connection to it.

```swift
let path = Bundle.main.path(forResource: "db", ofType: "sqlite3")!

let db = try Connection(path, readonly: true)
```

> _Note:_ Signed applications cannot modify their bundle resources. If you
> bundle a database file with your app for the purpose of bootstrapping, copy
> it to a writable location _before_ establishing a connection (see
> [Read-Write Databases](#read-write-databases), above, for typical, writable
> locations).
>
> See these two Stack Overflow questions for more information about iOS apps
> with SQLite databases: [1](https://stackoverflow.com/questions/34609746/what-different-between-store-database-in-different-locations-in-ios),
> [2](https://stackoverflow.com/questions/34614968/ios-how-to-copy-pre-seeded-database-at-the-first-running-app-with-sqlite-swift).
> We welcome changes to the above sample code to show how to successfully copy and use a bundled "seed"
> database for writing in an app.

#### In a shared group container

It is not recommend to store databases in a [shared group container],
some users have reported crashes ([#1042](https://github.com/stephencelis/SQLite.swift/issues/1042)).

[shared group container]: https://developer.apple.com/documentation/foundation/filemanager/1412643-containerurl#

#### In-Memory Databases

If you omit the path, SQLite.swift will provision an [in-memory
database](https://www.sqlite.org/inmemorydb.html).

```swift
let db = try Connection() // equivalent to `Connection(.inMemory)`
```

To create a temporary, disk-backed database, pass an empty file name.

```swift
let db = try Connection(.temporary)
```

In-memory databases are automatically deleted when the database connection is
closed.

#### URI parameters

We can pass `.uri` to the `Connection` initializer to control more aspects of
the database connection with the help of `URIQueryParameter`s:

```swift
let db = try Connection(.uri("file.sqlite", parameters: [.cache(.private), .noLock(true)]))
```

See [Uniform Resource Identifiers](https://www.sqlite.org/uri.html#recognized_query_parameters) for more details.

#### Thread-Safety

Every Connection comes equipped with its own serial queue for statement
execution and can be safely accessed across threads. Threads that open
transactions and savepoints will block other threads from executing
statements while the transaction is open.

If you maintain multiple connections for a single database, consider setting a timeout
(in seconds) *or* a busy handler. There can only be one active at a time, so setting a busy
handler will effectively override `busyTimeout`.

```swift
db.busyTimeout = 5 // error after 5 seconds (does multiple retries)

db.busyHandler({ tries in
    tries < 3  // error after 3 tries
})
```

> _Note:_ The default timeout is 0, so if you see `database is locked`
> errors, you may be trying to access the same database simultaneously from
> multiple connections.

#### Closing a Connection

Call `close()` when you need the database connection closed before the
`Connection` goes out of scope—for example, before removing a temporary
database file from disk.

```swift
try db.close()
```

Release prepared statements, BLOB handles, and [backup](#online-database-backup)
objects before closing; otherwise `close()` may throw.

> _Note:_ On iOS, call `close()` (and handle any errors) before deleting temporary
> database files to avoid filesystem warnings.


## Building Type-Safe SQL

SQLite.swift comes with a typed expression layer that directly maps
[Swift types](https://developer.apple.com/library/prerelease/ios/documentation/General/Reference/SwiftStandardLibraryReference/)
to their [SQLite counterparts](https://www.sqlite.org/datatype3.html).

| Swift Type      | SQLite Type |
| --------------- | ----------- |
| `Int64`*        | `INTEGER`   |
| `Double`        | `REAL`      |
| `String`        | `TEXT`      |
| `nil`           | `NULL`      |
| `SQLite.Blob`†  | `BLOB`      |
| `URL`           | `TEXT`      |
| `UUID`          | `TEXT`      |
| `Date`          | `TEXT`      |

> *While `Int64` is the basic, raw type (to preserve 64-bit integers on
> 32-bit platforms), `Int` and `Bool` work transparently.
>
> †SQLite.swift defines its own `Blob` structure, which safely wraps the
> underlying bytes.
>
> See [Custom Types](#custom-types) for more information about extending
> other classes and structures to work with SQLite.swift.
>
> See [Executing Arbitrary SQL](#executing-arbitrary-sql) to forego the typed
> layer and execute raw SQL, instead.

These expressions (in the form of the structure,
[`Expression`](#expressions)) build on one another and, with a query
([`QueryType`](#queries)), can create and execute SQL statements.


### Expressions

Expressions are generic structures associated with a type ([built-in
](#building-type-safe-sql) or [custom](#custom-types)), raw SQL, and
(optionally) values to bind to that SQL. Typically, you will only explicitly
create expressions to describe your columns, and typically only once per
column.

```swift
let id = Expression<Int64>("id")
let email = Expression<String>("email")
let balance = Expression<Double>("balance")
let verified = Expression<Bool>("verified")
```

Use optional generics for expressions that can evaluate to `NULL`.

```swift
let name = Expression<String?>("name")
```

> _Note:_ The default `Expression` initializer is for [quoted
> identifiers](https://www.sqlite.org/lang_keywords.html) (_i.e._, column
> names). To build a literal SQL expression, use `init(literal:)`.
> <!-- FIXME -->


### Compound Expressions

Expressions can be combined with other expressions and types using
[filter operators and functions](#filter-operators-and-functions)
(as well as other [non-filter operators](#other-operators) and
[functions](#core-sqlite-functions)). These building blocks can create complex SQLite statements.


### Queries

Queries are structures that reference a database and table name, and can be
used to build a variety of statements using expressions. We can create a
query by initializing a `Table`, `View`, or `VirtualTable`.

```swift
let users = Table("users")
```

Assuming [the table exists](#creating-a-table), we can immediately [insert
](#inserting-rows), [select](#selecting-rows), [update](#updating-rows), and
[delete](#deleting-rows) rows.


## Creating a Table

We can build [`CREATE TABLE`
statements](https://www.sqlite.org/lang_createtable.html) by calling the
`create` function on a `Table`. The following is a basic example of
SQLite.swift code (using the [expressions](#expressions) and
[query](#queries) above) and the corresponding SQL it generates.

```swift
try db.run(users.create { t in     // CREATE TABLE "users" (
    t.column(id, primaryKey: true) //     "id" INTEGER PRIMARY KEY NOT NULL,
    t.column(email, unique: true)  //     "email" TEXT UNIQUE NOT NULL,
    t.column(name)                 //     "name" TEXT
})                                 // )
```

> _Note:_ `Expression<T>` structures (in this case, the `id` and `email`
> columns), generate `NOT NULL` constraints automatically, while
> `Expression<T?>` structures (`name`) do not.


### Create Table Options

The `Table.create` function has several default parameters we can override.

  - `temporary` adds a `TEMPORARY` clause to the `CREATE TABLE` statement (to
    create a temporary table that will automatically drop when the database
    connection closes). Default: `false`.

    ```swift
    try db.run(users.create(temporary: true) { t in /* ... */ })
    // CREATE TEMPORARY TABLE "users" -- ...
    ```

  - `ifNotExists` adds an `IF NOT EXISTS` clause to the `CREATE TABLE`
    statement (which will bail out gracefully if the table already exists).
    Default: `false`.

    ```swift
    try db.run(users.create(ifNotExists: true) { t in /* ... */ })
    // CREATE TABLE "users" IF NOT EXISTS -- ...
    ```

### Column Constraints

The `column` function is used for a single column definition. It takes an
[expression](#expressions) describing the column name and type, and accepts
several parameters that map to various column constraints and clauses.

  - `primaryKey` adds a `PRIMARY KEY` constraint to a single column.

    ```swift
    t.column(id, primaryKey: true)
    // "id" INTEGER PRIMARY KEY NOT NULL

    t.column(id, primaryKey: .autoincrement)
    // "id" INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL
    ```

    > _Note:_ The `primaryKey` parameter cannot be used alongside
    > `references`. If you need to create a column that has a default value
    > and is also a primary and/or foreign key, use the `primaryKey` and
    > `foreignKey` functions mentioned under
    > [Table Constraints](#table-constraints).
    >
    > Primary keys cannot be optional (_e.g._, `Expression<Int64?>`).
    >
    > Only an `INTEGER PRIMARY KEY` can take `.autoincrement`.

  - `unique` adds a `UNIQUE` constraint to the column. (See the `unique`
    function under [Table Constraints](#table-constraints) for uniqueness
    over multiple columns).

    ```swift
    t.column(email, unique: true)
    // "email" TEXT UNIQUE NOT NULL
    ```

  - `check` attaches a `CHECK` constraint to a column definition in the form
    of a boolean expression (`Expression<Bool>`). Boolean expressions can be
    easily built using
    [filter operators and functions](#filter-operators-and-functions).
    (See also the `check` function under
    [Table Constraints](#table-constraints).)

    ```swift
    t.column(email, check: email.like("%@%"))
    // "email" TEXT NOT NULL CHECK ("email" LIKE '%@%')
    ```

  - `defaultValue` adds a `DEFAULT` clause to a column definition and _only_
    accepts a value (or expression) matching the column’s type. This value is
    used if none is explicitly provided during
    [an `INSERT`](#inserting-rows).

    ```swift
    t.column(name, defaultValue: "Anonymous")
    // "name" TEXT DEFAULT 'Anonymous'
    ```

    > _Note:_ The `defaultValue` parameter cannot be used alongside
    > `primaryKey` and `references`. If you need to create a column that has
    > a default value and is also a primary and/or foreign key, use the
    > `primaryKey` and `foreignKey` functions mentioned under
    > [Table Constraints](#table-constraints).

  - `collate` adds a `COLLATE` clause to `Expression<String>` (and
    `Expression<String?>`) column definitions with
    [a collating sequence](https://www.sqlite.org/datatype3.html#collation)
    defined in the `Collation` enumeration.

    ```swift
    t.column(email, collate: .nocase)
    // "email" TEXT NOT NULL COLLATE "NOCASE"

    t.column(name, collate: .rtrim)
    // "name" TEXT COLLATE "RTRIM"
    ```

  - `references` adds a `REFERENCES` clause to `Expression<Int64>` (and
    `Expression<Int64?>`) column definitions and accepts a table
    (`SchemaType`) or namespaced column expression. (See the `foreignKey`
    function under [Table Constraints](#table-constraints) for non-integer
    foreign key support.)

    ```swift
    t.column(user_id, references: users, id)
    // "user_id" INTEGER REFERENCES "users" ("id")
    ```

    > _Note:_ The `references` parameter cannot be used alongside
    > `primaryKey` and `defaultValue`. If you need to create a column that
    > has a default value and is also a primary and/or foreign key, use the
    > `primaryKey` and `foreignKey` functions mentioned under
    > [Table Constraints](#table-constraints).


### Table Constraints

Additional constraints may be provided outside the scope of a single column
using the following functions.

  - `primaryKey` adds a `PRIMARY KEY` constraint to the table. Unlike [the
    column constraint, above](#column-constraints), it supports all SQLite
    types, [ascending and descending orders](#sorting-rows), and composite
    (multiple column) keys.

    ```swift
    t.primaryKey(email.asc, name)
    // PRIMARY KEY("email" ASC, "name")
    ```

  - `unique` adds a `UNIQUE` constraint to the table. Unlike
    [the column constraint, above](#column-constraints), it
    supports composite (multiplecolumn) constraints.

    ```swift
    t.unique(local, domain)
    // UNIQUE("local", "domain")
    ```

  - `check` adds a `CHECK` constraint to the table in the form of a boolean
    expression (`Expression<Bool>`). Boolean expressions can be easily built
    using [filter operators and functions](#filter-operators-and-functions).
    (See also the `check` parameter under
    [Column Constraints](#column-constraints).)

    ```swift
    t.check(balance >= 0)
    // CHECK ("balance" >= 0.0)
    ```

  - `foreignKey` adds a `FOREIGN KEY` constraint to the table. Unlike [the
    `references` constraint, above](#column-constraints), it supports all
    SQLite types, both [`ON UPDATE` and `ON DELETE`
    actions](https://www.sqlite.org/foreignkeys.html#fk_actions), and
    composite (multiple column) keys.

    ```swift
    t.foreignKey(user_id, references: users, id, delete: .setNull)
    // FOREIGN KEY("user_id") REFERENCES "users"("id") ON DELETE SET NULL
    ```

### Composite Keys

`primaryKey` and `foreignKey` accept any number of columns. Up to four
columns can be passed as typed expressions (as a tuple, for `foreignKey`).
Beyond that, or when the columns are only known at run time, pass them as
a list of expressions.

```swift
try db.run(galleries.create { t in
    t.column(name)
    t.column(tool)
    t.column(tab)
    t.column(map)
    t.column(game)
    t.primaryKey(name, tool, tab, map, game)
    t.foreignKey([tool, tab, map, game], references: tools, [name, tab, map, game],
                 update: .cascade, delete: .cascade)
})
// CREATE TABLE "GALLERY" (
//     "name" TEXT NOT NULL,
//     "tool" TEXT NOT NULL,
//     "tab" TEXT NOT NULL,
//     "map" TEXT NOT NULL,
//     "game" TEXT NOT NULL,
//     PRIMARY KEY ("name", "tool", "tab", "map", "game"),
//     FOREIGN KEY ("tool", "tab", "map", "game") REFERENCES "TOOL" ("name", "tab", "map", "game")
//         ON UPDATE CASCADE ON DELETE CASCADE
// )
```

`t.primaryKey([name, tool, tab, map, game])` builds the same key from an
array. The two column lists of a foreign key must have the same number of
elements.

<!-- TODO
### Creating a Table from a Select Statement
-->


## Inserting Rows

We can insert rows into a table by calling a [query’s](#queries) `insert`
function with a list of [setters](#setters)—typically [typed column
expressions](#expressions) and values (which can also be expressions)—each
joined by the `<-` operator.

```swift
try db.run(users.insert(email <- "alice@mac.com", name <- "Alice"))
// INSERT INTO "users" ("email", "name") VALUES ('alice@mac.com', 'Alice')

try db.run(users.insert(or: .replace, email <- "alice@mac.com", name <- "Alice B."))
// INSERT OR REPLACE INTO "users" ("email", "name") VALUES ('alice@mac.com', 'Alice B.')
```

The `insert` function, when run successfully, returns an `Int64` representing
the inserted row’s [`ROWID`][ROWID].

```swift
do {
    let rowid = try db.run(users.insert(email <- "alice@mac.com"))
    print("inserted id: \(rowid)")
} catch {
    print("insertion failed: \(error)")
}
```

Multiple rows can be inserted at once by similarly calling `insertMany` with an array of
per-row [setters](#setters).

```swift
do {
    let lastRowid = try db.run(users.insertMany([mail <- "alice@mac.com"], [email <- "geoff@mac.com"]))
    print("last inserted id: \(lastRowid)")
} catch {
    print("insertion failed: \(error)")
}
```


The [`update`](#updating-rows) and [`delete`](#deleting-rows) functions
follow similar patterns.

> _Note:_ If `insert` is called without any arguments, the statement will run
> with a `DEFAULT VALUES` clause. The table must not have any constraints
> that aren’t fulfilled by default values.
>
> ```swift
> try db.run(timestamps.insert())
> // INSERT INTO "timestamps" DEFAULT VALUES
> ```

### Handling SQLite errors

You can pattern match on the error to selectively catch SQLite errors. For example, to
specifically handle constraint errors ([SQLITE_CONSTRAINT](https://sqlite.org/rescode.html#constraint)):

```swift
do {
    try db.run(users.insert(email <- "alice@mac.com"))
    try db.run(users.insert(email <- "alice@mac.com"))
} catch let Result.error(message, code) where code == SQLITE_CONSTRAINT {
    print("constraint failed: \(message)")
} catch let error {
    print("insertion failed: \(error)")
}
```

The `Result.error` type contains the English-language text that describes the error (`message`),
the error `code` (see [SQLite result code list](https://sqlite.org/rescode.html#primary_result_code_list) for details).

### Setters

SQLite.swift typically uses the `<-` operator to set values during [inserts
](#inserting-rows) and [updates](#updating-rows).

```swift
try db.run(counter.update(count <- 0))
// UPDATE "counters" SET "count" = 0 WHERE ("id" = 1)
```

There are also a number of convenience setters that take the existing value
into account using native Swift operators.

For example, to atomically increment a column, we can use `++`:

```swift
try db.run(counter.update(count++)) // equivalent to `counter.update(count -> count + 1)`
// UPDATE "counters" SET "count" = "count" + 1 WHERE ("id" = 1)
```

To take an amount and “move” it via transaction, we can use `-=` and `+=`:

```swift
let amount = 100.0
try db.transaction {
    try db.run(alice.update(balance -= amount))
    try db.run(betty.update(balance += amount))
}
// BEGIN DEFERRED TRANSACTION
// UPDATE "users" SET "balance" = "balance" - 100.0 WHERE ("id" = 1)
// UPDATE "users" SET "balance" = "balance" + 100.0 WHERE ("id" = 2)
// COMMIT TRANSACTION
```


###### Infix Setters

| Operator | Types              |
| -------- | ------------------ |
| `<-`     | `Value -> Value`   |
| `+=`     | `Number -> Number` |
| `-=`     | `Number -> Number` |
| `*=`     | `Number -> Number` |
| `/=`     | `Number -> Number` |
| `%=`     | `Int -> Int`       |
| `<<=`    | `Int -> Int`       |
| `>>=`    | `Int -> Int`       |
| `&=`     | `Int -> Int`       |
| `\|\|=`  | `Int -> Int`       |
| `^=`     | `Int -> Int`       |
| `+=`     | `String -> String` |


###### Postfix Setters

| Operator | Types        |
| -------- | ------------ |
| `++`     | `Int -> Int` |
| `--`     | `Int -> Int` |


## Selecting Rows

[Query structures](#queries) are `SELECT` statements waiting to happen. They
execute via [iteration](#iterating-and-accessing-values) and [other means
](#plucking-values) of sequence access.


### Iterating and Accessing Values

Prepared [queries](#queries) execute lazily upon iteration. Each row is
returned as a `Row` object, which can be subscripted with a [column
expression](#expressions) matching one of the columns returned.

```swift
for user in try db.prepare(users) {
    print("id: \(user[id]), email: \(user[email]), name: \(user[name])")
    // id: 1, email: alice@mac.com, name: Optional("Alice")
}
// SELECT * FROM "users"
```

`Expression<T>` column values are _automatically unwrapped_ (we’ve made a
promise to the compiler that they’ll never be `NULL`), while `Expression<T?>`
values remain wrapped.

⚠ Column subscripts on `Row` will force try and abort execution in error cases.
If you want to handle this yourself, use `Row.get(_ column: Expression<V>)`:

```swift
for user in try db.prepare(users) {
    do {
        print("name: \(try user.get(name))")
    } catch {
        // handle
    }
}
```

Note that iterating the result of `prepare` force-tries each step. If SQLite
returns an error partway through the results (for example `SQLITE_BUSY` while
another connection holds a lock, or an I/O error), execution aborts, and the
error can't be caught:

```swift
let query = try db.prepare(users)
for user in query {
    // 💥 a database error while stepping to the next row aborts execution
}
```

#### Failable iteration

It is therefore recommended using the `RowIterator` API instead,
which has explicit error handling:

```swift
// option 1: convert results into an Array of rows
let rowIterator = try db.prepareRowIterator(users)
for user in try Array(rowIterator) {
    print("id: \(user[id]), email: \(user[email])")
}

/// option 2: transform results using `map()`
let mapRowIterator = try db.prepareRowIterator(users)
let userIds = try mapRowIterator.map { $0[id] }

/// option 3: handle each row individually with `failableNext()`
do {
    while let row = try rowIterator.failableNext() {
        // Handle row
    }
} catch {
    // Handle error
}
```

### Plucking Rows

We can pluck the first row by passing a query to the `pluck` function on a
database connection.

```swift
if let user = try db.pluck(users) { /* ... */ } // Row
// SELECT * FROM "users" LIMIT 1
```

To collect all rows into an array, we can simply wrap the sequence (though
this is not always the most memory-efficient idea).

```swift
let all = try Array(db.prepareRowIterator(users))
// SELECT * FROM "users"
```


### Building Complex Queries

[Queries](#queries) have a number of chainable functions that can be used
(with [expressions](#expressions)) to add and modify [a number of
clauses](https://www.sqlite.org/lang_select.html) to the underlying
statement.

```swift
let query = users.select(email)           // SELECT "email" FROM "users"
                 .filter(name != nil)     // WHERE "name" IS NOT NULL
                 .order(email.desc, name) // ORDER BY "email" DESC, "name"
                 .limit(5, offset: 1)     // LIMIT 5 OFFSET 1
```


#### Selecting Columns

By default, [queries](#queries) select every column of the result set (using
`SELECT *`). We can use the `select` function with a list of
[expressions](#expressions) to return specific columns instead.

```swift
for user in try db.prepare(users.select(id, email)) {
    print("id: \(user[id]), email: \(user[email])")
    // id: 1, email: alice@mac.com
}
// SELECT "id", "email" FROM "users"
```

We can access the results of more complex expressions by holding onto a
reference of the expression itself.

```swift
let sentence = name + " is " + cast(age) as Expression<String?> + " years old!"
for user in users.select(sentence) {
    print(user[sentence])
    // Optional("Alice is 30 years old!")
}
// SELECT ((("name" || ' is ') || CAST ("age" AS TEXT)) || ' years old!') FROM "users"
```


#### Joining Other Tables

We can join tables using a [query’s](#queries) `join` function.

```swift
users.join(posts, on: user_id == users[id])
// SELECT * FROM "users" INNER JOIN "posts" ON ("user_id" = "users"."id")
```

The `join` function takes a [query](#queries) object (for the table being
joined on), a join condition (`on`), and is prefixed with an optional join
type (default: `.inner`). Join conditions can be built using [filter
operators and functions](#filter-operators-and-functions), generally require
[namespacing](#column-namespacing), and sometimes require
[aliasing](#table-aliasing).


##### Column Namespacing

When joining tables, column names can become ambiguous. _E.g._, both tables
may have an `id` column.

```swift
let query = users.join(posts, on: user_id == id)
// assertion failure: ambiguous column 'id'
```

We can disambiguate by namespacing `id`.

```swift
let query = users.join(posts, on: user_id == users[id])
// SELECT * FROM "users" INNER JOIN "posts" ON ("user_id" = "users"."id")
```

Namespacing is achieved by subscripting a [query](#queries) with a [column
expression](#expressions) (_e.g._, `users[id]` above becomes `users.id`).

> _Note:_ We can namespace all of a table’s columns using `*`.
>
> ```swift
> let query = users.select(users[*])
> // SELECT "users".* FROM "users"
> ```


##### Table Aliasing

Occasionally, we need to join a table to itself, in which case we must alias
the table with another name. We can achieve this using the
[query’s](#queries) `alias` function.

```swift
let managers = users.alias("managers")

let query = users.join(managers, on: managers[id] == users[managerId])
// SELECT * FROM "users"
// INNER JOIN ("users") AS "managers" ON ("managers"."id" = "users"."manager_id")
```

If query results can have ambiguous column names, row values should be
accessed with namespaced [column expressions](#expressions). In the above
case, `SELECT *` immediately namespaces all columns of the result set.

```swift
let user = try db.pluck(query)
user[id]           // fatal error: ambiguous column 'id'
                   // (please disambiguate: ["users"."id", "managers"."id"])

user[users[id]]    // returns "users"."id"
user[managers[id]] // returns "managers"."id"
```


#### Filtering Rows

SQLite.swift filters rows using a [query’s](#queries) `filter` function with
a boolean [expression](#expressions) (`Expression<Bool>`).

```swift
users.filter(id == 1)
// SELECT * FROM "users" WHERE ("id" = 1)

users.filter([1, 2, 3, 4, 5].contains(id))
// SELECT * FROM "users" WHERE ("id" IN (1, 2, 3, 4, 5))

users.filter(email.like("%@mac.com"))
// SELECT * FROM "users" WHERE ("email" LIKE '%@mac.com')

users.filter(verified && name.lowercaseString == "alice")
// SELECT * FROM "users" WHERE ("verified" AND (lower("name") == 'alice'))

users.filter(verified || balance >= 10_000)
// SELECT * FROM "users" WHERE ("verified" OR ("balance" >= 10000.0))
```

We can build our own boolean expressions by using one of the many [filter
operators and functions](#filter-operators-and-functions).

Instead of `filter` we can also use the `where` function which is an alias:

```swift
users.where(id == 1)
// SELECT * FROM "users" WHERE ("id" = 1)
```

##### Filter Operators and Functions

SQLite.swift defines a number of operators for building filtering predicates.
Operators and functions work together in a type-safe manner, so attempting to
equate or compare different types will prevent compilation.


###### Infix Filter Operators

| Swift | Types                            | SQLite         |
| ----- | -------------------------------- | -------------- |
| `==`  | `Equatable -> Bool`              | `=`/`IS`*      |
| `!=`  | `Equatable -> Bool`              | `!=`/`IS NOT`* |
| `>`   | `Comparable -> Bool`             | `>`            |
| `>=`  | `Comparable -> Bool`             | `>=`           |
| `<`   | `Comparable -> Bool`             | `<`            |
| `<=`  | `Comparable -> Bool`             | `<=`           |
| `~=`  | `(Interval, Comparable) -> Bool` | `BETWEEN`      |
| `&&`  | `Bool -> Bool`                   | `AND`          |
| `\|\|`| `Bool -> Bool`                   | `OR`           |
| `===` | `Equatable -> Bool`              | `IS`           |
| `!==` | `Equatable -> Bool`              | `IS NOT`       |

> * When comparing against `nil`, SQLite.swift will use `IS` and `IS NOT`
> accordingly.


###### Prefix Filter Operators

| Swift | Types              | SQLite |
| ----- | ------------------ | ------ |
| `!`   | `Bool -> Bool`     | `NOT`  |


###### Filtering Functions

| Swift      | Types                   | SQLite  |
| ---------- | ----------------------- | ------- |
| `like`     | `String -> Bool`        | `LIKE`  |
| `glob`     | `String -> Bool`        | `GLOB`  |
| `match`    | `String -> Bool`        | `MATCH` |
| `contains` | `(Array<T>, T) -> Bool` | `IN`    |


##### Row Values

A [row value](https://www.sqlite.org/rowvalue.html) compares several columns
as a unit. `RowValue` wraps the columns. Its `in` function checks them against
the rows of a subquery or against a list of other row values, and its `==`
operator compares them with another row value or with the first row of a
subquery.

```swift
let name = Expression<String>("name")
let tool = Expression<String>("tool")

let subgalleries = Table("HAS_SUBGALLERY")
let slave = Expression<String>("slave")

galleries.filter(RowValue(name, tool).in(subgalleries.select(slave, tool)))
// SELECT * FROM "GALLERY" WHERE (("name", "tool") IN (SELECT "slave", "tool" FROM "HAS_SUBGALLERY"))

galleries.filter(RowValue(name, tool).in([RowValue("first", "x"), RowValue("second", "y")]))
// SELECT * FROM "GALLERY" WHERE (("name", "tool") IN (VALUES ('first', 'x'), ('second', 'y')))

galleries.filter(RowValue(name, tool) == RowValue("first", "x"))
// SELECT * FROM "GALLERY" WHERE (("name", "tool") = ('first', 'x'))
```

> _Note:_ Both sides of the comparison must have the same number of elements.
> SQLite.swift cannot check that when the expression is built. SQLite reports
> a mismatch when the statement is prepared.


<!-- TODO
#### Grouping Results
-->


#### Sorting Rows

We can pre-sort returned rows using the [query’s](#queries) `order` function.

_E.g._, to return users sorted by `email`, then `name`, in ascending order:

```swift
users.order(email, name)
// SELECT * FROM "users" ORDER BY "email", "name"
```

The `order` function takes a list of [column expressions](#expressions).

`Expression` objects have two computed properties to assist sorting: `asc`
and `desc`. These properties append the expression with `ASC` and `DESC` to
mark ascending and descending order respectively.

```swift
users.order(email.desc, name.asc)
// SELECT * FROM "users" ORDER BY "email" DESC, "name" ASC
```


#### Limiting and Paging Results

We can limit and skip returned rows using a [query’s](#queries) `limit`
function (and its optional `offset` parameter).

```swift
users.limit(5)
// SELECT * FROM "users" LIMIT 5

users.limit(5, offset: 5)
// SELECT * FROM "users" LIMIT 5 OFFSET 5
```


#### Recursive and Hierarchical Queries

We can perform a recursive or hierarchical query using a [query's](#queries)
[`WITH`](https://sqlite.org/lang_with.html) function.

```swift
// Get the management chain for the manager with id == 8

let chain = Table("chain")
let id = Expression<Int64>("id")
let managerId = Expression<Int64>("manager_id")

let query = managers
    .where(id == 8)
    .union(chain.join(managers, on: chain[managerId] == managers[id])

chain.with(chain, recursive: true, as: query)
// WITH RECURSIVE
//   "chain" AS (
//     SELECT * FROM "managers" WHERE "id" = 8
//     UNION
//     SELECT * from "chain"
//     JOIN "managers" ON "chain"."manager_id" = "managers"."id"
//   )
// SELECT * FROM "chain"
```

Column names and a materialization hint can optionally be provided.

```swift
// Add a "level" column to the query representing manager's position in the chain
let level = Expression<Int64>("level")

let queryWithLevel =
    managers
        .select(id, managerId, 0)
        .where(id == 8)
        .union(
            chain
                .select(managers[id], managers[manager_id], level + 1)
                .join(managers, on: chain[managerId] == managers[id])
        )

chain.with(chain,
           columns: [id, managerId, level],
           recursive: true,
           hint: .materialize,
           as: queryWithLevel)
// WITH RECURSIVE
//   "chain" ("id", "manager_id", "level") AS MATERIALIZED (
//     SELECT ("id", "manager_id", 0) FROM "managers" WHERE "id" = 8
//     UNION
//     SELECT ("manager"."id", "manager"."manager_id", "level" + 1) FROM "chain"
//     JOIN "managers" ON "chain"."manager_id" = "managers"."id"
//   )
// SELECT * FROM "chain"
```


#### Aggregation

[Queries](#queries) come with a number of functions that quickly return
aggregate scalar values from the table. These mirror the [core aggregate
functions](#aggregate-sqlite-functions) and are executed immediately against
the query.

```swift
let count = try db.scalar(users.count)
// SELECT count(*) FROM "users"
```

Filtered queries will appropriately filter aggregate values.

```swift
let count = try db.scalar(users.filter(name != nil).count)
// SELECT count(*) FROM "users" WHERE "name" IS NOT NULL
```

  - `count` as a computed property on a query (see examples above) returns
    the total number of rows matching the query.

    `count` as a computed property on a column expression returns the total
    number of rows where that column is not `NULL`.

    ```swift
    let count = try db.scalar(users.select(name.count)) // -> Int
    // SELECT count("name") FROM "users"
    ```

  - `max` takes a comparable column expression and returns the largest value
    if any exists.

    ```swift
    let max = try db.scalar(users.select(id.max)) // -> Int64?
    // SELECT max("id") FROM "users"
    ```

  - `min` takes a comparable column expression and returns the smallest value
    if any exists.

    ```swift
    let min = try db.scalar(users.select(id.min)) // -> Int64?
    // SELECT min("id") FROM "users"
    ```

  - `average` takes a numeric column expression and returns the average row
    value (as a `Double`) if any exists.

    ```swift
    let average = try db.scalar(users.select(balance.average)) // -> Double?
    // SELECT avg("balance") FROM "users"
    ```

  - `sum` takes a numeric column expression and returns the sum total of all
    rows if any exist.

    ```swift
    let sum = try db.scalar(users.select(balance.sum)) // -> Double?
    // SELECT sum("balance") FROM "users"
    ```

  - `total`, like `sum`, takes a numeric column expression and returns the
    sum total of all rows, but in this case always returns a `Double`, and
    returns `0.0` for an empty query.

    ```swift
    let total = try db.scalar(users.select(balance.total)) // -> Double
    // SELECT total("balance") FROM "users"
    ```

> _Note:_ Expressions can be prefixed with a `DISTINCT` clause by calling the
> `distinct` computed property.
>
> ```swift
> let count = try db.scalar(users.select(name.distinct.count) // -> Int
> // SELECT count(DISTINCT "name") FROM "users"
> ```

## Upserting Rows

We can upsert rows into a table by calling a [query’s](#queries) `upsert`
function with a list of [setters](#setters)—typically [typed column
expressions](#expressions) and values (which can also be expressions)—each
joined by the `<-` operator. Upserting is like inserting, except if there is a
conflict on the specified column value, SQLite will perform an update on the row instead.

```swift
try db.run(users.upsert(email <- "alice@mac.com", name <- "Alice", onConflictOf: email))
// INSERT INTO "users" ("email", "name") VALUES ('alice@mac.com', 'Alice') ON CONFLICT (\"email\") DO UPDATE SET \"name\" = \"excluded\".\"name\"
```

The `upsert` function, when run successfully, returns an `Int64` representing
the inserted row’s [`ROWID`][ROWID].

```swift
do {
    let rowid = try db.run(users.upsert(email <- "alice@mac.com", name <- "Alice", onConflictOf: email))
    print("inserted id: \(rowid)")
} catch {
    print("insertion failed: \(error)")
}
```

The [`insert`](#inserting-rows), [`update`](#updating-rows), and [`delete`](#deleting-rows) functions
follow similar patterns.

## Updating Rows

We can update a table’s rows by calling a [query’s](#queries) `update`
function with a list of [setters](#setters)—typically [typed column
expressions](#expressions) and values (which can also be expressions)—each
joined by the `<-` operator.

When an unscoped query calls `update`, it will update _every_ row in the
table.

```swift
try db.run(users.update(email <- "alice@me.com"))
// UPDATE "users" SET "email" = 'alice@me.com'
```

Be sure to scope `UPDATE` statements beforehand using [the `filter` function
](#filtering-rows).

```swift
let alice = users.filter(id == 1)
try db.run(alice.update(email <- "alice@me.com"))
// UPDATE "users" SET "email" = 'alice@me.com' WHERE ("id" = 1)
```

The `update` function returns an `Int` representing the number of updated
rows.

```swift
do {
    if try db.run(alice.update(email <- "alice@me.com")) > 0 {
        print("updated alice")
    } else {
        print("alice not found")
    }
} catch {
    print("update failed: \(error)")
}
```


## Deleting Rows

We can delete rows from a table by calling a [query’s](#queries) `delete`
function.

When an unscoped query calls `delete`, it will delete _every_ row in the
table.

```swift
try db.run(users.delete())
// DELETE FROM "users"
```

Be sure to scope `DELETE` statements beforehand using
[the `filter` function](#filtering-rows).

```swift
let alice = users.filter(id == 1)
try db.run(alice.delete())
// DELETE FROM "users" WHERE ("id" = 1)
```

The `delete` function returns an `Int` representing the number of deleted
rows.

```swift
do {
    if try db.run(alice.delete()) > 0 {
        print("deleted alice")
    } else {
        print("alice not found")
    }
} catch {
    print("delete failed: \(error)")
}
```


## Transactions and Savepoints

Using the `transaction` and `savepoint` functions, we can run a series of
statements in a transaction. If a single statement fails or the block throws
an error, the changes will be rolled back.

```swift
try db.transaction {
    let rowid = try db.run(users.insert(email <- "betty@icloud.com"))
    try db.run(users.insert(email <- "cathy@icloud.com", managerId <- rowid))
}
// BEGIN DEFERRED TRANSACTION
// INSERT INTO "users" ("email") VALUES ('betty@icloud.com')
// INSERT INTO "users" ("email", "manager_id") VALUES ('cathy@icloud.com', 2)
// COMMIT TRANSACTION
```

> _Note:_ Transactions run in a serial queue.

## Querying the Schema

We can obtain generic information about objects in the current schema with a `SchemaReader`:

```swift
let schema = db.schema
```

To query the data:

```swift
let indexes = try schema.objectDefinitions(type: .index)
let tables = try schema.objectDefinitions(type: .table)
let triggers = try schema.objectDefinitions(type: .trigger)
```

### Indexes and Columns

Specialized methods are available to get more detailed information:

```swift
let indexes = try schema.indexDefinitions("users")
let columns = try schema.columnDefinitions("users")

for index in indexes {
    print("\(index.name) columns:\(index.columns))")
}
for column in columns {
    print("\(column.name) pk:\(column.primaryKey) nullable: \(column.nullable)")
}
```

## Altering the Schema

SQLite.swift comes with several functions (in addition to `Table.create`) for
altering a database schema in a type-safe manner.

### Renaming Tables

We can build an `ALTER TABLE … RENAME TO` statement by calling the `rename`
function on a `Table` or `VirtualTable`.

```swift
try db.run(users.rename(Table("users_old")))
// ALTER TABLE "users" RENAME TO "users_old"
```

### Dropping Tables

We can build
[`DROP TABLE` statements](https://www.sqlite.org/lang_droptable.html)
by calling the `dropTable` function on a `SchemaType`.

```swift
try db.run(users.drop())
// DROP TABLE "users"
```

The `drop` function has one additional parameter, `ifExists`, which (when
`true`) adds an `IF EXISTS` clause to the statement.

```swift
try db.run(users.drop(ifExists: true))
// DROP TABLE IF EXISTS "users"
```

### Adding Columns

We can add columns to a table by calling `addColumn` function on a `Table`.
SQLite.swift enforces
[the same limited subset](https://www.sqlite.org/lang_altertable.html) of
`ALTER TABLE` that SQLite supports.

```swift
try db.run(users.addColumn(suffix))
// ALTER TABLE "users" ADD COLUMN "suffix" TEXT
```

#### Added Column Constraints

The `addColumn` function shares several of the same [`column` function
parameters](#column-constraints) used when [creating
tables](#creating-a-table).

  - `check` attaches a `CHECK` constraint to a column definition in the form
    of a boolean expression (`Expression<Bool>`). (See also the `check`
    function under [Table Constraints](#table-constraints).)

    ```swift
    try db.run(users.addColumn(suffix, check: ["JR", "SR"].contains(suffix)))
    // ALTER TABLE "users" ADD COLUMN "suffix" TEXT CHECK ("suffix" IN ('JR', 'SR'))
    ```

  - `defaultValue` adds a `DEFAULT` clause to a column definition and _only_
    accepts a value matching the column’s type. This value is used if none is
    explicitly provided during [an `INSERT`](#inserting-rows).

    ```swift
    try db.run(users.addColumn(suffix, defaultValue: "SR"))
    // ALTER TABLE "users" ADD COLUMN "suffix" TEXT DEFAULT 'SR'
    ```

    > _Note:_ Unlike the [`CREATE TABLE` constraint](#table-constraints),
    > default values may not be expression structures (including
    > `CURRENT_TIME`, `CURRENT_DATE`, or `CURRENT_TIMESTAMP`).

  - `collate` adds a `COLLATE` clause to `Expression<String>` (and
    `Expression<String?>`) column definitions with [a collating
    sequence](https://www.sqlite.org/datatype3.html#collation) defined in the
    `Collation` enumeration.

    ```swift
    try db.run(users.addColumn(email, collate: .nocase))
    // ALTER TABLE "users" ADD COLUMN "email" TEXT NOT NULL COLLATE "NOCASE"

    try db.run(users.addColumn(name, collate: .rtrim))
    // ALTER TABLE "users" ADD COLUMN "name" TEXT COLLATE "RTRIM"
    ```

  - `references` adds a `REFERENCES` clause to `Int64` (and `Int64?`) column
    definitions and accepts a table or namespaced column expression. (See the
    `foreignKey` function under [Table Constraints](#table-constraints) for
    non-integer foreign key support.)

    ```swift
    try db.run(posts.addColumn(userId, references: users, id)
    // ALTER TABLE "posts" ADD COLUMN "user_id" INTEGER REFERENCES "users" ("id")
    ```

### SchemaChanger

Version 0.14.0 introduces `SchemaChanger`, an alternative API to perform more complex
migrations such as renaming columns. These operations work with all versions of
SQLite but use SQL statements such as `ALTER TABLE RENAME COLUMN` when available.

#### Adding Columns

```swift
let newColumn = ColumnDefinition(
    name: "new_text_column",
    type: .TEXT,
    nullable: true,
    defaultValue: .stringLiteral("foo")
)

let schemaChanger = SchemaChanger(connection: db)

try schemaChanger.alter(table: "users") { table in
    table.add(column: newColumn)
}
```

#### Renaming Columns

```swift
let schemaChanger = SchemaChanger(connection: db)
try schemaChanger.alter(table: "users") { table in
    table.rename(column: "old_name", to: "new_name")
}
```

#### Dropping Columns

```swift
let schemaChanger = SchemaChanger(connection: db)
try schemaChanger.alter(table: "users") { table in
    table.drop(column: "email")
}
```

#### Renaming/Dropping Tables

```swift
let schemaChanger = SchemaChanger(connection: db)

try schemaChanger.rename(table: "users", to: "users_new")
try schemaChanger.drop(table: "emails", ifExists: false)
```

#### Creating Tables

```swift
let schemaChanger = SchemaChanger(connection: db)

try schemaChanger.create(table: "users") { table in 
    table.add(column: .init(name: "id", primaryKey: .init(autoIncrement: true), type: .INTEGER))
    table.add(column: .init(name: "name", type: .TEXT, nullable: false))            
}
``` 

### Indexes


#### Creating Indexes

We can build
[`CREATE INDEX` statements](https://www.sqlite.org/lang_createindex.html)
by calling the `createIndex` function on a `SchemaType`.

```swift
try db.run(users.createIndex(email))
// CREATE INDEX "index_users_on_email" ON "users" ("email")
```

The index name is generated automatically based on the table and column
names. When an indexed expression binds values, such as a `caseWhen`, the name
also ends in a digest of those values, so that indexes on expressions that
differ only in their values get names of their own. Use
`createIndex(named:on:)` to choose the name yourself.

The `createIndex` function has a couple default parameters we can override.

  - `unique` adds a `UNIQUE` constraint to the index. Default: `false`.

    ```swift
    try db.run(users.createIndex(email, unique: true))
    // CREATE UNIQUE INDEX "index_users_on_email" ON "users" ("email")
    ```

  - `ifNotExists` adds an `IF NOT EXISTS` clause to the `CREATE TABLE`
    statement (which will bail out gracefully if the table already exists).
    Default: `false`.

    ```swift
    try db.run(users.createIndex(email, ifNotExists: true))
    // CREATE INDEX IF NOT EXISTS "index_users_on_email" ON "users" ("email")
    ```


#### Dropping Indexes

We can build
[`DROP INDEX` statements](https://www.sqlite.org/lang_dropindex.html) by
calling the `dropIndex` function on a `SchemaType`.

```swift
try db.run(users.dropIndex(email))
// DROP INDEX "index_users_on_email"
```

The `dropIndex` function has one additional parameter, `ifExists`, which
(when `true`) adds an `IF EXISTS` clause to the statement.

```swift
try db.run(users.dropIndex(email, ifExists: true))
// DROP INDEX IF EXISTS "index_users_on_email"
```

### Describing a Schema at Run Time

The functions above take a column's type from an `Expression`. A schema tool
that reads its tables from data only has names and declared types. The
following functions accept those, and add the clauses such a tool needs.

A `ColumnSpec` describes a column. `TableBuilder.column` and
`Table.addColumn` accept it in place of an expression.

```swift
let rating = ColumnSpec(
    "rating", datatype: "REAL",
    references: ColumnReference(ratings, id, delete: .setNull, deferrable: .initiallyDeferred)
)

try db.run(galleries.addColumn(rating))
// ALTER TABLE "GALLERY" ADD COLUMN "rating" REAL
//     REFERENCES "RATING" ("id") ON DELETE SET NULL DEFERRABLE INITIALLY DEFERRED
```

A `ColumnSpec` takes the parameters of the typed `column` function
(`primaryKey`, `null`, `unique`, `check`, `defaultValue`, `collate`), plus
`generatedAs` and `stored` for a [generated
column](https://www.sqlite.org/gencol.html) and `references` for a foreign
key whose `ON UPDATE` and `ON DELETE` actions can be given and whose check
can be deferred. The `datatype` is written into the statement as it is, so
it must not come from untrusted input.

Table constraints can be named, a foreign key can be deferred, and a table
can be [`STRICT`](https://www.sqlite.org/stricttables.html).

```swift
try db.run(Table("new__GALLERY").create(strict: true) { t in
    t.column(ColumnSpec("name", datatype: "TEXT", null: false))
    t.column(ColumnSpec("tool", datatype: "TEXT", null: false))
    t.column(ColumnSpec("position", datatype: "INT", null: false))
    t.column(ColumnSpec("code", datatype: "TEXT", generatedAs: name.uppercaseString, stored: true))
    t.check(position >= 0, name: "gallery_position_gte_0")
    t.unique([tool, position], name: "gallery_tool_position_uniq")
    t.primaryKey([name, tool])
    t.foreignKey([tool], references: tools, [name], update: .cascade, delete: .cascade,
                 deferrable: .initiallyDeferred, name: "gallery_tool_fk")
})
// CREATE TABLE "new__GALLERY" (
//     "name" TEXT NOT NULL,
//     "tool" TEXT NOT NULL,
//     "position" INT NOT NULL,
//     "code" TEXT GENERATED ALWAYS AS (upper("name")) STORED,
//     CONSTRAINT "gallery_position_gte_0" CHECK ("position" >= 0),
//     CONSTRAINT "gallery_tool_position_uniq" UNIQUE ("tool", "position"),
//     PRIMARY KEY ("name", "tool"),
//     CONSTRAINT "gallery_tool_fk" FOREIGN KEY ("tool") REFERENCES "TOOL" ("name")
//         ON UPDATE CASCADE ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED
// ) STRICT
```

Columns can be renamed and dropped, an index gets the name we give it and
can be partial, and `insert(columns:_:)` copies the rows of a query into the
named columns.

```swift
try db.run(galleries.renameColumn(position, to: Expression<Int>("ordinal")))
// ALTER TABLE "GALLERY" RENAME COLUMN "position" TO "ordinal"

try db.run(galleries.dropColumn(assetsImageName))
// ALTER TABLE "GALLERY" DROP COLUMN "assetsImageName"

try db.run(galleries.createIndex(named: "gallery_tool_position_uniq", on: [tool, position.desc],
                                 unique: true, where: position >= 0))
// CREATE UNIQUE INDEX "gallery_tool_position_uniq" ON "GALLERY" ("tool", "position" DESC)
//     WHERE ("position" >= 0)

try db.run(galleries.dropIndex(named: "gallery_tool_position_uniq", ifExists: true))
// DROP INDEX IF EXISTS "gallery_tool_position_uniq"

let copied = try db.run(Table("new__GALLERY").insert(columns: [name, tool, position],
                                                     galleries.select(name, tool, position)))
// INSERT INTO "new__GALLERY" ("name", "tool", "position") SELECT "name", "tool", "position" FROM "GALLERY"
```

These functions build statements and do not check the version of SQLite
that runs them: `RENAME COLUMN` needs SQLite 3.25, generated columns 3.31,
`DROP COLUMN` 3.35 and `STRICT` tables 3.37.

### Triggers

We can build [`CREATE TRIGGER`
statements](https://www.sqlite.org/lang_createtrigger.html) by calling the
`createTrigger` function on a `Table` with a name, a timing (`.before` or
`.after`), an event (`.insert`, `.delete`, `.update()` or
`.update(of: [column])`) and a body of statements. The optional `when`
condition and the statements of the body can refer to the row that fired the
trigger through `NEW[column]` and `OLD[column]`. In the body, `raise` builds a
call of the `RAISE` function, on its own or as a branch of a
[`caseWhen`](#conditional-expressions), and `raiseWhen` builds a
`SELECT RAISE(…) WHERE …` statement, which needs no table. A trigger on a
`View` is created with `createTrigger(_:insteadOf:)`, and the `dropTrigger`
function builds the `DROP TRIGGER` statement. A `CREATE TRIGGER` statement
cannot have parameters, so SQLite.swift writes every value into it as a quoted
literal.

```swift
let labels = Table("LABEL")
let media = Table("VISUAL_MEDIA")
let image = Expression<String>("image")
let name = Expression<String>("name")
let type = Expression<String>("type")

try db.run(labels.createTrigger("forbid_label_on_video", ifNotExists: true, .before, .insert,
                                when: media.filter(type == "video" && name == NEW[image]).exists) {
    raise(.abort, "cannot attach a label to a video")
})
// CREATE TRIGGER IF NOT EXISTS "forbid_label_on_video" BEFORE INSERT ON "LABEL" FOR EACH ROW
//   WHEN EXISTS (SELECT * FROM "VISUAL_MEDIA" WHERE (("type" = 'video') AND ("name" = "NEW"."image")))
//   BEGIN SELECT RAISE(ABORT, 'cannot attach a label to a video'); END

try db.run(galleries.createTrigger("cascade_master_delete", .after, .delete) {
    galleries.filter(RowValue(name, tool).in(subgalleries.select(slave, tool).filter(master == OLD[name]))).delete()
    subgalleries.filter(master == OLD[name]).delete()
})
// CREATE TRIGGER "cascade_master_delete" AFTER DELETE ON "GALLERY" FOR EACH ROW BEGIN
//   DELETE FROM "GALLERY" WHERE (("name", "tool") IN (SELECT "slave", "tool" FROM "HAS_SUBGALLERY" WHERE ("master" = "OLD"."name")));
//   DELETE FROM "HAS_SUBGALLERY" WHERE ("master" = "OLD"."name");
//   END

try db.run(labels.dropTrigger("forbid_label_on_video", ifExists: true))
// DROP TRIGGER IF EXISTS "forbid_label_on_video"
```

A temporary trigger is in the `temp` database, whatever the database of its
table, so it is dropped with `dropTrigger(_:temporary: true)`. A `RAISE`
message that contains a NUL character needs SQLite 3.47.0 or later:
SQLite.swift writes the NUL as `char(0)`, and older versions of SQLite accept
only a string literal there.

### Migrations and Schema Versioning

You can use the convenience property on `Connection` to query and set the
[`PRAGMA user_version`](https://sqlite.org/pragma.html#pragma_user_version).

This is a great way to manage your schema’s version over migrations.
You can conditionally run your migrations along the lines of:

```swift
if db.userVersion == 0 {
    // handle first migration
    db.userVersion = 1
}
if db.userVersion == 1 {
    // handle second migration
    db.userVersion = 2
}
```

For more complex migration requirements check out the schema management
system [SQLiteMigrationManager.swift][].

## Custom Types

SQLite.swift supports serializing and deserializing any custom type as long
as it conforms to the `Value` protocol.

```swift
protocol Value {
    typealias Datatype: Binding
    class var declaredDatatype: String { get }
    class func fromDatatypeValue(datatypeValue: Datatype) -> Self
    var datatypeValue: Datatype { get }
}
```

The `Datatype` must be one of the basic Swift types that values are bridged
through before serialization and deserialization (see [Building Type-Safe SQL
](#building-type-safe-sql) for a list of types).

> ⚠ _Note:_ `Binding` is a protocol that SQLite.swift uses internally to
> directly map SQLite types to Swift types. **Do _not_** conform custom types
> to the `Binding` protocol.


### Date-Time Values

In SQLite, `DATETIME` columns can be treated as strings or numbers, so we can
transparently bridge `Date` objects through Swift’s `String` types.

We can use these types directly in SQLite statements.

```swift
let published_at = Expression<Date>("published_at")

let published = posts.filter(published_at <= Date())
// SELECT * FROM "posts" WHERE "published_at" <= '2014-11-18T12:45:30.000'

let startDate = Date(timeIntervalSince1970: 0)
let published = posts.filter(startDate...Date() ~= published_at)
// SELECT * FROM "posts" WHERE "published_at" BETWEEN '1970-01-01T00:00:00.000' AND '2014-11-18T12:45:30.000'
```


### Binary Data

We can bridge any type that can be initialized from and encoded to `Data`.

```swift
extension UIImage: Value {
    public class var declaredDatatype: String {
        return Blob.declaredDatatype
    }
    public class func fromDatatypeValue(blobValue: Blob) -> UIImage {
        return UIImage(data: Data.fromDatatypeValue(blobValue))!
    }
    public var datatypeValue: Blob {
        return UIImagePNGRepresentation(self)!.datatypeValue
    }

}
```

> _Note:_ See the [Archives and Serializations Programming Guide][] for more
> information on encoding and decoding custom types.


[Archives and Serializations Programming Guide]: https://developer.apple.com/library/ios/documentation/Cocoa/Conceptual/Archiving/Archiving.html

## Codable Types

[Codable types][Encoding and Decoding Custom Types] were introduced as a part
of Swift 4 to  allow serializing and deserializing types. SQLite.swift supports
the insertion, updating, and retrieval of basic Codable types.

[Encoding and Decoding Custom Types]: https://developer.apple.com/documentation/foundation/archives_and_serialization/encoding_and_decoding_custom_types

### Inserting Codable Types

Queries have a method to allow inserting an [Encodable][] type.

```swift
struct User: Encodable {
    let name: String
}
try db.run(users.insert(User(name: "test")))

```

There are two other parameters also available to this method:

- `userInfo` is a dictionary that is passed to the encoder and made available
  to encodable types to allow customizing their behavior.

- `otherSetters` allows you to specify additional setters on top of those
  that are generated from the encodable types themselves.

[Encodable]: https://developer.apple.com/documentation/swift/encodable

### Updating Codable Types

Queries have a method to allow updating an Encodable type.

```swift
try db.run(users.filter(id == userId).update(user))

```

> ⚠ Unless filtered, using the update method on an instance of a Codable
> type updates all table rows.

There are two other parameters also available to this method:

- `userInfo` is a dictionary that is passed to the encoder and made available
  to encodable types to allow customizing their behavior.

- `otherSetters` allows you to specify additional setters on top of those
  that are generated from the encodable types themselves.

### Retrieving Codable Types

Rows have a method to decode a [Decodable][] type.

```swift
let loadedUsers: [User] = try db.prepareRowIterator(users).map { row in
    return try row.decode()
}
```

You can also create a decoder to use manually yourself. This can be useful
for example if you are using the
[Facade pattern](https://en.wikipedia.org/wiki/Facade_pattern) to hide
subclasses behind a super class. For example, you may want to encode an Image
type that can be multiple different formats such as PNGImage, JPGImage, or
HEIFImage. You will need to determine the correct subclass before you know
which type to decode.

```swift
enum ImageCodingKeys: String, CodingKey {
    case kind
}

enum ImageKind: Int, Codable {
    case png, jpg, heif
}

let loadedImages: [Image] = try db.prepareRowIterator(images).map { row in
    let decoder = row.decoder()
    let container = try decoder.container(keyedBy: ImageCodingKeys.self)
    switch try container.decode(ImageKind.self, forKey: .kind) {
    case .png:
        return try PNGImage(from: decoder)
    case .jpg:
        return try JPGImage(from: decoder)
    case .heif:
        return try HEIFImage(from: decoder)
    }
}
```

Both of the above methods also have the following optional parameter:

- `userInfo` is a dictionary that is passed to the decoder and made available
  to decodable types to allow customizing their behavior.

[Decodable]: https://developer.apple.com/documentation/swift/decodable

### Restrictions

There are a few restrictions on using Codable types:

- The encodable and decodable objects can only use the following types:
    - Int, Bool, Float, Double, String, Date
    - Nested Codable types that will be encoded as JSON to a single column
- These methods will not handle object relationships for you. You must write
  your own Codable and Decodable implementations if you wish to support this.
- The Codable types may not try to access nested containers or nested unkeyed
  containers
- The Codable types may not access single value containers or unkeyed
  containers
- The Codable types may not access super decoders or encoders

## Other Operators

In addition to [filter operators](#filtering-infix-operators), SQLite.swift
defines a number of operators that can modify expression values with
arithmetic, bitwise operations, and concatenation.


###### Other Infix Operators

| Swift | Types                            | SQLite   |
| ----- | -------------------------------- | -------- |
| `+`   | `Number -> Number`               | `+`      |
| `-`   | `Number -> Number`               | `-`      |
| `*`   | `Number -> Number`               | `*`      |
| `/`   | `Number -> Number`               | `/`      |
| `%`   | `Int -> Int`                     | `%`      |
| `<<`  | `Int -> Int`                     | `<<`     |
| `>>`  | `Int -> Int`                     | `>>`     |
| `&`   | `Int -> Int`                     | `&`      |
| `\|`  | `Int -> Int`                     | `\|`     |
| `+`   | `String -> String`               | `\|\|`   |

> _Note:_ SQLite.swift also defines a bitwise XOR operator, `^`, which
> expands the expression `lhs ^ rhs` to `~(lhs & rhs) & (lhs | rhs)`.


###### Other Prefix Operators

| Swift | Types              | SQLite |
| ----- | ------------------ | ------ |
| `~`   | `Int -> Int`       | `~`    |
| `-`   | `Number -> Number` | `-`    |


## Conditional Expressions

We can build a [`CASE`
expression](https://www.sqlite.org/lang_expr.html#case) by starting with
`caseWhen`, chaining a `when` for each further branch and finishing with
`else`.

```swift
let age = Expression<Int>("age")

caseWhen(age < 13, then: "child").when(age < 20, then: "teenager").else("adult")
// CASE WHEN ("age" < 13) THEN 'child' WHEN ("age" < 20) THEN 'teenager' ELSE 'adult' END
```

The result is an expression like any other: it can be selected, filtered on,
or assigned by a [setter](#setters).

```swift
let isActive = Expression<Bool>("isActive")

try db.run(users.update(isActive <- caseWhen(isActive, then: false).else(true)))
// UPDATE "users" SET "isActive" = CASE WHEN "isActive" THEN 0 ELSE 1 END
```

A `CASE` without an `ELSE` branch is finished with `end`. It evaluates to
`NULL` when no condition holds, so its type is optional. The same happens as
soon as one branch is an optional expression.

```swift
caseWhen(age < 13, then: "child").end
// CASE WHEN ("age" < 13) THEN 'child' END -> Expression<String?>
```

The simple form, which compares one operand with a value per branch, starts
with the `case` function (written in backticks, because `case` is a Swift
keyword).

```swift
let type = Expression<String>("type")

`case`(type).when("image", then: 1).when("video", then: 2).else(0)
// CASE "type" WHEN 'image' THEN 1 WHEN 'video' THEN 2 ELSE 0 END
```

For a single condition there is also the
[`iif`](https://www.sqlite.org/lang_corefunc.html#iif) function, which
requires SQLite 3.32.0 or later.

```swift
iif(age > 17, "adult", "minor")
// iif(("age" > 17), 'adult', 'minor')
```


## Core SQLite Functions

Many of SQLite’s [core functions](https://www.sqlite.org/lang_corefunc.html)
have been surfaced in and type-audited for SQLite.swift.

> _Note:_ SQLite.swift aliases the `??` operator to the `ifnull` function.
>
> ```swift
> name ?? email // ifnull("name", "email")
> ```

### Formatting with printf

The `printf` function builds a call to SQLite’s
[`printf`](https://sqlite.org/printf.html) from a format string and any
number of expressions or values. The result is an `Expression<String>`:
SQLite can return NULL for an empty result (for an empty format string, and
from SQLite 3.54.0 for any empty result), so the call is wrapped in
`ifnull(…, '')` and an empty result is `''`.

```swift
let name = Expression<String>("name")
let position = Expression<Int>("position")

printf("%s #%03d", name, position)
// ifnull(printf('%s #%03d', "name", "position"), '')

for row in try db.prepare(galleries.select(printf("%s #%03d", name, position))) {
    // ...
}
```

The format string is bound as a parameter like the expression's other values.
Where the expression is written into the SQL as text, as in a trigger, a
`CHECK`, an index or the `default:` of `lag` and `lead`, it is written as a
quoted literal like any other value. The arguments can also be
passed as an array (`printf("%s #%03d", [name, position])`). An argument that
is a query is written as a subquery, in parentheses.

SQLite 3.38.0 introduced `format` as the preferred name of the same function.
`format(_:_:)` builds a call under that name; use `printf` when older versions
of SQLite have to be supported.


## Aggregate SQLite Functions

Most of SQLite’s
[aggregate functions](https://www.sqlite.org/lang_aggfunc.html) have been
surfaced in and type-audited for SQLite.swift.

## Window SQLite Functions

Most of SQLite's [window functions](https://www.sqlite.org/windowfunctions.html) have been
surfaced in and type-audited for SQLite.swift. Each of them takes either a single ordering
expression, which builds `OVER (ORDER BY ...)`, or a [window specification](#window-specifications).

```swift
let position = Expression<Int>("position")

rowNumber(position.desc)
// row_number() OVER (ORDER BY "position" DESC)
```

### Window Specifications

A `WindowSpec` describes what an `OVER` clause holds between its parentheses:
the expressions that partition the rows, the order of the rows within a
partition, and the frame of rows around the current row. All three are
optional.

```swift
let gallery = Expression<String>("gallery")
let position = Expression<Int>("position")
let size = Expression<Int>("size")

let window = WindowSpec(partitionBy: [gallery], orderBy: [position])

rowNumber(window)
// row_number() OVER (PARTITION BY "gallery" ORDER BY "position")

size.lag(offset: 1, window)
// lag("size", 1) OVER (PARTITION BY "gallery" ORDER BY "position")
```

`lag`, `lead`, `firstValue`, `lastValue` and `value` over a `WindowSpec`
return an optional expression: SQLite returns NULL where the row they read
does not exist, such as before the first row of a partition, unless a default
is given. Over a `WindowSpec` the offset of `lag` and `lead` defaults to 1, the
previous or next row, and a default of another type is cast to the type of the
value. The overloads that take a single ordering expression keep an offset of
0 and a non-optional result. A `WindowSpec` is not an expression, so it cannot
be passed to them in its place: the result of an overload that takes a
`WindowSpec` is an `Expression<T?>`, and annotating it as `Expression<T>` does
not compile.

The `over` function turns an aggregate function into a window function. Called
without a specification, it computes the aggregate over the whole result set.

```swift
count(*).over()
// count(*) OVER ()

size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.unboundedPreceding, .currentRow)))
// sum("size") OVER (ORDER BY "position" ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
```

`over` works on SQLite's built-in aggregates. An aggregate made with
`createAggregation` cannot be used as a window function: SQLite refuses the
statement when it is prepared.

A windowed expression is selected and read like any other expression:

```swift
let number = rowNumber(window)
let total = count(*).over()

for row in try db.prepare(pictures.select(gallery, number, total)) {
    print("\(row[gallery]): \(row[number]) of \(row[total])")
}
// SELECT "gallery", row_number() OVER (PARTITION BY "gallery" ORDER BY "position"), count(*) OVER () FROM "pictures"
```

A `WindowFrame` is built with `rows`, `range` or `groups`, from a start bound
to an end bound (`.unboundedPreceding`, `.preceding(n)`, `.currentRow`,
`.following(n)`, `.unboundedFollowing`), and can leave rows out
(`excluding: .currentRow`, `.group` or `.ties`). When the end bound is omitted,
the frame ends at the current row.

```swift
WindowFrame.rows(.preceding(1), .following(1))
// ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING

WindowFrame.groups(.unboundedPreceding, excluding: .ties)
// GROUPS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES
```

SQLite reports a frame it does not accept when the statement is prepared.
That includes a negative offset, which SQLite.swift renders so that it is
reported as a syntax error near `negative_frame_offset`. A frame that ends
before it starts in offsets only, such as `.preceding(1)` to `.preceding(2)`,
is accepted and empty.

> _Note:_ `GROUPS` frames and frame exclusions require SQLite 3.28.0 or later.

## Date and Time functions

SQLite's [date and time](https://www.sqlite.org/lang_datefunc.html)
functions are available:

```swift
DateFunctions.date("now")
// date('now')
Date().date
// date('2007-01-09T09:41:00.000')
Expression<Date>("date").date
// date("date")
```

## Custom SQL Functions

We can create custom SQL functions by calling `createFunction` on a database
connection.

For example, to give queries access to
[`MobileCoreServices.UTTypeConformsTo`][UTTypeConformsTo], we can
write the following:

```swift
import MobileCoreServices

let typeConformsTo: (Expression<String>, Expression<String>) -> Expression<Bool> = (
    try db.createFunction("typeConformsTo", deterministic: true) { UTI, conformsToUTI in
        return UTTypeConformsTo(UTI, conformsToUTI)
    }
)
```

> _Note:_ The optional `deterministic` parameter is an optimization that
> causes the function to be created with
> [`SQLITE_DETERMINISTIC`](https://www.sqlite.org/c3ref/c_deterministic.html).

Note `typeConformsTo`’s signature:

```swift
(Expression<String>, Expression<String>) -> Expression<Bool>
```

Because of this, `createFunction` expects a block with the following
signature:

```swift
(String, String) -> Bool
```

Once assigned, the closure can be called wherever boolean expressions are
accepted.

```swift
let attachments = Table("attachments")
let UTI = Expression<String>("UTI")

let images = attachments.filter(typeConformsTo(UTI, kUTTypeImage))
// SELECT * FROM "attachments" WHERE "typeConformsTo"("UTI", 'public.image')
```

> _Note:_ The return type of a function must be
> [a core SQL type](#building-type-safe-sql) or [conform to `Value`](#custom-types).

We can create loosely-typed functions by handling an array of raw arguments,
instead.

```swift
db.createFunction("typeConformsTo", deterministic: true) { args in
    guard let UTI = args[0] as? String, conformsToUTI = args[1] as? String else { return nil }
    return UTTypeConformsTo(UTI, conformsToUTI)
}
```

Creating a loosely-typed function cannot return a closure and instead must be
wrapped manually or executed [using raw SQL](#executing-arbitrary-sql).

```swift
let stmt = try db.prepare("SELECT * FROM attachments WHERE typeConformsTo(UTI, ?)")
for row in stmt.bind(kUTTypeImage) { /* ... */ }
```

> _Note:_ Prepared queries can be reused, and long lived prepared queries should be `reset()` after each use. Otherwise, the transaction (either [implicit or explicit](https://www.sqlite.org/lang_transaction.html#implicit_versus_explicit_transactions)) will be held open until the query is reset or finalized. This can affect performance. Statements are reset automatically during `deinit`.
>
> ```swift
> someObj.statement = try db.prepare("SELECT * FROM attachments WHERE typeConformsTo(UTI, ?)")
> for row in someObj.statement.bind(kUTTypeImage) { /* ... */ }
> someObj.statement.reset()
> ```

[UTTypeConformsTo]: https://developer.apple.com/documentation/coreservices/1444079-uttypeconformsto

## Custom Aggregations

We can create custom aggregation functions by calling `createAggregation`:

```swift
let reduce: (String, [Binding?]) -> String = { (last, bindings) in
    last + " " + (bindings.first as? String ?? "")
}

db.createAggregation("customConcat", initialValue: "", reduce: reduce, result: { $0 })
let result = db.prepare("SELECT customConcat(email) FROM users").scalar() as! String
```

## Custom Collations

We can create custom collating sequences by calling `createCollation` on a
database connection.

```swift
try db.createCollation("NODIACRITIC") { lhs, rhs in
    return lhs.compare(rhs, options: .diacriticInsensitiveSearch)
}
```

We can reference a custom collation using the `Custom` member of the
`Collation` enumeration.

```swift
restaurants.order(collate(.custom("NODIACRITIC"), name))
// SELECT * FROM "restaurants" ORDER BY "name" COLLATE "NODIACRITIC"
```


## Full-text Search

We can create a virtual table using the [FTS4
module](http://www.sqlite.org/fts3.html) by calling `create` on a
`VirtualTable`.

```swift
let emails = VirtualTable("emails")
let subject = Expression<String>("subject")
let body = Expression<String>("body")

try db.run(emails.create(.FTS4(subject, body)))
// CREATE VIRTUAL TABLE "emails" USING fts4("subject", "body")
```

We can specify a [tokenizer](http://www.sqlite.org/fts3.html#tokenizer) using the `tokenize` parameter.

```swift
try db.run(emails.create(.FTS4([subject, body], tokenize: .Porter)))
// CREATE VIRTUAL TABLE "emails" USING fts4("subject", "body", tokenize=porter)
```

We can set the full range of parameters by creating a `FTS4Config` object.

```swift
let emails = VirtualTable("emails")
let subject = Expression<String>("subject")
let body = Expression<String>("body")
let config = FTS4Config()
    .column(subject)
    .column(body, [.unindexed])
    .languageId("lid")
    .order(.desc)

try db.run(emails.create(.FTS4(config))
// CREATE VIRTUAL TABLE "emails" USING fts4("subject", "body", notindexed="body", languageid="lid", order="desc")
```

Once we insert a few rows, we can search using the `match` function, which
takes a table or column as its first argument and a query string as its
second.

```swift
try db.run(emails.insert(
    subject <- "Just Checking In",
    body <- "Hey, I was just wondering...did you get my last email?"
))

let wonderfulEmails: QueryType = emails.match("wonder*")
// SELECT * FROM "emails" WHERE "emails" MATCH 'wonder*'

let replies = emails.filter(subject.match("Re:*"))
// SELECT * FROM "emails" WHERE "subject" MATCH 'Re:*'
```

### FTS5

When linking against a version of SQLite with
[FTS5](http://www.sqlite.org/fts5.html) enabled we can create the virtual
table in a similar fashion.

```swift
let emails = VirtualTable("emails")
let subject = Expression<String>("subject")
let body = Expression<String>("body")
let config = FTS5Config()
    .column(subject)
    .column(body, [.unindexed])

try db.run(emails.create(.FTS5(config)))
// CREATE VIRTUAL TABLE "emails" USING fts5("subject", "body" UNINDEXED)

// Note that FTS5 uses a different syntax to select columns, so we need to rewrite
// the last FTS4 query above as:
let replies = emails.filter(emails.match("subject:\"Re:\"*"))
// SELECT * FROM "emails" WHERE "emails" MATCH 'subject:"Re:"*'
```

To order matching rows by relevance, use FTS5's `bm25` score. Pass one
weight per table column, in the order the columns were defined. Columns
without an explicit weight default to `1.0`; lower scores rank first.

```swift
let emails = VirtualTable("emails")
let subject = Expression<String>("subject")
let body = Expression<String>("body")
try db.run(emails.create(.FTS5(FTS5Config().columns([subject, body]))))

let relevant = emails.match("swift").order(emails.bm25(10.0, 1.0))
// SELECT * FROM "emails" WHERE ("emails" MATCH 'swift') ORDER BY bm25("emails", 10.0, 1.0)
```

## Executing Arbitrary SQL

Though we recommend you stick with SQLite.swift’s
[type-safe system](#building-type-safe-sql) whenever possible, it is possible
to simply and safely prepare and execute raw SQL statements via a `Database` connection
using the following functions.

  - `execute` runs an arbitrary number of SQL statements as a convenience.

    ```swift
    try db.execute("""
        BEGIN TRANSACTION;
        CREATE TABLE users (
            id INTEGER PRIMARY KEY NOT NULL,
            email TEXT UNIQUE NOT NULL,
            name TEXT
        );
        CREATE TABLE posts (
            id INTEGER PRIMARY KEY NOT NULL,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            published_at DATETIME
        );
        PRAGMA user_version = 1;
        COMMIT TRANSACTION;
        """
    )
    ```

  - `prepare` prepares a single `Statement` object from a SQL string,
      optionally binds values to it (using the statement’s `bind` function),
      and returns the statement for deferred execution.

    ```swift
    let stmt = try db.prepare("INSERT INTO users (email) VALUES (?)")
    ```

    Once prepared, statements may be executed using `run`, binding any
    unbound parameters.

    ```swift
    try stmt.run("alice@mac.com")
    db.changes // -> {Some 1}
    ```

    Statements with results may be iterated over, using the columnNames if
    useful.

    ```swift
    let stmt = try db.prepare("SELECT id, email FROM users")
    for row in stmt {
        for (index, name) in stmt.columnNames.enumerated() {
            print ("\(name):\(row[index]!)")
            // id: Optional(1), email: Optional("alice@mac.com")
        }
    }
    ```

  - `run` prepares a single `Statement` object from a SQL string, optionally
    binds values to it (using the statement’s `bind` function), executes,
    and returns the statement.

    ```swift
    try db.run("INSERT INTO users (email) VALUES (?)", "alice@mac.com")
    ```

  - `scalar` prepares a single `Statement` object from a SQL string,
      optionally binds values to it (using the statement’s `bind` function),
      executes, and returns the first value of the first row.

    ```swift
    let count = try db.scalar("SELECT count(*) FROM users") as! Int64
    ```

    Statements also have a `scalar` function, which can optionally re-bind
    values at execution.

    ```swift
    let stmt = try db.prepare("SELECT count (*) FROM users")
    let count = try stmt.scalar() as! Int64
    ```

### Inspecting Statements and Connection State

Tools that run SQL they did not write themselves, such as schema migration
tools, can inspect a statement and the state of a connection before acting.

  - `Statement.parameterCount` is the number of parameters a prepared
    statement expects. `bind` with a non-empty list of values traps when the
    list has a different length, so compare the two first when SQL and
    bindings come from data. An empty list neither traps nor binds: the
    statement runs with the values bound before, NULL for any parameter that
    was never bound.

    ```swift
    let stmt = try db.prepare("INSERT INTO users (email, name) VALUES (?, ?)")
    stmt.parameterCount // 2
    ```

  - `Connection.isComplete` tells whether SQL text ends with a complete
    statement, which is what splitting a script into statements needs. A
    `CREATE TRIGGER` statement is complete only after the `END;` of its body.

    ```swift
    Connection.isComplete("SELECT 1;")  // true
    Connection.isComplete("SELECT ';'") // false
    ```

  - `isInTransaction` is `true` while a transaction or a savepoint is open.

    ```swift
    try db.transaction {
        db.isInTransaction // true
    }
    ```

  - `legacyAlterTable` mirrors
    [`PRAGMA legacy_alter_table`](https://sqlite.org/pragma.html#pragma_legacy_alter_table).
    While it is off, renaming a table also rewrites the references that views
    and triggers make to it. The default depends on how SQLite was built
    (Apple’s system SQLite switches it on), so set it explicitly.

    ```swift
    db.legacyAlterTable = false
    ```

  - `foreignKeyViolations` runs
    [`PRAGMA foreign_key_check`](https://sqlite.org/pragma.html#pragma_foreign_key_check),
    for one table or for the whole database, and returns every violation with
    its table, its row id (`nil` for a `WITHOUT ROWID` table), the table it
    refers to, and the index of the violated foreign key.

    ```swift
    for violation in try db.foreignKeyViolations(table: "albums") {
        print(violation) // albums [7] => labels (foreign key 0)
    }
    ```

  - `SQLiteVersion(major:minor:point:)` creates a version to compare
    `sqliteVersion` with.

    ```swift
    if db.sqliteVersion >= SQLiteVersion(major: 3, minor: 35) {
        // ALTER TABLE … DROP COLUMN is available
    }
    ```

## Online Database Backup

To copy a database to another using the
[SQLite Online Backup API](https://sqlite.org/backup.html):

```swift
// creates an in-memory copy of db.sqlite
let db = try Connection("db.sqlite")
let target = try Connection(.inMemory)

let backup = try db.backup(usingConnection: target)
try backup.step()
```

## Attaching and detaching databases

We can [ATTACH](https://www3.sqlite.org/lang_attach.html) and [DETACH](https://www3.sqlite.org/lang_detach.html)
databases to an existing connection:

```swift
let db = try Connection("db.sqlite")

try db.attach(.uri("external.sqlite", parameters: [.mode(.readOnly)]), as: "external")
// ATTACH DATABASE 'file:external.sqlite?mode=ro' AS 'external'

let table = Table("table", database: "external")
let count = try db.scalar(table.count)
// SELECT count(*) FROM 'external.table'

try db.detach("external")
// DETACH DATABASE 'external'
```

When compiled for SQLCipher, we can additionally pass a `key` parameter to `attach`:

```swift
try db.attach(.uri("encrypted.sqlite"), as: "encrypted", key: "secret")
// ATTACH DATABASE 'encrypted.sqlite' AS 'encrypted' KEY 'secret'
```

## Logging

We can log SQL using the database’s `trace` function.

```swift
#if DEBUG
    db.trace { print($0) }
#endif
```

## Vacuum

To run the [vacuum](https://www.sqlite.org/lang_vacuum.html) command:

```swift
try db.vacuum()
```


## Pragmas and WAL Mode

SQLite.swift exposes typed accessors for the most common
[PRAGMAs](https://sqlite.org/pragma.html) on `Connection`, including
journaling, synchronization, and Write-Ahead Logging (WAL).

### Enabling WAL

The simplest way to opt into WAL is at connection time:

```swift
let db = try Connection("path/to/db.sqlite3", journalMode: .wal)
```

This enables WAL **and** sets `synchronous = NORMAL`, the recommended
configuration: durable, fast, and safe against database corruption.

You can also enable WAL on an existing connection:

```swift
let mode = try db.enableWAL()
guard mode == .wal else {
    // SQLite refused WAL on this database — fall back or log.
    return
}
```

`enableWAL()` is idempotent: calling it on a database that is already in
WAL mode is a no-op.

### Why WAL

In WAL mode, writers append new pages to a `-wal` log file instead of
rewriting the main database. Readers and writers coordinate through a
shared-memory index (`-shm`). Compared to the default `DELETE` (rollback
journal) mode this gives you:

- Concurrent reads and writes — readers do not block writers and vice
  versa. Writes still serialize against each other.
- Fewer `fsync` calls per commit, so faster small transactions.
- Better SSD wear characteristics for write-heavy workloads.

WAL is persisted in the database file header. Once enabled, subsequent
connections inherit the mode automatically; you do not need to set it
again per connection.

### Auto-skip rules

`Connection(_, journalMode:)` skips the configuration step automatically
for databases where WAL is meaningless or unsupported:

- `.inMemory` and `.temporary` connections.
- URI locations resolving to an empty path or `:memory:`.
- Read-only connections — including those forced read-only by URI
  parameters such as `.uri(path, parameters: [.mode(.readOnly)])` or
  `.immutable(true)`, or by opening a file the process cannot write.

In those cases the connection opens normally and the journal mode is left
untouched.

### Other journal modes

`JournalMode` covers all of SQLite's options: `.delete` (default),
`.truncate`, `.persist`, `.memory`, `.wal`, `.off`. Use the throwing
`setJournalMode(_:)` if you need to detect the actual mode SQLite applied
(for example, WAL on a network volume is silently downgraded):

```swift
let actual = try db.setJournalMode(.wal)
if actual != .wal {
    log("WAL not supported on this volume; running with \(actual)")
}
```

The non-throwing `journalMode` property is also available for read or
fire-and-forget set:

```swift
db.journalMode = .truncate
print(db.journalMode)
```

### `synchronous`

`Synchronous` mirrors
[`PRAGMA synchronous`](https://sqlite.org/pragma.html#pragma_synchronous):
`.off`, `.normal`, `.full`, `.extra`. Pair WAL with `.normal` (the default
applied by `enableWAL()`); only the most recent committed transaction may
be lost on power failure, and the database itself remains uncorrupted.

```swift
try db.setSynchronous(.normal)        // throwing
db.synchronous = .full                // non-throwing setter
```

### Checkpointing

SQLite checkpoints the WAL into the main database file automatically
once it reaches `walAutoCheckpoint` pages (default 1000, ~4 MB at the
default page size). You can tune or disable that:

```swift
db.walAutoCheckpoint = 1000   // default
db.walAutoCheckpoint = 0      // disable automatic checkpoints
```

To force a checkpoint — for example before backing up the file or when
the application is moving to the background — call `walCheckpoint(...)`:

```swift
let result = try db.walCheckpoint(mode: .truncate)
print("WAL frames: \(result.log), moved: \(result.checkpointed), busy: \(result.busy)")
```

The four checkpoint modes mirror SQLite's:

| Mode | Behaviour |
|------|-----------|
| `.passive`  | Best-effort; never blocks readers or writers. |
| `.full`     | Waits for active readers to finish, then checkpoints fully. |
| `.restart`  | Like `.full`, then resets the WAL file. |
| `.truncate` | Like `.restart`, plus shrinks `-wal` to zero bytes. |

`.truncate` is the right choice for periodic clean-up since the WAL file
otherwise only ever grows.

### Sidecar files

WAL mode creates two sidecar files alongside the main database:

```
mydb.sqlite3
mydb.sqlite3-wal   ← write-ahead log
mydb.sqlite3-shm   ← shared-memory index
```

When you copy, move, back up, or delete the database you must handle all
three (or use the [Online Database Backup](#online-database-backup) API,
which handles the coordination for you). When excluding the database
from iCloud Backup with `URLResourceKey.isExcludedFromBackupKey`, set the
key on every sidecar that exists.

### File system caveats

WAL relies on shared-memory locking primitives that are not available on
every storage backend. Avoid WAL on:

- Network file systems such as NFS, SMB, or iCloud Drive sync folders —
  using WAL there can corrupt the database.
- Read-only media (the connection has nowhere to write the `-wal`/`-shm`
  files).

On iOS, if the database file uses the `.complete` data protection class
the `-wal` and `-shm` files become inaccessible while the device is
locked, which causes background writes to fail. Use
`.completeUntilFirstUserAuthentication` (or a less strict class) for
databases that must be writable in the background.

### `recursive_triggers`

`recursiveTriggers` mirrors
[`PRAGMA recursive_triggers`](https://sqlite.org/pragma.html#pragma_recursive_triggers).
While it is off (SQLite’s default), a statement executed by a trigger’s body
never fires that same trigger again. Switch it on to let triggers fire
recursively:

```swift
db.recursiveTriggers = true
```

The setting belongs to the connection and is not stored in the database file,
so it has to be set on every connection that relies on it.


[ROWID]: https://sqlite.org/lang_createtable.html#rowid
[SQLiteMigrationManager.swift]: https://github.com/garriguv/SQLiteMigrationManager.swift
