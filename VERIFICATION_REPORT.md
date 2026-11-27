# Verification report: ZTronSQLiteSwift

- **Date:** 2026-11-22. F27–F29 were reviewed, the proofs integrated and run, and this report written on 2026-11-27.
- **Commit:** d5b4f3c (HEAD of `main`)
- **Scope:** the fork's changes, fa0763a..d5b4f3c: packages G1–G9 of the fork plan (SQLITE_SWIFT_FORK_PLAN.md, kept in the ZTronDataModel repository) and the README fork note, CHANGELOG, Documentation/Index.md and doc comments that describe them
- **Environment:** Swift 6.4 (swiftlang-6.4.0.34.1), Xcode 27.0 (27A266a), macOS 27.0 arm64, system SQLite 3.54.0 (default trait), embedded CSQLite 3.53.4 (`--traits SQLiteSwiftCSQLite`)

## Method

Two independent lenses examined the fork. The contract lens asked whether the code keeps the promises made in the plan, the README fork note, the CHANGELOG, Documentation/Index.md and the doc comments. The engine lens asked whether the behaviour is right, with SQLite itself as the oracle: adversarial inputs on a real connection, differential comparison with upstream fa0763a, and the CI build matrix. Each lens covered six areas (schema G1+G8, triggers G2, window functions G3, CASE G4, row values/printf/connection state G5–G7, tooling G9), each finder alone in its own git worktree, and then ran a completeness pass aimed at cross-area interactions. Findings that share a root cause were merged. A separate agent reproduced each merged finding with an XCTest that fails now and checked it against a minimal fix. A skeptic then tried to refute the finding and re-ran the proof.

The audit workflow stopped after F27 was proved. A follow-up session finished it: a fresh skeptic challenged F27; F28 and F29 were proved by the integrating agent (each proof fails at d5b4f3c for its stated reason and passes with a minimal fix) and challenged by fresh skeptics; then the proofs were integrated and run. The agents of that session worked in `git archive` copies instead of git worktrees.

**Reading this report.** Severity is the skeptic's; when the finder reported a different one, the finding's section says "(reported as …)". IDs follow the severity the finders reported, then area, then title. Each proof is an XCTest class `F<NN>Tests` in [Tests/SQLiteTests/Verification/](Tests/SQLiteTests/Verification/). Proofs whose subject is a crash run the crashing code in a child `xctest` process ([ChildProcessProof.swift](Tests/SQLiteTests/Verification/ChildProcessProof.swift)), so the rest of the suite keeps running. In quoted output, absolute paths into the repository or into an agent's git worktree are shortened to repository-relative paths; nothing else in it is changed. Every Swift snippet under "How to reproduce" was compiled and run at d5b4f3c during integration, each in its own process, and its comments give what it printed, threw or trapped with. The shell commands are the ones the finders ran, except F26's, which were run during integration.

## Summary

