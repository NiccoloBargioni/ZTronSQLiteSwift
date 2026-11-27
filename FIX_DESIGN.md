# Fix design for the 27 upheld findings of VERIFICATION_REPORT.md

- **Written:** 2026-11-27, against `d5b4f3c` (HEAD of `main`). Design only: nothing under `Sources/`, `Tests/`, `Documentation/` or the tooling was changed.
- **Input:** [VERIFICATION_REPORT.md](VERIFICATION_REPORT.md) (F01–F29; F20 and F23 were rejected and need no fix), the proofs in [Tests/SQLiteTests/Verification/](Tests/SQLiteTests/Verification/), and the provers' fix diffs stored in `.claude/audit-recovery/agent_outputs.json` (field `fix_diff` of each `prove:F<NN>` entry).
- **Reader:** an agent that implements the fixes. This file is meant to be enough on its own; open a finding's section of the report only when a step here fails.

## 1. How to read the evidence labels

Each fix carries one of two labels, so you know where a surprise is possible.

- **[P] prover-verified.** The audit's prover applied this exact change in a scratch copy and saw the finding's proof pass. Nobody has run all [P] changes together.
- **[D] designed here, not run.** I changed or extended the prover's fix because I found a gap in it (named in the section). The reasoning is in the section; the test listed there is what confirms it.

SQLite facts marked "checked today" were run with the system `sqlite3` 3.54.0 CLI while writing this file.

## 2. Rules for the implementing agent

**Ground rules that bind every fix** (from the fork plan, `ZTronDataModel/SQLITE_SWIFT_FORK_PLAN.md` section 1):

1. Nothing public that exists upstream at `fa0763a` may change signature or behaviour, except that a call which today traps, produces SQL that SQLite rejects, or returns a wrong result may be made correct. Every section states exactly which inputs change.
2. Upstream tests stay untouched. Fork-added tests may be edited. Check with the gate in section 6 (G4).
3. No change to `Package.swift`. Swift 6 mode, `Sendable` kept.
4. Both traits must pass: default (system SQLite) and `--traits SQLiteSwiftCSQLite`.

**Usage safeguards.** These exist because the audit that produced the report ran out of budget.

- Work in one session, in this checkout, in the order of section 4. Do not start subagents or worktrees. The fixes share six files, so parallel lanes would mostly produce merge conflicts.
- Run only the filtered test command a work package names. Run the full suite only at the four checkpoints (C1–C4). Run the embedded-SQLite build, coverage and the API diff once each, at the end.
- Do not re-read VERIFICATION_REPORT.md or the proofs in full. Line numbers below are for `d5b4f3c`; after earlier edits, locate code by the quoted text.
- If a work package's "done when" fails twice, stop and report what you saw. Do not weaken a proof to make it pass. The only proof edits allowed are the three named below (F09, F16, F17).
- Do not commit unless the user asks. If asked, commit one finding (or one group) at a time.

**Baseline to confirm before starting (2 min):** `swift test 2>&1 | tail -3` prints `Executed 869 tests, with 12 tests skipped and 90 failures (16 unexpected)`, and every failure is in a class named `F<NN>Tests`.

**Test conventions.** New tests go in `Tests/SQLiteTests/Verification/F<NN>RegressionTests.swift`, class `F<NN>RegressionTests: SQLiteTestCase`, with `import XCTest` and `@testable import SQLite` as the proofs have. A test body that traps before the fix must run in a child process, as the proofs do:

```swift
func test_x() { ChildProcessProof.assertNoCrash("F03RegressionTests", "test_x_childProcess") }
func test_x_childProcess() throws {
    try XCTSkipUnless(ChildProcessProof.isChild)
    // assertions; the parent fails if the child crashes or any assertion fails
}
```

Filter for one finding: `swift test --filter 'F03(Regression)?Tests'`.

## 3. Decisions taken in this design

These are choices the report left open. Each has a default so the work is not blocked; the owner can overrule any of them before the section is implemented.

| # | Finding | Decision | Consequence |
|---|---|---|---|
| D1 | F21 | Generated names of indexes on expressions **with bound values** get a 16-digit digest suffix. Indexes on plain columns keep their names. | An index created by an older build on such an expression keeps its old name; `dropIndex(expr)` no longer finds it. Old name = new name without the last 17 characters; drop it with `dropIndex(named:)`. |
| D2 | F05 | A read whose bound values match no selected column falls back to the only column with the same template; with two or more such columns it throws `ambiguousColumn`. | Code that today reads "some column with this template" keeps working when there is one; it gets an error instead of an arbitrary column when there are several. |
| D3 | F06 | `printf`/`format` keep `Expression<String>` and render `ifnull(printf(…), '')`. | Their SQL text changes; 17 fork pins and 2 doc lines change with it. |
| D4 | F09 | `dropTrigger` gains `temporary: Bool = false`. | The proof needs the two-word edit the report names. |
| D5 | F11 | A negative frame offset is rendered as `-1 negative_frame_offset PRECEDING`, which SQLite rejects when it prepares the statement. | The promise in the doc comment is kept. The prover's variant is not used: it also rejected the legal frame `1 PRECEDING AND 2 PRECEDING`. |
| D6 | F16, F26 | Both edit upstream files (`Tests/SPM/Package.swift`, `project.pbxproj`). The plan allows only the Makefile as a tooling change. | Left for last and independent of everything else, so they can be dropped without touching other fixes. |
| D7 | F17 | A NUL in a `RAISE` message works from SQLite 3.47.0 only (older versions take only a string literal there). | The RAISE half of the proof gets a version gate. |
| D8 | all | The proofs stay as SwiftPM-only tests and are not registered in `SQLite.xcodeproj`. | F15, F16, F25 and F28 start processes and are macOS-only anyway. |

## 4. Order of work

Sequential. "Files" are the only files a group edits besides its own test file.

| Stage | Group | Findings | Files | Depends on |
|---|---|---|---|---|
| 1 | Literals and inlining | F01, F10, F17, F03 | Helpers.swift, Expression.swift | none |
| | **C1** full suite | | | |
| 2 | Lookup and naming | F05, F21, F12, F08, F19 | Query.swift, Schema.swift, Schema+Dynamic.swift, Connection.swift, Trigger.swift | F21 after stage 1 |
| | **C2** full suite | | | |
| 3 | Window functions | F02+F27+F04 (one group), F11 | WindowFunctions.swift, WindowFunctionsTests.swift | none |
| 4 | Typed results | F22+F06 (one group), F14, F09, F28 | Helpers.swift, CoreFunctions.swift, RowValue.swift, Trigger.swift, fork tests | none |
| | **C3** full suite | | | |
| 5 | Documentation | F18, F24, F29, F07, F13, plus the doc lines of F02, F06, F09, F11, F17, F21, F27 | Trigger.swift, Statement.swift, WindowFunctions.swift (comments), Index.md, CHANGELOG.md | stages 1–4 |
| 6 | Tooling | F25, F15, F16, F26 | Makefile, Tests/SPM/Package.swift, project.pbxproj | none |
| | **C4** final gates (section 6) | | | |

Checkpoint command: `swift test 2>&1 | grep -E "error:|Executed" | cut -c1-200 | tail -40`. Expected at each checkpoint: failures only in `F<NN>Tests` classes whose finding is in a later stage.

---

## 5. The fixes

Every work package (WP) is one edit plus one filtered test run and should take five minutes or less. "Red" means the named test fails for the stated reason; "green" means zero failures.

### F01. `quote` misses a mark that shares a grapheme cluster [P]