The 12 area finders reported 46 findings, merged into 26 by root cause; 11 of the 26 were found independently by both lenses. The two completeness passes reported 3 more, none of them a duplicate, so 29 findings went to proof and review (F01–F26 from the area finders, F27–F29 from the completeness passes). 27 were upheld and 2 rejected (F20 and F23, see [Considered and rejected](#considered-and-rejected)). By reviewed severity the 27 upheld findings are 1 critical, 2 high, 18 medium and 6 low; 13 of them (†) also exist upstream at fa0763a. All 27 proofs fail at d5b4f3c.

| ID | Severity | Title | Lens(es) | Area | Proof | Status |
|---|---|---|---|---|---|---|
| [F01](#f01) | medium | `String.quote` misses a quote that shares a grapheme cluster, so trigger text can inject SQL † | engine | triggers | [F01Tests.swift](Tests/SQLiteTests/Verification/F01Tests.swift) | upheld; fails |
| [F02](#f02) | critical | WindowSpec `lag`, `lead`, `value`, `firstValue`, `lastValue` are non-optional; reading their NULLs traps † | contract+engine | window | [F02Tests.swift](Tests/SQLiteTests/Verification/F02Tests.swift) | upheld; fails |
| [F03](#f03) | medium | `asSQL()` treats `?` inside quoted names and literals as a placeholder and aborts † | contract+engine | triggers +2 | [F03Tests.swift](Tests/SQLiteTests/Verification/F03Tests.swift) | upheld; fails |
| [F04](#f04) | medium | `lag`/`lead` take an untyped default; `default: 0` on a Double column traps or reads nil † | engine | window | [F04Tests.swift](Tests/SQLiteTests/Verification/F04Tests.swift) | upheld; fails |
| [F05](#f05) | high | `Row` keys columns by template only, so expressions differing in bound values read the wrong column † | contract+engine | case +1 | [F05Tests.swift](Tests/SQLiteTests/Verification/F05Tests.swift) | upheld; fails |
| [F06](#f06) | high | `printf`/`format` are `Expression<String>` but SQLite returns NULL for empty output | contract+engine | G5–G7 | [F06Tests.swift](Tests/SQLiteTests/Verification/F06Tests.swift) | upheld; fails |
| [F07](#f07) | low | Index.md run-time schema example copies into `new__GALLERY` without its NOT NULL key column `tool` | contract | schema | [F07Tests.swift](Tests/SQLiteTests/Verification/F07Tests.swift) | upheld, proof corrected in review; fails |
| [F08](#f08) | medium | `transaction`/`savepoint` hide a `RAISE(ROLLBACK)` error behind their own failed ROLLBACK † | contract | triggers | [F08Tests.swift](Tests/SQLiteTests/Verification/F08Tests.swift) | upheld; fails |
| [F09](#f09) | medium | `dropTrigger` qualifies with the table's database, so it cannot drop a TEMP trigger made through it | contract+engine | triggers | [F09Tests.swift](Tests/SQLiteTests/Verification/F09Tests.swift) | upheld; fails |
| [F10](#f10) | medium | Inlined Double ±infinity and NaN become the bare words `inf`/`nan`, read as column names † | contract+engine | triggers +3 | [F10Tests.swift](Tests/SQLiteTests/Verification/F10Tests.swift) | upheld; fails |
| [F11](#f11) | medium | A negative frame offset passes `prepare` and fails only at step, trapping the documented loop | contract+engine | window | [F11Tests.swift](Tests/SQLiteTests/Verification/F11Tests.swift) | upheld, proof corrected in review; fails |
| [F12](#f12) | medium | A CASE or iif as a column `check:` renders `CHECK CASE …` without the required parentheses † | engine | case | [F12Tests.swift](Tests/SQLiteTests/Verification/F12Tests.swift) | upheld; fails |
| [F13](#f13) | low | Index.md's `parameterCount` example inserts into `users.age`, a column its section never creates | contract | G5–G7 | [F13Tests.swift](Tests/SQLiteTests/Verification/F13Tests.swift) | upheld, proof corrected in review; fails |
| [F14](#f14) | medium | RowValue `in(_:)` and `==` return non-optional `Bool`, but SQLite can return NULL; reads trap | contract+engine | G5–G7 | [F14Tests.swift](Tests/SQLiteTests/Verification/F14Tests.swift) | upheld, proof corrected in review; fails |
| [F15](#f15) | medium | `make coverage` exits 0 with no report when llvm-cov fails (no pipefail, no TOTAL check) | contract+engine | tooling | [F15Tests.swift](Tests/SQLiteTests/Verification/F15Tests.swift) | upheld, proof corrected in review; fails |
| [F16](#f16) | low | Tests/SPM depends on package "SQLite.swift", which does not resolve in a checkout named ZTronSQLiteSwift † | contract+engine | tooling | [F16Tests.swift](Tests/SQLiteTests/Verification/F16Tests.swift) | upheld; fails |
| [F17](#f17) | low | A String with NUL in a trigger body or RAISE message cuts the CREATE TRIGGER text at the NUL † | engine | triggers | [F17Tests.swift](Tests/SQLiteTests/Verification/F17Tests.swift) | upheld; fails |
| [F18](#f18) | medium | `RaiseAction.ignore` is documented to skip the row change, but an AFTER trigger keeps it | contract | triggers | [F18Tests.swift](Tests/SQLiteTests/Verification/F18Tests.swift) | upheld, proof corrected in review; fails |
| [F19](#f19) | medium | `Select<Bool>.condition` strips "SELECT " from any raw select starting "SELECT EXISTS " | engine | triggers | [F19Tests.swift](Tests/SQLiteTests/Verification/F19Tests.swift) | upheld; fails |
| [F21](#f21) | medium | Expression index names ignore bound values, so two CASE indexes collide or the wrong one is dropped † | engine | case | [F21Tests.swift](Tests/SQLiteTests/Verification/F21Tests.swift) | upheld; fails |
| [F22](#f22) | medium | A query as a RowValue element or a `printf`/`format` argument is written without parentheses | engine | G5–G7 | [F22Tests.swift](Tests/SQLiteTests/Verification/F22Tests.swift) | upheld; fails |
| [F24](#f24) | medium | `parameterCount` docs say `bind` always traps on a count mismatch, but `bind([])` neither traps nor binds | contract | G5–G7 | [F24Tests.swift](Tests/SQLiteTests/Verification/F24Tests.swift) | upheld, proof corrected in review; fails |
| [F25](#f25) | medium | `make coverage` measures nothing when the checkout sits below a folder ending in "Tests" or a `.build` folder | contract+engine | tooling | [F25Tests.swift](Tests/SQLiteTests/Verification/F25Tests.swift) | upheld; fails |
| [F26](#f26) | medium | The visionOS framework target does not compile WindowFunctions.swift, so it lacks the G3 API † | contract | tooling | [F26Tests.swift](Tests/SQLiteTests/Verification/F26Tests.swift) | upheld; fails |
| [F27](#f27) | medium | WindowSpec `lag`/`lead` default the offset to 0, so they return the current row and never the default † | engine | window | [F27Tests.swift](Tests/SQLiteTests/Verification/F27Tests.swift) | upheld, proof corrected in review; fails |
| [F28](#f28) | low | `raiseWhen` returns `some TriggerStatement`, which does not compile for the declared tvOS 12 minimum | contract | triggers | [F28Tests.swift](Tests/SQLiteTests/Verification/F28Tests.swift) | upheld; fails |
| [F29](#f29) | low | `over(_:)` is documented to window any aggregate, but aggregates from `createAggregation` cannot be windowed | contract | window | [F29Tests.swift](Tests/SQLiteTests/Verification/F29Tests.swift) | upheld, proof corrected in review; fails |

† The defect also exists upstream at fa0763a, in code the fork did not change; the fork's new API exposes it or copies it. Each section says how. "fails" means the proof fails at d5b4f3c for the stated reason, as measured at integration.

## Running the proofs

Every proof fails at d5b4f3c and should pass once its finding is fixed. No proof needs a trait or a script; all of them run under the default trait.

All proofs:

```bash
swift test --filter 'F[0-9]+Tests'
```

At integration this selected exactly the 27 proof classes and printed `Executed 60 tests, with 7 tests skipped and 90 failures (16 unexpected)`. Of the 60 methods, 52 fail, 7 are crash bodies that run only in a child process, and 1 is a control that passes by design (`F15Tests.test_F15_coverageGateAppliesBothThresholdsToAReadableReport`, which shows the coverage gate works when llvm-cov succeeds).

One proof, for example F07:

```bash
swift test --filter F07Tests
```

With the embedded SQLite:

```bash
swift test --traits SQLiteSwiftCSQLite --filter 'F[0-9]+Tests'
```

Run once here, in a separate build folder (`--scratch-path`): `Executed 60 tests, with 7 tests skipped and 84 failures (12 unexpected)`. Every proof class fails there too. F06 has 3 failures instead of 9, because SQLite 3.53.4 returns `''` for `printf('%s', '')` and NULL only for `printf('')` and `format('')`.

Notes:
- F02, F03, F04, F06, F11 and F14 are crash proofs. Their crash bodies (methods ending in `_childProcess`, `_inChildProcess` or `_crashBody`) run in a child `xctest` and show as skipped in the parent run.
- F15, F16, F25 and F28 start processes (`make`, `swift package`, `xcrun`) and run on macOS only. F26 reads SQLite.xcodeproj with the macOS property-list parser. F28 skips when the tvOS SDK is not installed. F28 takes about 7 seconds and F25 up to about 12.
- One method of F12 skips below SQLite 3.32 (iif) and one of F22 below 3.38 (format); both SQLite builds used here are newer.

Full suite, run once at integration with `swift test`: `Executed 869 tests, with 12 tests skipped and 90 failures (16 unexpected)`. That is the 809 baseline tests (5 skipped: four FTS5 tests and one R-Tree test that need traits) plus the 60 proof methods (7 skipped crash bodies). Every failure is in an `F<NN>Tests` class; no other test failed.

## Findings

<a id="f01"></a>

### F01: String.quote doubles a quote mark only when it is a Character of its own, so a quote that shares a grapheme cluster with a neighbour ends the literal or identifier early, and RAISE messages, trigger-body values and trigger names can inject SQL into CREATE TRIGGER

**Severity:** medium (reported as critical) · **Lens:** engine lens · **Area:** triggers (G2) · **Kind:** escaping / injection  
**Also upstream at fa0763a:** yes. `quote()` and `transcode()` in Helpers.swift are unchanged since fa0763a; the fork's trigger builders write every value as a literal through them, so they reach the defect from ordinary trigger API.

**Locations:** [Sources/SQLite/Helpers.swift:58](Sources/SQLite/Helpers.swift#L58), [Sources/SQLite/Helpers.swift:111](Sources/SQLite/Helpers.swift#L111), [Sources/SQLite/Typed/Trigger.swift:85](Sources/SQLite/Typed/Trigger.swift#L85), [Sources/SQLite/Typed/Trigger.swift:550](Sources/SQLite/Typed/Trigger.swift#L550), [Sources/SQLite/Typed/Trigger.swift:557](Sources/SQLite/Typed/Trigger.swift#L557), [Sources/SQLite/Typed/Expression.swift:79](Sources/SQLite/Typed/Expression.swift#L79)

**Expected.** Inside a string literal every U+0027 is written twice, and inside a quoted identifier every U+0022, whatever scalars surround it: SQLite reads bytes, not grapheme clusters ([lang_expr.html](https://www.sqlite.org/lang_expr.html), Literal Values: "A single quote within the string can be encoded by putting two single quotes in a row"). The plan (section 3, G2) requires that "Strings inside RAISE must be escaped by the library's quoting (single quotes doubled), never interpolated raw". `sqlite3` 3.54.0 doubles the quote in `quote('l''<U+0301>x')` and stores a doubled `"` after U+0600 verbatim.

**Actual.** `quote()` (Helpers.swift:58) loops over `Character`s, which are extended grapheme clusters, and doubles a character only when it equals the mark. `"\u{0600}'"` (Prepend + quote) and `"'\u{301}"` (quote + combining acute) are each a single `Character` that is not equal to `"'"`, so the quote is copied once. `raise(.abort, "\u{0600}') WHERE 0; DELETE FROM victims; END; --")` therefore creates a trigger whose stored body is `SELECT RAISE(ABORT, '؀') WHERE 0; DELETE FROM victims; END`: the next INSERT raises nothing and deletes every row of `victims`. A trigger name with U+0600 before a `"` injects the same way, and a quote followed by U+0301 breaks the statement ("syntax error").

**Evidence.** The engine lens's probe at d5b4f3c (default trait):

```
PROBE-G count=1 unicodeScalars=2 quote='؀''
PROBE-G combining count=1 quote=''́'
PROBE-G sql=CREATE TRIGGER "check_t" BEFORE INSERT ON "t" FOR EACH ROW BEGIN SELECT RAISE(ABORT, '؀') WHERE 0; DELETE FROM victims; END; --'); END
PROBE-G create=OK
PROBE-G stored=Optional("CREATE TRIGGER \"check_t\" BEFORE INSERT ON \"t\" FOR EACH ROW BEGIN SELECT RAISE(ABORT, \'؀\') WHERE 0; DELETE FROM victims; END")
PROBE-G victims before=3
PROBE-G insert=OK
PROBE-G victims after=0
```

The proof at integration (`swift test --filter F01Tests`, first 3 of 6 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F01Tests.swift:52: error: -[SQLiteTests.F01Tests test_F01_insertValueInBody_withQuoteBeforeCombiningMark_isInsertedVerbatim] : XCTAssertNoThrow failed: threw error "near "́x": syntax error (code: 1)" - F01: CREATE TRIGGER must accept the value "l\'\u{0301}x"; statement: CREATE TRIGGER "log_t" AFTER INSERT ON "t" FOR EACH ROW BEGIN INSERT INTO "log" ("msg") VALUES ('l'́x'); END
Tests/SQLiteTests/Verification/F01Tests.swift:57: error: -[SQLiteTests.F01Tests test_F01_insertValueInBody_withQuoteBeforeCombiningMark_isInsertedVerbatim] : XCTAssertEqual failed: ("["l\'\u{0301}x"]") is not equal to ("[]") - F01: the trigger must insert "l\'\u{0301}x" verbatim, but log holds []
Tests/SQLiteTests/Verification/F01Tests.swift:36: error: -[SQLiteTests.F01Tests test_F01_raiseMessage_withQuoteAfterPrependMark_isRaisedVerbatimAndRunsNoOtherStatement] : XCTAssertEqual failed: ("Optional("؀\') WHERE 0; DELETE FROM victims; END; --")") is not equal to ("nil") - F01: the INSERT must fail with the RAISE message verbatim, but it raised no error; stored trigger: CREATE TRIGGER "check_t" BEFORE INSERT ON "t" FOR EACH ROW BEGIN SELECT RAISE(ABORT, '؀') WHERE 0; DELETE FROM victims; END
Executed 3 tests, with 6 failures (0 unexpected) in 0.270 (0.271) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In a test method of an `SQLiteTestCase` subclass under Tests/SQLiteTests/ (`db` is an in-memory `Connection`), run:

   ```swift
   try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE victims (v INTEGER); INSERT INTO victims VALUES (1), (2), (3)")
   let message = "\u{0600}') WHERE 0; DELETE FROM victims; END; --"
   try db.run(Table("t").createTrigger("check_t", .before, .insert) { raise(.abort, message) })
   try db.run("INSERT INTO t VALUES (1)")              // raises no error
   print(try db.scalar("SELECT count(*) FROM victims")) // Optional(0): the text after the quote ran as SQL
   ```
2. Or run the proof: `swift test --filter F01Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F01Tests.swift](Tests/SQLiteTests/Verification/F01Tests.swift): three tests. A RAISE message and a trigger-body value that put the quote next to U+0600 or U+0301 must reach SQLite verbatim (the INSERT fails with exactly the message; the log holds exactly the value), and a trigger name with U+0600 before `"` must be stored verbatim; in each case the rows of a `victims` table must survive.

**Suggested fix.** Loop over Unicode scalars instead of Characters in `quote()`, doubling every scalar equal to the mark (`for scalar in unicodeScalars { … if Character(scalar) == mark { append twice } }`). With that change the prover saw all three F01 tests pass and the full suite pass (812 tests at the time).

**Review.** Upheld. The reviewer confirmed SQLite doubles every quote byte (`hex(quote('l''<U+0301>x'))` = `276C2727CC817827`) and that the proof fails for the stated reason. It lowered the severity from critical to medium: the injection is real but needs attacker-influenced text containing these particular scalars.

<a id="f02"></a>

### F02: The WindowSpec overloads of lag, lead, value (nth_value), firstValue and lastValue return a non-optional Expression, but SQLite returns NULL at partition edges and over empty frames, so Row.get throws and row[…] traps; the documented size.lag(offset: 1, window) crashes on the first row of every partition

**Severity:** critical · **Lens:** found independently by both lenses (contract, engine) · **Area:** window functions (G3) · **Kind:** crash, wrong result  
**Also upstream at fa0763a:** partly. Upstream's `orderBy` overloads of the same functions already return a non-optional `Expression<UnderlyingType>`. The `WindowSpec` overloads and the documented example that crashes are the fork's.

**Locations:** [Sources/SQLite/Typed/WindowFunctions.swift:324](Sources/SQLite/Typed/WindowFunctions.swift#L324), [Sources/SQLite/Typed/WindowFunctions.swift:340](Sources/SQLite/Typed/WindowFunctions.swift#L340), [Sources/SQLite/Typed/WindowFunctions.swift:356](Sources/SQLite/Typed/WindowFunctions.swift#L356), [Sources/SQLite/Typed/WindowFunctions.swift:372](Sources/SQLite/Typed/WindowFunctions.swift#L372), [Sources/SQLite/Typed/WindowFunctions.swift:390](Sources/SQLite/Typed/WindowFunctions.swift#L390), [Sources/SQLite/Typed/Query.swift:1236](Sources/SQLite/Typed/Query.swift#L1236), [Documentation/Index.md:2269](Documentation/Index.md#L2269)

**Expected.** Reading a window function where SQLite returns NULL gives `nil`. [windowfunctions.html](https://www.sqlite.org/windowfunctions.html) (built-in functions): for `lag(expr, offset)` "If there is no row offset rows before the current row, NULL is returned" (`lead` likewise); for `nth_value` "If there is no Nth row in the partition, then NULL is returned". `sqlite3` 3.54.0 also returns NULL for `first_value`/`last_value` over an empty frame. On the 6-row fixture `lag(size, 1)` is NULL,10,20,30,NULL,50.

**Actual.** All five `WindowSpec` overloads return `Expression<UnderlyingType>` (WindowFunctions.swift:324, 340, 356, 372, 390). On every row where SQLite returns NULL, `Row.get` throws `QueryError.unexpectedNullValue` and `Row.subscript` traps (signal 5) in its `try! get(column)` at Query.swift:1236. The SQL is right; only the Swift type is wrong. Wrapping the expression as `Expression<Int?>` reads `[nil, 10, 20, 30, nil, 50]`. Documentation/Index.md:2269 shows `size.lag(offset: 1, window)` and :2284 reads windowed expressions with `row[…]`, which is exactly the crashing path.

**Evidence.** The engine lens at d5b4f3c (default trait; identical under `--traits SQLiteSwiftCSQLite`):

```
HEAD, swift test (system SQLite 3.54.0, same under --traits SQLiteSwiftCSQLite 3.53.4):
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `lag("size", 1) OVER (PARTITION BY "gallery" ORDER BY "position")`
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `lead("size", 1) OVER (PARTITION BY "gallery" ORDER BY "position")`
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `nth_value("size", 3) OVER (PARTITION BY "gallery" ORDER BY "position")`
```

The proof at integration (`swift test --filter F02Tests`, first 3 of 6 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F02Tests.swift:34: error: -[SQLiteTests.F02Tests test_F02_documentedLagReadsNilThroughTheSubscript] : XCTAssertTrue failed - child F02Tests/test_F02_documentedLagReadsNilThroughTheSubscript_inChildProcess crashed (signal 5):
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `lag("size", 1) OVER (PARTITION BY "gallery" ORDER BY "position")`
Tests/SQLiteTests/Verification/F02Tests.swift:62: error: -[SQLiteTests.F02Tests test_F02_rowGetReadsNilWhereTheWindowFunctionIsNull] : XCTAssertEqual failed: ("["a1 nil", "a2 10", "a3 20", "a4 30", "b1 nil", "b2 50"]") is not equal to ("["a1 threw Unexpected null value for column `lag(\"size\", 1) OVER (PARTITION BY \"gallery\" ORDER BY \"position\")`", "a2 10", "a3 20", "a4 30", "b1 threw Unexpected null value for column `lag(\"size\", 1) OVER (PARTITION BY \"gallery\" ORDER BY \"position\")`", "b2 50"]") - F02: lag(size, 1) must read as nil on the first row of each partition
Tests/SQLiteTests/Verification/F02Tests.swift:64: error: -[SQLiteTests.F02Tests test_F02_rowGetReadsNilWhereTheWindowFunctionIsNull] : XCTAssertEqual failed: ("["a1 20", "a2 30", "a3 40", "a4 nil", "b1 60", "b2 nil"]") is not equal to ("["a1 20", "a2 30", "a3 40", "a4 threw Unexpected null value for column `lead(\"size\", 1) OVER (PARTITION BY \"gallery\" ORDER BY \"position\")`", "b1 60", "b2 threw Unexpected null value for column `lead(\"size\", 1) OVER (PARTITION BY \"gallery\" ORDER BY \"position\")`"]") - F02: lead(size, 1) must read as nil on the last row of each partition
Executed 3 tests, with 1 test skipped and 6 failures (0 unexpected) in 0.282 (0.283) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE pictures (gallery TEXT, position INTEGER, size INTEGER)")
   try db.execute("INSERT INTO pictures VALUES ('b',2,60),('a',3,30),('a',1,10),('b',1,50),('a',4,40),('a',2,20)")
   let pictures = Table("pictures")
   let gallery = SQLite.Expression<String>("gallery")
   let position = SQLite.Expression<Int>("position")
   let size = SQLite.Expression<Int>("size")
   let previous = size.lag(offset: 1, WindowSpec(partitionBy: [gallery], orderBy: [position]))  // Index.md example
   for row in try db.prepare(pictures.select(gallery, previous).order(gallery, position)) {
       print(row[previous])   // Query.swift:1236: Fatal error: 'try!' … Unexpected null value
   }
   ```
2. Or run the proof: `swift test --filter F02Tests`. The crashing read runs in a child `xctest` process (`ChildProcessProof`), so the proof fails instead of killing the test run.

**Proof.** [Tests/SQLiteTests/Verification/F02Tests.swift](Tests/SQLiteTests/Verification/F02Tests.swift): reading the documented `size.lag(offset: 1, window)` through the subscript must not crash (checked in a child process), and `Row.get` of `lag`, `lead`, `value(3)`, `firstValue` and `lastValue` over windows that leave rows without a value must read `nil` there and the right values elsewhere.

**Suggested fix.** Return `Expression<UnderlyingType?>` from the five `WindowSpec` overloads (the prover also made the `orderBy` overloads build their `WindowSpec` directly so their upstream signatures and output stay unchanged). With that change the proof passed. A return type change is source-visible for callers of the new API, so it belongs in the same release as the fork's other G3 changes; F04 and F27 touch the same overloads.

**Review.** Upheld. The reviewer fetched windowfunctions.html, reproduced the five NULL sequences in `sqlite3` 3.54.0, ran the proof unchanged and kept the severity at critical: a documented call crashes the process on ordinary data.

<a id="f03"></a>

### F03: asSQL() treats a "?" inside a quoted identifier or string literal as a placeholder, so every builder that renders such a name or literal aborts with "not enough bindings for expression"

**Severity:** medium (reported as high) · **Lens:** found independently by both lenses (contract, engine) · **Area:** triggers (G2), schema (G1, G8), window functions (G3) · **Kind:** crash, escaping / injection  
**Also upstream at fa0763a:** yes. `asSQL()` in Expression.swift is unchanged since fa0763a (upstream's `orderBy` lag with a `"?"` default crashes the same way); the fork's trigger, schema and window builders all render through it.

**Locations:** [Sources/SQLite/Typed/Expression.swift:79](Sources/SQLite/Typed/Expression.swift#L79), [Sources/SQLite/Typed/Expression.swift:85](Sources/SQLite/Typed/Expression.swift#L85), [Sources/SQLite/Typed/Trigger.swift:550](Sources/SQLite/Typed/Trigger.swift#L550), [Sources/SQLite/Typed/Trigger.swift:557](Sources/SQLite/Typed/Trigger.swift#L557), [Sources/SQLite/Typed/Schema+Dynamic.swift:166](Sources/SQLite/Typed/Schema+Dynamic.swift#L166), [Sources/SQLite/Typed/Schema.swift:612](Sources/SQLite/Typed/Schema.swift#L612), [Sources/SQLite/Typed/WindowFunctions.swift:33](Sources/SQLite/Typed/WindowFunctions.swift#L33)

**Expected.** In SQLite a parameter is a token of its own (`?`, `?NNN`, `:AAA`, `@AAA`, `$AAA`; [lang_expr.html#varparam](https://www.sqlite.org/lang_expr.html#varparam)); a `?` inside a double-quoted identifier or a single-quoted literal is plain text ([lang_keywords.html](https://www.sqlite.org/lang_keywords.html)). `sqlite3` 3.54.0 runs `CREATE TRIGGER "why?" …`, `DROP TRIGGER IF EXISTS "why?"`, a column `"ready?"`, `CHECK ("code" GLOB '??-??')`, an index `"items_code?"` and a view selecting `lag("note", 1, '?') OVER (…)`, all with exit 0.

**Actual.** `asSQL()` (Expression.swift:79-91) substitutes the next binding for every `?` character of the template, quoted or not. Each quoted `?` consumes one more binding than exists, so `precondition(index < bindings.count)` at Expression.swift:85 aborts the process ("Precondition failed: not enough bindings for expression"). Reproduced for `createTrigger`/`dropTrigger` with such a trigger, table or column name; for `ColumnSpec` names, named `check`/`unique` constraints, `createIndex(named:)`/`dropIndex(named:)` and GLOB patterns in CHECK; and for `View.create` or `description` of a query selecting `lag(… default: "?" …)`. No builder silently returns wrong SQL: the only outcome is the abort.

**Evidence.** The engine lens (triggers) at d5b4f3c, one process per call:

```
=== test_questionMarkInTriggerName_noBindings      [Table("t").createTrigger("why?", .before, .insert) { raise(.ignore) }]
error: Process '/Applications/Xcode.app/Contents/Developer/usr/bin/xctest -XCTest SQLiteTests.TrigEngineProbeCrash/test_questionMarkInTriggerName_noBindings .build/out/Products/Debug/SQLiteTests.xctest' exited with unexpected signal code 5
SQLite/Expression.swift:85: Precondition failed: not enough bindings for expression
=== test_questionMarkInTriggerName_withBindings    [... { raise(.abort, "boom") }]
SQLite/Expression.swift:85: Precondition failed: not enough bindings for expression
```

The proof at integration (`swift test --filter F03Tests`, all 2 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F03Tests.swift:22: error: -[SQLiteTests.F03Tests test_F03_questionMarkInAQuotedName_isPartOfTheName] : XCTAssertTrue failed - child F03Tests/test_F03_questionMarkInAQuotedName_childProcess crashed (signal 5):
SQLite/Expression.swift:85: Precondition failed: not enough bindings for expression
Tests/SQLiteTests/Verification/F03Tests.swift:70: error: -[SQLiteTests.F03Tests test_F03_questionMarkInAStringLiteral_isPartOfTheString] : XCTAssertTrue failed - child F03Tests/test_F03_questionMarkInAStringLiteral_childProcess crashed (signal 5):
SQLite/Expression.swift:85: Precondition failed: not enough bindings for expression
Executed 4 tests, with 2 tests skipped and 2 failures (0 unexpected) in 0.451 (0.452) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. Each of these lines, run in its own test method, aborts the test process:

   ```swift
   _ = Table("t").createTrigger("why?", .before, .insert) { raise(.ignore) }
   _ = Table("t").dropTrigger("why?")
   _ = Table("t").create { t in t.column(ColumnSpec("why?", datatype: "TEXT")) }
   // SQLite/Expression.swift:85: Precondition failed: not enough bindings for expression
   ```
2. Or run the proof: `swift test --filter F03Tests` (the aborting calls run in child processes).

**Proof.** [Tests/SQLiteTests/Verification/F03Tests.swift](Tests/SQLiteTests/Verification/F03Tests.swift): two parent tests, each running a child: a trigger, table, column and index whose names contain `?` must build, run on SQLite and drop; and a GLOB pattern `??-??` in a CHECK and a `lag` default of `"?"` in a view must be kept as text.

**Suggested fix.** Make `asSQL()` skip `?` characters inside `"…"`, `'…'`, `` `…` `` and `[…]` (a doubled quote reopens the quoted text). The prover's 21-line scanner did this; with it both F03 tests passed and the full suite passed.

**Review.** Upheld. Upheld; the reviewer checked SQLite's tokenizer rules and that `db.prepare("SELECT \"why?\", '?', ?").parameterCount` is 1 on the same connection. It lowered the severity from high to medium: the abort is uncatchable, but a `?` inside a quoted name or literal is legal and rare.

<a id="f04"></a>

### F04: lag/lead accept an untyped default: default: 0 on a Double expression reaches SQLite as INTEGER 0, so row[expr] traps ("Unexpected null value") and an Optional read gives nil instead of 0

**Severity:** medium (reported as high) · **Lens:** engine lens · **Area:** window functions (G3) · **Kind:** crash  
**Also upstream at fa0763a:** yes. Upstream's `orderBy` overloads inline the default the same way; the fork's `WindowSpec` overloads share `offsetArguments`.

**Locations:** [Sources/SQLite/Typed/WindowFunctions.swift:33](Sources/SQLite/Typed/WindowFunctions.swift#L33), [Sources/SQLite/Typed/WindowFunctions.swift:324](Sources/SQLite/Typed/WindowFunctions.swift#L324), [Sources/SQLite/Typed/WindowFunctions.swift:340](Sources/SQLite/Typed/WindowFunctions.swift#L340), [Sources/SQLite/Typed/Query.swift:1205](Sources/SQLite/Typed/Query.swift#L1205), [Sources/SQLite/Typed/Query.swift:1236](Sources/SQLite/Typed/Query.swift#L1236)

**Expected.** `lag` and `lead` return `Expression<UnderlyingType>`, and SQLite returns the default unchanged where the row at the offset is missing ([windowfunctions.html#builtins](https://www.sqlite.org/windowfunctions.html#builtins): the default "is returned instead of NULL if the row identified by offset does not exist"). So the library must hand SQLite the default as the expression's type (REAL 0.0 for a `Double` expression, as `default: 0.0` already does) or refuse an untyped default at compile time.

**Actual.** `default: Expressible?` accepts the Swift `Int` literal 0. `offsetArguments` (WindowFunctions.swift:32-33) pastes `asSQL()` of it into the call: `lag("ratio", 1, 0) OVER (ORDER BY "position")`, whose `typeof()` is integer on the first row and real on the others. `Row.get` (Query.swift:1205) casts `values[idx] as? Double`, which is nil for an `Int64`, and throws `unexpectedNullValue` although the value is 0; `row[expr]` traps; an `Expression<Double?>` read gives `nil` instead of 0.

**Evidence.** The engine lens at d5b4f3c:

```
HEAD:
PROBE d1 template lag("ratio", 1, 0) OVER (PARTITION BY "gallery" ORDER BY "position")
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `lag("ratio", 1, 0) OVER (PARTITION BY "gallery" ORDER BY "position")`
CAND f5b optional read [nil, Optional(1.5), Optional(3.0), Optional(1.0), nil, Optional(2.5)] sqlite types ["integer", "real", "real", "real", "integer", "real"]
sqlite3: select typeof(lag(x, 1, 0) over (order by x)) ... -> integer
```

The proof at integration (`swift test --filter F04Tests`, all 3 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F04Tests.swift:56: error: -[SQLiteTests.F04Tests test_F04_lagAndLeadWithIntegerDefaultOnRealColumn_optionalReadGivesZeroNotNil] : XCTAssertEqual failed: ("[Optional(0.0), Optional(0.5), Optional(1.5)]") is not equal to ("[nil, Optional(0.5), Optional(1.5)]") - F04: lag("ratio", 1, 0) OVER (ORDER BY "position") must give 0, not nil, where there is no previous row; read [nil, Optional(0.5), Optional(1.5)]
Tests/SQLiteTests/Verification/F04Tests.swift:58: error: -[SQLiteTests.F04Tests test_F04_lagAndLeadWithIntegerDefaultOnRealColumn_optionalReadGivesZeroNotNil] : XCTAssertEqual failed: ("[Optional(1.5), Optional(2.5), Optional(0.0)]") is not equal to ("[Optional(1.5), Optional(2.5), nil]") - F04: lead("ratio", 1, 0) OVER (ORDER BY "position") must give 0, not nil, where there is no next row; read [Optional(1.5), Optional(2.5), nil]
Tests/SQLiteTests/Verification/F04Tests.swift:32: error: -[SQLiteTests.F04Tests test_F04_lagWithIntegerDefaultOnRealColumn_subscriptReadGivesZero] : XCTAssertTrue failed - child F04Tests/test_F04_lagWithIntegerDefaultOnRealColumn_subscriptReadGivesZero_crashBody crashed (signal 5):
SQLite/Query.swift:1236: Fatal error: 'try!' expression unexpectedly raised an error: Unexpected null value for column `lag("ratio", 1, 0) OVER (ORDER BY "position")`
Executed 3 tests, with 1 test skipped and 3 failures (0 unexpected) in 0.280 (0.281) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE pictures (position INTEGER, ratio REAL)")
   try db.execute("INSERT INTO pictures VALUES (1, 0.5), (2, 1.5), (3, 2.5)")
   let pictures = Table("pictures")
   let position = SQLite.Expression<Int>("position")
   let ratio = SQLite.Expression<Double>("ratio")
   let previous = ratio.lag(offset: 1, default: 0, WindowSpec(orderBy: [position]))
   for row in try db.prepare(pictures.select(previous).order(position)) {
       print(row[previous])   // first row: Fatal error … Unexpected null value
   }
   ```
2. Or run the proof: `swift test --filter F04Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F04Tests.swift](Tests/SQLiteTests/Verification/F04Tests.swift): with `default: 0` on a REAL column, the subscript read must give 0.0 without crashing (child process), and Optional reads of `lag` and `lead` must give 0.0, not `nil`, where the neighbouring row is missing.

**Suggested fix.** Type the default: either make the parameter `UnderlyingType?`/`Expression<UnderlyingType>` (source-breaking for the new overloads only), or, as the prover did, wrap an untyped default in `CAST (… AS <declaredDatatype>)` inside `offsetArguments`. The prover's cast version made the proof pass.

**Review.** Upheld. The reviewer reproduced `typeof(lag("ratio", 1, 0))` = integer on the first row with `sqlite3` 3.54.0 and upheld the finding at medium (a trap on a plausible call, but only with a default of the wrong numeric type).

<a id="f05"></a>

### F05: Row looks up selected columns by template alone, so selected expressions that differ only in bound values (CASE/iif values, ntile sizes, bound WindowSpec terms) silently read the last such column

**Severity:** high · **Lens:** found independently by both lenses (contract, engine) · **Area:** CASE and iif (G4), window functions (G3) · **Kind:** wrong result  
**Also upstream at fa0763a:** yes. `columnNamesForQuery` and `Row.get` are upstream code (two upstream `ntile(n, orderBy)` columns collide too); the fork's CASE, iif and `WindowSpec` builders bind their values, which makes collisions common.

**Locations:** [Sources/SQLite/Typed/Query.swift:1087](Sources/SQLite/Typed/Query.swift#L1087), [Sources/SQLite/Typed/Query.swift:1209](Sources/SQLite/Typed/Query.swift#L1209), [Sources/SQLite/Typed/CaseExpression.swift:18](Sources/SQLite/Typed/CaseExpression.swift#L18), [Sources/SQLite/Typed/CaseExpression.swift:801](Sources/SQLite/Typed/CaseExpression.swift#L801), [Sources/SQLite/Typed/WindowFunctions.swift:408](Sources/SQLite/Typed/WindowFunctions.swift#L408), [Documentation/Index.md:2155](Documentation/Index.md#L2155)

**Expected.** Each selected expression reads back its own result column: `Row.get` "Returns a row's value for the given column" (Query.swift:1190), Index.md says a CASE result "can be selected" and "A windowed expression is selected and read like any other expression". `sqlite3` 3.54.0 returns `1|2` for `SELECT sum(CASE WHEN age < 13 THEN 1 ELSE 0 END), sum(CASE WHEN age < 18 THEN 1 ELSE 0 END)` on the fixture.

**Actual.** `columnNamesForQuery` (Query.swift:1087) stores `columnNames[each.expression.template] = idx`. Bindings are not part of the key, so a later column with the same template overwrites an earlier one: for `users.select(children, minors)` the map is `["sum(CASE WHEN (\"age\" < ?) THEN ? ELSE ? END)": 1]`. `Row.get` (Query.swift:1209) looks up `column.template`, so `row[children]` returns 2, the `minors` value, with no error. The same happens for two iif labels, `ntile(2, w)` and `ntile(4, w)`, and two windows that differ only in a bound PARTITION BY term.

**Evidence.** The engine lens (CASE) at d5b4f3c:

```
PROBE pivot1 TEMPLATE: sum(CASE WHEN ("b" = ?) THEN ? ELSE ? END)
PROBE pivot1 BINDINGS: ["1", "1", "0"]
PROBE pivot2 TEMPLATE: sum(CASE WHEN ("b" = ?) THEN ? ELSE ? END)
PROBE pivot2 BINDINGS: ["0", "1", "0"]

Fixture rows (id, s) = (1,'a'), (2,'b'), (3,'c'), (4,'a'); a = iif(s == "a", 1, 0), c = iif(s == "c", 1, 0), selected as t.select(id, a, c):
PROBE iifpivot id=1 a=0 c=0
PROBE iifpivot id=2 a=0 c=0
PROBE iifpivot id=3 a=1 c=1
PROBE iifpivot id=4 a=0 c=0
(expected id=1 a=1 c=0, id=3 a=0 c=1, id=4 a=1 c=0)
```

The proof at integration (`swift test --filter F05Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F05Tests.swift:93: error: -[SQLiteTests.F05Tests test_F05_aggregatesOverWindowsThatDifferOnlyInABoundValue_readEachColumn] : XCTAssertEqual failed: ("["a1:2/4", "a2:2/4", "a3:4/4", "a4:4/4", "b1:4/2", "b2:4/2"]") is not equal to ("["a1:4/4", "a2:4/4", "a3:4/4", "a4:4/4", "b1:2/2", "b2:2/2"]") - F05: row[splitAt20] read the splitAt40 column, ["a1:4/4", "a2:4/4", "a3:4/4", "a4:4/4", "b1:2/2", "b2:2/2"]: count(*) OVER (PARTITION BY ("size" > 20)) and count(*) OVER (PARTITION BY ("size" > 40)) are both keyed by count(*) OVER (PARTITION BY ("size" > ?))
Tests/SQLiteTests/Verification/F05Tests.swift:40: error: -[SQLiteTests.F05Tests test_F05_caseAndIifColumnsThatDifferOnlyInBoundValues_readTheirOwnValues] : XCTAssertEqual failed: ("Optional(1)") is not equal to ("Optional(2)") - F05: row[children] read 2, the minors column's value: sum(CASE WHEN ("age" < 13) THEN 1 ELSE 0 END) and sum(CASE WHEN ("age" < 18) THEN 1 ELSE 0 END) are both keyed by sum(CASE WHEN ("age" < ?) THEN ? ELSE ? END)
Tests/SQLiteTests/Verification/F05Tests.swift:54: error: -[SQLiteTests.F05Tests test_F05_caseAndIifColumnsThatDifferOnlyInBoundValues_readTheirOwnValues] : XCTAssertEqual failed: ("[["alice@example.com", "child", "minor"], ["betty@example.com", "-", "minor"], ["cathy@example.com", "-", "-"]]") is not equal to ("[["alice@example.com", "minor", "minor"], ["betty@example.com", "minor", "minor"], ["cathy@example.com", "-", "-"]]") - F05: row[isChild] read the isMinor column, [["alice@example.com", "minor", "minor"], ["betty@example.com", "minor", "minor"], ["cathy@example.com", "-", "-"]]: iif(("age" < 13), 'child', '-') and iif(("age" < 18), 'minor', '-') are both keyed by iif(("age" < ?), ?, ?)
Executed 3 tests, with 4 failures (0 unexpected) in 0.126 (0.126) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try createUsersTable()
   try insertUser("alice", age: 10); try insertUser("betty", age: 16); try insertUser("cathy", age: 40)
   let age = SQLite.Expression<Int?>("age")
   let children = caseWhen(age < 13, then: 1).else(0).sum
   let minors = caseWhen(age < 18, then: 1).else(0).sum
   let row = try db.pluck(users.select(children, minors))!
   print(row[children], row[minors])   // Optional(2) Optional(2); SQLite returned 1 and 2
   ```
2. Or run the proof: `swift test --filter F05Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F05Tests.swift](Tests/SQLiteTests/Verification/F05Tests.swift): three tests read back two CASE sums and two iif labels, `ntile(2)` and `ntile(4)` over one window, and two `count(*)` windows partitioned by `size > 20` and `size > 40`; each column must hold what SQLite returned for it.

**Suggested fix.** Key the column map by template plus bindings when there are bindings (the prover used `template` + `\0` + transcoded bindings in both `columnNamesForQuery` and `Row.get`); expressions without bindings keep their current key. With that change the proof and the full suite passed.

**Review.** Upheld. The reviewer confirmed the SQL and the SQLite values are right and only the lookup is wrong, and kept severity high: silently wrong results on ordinary input, such as the standard conditional-aggregation pivot.

<a id="f06"></a>

### F06: printf and format return Expression<String>, but SQLite returns NULL when the formatted text is empty, so reading the result traps, == "" matches no row and setters write NULL

**Severity:** high · **Lens:** found independently by both lenses (contract, engine) · **Area:** row values, printf, connection state (G5–G7) · **Kind:** crash  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/CoreFunctions.swift:820](Sources/SQLite/Typed/CoreFunctions.swift#L820), [Sources/SQLite/Typed/CoreFunctions.swift:840](Sources/SQLite/Typed/CoreFunctions.swift#L840), [Sources/SQLite/Typed/CoreFunctions.swift:864](Sources/SQLite/Typed/CoreFunctions.swift#L864), [Sources/SQLite/Typed/CoreFunctions.swift:884](Sources/SQLite/Typed/CoreFunctions.swift#L884), [Documentation/Index.md:2210](Documentation/Index.md#L2210), [Sources/SQLite/Helpers.swift:130](Sources/SQLite/Helpers.swift#L130)

**Expected.** Plan section 3, G6 fixes `printf(_ format: String, _ args: Expressible...) -> Expression<String>` and the `format` alias, and Index.md:2210 says "The result is an `Expression<String>`". A non-optional String expression must never yield NULL, so an empty formatted text must read as `""`, compare equal to `''`, and be writable to a NOT NULL column. ([lang_corefunc.html#format](https://www.sqlite.org/lang_corefunc.html#format) documents NULL only for a missing or NULL format.)

**Actual.** SQLite returns NULL whenever the formatted text is empty. With the system SQLite 3.54.0 (default trait) that covers every empty result: `printf('')`, `printf('%s','')`, `printf('%s',NULL)`, `printf('%.0s','abc')` and `format('')` are all NULL. Reading such a result traps (Helpers.swift:130) or throws `unexpectedNullValue`, `printf('%s', name) == ""` matches no row, and setting a NOT NULL column to it fails with "NOT NULL constraint failed". With the embedded SQLite 3.53.4 (`--traits SQLiteSwiftCSQLite`) only an empty format string (`printf('')`, `format('')`) gives NULL.

**Evidence.** The engine lens at d5b4f3c (`sqlite3` is the system SQLite 3.54.0):

```
$ sqlite3 :memory: "SELECT sqlite_version(); SELECT quote(printf('')), typeof(printf('')), quote(printf('%n')), typeof(format('')), quote(printf('%s','')), quote(printf('%s', NULL)), quote(printf('%.0s','abc')), quote(printf(NULL));"
3.54.0
NULL|null|NULL|null|NULL|NULL|NULL|NULL
$ sqlite3 :memory: "CREATE TABLE t(name TEXT NOT NULL); INSERT INTO t VALUES (''),('bob'); SELECT quote(printf('%s', name)), printf('%s', name) = '' FROM t;"
NULL|
'bob'|0
```

The proof at integration (`swift test --filter F06Tests`, first 3 of 9 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F06Tests.swift:44: error: -[SQLiteTests.F06Tests test_F06_anEmptyResult_isTheEmptyStringInRowsFiltersAndSetters] : XCTAssertEqual failed: threw error "Unexpected null value for column `printf(?, "email")`" - F06: SQLite returned NULL for printf('%s', "email")
Tests/SQLiteTests/Verification/F06Tests.swift:44: error: -[SQLiteTests.F06Tests test_F06_anEmptyResult_isTheEmptyStringInRowsFiltersAndSetters] : XCTAssertEqual failed: threw error "Unexpected null value for column `printf(?, "age")`" - F06: SQLite returned NULL for printf('%s', "age")
Tests/SQLiteTests/Verification/F06Tests.swift:44: error: -[SQLiteTests.F06Tests test_F06_anEmptyResult_isTheEmptyStringInRowsFiltersAndSetters] : XCTAssertEqual failed: threw error "Unexpected null value for column `printf(?)`" - F06: SQLite returned NULL for printf('')
Executed 3 tests, with 1 test skipped and 9 failures (6 unexpected) in 0.276 (0.277) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method (default trait) run:

   ```swift
   try createUsersTable()
   try db.run("INSERT INTO users (email) VALUES ('')")
   let email = SQLite.Expression<String>("email")
   print(try db.scalar(users.filter(printf("%s", email) == "").count))   // 0, not 1
   let formatted: String = try db.scalar(users.select(printf("%s", email)))   // traps: SQLite returned NULL
   ```
2. Or run the proof: `swift test --filter F06Tests` (it also fails, on fewer cases, with `swift test --traits SQLiteSwiftCSQLite --filter F06Tests`).

**Proof.** [Tests/SQLiteTests/Verification/F06Tests.swift](Tests/SQLiteTests/Verification/F06Tests.swift): empty results of `printf`/`format` (empty column, NULL argument, empty format) must read as `""` through `Row.get`, the subscript and `scalar` (the crashing reads run in a child process), `== ""` must match the row, and an update must write `""` to a NOT NULL column.

**Suggested fix.** Wrap both functions in `ifnull(…, '')` (the prover used `call ?? ""` on the `Expression<String?>` call), so the declared non-optional type holds on every SQLite version. With that change the proof passed under both traits.

**Review.** Upheld. The reviewer reproduced the NULLs with `sqlite3` 3.54.0, noted that SQLite's other string functions return `''` for empty results, and kept severity high: a trap or a silently wrong filter on ordinary input with the default trait.

<a id="f07"></a>

### F07: Documentation/Index.md "Describing a Schema at Run Time": the insert(columns:_:) example leaves out "tool", the NOT NULL primary-key column of the new__GALLERY table it copies into, so the documented copy fails on any non-empty table

**Severity:** low (reported as medium) · **Lens:** contract lens · **Area:** schema (G1, G8) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Documentation/Index.md:1811](Documentation/Index.md#L1811), [Documentation/Index.md:1816](Documentation/Index.md#L1816), [Documentation/Index.md:1834](Documentation/Index.md#L1834), [Documentation/Index.md:1852](Documentation/Index.md#L1852)

**Expected.** Index.md:1833-1835 says `insert(columns:_:)` "copies the rows of a query into the named columns", and the example at :1852 copies GALLERY into the `new__GALLERY` table the same section creates at :1808-1830. There `"tool"` is `TEXT NOT NULL` with no default (:1811) and part of `PRIMARY KEY ("name", "tool")` (:1816). Per [lang_insert.html](https://www.sqlite.org/lang_insert.html), columns left out of the column list get their default or NULL, so the example must name `tool` to work.

**Actual.** The documented copy `Table("new__GALLERY").insert(columns: [name, position], galleries.select(name, position))` throws `NOT NULL constraint failed: new__GALLERY.tool (code: 19)` as soon as GALLERY has a row; only an empty GALLERY "works", copying nothing. (The prover also reported that running the section's blocks top to bottom fails because the rename of `position` precedes the index and copy that use it; the reviewer dropped that part, see Review.)

**Evidence.** The contract lens at d5b4f3c (the section's blocks run in order):

```
Sources/SQLite/Core/Connection.swift:715: error: -[SQLiteTests.ZZG1G8DocCopyScratch test_documentation_runTimeSchema_copyExample_copiesIntoTheDocumentedTable] : failed: caught error: "NOT NULL constraint failed: new__GALLERY.tool (code: 19)"
```

The proof at integration (`swift test --filter F07Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F07Tests.swift:60: error: -[SQLiteTests.F07Tests test_F07_documentedCopy_copiesTheRowsOfItsQueryIntoTheDocumentedTable] : failed - F07: the documented copy must copy the 2 rows of its query into the table that the section creates as CREATE TABLE "new__GALLERY" ( "name" TEXT NOT NULL, "tool" TEXT NOT NULL, "position" INT NOT NULL, "code" TEXT GENERATED ALWAYS AS (upper("name")) STORED, CONSTRAINT "gallery_position_gte_0" CHECK ("position" >= 0), CONSTRAINT "gallery_tool_position_uniq" UNIQUE ("tool", "position"), PRIMARY KEY ("name", "tool"), CONSTRAINT "gallery_tool_fk" FOREIGN KEY ("tool") REFERENCES "TOOL" ("name") ON UPDATE CASCADE ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED ) STRICT; INSERT INTO "new__GALLERY" ("name", "position") SELECT "name", "position" FROM "GALLERY" threw NOT NULL constraint failed: new__GALLERY.tool (code: 19)
Executed 1 test, with 1 failure (0 unexpected) in 0.116 (0.117) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. Create GALLERY (name, tool, position) with one row and TOOL (name PRIMARY KEY) as the section's first block does, then run the section's second block (the `new__GALLERY` table) and its copy:

   ```swift
   let copied = try db.run(Table("new__GALLERY").insert(columns: [name, position], galleries.select(name, position)))
   // throws: NOT NULL constraint failed: new__GALLERY.tool (code: 19)
   ```
2. Or run the proof: `swift test --filter F07Tests` (it reads the CREATE TABLE and the copy from Index.md).

**Proof.** [Tests/SQLiteTests/Verification/F07Tests.swift](Tests/SQLiteTests/Verification/F07Tests.swift): builds the documented `new__GALLERY` from Index.md, fills GALLERY with two rows, and requires the documented copy to copy both rows into it.

**Suggested fix.** Name `tool` in the documented copy (`insert(columns: [name, tool, position], galleries.select(name, tool, position))`) and its SQL comment. The prover also reordered the block so the rename comes last; with the doc fix the corrected proof passes.

**Review.** Upheld with changes. The reviewer kept only the first half: the copy cannot work against the doc's own table. It dropped the "statements fail in the order written" half, because the section does not present its snippets as one script, and replaced the prover's two tests with one corrected test. Severity low (a wrong documentation example).

<a id="f08"></a>

### F08: transaction(_:block:) and savepoint(_:block:) hide a RAISE(ROLLBACK) error behind the failure of their own ROLLBACK ("cannot rollback - no transaction is active" / "no such savepoint")

**Severity:** medium · **Lens:** contract lens · **Area:** triggers (G2) · **Kind:** wrong result  
**Also upstream at fa0763a:** yes. The transaction helpers are upstream code and behave the same at fa0763a with a hand-written RAISE(ROLLBACK) trigger; the fork's `raise(.rollback, …)` makes the case a documented one.

**Locations:** [Sources/SQLite/Core/Connection.swift:737](Sources/SQLite/Core/Connection.swift#L737), [Sources/SQLite/Core/Connection.swift:745](Sources/SQLite/Core/Connection.swift#L745), [Sources/SQLite/Core/Connection.swift:747](Sources/SQLite/Core/Connection.swift#L747), [Sources/SQLite/Typed/Trigger.swift:49](Sources/SQLite/Typed/Trigger.swift#L49), [Sources/SQLite/Typed/Trigger.swift:85](Sources/SQLite/Typed/Trigger.swift#L85)

**Expected.** RAISE(ROLLBACK, msg) returns SQLITE_CONSTRAINT with msg ([lang_createtrigger.html#raise](https://www.sqlite.org/lang_createtrigger.html#raise)) after SQLite has rolled the transaction back ([lang_conflict.html](https://www.sqlite.org/lang_conflict.html)); a later ROLLBACK fails, harmlessly ([lang_transaction.html](https://www.sqlite.org/lang_transaction.html)). `db.transaction { … }` and `db.savepoint { … }` rethrow the error of their block, so the caller should see the RAISE message with code 19, as a plain `db.run` of the same insert shows.

**Actual.** The helpers' catch block (Connection.swift:745-747) runs `ROLLBACK TRANSACTION` / `ROLLBACK TO SAVEPOINT` unconditionally. RAISE(ROLLBACK) has already ended the transaction, so that statement fails and its error replaces the trigger's: `db.transaction` throws "cannot rollback - no transaction is active (code: 1)" and `db.savepoint("insert_labels")` throws "no such savepoint: insert_labels (code: 1)". The data is rolled back correctly; only the error is wrong.

**Evidence.** The contract lens at d5b4f3c (identical under `--traits SQLiteSwiftCSQLite`):

```
HEAD, labels.createTrigger("rb", .before, .insert) { raise(.rollback, "rolled back by trigger") }, then db.transaction { insert } and db.savepoint("sp") { insert }:
RUN[c2-transaction]: error cannot rollback - no transaction is active (code: 1)
STATE[c2]: inTransaction=false
RUN[c2-savepoint]: error no such savepoint: sp (code: 1)
(identical under --traits SQLiteSwiftCSQLite, SQLite 3.53.4)
```

The proof at integration (`swift test --filter F08Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F08Tests.swift:48: error: -[SQLiteTests.F08Tests test_F08_raiseRollbackInsideSavepoint_rethrowsTriggerError] : XCTAssertEqual failed: ("no labels") is not equal to ("no such savepoint: insert_labels") - F08: db.savepoint must throw the RAISE message, but threw "no such savepoint: insert_labels (code: 1)"
Tests/SQLiteTests/Verification/F08Tests.swift:48: error: -[SQLiteTests.F08Tests test_F08_raiseRollbackInsideSavepoint_rethrowsTriggerError] : XCTAssertEqual failed: ("19") is not equal to ("1") - F08: db.savepoint must throw SQLITE_CONSTRAINT (19), but threw "no such savepoint: insert_labels (code: 1)"
Tests/SQLiteTests/Verification/F08Tests.swift:36: error: -[SQLiteTests.F08Tests test_F08_raiseRollbackInsideTransaction_rethrowsTriggerError] : XCTAssertEqual failed: ("no labels") is not equal to ("cannot rollback - no transaction is active") - F08: db.transaction must throw the RAISE message, but threw "cannot rollback - no transaction is active (code: 1)"
Executed 2 tests, with 4 failures (0 unexpected) in 0.118 (0.119) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let labels = Table("LABEL")
   let label = SQLite.Expression<String>("label")
   try db.run(labels.create { t in t.column(label) })
   try db.run(labels.createTrigger("rb", .before, .insert) { raise(.rollback, "rolled back by trigger") })
   do { try db.transaction { try db.run(labels.insert(label <- "x")) } } catch { print(error) }
   // cannot rollback - no transaction is active (code: 1)
   ```
2. Or run the proof: `swift test --filter F08Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F08Tests.swift](Tests/SQLiteTests/Verification/F08Tests.swift): inside `db.transaction` and `db.savepoint`, an insert that fires `raise(.rollback, "no labels")` must surface as `Result.error` with message "no labels" and code 19, as a plain `db.run` does; the rollback itself is also checked.

**Suggested fix.** In the catch block, run the ROLLBACK only while `isInTransaction` is still true, then rethrow the original error. With that 8-line change the proof passed.

**Review.** Upheld. The reviewer confirmed SQLite's documented behaviour, reproduced it at fa0763a with a raw trigger, and upheld the finding at medium: wrong error identity on a documented trigger action, with no data loss.

<a id="f09"></a>

### F09: dropTrigger always qualifies the trigger name with the database of the Table or View, so it cannot drop a temporary trigger created through a main- or attached-qualified Table or View, and dropTrigger(ifExists: true) succeeds while the trigger keeps firing

**Severity:** medium · **Lens:** found independently by both lenses (contract, engine) · **Area:** triggers (G2) · **Kind:** wrong SQL, wrong result  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/Trigger.swift:538](Sources/SQLite/Typed/Trigger.swift#L538), [Sources/SQLite/Typed/Trigger.swift:553](Sources/SQLite/Typed/Trigger.swift#L553), [Sources/SQLite/Typed/Trigger.swift:557](Sources/SQLite/Typed/Trigger.swift#L557), [Sources/SQLite/Typed/Trigger.swift:270](Sources/SQLite/Typed/Trigger.swift#L270), [Sources/SQLite/Typed/Trigger.swift:386](Sources/SQLite/Typed/Trigger.swift#L386), [Sources/SQLite/Typed/Trigger.swift:514](Sources/SQLite/Typed/Trigger.swift#L514)

**Expected.** A trigger created through a Table or View can be dropped through it, and `dropTrigger(ifExists: true)` followed by `createTrigger(ifNotExists: true)` installs the new body. SQLite allows a TEMP trigger on a table in another database and recommends qualifying the table, e.g. "main.tab1" ([lang_createtrigger.html](https://www.sqlite.org/lang_createtrigger.html)); such a trigger lives in `temp` ([lang_droptrigger.html](https://www.sqlite.org/lang_droptrigger.html)), and a qualified name searches only that schema ([lang_naming.html](https://www.sqlite.org/lang_naming.html)).

**Actual.** `createTrigger(_:temporary: true, …)` on `Table("LABEL", database: "main")` emits `CREATE TEMPORARY TRIGGER "guard_labels" BEFORE INSERT ON "main"."LABEL" …`, and the trigger lands in `sqlite_temp_master`. `dropTrigger` on the same Table emits `DROP TRIGGER IF EXISTS "main"."guard_labels"` (Trigger.swift:557), which succeeds and does nothing; a following `createTrigger(ifNotExists: true)` keeps the old body. Through an attached-qualified View, `DROP TRIGGER "aux"."insert_item_name"` fails with "no such trigger". The engine lens's 240-case create/fire/drop matrix had 48 failures; both samples it kept are this case (a main-qualified table and an attached-qualified view).

**Evidence.** The engine lens's create/fire/drop matrix and replace probe at d5b4f3c:

```
PROBE-MATRIX passes=192 failures=48
PROBE-MATRIX FAIL trg_main-qualified_BEFORE_insert_true_false
  sql=CREATE TEMPORARY TRIGGER "trg_main-qualified_BEFORE_insert_true_false" BEFORE INSERT ON "main"."t" FOR EACH ROW BEGIN SELECT RAISE(ABORT, 'fired:trg_main-qualified_BEFORE_insert_true_false'); END
  create=OK landed=["temp"] expected=temp
  fire=ERR(19): fired:trg_main-qualified_BEFORE_insert_true_false
  drop=DROP TRIGGER "main"."trg_main-qualified_BEFORE_insert_true_false" -> ERR(1): no such trigger: main.trg_main-qualified_BEFORE_insert_true_false remaining=["temp"]
PROBE-MATRIX FAIL trg_view-aux_INSTEAD_OF_insert_true_false
  sql=CREATE TEMPORARY TRIGGER "trg_view-aux_INSTEAD_OF_insert_true_false" INSTEAD OF INSERT ON "aux"."v2" FOR EACH ROW BEGIN SELECT RAISE(ABORT, 'fired:trg_view-aux_INSTEAD_OF_insert_true_false'); END
  create=OK landed=["temp"] expected=temp
  fire=ERR(19): fired:trg_view-aux_INSTEAD_OF_insert_true_false
  drop=DROP TRIGGER "aux"."trg_view-aux_INSTEAD_OF_insert_true_false" -> ERR(1): no such trigger: aux.trg_view-aux_INSTEAD_OF_insert_true_false remaining=["temp"]
PROBE-REPLACE drop=DROP TRIGGER IF EXISTS "aux"."guard_t" -> OK
PROBE-REPLACE create=CREATE TEMPORARY TRIGGER IF NOT EXISTS "guard_t" BEFORE INSERT ON "aux"."t" FOR EACH ROW BEGIN SELECT RAISE(ABORT, 'v2'); END -> OK
PROBE-REPLACE insert -> ERR(19): v1
PROBE-REPLACE temp triggers=["guard_t :: CREATE TRIGGER \"guard_t\" BEFORE INSERT ON \"aux\".\"t\" FOR EACH ROW BEGIN SELECT RAISE(ABORT, \'v1\'); END"]
```

The proof at integration (`swift test --filter F09Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F09Tests.swift:64: error: -[SQLiteTests.F09Tests test_F09_dropTrigger_onAttachedView_dropsTemporaryTriggerCreatedThroughIt] : XCTAssertNoThrow failed: threw error "no such trigger: aux.insert_item_name (code: 1)" - F09: DROP TRIGGER "aux"."insert_item_name" did not find the temporary trigger created through the same view
Tests/SQLiteTests/Verification/F09Tests.swift:65: error: -[SQLiteTests.F09Tests test_F09_dropTrigger_onAttachedView_dropsTemporaryTriggerCreatedThroughIt] : XCTAssertEqual failed: ("[]") is not equal to ("["insert_item_name"]") - F09: the temporary trigger is still in sqlite_temp_master after DROP TRIGGER "aux"."insert_item_name"
Tests/SQLiteTests/Verification/F09Tests.swift:39: error: -[SQLiteTests.F09Tests test_F09_dropTriggerIfExists_onMainQualifiedTable_letsTemporaryTriggerBeReplaced] : XCTAssertEqual failed: ("[]") is not equal to ("["guard_labels"]") - F09: DROP TRIGGER IF EXISTS "main"."guard_labels" ran without error and left the temporary trigger in sqlite_temp_master
Executed 2 tests, with 4 failures (0 unexpected) in 0.124 (0.124) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE \"LABEL\" (label TEXT)")
   let qualified = Table("LABEL", database: "main")
   try db.run(qualified.createTrigger("tmp", temporary: true, .before, .insert) { raise(.ignore) })
   try db.run(qualified.dropTrigger("tmp", ifExists: true))   // DROP TRIGGER IF EXISTS "main"."tmp": no error
   print(try db.scalar("SELECT count(*) FROM sqlite_temp_master WHERE type = 'trigger'"))   // Optional(1): the trigger is still there
   ```
2. Or run the proof: `swift test --filter F09Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F09Tests.swift](Tests/SQLiteTests/Verification/F09Tests.swift): a temporary trigger created through a main-qualified Table must be gone after `dropTrigger(ifExists: true)` so that a new body can replace it, and one created through an attached-qualified View must be dropped by `dropTrigger`.

**Suggested fix.** Add a `temporary: Bool = false` parameter to `Table.dropTrigger` and `View.dropTrigger` that qualifies the name with `temp` (and document it next to `createTrigger(temporary:)`). This is additive API, so the proof as written needs a two-word change (`temporary: true`) to use it; with that, it passed. An alternative that keeps the current signature is to leave the trigger name unqualified when the Table's database is `main`.

**Review.** Upheld. The reviewer fetched the three SQLite pages, confirmed the trigger stays in `temp`, and upheld the finding at medium. It noted that the proof needs the small API addition named above to pass, which is the fix the prover tested.

<a id="f10"></a>

### F10: transcode writes Double ±infinity and NaN as the bare words inf, -inf and nan, which SQLite reads as column names: triggers and views are created but fail when they fire or are queried, and DEFAULT, CHECK and partial-index WHERE statements are rejected

**Severity:** medium · **Lens:** found independently by both lenses (contract, engine) · **Area:** triggers (G2), CASE and iif (G4), schema (G1, G8), row values, printf, connection state (G5–G7) · **Kind:** wrong SQL, escaping / injection  
**Also upstream at fa0763a:** yes. `transcode()` (Helpers.swift) is byte-identical to fa0763a, and an upstream CHECK or DEFAULT with infinity fails the same way; the fork's trigger, CASE, ColumnSpec, RowValue and printf builders inline values through it.

**Locations:** [Sources/SQLite/Helpers.swift:119](Sources/SQLite/Helpers.swift#L119), [Sources/SQLite/Helpers.swift:120](Sources/SQLite/Helpers.swift#L120), [Sources/SQLite/Typed/Expression.swift:79](Sources/SQLite/Typed/Expression.swift#L79), [Sources/SQLite/Typed/Trigger.swift:264](Sources/SQLite/Typed/Trigger.swift#L264), [Sources/SQLite/Typed/Trigger.swift:550](Sources/SQLite/Typed/Trigger.swift#L550), [Sources/SQLite/Typed/Schema.swift:186](Sources/SQLite/Typed/Schema.swift#L186), [Documentation/Index.md:1873](Documentation/Index.md#L1873)

**Expected.** Statements that cannot take parameters (CREATE TRIGGER, CREATE VIEW, DEFAULT, CHECK, a partial index's WHERE) get their values written by `asSQL()` through `transcode`, and the library promises each value is "written into it as a literal, quoted by the library" (Trigger.swift:264-266, Index.md:1873-1875). A literal must mean what the bound value means: infinity is a REAL (SQLite's own `quote()` writes it as `9.0e+999`), and a bound NaN is stored as NULL.

**Actual.** `transcode` falls through to `"\(binding)"` for a `Double`, which writes `inf`, `-inf` and `nan`. SQLite reads those as column names: a trigger whose WHEN or body holds them is created, then every INSERT on its table fails with "no such column: inf"; a view built from a CASE with `.infinity` fails when queried; `DEFAULT (inf)` is rejected as "not constant", and CHECK and partial-index WHERE with `inf` fail with "no such column: inf".

**Evidence.** The engine lens (triggers) at d5b4f3c:

```
PROBE-VAL FAIL double inf
  sql="CREATE TRIGGER \"trg\" AFTER INSERT ON \"t\" FOR EACH ROW BEGIN INSERT INTO \"log\" (\"d\") VALUES (inf); END"
  create=OK fire=ERR(1): no such column: inf got=<none> expected=inf typeof=-
PROBE-VAL FAIL double -inf
  sql="CREATE TRIGGER \"trg\" AFTER INSERT ON \"t\" FOR EACH ROW BEGIN INSERT INTO \"log\" (\"d\") VALUES (-inf); END"
  create=OK fire=ERR(1): no such column: inf got=<none> expected=-inf typeof=-
```

The proof at integration (`swift test --filter F10Tests`, first 3 of 6 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F10Tests.swift:74: error: -[SQLiteTests.F10Tests test_F10_schema_withNonFiniteDoublesInDefaultCheckAndIndex_isAccepted] : failed - F10: SQLite should accept the statement, but reports "default value of column [ceiling] is not constant (code: 1)" for: CREATE TABLE "DEFAULTS" ("ceiling" REAL DEFAULT (inf), "floor" REAL DEFAULT (-inf), "undefined" REAL DEFAULT (nan))
Tests/SQLiteTests/Verification/F10Tests.swift:87: error: -[SQLiteTests.F10Tests test_F10_schema_withNonFiniteDoublesInDefaultCheckAndIndex_isAccepted] : failed - F10: SQLite should accept the statement, but reports "no such column: inf (code: 1)" for: CREATE TABLE "MEASURE" ("value" REAL NOT NULL, CONSTRAINT "value_is_finite" CHECK ("value" < inf))
Tests/SQLiteTests/Verification/F10Tests.swift:96: error: -[SQLiteTests.F10Tests test_F10_schema_withNonFiniteDoublesInDefaultCheckAndIndex_isAccepted] : failed - F10: SQLite should accept the statement, but reports "no such column: inf (code: 1)" for: CREATE INDEX "finite_readings" ON "READING" ("value") WHERE ("value" > -inf)
Executed 3 tests, with 6 failures (1 unexpected) in 0.129 (0.129) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE log (d REAL)")
   let d = SQLite.Expression<Double?>("d")
   try db.run(Table("t").createTrigger("trg", .after, .insert) { Table("log").insert(d <- .infinity) })
   // … INSERT INTO "log" ("d") VALUES (inf); END   (created without error)
   try db.run("INSERT INTO t VALUES (1)")   // throws: no such column: inf
   ```
2. Or run the proof: `swift test --filter F10Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F10Tests.swift](Tests/SQLiteTests/Verification/F10Tests.swift): a trigger with ±infinity in its WHEN and ±infinity and NaN in its body must fire and store what the bound values store (inf, -inf, NULL); a view from a CASE with infinity must return infinity; and a table with infinite/NaN DEFAULTs, a CHECK against infinity and a partial index on `> -infinity` must be accepted.

**Suggested fix.** Give `transcode` explicit cases: NaN → `NULL` (what `sqlite3_bind_double` stores), ±infinity → `9e999` / `-9e999` (a REAL literal that overflows to infinity, matching SQLite's own `quote()`). With that 6-line change all six F10 failures passed.

**Review.** Upheld. The reviewer confirmed `transcode` and `asSQL` are unchanged from fa0763a and that every builder in the proof inlines through them, and kept severity medium: loud failures with non-finite values, which are plausible but not ordinary input; the trigger case makes a table unwritable until the trigger is dropped.

<a id="f11"></a>

### F11: WindowFrame's doc says SQLite reports a frame it does not accept when the statement is prepared, but a negative offset passes prepare and fails only at step, which traps the documented for-in loop

**Severity:** medium · **Lens:** found independently by both lenses (contract, engine) · **Area:** window functions (G3) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/WindowFunctions.swift:47](Sources/SQLite/Typed/WindowFunctions.swift#L47), [Sources/SQLite/Typed/WindowFunctions.swift:69](Sources/SQLite/Typed/WindowFunctions.swift#L69), [Sources/SQLite/Typed/WindowFunctions.swift:75](Sources/SQLite/Typed/WindowFunctions.swift#L75), [Sources/SQLite/Typed/WindowFunctions.swift:84](Sources/SQLite/Typed/WindowFunctions.swift#L84), [Sources/SQLite/Core/Statement.swift:233](Sources/SQLite/Core/Statement.swift#L233)

**Expected.** WindowFrame's doc comment (WindowFunctions.swift:47-48): "SQLite reports a frame it does not accept, such as one that ends before it starts, when the statement is prepared." SQLite does not accept a negative offset ([windowfunctions.html, frame specifications](https://www.sqlite.org/windowfunctions.html#frame_specifications): "<expr> must be a non-negative constant numeric expression"). So, by the doc, `db.prepare` of a query with `.rows(.preceding(-1))` throws.

**Actual.** `Bound.preceding(Int)` and `Bound.following(Int)` accept any `Int` and render it as written (`-1 PRECEDING`). SQLite checks offsets in the compiled program (EXPLAIN shows `MustBeInt`/`Ge`, then `Halt` with "frame starting offset must be a non-negative integer"), so `sqlite3_prepare_v2` succeeds and only the first step fails. `db.prepare(query)` and `prepareRowIterator(query)` both succeed; the `for row in try db.prepare(query)` loop that Index.md shows for windowed queries then traps in the `try!` of `FailableIterator.next` (Statement.swift:233). On an empty table nothing is reported at all.

**Evidence.** The engine lens at d5b4f3c (identical under `--traits SQLiteSwiftCSQLite`):

```
HEAD (identical under --traits SQLiteSwiftCSQLite, 3.53.4):
PROBE negative: prepareRowIterator succeeded
PROBE negative: iteration threw frame starting offset must be a non-negative integer (code: 1)
PROBE negative: db.prepare(query) succeeded (no error at prepare)
PROBE stage 90x STEP-ERROR: frame ending offset must be a non-negative integer (code: 1)
```

The proof at integration (`swift test --filter F11Tests`, all 3 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F11Tests.swift:62: error: -[SQLiteTests.F11Tests test_F11_negativeOffset_isReportedWhenTheStatementIsPrepared] : XCTAssertThrowsError failed: did not throw an error - F11: a frame with a negative offset must be reported when the statement is prepared; db.prepare succeeded for SELECT sum("size") OVER (ORDER BY "position" ROWS BETWEEN -1 PRECEDING AND CURRENT ROW) FROM "pictures" ORDER BY "position" and stepping it threw "frame starting offset must be a non-negative integer (code: 1)"
Tests/SQLiteTests/Verification/F11Tests.swift:62: error: -[SQLiteTests.F11Tests test_F11_negativeOffset_isReportedWhenTheStatementIsPrepared] : XCTAssertThrowsError failed: did not throw an error - F11: a frame with a negative offset must be reported when the statement is prepared; db.prepare succeeded for SELECT sum("size") OVER (ORDER BY "position" ROWS BETWEEN CURRENT ROW AND -1 FOLLOWING) FROM "pictures" ORDER BY "position" and stepping it threw "frame ending offset must be a non-negative integer (code: 1)"
Tests/SQLiteTests/Verification/F11Tests.swift:68: error: -[SQLiteTests.F11Tests test_F11_negativeOffset_isReportedWhenTheStatementIsPrepared] : XCTAssertTrue failed - child F11Tests/test_F11_negativeOffset_crashBody_iteratesAsDocumented crashed (signal 5):
SQLite/Statement.swift:233: Fatal error: 'try!' expression unexpectedly raised an error: frame starting offset must be a non-negative integer (code: 1)
Executed 2 tests, with 1 test skipped and 3 failures (0 unexpected) in 0.288 (0.289) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER); INSERT INTO pictures VALUES (1, 10), (2, 20)")
   let pictures = Table("pictures")
   let position = SQLite.Expression<Int>("position")
   let size = SQLite.Expression<Int>("size")
   let running = size.sum.over(WindowSpec(orderBy: [position], frame: .rows(.preceding(-1))))
   let rows = try db.prepare(pictures.select(running))   // does not throw
   for row in rows { _ = row[running] }                    // Fatal error: 'try!' … frame starting offset must be a non-negative integer
   ```
2. Or run the proof: `swift test --filter F11Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F11Tests.swift](Tests/SQLiteTests/Verification/F11Tests.swift): a negative start offset and a negative end offset must each make `db.prepare` throw, as the doc says; and the documented `for row in try db.prepare(query)` loop over such a frame must not crash (child process).

**Suggested fix.** Either keep the promise or change it. The prover kept it: a frame whose offsets SQLite would reject is rendered as `CURRENT ROW AND 1 PRECEDING`, which SQLite rejects at prepare; with that check-only change the proof passed. If the fork prefers to document that offsets are checked when the statement runs, the doc, the Index.md loop and the proof's prepare assertion must change together.

**Review.** Upheld with changes. The reviewer kept the negative-offset part and dropped the prover's second test: `.rows(.preceding(1), .preceding(2))` ("ends before it starts" in the doc's own words) is a legal empty frame that SQLite and the SQL standard allow, so asserting an error there was wrong. Severity medium: reachable with a computed offset such as `windowSize - 1`, and silent on empty fixtures.

<a id="f12"></a>

### F12: A CASE or iif passed as a column-level check: (TableBuilder.column, Table.addColumn) renders CHECK CASE … / CHECK iif(…) without the parentheses SQLite requires, so SQLite rejects the CREATE TABLE / ALTER TABLE

**Severity:** medium · **Lens:** engine lens · **Area:** CASE and iif (G4) · **Kind:** wrong SQL  
**Also upstream at fa0763a:** yes. The column-level `CHECK` rendering in Schema.swift is upstream code (an upstream `check: !flag` fails the same way); upstream operators parenthesize their own result, while the fork's CASE and iif do not.

**Locations:** [Sources/SQLite/Typed/Schema.swift:629](Sources/SQLite/Typed/Schema.swift#L629), [Sources/SQLite/Typed/Schema.swift:230](Sources/SQLite/Typed/Schema.swift#L230), [Sources/SQLite/Typed/Schema.swift:66](Sources/SQLite/Typed/Schema.swift#L66), [Sources/SQLite/Typed/CaseExpression.swift:18](Sources/SQLite/Typed/CaseExpression.swift#L18), [Sources/SQLite/Typed/CaseExpression.swift:801](Sources/SQLite/Typed/CaseExpression.swift#L801), [Sources/SQLite/Typed/Schema+Dynamic.swift:442](Sources/SQLite/Typed/Schema+Dynamic.swift#L442)

**Expected.** SQLite's column-constraint grammar is `CHECK ( expr )`, with literal parentheses ([lang_createtable.html](https://www.sqlite.org/lang_createtable.html)), and a CHECK "may be attached to a column definition or specified as a table constraint. In practice it makes no difference". `sqlite3` 3.54.0 rejects `CHECK CASE …` and `CHECK iif(…)` ("near "CASE": syntax error") and accepts them in parentheses.

**Actual.** `definition()` (Schema.swift:629) writes `CHECK` followed by the bare expression. The fork's `CASE … END` (CaseExpression.swift:18) and `iif(…)` (:801) do not wrap themselves, so a column-level check built from them is invalid SQL: `CREATE TABLE "f12_media" ("amount" INTEGER NOT NULL CHECK CASE WHEN ("amount" > 0) THEN 1 ELSE 0 END, …)` fails with `near "CASE": syntax error`, and `addColumn(…, check: iif(…))` fails the same way. A table-level `t.check(…)` and `ColumnSpec(check:)` are fine (the fork's `parenthesized` helper at Schema+Dynamic.swift:442 wraps those).

**Evidence.** The engine lens (CASE) at d5b4f3c:

```
PROBE colcheck-case SQL: CREATE TABLE "sc1" ("x" INTEGER NOT NULL CHECK CASE WHEN ("x" > 0) THEN 1 ELSE 0 END)
PROBE colcheck-case ERROR: near "CASE": syntax error (code: 1)
PROBE colcheck-caseEnd SQL: CREATE TABLE "sc2" ("x" INTEGER NOT NULL CHECK CASE WHEN ("x" > 0) THEN 1 END)
PROBE colcheck-caseEnd ERROR: near "CASE": syntax error (code: 1)
PROBE colcheck-simple SQL: CREATE TABLE "sc3" ("y" TEXT NOT NULL CHECK CASE "y" WHEN 'ok' THEN 1 ELSE 0 END)
```

The proof at integration (`swift test --filter F12Tests`, all 3 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F12Tests.swift:58: error: -[SQLiteTests.F12Tests test_F12_addColumnCheckWithCase_addsColumnThatEnforcesIt] : failed - F12: SQLite should accept an ALTER TABLE whose addColumn check: is a CASE, but it was rejected with "near "CASE": syntax error (code: 1)": ALTER TABLE "f12_numbers" ADD COLUMN "score" INTEGER CHECK CASE WHEN ("score" < 0) THEN 0 ELSE 1 END
Tests/SQLiteTests/Verification/F12Tests.swift:25: error: -[SQLiteTests.F12Tests test_F12_columnCheckWithCase_createsTableThatEnforcesIt] : failed - F12: SQLite should accept a CREATE TABLE whose column check: is a CASE, but it was rejected with "near "CASE": syntax error (code: 1)": CREATE TABLE "f12_media" ("amount" INTEGER NOT NULL CHECK CASE WHEN ("amount" > 0) THEN 1 ELSE 0 END, "kind" TEXT NOT NULL CHECK CASE "kind" WHEN 'image' THEN 1 WHEN 'video' THEN 1 ELSE 0 END)
Tests/SQLiteTests/Verification/F12Tests.swift:43: error: -[SQLiteTests.F12Tests test_F12_columnCheckWithIif_createsTableThatEnforcesIt] : failed - F12: SQLite should accept a CREATE TABLE whose column check: is an iif, but it was rejected with "near "iif": syntax error (code: 1)": CREATE TABLE "f12_counts" ("amount" INTEGER NOT NULL CHECK iif(("amount" >= 0), 1, 0))
Executed 3 tests, with 3 failures (0 unexpected) in 0.122 (0.123) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let x = SQLite.Expression<Int>("x")
   try db.run(Table("positive").create { t in t.column(x, check: caseWhen(x > 0, then: true).else(false)) })
   // CREATE TABLE "positive" ("x" INTEGER NOT NULL CHECK CASE WHEN ("x" > 0) THEN 1 ELSE 0 END)
   // throws: near "CASE": syntax error (code: 1)
   ```
2. Or run the proof: `swift test --filter F12Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F12Tests.swift](Tests/SQLiteTests/Verification/F12Tests.swift): CREATE TABLE with a searched CASE, a simple CASE and an iif as column checks, and ALTER TABLE ADD COLUMN with a CASE check, must be accepted, and each check must then reject a violating row.

**Suggested fix.** Parenthesize the column-level check the way `ColumnSpec` already does: make the fork's `parenthesized(_:)` helper internal and use it in `definition()`. With that 2-line change all three F12 tests passed.

**Review.** Upheld. Upheld at medium: SQLite rejects the statement at once, so it cannot go unnoticed and no data is lost, and workarounds exist (a table-level check, `ColumnSpec`), but a CASE or iif as a column check is a natural use of the new G4 API.

<a id="f13"></a>

### F13: Index.md's Statement.parameterCount example prepares INSERT INTO users (email, age), but the users table its section creates has no age column, so db.prepare throws before parameterCount is reached

**Severity:** low (reported as medium) · **Lens:** contract lens · **Area:** row values, printf, connection state (G5–G7) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Documentation/Index.md:2621](Documentation/Index.md#L2621), [Documentation/Index.md:2541](Documentation/Index.md#L2541)

**Expected.** A documentation example runs with the declarations its section shows (plan section 1, rule 9: each package ships a documentation snippet meant to go upstream). "Inspecting Statements and Connection State" is a subsection of "Executing Arbitrary SQL", whose script (Index.md:2539-2555) creates `users (id INTEGER PRIMARY KEY NOT NULL, email TEXT UNIQUE NOT NULL, name TEXT)`.

**Actual.** After the section's script, `db.prepare("INSERT INTO users (email, age) VALUES (?, ?)")` (Index.md:2621) throws `table users has no column named age (code: 1)`, so `stmt.parameterCount // 2` (:2622) is never reached. `sqlite3` 3.54.0 gives the same error.

**Evidence.** The contract lens at d5b4f3c:

```
E4 error: table users has no column named age (code: 1)

Candidate test (the documented CREATE TABLE and prepare are read from Index.md):
Sources/SQLite/Core/Connection.swift:724: error: -[SQLiteTests.ZZVerifySmallCandidates test_parameterCountDocExample_preparesAgainstTheUsersTableItsSectionCreates] : failed: caught error: "table users has no column named age (code: 1)"
```

The proof at integration (`swift test --filter F13Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F13Tests.swift:34: error: -[SQLiteTests.F13Tests test_F13_parameterCountExample_preparesAgainstTheTablesItsSectionCreates] : XCTAssertNoThrow failed: threw error "table users has no column named age (code: 1)" - F13: the parameterCount example must prepare against the tables that "Executing Arbitrary SQL" declares, but db.prepare("INSERT INTO users (email, age) VALUES (?, ?)") threw
Executed 1 test, with 1 failure (0 unexpected) in 0.131 (0.131) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run the section's CREATE TABLE (Index.md:2541), then the example:

   ```swift
   try db.execute("CREATE TABLE users (id INTEGER PRIMARY KEY NOT NULL, email TEXT UNIQUE NOT NULL, name TEXT)")
   let stmt = try db.prepare("INSERT INTO users (email, age) VALUES (?, ?)")   // throws: table users has no column named age
   ```
2. Or run the proof: `swift test --filter F13Tests` (it reads the SQL from Index.md).

**Proof.** [Tests/SQLiteTests/Verification/F13Tests.swift](Tests/SQLiteTests/Verification/F13Tests.swift): runs the SQL that "Executing Arbitrary SQL" runs before the example (read from Index.md), then requires the example's statement to prepare and its `parameterCount` to equal the documented value.

**Suggested fix.** Use a column the section's table has, e.g. `INSERT INTO users (email, name) VALUES (?, ?)`. With that one-line doc change the proof passed.

**Review.** Upheld with changes. The reviewer confirmed the parent section is byte-identical to upstream and the subsection is the fork's (commit c33b79d, G7), and replaced the proof with one that accepts any correct rewording of the example (the original rejected some). Severity low: a wrong documentation example.

<a id="f14"></a>

### F14: RowValue in(_:) and == return non-optional Expression<Bool>, but SQLite evaluates row-value comparisons to NULL (a NULL element, a NULL subquery column, a subquery with no row), so row.get throws unexpectedNullValue and row[…] traps

**Severity:** medium · **Lens:** found independently by both lenses (contract, engine) · **Area:** row values, printf, connection state (G5–G7) · **Kind:** crash  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/RowValue.swift:56](Sources/SQLite/Typed/RowValue.swift#L56), [Sources/SQLite/Typed/RowValue.swift:71](Sources/SQLite/Typed/RowValue.swift#L71), [Sources/SQLite/Typed/RowValue.swift:99](Sources/SQLite/Typed/RowValue.swift#L99), [Sources/SQLite/Typed/RowValue.swift:118](Sources/SQLite/Typed/RowValue.swift#L118), [Sources/SQLite/Typed/Query.swift:1236](Sources/SQLite/Typed/Query.swift#L1236), [Sources/SQLite/Helpers.swift:130](Sources/SQLite/Helpers.swift#L130)

**Expected.** Row-value comparisons use three-valued logic. [rowvalue.html](https://www.sqlite.org/rowvalue.html) 2.1: the result is NULL when replacing the NULLs could make it true or false, e.g. `(1,2,3) = (1,NULL,3)`; 2.2 shows `(1,3,5) IN (SELECT * FROM t2)` evaluating to NULL; [lang_expr.html](https://www.sqlite.org/lang_expr.html) section 11: a scalar subquery with no row is NULL. So these builders can yield NULL and must be typed `Expression<Bool?>`, as upstream types its nullable comparisons.

**Actual.** All four builders (RowValue.swift:56 `in(QueryType)`, :71 `in([RowValue])`, :99 `== RowValue`, :118 `== QueryType`) return `Expression<Bool>`. With `t(a NOT NULL, b NOT NULL) = (1, 2)`, `RowValue(a, b) == noRows.select(x, y).limit(1)`, `RowValue(a, b).in(nullRow.select(x, y))` with `(1, NULL)`, `in([RowValue(1, nil)])` and `== RowValue(1, nil)` are all NULL in SQLite. Reading them throws `unexpectedNullValue` through `Row.get`, traps through the subscript, and `scalar` traps at Helpers.swift:130, even when every Swift expression involved is non-optional.

**Evidence.** The engine lens at d5b4f3c (default trait):

```
Default trait (SQLite 3.54.0). t(a NOT NULL, b NOT NULL) = (1,2),(3,4); s(x NOT NULL, y) = (1, NULL):
EXP: SQL: SELECT "a", (("a", "b") = (SELECT "x", "y" FROM "s" WHERE ("x" = 99))), (("a", "b") IN (SELECT "x", "y" FROM "s")) FROM "t" ORDER BY "a"
EXP: a=1 eqEmpty threw: Unexpected null value for column `(("a", "b") = (SELECT "x", "y" FROM "s" WHERE ("x" = ?)))`
EXP: a=1 inNull threw: Unexpected null value for column `(("a", "b") IN (SELECT "x", "y" FROM "s"))`
```

The proof at integration (`swift test --filter F14Tests`, first 3 of 5 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F14Tests.swift:61: error: -[SQLiteTests.F14Tests test_F14_rowValueConditionsThatSQLiteEvaluatesToNull_readBackAsNil] : XCTAssertNil failed: threw error "Unexpected null value for column `(("a", "b") = (SELECT "x", "y" FROM "no_rows" LIMIT 1))`" - F14: == subquery without rows: (("a", "b") = (SELECT "x", "y" FROM "no_rows" LIMIT 1)) is NULL in SQLite, so reading it must give nil
Tests/SQLiteTests/Verification/F14Tests.swift:61: error: -[SQLiteTests.F14Tests test_F14_rowValueConditionsThatSQLiteEvaluatesToNull_readBackAsNil] : XCTAssertNil failed: threw error "Unexpected null value for column `(("a", "b") IN (SELECT "x", "y" FROM "null_row"))`" - F14: in(subquery) returning (1, NULL): (("a", "b") IN (SELECT "x", "y" FROM "null_row")) is NULL in SQLite, so reading it must give nil
Tests/SQLiteTests/Verification/F14Tests.swift:61: error: -[SQLiteTests.F14Tests test_F14_rowValueConditionsThatSQLiteEvaluatesToNull_readBackAsNil] : XCTAssertNil failed: threw error "Unexpected null value for column `(("a", "b") IN (VALUES (?, ?)))`" - F14: in(rows) with the row (1, NULL): (("a", "b") IN (VALUES (1, NULL))) is NULL in SQLite, so reading it must give nil
Executed 3 tests, with 1 test skipped and 5 failures (4 unexpected) in 0.282 (0.282) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE t (a INTEGER NOT NULL, b INTEGER NOT NULL); INSERT INTO t VALUES (1, 2); CREATE TABLE s (x INTEGER NOT NULL, y INTEGER NOT NULL)")
   let a = SQLite.Expression<Int>("a"), b = SQLite.Expression<Int>("b")
   let x = SQLite.Expression<Int>("x"), y = SQLite.Expression<Int>("y")
   let condition = RowValue(a, b) == Table("s").select(x, y).limit(1)   // Expression<Bool>; SQLite: NULL
   let row = try db.pluck(Table("t").select(condition))!
   print(row[condition])   // Fatal error: 'try!' … Unexpected null value
   ```
2. Or run the proof: `swift test --filter F14Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F14Tests.swift](Tests/SQLiteTests/Verification/F14Tests.swift): four row-value conditions that SQLite evaluates to NULL must read back as `nil` through `Row.get` (after a precondition check that SQLite really returns NULL), and the subscript read of one of them must not crash (child process).

**Suggested fix.** Return `Expression<Bool?>` from the four builders (the fork's own RowValueTests then need their type annotations updated, which the plan allows for fork tests). With that change the proof passed. Filters keep working, since `filter` accepts `Expression<Bool?>`.

**Review.** Upheld with changes. The reviewer reproduced the four NULLs and the controls with `sqlite3` 3.54.0 and could not refute the finding; it changed only the proof's documentation and added one precondition check. Severity medium: NULL elements and empty subqueries are an edge of real use, and the failure is a trap.

<a id="f15"></a>

### F15: make coverage exits 0 with no report when llvm-cov fails: the llvm-cov report | awk pipeline runs without pipefail, and awk never requires a TOTAL row

**Severity:** medium · **Lens:** found independently by both lenses (contract, engine) · **Area:** tooling (G9) · **Kind:** build / tooling  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Makefile:61](Makefile#L61), [Makefile:65](Makefile#L65), [Makefile:66](Makefile#L66), [Makefile:67](Makefile#L67), [Makefile:75](Makefile#L75)

**Expected.** Plan 9.4 (G9): "`make coverage` runs `swift test --enable-code-coverage`, reads `llvm-cov report` for the files under `Sources/`, and fails below 97.5% in total or below 90% for any file"; the CHANGELOG says it "gates line coverage of `Sources/` at 97.5% (90% per file)". A run that measured nothing has not shown 97.5%, so the gate must fail when `llvm-cov` produces no report.

**Actual.** Makefile:61-75 runs `@set -e; … $(LLVM_COV) report "$BINARY" -instr-profile … | awk '… END { exit failed }'` under `/bin/sh`. There is no `pipefail`, so the pipeline's status is awk's alone and `set -e` never sees llvm-cov's exit 1. When llvm-cov fails (unreadable profile, no test binary found) it prints to stderr and nothing to stdout; awk reads no rows, `failed` stays unset, and `make coverage` exits 0. (The same Makefile's `test` and `build` recipes do use `set -o pipefail`.)

**Evidence.** The engine lens at d5b4f3c, with the measuring step forced to fail:

```
1) Real run in the worktree, with the measuring step failing:
$ make coverage LLVM_COV=false; echo "make coverage LLVM_COV=false -> exit=$?"
	 Executed 809 tests, with 5 tests skipped and 0 failures (0 unexpected) ...
✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.
make coverage LLVM_COV=false -> exit=0
$ grep -c -E 'TOTAL|FAIL' cov-false.log
0
```

The proof at integration (`swift test --filter F15Tests`, all 2 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F15Tests.swift:66: error: -[SQLiteTests.F15Tests test_F15_coverageGateFailsWhenLlvmCovCannotReadTheProfile] : XCTAssertNotEqual failed: ("0") is equal to ("0") - F15: make coverage must fail when llvm-cov cannot read the profile and so produced no report, since nothing was measured, but it exited 0. Output:
swift test --enable-code-coverage
error: failed to load coverage: '/var/folders/7y/s6b_jp997bl6j5yw9d17lvfm0000gn/T/F15Tests-5E235AF3-F7D8-4FCF-8FF5-C5100CEE50C3/Products/codecov/default.profdata': invalid instrumentation profile data (bad magic)
Tests/SQLiteTests/Verification/F15Tests.swift:80: error: -[SQLiteTests.F15Tests test_F15_coverageGateFailsWhenNoTestBinaryIsFound] : XCTAssertNotEqual failed: ("0") is equal to ("0") - F15: make coverage must fail when it found no test binary and so produced no report, since nothing was measured, but it exited 0. Output:
swift test --enable-code-coverage
No filenames specified!
Executed 3 tests, with 2 failures (0 unexpected) in 2.965 (2.966) seconds
```

**How to reproduce.**

1. Check out d5b4f3c and run:

   ```bash
   make coverage LLVM_COV=false; echo "exit=$?"   # all tests pass, no coverage table, exit=0
   ```
2. Or run the proof: `swift test --filter F15Tests` (macOS only; it runs the Makefile's coverage recipe in a scratch folder with a stub `swift` and an unreadable profile or no test binary, so it takes seconds, not a full coverage run).

**Proof.** [Tests/SQLiteTests/Verification/F15Tests.swift](Tests/SQLiteTests/Verification/F15Tests.swift): the coverage recipe must exit non-zero when llvm-cov cannot read the profile and when no test binary is found; a third test checks that a readable report passes and that each threshold still fails it (this control passes today).

**Suggested fix.** Add `set -o pipefail` to the recipe and make awk require a TOTAL row (`END { if (!seen) { print "FAIL: llvm-cov produced no report (no TOTAL row)"; exit 1 }; exit failed }`). With that 3-line change the proof passed.

**Review.** Upheld with changes. The reviewer confirmed upstream has no coverage target (the gate came with the fork in 0e523b6) and that the recipe's own `set -e` shows errors were meant to stop it. It rewrote the control test, which rejected some correct fixes, and kept severity medium: a gate that can pass without measuring, in an edge case of real use.

<a id="f16"></a>

### F16: Tests/SPM names its path dependency "SQLite.swift", so the SPM integration test (CI step, SPM=run ./run-tests.sh, README demo) cannot resolve in a checkout named ZTronSQLiteSwift

**Severity:** low (reported as medium) · **Lens:** found independently by both lenses (contract, engine) · **Area:** tooling (G9) · **Kind:** build / tooling  
**Also upstream at fa0763a:** yes, as a file: Tests/SPM/Package.swift, run-tests.sh and build.yml are byte-identical to fa0763a. They break only because the fork's repository, and so its checkout directory, is named ZTronSQLiteSwift.

**Locations:** [Tests/SPM/Package.swift:16](Tests/SPM/Package.swift#L16), [Tests/SPM/Package.swift:21](Tests/SPM/Package.swift#L21), [run-tests.sh:22](run-tests.sh#L22), [.github/workflows/build.yml:45](.github/workflows/build.yml#L45), [.github/workflows/build.yml:97](.github/workflows/build.yml#L97), [README.md:16](README.md#L16)

**Expected.** Plan 9.1 ("Name") and the README fork note (README.md:16) name the repository ZTronSQLiteSwift and tell dependents to write `.product(name: "SQLite", package: "ZTronSQLiteSwift")`. A `git clone` of the fork, and `actions/checkout`, land in a directory named ZTronSQLiteSwift, so the repository's own SPM integration test (the CI step, `SPM=run ./run-tests.sh`) must resolve there.

**Actual.** Tests/SPM/Package.swift has `.package(path: "../..")` (line 16) and `.product(name: "SQLite", package: "SQLite.swift")` (line 21). SwiftPM takes a path dependency's identity from its directory name (the root manifest's `name: "SQLite.swift"` is not used), so in a checkout named ZTronSQLiteSwift `swift package dump-package`, `resolve`, `show-dependencies`, `swift run` and `SPM=run ./run-tests.sh` all exit 1 with "unknown package 'SQLite.swift' in dependencies of target 'test'; valid packages are: 'ZTronSQLiteSwift'". The same tree in a directory named SQLite.swift works.

**Evidence.** The engine lens, with the HEAD tree extracted into a directory named ZTronSQLiteSwift:

```
$ cd .../n1/ZTronSQLiteSwift/Tests/SPM && swift run      # git archive of HEAD, directory named ZTronSQLiteSwift
error: 'spm': unknown package 'SQLite.swift' in dependencies of target 'test'; valid packages are: 'ZTronSQLiteSwift' (at '/private/tmp/.../scratchpad/n1/ZTronSQLiteSwift')
exit=1
$ cd .../n2/SQLite.swift/Tests/SPM && swift run          # same HEAD tree, directory named SQLite.swift
Build complete! (22,01 s)
SQLite 3.54.0
abc
def
exit=0
$ cd .../u2/ZTronSQLiteSwift/Tests/SPM && swift run      # fa0763a, directory named ZTronSQLiteSwift
error: 'spm': unknown package 'SQLite.swift' in dependencies of target 'test'; valid packages are: 'ZTronSQLiteSwift' (at '.../u2/ZTronSQLiteSwift')
exit=1
```

The proof at integration (`swift test --filter F16Tests`, all 2 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F16Tests.swift:35: error: -[SQLiteTests.F16Tests test_F16_spmIntegrationPackageResolvesInACheckoutNamedZTronSQLiteSwift] : XCTAssertFalse failed - F16: Tests/SPM must name the package that `.package(path: "../..")` resolves to in a checkout named ZTronSQLiteSwift, but SwiftPM rejected its manifest:
error: 'spm': unknown package 'SQLite.swift' in dependencies of target 'test'; valid packages are: 'ZTronSQLiteSwift' (at '/private/var/folders/7y/s6b_jp997bl6j5yw9d17lvfm0000gn/T/F16-2682F8CF-4744-488A-BD0A-8AF87955507F/ZTronSQLiteSwift')
Tests/SQLiteTests/Verification/F16Tests.swift:38: error: -[SQLiteTests.F16Tests test_F16_spmIntegrationPackageResolvesInACheckoutNamedZTronSQLiteSwift] : XCTAssertEqual failed: ("1") is not equal to ("0") - F16: `swift package show-dependencies` must succeed for Tests/SPM in a checkout named ZTronSQLiteSwift, but it exited with 1:
error: 'spm': unknown package 'SQLite.swift' in dependencies of target 'test'; valid packages are: 'ZTronSQLiteSwift' (at '/private/var/folders/7y/s6b_jp997bl6j5yw9d17lvfm0000gn/T/F16-2682F8CF-4744-488A-BD0A-8AF87955507F/ZTronSQLiteSwift')
Executed 1 test, with 2 failures (0 unexpected) in 1.024 (1.024) seconds
```

**How to reproduce.**

1. Extract d5b4f3c into a directory named ZTronSQLiteSwift and run the SPM integration test:

   ```bash
   D=$(mktemp -d)/ZTronSQLiteSwift; mkdir -p "$D"
   git archive d5b4f3c | tar -x -C "$D"
   cd "$D/Tests/SPM" && swift run; echo "exit=$?"   # unknown package 'SQLite.swift' … exit=1
   ```
2. Or run the proof: `swift test --filter F16Tests` (macOS only; it copies the package into a folder named ZTronSQLiteSwift and runs `swift package show-dependencies` in Tests/SPM).

**Proof.** [Tests/SQLiteTests/Verification/F16Tests.swift](Tests/SQLiteTests/Verification/F16Tests.swift): in a copy of the checkout named ZTronSQLiteSwift, SwiftPM must accept the Tests/SPM manifest and `swift package show-dependencies` must exit 0.

**Suggested fix.** Name the path dependency and use that name in the product: `.package(name: "ZTronSQLiteSwift", path: "../..")` and `.product(name: "SQLite", package: "ZTronSQLiteSwift")`. With that change the proof passed. This edits an upstream file, so it should be weighed against the plan's rule on tooling changes.

**Review.** Upheld. The reviewer confirmed every fact, including that SwiftPM ignores the root manifest's name for path dependencies, and lowered the severity to low: the impact is limited to the repository's own integration test.

<a id="f17"></a>

### F17: A String containing NUL is written into CREATE TRIGGER as a quoted literal with the raw NUL byte, so the statement fails to prepare with "unrecognized token" for a body value or a RAISE message

**Severity:** low · **Lens:** engine lens · **Area:** triggers (G2) · **Kind:** wrong SQL  
**Also upstream at fa0763a:** yes. `transcode()` and `Statement.init` (which passes length -1 to `sqlite3_prepare_v2`) are unchanged since fa0763a; upstream DDL with a NUL in a DEFAULT fails the same way.

**Locations:** [Sources/SQLite/Helpers.swift:111](Sources/SQLite/Helpers.swift#L111), [Sources/SQLite/Helpers.swift:58](Sources/SQLite/Helpers.swift#L58), [Sources/SQLite/Core/Statement.swift:44](Sources/SQLite/Core/Statement.swift#L44), [Sources/SQLite/Typed/Trigger.swift:550](Sources/SQLite/Typed/Trigger.swift#L550)

**Expected.** A CREATE TRIGGER built with a String value containing U+0000, as a body value or a RAISE message, prepares and runs; the body INSERT stores TEXT `a\0b` (hex 610062) and the RAISE aborts with SQLITE_CONSTRAINT. SQLite allows NUL characters inside strings ([nulinstr.html](https://www.sqlite.org/nulinstr.html)) and can write one into SQL text as `char(0)`.

**Actual.** `transcode()` (Helpers.swift:111/118) quotes the String with `quote("'")` and leaves the NUL byte inside the literal, so `createTrigger` (Trigger.swift:550) renders `VALUES ('a<NUL>b')` or `RAISE(ABORT, 'a<NUL>b')`. `Statement.init` (Statement.swift:44) calls `sqlite3_prepare_v2(…, -1, …)`, which stops reading at the NUL, and both statements fail with `unrecognized token: "'a"`. No trigger is created; text after the NUL is never parsed, so nothing can be injected.

**Evidence.** The engine lens (triggers) at d5b4f3c:

```
PROBE-RAISE FAIL "a\0b" create=ERR(1): unrecognized token: "'a" got="<no error>" code=0
PROBE-VAL FAIL string "a\0b"
  sql="CREATE TRIGGER \"trg\" AFTER INSERT ON \"t\" FOR EACH ROW BEGIN INSERT INTO \"log\" (\"s\") VALUES (\'a\0b\'); END"
  create=ERR(1): unrecognized token: "'a" fire=OK got=<none> expected=a b typeof=-      [the NUL byte of 'expected' printed as a space]
```

The proof at integration (`swift test --filter F17Tests`, all 2 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F17Tests.swift:42: error: -[SQLiteTests.F17Tests test_F17_createTrigger_withNULInBodyValue_insertsTheWholeString] : failed - F17: "CREATE TRIGGER \"log_event\" AFTER INSERT ON \"events\" FOR EACH ROW BEGIN INSERT INTO \"log\" (\"message\") VALUES (\'a\0b\'); END" should create the trigger, but it threw unrecognized token: "'a" (code: 1)
Tests/SQLiteTests/Verification/F17Tests.swift:55: error: -[SQLiteTests.F17Tests test_F17_raise_withNULInMessage_createsTriggerThatAbortsTheInsert] : failed - F17: "CREATE TRIGGER \"forbid_event\" BEFORE INSERT ON \"events\" FOR EACH ROW BEGIN SELECT RAISE(ABORT, \'a\0b\'); END" should create the trigger, but it threw unrecognized token: "'a" (code: 1)
Executed 2 tests, with 2 failures (0 unexpected) in 0.120 (0.121) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE log (s TEXT)")
   let s = SQLite.Expression<String>("s")
   try db.run(Table("t").createTrigger("log_nul", .after, .insert) { Table("log").insert(s <- "a\u{0}b") })
   // throws: unrecognized token: "'a"
   ```
2. Or run the proof: `swift test --filter F17Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F17Tests.swift](Tests/SQLiteTests/Verification/F17Tests.swift): a trigger whose body inserts `"a\0b"` must be created and store the whole string as TEXT, and a trigger that raises with message `"a\0b"` must be created and abort the insert.

**Suggested fix.** In `transcode`, write a String that contains NUL as quoted pieces joined with `char(0)`: `('a' || char(0) || 'b')`. With that 6-line change both F17 tests passed.

**Review.** Upheld. Upheld at low: the failure is loud (the trigger is not created), it cannot inject, and NUL in trigger text is rare. The reviewer also saw the same failure for a `when:` condition, a CASE RAISE message and `db.execute`.

<a id="f18"></a>

### F18: RaiseAction.ignore's doc says it skips the change of the current row, but SQLite keeps that change when IGNORE is raised in an AFTER trigger

**Severity:** medium (reported as low) · **Lens:** contract lens · **Area:** triggers (G2) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/Trigger.swift:46](Sources/SQLite/Typed/Trigger.swift#L46)

**Expected.** The doc of `RaiseAction.ignore` should say what RAISE(IGNORE) does for each timing. [lang_createtrigger.html#raise](https://www.sqlite.org/lang_createtrigger.html#raise): "the remainder of the current trigger program, the statement that caused the trigger program to execute and any subsequent trigger programs that would have been executed are abandoned. No database changes are rolled back." In an AFTER trigger the row has already changed, so the change is kept; only a BEFORE trigger skips it.

**Actual.** Trigger.swift:46-47 says "Skips the rest of the trigger and the change of the current row, without an error. It takes no error message." and names no timing. Through the library, `createTrigger("ignore_row", <timing>, .insert) { raise(.ignore); logs.insert(…) }` followed by `labels.insert(label <- "sunset")` leaves LABEL empty under BEFORE but holding "sunset" under AFTER; UPDATE and DELETE behave the same way. The rest of the trigger is skipped in both cases.

**Evidence.** The contract lens at d5b4f3c, with a `sqlite3` 3.54.0 cross-check:

```
labels.createTrigger("after_ignore", .after, .insert) { raise(.ignore); logs.insert(message <- "not reached") }, then labels.insert(label <- "kept?"):
STATE[c6]: labels=["kept?"] logs=[]
sqlite3 3.54.0, CREATE TRIGGER a_ign AFTER INSERT ON t FOR EACH ROW BEGIN SELECT RAISE(IGNORE) WHERE NEW.x = 2; INSERT INTO log VALUES (NEW.x); END; INSERT INTO t VALUES (1),(2),(3):
t:|1,2,3
```

The proof at integration (`swift test --filter F18Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F18Tests.swift:66: error: -[SQLiteTests.F18Tests test_F18_docOfIgnore_limitsSkippedRowChangeToBeforeTriggers] : XCTAssertEqual failed: ("[]") is not equal to ("["Skips the rest of the trigger and the change of the current row, without an error"]") - F18: the doc of RaiseAction.ignore says "Skips the rest of the trigger and the change of the current row, without an error. It takes no error message." for every trigger, but RAISE(IGNORE) skipped the change of the row only in a BEFORE trigger, and an AFTER trigger kept it (INSERT: LABEL=[] under BEFORE, ["sunset"] under AFTER; UPDATE: LABEL=["sunset"] under BEFORE, ["dawn"] under AFTER; DELETE: LABEL=["sunset"] under BEFORE, [] under AFTER). The doc must limit the skipped change of the row to BEFORE triggers.
Executed 1 test, with 1 failure (0 unexpected) in 0.122 (0.122) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let labels = Table("LABEL"); let label = SQLite.Expression<String>("label")
   try db.run(labels.create { t in t.column(label) })
   try db.run(labels.createTrigger("skip_labels", .after, .insert) { raise(.ignore) })
   try db.run(labels.insert(label <- "sunset"))
   print(try db.prepare(labels).map { $0[label] })   // ["sunset"]: the change of the row was kept
   ```
2. Or run the proof: `swift test --filter F18Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F18Tests.swift](Tests/SQLiteTests/Verification/F18Tests.swift): first pins what SQLite does for INSERT, UPDATE and DELETE under BEFORE and AFTER (these assertions pass today), then reads the doc of `RaiseAction.ignore` from the source: any sentence about a change of the row must name a timing or say whether the change has been made yet. It fails until the doc is fixed; any wording that limits the skipped change to BEFORE triggers passes.

**Suggested fix.** Change the doc to: skips the rest of the trigger and of the statement; in a BEFORE trigger the change of the current row is skipped too, in an AFTER trigger it has already been made and is kept. With the prover's doc change the corrected proof passes.

**Review.** Upheld with changes. The reviewer reproduced the behaviour for all three events in both timings with `sqlite3` 3.54.0 and corrected the proof, which had been stricter than the defect (it required specific wording). It raised the severity to medium: the doc is wrong, not cosmetic, about a real edge case.

<a id="f19"></a>

### F19: Select<Bool>.condition drops "SELECT " from any raw select that merely starts with "SELECT EXISTS ", so "SELECT EXISTS (…) OR EXISTS (…)" loses its parentheses under && and "SELECT EXISTS (…) FROM … WHERE …" becomes invalid SQL in WHEN and raiseWhen

**Severity:** medium (reported as low) · **Lens:** engine lens · **Area:** triggers (G2) · **Kind:** wrong result  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/Trigger.swift:159](Sources/SQLite/Typed/Trigger.swift#L159), [Sources/SQLite/Typed/Trigger.swift:163](Sources/SQLite/Typed/Trigger.swift#L163), [Sources/SQLite/Typed/Trigger.swift:166](Sources/SQLite/Typed/Trigger.swift#L166), [Sources/SQLite/Typed/Trigger.swift:148](Sources/SQLite/Typed/Trigger.swift#L148), [Sources/SQLite/Typed/Trigger.swift:370](Sources/SQLite/Typed/Trigger.swift#L370), [Sources/SQLite/Typed/Trigger.swift:498](Sources/SQLite/Typed/Trigger.swift#L498)

**Expected.** The doc of `condition` (Trigger.swift:153-155): "The `exists` of a query becomes `EXISTS (…)`, any other select a subquery in parentheses." A `Select<Bool>` made with the public `Select<Bool>(_:_:)` is "any other select" (the fork's own tests build them that way, TriggerTests.swift:131, 309, 331). As a parenthesized scalar subquery it keeps its meaning under `&&`, and it is valid in a trigger WHEN and in `raiseWhen`.

**Actual.** `condition` only checks `template.hasPrefix("SELECT EXISTS ")` (Trigger.swift:163) and returns the template without "SELECT " (:166); it never checks that what follows is a single `EXISTS (…)`. For `Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\" WHERE \"a\" = 2) OR EXISTS (SELECT * FROM \"u\")", [])`, `condition && a == 99` renders `(EXISTS (…) OR EXISTS (…) AND ("a" = 99))`, so AND binds first: the filter matches rows it should not, and a trigger WHEN fires when it should not. For `SELECT EXISTS (…) FROM "u" WHERE 0`, the WHEN and `raiseWhen` statements fail with `near "FROM": syntax error`.

**Evidence.** The engine lens (triggers) at d5b4f3c:

```
PROBE-RAWOR sql=(EXISTS (SELECT * FROM "t" WHERE "a" = 2) OR EXISTS (SELECT * FROM "u") AND 0)
PROBE-RAWOR lib=1 ref=0
PROBE-RAWOR trigger=CREATE TRIGGER "trg" BEFORE INSERT ON "t" FOR EACH ROW WHEN (EXISTS (SELECT * FROM "t" WHERE "a" = 2) OR EXISTS (SELECT * FROM "u") AND ("NEW"."b" > 100)) BEGIN SELECT RAISE(ABORT, 'fired'); END
PROBE-RAWOR insert b=1 -> ERR(19): fired
```

The proof at integration (`swift test --filter F19Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F19Tests.swift:21: error: -[SQLiteTests.F19Tests test_F19_conditionOfRawSelectStartingWithExists_keepsItsMeaningUnderAnd] : XCTAssertEqual failed: ("0") is not equal to ("1") - F19: (select) AND "a" = 99 must match no row, but it rendered as (EXISTS (SELECT * FROM "t" WHERE "a" = 2) OR EXISTS (SELECT * FROM "u") AND ("a" = 99))
Tests/SQLiteTests/Verification/F19Tests.swift:29: error: -[SQLiteTests.F19Tests test_F19_conditionOfRawSelectStartingWithExists_keepsItsMeaningUnderAnd] : XCTAssertNoThrow failed: threw error "fired (code: 19)" - F19: the trigger fired for b = 1 although its WHEN is (true) AND 1 > 100: CREATE TRIGGER "big_b" BEFORE INSERT ON "t" FOR EACH ROW WHEN (EXISTS (SELECT * FROM "t" WHERE "a" = 2) OR EXISTS (SELECT * FROM "u") AND ("NEW"."b" > 100)) BEGIN SELECT RAISE(ABORT, 'fired'); END
Tests/SQLiteTests/Verification/F19Tests.swift:39: error: -[SQLiteTests.F19Tests test_F19_conditionOfRawSelectWithExistsColumnAndFromClause_preparesInWhenAndRaiseWhen] : XCTAssertNoThrow failed: threw error "near "FROM": syntax error (code: 1)" - F19: a trigger WHEN the select must prepare, but it was: CREATE TRIGGER "when_select" BEFORE INSERT ON "t" FOR EACH ROW WHEN EXISTS (SELECT * FROM "t") FROM "u" WHERE 0 BEGIN SELECT RAISE(IGNORE); END
Executed 2 tests, with 4 failures (0 unexpected) in 0.118 (0.119) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE t (a INTEGER); CREATE TABLE u (a INTEGER); INSERT INTO t VALUES (2)")
   let either = Select<Bool>("SELECT EXISTS (SELECT * FROM \"t\" WHERE \"a\" = 2) OR EXISTS (SELECT * FROM \"u\")", [])
   let a = SQLite.Expression<Int>("a")
   print(try db.scalar(Table("t").filter(either.condition && a == 99).count))   // 1, not 0
   ```
2. Or run the proof: `swift test --filter F19Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F19Tests.swift](Tests/SQLiteTests/Verification/F19Tests.swift): under `&&`, a raw select starting with "SELECT EXISTS " must keep its meaning (the filter matches no row, the trigger does not fire), and a raw select with an EXISTS column and a FROM clause must prepare in a trigger WHEN and in `raiseWhen`.

**Suggested fix.** Mark the selects that `QueryType.exists` builds (the prover added an `isExists` flag to `Select`) and strip "SELECT " only for those; every other select becomes a parenthesized subquery, as the doc says. With that 5-line change the proof passed.

**Review.** Upheld. The reviewer confirmed the code does not check where the select came from, although its own comment says it means to recognise `QueryType.exists`, and raised the severity to medium: silently wrong filter results and trigger firings through public API.

<a id="f21"></a>

### F21: createIndex/dropIndex build an expression index's name from its template without the bound values, so CASE expressions that differ only in their values share one name: the second index throws or is silently skipped, and dropIndex removes the other expression's index

**Severity:** medium (reported as low) · **Lens:** engine lens · **Area:** CASE and iif (G4) · **Kind:** wrong SQL  
**Also upstream at fa0763a:** yes. `indexName` (Schema.swift:164) is byte-identical to fa0763a; the fork's CASE and iif builders bind every value, which makes expressions that differ only in values common.

**Locations:** [Sources/SQLite/Typed/Schema.swift:164](Sources/SQLite/Typed/Schema.swift#L164), [Sources/SQLite/Typed/Schema.swift:139](Sources/SQLite/Typed/Schema.swift#L139), [Sources/SQLite/Typed/Schema.swift:156](Sources/SQLite/Typed/Schema.swift#L156), [Sources/SQLite/Typed/CaseExpression.swift:18](Sources/SQLite/Typed/CaseExpression.swift#L18)

**Expected.** Two indexes on different expressions get different generated names, so both exist after two `createIndex` calls, and `dropIndex` of an expression drops only that expression's index. SQLite accepts both indexes: `CREATE INDEX a ON ix (CASE WHEN ("x" > 1) THEN 1 ELSE 0 END)` and the same with `> 5` both succeed in `sqlite3` 3.54.0; only a second index with the same name is rejected.

**Actual.** `indexName` (Schema.swift:164) joins `$0.expression.template`, in which every bound value is `?`. `caseWhen(score > 1, then: 1).else(0)` and `caseWhen(score > 5, then: 1).else(0)` have the same template, so both are named `index_players_on_case_when__score______then___else___end`. The second `createIndex` throws "index … already exists"; with `ifNotExists: true` it is silently skipped; `dropIndex(ifExists: true)` of the second expression drops the first expression's index.

**Evidence.** The engine lens (CASE) at d5b4f3c:

```
PROBE idx first=CREATE INDEX "index_ix_on_case_when__x______then___else___end" ON "ix" (CASE WHEN ("x" > 1) THEN 1 ELSE 0 END)
PROBE idx second=CREATE INDEX "index_ix_on_case_when__x______then___else___end" ON "ix" (CASE WHEN ("x" > 5) THEN 1 ELSE 0 END)
PROBE idx second ERROR: index index_ix_on_case_when__x______then___else___end already exists (code: 1)
PROBE idx sqlite_master=["index_ix_on_case_when__x______then___else___end => CREATE INDEX \"index_ix_on_case_when__x______then___else___end\" ON \"ix\" (CASE WHEN (\"x\" > 1) THEN 1 ELSE 0 END)"]
```

The proof at integration (`swift test --filter F21Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F21Tests.swift:47: error: -[SQLiteTests.F21Tests test_F21_createIndex_ifNotExists_onASecondCaseExpression_createsIt] : XCTAssertEqual failed: ("2") is not equal to ("1") - F21: no index on CASE WHEN score > 5 exists, so IF NOT EXISTS should create it next to the one on CASE WHEN score > 1, but sqlite_master holds ["CREATE INDEX \"index_players_on_case_when__score______then___else___end\" ON \"players\" (CASE WHEN (\"score\" > 1) THEN 1 ELSE 0 END)"]
Tests/SQLiteTests/Verification/F21Tests.swift:34: error: -[SQLiteTests.F21Tests test_F21_createIndex_onCaseExpressionsThatDifferOnlyInValues_createsBothIndexes] : failed - F21: an index on CASE WHEN score > 5 should be created next to the one on CASE WHEN score > 1, but createIndex threw index index_players_on_case_when__score______then___else___end already exists (code: 1)
Tests/SQLiteTests/Verification/F21Tests.swift:39: error: -[SQLiteTests.F21Tests test_F21_createIndex_onCaseExpressionsThatDifferOnlyInValues_createsBothIndexes] : XCTAssertEqual failed: ("2") is not equal to ("1") - F21: players should have 2 indexes, but sqlite_master holds ["CREATE INDEX \"index_players_on_case_when__score______then___else___end\" ON \"players\" (CASE WHEN (\"score\" > 1) THEN 1 ELSE 0 END)"]
Executed 3 tests, with 4 failures (0 unexpected) in 0.116 (0.117) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let ix = Table("ix"); let x = SQLite.Expression<Int>("x")
   try db.run(ix.create { $0.column(x) })
   try db.run(ix.createIndex(caseWhen(x > 1, then: 1).else(0)))
   try db.run(ix.createIndex(caseWhen(x > 5, then: 1).else(0)))   // throws: index … already exists
   ```
2. Or run the proof: `swift test --filter F21Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F21Tests.swift](Tests/SQLiteTests/Verification/F21Tests.swift): indexes on two CASE expressions that differ only in a value must both be created (also with `ifNotExists: true`), and `dropIndex(ifExists: true)` of an expression without an index must leave the other index in place.

**Suggested fix.** Build the generated name from `asSQL()` (values inlined) instead of the template. With that 1-line change the proof passed. It changes generated names only for expressions with bound values; plain column indexes, the documented use, keep their names.

**Review.** Upheld. The reviewer traced the line back to 2016 (8f9b8a8) and upheld the finding as an inherited defect that the fork's CASE/iif builders make easier to hit. It raised the severity to medium, because two of the three paths are silent.

<a id="f22"></a>

### F22: A query passed as a RowValue element or as a printf/format argument is written as a bare SELECT, so the statement fails to prepare with near "SELECT": syntax error

**Severity:** medium (reported as low) · **Lens:** engine lens · **Area:** row values, printf, connection state (G5–G7) · **Kind:** wrong SQL  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/RowValue.swift:35](Sources/SQLite/Typed/RowValue.swift#L35), [Sources/SQLite/Typed/CoreFunctions.swift:820](Sources/SQLite/Typed/CoreFunctions.swift#L820), [Sources/SQLite/Typed/CoreFunctions.swift:840](Sources/SQLite/Typed/CoreFunctions.swift#L840), [Sources/SQLite/Typed/CoreFunctions.swift:864](Sources/SQLite/Typed/CoreFunctions.swift#L864), [Sources/SQLite/Typed/CoreFunctions.swift:884](Sources/SQLite/Typed/CoreFunctions.swift#L884)

**Expected.** [lang_expr.html](https://www.sqlite.org/lang_expr.html) section 11: "A SELECT statement enclosed in parentheses is a subquery. … A subquery that returns a single column is a scalar subquery and can be used most anywhere." The fork's RowValue and printf/format take `Expressible`, which queries are, and the RowValue doc says its elements are "column expressions, values, or any other expression". `sqlite3` 3.54.0 returns the expected rows for the parenthesized forms.

**Actual.** A query's `expression` is the bare statement (Query.swift:860, upstream). `RowValue.expression` (`"".wrap(columns)`, RowValue.swift:36) and printf/format (`Function.printf/format.wrap([format] + args)`, CoreFunctions.swift:821, 841, 865, 885) join their operands unchanged, so the library writes `(("a", SELECT max("b") FROM "pairs") = (3, 4))` and `printf('%d rows', SELECT count(*) FROM "pairs")`, which fail with `near "SELECT": syntax error`.

**Evidence.** The engine lens at d5b4f3c:

```
EXP: rv SQL: ("a", SELECT "b" FROM "t" LIMIT 1)
EXP: prepare threw: near "SELECT": syntax error (code: 1)
EXP: rv2 SQL: ((SELECT "a", "b" FROM "t" LIMIT 1) = (1, 2))
EXP: SQL: printf('%d users', SELECT count(*) FROM "users")
EXP: threw: near "SELECT": syntax error (code: 1)
EXP: raw: Optional("1 users")      (SELECT printf('%d users', (SELECT count(*) FROM users)) FROM users LIMIT 1)
```

The proof at integration (`swift test --filter F22Tests`, first 3 of 5 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F22Tests.swift:63: error: -[SQLiteTests.F22Tests test_F22_formatWithAScalarSubqueryArgument_formatsItsValue] : XCTAssertEqual failed: threw error "near "SELECT": syntax error (code: 1)" - F22: format(_:_: Expressible...) with the argument pairs.count should give '2 rows'; the library wrote SELECT format('%d rows', SELECT count(*) FROM "pairs") FROM "pairs" LIMIT 1
Tests/SQLiteTests/Verification/F22Tests.swift:63: error: -[SQLiteTests.F22Tests test_F22_formatWithAScalarSubqueryArgument_formatsItsValue] : XCTAssertEqual failed: threw error "near "SELECT": syntax error (code: 1)" - F22: format(_:_: [Expressible]) with the argument pairs.count should give '2 rows'; the library wrote SELECT format('%d rows', SELECT count(*) FROM "pairs") FROM "pairs" LIMIT 1
Tests/SQLiteTests/Verification/F22Tests.swift:43: error: -[SQLiteTests.F22Tests test_F22_printfWithAScalarSubqueryArgument_formatsItsValue] : XCTAssertEqual failed: threw error "near "SELECT": syntax error (code: 1)" - F22: printf(_:_: Expressible...) with the argument pairs.count should give '2 rows'; the library wrote SELECT printf('%d rows', SELECT count(*) FROM "pairs") FROM "pairs" LIMIT 1
Executed 3 tests, with 5 failures (5 unexpected) in 0.120 (0.120) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL); INSERT INTO pairs VALUES (1, 2), (3, 4)")
   let pairs = Table("pairs"), a = SQLite.Expression<Int>("a"), b = SQLite.Expression<Int>("b")
   _ = try db.prepare(pairs.filter(RowValue(a, pairs.select(b.max)) == RowValue(3, 4)))   // throws: near "SELECT": syntax error
   ```
2. Or run the proof: `swift test --filter F22Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F22Tests.swift](Tests/SQLiteTests/Verification/F22Tests.swift): `RowValue(a, pairs.select(b.max)) == RowValue(3, 4)` must match the row `a = 3`, and `printf` and `format` (both the variadic and the array overloads) with the argument `pairs.count` must give `"2 rows"`.

**Suggested fix.** Parenthesize query operands: an internal `operand(_:)` helper that wraps a `QueryType` in parentheses, used for RowValue elements and printf/format arguments. With that 8-line change the proof passed.

**Review.** Upheld. The reviewer fetched lang_expr.html, checked that the parenthesized forms return the expected rows and that the bare forms are parse errors, and upheld the finding at medium.

<a id="f24"></a>

### F24: The parameterCount docs say bind traps on any count mismatch, but bind([]) neither traps nor binds: the statement runs with its earlier bindings, or NULL

**Severity:** medium (reported as low) · **Lens:** contract lens · **Area:** row values, printf, connection state (G5–G7) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Core/Statement.swift:65](Sources/SQLite/Core/Statement.swift#L65), [Sources/SQLite/Core/Statement.swift:90](Sources/SQLite/Core/Statement.swift#L90), [Documentation/Index.md:2617](Documentation/Index.md#L2617)

**Expected.** The fork's new doc comment on `Statement.parameterCount` (Statement.swift:65-67) and the Index.md bullet (:2616-2618) should state the exception in upstream's `bind(_ values: [Binding?])`, which returns early for an empty list (`if values.isEmpty { return self }`, Statement.swift:90). `bind` is unchanged since fa0763a and plan ground rule 2 freezes it, so the documentation must change, not the code.

**Actual.** Both texts claim an unconditional trap ("`bind(_:)` with a list of values traps when the list has a different length"; "`bind` traps when it is given a different number of values"). On a statement with `parameterCount` 2, `bind([])` returns without trapping: on a new statement both parameters are NULL (`SELECT ? IS NULL AND ? IS NULL` gives 1), and after `bind(1, 2)` a later `bind([])` keeps 1 and 2 bound. A caller that compares counts as the doc suggests is still exposed.

**Evidence.** The contract lens at d5b4f3c:

```
E6 parameterCount: 2
E6 bind([]) did not trap; scalar: nil
```

The proof at integration (`swift test --filter F24Tests`, all 2 failures; paths relative to the repository root):

~~~
Tests/SQLiteTests/Verification/F24Tests.swift:30: error: -[SQLiteTests.F24Tests test_F24_indexMarkdown_saysThatAnEmptyListDoesNotTrap] : XCTAssertTrue failed - F24: Documentation/Index.md says bind traps on a different number of values and does not name the empty-list exception, but bind([]) on statements with parameterCount 2 returned without trapping: on a new statement both parameters were NULL (`? IS NULL AND ? IS NULL` gave 1), and after bind(1, 2) the earlier values stayed bound (`SELECT ?, ?` gave 1). The item reads: `Statement.parameterCount` is the number of parameters a prepared statement expects. `bind` traps when it is given a different number of values, so compare the two first when SQL and bindings come from data. ```swift let stmt = try db.prepare("INSERT INTO users (email, age) VALUES (?, ?)") stmt.parameterCount // 2 ```
Tests/SQLiteTests/Verification/F24Tests.swift:22: error: -[SQLiteTests.F24Tests test_F24_parameterCountDocComment_saysThatAnEmptyListDoesNotTrap] : XCTAssertTrue failed - F24: the parameterCount doc comment says bind traps on a different number of values and does not name the empty-list exception, but bind([]) on statements with parameterCount 2 returned without trapping: on a new statement both parameters were NULL (`? IS NULL AND ? IS NULL` gave 1), and after bind(1, 2) the earlier values stayed bound (`SELECT ?, ?` gave 1). The comment reads: The number of parameters the statement expects. `bind(_:)` with a list of values traps when the list has a different length, so a caller that takes SQL and bindings from data it does not control can compare the two first.
Executed 2 tests, with 2 failures (0 unexpected) in 0.137 (0.138) seconds
~~~

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let stmt = try db.prepare("SELECT ?, ?")
   print(stmt.parameterCount)            // 2
   print(try stmt.bind([]).scalar())     // nil: no trap, both parameters NULL
   ```
2. Or run the proof: `swift test --filter F24Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F24Tests.swift](Tests/SQLiteTests/Verification/F24Tests.swift): pins what `bind([])` does (passes today), then requires the `parameterCount` doc comment and the Index.md item to name the empty-list exception; many wordings are accepted ("non-empty list", "an empty list neither traps nor binds", "at least one value", …).

**Suggested fix.** Reword both texts, e.g. "`bind` with a non-empty list of values traps when the list has a different length … An empty list neither traps nor binds: the statement runs with the values bound before, NULL for any parameter that was never bound." With that doc change the proof passed.

**Review.** Upheld with changes. The reviewer confirmed `bind` is byte-identical to upstream and that only the docs can change, and replaced the proof's wording check, which rejected some correct rewordings. It raised the severity to medium: the doc's own advice (compare the counts first) does not protect a caller.

<a id="f25"></a>

### F25: make coverage measures no file under Sources/ and fails when the checkout sits below a folder whose name ends in "Tests" or a folder named .build, because Makefile:66 hands llvm-cov -ignore-filename-regex='(\.build|Tests)/', which llvm-cov matches anywhere in each absolute source path

**Severity:** medium (reported as low) · **Lens:** found independently by both lenses (contract, engine) · **Area:** tooling (G9) · **Kind:** build / tooling  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Makefile:66](Makefile#L66)

**Expected.** Plan 9.4 (G9): the gate "reads `llvm-cov report` for the files under `Sources/`"; section 9.1: "llvm-cov report restricted to Sources/"; the CHANGELOG and the Makefile comment say it "gates line coverage of `Sources/`". Which files are measured must depend on the checkout's own Sources/ folder, not on the names of the folders above the checkout.

**Actual.** Makefile:66 picks the files with `-ignore-filename-regex='(\.build|Tests)/'`. llvm-cov applies it as an unanchored search to the absolute path of every source file, e.g. `…/AcceptanceTests/ZTronSQLiteSwift/Sources/SQLite/Core/Backup.swift`. Below any folder whose name ends in "Tests" (AcceptanceTests, UnitTests, …) or below a `.build` folder (a package checked out by SwiftPM under `App/.build/checkouts/`), every Sources file is ignored: the report shows `TOTAL 0 lines 0 missed -%` and the gate fails with "FAIL: total line coverage -% is below 97.5%", exit 2. It fails closed: it never passes falsely.

**Evidence.** The engine lens, with the HEAD tree extracted below a folder named AcceptanceTests:

```
$ U=.../scratchpad/AcceptanceTests/ZTronSQLiteSwift; git archive HEAD | tar -x -C $U; cd $U; make coverage; echo exit=$?
exit=2
TOTAL                                             0 lines     0 missed       -%
FAIL: total line coverage -% is below 97.5%
make: *** [coverage] Error 1
```

The proof at integration (`swift test --filter F25Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F25Tests.swift:33: error: -[SQLiteTests.F25Tests test_F25_coverageGateMeasuresSourcesOfACheckoutBelowAFolderEndingInTests] : XCTAssertEqual failed: ("TOTAL 0 lines 0 missed -%") is not equal to ("TOTAL 2 lines 0 missed 100.00%") - F25: below AcceptanceTests/ the gate must measure Sources/ as it does in Projects/, but it printed:
swift test --enable-code-coverage
TOTAL                                             0 lines     0 missed       -%
FAIL: total line coverage -% is below 97.5%
make: *** [coverage] Error 1
Tests/SQLiteTests/Verification/F25Tests.swift:36: error: -[SQLiteTests.F25Tests test_F25_coverageGateMeasuresSourcesOfACheckoutBelowAFolderEndingInTests] : XCTAssertEqual failed: ("2") is not equal to ("0") - F25: below AcceptanceTests/ the fully covered Sources/ must pass the gate, but make exited 2:
swift test --enable-code-coverage
TOTAL                                             0 lines     0 missed       -%
FAIL: total line coverage -% is below 97.5%
make: *** [coverage] Error 1
Tests/SQLiteTests/Verification/F25Tests.swift:53: error: -[SQLiteTests.F25Tests test_F25_coverageGateMeasuresSourcesOfACheckoutBelowAFolderNamedBuild] : XCTAssertEqual failed: ("TOTAL 0 lines 0 missed -%") is not equal to ("TOTAL 2 lines 0 missed 100.00%") - F25: below App/.build/checkouts/ the gate must measure Sources/ as it does in Projects/, but it printed:
swift test --enable-code-coverage
TOTAL                                             0 lines     0 missed       -%
FAIL: total line coverage -% is below 97.5%
make: *** [coverage] Error 1
Executed 2 tests, with 4 failures (0 unexpected) in 11.652 (11.653) seconds
```

**How to reproduce.**

1. Extract d5b4f3c below a folder whose name ends in "Tests" and run the gate:

   ```bash
   U=$(mktemp -d)/AcceptanceTests/ZTronSQLiteSwift; mkdir -p "$U"
   git archive d5b4f3c | tar -x -C "$U"
   cd "$U" && make coverage; echo "exit=$?"   # TOTAL 0 lines 0 missed -% … exit=2
   ```
2. Or run the proof: `swift test --filter F25Tests` (macOS only; it runs the coverage recipe on a tiny fully covered package placed below `AcceptanceTests/` and below `App/.build/checkouts/`, and below `Projects/` as the control).

**Proof.** [Tests/SQLiteTests/Verification/F25Tests.swift](Tests/SQLiteTests/Verification/F25Tests.swift): below `AcceptanceTests/` and below `App/.build/checkouts/`, the gate must measure the fixture's Sources/ exactly as it does below `Projects/` (`TOTAL 2 lines 0 missed 100.00%`) and exit 0.

**Suggested fix.** Restrict the report to the checkout's own sources by passing `"$(CURDIR)/Sources"` as a source path to `llvm-cov report`, instead of the unanchored ignore regex. With that 1-line change the proof passed.

**Review.** Upheld. The reviewer confirmed upstream has no coverage target and that no document limits where the checkout may live, and upheld the finding at medium: development tooling only, and it fails closed, but this gate is the plan's exit criterion and it gives a wrong FAIL that measures no files.

<a id="f26"></a>

### F26: The SQLite visionOS framework target does not compile WindowFunctions.swift, so the visionOS framework built from SQLite.xcodeproj has no WindowSpec, WindowFrame, over(_:) or rowNumber(_ spec:)

**Severity:** medium (reported as low) · **Lens:** contract lens · **Area:** tooling (G9) · **Kind:** build / tooling  
**Also upstream at fa0763a:** yes. WindowFunctions.swift was already missing from the SQLite visionOS target at fa0763a; the fork put its new G3 API in that file, so the gap now hides that API on visionOS.

**Locations:** [SQLite.xcodeproj/project.pbxproj:1421](SQLite.xcodeproj/project.pbxproj#L1421), [SQLite.xcodeproj/project.pbxproj:260](SQLite.xcodeproj/project.pbxproj#L260), [Sources/SQLite/Typed/WindowFunctions.swift:49](Sources/SQLite/Typed/WindowFunctions.swift#L49), [Sources/SQLite/Typed/WindowFunctions.swift:223](Sources/SQLite/Typed/WindowFunctions.swift#L223), [Sources/SQLite/Typed/WindowFunctions.swift:270](Sources/SQLite/Typed/WindowFunctions.swift#L270)

**Expected.** Every framework target in SQLite.xcodeproj compiles Sources/SQLite/Typed/WindowFunctions.swift, so the fork's G3 API (the third CHANGELOG bullet: `WindowSpec`, `WindowFrame`, `over(_:)` and the spec overloads such as `rowNumber(_ spec:)`) exists on every platform the project builds. Package.swift declares `.visionOS(.v1)`, and plan 9.1 asks that new code be registered like upstream files.

**Actual.** WindowFunctions.swift has four `PBXBuildFile` entries (project.pbxproj:260-263), listed in the Sources phases of SQLite Mac, SQLite iOS, SQLite tvOS and SQLite watchOS. The SQLite visionOS Sources phase (around line 1421) lists 40 files without it, while SQLite iOS lists 41. A visionOS framework built from the project therefore has none of the G3 symbols.

**Evidence.** The contract lens (project file parsed with `plutil`):

```
Sources build phases per target (plutil -convert json of project.pbxproj):
Sources/SQLite/Typed/WindowFunctions.swift	fileRefs=1	phases=4	['SQLite Mac', 'SQLite iOS', 'SQLite tvOS', 'SQLite watchOS']
Sources/SQLite/Typed/Trigger.swift	fileRefs=1	phases=5	['SQLite Mac', 'SQLite iOS', 'SQLite tvOS', 'SQLite visionOS', 'SQLite watchOS']
```

The proof at integration (`swift test --filter F26Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F26Tests.swift:35: error: -[SQLiteTests.F26Tests test_F26_everyFrameworkTarget_compilesTheFileThatDeclaresWindowSpec] : XCTAssertTrue failed - F26: the SQLite visionOS framework target's Sources phase lists 40 files but not Sources/SQLite/Typed/WindowFunctions.swift, where WindowSpec, WindowFrame, over(_:), rowNumber(_ spec:) are declared, so the framework it builds has none of them; SQLite Mac, SQLite iOS, SQLite tvOS, SQLite watchOS list it
Executed 1 test, with 1 failure (0 unexpected) in 2.026 (2.028) seconds
```

**How to reproduce.**

1. Check out d5b4f3c, build the visionOS framework and look for the G3 symbols:

   ```bash
   xcodebuild build -project SQLite.xcodeproj -scheme "SQLite visionOS" -destination "generic/platform=visionOS Simulator" -derivedDataPath .build/dd
   nm -gU .build/dd/Build/Products/Debug-xrsimulator/SQLite.framework/SQLite | swift demangle | grep -c 'SQLite.WindowSpec'
   # BUILD SUCCEEDED, then 0: no WindowSpec symbol. The same check on the "SQLite iOS" framework
   # (scheme "SQLite iOS", Debug-iphonesimulator) counts 34.
   ```
2. Or run the proof: `swift test --filter F26Tests` (it parses project.pbxproj).

**Proof.** [Tests/SQLiteTests/Verification/F26Tests.swift](Tests/SQLiteTests/Verification/F26Tests.swift): every framework target's Sources build phase must list Sources/SQLite/Typed/WindowFunctions.swift.

**Suggested fix.** Add a `PBXBuildFile` for WindowFunctions.swift and list it in the SQLite visionOS Sources phase (2 lines). With that change the proof passed. The reviewer also noticed that SQLite watchOS lacks Core/Connection+Aggregation.swift, a separate upstream gap outside the fork's changes.

**Review.** Upheld. The reviewer parsed the project file at HEAD, confirmed visionOS is the only framework target without the file and that the gap is inherited unchanged from upstream, and upheld the finding at medium.

<a id="f27"></a>

### F27: The fork's new lag(spec) and lead(spec) default the offset to 0, so without an offset they return the current row instead of the previous or next row, and a default passed without an offset is never used

**Severity:** medium (reported as high) · **Lens:** engine lens, completeness pass · **Area:** window functions (G3) · **Kind:** wrong result  
**Also upstream at fa0763a:** yes, in upstream's `orderBy` overloads, which also default to `offset: Int = 0` (pinned by upstream's tests at WindowFunctionsTests.swift:35 and :41). The fork copied the default into its new `WindowSpec` overloads; ground rule 2 keeps the upstream overloads as they are, so the proof covers only the new ones.

**Locations:** [Sources/SQLite/Typed/WindowFunctions.swift:324](Sources/SQLite/Typed/WindowFunctions.swift#L324), [Sources/SQLite/Typed/WindowFunctions.swift:340](Sources/SQLite/Typed/WindowFunctions.swift#L340), [Sources/SQLite/Typed/WindowFunctions.swift:32](Sources/SQLite/Typed/WindowFunctions.swift#L32), [Tests/SQLiteTests/Typed/WindowFunctionsTests.swift:265](Tests/SQLiteTests/Typed/WindowFunctionsTests.swift#L265), [Tests/SQLiteTests/Typed/WindowFunctionsTests.swift:274](Tests/SQLiteTests/Typed/WindowFunctionsTests.swift#L274), [Documentation/Index.md:2269](Documentation/Index.md#L2269)

**Expected.** [windowfunctions.html](https://www.sqlite.org/windowfunctions.html) (built-in window functions): `lag(expr)` and `lead(expr)` evaluate expr against the previous and the next row of the partition, NULL when there is none; an offset of 0 evaluates it against the current row; a default replaces NULL only when the row the offset points to does not exist. For galleries a = (10, 20, 30) and b = (50, 60), `size.lag(window)` should give `[nil, 10, 20, nil, 50]` and `size.lag(default: -1, window)` `[-1, 10, 20, -1, 50]`. The plan does not fix the default of the new overloads.

**Actual.** The `WindowSpec` overloads (WindowFunctions.swift:324, :340) declare `offset: Int = 0`, and `offsetArguments` (:32-34) always writes the offset. `size.lag(window)` renders `lag("size", 0) OVER (PARTITION BY "gallery" ORDER BY "position")` and returns each row's own value; `size.lag(default: -1, window)` renders `lag("size", 0, -1)`, whose default can never be returned. No error is raised. The fork's own tests pin this at WindowFunctionsTests.swift:265 and :274, and the overloads' doc comments do not mention the offset or its default; Index.md:2269 only ever passes `offset: 1`.

**Evidence.** The engine lens (completeness pass) at d5b4f3c:

```
HEAD d5b4f3c, system SQLite 3.54.0, scratch probe:
PROBE lag SQL: lag("size", 0) OVER (ORDER BY "position") | lead SQL: lead("size", 0) OVER (ORDER BY "position")
PROBE fork lag/lead rows: ["10,10,10,10", "20,20,20,20", "30,30,30,30"]
PROBE engine lag(size)/lead(size) rows: ["10,NULL,20", "20,10,30", "30,20,NULL"]
```

The proof at integration (`swift test --filter F27Tests`, first 3 of 4 failures; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F27Tests.swift:67: error: -[SQLiteTests.F27Tests test_F27_lagAndLeadOverWindowSpec_withDefaultButNoOffset_returnTheDefaultAtPartitionEdges] : XCTAssertEqual failed: ("[Optional(-1), Optional(10), Optional(20), Optional(-1), Optional(50)]") is not equal to ("[Optional(10), Optional(20), Optional(30), Optional(50), Optional(60)]") - F27: size.lag(default: -1, window) rendered lag("size", 0, -1) OVER (PARTITION BY "gallery" ORDER BY "position") and did not return the previous row or -1
Tests/SQLiteTests/Verification/F27Tests.swift:69: error: -[SQLiteTests.F27Tests test_F27_lagAndLeadOverWindowSpec_withDefaultButNoOffset_returnTheDefaultAtPartitionEdges] : XCTAssertEqual failed: ("[Optional(20), Optional(30), Optional(-1), Optional(60), Optional(-1)]") is not equal to ("[Optional(10), Optional(20), Optional(30), Optional(50), Optional(60)]") - F27: size.lead(default: -1, window) rendered lead("size", 0, -1) OVER (PARTITION BY "gallery" ORDER BY "position") and did not return the next row or -1
Tests/SQLiteTests/Verification/F27Tests.swift:56: error: -[SQLiteTests.F27Tests test_F27_lagAndLeadOverWindowSpec_withoutOffset_readThePreviousAndNextRow] : XCTAssertEqual failed: ("[nil, Optional(10), Optional(20), nil, Optional(50)]") is not equal to ("[Optional(10), Optional(20), Optional(30), Optional(50), Optional(60)]") - F27: size.lag(window) rendered lag("size", 0) OVER (PARTITION BY "gallery" ORDER BY "position") and did not read the previous row of each gallery
Executed 2 tests, with 4 failures (0 unexpected) in 0.243 (0.244) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   try db.execute("CREATE TABLE pictures (position INTEGER, size INTEGER); INSERT INTO pictures VALUES (1, 10), (2, 20), (3, 30)")
   let pictures = Table("pictures")
   let position = SQLite.Expression<Int>("position"), size = SQLite.Expression<Int>("size")
   let previous = size.lag(WindowSpec(orderBy: [position]))   // lag("size", 0) OVER (ORDER BY "position")
   print(try db.prepare(pictures.select(previous).order(position)).map { $0[previous] })   // [10, 20, 30]
   ```
2. Or run the proof: `swift test --filter F27Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F27Tests.swift](Tests/SQLiteTests/Verification/F27Tests.swift): checks values only: `size.lag(window)` and `size.lead(window)` must read the previous and next row of each gallery (nil at the edges), and with `default: -1` they must return -1 at the partition edges. Values are read through an optional copy, so the proof compiles whether or not F02 changes the return type.

**Suggested fix.** Default the offset of the two `WindowSpec` overloads to 1 and update the fork's pins at WindowFunctionsTests.swift:265 and :274. The `orderBy` overloads pass their offset explicitly, so upstream's pins at :35 and :41 still pass; with this change the prover saw F27Tests and the full suite pass (811 tests, 5 skipped, 0 failures). An `offset: Int? = nil` parameter does not compile (ambiguous with the `orderBy` overload). Fix it together with F02: with offset 1, a non-optional read traps at the first row of each partition. The two overload families will then render different offsets for the same window; the doc comments should say so.

**Review.** Upheld with changes. The reviewer confirmed the expected values with `sqlite3` 3.54.0 and the docs, found nothing that documents offset 0 as intended (a plausible but unstated wish for consistency with upstream cannot justify a `default:` that is never used), and kept severity medium. It made the proof's helper generic so the proof survives a fix of F02; the assertions are unchanged.

<a id="f28"></a>

### F28: raiseWhen returns an opaque some TriggerStatement, which Swift allows only from tvOS 13, so Sources/SQLite no longer compiles for the tvOS 12 minimum declared by Package.swift, the podspec and the Xcode tvOS targets (upstream fa0763a does compile)

**Severity:** low (reported as medium) · **Lens:** contract lens, completeness pass · **Area:** triggers (G2) · **Kind:** build / tooling  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/Trigger.swift:108](Sources/SQLite/Typed/Trigger.swift#L108), [Sources/SQLite/Typed/Trigger.swift:125](Sources/SQLite/Typed/Trigger.swift#L125), [Sources/SQLite/Typed/Trigger.swift:147](Sources/SQLite/Typed/Trigger.swift#L147), [Package.swift:51](Package.swift#L51), [SQLite.swift.podspec:22](SQLite.swift.podspec#L22)

**Expected.** The fork keeps compiling for every platform minimum the package declares. Package.swift declares `.tvOS(.v12)` (line 51) and ground rule 4 keeps Package.swift unchanged; the podspec declares `s.tvos.deployment_target = '12.0'` (line 22); the 'SQLite tvOS' and 'SQLiteTests tvOS' targets set `TVOS_DEPLOYMENT_TARGET = 12.0`. All three are byte-identical to fa0763a, and fa0763a typechecks for `arm64-apple-tvos12.0`. Swift allows an opaque result type only from tvOS 13 (iOS 13, macOS 10.15, watchOS 6).

**Actual.** Typechecking Sources/SQLite for tvOS 12.0 fails with three errors, one per `raiseWhen` overload: "'some' return types are only available in tvOS 13.0.0 or newer". Xcode 27 hides this on every real build path: SwiftPM raises the tvOS minimum to 15.0 (the SDK's `MinimumDeploymentTarget`; Trigger.o shows `minos 15.0`), and xcodebuild rejects `TVOS_DEPLOYMENT_TARGET = 12.0` for upstream and the fork alike. A toolchain that still deploys to tvOS 12 would build upstream and fail on the fork; no such toolchain was available to confirm it.

**Evidence.** The contract lens (completeness pass) at d5b4f3c, the same command on a git-archive copy of fa0763a, and why Xcode 27 hides the failure:

```
$ xcrun --sdk appletvos swiftc -typecheck -target arm64-apple-tvos12.0 -swift-version 6 -module-name SQLite -D SystemSQLite -module-cache-path <abs scratch>/mc $(find Sources/SQLite -name '*.swift' | sort)
exit=1
Sources/SQLite/Typed/Trigger.swift:108:104: error: 'some' return types are only available in tvOS 13.0.0 or newer
Sources/SQLite/Typed/Trigger.swift:125:105: error: 'some' return types are only available in tvOS 13.0.0 or newer
Sources/SQLite/Typed/Trigger.swift:147:100: error: 'some' return types are only available in tvOS 13.0.0 or newer
Same command in a git-archive copy of fa0763a:
upstream exit=0
Why current tools hide it:
$ xcodebuild -project SQLite.xcodeproj -scheme "SQLite tvOS" -destination 'generic/platform=tvOS' CODE_SIGNING_ALLOWED=NO build
SQLite.xcodeproj: error: The tvOS deployment target 'TVOS_DEPLOYMENT_TARGET' is set to 12.0, but the range of supported deployment target versions is 15.0 to 27.0.x. (in target 'SQLite tvOS' from project 'SQLite')
** BUILD FAILED **
$ swift build --triple arm64-apple-tvos --sdk .../AppleTVOS27.0.sdk --target SQLite   -> Build complete!
$ vtool -show-build .../Trigger.o   ->  platform TVOS  minos 15.0  sdk 27.0
```

The proof at integration (`swift test --filter F28Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F28Tests.swift:46: error: -[SQLiteTests.F28Tests test_F28_sourcesCompileForTheDeclaredTvOSMinimum] : XCTAssertEqual failed: ("0") is not equal to ("1") - F28: Sources/SQLite (41 files) must compile for tvOS 12.0, the minimum declared by Package.swift (12.0), SQLite.swift.podspec (12.0), SQLite.xcodeproj/project.pbxproj (12.0), but swiftc exited with 1:
Sources/SQLite/Typed/Trigger.swift:108:104: error: 'some' return types are only available in tvOS 13.0.0 or newer
Sources/SQLite/Typed/Trigger.swift:125:105: error: 'some' return types are only available in tvOS 13.0.0 or newer
Sources/SQLite/Typed/Trigger.swift:147:100: error: 'some' return types are only available in tvOS 13.0.0 or newer
Executed 1 test, with 1 failure (0 unexpected) in 6.951 (6.951) seconds
```

**How to reproduce.**

1. Check out d5b4f3c and typecheck the module for the declared minimum (the module cache path must be absolute):

   ```bash
   MC=$(mktemp -d)
   xcrun --sdk appletvos swiftc -typecheck -target arm64-apple-tvos12.0 -swift-version 6 -module-name SQLite -D SystemSQLite -module-cache-path "$MC" $(find Sources/SQLite -name '*.swift' | sort); echo "exit=$?"
   # exit=1: three 'some' return-type errors in Trigger.swift (the same command on fa0763a exits 0)
   ```
2. Or run the proof: `swift test --filter F28Tests` (macOS only; skips if the tvOS SDK is not installed; about 7 s).

**Proof.** [Tests/SQLiteTests/Verification/F28Tests.swift](Tests/SQLiteTests/Verification/F28Tests.swift): reads the oldest tvOS minimum declared by Package.swift, SQLite.swift.podspec and project.pbxproj, typechecks Sources/SQLite with `xcrun --sdk appletvos swiftc` for it in Swift 6 mode with the default trait's define, and requires exit 0.

**Suggested fix.** Return the concrete `Select<Void>` from the three overloads (what the private `select(_:where:)` helper already returns); `any TriggerStatement` or `@available(tvOS 13, *)` also work. With `Select<Void>`, F28Tests and the 43 trigger tests passed (44 tests, 0 failures) in the integration session.

**Review.** Upheld. Upheld. The reviewer confirmed the fork changed no minimum, that the proof passes in an fa0763a copy, that its compiler flags match SwiftPM's real compile line, and that `Select<Void>`, `any TriggerStatement` and `@available(tvOS 13, *)` all pass it. Severity low: only an older toolchain (Xcode 16.3, 16.4 or 26.x, not verifiable here) would expose it, and the fork's consumer is iOS-only.

<a id="f29"></a>

### F29: over(_:) is documented to turn an aggregate function into a window function, but aggregates made with the library's own createAggregation are registered without xValue/xInverse, so mysum(x) OVER (…) fails to prepare with "mysum() may not be used as a window function", and no documentation says so

**Severity:** low · **Lens:** contract lens, completeness pass · **Area:** window functions (G3) · **Kind:** documentation mismatch  
**Also upstream at fa0763a:** no; the defect is in the fork's own code

**Locations:** [Sources/SQLite/Typed/WindowFunctions.swift:271](Sources/SQLite/Typed/WindowFunctions.swift#L271), [Sources/SQLite/Typed/WindowFunctions.swift:292](Sources/SQLite/Typed/WindowFunctions.swift#L292), [Documentation/Index.md:2273](Documentation/Index.md#L2273), [CHANGELOG.md:5](CHANGELOG.md#L5), [Sources/SQLite/Core/Connection+Aggregation.swift:79](Sources/SQLite/Core/Connection+Aggregation.swift#L79)

**Expected.** The `///` comment of both `over(_:)` overloads ("which turns an aggregate function into a window function"), Index.md "Window Specifications" ("The `over` function turns an aggregate function into a window function") and the CHANGELOG bullet make the promise without a qualifier, and the library's own way to make an aggregate is `Connection.createAggregation` (Index.md "Custom Aggregations"). SQLite windows only its built-in aggregates and aggregates registered with `sqlite3_create_window_function` ([windowfunctions.html](https://www.sqlite.org/windowfunctions.html), "User-Defined Aggregate Window Functions": xValue "is what distinguishes a window aggregate function from a legacy aggregate function"). So either `createAggregation` makes window-capable aggregates, or the documentation says which aggregates `over(_:)` can window.

**Actual.** `createAggregation` (upstream API, unchanged since fa0763a) registers through `sqlite3_create_function_v2` (Connection+Aggregation.swift:79) without xValue or xInverse. `SELECT mysum("value")` returns 6, but `mysum("value") OVER (ORDER BY "value")`, built with `over(_:)`, fails to prepare with "mysum() may not be used as a window function (code: 1)". No documentation mentions the limit. The failure is loud, and reaching it needs a raw `Expression(literal:)`, since `createAggregation` returns no typed expression.

**Evidence.** The contract lens (completeness pass) at d5b4f3c:

```
PROBE SQL: SELECT "value", mysum("value") OVER (ORDER BY "value") FROM "numbers" ORDER BY "value"
PROBE error: mysum() may not be used as a window function (code: 1)
```

The proof at integration (`swift test --filter F29Tests`, all 1 failure; paths relative to the repository root):

```
Tests/SQLiteTests/Verification/F29Tests.swift:56: error: -[SQLiteTests.F29Tests test_F29_over_windowsAnAggregateFromCreateAggregation_orTheDocumentationSaysItCannot] : XCTAssertEqual failed: ("[]") is not equal to ("["the /// comment of over(_:) at Sources/SQLite/Typed/WindowFunctions.swift:285", "the /// comment of over(_:) at Sources/SQLite/Typed/WindowFunctions.swift:304", "the /// comments of createAggregation in Sources/SQLite/Core/Connection+Aggregation.swift", "Documentation/Index.md, sections Window SQLite Functions and Custom Aggregations"]") - F29: over(_:) is documented to turn an aggregate function into a window function, but for mysum, made with createAggregation, db.prepare threw "mysum() may not be used as a window function (code: 1)" for SELECT "value", mysum("value") OVER (ORDER BY "value"), mysum("value") OVER (ORDER BY "value" ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) FROM "numbers" ORDER BY "value", and the places listed do not say that SQLite windows built-in aggregates (and aggregate window functions), not the aggregates made with createAggregation
Executed 1 test, with 1 failure (0 unexpected) in 0.143 (0.143) seconds
```

**How to reproduce.**

1. Check out d5b4f3c. In an `SQLiteTestCase` test method run:

   ```swift
   let numbers = Table("numbers"); let value = SQLite.Expression<Int>("value")
   try db.run(numbers.create { $0.column(value) })
   for number in 1...3 { try db.run(numbers.insert(value <- number)) }
   db.createAggregation("mysum", argumentCount: 1, initialValue: Int64(0),
                        reduce: { total, arguments in total + (arguments[0] as? Int64 ?? 0) }, result: { $0 })
   let mysum = SQLite.Expression<Int>(literal: "mysum(\"value\")")
   print(try db.scalar(numbers.select(mysum)))                                         // 6
   _ = try db.prepare(numbers.select(value, mysum.over(WindowSpec(orderBy: [value]))))   // throws: mysum() may not be used as a window function
   ```
2. Or run the proof: `swift test --filter F29Tests`.

**Proof.** [Tests/SQLiteTests/Verification/F29Tests.swift](Tests/SQLiteTests/Verification/F29Tests.swift): accepts either fix. If the windowed custom aggregate prepares, running sums must be `[1, 3, 6]` and sliding sums `[1, 3, 5]`. If prepare throws "may not be used as a window function", the documentation must state the limit: in the `over(_:)` comments or a `createAggregation` comment, and in Index.md (its Window SQLite Functions or Custom Aggregations section, or a paragraph naming `createAggregation` and windows). Many wordings are accepted.

**Suggested fix.** Document the limit. In the integration session, the salvaged doc-only diff (the `over(_:)` comments name built-in aggregates and say `createAggregation` makes an ordinary aggregate) was completed with one sentence in Index.md's Window Specifications section, since the draft diff covered only the `///` comments; with it the draft proof and the 48 window and custom-aggregation tests passed. The reviewer confirmed the corrected proof also passes with that fix and with two other wordings, and through its window branch when `createAggregation` registers via `sqlite3_create_window_function`.

**Review.** Upheld with changes. The reviewer found the promise weak (the sentence mainly describes SQL's OVER clause, and the plan's G3 scopes `over()` to built-in aggregates) but genuine, since the fork's window docs spell out other SQLite limits and Index.md documents `createAggregation`. Severity low. It widened the proof's documentation check, which had rejected correct fixes worded in the repository's own terms or placed at `createAggregation`.

## Considered and rejected

- **F20** (contract lens, triggers; reported low): the plan's expected `forbid_label_on_video` SQL (G2) is not produced verbatim, because each WHERE comparison gets its own parentheses. Not reproduced as a defect: the parentheses are the ones upstream's `==` puts around every comparison, which ground rule 2 keeps, so the plan's string cannot be produced with the design the plan prescribes. The plan's string is an erratum. The plan lives outside this repository, so no proof was written.
- **F23** (engine lens, row values; reported low): `RowValue.in([RowValue])` renders `IN (VALUES …)`, which SQLite rejects in CHECK constraints, partial-index WHERE clauses and generated columns. Refuted: the facts are right, but the rendering is intended and documented (the doc comment at [Sources/SQLite/Typed/RowValue.swift:63](Sources/SQLite/Typed/RowValue.swift#L63) shows it, the source comment at :75-79 explains it, and [Documentation/Index.md:1215](Documentation/Index.md#L1215) shows the same SQL). SQLite forbids subqueries in those places and requires a subquery on the right of a row-value IN, and the plan's own G5 form fails the same way. The proposed OR expansion breaks two of the fork's tests and changes results when the left side is not deterministic. A hand-written OR of row-value `==` comparisons works in those places.

## Coverage

What the finders checked and found correct, condensed from their notes. Unless a line says otherwise, experiments ran on real connections under the default trait (system SQLite 3.54.0), and each area's tests and probes were repeated with `--traits SQLiteSwiftCSQLite` (3.53.4) with the same results.

### Schema (G1, G8)

- **Contract** (about 74 promises, 2 broken: F03, F07). Composite primary and foreign keys in every form (5- and 8-column keys run; `foreignKey` traps on unequal counts as the plan requires), the 4-tuple foreign key enforced by the database, every G8 declaration with the plan's shape and defaults, clause order (GENERATED after DEFAULT; ON UPDATE, ON DELETE and DEFERRABLE after REFERENCES), all 7 expected SQL strings and the 6 integration behaviours, the version gates (generated columns 3.31, STRICT 3.37), additions-only changes to Schema.swift's public declarations, Sendable, a clean `-warnings-as-errors` build, 100% line coverage of the three schema files, and Xcode registration.
- **Engine** (2 findings, both upstream helpers reached through the new builders: F03, F10). No defect in the fork's own G1/G8 code. 21 ColumnSpec combinations created on a real connection; inlined values equal to bound ones for every type except ±inf and NaN; the addColumn rules; `create(temporary:ifNotExists:withoutRowid:strict:)`; keywords, quotes, dots and spaces in names; `createIndex(named:)` and `dropIndex(named:)` on attached and temp tables; named constraints; deferrable foreign keys; `insert(columns:_:)` fed by UNION, CTE, LIMIT/OFFSET, DISTINCT with GROUP BY and LEFT JOIN sources, with correct change counts; composition with printf, CASE, iif and RowValue; 85 upstream calls byte-identical with fa0763a.

### Triggers (G2)

- **Contract** (55 promises, 6 broken: F03, F08, F09, F10, F18, F20). The G2 model (raw values, Sendable, `NEW[col]`, raise as a statement and as a CASE branch, the TriggerStatement conformances, raiseWhen without a FROM table), the planned createTrigger/dropTrigger shapes, FOR EACH ROW, RAISE quoting, the G4 RAISE bridge, every Index.md and `///` example (they compile, produce the SQL shown and run), the stated FAIL/ABORT/ROLLBACK semantics, UPDATE OF, IF NOT EXISTS, temp placement, attached-database qualification, and realistic ZTron triggers rebuilt with the API.
- **Engine** (6 findings: F01, F03, F09, F10, F17, F19). A 240-case matrix of create, fire and drop (timing × event × temporary × ifNotExists × plain, qualified, attached and temp tables, and INSTEAD OF on views): all prepare, land in the right schema and fire; only the drop fails, in 48 cases (F09). Awkward table, trigger and database names; inlined values that round-trip equal to the bound path; all four RAISE actions with awkward messages; raiseWhen's three-valued logic; TriggerBodyBuilder with every statement kind and a 200-statement body; NEW/OLD and `update(of:)`; `Select<Bool>.condition` over many query shapes.

### Window functions (G3)

- **Contract** (about 63 promises, 4 broken: F02, F03, F05, F11). WindowSpec and WindowFrame shape and Sendable, `over(_:)` and its Optional overload, every spec overload, the 11 orderBy-only signatures kept and routed through one rendering path, the integration test, aggregates over windows with the right types (including empty frames), byte-identical output of the orderBy-only API against fa0763a over 168 combinations, and the 7 Index.md examples.
- **Engine** (5 findings: F02, F03, F04, F05, F11). 602 upstream calls byte-identical in SQL, bindings and rows; all 1215 `WindowFrame` combinations compared with hand-written SQL (420 ran with equal rows, 480 were rejected at prepare exactly where SQLite rejects the frame, and the 315 with a negative offset failed only at step, F11); 114 spec-overload combinations (6 specs × 19 functions); typed reads; 80 bindings in the right order; composition with operators, CTEs and GROUP BY; DDL paths; lag/lead defaults of many types equal to the bound path, except a `?` default (F03).

### CASE and iif (G4)

- **Contract** (46 promises, 1 finding, in upstream code the new API runs into: F05). Every planned entry point and the Bool? overloads, the RAISE bridge end to end (ABORT, FAIL and IGNORE in real triggers), the 3 expected SQL lines, binding order, Sendable, 100% line coverage of CaseExpression.swift, and all Index.md and doc-comment examples.
- **Engine** (4 findings, all upstream code meeting CASE or iif output: F05, F10, F12, F21). The SQL that CaseExpression.swift generates was correct in every experiment: every overload of caseWhen, CaseBuilder, `case`, SimpleCaseBuilder and iif; CASE in queries, writes, window specs, DDL and triggers; results equal to hand-written SQL; binding order up to a 3000-branch CASE (6001 bindings, built and run in 0.08 s); literals; identifiers named `case`, `when`, `then`, `else` and `end`; decoding of every type. No crash is reachable through the CASE builders themselves.

### Row values, printf, connection state (G5–G7)

- **Contract** (72 promises, 4 broken: F06, F13, F14, F24). All Index.md and `///` examples render the SQL shown; mismatched row values fail at prepare for 8 shapes; `in(query)` with UNION, WITH and a bare Table; `in(rows)` with 2000 rows; isInTransaction after a failed deferred-FK COMMIT; foreignKeyIndex against foreign_key_list; parameterCount on empty SQL; the documented pragma defaults (legacy_alter_table on in 3.54.0, off in 3.53.4); 100% line coverage of RowValue.swift, Connection+SchemaEditing.swift and SQLiteVersion.swift; additions-only test changes.
- **Engine** (5 findings: F06, F10, F14, F22, F23; F23 rejected). Row values of every type and shape, in(query) and in(rows) including the empty list, bindings, and composition in filters, joins, setters, CASE and triggers; printf/format with the format string always bound; recursiveTriggers per connection and with direct and indirect recursion; legacyAlterTable on and off; isInTransaction with savepoints; foreignKeyViolations on rowid, WITHOUT ROWID, temp and attached tables; isComplete (20 inputs); parameterCount (12 inputs); SQLiteVersion; a differential of the touched upstream API against fa0763a.

### Tooling (G9) and build

- **Contract** (27 promises, 4 broken: F15, F16, F25, F26). The README's base commit is the merge-base; module and product names are unchanged; `swift package diagnose-api-breaking-changes fa0763a --targets SQLite` reports "No breaking changes detected in SQLite"; 37 upstream renderings are identical; every API the CHANGELOG names is public (compiled with a plain `import SQLite`); ground rules 2–5 and 9; each of the 21 new files registered in the Xcode project like its siblings; `xcodebuild test` on SQLite Mac runs 808 tests with 0 failures; the gate's thresholds work; the podspec globs pick up the new files.
- **Engine** (3 findings: F15, F16, F25). `swift test -Xswiftc -warnings-as-errors`: 809 tests, 5 skipped, 0 failures by default; the same with `--traits SQLiteSwiftCSQLite`; 809, 0 skipped, 0 failures with `--traits SQLiteSwiftCSQLite,FTS5,RTree`; 820, 5 skipped, 0 failures with `--traits SQLCipher`. A release build; `xcodebuild` SQLite Mac test (808 tests, 4 skipped, 0 failures), SQLite iOS on an iPhone 17 iOS 26.5 simulator (808, 4, 0), a watchOS build and a tvOS build-for-testing with TVOS_DEPLOYMENT_TARGET 15.0. `make coverage` passes at HEAD (5972 lines, 71 missed, 98.81%; lowest file Typed/Coding.swift at 92.31%). 40 upstream public calls gave identical SQL at both commits.

### Cross-area (completeness passes)

- **Contract** (about 70 checks, 2 broken: F28, F29). CASE and iif in trigger WHEN clauses, RAISE inside CASE inside bodies, window functions inside CASE and CASE inside window specs, views created through asSQL, row values in WHEN clauses and bodies, NEW/OLD inside CASE and row values, printf in bodies, and printf/iif/CASE/RowValue in CHECK, DEFAULT, generated columns and index expressions all prepare and behave correctly on both the inlining and the binding path. 200,000 random Doubles round-trip through inlining. Every other declared platform minimum (iOS 15, macOS 12, watchOS 9, visionOS 1) supports opaque result types; only tvOS 12 does not (F28).
- **Engine** (1 finding: F27). Triggers whose WHEN is built from CASE, iif, row values and `Select<Bool>.condition`, bodies mixing printf, CASE, windows and upserts, FTS5 external-content sync triggers, attached-schema qualification; schema builders fed with CASE, iif, printf and row values; 20,015 Doubles round-trip; no path produces a binding-count mismatch; no new crash points beyond the documented foreignKey preconditions.

### Not run

- SwiftLint: not installed, and `make lint` would download it; it was not downloaded without permission. Finders approximated the rules (no line over 150 characters, no trailing whitespace or double blank lines), so SwiftLint's own verdict is unknown.
- `pod lib lint` (the CocoaPods 1.17.0 bundle is not installed), Carthage, Tuist, and any real CI run.
- Linux and Android builds (the Docker daemon was not running) and the StandaloneSQLite configuration.
- SQLCipher beyond the one full run listed under tooling; no area finder ran its probes under SQLCipher.
- SQLite older than 3.38, an Xcode 16.x or 26.x toolchain (which would show F28 in a real build), and a Swift 6.1 compiler.

### Observations, not reported as findings

- `.github/workflows/build.yml` triggers only on `master`, but origin has only `main`, so CI never runs on the fork; the README build badge points at upstream. The plan allows no tooling change beyond the Makefile, so this was not reported.
- Upstream gaps in SQLite.xcodeproj, unchanged since fa0763a: the SQLite watchOS target lacks Connection+Aggregation.swift; SchemaReaderTests.swift and WindowFunctionsTests.swift are missing from SQLiteTests visionOS, which does not compile; RTreeIntegrationTests.swift is in no target (so Xcode runs 808 tests and SwiftPM 809); Xcode 27 rejects TVOS_DEPLOYMENT_TARGET 12.0.
- Upstream behaviour the fork did not change: a step-time error such as `ntile(0)` traps inside `for row in try db.prepare(…)` (the `try!` in FailableIterator.next); TEXT containing NUL is truncated when bound and when read; an aliased Table's alias is used as the table name by createIndex and createTrigger; `foreignKeyViolations(table: nil)`, like `PRAGMA foreign_key_check`, checks only the main schema.
- Commit 8ac1e1c reports 98.76% line coverage (5,801 lines, 72 missed); at HEAD the gate measures 98.81% (5,972 lines, 71 missed), although no source or test file changed in between. The gate passes either way.
- The plan's G8 expected SQL #1 is rejected by SQLite because it declares no `tool` column; the repository test pins the string without running it, and the documented version adds the column. The plan's tags (ztron-extensions-0.1.0 and 0.2.0) do not exist.
- During the audit, one finder's cleanup removed another finder's upstream copy in a shared scratch folder; it was restored at once from `git archive fa0763a`. No finding depends on that copy.