**Root cause.** `String.quote` ([Helpers.swift:58](Sources/SQLite/Helpers.swift#L58)) loops over `Character`s. A quote mark joined to a neighbour (`U+0600` + `'`, `'` + `U+0301`) is one `Character` that is not equal to the mark, so it is not doubled.

**Fix.** Loop over Unicode scalars.

```swift
func quote(_ mark: Character = "\"") -> String {
    var quoted = ""
    quoted.append(mark)
    for scalar in unicodeScalars {
        quoted.unicodeScalars.append(scalar)
        if Character(scalar) == mark {
            quoted.unicodeScalars.append(scalar)
        }
    }
    quoted.append(mark)
    return quoted
}
```

**Why it adds no defect.**
- SQLite reads bytes. `'` (0x27) and `"` (0x22) are ASCII and never occur inside a multi-byte UTF-8 sequence, so "double every mark scalar" is the same as "double every mark byte", which is SQLite's rule.
- The output differs from today's only for input where a mark scalar sits inside a multi-scalar cluster. For all other input, the clusters equal to the mark are exactly the mark scalars, so the same positions are doubled and all other scalars are copied in order. Swift does not normalize stored scalars, so the bytes are unchanged.
- For the input that does differ, today's output is the defect.

**Tests.**
- Fails before, passes after: `F01Tests` (3 tests, 6 failures today).
- New `F01RegressionTests`. Compare UTF-8 bytes, because `==` on `String` is canonical equivalence.

```swift
private func bytes(_ string: String) -> [UInt8] { Array(string.utf8) }

func test_quote_doublesAMarkInsideAGraphemeCluster() {          // red before
    XCTAssertEqual(bytes("'\u{0600}'''"), bytes("\u{0600}'".quote("'")))
    XCTAssertEqual(bytes("'l''\u{0301}x'"), bytes("l'\u{0301}x".quote("'")))
    XCTAssertEqual(bytes("\"\u{0600}\"\"\""), bytes("\u{0600}\"".quote()))
}
func test_quote_isUnchangedForOrdinaryText() {                   // green before and after
    XCTAssertEqual(bytes("\"a\"\"b\""), bytes("a\"b".quote()))
    XCTAssertEqual(bytes("'it''s'"), bytes("it's".quote("'")))
    XCTAssertEqual(bytes("''"), bytes("".quote("'")))
    let clusters = "👨‍👩‍👧 e\u{301} 🇮🇹"
    XCTAssertEqual(bytes("'" + clusters + "'"), bytes(clusters.quote("'")))
}
```

**Work packages.**
- **F01.1** Add `F01RegressionTests.swift`. Run `swift test --filter F01RegressionTests`. Done when the first test is red (3 failures) and the second green.
- **F01.2** Replace the body of `quote`. Run `swift test --filter 'F01(Regression)?Tests'`. Done when green (5 tests).

### F10. `transcode` writes infinity and NaN as bare words [P]

**Root cause.** `transcode` ([Helpers.swift:111](Sources/SQLite/Helpers.swift#L111)) falls through to `"\(binding)"`, which gives `inf`, `-inf`, `nan`. SQLite reads those as column names.

**Fix.** Two cases before the fall-through:

```swift
case let double as Double where double.isNaN:
    // sqlite3_bind_double stores a NaN as NULL
    return "NULL"
case let double as Double where double.isInfinite:
    // a real literal that overflows is read as an infinity; SQLite's quote() writes it the same way
    return double < 0 ? "-9e999" : "9e999"
```

**Why it adds no defect.**
- Only three values change: `+inf`, `-inf`, NaN. Every finite `Double`, and every other binding type, takes the same branch as today.
- The new text means what the bound value means. Checked today: `SELECT typeof(9e999), 9e999, -9e999` gives `real|Inf|-Inf`. A bound NaN is stored as NULL (SQLite documents this for `sqlite3_bind_double`).
- `-9e999` appears in the same positions where `-5.0` appears today (templates put a space or a parenthesis before every `?`), so no new token problem such as `--` arises.

**Tests.**
- Fails before, passes after: `F10Tests` (3 tests, 6 failures today).
- New `F10RegressionTests`:

```swift
func test_transcode_writesNonFiniteDoublesAsLiterals() {         // red before
    XCTAssertEqual("9e999", transcode(Double.infinity))
    XCTAssertEqual("-9e999", transcode(-Double.infinity))
    XCTAssertEqual("NULL", transcode(Double.nan))
}
func test_transcode_isUnchangedForOtherValues() {                // green before and after
    XCTAssertEqual("1.5", transcode(1.5 as Double))
    XCTAssertEqual("-0.25", transcode(-0.25 as Double))
    XCTAssertEqual("3", transcode(Int64(3)))
    XCTAssertEqual("'it''s'", transcode("it's"))
    XCTAssertEqual("NULL", transcode(nil))
}
func test_inlinedInfinity_equalsTheBoundValue() throws {         // red before ("no such column: inf")
    let inlined = SQLite.Expression<Double>(value: .infinity).asSQL()
    XCTAssertEqual(1, try db.scalar("SELECT \(inlined) = ?", Double.infinity) as? Int64)
}
```

**Work packages.**
- **F10.1** Add the test file. Run its filter. Done when tests 1 and 3 are red, test 2 green.
- **F10.2** Add the two cases. Run `swift test --filter 'F10(Regression)?Tests'`. Done when green.

### F17. A NUL in a String cuts the statement [P, with the scan moved to scalars: D]

**Root cause.** `transcode` leaves the NUL inside the quoted literal; `sqlite3_prepare_v2(…, -1, …)` stops reading there.

**Fix.** A case before the plain `String` case:

```swift
case let string as String where string.unicodeScalars.contains("\u{0}"):
    // SQLite reads SQL text up to a NUL, so each NUL is written as char(0) between quoted pieces.
    // https://www.sqlite.org/nulinstr.html
    let pieces = string.unicodeScalars.split(separator: "\u{0}", omittingEmptySubsequences: false)
        .map { String(String.UnicodeScalarView($0)).quote("'") }
    return "(\(pieces.joined(separator: " || char(0) || ")))"
```

The prover used `string.contains("\0")` and `string.split`, which work on `Character`s. That happens to be right for NUL (a control character is always its own cluster), but this design takes every SQL-lexical decision on scalars so that there is one rule to reason about.

**Why it adds no defect.**
- Only strings that contain U+0000 change. Today every statement inlining such a string fails to prepare, so no working call changes.
- The parentheses make the concatenation one operand wherever a literal stood. It is a constant expression, so `DEFAULT (…)`, `CHECK` and index expressions accept it.
- The output holds no raw NUL, and `asSQL` does not rescan what `transcode` returns, so F03's scanner is not affected.
- **Limit (D7).** `RAISE(ABORT, <expression>)` needs SQLite 3.47.0. On older versions the statement still fails to prepare, as it does today, with a different message. Checked today on 3.54.0: `RAISE(ABORT, ('a' || char(0) || 'b'))` is accepted.

**Tests.**
- Fails before, passes after: `F17Tests` (2 tests, 2 failures today). **Allowed proof edit:** first line of `test_F17_raise_withNULInMessage_createsTriggerThatAbortsTheInsert` becomes `try XCTSkipUnless(db.sqliteVersion >= SQLiteVersion(major: 3, minor: 47), "RAISE takes an expression from SQLite 3.47.0")`.
- New `F17RegressionTests`:

```swift
func test_transcode_writesNULAsChar0() {                         // red before
    XCTAssertEqual("('a' || char(0) || 'b')", transcode("a\u{0}b"))
    XCTAssertEqual("('' || char(0) || '')", transcode("\u{0}"))
    XCTAssertEqual("('it''s' || char(0) || '')", transcode("it's\u{0}"))
}
func test_inlinedStringWithNUL_hasTheBytesOfTheString() throws { // red before ("unrecognized token")
    for value in ["a\u{0}b", "\u{0}", "\u{0}\u{0}x", "it's\u{0}"] {
        let hex = try db.scalar("SELECT hex(\(transcode(value)))") as? String
        XCTAssertEqual(value.utf8.map { String(format: "%02X", $0) }.joined(), hex, "\(value.debugDescription)")
    }
}
```

**Work packages.**
- **F17.1** Add the test file; apply the proof's version gate. Run `swift test --filter F17RegressionTests`. Done when both tests are red.
- **F17.2** Add the case to `transcode` (after F01.2 and F10.2, same function). Run `swift test --filter 'F(01|10|17)(Regression)?Tests'`. Done when green.

### F03. `asSQL` treats a quoted `?` as a placeholder [D: the prover's scanner, moved to scalars and made comment-aware]

**Root cause.** `asSQL` ([Expression.swift:79](Sources/SQLite/Typed/Expression.swift#L79)) substitutes a binding for every `?` character, including those inside quoted names and literals, and aborts when the bindings run out.

**Gap in the prover's fix.** Its scanner loops over `Character`s. After F01, a name such as `"\u{301}why?"` renders correctly, but its opening quote and the combining mark form one cluster, so the scanner does not see the quote: it treats the `?` as a placeholder and aborts as before. It also treats an apostrophe inside an SQL comment as the start of a literal, which would leave later placeholders unsubstituted where today they are substituted.

**Fix.** Replace the body of `asSQL` with a scanner that follows SQLite's tokenizer: a `?` is a parameter unless it is inside `'…'`, `"…"`, `` `…` ``, `[…]`, `-- …` or `/* … */`.

```swift
// naïve compiler for statements that can’t be bound, e.g., CREATE TABLE
func asSQL() -> String {
    let expressed = expression
    let scalars = Array(expressed.template.unicodeScalars)
    var sql = String.UnicodeScalarView()
    var binding = 0
    var position = 0

    // Copies scalars up to and including the first one for which `isEnd` holds.
    func copy(through isEnd: (Int) -> Bool) {
        while position < scalars.count {
            sql.append(scalars[position])
            position += 1
            if isEnd(position - 1) { return }
        }
    }

    // A "?" is a parameter only as a token of its own: not inside a quoted name, a string
    // literal or a comment. https://www.sqlite.org/lang_expr.html#varparam
    while position < scalars.count {
        let scalar = scalars[position]
        let next = position + 1 < scalars.count ? scalars[position + 1] : nil
        switch scalar {
        case "'", "\"", "`", "[":
            // A doubled quote closes the text and opens it again, which needs no special case.
            let closing: Unicode.Scalar = scalar == "[" ? "]" : scalar
            sql.append(scalar)
            position += 1
            copy { scalars[$0] == closing }
        case "-" where next == "-":
            copy { scalars[$0] == "\n" }
        case "/" where next == "*":
            // `start` keeps "/*/" from ending the comment it has just opened.
            let start = position + 2
            sql.append(contentsOf: [scalar, "*"])
            position = start
            copy { $0 > start && scalars[$0] == "/" && scalars[$0 - 1] == "*" }
        case "?":
            precondition(binding < expressed.bindings.count, "not enough bindings for expression")
            sql.append(contentsOf: transcode(expressed.bindings[binding]).unicodeScalars)
            binding += 1
            position += 1
        default:
            sql.append(scalar)
            position += 1
        }
    }
    return String(sql)
}
```

**Why it adds no defect.**
- Let Q be the `?` positions that SQLite's tokenizer reads as parameters. The bound path (`prepare` + `bind`) consumes one binding per position in Q, and that is the invariant every builder keeps (`bindings.count == |Q|`). The new `asSQL` substitutes exactly Q, so it consumes the same number of bindings as the bound path for every template. The old one substituted all `?`, which is more than Q exactly in the failing cases.
- For a template in which every `?` is in Q (no `?` inside quotes or comments, which is every template the existing suite pins), the same positions are substituted with the same `transcode` text and all other scalars are copied in order: the output is identical.
- A template with unbalanced quotes is invalid SQL before and after.
- `?NNN` is handled as today (the `?` is replaced, the digits stay); not in scope.
- Cost goes from quadratic string building to one linear pass.

**Tests.**
- Fails before, passes after: `F03Tests` (2 parent tests, both red today).
- New `F03RegressionTests` (child process, because the body aborts before the fix):

```swift
func test_asSQL_followsSQLiteTokens() {
    ChildProcessProof.assertNoCrash("F03RegressionTests", "test_asSQL_followsSQLiteTokens_childProcess")
}
func test_asSQL_followsSQLiteTokens_childProcess() throws {       // red before (child aborts)
    try XCTSkipUnless(ChildProcessProof.isChild)
    // the opening quote and U+0301 are one grapheme cluster; needs the scalar scan
    let odd = SQLite.Expression<Int>("\u{301}why?")
    XCTAssertEqual("(\"\u{301}why?\" = 1)", (odd == 1).asSQL())
    let quoted = SQLite.Expression<Bool>("[a?] = ? AND `b?` = ? AND 'it''s?' = ?", [1, 2, "x"])
    XCTAssertEqual("[a?] = 1 AND `b?` = 2 AND 'it''s?' = 'x'", quoted.asSQL())
    let commented = SQLite.Expression<Bool>("-- isn't ?\n\"a\" = ? /* why? it's */ AND \"b\" = ? /*/ ? */", [1, 2])
    XCTAssertEqual("-- isn't ?\n\"a\" = 1 /* why? it's */ AND \"b\" = 2 /*/ ? */", commented.asSQL())
}
func test_asSQL_agreesWithSQLiteOnTheNumberOfParameters() throws { // green after; pins the invariant
    let templates = ["SELECT \"why?\", '?', ?", "SELECT [a?], `b?`, ? -- ?\n, ?", "SELECT ? /* ? */, 'x''?'"]
    for template in templates {
        let count = try db.prepare(template).parameterCount
        let inlined = SQLite.Expression<Void>(template, Array(repeating: 7, count: count)).asSQL()
        XCTAssertEqual(0, try db.prepare(inlined).parameterCount, inlined)
    }
}
```

The second test runs `asSQL` in the parent; before the fix it aborts the test process, so add it only in F03.2.

**Work packages.**
- **F03.1** Add the test file with the first test pair only. Run `swift test --filter F03RegressionTests`. Done when the parent test is red with "not enough bindings for expression".
- **F03.2** Replace `asSQL`; add the second test. Run `swift test --filter 'F03(Regression)?Tests'`. Done when green.
- **C1** Full suite. `asSQL` renders every pinned SQL string in the repository, so this run is the proof that plain templates are unchanged. Done when the only failing classes are F02, F04–F09, F11–F16, F18, F19, F21, F22, F24–F29.

### F05. `Row` keys columns by template only [D: the prover's key, plus a fallback and readable errors]

**Root cause.** `columnNamesForQuery` ([Query.swift:1087](Sources/SQLite/Typed/Query.swift#L1087)) and `Row.get` ([Query.swift:1209](Sources/SQLite/Typed/Query.swift#L1209)) use `template` as the key. Bound values are not part of it, so two selected expressions that differ only in values share one entry and the later one wins.

**Fix.** Three edits in Query.swift.

1. A key that includes the bound values, and a readable form of it for error messages:

```swift
extension ExpressionType {
    /// The key under which `Row` finds a selected column: the template and, when the expression
    /// binds values, those values, so that expressions that differ only in values get their own key.
    var columnKey: String {
        bindings.isEmpty ? template : ([template] + bindings.map(transcode)).joined(separator: Row.keySeparator)
    }
}

extension Row {
    /// Templates and inlined values hold no NUL (F17), so it cannot be mistaken for part of either.
    static let keySeparator = "\u{0}"

    /// A key as an error message shows it: the template, then the bound values in a comment.
    static func displayName(_ key: String) -> String {
        let parts = key.components(separatedBy: keySeparator)
        return parts.count == 1 ? key : "\(parts[0]) /* \(parts.dropFirst().joined(separator: ", ")) */"
    }
}
```

2. In `columnNamesForQuery`: `columnNames[each.expression.columnKey] = idx`.

3. In `Row.get(_: Expression<V?>)`, before the existing `guard let idx = columnNames[column.template]` block:

```swift
if let idx = columnNames[column.columnKey] {
    return try valueAtIndex(idx)
}
if !column.bindings.isEmpty {
    // No selected column binds exactly these values. A single column with this template is
    // still the one meant (its values may have been built anew); several are ambiguous.
    let sameTemplate = columnNames.filter { $0.key.hasPrefix(column.template + Row.keySeparator) }
    if sameTemplate.count > 1 {
        throw QueryError.ambiguousColumn(name: column.template, similar: sameTemplate.keys.map(Row.displayName).sorted())
    }
    if let only = sameTemplate.first {
        return try valueAtIndex(only.value)
    }
}
```

Keep the existing block after it unchanged, except that `noSuchColumn` gets `columns: columnNames.keys.map(Row.displayName).sorted()`.

**Why the fallback (D2).** Without it, a read with values that match no column would change from "returns the column" to "throws" even when only one column has that template. An expression rebuilt with a fresh `Date()` binding is a realistic case. The fallback keeps that working.

**Why it adds no defect.**
- An expression without bindings has `columnKey == template`. Every insert and lookup for it is the same as today, and `displayName` returns the key unchanged, so error messages for such columns are byte-identical. This covers plain columns, `*` expansion, namespaced lookups and `hasValue(for:)`.
- With bindings, the map is injective on (template, inlined values), and `idx` counts the selected columns in order, so an exact read returns its own column.
- The only behaviour that differs from today: (a) reads that today return another expression's column now return their own (the finding); (b) a read that matches no column exactly while two or more share its template now throws `ambiguousColumn` instead of returning the last such column.
- The four sites that index `columnNames` are lines 1066, 1087, 1184 and 1209; 1066 and 1184 use quoted column names and are not touched.

**Tests.**
- Fails before, passes after: `F05Tests` (3 tests, 4 failures today).
- New `F05RegressionTests` (use `createUsersTable()` and `insertUser` as F05Tests does):

```swift
private let age = SQLite.Expression<Int?>("age")

func test_readWithOtherValues_whenOneColumnHasTheTemplate_readsThatColumn() throws { // green before and after
    try insertUser("alice", age: 10)
    let row = try XCTUnwrap(try db.pluck(users.select(caseWhen(age < 13, then: 1).else(0).sum)))
    XCTAssertEqual(1, try row.get(caseWhen(age < 99, then: 1).else(0).sum))
}
func test_readWithOtherValues_whenSeveralColumnsHaveTheTemplate_isAmbiguous() throws { // red before
    try insertUser("alice", age: 10)
    let children = caseWhen(age < 13, then: 1).else(0).sum
    let minors = caseWhen(age < 18, then: 1).else(0).sum
    let row = try XCTUnwrap(try db.pluck(users.select(children, minors)))
    XCTAssertThrowsError(try row.get(caseWhen(age < 99, then: 1).else(0).sum)) { error in
        guard case QueryError.ambiguousColumn = error else { return XCTFail("threw \(error)") }
    }
}
func test_noSuchColumn_namesColumnsWithoutControlCharacters() throws {               // green after
    try insertUser("alice", age: 10)
    let row = try XCTUnwrap(try db.pluck(users.select(caseWhen(age < 13, then: 1).else(0).sum)))
    XCTAssertThrowsError(try row.get(SQLite.Expression<Int>("missing"))) { error in
        XCTAssertFalse("\(error)".unicodeScalars.contains("\u{0}"), "\(error)")
    }
}
```

**Work packages.**
- **F05.1** Add the test file without the third test. Run its filter. Done when test 2 is red and test 1 green.
- **F05.2** Add `columnKey`, `keySeparator`, `displayName`; change line 1087. Run `swift test --filter F05Tests`. Expect it still red: reads still use the template.
- **F05.3** Change `Row.get`; add the third test. Run `swift test --filter 'F05(Regression)?Tests|QueryIntegrationTests|RowTests'`. Done when green.

### F21. Generated index names ignore bound values [D: digest suffix instead of the prover's inlined name]

**Root cause.** `indexName` ([Schema.swift:164](Sources/SQLite/Typed/Schema.swift#L164)) builds the name from templates, in which every bound value is `?`.

**Gap in the prover's fix.** Building the name from `asSQL()` separates `score > 1` from `score > 5`, but the name is then lowercased and every non-alphanumeric character becomes `_`. Values that differ only in case or punctuation (`'A'`/`'a'`, `'a b'`/`'a_b'`) still share one name, which is the same defect for a subset of inputs.

**Fix.** Keep the template-based name and, only when an indexed expression binds values, append a digest of the inlined SQL.

```swift
fileprivate func indexName(_ columns: [Expressible]) -> Expressible {
    let string = (["index", clauses.from.name, "on"] + columns.map { $0.expression.template }).joined(separator: " ").lowercased()

    var index = string.reduce("") { /* unchanged */ }

    // Expressions that differ only in bound values share a template, so the name also carries a
    // digest of the values. Columns bind nothing and keep the names they always had.
    if columns.contains(where: { !$0.expression.bindings.isEmpty }) {
        index += "_" + fnv1a(columns.map { $0.asSQL() }.joined(separator: ", "))
    }

    return database(namespace: index)
}
```

In Helpers.swift:

```swift
/// FNV-1a, 64 bit, as 16 hexadecimal digits: the same in every process and on every platform,
/// which `Hasher` is not.
func fnv1a(_ text: String) -> String {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in text.utf8 {
        hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
    }
    let digits = String(hash, radix: 16)
    return String(repeating: "0", count: 16 - digits.count) + digits
}
```

**Why it adds no defect.**
- An index on plain columns has no bindings, so the branch is not taken and its name is byte-identical to today's. That is the documented use and what every upstream test pins.
- With bindings, two expressions get the same name only if their inlined SQL is identical (same expression, so the same index is meant) or on a 64-bit digest collision.
- `createIndex` and `dropIndex` both call `indexName`, so they stay consistent with each other.
- The digest depends on `transcode`. F10 and F17 change `transcode` only for values that could not be indexed before, so doing F21 after stage 1 fixes the names for good. The pinned-name test below catches any later change.
- Known cost (D1): an index created by an older build on an expression with bound values keeps its old name. Old name = new name minus the last 17 characters.

**Tests.**
- Fails before, passes after: `F21Tests` (3 tests, 4 failures today; it checks behaviour, not names).
- New `F21RegressionTests`:

```swift
func test_fnv1a_knownAnswers() {
    XCTAssertEqual("cbf29ce484222325", fnv1a(""))
    XCTAssertEqual("af63dc4c8601ec8c", fnv1a("a"))
    XCTAssertEqual("85944171f73967e8", fnv1a("foobar"))
}
func test_indexName_onColumns_isUnchanged() {                     // green before and after
    let players = Table("players"), score = SQLite.Expression<Int>("score")
    XCTAssertEqual("CREATE INDEX \"index_players_on_score\" ON \"players\" (\"score\")", players.createIndex(score))
}
func test_indexName_onBoundExpression_isPinned() {                // red before
    let players = Table("players"), score = SQLite.Expression<Int>("score")
    XCTAssertEqual(
        "CREATE INDEX \"index_players_on_case_when__score______then___else___end_617a619edc402d71\" "
            + "ON \"players\" (CASE WHEN (\"score\" > 1) THEN 1 ELSE 0 END)",
        players.createIndex(caseWhen(score > 1, then: 1).else(0)))
    XCTAssertTrue(players.dropIndex(caseWhen(score > 5, then: 1).else(0)).hasSuffix("_d8643706207f22d5\""))
}
func test_createIndex_onValuesThatDifferOnlyInCase_createsBoth() throws { // red before, and red with a name built from asSQL alone
    let players = Table("players"), name = SQLite.Expression<String>("name")
    try db.run(players.create { $0.column(name) })
    try db.run(players.createIndex(caseWhen(name == "A", then: 1).else(0)))
    try db.run(players.createIndex(caseWhen(name == "a", then: 1).else(0)))
    XCTAssertEqual(2, try db.scalar("SELECT count(*) FROM sqlite_master WHERE type = 'index'") as? Int64)
}
```

The two digests were computed while writing this file from `CASE WHEN ("score" > 1) THEN 1 ELSE 0 END` and the same text with `5`. If the pinned name differs after the fix, print `caseWhen(score > 1, then: 1).else(0).asSQL()` first: a different inlined text, not a wrong digest function, is the likely cause.

**Work packages.**
- **F21.1** Add the test file without the `fnv1a` test. Run its filter. Done when tests 3 and 4 are red and test 2 green.
- **F21.2** Add `fnv1a` and its test. Run `swift test --filter F21RegressionTests/test_fnv1a_knownAnswers`. Done when green.
- **F21.3** Change `indexName`. Run `swift test --filter 'F21(Regression)?Tests|SchemaTests'`. Done when green.

### F12. A column-level `check:` is written without parentheses [P, plus one hardening step: D]

**Root cause.** `definition()` ([Schema.swift:629](Sources/SQLite/Typed/Schema.swift#L629)) writes `CHECK` followed by the bare expression. SQLite's grammar is `CHECK ( expr )`.

**Fix.**
1. In Schema+Dynamic.swift, remove `private` from `func parenthesized(_:)` (line 442).
2. In `definition()`: `check.map { " ".join([Expression<Void>(literal: "CHECK"), parenthesized($0)]) }`.
3. Hardening: `isParenthesized` (Schema+Dynamic.swift:451) loops over `Character`s and so has F01's blind spot. Now that every column check depends on it, make it loop over scalars: replace `count` with `unicodeScalars.count`, `enumerated()` with `unicodeScalars.enumerated()`, and type `closingQuote` as `Unicode.Scalar?`.

**Why it adds no defect.**
- `parenthesized` adds parentheses only when `isParenthesized` is false. A check that is already one parenthesized group, which is what every upstream operator produces and what every pinned test has (no test pins `CHECK` followed by anything but `(`; checked with `grep -rn 'CHECK [^(]' Tests/SQLiteTests`), renders as today.
- A check that is not one group is invalid SQL today (SQLite rejects `CHECK` without parentheses), so no working statement changes.
- If `isParenthesized` errs towards "false", the result is one extra pair of parentheses, which is valid. Step 3 removes the one way it could err towards "true".

**Tests.**
- Fails before, passes after: `F12Tests` (3 tests, 3 failures today).
- New `F12RegressionTests`:

```swift
func test_columnCheck_thatIsOneGroup_isNotWrappedAgain() {        // green before and after
    let x = SQLite.Expression<Int>("x")
    XCTAssertEqual("CREATE TABLE \"t\" (\"x\" INTEGER NOT NULL CHECK (\"x\" > 0))",
                   Table("t").create { $0.column(x, check: x > 0) })
}
func test_columnCheck_withQuotesJoinedToCombiningMarks_isWrapped() { // red before; red without step 3
    let x = SQLite.Expression<Int>("x")
    let check = SQLite.Expression<Bool>(literal: "(\"\u{301}a\") OR (\"\u{301}b\")")
    let sql = Table("t").create { $0.column(x, check: check) }
    XCTAssertTrue(sql.contains("CHECK ((\"\u{301}a\") OR (\"\u{301}b\"))"), sql)
}
```

**Work packages.**
- **F12.1** Add the test file. Run its filter. Done when test 2 is red and test 1 green.
- **F12.2** Steps 1 and 2. Run `swift test --filter 'F12Tests|SchemaTests|Schema_DynamicTests'`. Done when green. (If the dynamic schema test class has another name, find it with `grep -n '^final class\|^class' Tests/SQLiteTests/Typed/Schema+DynamicTests.swift`.)
- **F12.3** Step 3. Run `swift test --filter 'F12(Regression)?Tests'` and the dynamic schema tests again. Done when green.

### F08. `transaction` and `savepoint` hide the error behind their own ROLLBACK [P]

**Root cause.** The catch block ([Connection.swift:745](Sources/SQLite/Core/Connection.swift#L745)) always runs `ROLLBACK`. When SQLite has already rolled back (`RAISE(ROLLBACK)`, `ON CONFLICT ROLLBACK`, or an automatic rollback after SQLITE_FULL, IOERR, NOMEM, BUSY or INTERRUPT), that statement fails and its error replaces the real one.

**Fix.**

```swift
} catch {
    // SQLite may have rolled the transaction back already, as RAISE(ROLLBACK) and
    // ON CONFLICT ROLLBACK do; rolling back again would fail and replace `error`.
    if self.isInTransaction {
        try self.run(rollback)
        if let cleanup {
            try self.run(cleanup)
        }
    }
    throw error
}
```

**Why it adds no defect.** `isInTransaction` is `sqlite3_get_autocommit(handle) == 0` and re-enters `sync` safely (the helper already runs inside `sync`). Case by case:

| Situation in the catch block | Autocommit | Today | After |
|---|---|---|---|
| Ordinary error in the block, or a failed COMMIT (for example a deferred foreign key) | off | ROLLBACK, rethrow | the same |
| Ordinary error inside a nested savepoint | off | ROLLBACK TO + RELEASE, rethrow | the same |
| SQLite already rolled everything back | on | ROLLBACK fails; its error is thrown | the original error is thrown |
| The same, seen by the outer helper of a nested pair | on | the same wrong error | the original error is thrown |

A savepoint opened outside a transaction starts one, so "autocommit on" always means there is nothing left to roll back. Data is never left uncommitted or half-rolled-back: the branch that is skipped is only skipped when no transaction exists.

**Tests.**
- Fails before, passes after: `F08Tests` (2 tests, 4 failures today).
- New `F08RegressionTests`. Copy the fixture and the `Result.error` pattern from F08Tests.swift (a `LABEL` table with a `raise(.rollback, "no labels")` BEFORE INSERT trigger):

```swift
func test_raiseRollback_inSavepointInsideTransaction_rethrowsTheTriggerError() { // red before
    // db.transaction { try db.savepoint("inner") { insert } } must throw message "no labels", code 19
}
func test_ordinaryError_inTransaction_stillRollsBackAndRethrows() throws {       // green before and after
    struct Boom: Error {}
    try db.execute("CREATE TABLE plain (x INTEGER)")
    XCTAssertThrowsError(try db.transaction {
        try db.run("INSERT INTO plain VALUES (1)")
        throw Boom()
    }) { XCTAssertTrue($0 is Boom) }
    XCTAssertEqual(0, try db.scalar("SELECT count(*) FROM plain") as? Int64)
    XCTAssertFalse(db.isInTransaction)
}
func test_ordinaryError_inNestedSavepoint_keepsTheOuterTransactionOpen() throws { // green before and after
    struct Boom: Error {}
    try db.execute("CREATE TABLE plain (x INTEGER)")
    try db.transaction {
        try db.run("INSERT INTO plain VALUES (1)")
        XCTAssertThrowsError(try db.savepoint("inner") {
            try db.run("INSERT INTO plain VALUES (2)")
            throw Boom()
        })
        XCTAssertTrue(db.isInTransaction)
    }
    XCTAssertEqual(1, try db.scalar("SELECT count(*) FROM plain") as? Int64)
}
```

**Work packages.**
- **F08.1** Add the test file. Run its filter. Done when test 1 is red and tests 2 and 3 green.
- **F08.2** Change the catch block. Run `swift test --filter 'F08(Regression)?Tests|ConnectionTests'`. Done when green.

### F19. `Select<Bool>.condition` strips `SELECT ` from any select that starts with `SELECT EXISTS ` [P]

**Root cause.** `condition` ([Trigger.swift:163](Sources/SQLite/Typed/Trigger.swift#L163)) recognises the output of `QueryType.exists` by its prefix alone.

**Fix.**
1. Query.swift, `struct Select<T>`: add `/// Whether the select is the `exists` of a query, `SELECT EXISTS (…)`.` and `var isExists = false` (internal).
2. Query.swift, `QueryType.exists`: build the select into a `var`, set `isExists = true`, return it.
3. Trigger.swift: `guard isExists, template.hasPrefix("\(keyword)EXISTS ") else { return "".wrap(self) }`.

**Why it adds no defect.**
- `exists` is the only place in `Sources/` that writes `SELECT EXISTS` (checked with grep), so every select the library builds that way carries the flag and renders as today.
- A select that loses the flag (built by hand, or copied through `Select(expression)`) becomes `(SELECT EXISTS (…))`, a scalar subquery with the same value. So the worst case of a missing flag is two extra parentheses, never a different meaning.
- The stored property is internal with a default, so the public initializer and `Sendable` are unaffected.
- The fork's raw-select tests (TriggerTests.swift:131, 309, 331) use selects that do not start with `SELECT EXISTS`; their output is unchanged.

**Tests.**
- Fails before, passes after: `F19Tests` (2 tests, 4 failures today).
- New `F19RegressionTests`:

```swift
func test_condition_ofExists_isUnchanged() {                       // green before and after
    assertSQL("EXISTS (SELECT * FROM \"t\")", Table("t").exists.condition)
}
func test_condition_ofAHandWrittenExistsSelect_isASubquery() {      // red before (rule of the doc comment)
    assertSQL("(SELECT EXISTS (SELECT * FROM \"t\"))", Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\")", []).condition)
}
```

**Work packages.**
- **F19.1** Add the test file. Run its filter. Done when test 2 is red and test 1 green.
- **F19.2** The three edits. Run `swift test --filter 'F19(Regression)?Tests|TriggerTests'`. Done when green.
- **C2** Full suite. Done when the only failing classes are F02, F04, F06, F07, F09, F11, F13–F16, F18, F22, F24–F29.

### F02 + F27 + F04. The `WindowSpec` overloads of `lag`, `lead`, `firstValue`, `lastValue`, `value` [P each; the combination: D]

One group, because all three change the same five declarations ([WindowFunctions.swift:316–392](Sources/SQLite/Typed/WindowFunctions.swift#L316)).

**Root causes.**
- F02: the five `WindowSpec` overloads return `Expression<UnderlyingType>` although SQLite returns NULL at partition edges and over empty frames.
- F27: the `WindowSpec` overloads of `lag`/`lead` default the offset to 0, which is the current row.
- F04: the default value is pasted in untyped, so `default: 0` on a `Double` expression reaches SQLite as an INTEGER.

**Fix.** Upstream's `orderBy` overloads keep their signatures, their offset default of 0 and their exact SQL (ground rule 1). Only the fork's `WindowSpec` overloads change.

```swift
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
```

`orderBy` overloads build their window directly, with the body their call chain has today:

```swift
public func lag(offset: Int = 0, default: Expressible? = nil, _ orderBy: Expressible) -> Expression<UnderlyingType> {
    WindowFunction.lag.over(offsetArguments(self, offset, `default`), WindowSpec(orderBy: [orderBy]))
}
// lead: the same with WindowFunction.lead
public func firstValue(_ orderBy: Expressible) -> Expression<UnderlyingType> {
    WindowFunction.first_value.over([self], WindowSpec(orderBy: [orderBy]))
}
// lastValue: the same with last_value
public func value(_ index: Int, _ orderBy: Expressible) -> Expression<UnderlyingType> {
    WindowFunction.nth_value.over([self, Expression<Void>(literal: "\(index)")], WindowSpec(orderBy: [orderBy]))
}
```

`WindowSpec` overloads:

```swift
public func lag(offset: Int = 1, default: Expressible? = nil, _ spec: WindowSpec) -> Expression<UnderlyingType?> {
    WindowFunction.lag.over(offsetArguments(self, offset, `default`, typed: UnderlyingType.self), spec)
}
// lead: the same with WindowFunction.lead
public func firstValue(_ spec: WindowSpec) -> Expression<UnderlyingType?> { WindowFunction.first_value.over([self], spec) }
public func lastValue(_ spec: WindowSpec) -> Expression<UnderlyingType?> { WindowFunction.last_value.over([self], spec) }
public func value(_ index: Int, _ spec: WindowSpec) -> Expression<UnderlyingType?> {
    WindowFunction.nth_value.over([self, Expression<Void>(literal: "\(index)")], spec)
}
```

Doc comments of the two `lag`/`lead` spec overloads gain: the offset defaults to 1 (the previous or next row), unlike the `orderBy` overloads, which keep upstream's 0; the result is optional because SQLite returns NULL where the row does not exist and no default is given; a default of another type is cast to the value's type.

**Why a cast and not a typed `default:` parameter.** A parameter of type `UnderlyingType` would compete with upstream's `default: Expressible?` overload, which also accepts a `WindowSpec` as its last argument (`WindowSpec` is `Expressible`). For `default: 0` the compiler would have to pick between an `Int` literal with the upstream overload and a `Double` literal with the new one, and it prefers the default literal type. The cast does not depend on overload ranking.

**Why it adds no defect.**
- `orderBy` overloads: each new body is today's call chain with the delegation step inlined (same `offsetArguments`, same `WindowSpec(orderBy: [orderBy])`, same `WindowFunction.…over`). Their SQL, bindings and types are identical. Upstream pins at WindowFunctionsTests.swift:35–56 and the fork's pins at :66–82 confirm it without edits.
- `WindowSpec` overloads are fork API, so the type and default changes do not touch ground rule 1. Their SQL changes in two places only: no explicit offset now renders `1` instead of `0`, and a default that is not a `V`, `Expression<V>` or `Expression<V?>` is wrapped in `CAST`. A typed default renders as today (the fork's pins `lag("int", 1, 3)` stay).
- Callers of the spec overloads that read with `row[expr]` now get an optional instead of a trap. Code that assigned the result to an `Expression<T>` variable stops compiling, which is the intended signal. ZTronDataModel uses none of these functions (checked with grep in its `Sources/`).
- `CAST (0 AS REAL)` is `0.0`; the cast of a value that already has the type is the identity. A text default on a numeric expression becomes whatever SQLite's CAST gives (0 for non-numeric text) instead of a trap on read.

**Tests.**
- Fail before, pass after: `F02Tests` (6 failures today), `F04Tests` (3), `F27Tests` (4). All three compile against both the old and the new return types.
- Fork pins to edit: WindowFunctionsTests.swift:265 and :274 (`0` → `1`), and whatever stops compiling in the fork-added tests from line 250 on (the integration test near :376 reads `lag`, `lead`, `firstValue`, `lastValue`, `value` with non-optional expectations).
- New `F02RegressionTests` (pins of the rules above):

```swift
private let int = SQLite.Expression<Int>("int")
private let double = SQLite.Expression<Double>("double")
private let spec = WindowSpec(orderBy: [SQLite.Expression<Int>("int")])

func test_orderByOverloads_keepUpstreamSQLAndOffset() {            // green before and after
    assertSQL("lag(\"int\", 0) OVER (ORDER BY \"int\")", int.lag(int))
    assertSQL("lead(\"double\", 2, 0) OVER (ORDER BY \"int\")", double.lead(offset: 2, default: 0, int))
}
func test_specOverloads_defaultToTheNeighbouringRow() {            // red before
    assertSQL("lag(\"int\", 1) OVER (ORDER BY \"int\")", int.lag(spec))
    assertSQL("lead(\"int\", 1) OVER (ORDER BY \"int\")", int.lead(spec))
}
func test_specOverloads_castADefaultOfAnotherType() {              // red before
    assertSQL("lag(\"double\", 1, CAST (0 AS REAL)) OVER (ORDER BY \"int\")", double.lag(default: 0, spec))
    assertSQL("lag(\"double\", 1, 0.0) OVER (ORDER BY \"int\")", double.lag(default: 0.0, spec))
    assertSQL("lag(\"int\", 1, \"int\") OVER (ORDER BY \"int\")", int.lag(default: int, spec))
    assertSQL("lag(\"double\", 1, CAST (\"int\" AS REAL)) OVER (ORDER BY \"int\")", double.lag(default: int, spec))
}
```

**Work packages.**
- **W.1** Add `F02RegressionTests.swift`. Run its filter. Done when test 1 is green and tests 2 and 3 red.
- **W.2** Rewrite the five `orderBy` overloads as shown; change nothing else. Run `swift test --filter WindowFunctionsTests`. Done when green with no test edited: this is the proof that upstream output is unchanged.
- **W.3** (F02) Change the five return types to `Expression<UnderlyingType?>`. Fix compile errors in fork-added tests of WindowFunctionsTests.swift only (optional expectations). Run `swift test --filter 'WindowFunctionsTests|F02Tests'`. Done when green.
- **W.4** (F27) Offset default 1 in the two spec overloads; edit pins :265 and :274. Run `swift test --filter 'WindowFunctionsTests|F27Tests'`. Done when green.
- **W.5** (F04) Add the typed `offsetArguments` and use it in the two spec overloads. Run `swift test --filter 'WindowFunctionsTests|F0[24](Regression)?Tests|F27Tests'`. Done when green.
- **W.6** Doc comments of the spec overloads as described. No test run.

### F11. A negative frame offset passes `prepare` [D]

**Root cause.** `Bound.preceding(Int)` and `.following(Int)` render any integer. SQLite checks frame offsets only when the statement runs, so the error arrives in `step`, where the `for row in try db.prepare(…)` loop traps.

**Fix (D5).** Render a negative offset so that SQLite rejects the statement when it prepares it. In `Bound.clause`:

```swift
case .preceding(let offset):
    return "\(offset)\(Self.marker(offset)) PRECEDING"
// …
case .following(let offset):
    return "\(offset)\(Self.marker(offset)) FOLLOWING"

/// SQLite checks a frame offset only when the statement runs. A negative offset is followed by a
/// word that makes the frame a syntax error, so that it is reported when the statement is prepared.
private static func marker(_ offset: Int) -> String {
    offset < 0 ? " negative_frame_offset" : ""
}
```

Reword the last sentence of `WindowFrame`'s doc comment (lines 47–48): SQLite reports a frame it does not accept, such as `CURRENT ROW` to `1 PRECEDING`, when the statement is prepared; a negative offset is reported then too, as a syntax error near `negative_frame_offset`; a frame such as `1 PRECEDING` to `2 PRECEDING` is accepted and is empty.

**Why this and not the alternatives.**
- Checked today on 3.54.0: `ROWS BETWEEN -1 negative_frame_offset PRECEDING AND CURRENT ROW` and `RANGE BETWEEN CURRENT ROW AND -1 negative_frame_offset FOLLOWING` are parse errors. A word where the grammar requires `PRECEDING` or `FOLLOWING` cannot be valid in any SQLite version.
- A quoted pseudo-column as the offset does not work: `ROWS BETWEEN [negative frame offset -1] PRECEDING …` prepares without error (checked today).
- The prover replaced the whole frame by `CURRENT ROW AND 1 PRECEDING` and also did so for `1 PRECEDING AND 2 PRECEDING`. SQLite accepts that frame as empty (checked today), so the prover's variant would break a legal frame. Its replacement text also hides the offset the caller wrote.
- A `precondition` would turn a computed offset such as `windowSize - 1` into a crash; an error from `prepare` can be caught.

**Why it adds no defect.** For offsets of 0 or more the marker is empty and the clause is byte-identical. No test in the repository uses a negative offset (grep for `preceding(-` and `following(-` outside the proofs finds nothing). `WindowFrame` stays `Equatable` and `Sendable`; no stored data changes.

**Tests.**
- Fails before, passes after: `F11Tests` (3 failures today).
- New `F11RegressionTests`:

```swift
func test_nonNegativeOffsets_renderAsBefore() {                     // green before and after
    let position = SQLite.Expression<Int>("position"), size = SQLite.Expression<Int>("size")
    assertSQL("sum(\"size\") OVER (ORDER BY \"position\" ROWS BETWEEN 0 PRECEDING AND 2 FOLLOWING)",
              size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.preceding(0), .following(2)))))
}
func test_frameThatEndsBeforeItStarts_inOffsetsOnly_isAnEmptyFrame() throws { // green before and after
    try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER); INSERT INTO pictures VALUES (1, 10), (2, 20)")
    let position = SQLite.Expression<Int>("position"), size = SQLite.Expression<Int>("size")
    let sum = size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.preceding(1), .preceding(2))))
    XCTAssertEqual([nil, nil], try db.prepareRowIterator(Table("pictures").select(sum)).map { try $0.get(sum) })
}
func test_negativeOffset_namesItselfInTheError() throws {            // red before
    try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER)")
    let position = SQLite.Expression<Int>("position"), size = SQLite.Expression<Int>("size")
    let sum = size.sum.over(WindowSpec(orderBy: [position], frame: .range(.currentRow, .following(-3))))
    XCTAssertThrowsError(try db.prepare(Table("pictures").select(sum))) {
        XCTAssertTrue("\($0)".contains("negative_frame_offset"), "\($0)")
    }
}
```

The third test also covers the report's "on an empty table nothing is reported" case.

**Work packages.**
- **F11.1** Add the test file. Run its filter. Done when test 3 is red, tests 1 and 2 green.
- **F11.2** Change `clause`, add `marker`, reword the doc comment. Run `swift test --filter 'F11(Regression)?Tests|WindowFunctionsTests'`. Done when green.

### F22 + F06. Operands and result of `printf`/`format`; elements of `RowValue` [P each; `Select` as operand: D]

One group, because both change the same four function bodies ([CoreFunctions.swift:820–886](Sources/SQLite/Typed/CoreFunctions.swift#L820)).

**Root causes.**
- F22: a query passed as an argument or as a row-value element is written as a bare `SELECT`.
- F06: SQLite returns NULL when the formatted text is empty, but the functions are typed `Expression<String>`.

**Fix.**

Helpers.swift:

```swift
/// A statement that is a subquery when it is an operand of an expression.
protocol SubqueryConvertible {}

/// An expression as an operand of another one. A query there is a subquery, which SQLite
/// accepts only in parentheses (https://www.sqlite.org/lang_expr.html#subquery_expressions).
func operand(_ expressible: Expressible) -> Expressible {
    expressible is QueryType || expressible is SubqueryConvertible ? "".wrap(expressible) as Expression<Void> : expressible
}
```

Query.swift, next to `struct Select`: `extension Select: SubqueryConvertible {}`. The prover's helper wrapped `QueryType` only; `table.exists` is a `Select<Bool>`, not a `QueryType`, and would still be written bare.

RowValue.swift: `"".wrap(columns.map(operand))`.

CoreFunctions.swift, all four functions (`Function.format` in the two `format` functions):

```swift
nonNullFormatted(Function.printf.wrap([format] + args.map(operand)))

/// SQLite returns NULL, not '', when the formatted text is empty.
private func nonNullFormatted(_ call: Expression<String?>) -> Expression<String> {
    call ?? ""
}
```

**Why it adds no defect.**
- F22: an operand that is not a query or a `Select` is returned as it is, so every rendering without a query operand is byte-identical. A bare `SELECT` as an operand is a syntax error today, so no working statement changes.
- F06 (D3): `ifnull(x, '')` equals `x` whenever `x` is not NULL, so every non-empty result is unchanged; an empty result becomes `''` on every SQLite version (checked today: `quote(ifnull(printf('%s',''),''))` is `''`). The wrapped call is deterministic and usable wherever `printf` was (index expressions, generated columns, CHECK).
- What does change is the SQL text of every `printf`/`format` call. Affected: 17 pinned strings in `Tests/SQLiteTests/Core/CoreFunctionsTests.swift` (all fork-added), the doc comments of the four functions, and Index.md:2217. ZTronDataModel calls `printf` only inside raw SQL strings, so it is not affected.

**Tests.**
- Fail before, pass after: `F22Tests` (5 failures today), `F06Tests` (9 failures today, 3 with the embedded SQLite).
- New `F22RegressionTests` (model the reads on F22Tests.swift lines 40–63):

```swift
func test_existsAsAnOperand_isASubquery() throws {                  // red before ("near SELECT: syntax error")
    try db.execute("CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL); INSERT INTO pairs VALUES (1, 2)")
    let pairs = Table("pairs"), a = SQLite.Expression<Int>("a")
    XCTAssertEqual("1", try db.scalar(pairs.select(printf("%d", pairs.exists)).limit(1)))
    XCTAssertEqual(1, try db.scalar(pairs.filter(RowValue(a, pairs.exists) == RowValue(1, 1)).count))
}
func test_operandsThatAreNotQueries_renderAsBefore() {               // green before and after
    let a = SQLite.Expression<Int>("a")
    assertSQL("(\"a\", 1, 'x')", RowValue(a, 1, "x"))
}
```

**Work packages.**
- **P.1** Add `F22RegressionTests.swift`. Run its filter. Done when test 1 is red and test 2 green.
- **P.2** Add `SubqueryConvertible`, `operand`, the `Select` conformance; change `RowValue.expression`. Run `swift test --filter 'F22|RowValue'`. Done when the RowValue half of F22 is green (the printf half stays red).
- **P.3** Change the four function bodies; add `nonNullFormatted`. Run `swift test --filter 'F06Tests|F22(Regression)?Tests'`. Done when green.
- **P.4** In CoreFunctionsTests.swift, wrap each of the 17 expected `printf(…)`/`format(…)` strings as `ifnull(<old text>, '')`. Update the SQL shown in the four doc comments the same way. Run `swift test --filter CoreFunctionsTests`. Done when green.

### F14. Row-value comparisons are typed non-optional [P]

**Root cause.** `in(_: QueryType)`, `in(_: [RowValue])`, `== RowValue`, `== QueryType` ([RowValue.swift:56, 71, 99, 118](Sources/SQLite/Typed/RowValue.swift#L56)) return `Expression<Bool>`, but SQLite evaluates them with three-valued logic.

**Fix.** Return `Expression<Bool?>` from all four. No body changes. In `Tests/SQLiteTests/Typed/RowValueTests.swift` (fork-added), change the five `SQLite.Expression<Bool>` annotations to `SQLite.Expression<Bool?>` (lines 26, 36, 47, 54, 121).

**Why it adds no defect.** The SQL is unchanged. Upstream already provides `Expression<Bool?>` overloads for everything a condition is used for: `filter`, `&&`, `||`, `!`, `check:`, join conditions, and the fork provides them for `raiseWhen` and `caseWhen`. All four functions are fork API. ZTronDataModel does not use `RowValue` (grep). A caller that annotated the result as `Expression<Bool>` gets a compile error, which is the signal that a NULL was possible there.

**Tests.** Fails before, passes after: `F14Tests` (5 failures today). The updated RowValueTests are the regression pins for the SQL.

**Work package.**
- **F14.1** Four return types, five annotations. Run `swift test --filter 'F14Tests|RowValue'`. Done when green. If a doc example in Index.md or a `///` comment annotates one of these results as `Expression<Bool>` (`grep -n 'Expression<Bool> = RowValue' -r Documentation Sources`), note it for stage 5.

### F09. `dropTrigger` cannot name a temporary trigger [P]

**Root cause.** `dropTrigger` ([Trigger.swift:553](Sources/SQLite/Typed/Trigger.swift#L553)) qualifies the name with the table's database. A temporary trigger lives in `temp`, whatever the database of its table.

**Fix (D4).** Add `temporary: Bool = false` to `Table.dropTrigger` and `View.dropTrigger`, between `name` and `ifExists`, and pass it to the private helper:

```swift
func dropTrigger(_ name: String, _ temporary: Bool, _ ifExists: Bool) -> String {
    // A temporary trigger lives in `temp`, whatever the database of its table.
    let clauses: [Expressible?] = [
        Expression<Void>(literal: "DROP TRIGGER"),
        ifExists ? Expression<Void>(literal: "IF EXISTS") : nil,
        temporary ? ".".join([Expression<Void>("temp"), Expression<Void>(name)]) : database(namespace: name)
    ]
    return " ".join(clauses.compactMap { $0 }).asSQL()
}
```

Doc comments: document the parameter on both public functions, and say on the six `createTrigger` overloads that a temporary trigger is dropped with `dropTrigger(_:temporary: true)`. The full wording is in the prover's diff (`prove:F09`, field `fix_diff`).

**Why not without a parameter.** Whether a trigger is temporary cannot be known when the statement is built. Leaving the name unqualified would make SQLite search `temp`, then `main`, then attached databases, and could drop a trigger of the same name in another database.

**Why it adds no defect.** With `temporary: false`, the default, the function builds exactly today's clauses, so every existing call renders the same SQL. The parameter has a default and sits before `ifExists`, so `dropTrigger("x")` and `dropTrigger("x", ifExists: true)` compile unchanged. `dropTrigger` is fork API.

**Tests.**
- The proof `F09Tests` fails today at run time (4 failures). **Allowed proof edit**, after the API exists: line 37 `labels.dropTrigger("guard_labels", temporary: true, ifExists: true)` and line 63 `names.dropTrigger("insert_item_name", temporary: true)`.
- New `F09RegressionTests`:

```swift
func test_dropTrigger_withoutTemporary_rendersAsBefore() {           // green before and after
    XCTAssertEqual("DROP TRIGGER \"x\"", Table("t").dropTrigger("x"))
    XCTAssertEqual("DROP TRIGGER IF EXISTS \"main\".\"x\"", Table("t", database: "main").dropTrigger("x", ifExists: true))
}
```

After F09.2 add to the same class:

```swift
func test_dropTrigger_temporary_namesTheTempDatabase() {
    XCTAssertEqual("DROP TRIGGER \"temp\".\"x\"", Table("t", database: "aux").dropTrigger("x", temporary: true))
    XCTAssertEqual("DROP TRIGGER IF EXISTS \"temp\".\"x\"", View("v").dropTrigger("x", temporary: true, ifExists: true))
}
```

**Work packages.**
- **F09.1** Add the test file with the first test. Run `swift test --filter 'F09(Regression)?Tests'`. Done when F09Tests shows its 4 run-time failures (this is the "fails before" evidence) and the new test is green.
- **F09.2** Add the parameter and the helper change; apply the two proof edits; add the second test. Run `swift test --filter 'F09(Regression)?Tests|TriggerTests'`. Done when green.
- **F09.3** Doc comments. No test run.

### F28. `raiseWhen` returns `some TriggerStatement` [P]

**Root cause.** An opaque result type needs tvOS 13; the package declares tvOS 12 ([Trigger.swift:108, 125, 147](Sources/SQLite/Typed/Trigger.swift#L108)).

**Fix.** Return `Select<Void>` from the three overloads. That is the type the private `select(_:where:)` helper already returns.

**Why it adds no defect.** The bodies do not change, so the SQL does not. `Select<Void>` conforms to `TriggerStatement` (the opaque type was satisfied by it), so every use in a trigger body compiles as before. The functions are fork API. The concrete type is now part of the public signature; that is a commitment, not a behaviour change.

**Tests.** Fails before, passes after: `F28Tests` (1 failure today; macOS with the tvOS SDK; about 7 s). `TriggerTests` are the regression pins.

**Work package.**
- **F28.1** Three return types. Run `swift test --filter 'F28Tests|TriggerTests'`. Done when green.
- **C3** Full suite. Done when the only failing classes are F07, F13, F15, F16, F18, F24, F25, F26, F29.

### Stage 5. Documentation fixes

No code path changes in this stage, so nothing can regress at run time. Each proof reads the text from the file and accepts many wordings; the wordings below satisfy the proofs' rules as I read them in the test sources.

**F18** [P]. [Trigger.swift:46](Sources/SQLite/Typed/Trigger.swift#L46), doc of `case ignore`:

```swift
/// Skips the rest of the trigger, and the triggers still to run for the
/// current row, without an error. In a `BEFORE` trigger it also skips the
/// change of the current row; in an `AFTER` trigger the row has been
/// changed already, and the change is kept. No change is undone. It takes
/// no error message.
```

- **F18.1** Edit. Run `swift test --filter F18Tests`. Done when green.

**F24** [P]. `bind` is upstream code and stays as it is. [Statement.swift:65](Sources/SQLite/Core/Statement.swift#L65), doc of `parameterCount`:

```swift
/// `bind(_:)` with a non-empty list of values traps when the list has a
/// different length, so a caller that takes SQL and bindings from data it
/// does not control can compare the two first. An empty list neither traps
/// nor binds: the statement keeps the values bound before, and a parameter
/// that was never bound is NULL.
```

Index.md, the `Statement.parameterCount` item (line 2616): "`bind` with a non-empty list of values traps when the list has a different length, so compare the two first when SQL and bindings come from data. An empty list neither traps nor binds: the statement runs with the values bound before, NULL for any parameter that was never bound."

- **F24.1** Both edits. Run `swift test --filter F24Tests`. Done when green.

**F13** [P]. Index.md:2621: `INSERT INTO users (email, age)` → `INSERT INTO users (email, name)`.

- **F13.1** Edit (same item as F24). Run `swift test --filter 'F13Tests|F24Tests'`. Done when green.

**F07** [P]. Index.md:1852: the copy names `tool`.

```swift
let copied = try db.run(Table("new__GALLERY").insert(columns: [name, tool, position],
                                                     galleries.select(name, tool, position)))
// INSERT INTO "new__GALLERY" ("name", "tool", "position") SELECT "name", "tool", "position" FROM "GALLERY"
```

Leave the order of the section's snippets as it is; the reviewer dropped that half of the finding.

- **F07.1** Edit. Run `swift test --filter F07Tests`. Done when green.

**F29** [P for the comments; the Index.md sentence: D]. Document the limit instead of changing `createAggregation` (upstream API).

- Both `over(_:)` doc comments ([WindowFunctions.swift:271, 291](Sources/SQLite/Typed/WindowFunctions.swift#L271)): first sentence "…which turns a built-in aggregate function into a window function.", then a paragraph: "SQLite windows its built-in aggregates and the aggregate window functions registered with `sqlite3_create_window_function`. An aggregate made with `Connection.createAggregation` is an ordinary aggregate: SQLite refuses it under `OVER` with "may not be used as a window function" when the statement is prepared."
- Index.md, in the window specification text near line 2273, one paragraph of its own: "`over` works on SQLite's built-in aggregates. An aggregate made with `createAggregation` cannot be used as a window function: SQLite refuses the statement when it is prepared."
- **F29.1** Three edits. Run `swift test --filter 'F29Tests|WindowFunctionsTests'`. Done when green.

**Doc lines owed by earlier stages** (one WP, no proof depends on them):

- **DOC.1** Index.md: (a) window functions, near line 2269: `lag`, `lead`, `firstValue`, `lastValue` and `value` over a `WindowSpec` return an optional expression; the offset of `lag`/`lead` there defaults to 1; a negative frame offset is reported when the statement is prepared. (b) line 2217: the SQL comment becomes `// ifnull(printf('%s #%03d', "name", "position"), '')`, with one sentence that an empty result is `''`. (c) triggers: a temporary trigger is dropped with `dropTrigger(_:temporary: true)`; a NUL in a `RAISE` message needs SQLite 3.47.0. (d) indexes: the generated name of an index on an expression with values ends in a digest of the values; use `createIndex(named:)` for a name of your own.
- **DOC.2** CHANGELOG.md: one line per finding fixed, in the file's existing style, under the fork's unreleased entry. Name the three source-visible changes explicitly: optional results of the `WindowSpec` overloads (F02), `Expression<Bool?>` from `RowValue` comparisons (F14), index names with a digest (F21).
- Run after both: `swift test --filter 'F(07|13|24|29)Tests'`. Done when still green (the same file was edited again).

### Stage 6. Tooling

**F25** [P]. [Makefile:66](Makefile#L66): replace the line `-ignore-filename-regex='(\.build|Tests)/' | \` with `"$(CURDIR)/Sources" | \`.

- Why it adds no defect: `llvm-cov report` takes source paths after the binary and reports only files below them. In a checkout that the old regex handled correctly, the instrumented files are those under `Sources/`, under `Tests/` and generated files under `.build/`; the regex removed the last two, the path keeps the first. The set is the same. `make` sets `CURDIR` from the real working directory, which is also what SwiftPM records in the profile, so a checkout reached through a symlink behaves the same (the proof runs below `/var/folders`, a symlink on macOS).
- **F25.1** Edit. Run `swift test --filter F25Tests` (about 12 s). Done when green.
- **F25.2** Equivalence check, done at gate G3, when a coverage profile exists anyway: run `llvm-cov report` by hand on that profile once with the old `-ignore-filename-regex='(\.build|Tests)/'` and once with `"$PWD/Sources"`, and `diff` the two outputs. Done when the diff is empty.

**F15** [P, with `pipefail` placed next to the pipeline: D]. Makefile:61–75.

```make
	@set -e; \
	CODECOV=$$(dirname "$$(swift test --show-codecov-path)"); \
	BINARY=$$(find "$$(dirname "$$CODECOV")" -maxdepth 1 -name '*.xctest' | head -1); \
	if [ -d "$$BINARY" ]; then BINARY=$$(find "$$BINARY/Contents/MacOS" -maxdepth 1 -type f | head -1); fi; \
	set -o pipefail; \
	$(LLVM_COV) report "$$BINARY" -instr-profile "$$CODECOV/default.profdata" \
		"$(CURDIR)/Sources" | \
	awk -v total=$(COVERAGE_TOTAL_MIN) -v file=$(COVERAGE_FILE_MIN) ' \
		NF >= 10 && $$1 != "Filename" { \
			cover = $$(NF-3); sub("%", "", cover); \
			printf "%-44s %6s lines %5s missed %7s%%\n", $$1, $$(NF-5), $$(NF-4), cover; \
			if ($$1 == "TOTAL") { \
				seen = 1; \
				if (cover + 0 < total) { failed = 1; print "FAIL: total line coverage " cover "% is below " total "%" } \
			} else if (cover + 0 < file) { failed = 1; print "FAIL: " $$1 " is below " file "%" } \
		} \
		END { if (!seen) { print "FAIL: llvm-cov produced no report (no TOTAL row)"; exit 1 }; exit failed }'
```

- Two independent guards: `pipefail` makes llvm-cov's own failure count, and the TOTAL check fails a run that produced no report for any other reason.
- `pipefail` is set after the two `find … | head -1` lines on purpose. Set earlier, it would also apply to them, where `head` closing the pipe early could in principle fail `find`.
- Why it adds no defect: when llvm-cov succeeds and prints a TOTAL row, `seen` is 1 and the exit status is `failed`, exactly as today. The Makefile's `test` and `build` recipes already use `set -o pipefail`, so no new shell requirement is introduced.
- **F15.1** Edit. Run `swift test --filter F15Tests`. Done when all 3 tests are green (the third is the control and is green today).

**F16** [P; the other folder names: D] (D6). [Tests/SPM/Package.swift:16, 21](Tests/SPM/Package.swift#L16):

```swift
.package(name: "ZTronSQLiteSwift", path: "../..")
// …
.executableTarget(name: "test", dependencies: [.product(name: "SQLite", package: "ZTronSQLiteSwift")])
```

- With an explicit name the product reference should resolve whatever the checkout folder is called. That matters for git worktrees and CI workspaces. It is the part nobody has run. **Allowed proof edit:** in F16Tests, loop the existing test body over the folder names `["ZTronSQLiteSwift", "SQLite.swift", "some-worktree"]`.
- **F16.1** Edit the proof first. Run `swift test --filter F16Tests`. Expect red for `ZTronSQLiteSwift` and `some-worktree`, green for `SQLite.swift`.
- **F16.2** Edit the manifest. Run again. Done when green for all three names. If only `ZTronSQLiteSwift` passes, keep the manifest change, restore the proof to its single name, and report that the manifest still depends on the folder name.

**F26** [P] (D6). `SQLite.xcodeproj/project.pbxproj`:

- After line 263 (the fourth `WindowFunctions.swift in Sources` build file) add: `		64A8EE472B095FBB00F583F7 /* WindowFunctions.swift in Sources */ = {isa = PBXBuildFile; fileRef = 64A8EE422B095FBB00F583F7 /* WindowFunctions.swift */; };`
- In the Sources phase of the `SQLite visionOS` target, after `DEB306CF2B61CEF500F9D46B /* AggregateFunctions.swift in Sources */,` add: `				64A8EE472B095FBB00F583F7 /* WindowFunctions.swift in Sources */,`
- The ID `64A8EE472B095FBB00F583F7` is unused in the file today (grep count 0). The change adds one file to one target and touches no other target.
- **F26.1** Two lines. Run `plutil -lint SQLite.xcodeproj/project.pbxproj` and `swift test --filter F26Tests`. Done when both pass.

---

## 6. Final gates (C4)

Run each once, in this order. Stop at the first that fails.

| Gate | Command | Passes when |
|---|---|---|
| G1 | `swift test 2>&1 \| tail -3` | 0 failures. More tests than 869 (the new regression classes); skips are the 5 baseline skips, the 7 crash bodies of the proofs, the crash bodies added here, and version gates. |
| G2 | `swift test --traits SQLiteSwiftCSQLite --scratch-path .build-csqlite 2>&1 \| tail -3` | 0 failures. This is a full second build; run it once. Delete `.build-csqlite` afterwards. |
| G3 | `make coverage` | Exit 0: total at least 97.5%, no file below 90%. The new branches are covered by the proofs and the regression tests above; if a file drops, the uncovered lines are listed by `llvm-cov show`, and the missing case is a test to add, not a threshold to lower. |
| G4 | `git diff fa0763a -- Tests/ \| grep -cE '^-[^-]'` | Prints 0, as it does today: no line of an upstream test was removed or changed. |
| G5 | `swift package diagnose-api-breaking-changes fa0763a --targets SQLite` | "No breaking changes detected in SQLite". Every signature changed here is fork API. |
| G6 | `swift build -Xswiftc -warnings-as-errors` | Builds. SwiftLint is not installed here; keep lines at 150 characters or fewer and leave no trailing whitespace, which is what the audit checked. |

## 7. What this design does not cover

- Nothing here was compiled or run except the `sqlite3` CLI checks marked "checked today" and the FNV-1a values. The [D] parts in F03, F05, F21, F11, F22 and F16 are the ones to watch; each has a test that fails if the reasoning is wrong.
- The embedded SQLite (3.53.4), SQLCipher, Linux and SQLite older than 3.47 were not available for the checks made while writing. G2 covers the first; the others are as untested as the report says they were.
- Upstream gaps the report lists as observations (the `try!` in `FailableIterator.next`, the watchOS target missing `Connection+Aggregation.swift`, CI triggering on `master`) are not findings and are not fixed here.
