export const meta = {
  name: 'two-lens-verification',
  description: 'Audit the ZTronSQLiteSwift fork through two independent lenses (contract, engine), prove each finding with a now-failing XCTest, let a skeptic challenge it, then integrate the proofs and write the report',
  whenToUse: 'Independent two-lens audit of a Swift package with one proof test per finding',
  phases: [
    { title: 'Find', detail: 'contract lens and engine lens over six areas, each finder alone in its own worktree' },
    { title: 'Dedup', detail: 'merge findings that share a root cause' },
    { title: 'Prove', detail: 'one now-failing XCTest per finding, checked against a minimal fix' },
    { title: 'Challenge', detail: 'a skeptic tries to refute each proof' },
    { title: 'Gaps', detail: 'one completeness pass per lens, focused on cross-area interactions' },
    { title: 'Integrate', detail: 'copy upheld proofs into the checkout, run them, write the report' },
  ],
}

const REPO = args.repo
const PLAN = args.plan
const PROOFS = args.proofs
const REPORT = args.report
const SEV = { critical: 0, high: 1, medium: 2, low: 3 }
const AREA_ORDER = ['schema', 'triggers', 'window', 'case', 'small', 'tooling', 'cross-area']
const cut = (s, n) => {
  const t = typeof s === 'string' ? s : (s == null ? '' : JSON.stringify(s))
  return t.length > n ? t.slice(0, n) + ' [...truncated]' : t
}
const basename = s => String(s || '').split('/').pop()

const FACTS = `## Repository
- ZTronSQLiteSwift is a fork of SQLite.swift (Swift module SQLite). Upstream master is commit fa0763a; HEAD is d5b4f3c; everything in "git diff fa0763a HEAD" is the fork's work.
- The fork was built against a written plan: ${PLAN} (ground rules in section 1, packages G1 to G6 in section 3, amendments and G7 to G9 in section 9). README.md (fork note at the top), CHANGELOG.md ("Unreleased (ztron fork)") and Documentation/Index.md also describe it.

## Measured facts (do not re-derive)
- Toolchain: Swift 6.4, Xcode 27.0, macOS 27 arm64, 8 cores.
- The default trait SystemSQLite links the system SQLite 3.54.0 (the same library as /usr/bin/sqlite3). --traits SQLiteSwiftCSQLite links the embedded CSQLite 3.53.4.
- "swift build --build-tests" takes about 20 s from clean; dependencies resolve from the local SwiftPM cache.
- Baseline at HEAD: "swift test" runs 809 tests, 5 skipped, 0 failures.`

const RULES = `## Working rules
- Your current working directory is your own git worktree of the repository at HEAD. Build, run and edit only there (exceptions are named in your task).
- The main checkout ${REPO} is read-only for you. You may read files there; never edit, build or run anything that writes in it.
- Never commit, push or create branches, and do not change git config.
- Experiments: throwaway XCTest files go in Tests/SQLiteTests/Scratch/ in your worktree; run them with: swift test --filter <ClassName>. Use @testable import SQLite. SQLiteTestCase (Tests/SQLiteTests/TestHelpers.swift) gives each test an in-memory Connection named db. Raw SQL checks: sqlite3 :memory: (system SQLite 3.54.0).
- All test files compile into one target. Declare nothing at top level except your test class, give it a unique name, and keep helpers private inside it. TestHelpers.swift already declares globals such as table, users, int, string, bool, qualifiedTable and _view.
- To compare with upstream, make a plain copy outside the repository: U=$(mktemp -d)/upstream; mkdir -p "$U"; git archive fa0763a | tar -x -C "$U"; then build and test there, and delete it when done.
- SQLite's own documentation (sqlite.org/lang_*.html, sqlite.org/pragma.html) is the reference for SQL semantics; fetch it if you have a web tool, otherwise test with sqlite3.
- When you finish, delete your scratch files and revert every change in your worktree, so that git status --porcelain prints nothing (.build is ignored).`

const FINDING_RULES = `## What a finding is
A concrete, reproducible defect in this repository, triggered by an experiment you actually ran:
- generated SQL that SQLite rejects, or that means something other than what the API says;
- wrong results, wrong Swift types, wrong binding count or order, or a crash (fatalError, precondition, force unwrap) reachable from legal input through public API;
- values or identifiers that are not escaped, so the SQL breaks or can be injected;
- public API that existed upstream at fa0763a and now behaves or renders differently;
- a promise in the plan, README, CHANGELOG, Documentation/Index.md or a /// doc comment that the code does not keep (an example that does not compile or produces other SQL than shown, a stated behaviour that does not hold, an API the plan or CHANGELOG lists that is missing or has another shape);
- a build, lint, coverage-gate or project-file problem the fork introduced.
Not findings: style, naming taste, features nobody promised, limitations the docs state plainly (unless the plan requires otherwise), problems you could not trigger, and defects that exist identically at fa0763a in code the fork did not touch (mention those in coverage_notes only, unless a new fork API exposes them; then report them with pre_existing_upstream = true).
Severity: critical = data loss, corruption, injection or a crash on ordinary input; high = wrong SQL or wrong results on ordinary input, or a broken promise central to a plan package; medium = an edge case of real use, or a wrong documentation example; low = cosmetic or very unlikely.

## Evidence
Every finding needs the verbatim output of the experiment that triggered it (the generated SQL, the SQLite error, the XCTest failure line). Then write candidate_test: complete XCTest method(s) asserting the CORRECT behaviour, so they fail today and pass once fixed. Assert observable behaviour (SQL that SQLite accepts, the rows returned, the error thrown), not incidental formatting, unless the exact text is itself the promise (the plan's expected SQL, a documentation example). If the defect is a crash, say so: the proof stage has a helper that runs the crashing body in a child process.
Report each distinct defect once; if one root cause shows in several APIs, report it once and list every location.`

const LENSES = [
  {
    key: 'contract',
    name: 'contract lens',
    text: `## Your lens: CONTRACT (does the code keep the promises made about it?)
Promises for your area come from, in this order:
1. The plan sections listed for your area: API shapes, expected SQL strings, preconditions, Sendable requirements, binding rules and the tests the plan demands; plus the ground rules in section 1 and the amendments in section 9.1. The plan's signatures were proposals ("agents may refine names but must keep the shape"): a renamed argument label is not a finding; a missing entry point, a different shape or different semantics is.
2. The CHANGELOG "Unreleased (ztron fork)" bullets and the README fork note, where they concern your area.
3. The Documentation/Index.md sections listed for your area: every code example must compile as written (with the declarations the section shows or obviously implies) and produce exactly the SQL in its comments.
4. The /// doc comments of the public declarations in your files: every example and every stated behaviour.
Method: first extract the promises into a checklist, then design for each an experiment that would expose a violation, run it, and report each violated promise. In coverage_notes, give how many promises you checked and name the ones you could not check.`,
  },
  {
    key: 'engine',
    name: 'engine lens',
    text: `## Your lens: ENGINE (is the behaviour right, with SQLite itself as the oracle?)
Ignore what the documents promise and judge only what happens. Drive every public entry point in your area with adversarial but legal inputs and run the result on a real in-memory Connection, under the default trait and, for version-sensitive features, also with --traits SQLiteSwiftCSQLite. For each entry point check:
(a) the SQL prepares: no syntax error, no "misuse of window function", no "parameters are not allowed", no "row value misused";
(b) the results equal a hand-written SQL equivalent on fixture data, NULLs and three-valued logic included;
(c) the bindings match the placeholders in count and order (Statement.bind calls fatalError on a count mismatch);
(d) values written into SQL as literals (DDL, trigger bodies, CHECK, DEFAULT, partial-index WHERE, generated columns) are quoted correctly: single and double quotes, NUL, emoji, Blob, Double infinity, NaN and -0.0, Date, UUID, Bool, Int64.min; nothing can be injected;
(e) identifiers containing double quotes, dots, spaces or keywords; tables qualified with an attached database; temp objects;
(f) empty, single and many elements for every collection parameter; mismatched arities;
(g) composition: negation, &&, ||, arithmetic and comparisons on the result; builders nested in each other; use in filter, select, order, group, update setters, insert values and trigger bodies, where precedence and parentheses matter;
(h) the declared Swift type (Expression<T> or T?) against what SQLite returns: reading row[expr] must not crash or mis-decode;
(i) crashes reachable from legal input.
Differential oracle: where the fork rewrote code that existed upstream, run the same public calls at fa0763a (a git-archive copy, see the working rules) and at HEAD, and compare SQL text, bindings and results. In coverage_notes, list the entry points you exercised and what passed.`,
  },
]

const AREAS = [
  {
    key: 'tooling',
    name: 'Project, build, coverage gate and fork documents (plan G9 and ground rules)',
    files: 'README.md (fork note), CHANGELOG.md ("Unreleased (ztron fork)"), Makefile (coverage target), SQLite.xcodeproj/project.pbxproj, SQLite.swift.podspec, Package.swift, .github/workflows/build.yml, .swiftlint.yml, Tests/.swiftlint.yml',
    tests: 'none specific; the whole suite',
    plan: 'section 1 (ground rules), section 9.1 (the Xcode project paragraph), section 9.4 G9',
    docs: 'the README fork note and the CHANGELOG fork section',
    contract: [
      'README: "nothing that exists upstream changed signature or behaviour". Compare the public API at fa0763a and at HEAD (for example swift package diagnose-api-breaking-changes fa0763a, or symbol graphs of both) and report any public declaration removed or changed, and any upstream behaviour change you can show.',
      'CHANGELOG bullets: each named API exists under that name and does what the bullet says.',
      'Makefile coverage target against section 9.4: 97.5% in total, 90% per file, only files under Sources/, no exclusion list. Print the raw llvm-cov report and check the awk reads the right columns for this llvm-cov; check the gate really fails below either threshold (e.g. make coverage COVERAGE_TOTAL_MIN=99.99, then COVERAGE_FILE_MIN=99.99); check every Sources file is in the report; check the claim in commit 8ac1e1c (98.76%).',
      'Xcode project (section 9.1): upstream registers every source and test file once per platform target. Check that every file the fork added (Sources and Tests) is registered like an upstream file of the same kind: count its PBXBuildFile and PBXFileReference entries and its presence in each target\'s Sources build phase, and compare with Sources/SQLite/Typed/Query.swift and Tests/SQLiteTests/Typed/QueryTests.swift.',
      'SQLite.swift.podspec: its globs pick up the new files.',
      'Ground rules: Package.swift unchanged (rule 4), no upstream test file changed (rule 2), lint clean (rule 8: make lint runs SwiftLint 0.63.1 --strict), new public types Sendable where the surrounding types are (rule 3), a CHANGELOG entry and a documentation snippet per package (rule 9).',
    ],
    engine: [
      'Run the CI matrix of .github/workflows/build.yml locally where the machine allows: swift test -Xswiftc -warnings-as-errors (default trait); the same with --traits SQLiteSwiftCSQLite; with --traits SQLiteSwiftCSQLite,FTS5,RTree; with --traits SQLCipher; make lint; xcodebuild -scheme "SQLite Mac" test with -derivedDataPath inside your worktree; the iOS scheme if a simulator exists (xcrun simctl list devices available); cd Tests/SPM && swift run.',
      'make coverage: does it pass at HEAD, does it find the test binary, does the gate fail when it should.',
      'A failure that also happens at fa0763a (check with a git-archive copy) is upstream\'s and not a finding; a failure the fork caused is. Do not chase environment problems (no simulator, no CocoaPods, no network); list them in coverage_notes as not run.',
    ],
  },
  {
    key: 'triggers',
    name: 'Triggers (plan G2)',
    files: 'Sources/SQLite/Typed/Trigger.swift (new); the RAISE bridge overloads in Sources/SQLite/Typed/CaseExpression.swift (search for Expression<Void>)',
    tests: 'Tests/SQLiteTests/Typed/TriggerTests.swift',
    plan: 'section 3 G2; section 4 step 3 (the G2+G4 bridge overload)',
    docs: '"Triggers" (Documentation/Index.md line 1860)',
    contract: [
      'Every declaration of the model in section 3 G2: TriggerTiming, TriggerEvent, RaiseAction (raw values, Sendable), NEW and OLD, raise, TriggerStatement and its conformances, raiseWhen ("needs no FROM table"), createTrigger and dropTrigger on Table and on View (INSTEAD OF only), FOR EACH ROW always emitted; the bridge overload (CASE ... THEN RAISE with Expression<Void> branches).',
      'The exact expected statement in section 3 G2 (forbid_label_on_video).',
      '"Strings inside RAISE must be escaped by the library\'s quoting (single quotes doubled), never interpolated raw."',
      'The integration tests section 3 G2 asks for: the thrown Result.error message equals the RAISE text; dropTrigger removes the trigger from sqlite_master.',
      'Doc-comment claims, e.g. "It is qualified with the database of the table, if the table has one", the temp-trigger qualification rule quoted from SQLite, "The statement cannot have parameters, so every value in the condition and in the body is written into it as a literal, quoted by the library", and the examples in the TriggerBodyBuilder comment.',
    ],
    engine: [
      'Every timing x event x temporary x ifNotExists x table kind: plain, qualified with "main", qualified with an ATTACHed database, a View. Check each statement prepares, the trigger lands in the right schema and fires as intended.',
      'UPDATE OF with namespaced columns (NEW[col], table[col]) or expressions; SQLite wants bare column names.',
      'Bodies with Insert, Update, Delete, Select, raise, raiseWhen and CASE ... THEN RAISE; values inlined as literals (quotes, NUL, Blob, Date, Double, NULL, Bool); statements SQLite forbids in trigger bodies (qualified table names, INSERT DEFAULT VALUES, INDEXED BY, ORDER BY or LIMIT on UPDATE or DELETE, a WITH clause, RETURNING, upsert): does the builder emit them for ordinary inputs?',
      'Select<Bool>.condition when the query does not start with "SELECT EXISTS " (a query with a WITH clause, distinct, joined, limited, compound) and with exists of such queries: what SQL results, and is it right?',
      'raise message escaping; raise(.ignore); RAISE used outside a trigger.',
      'TriggerBodyBuilder with if, if/else, for loops and arrays; an empty body (SQLite requires at least one statement).',
      'dropTrigger for temp triggers and for qualified names.',
    ],
  },
  {
    key: 'case',
    name: 'CASE and iif (plan G4)',
    files: 'Sources/SQLite/Typed/CaseExpression.swift (new, 938 lines)',
    tests: 'Tests/SQLiteTests/Typed/CaseExpressionTests.swift',
    plan: 'section 3 G4 (and the RAISE bridge in its last paragraph and in section 4)',
    docs: '"Conditional Expressions" (Documentation/Index.md line 2141)',
    contract: [
      'Every declaration of section 3 G4: caseWhen with an Expression and with a value then, CaseBuilder.when, else and end (end typed T?), the simple case(_:) builder, iif; "Nullable (Expression<Bool?>) condition overloads must exist too"; "then: Expression<Void> overloads returning Expression<Void>" for RAISE.',
      '"Bindings must flow through in the correct order (conditions interleaved with results). Test with parameters in both WHEN and THEN positions."',
      'The three expected SQL lines in section 3 G4.',
      'Every example in Documentation/Index.md "Conditional Expressions" compiles as written and produces the SQL shown; every doc-comment example in CaseExpression.swift.',
    ],
    engine: [
      'Bindings in every position at once (subject, each WHEN, each THEN, ELSE); run the statement and compare with hand-written SQL.',
      'Optional conditions (NULL falls through), an optional or NULL subject (CASE NULL WHEN NULL never matches), nullable branch values, end versus else typing, mixing T and T? branches.',
      'Nesting: CASE inside CASE and iif, inside filter, order, group, select, update setters, insert values and trigger bodies (literal inlining); CASE with an exists condition.',
      'Precedence: combine the result with ==, +, !, &&, ||, like and in, and check the parentheses keep the meaning.',
      'Decoding Bool, Double, Int64, String, Blob, Date and UUID results.',
      'iif with optional arguments; iif needs SQLite 3.32.',
      'The Expression<Void> RAISE branches inside a trigger body.',
    ],
  },
  {
    key: 'schema',
    name: 'Composite keys and run-time schema builders (plan G1 and G8)',
    files: 'Sources/SQLite/Typed/Schema.swift (fork changes: git diff fa0763a HEAD -- Sources/SQLite/Typed/Schema.swift); Sources/SQLite/Typed/Schema+Dynamic.swift (new); Sources/SQLite/Core/SQLiteFeature.swift (fork changes)',
    tests: 'Tests/SQLiteTests/Schema/SchemaTests.swift (fork additions at the end), Tests/SQLiteTests/Typed/Schema+DynamicTests.swift',
    plan: 'section 3 G1; section 9.1 (the G1 Files and assertSQL notes); section 9.3 G8',
    docs: '"Composite Keys" (Documentation/Index.md line 740) and "Describing a Schema at Run Time" (line 1777)',
    contract: [
      'G1: primaryKey of five or more columns through the array and the variadic form; foreignKey with arrays, including the precondition that both arrays have the same count; the four-column tuple overloads of foreignKey; the GALLERY statement in section 3 G1; the integration test G1 asks for (a five-column foreign-key violation raises SQLITE_CONSTRAINT).',
      'G8: every declaration in the "Add" block of section 9.3 (shape, defaults, Sendable, TableBuilder.Dependency: Sendable); the clause-order rule (GENERATED ALWAYS AS (...) STORED or VIRTUAL after DEFAULT; ON UPDATE, ON DELETE and the deferrable clause after REFERENCES); each expected SQL string in section 9.3; "only declarations that are not public change" in Schema.swift and "the existing column(...) overloads ... output cannot change"; SQLiteFeature cases generatedColumns (3.31) and strictTables (3.37); insert(columns:_:) returns Update so that running it yields the number of rows copied; the integration behaviours section 9.3 lists (generated column readable, deferrable foreign key tolerated until commit, renameColumn and dropColumn change PRAGMA table_info, partial unique index, STRICT rejects wrong types).',
    ],
    engine: [
      'ColumnSpec in every combination against SQLite\'s column-constraint grammar: primaryKey with autoincrement on a non-INTEGER datatype, null false with generatedAs, stored without generatedAs, defaultValue together with generatedAs, collate, check/defaultValue/generatedAs holding strings with quotes, Double.infinity, Blob, Date or NULL (they are inlined as literals), references with deferrable and no actions.',
      'addColumn against what ALTER TABLE ADD COLUMN allows (no PRIMARY KEY or UNIQUE, NOT NULL needs a non-NULL default, no STORED generated column, REFERENCES with a non-NULL default while foreign_keys is on).',
      'create(temporary:ifNotExists:withoutRowid:strict:) with withoutRowid and strict both true (SQLite wants the two table options separated by a comma), with temporary and a qualified table, with ifNotExists.',
      'Named constraints and index names containing quotes or dots; unique(_:name:); foreignKey(...deferrable:name:) with a nil deferrable; one versus many columns; mismatched arity.',
      'createIndex(named:on:unique:ifNotExists:where:) with DESC, collated or expression columns, on a qualified table (SQLite qualifies the index name, not the table), with a WHERE holding values (a partial-index WHERE cannot have parameters, so values must be inlined).',
      'renameColumn, dropColumn and dropIndex on qualified tables.',
      'insert(columns:_:) with a query that has bindings, a compound query or a CTE; the changes count after running the returned Update.',
      'Differential against fa0763a: the upstream TableBuilder.column overloads, the primaryKey and foreignKey tuple overloads, create, drop, rename and addColumn for a broad sample of options must produce the same SQL.',
    ],
  },
  {
    key: 'window',
    name: 'Window specifications and window functions (plan G3)',
    files: 'Sources/SQLite/Typed/WindowFunctions.swift (upstream functions rewritten: git diff fa0763a HEAD -- Sources/SQLite/Typed/WindowFunctions.swift); the aggregate functions of Sources/SQLite/Typed/AggregateFunctions.swift as used with over(_:)',
    tests: 'Tests/SQLiteTests/Typed/WindowFunctionsTests.swift',
    plan: 'section 3 G3',
    docs: '"Window Specifications" (Documentation/Index.md line 2252)',
    contract: [
      'WindowSpec(partitionBy:orderBy:frame:) and its rendering ("PARTITION BY a, b ORDER BY c ROWS BETWEEN ..." or empty for OVER ()), WindowFrame kinds (rows, range, groups) and bounds (unbounded, current row, n preceding, n following), ExpressionType.over(_:) with a default spec, and the spec overloads of rowNumber, rank, denseRank, percentRank, cumeDist, ntile and of the lag, lead, firstValue, lastValue and value (nth_value) methods.',
      '"Keep every existing orderBy-only signature; implement them by delegating to the spec variant", and ground rule 2: upstream output must not change.',
      'The three expected SQL lines in section 3 G3; the integration test section 3 G3 asks for (6 rows, 2 partitions, rowNumber and count(*).over()).',
      'Every example in Documentation/Index.md "Window Specifications" and in the doc comments.',
    ],
    engine: [
      'Differential against fa0763a for every upstream window-function signature: SQL text, bindings array and results, including lag and lead defaults of every Value type (strings with quotes, NULL, Double, Blob, Date) that upstream inlined with asSQL, ntile\'s size that upstream bound as a parameter, and nth_value\'s index.',
      'Frames: every kind and bound combination, single-bound forms, combinations SQLite rejects (start UNBOUNDED FOLLOWING, end UNBOUNDED PRECEDING, start after end), negative offsets, offsets that end up as bound parameters (SQLite wants constant non-negative expressions), RANGE with an offset and zero or two ORDER BY terms, EXCLUDE clauses if offered.',
      'partitionBy and orderBy holding bound values, collations, DESC, NULLS FIRST and LAST; the binding order between function arguments and the spec.',
      'over() on count(*), count(x), sum, avg, min, max, total, group_concat with a separator, and on distinct aggregates (SQLite rejects DISTINCT in window aggregates); over() on a non-aggregate expression; over() applied twice.',
      'Result types: percent_rank and cume_dist are REAL, count is INTEGER; reading row[expr] with the declared Swift type.',
    ],
  },
  {
    key: 'small',
    name: 'Row values, printf and format, recursive_triggers, connection and statement state (plan G5, G6, G7)',
    files: 'Sources/SQLite/Typed/RowValue.swift (new); printf and format in Sources/SQLite/Typed/CoreFunctions.swift (fork changes); recursiveTriggers in Sources/SQLite/Core/Connection+Pragmas.swift (fork changes); Sources/SQLite/Core/Connection+SchemaEditing.swift (new); parameterCount in Sources/SQLite/Core/Statement.swift (fork changes); Sources/SQLite/Core/SQLiteVersion.swift (fork changes)',
    tests: 'Tests/SQLiteTests/Typed/RowValueTests.swift, Tests/SQLiteTests/Core/CoreFunctionsTests.swift, Tests/SQLiteTests/Typed/CoreFunctionsIntegrationTests.swift, Tests/SQLiteTests/Core/Connection+PragmaTests.swift, Tests/SQLiteTests/Core/Connection+SchemaEditingTests.swift',
    plan: 'section 3 G5; section 3 G6 with the section 9.1 G6 amendment; section 9.2 G7',
    docs: '"Row Values" (Documentation/Index.md line 1197), "Formatting with printf" (line 2206), "Inspecting Statements and Connection State" (line 2611), "recursive_triggers" (line 2890)',
    contract: [
      'G5: RowValue(_ columns: [Expressible]) and the variadic init, in(_ query:), in(_ rows:), == with a RowValue and with a QueryType, the expected SQL in section 3 G5, and the documented note that SQLite reports a column-count mismatch at prepare time.',
      'G6: recursiveTriggers get and set; printf and format "must bind the format string as a parameter, not interpolate it"; format is the SQLite 3.38 alias.',
      'G7: every declaration in section 9.2: legacyAlterTable, isInTransaction, foreignKeyViolations(table:), static isComplete(_:), ForeignKeyViolation (fields, Equatable, CustomStringConvertible, Sendable, rowId nil for WITHOUT ROWID tables, foreignKeyIndex is the position in PRAGMA foreign_key_list(table)), Statement.parameterCount, a public SQLiteVersion(major:minor:point: = 0); the expected SQL in section 9.2 (PRAGMA foreign_key_check("GALLERY")); "foreignKeyCheck(table:) stays as it is"; the StandaloneSQLite import ladder; every behaviour the 9.2 Tests paragraph lists.',
      'Every example in the Documentation/Index.md sections listed.',
    ],
    engine: [
      'RowValue: zero or one element, in([]) with an empty list, rows of different arity, NULL elements and three-valued logic in == and IN, binding order across columns, rows and subquery, negation, use in filters and in trigger WHEN clauses and bodies (inlined literals), comparison with a subquery that returns several rows.',
      'printf and format: format strings with quotes and %, arguments of every Value type and NULL, use inside DDL or a trigger body (no parameters allowed there), format on SQLite before 3.38, the result type.',
      'recursiveTriggers: the setter and getter really change trigger recursion, per connection.',
      'legacyAlterTable round trip and effect; isInTransaction with nested savepoints, after a rollback, after a failed COMMIT (deferred foreign-key violation), with BEGIN issued through execute.',
      'foreignKeyViolations: rowid and WITHOUT ROWID tables, several foreign keys (fkid order), table names that need quoting (quotes, spaces, dots), tables in an attached database (table nil and a name), a table that does not exist, the referenced table name returned.',
      'isComplete: comments, unterminated strings, CREATE TRIGGER bodies, the empty string, whitespace only, unicode, an embedded NUL.',
      'parameterCount with ?NNN, :name, @name, $name and repeated names.',
      'SQLiteVersion(major:minor:point:) comparisons, equality with the connection\'s version, description.',
    ],
  },
]

const FINDING_ITEM = {
  type: 'object',
  properties: {
    title: { type: 'string', description: 'One line that states the defect' },
    area: { type: 'string', enum: ['schema', 'triggers', 'window', 'case', 'small', 'tooling', 'cross-area'] },
    severity: { type: 'string', enum: ['critical', 'high', 'medium', 'low'] },
    kind: { type: 'string', enum: ['wrong-sql', 'wrong-result', 'crash', 'binding', 'escaping-injection', 'compat-break', 'spec-deviation', 'doc-mismatch', 'build-tooling', 'concurrency', 'other'] },
    locations: { type: 'array', items: { type: 'string' }, description: 'Repository-relative path:line for each place involved' },
    expected: { type: 'string', description: 'The correct behaviour and the source that says so (plan section, doc line, sqlite.org page, upstream behaviour)' },
    actual: { type: 'string', description: 'What happens instead' },
    evidence: { type: 'string', description: 'Verbatim output of the experiment you ran' },
    repro: { type: 'string', description: 'Minimal Swift snippet and/or shell commands that show it' },
    candidate_test: { type: 'string', description: 'Complete XCTest method(s) asserting the correct behaviour; they fail today' },
    reachable_via_public_api: { type: 'boolean' },
    pre_existing_upstream: { type: 'boolean', description: 'true if the same defect exists at fa0763a' },
  },
  required: ['title', 'severity', 'kind', 'locations', 'expected', 'actual', 'evidence', 'repro', 'candidate_test', 'reachable_via_public_api', 'pre_existing_upstream'],
}

const FINDINGS_SCHEMA = {
  type: 'object',
  properties: {
    findings: { type: 'array', items: FINDING_ITEM },
    coverage_notes: { type: 'string', description: 'What you checked and found correct (how many promises or entry points), and what you could not check' },
  },
  required: ['findings', 'coverage_notes'],
}

const CLUSTERS_SCHEMA = {
  type: 'object',
  properties: {
    clusters: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          title: { type: 'string', description: 'One line that states the defect' },
          severity: { type: 'string', enum: ['critical', 'high', 'medium', 'low'] },
          members: { type: 'array', items: { type: 'integer' } },
          duplicate_of: { type: 'string', description: 'Id of an earlier-round cluster this duplicates; empty string otherwise' },
          reason: { type: 'string' },
        },
        required: ['title', 'severity', 'members', 'reason'],
      },
    },
  },
  required: ['clusters'],
}

const PROOF_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['reproduced', 'not-reproduced', 'cannot-test'] },
    refined_title: { type: 'string' },
    refined_expected: { type: 'string', description: 'Correct behaviour and its source' },
    refined_actual: { type: 'string' },
    severity: { type: 'string', enum: ['critical', 'high', 'medium', 'low'] },
    test_file_path: { type: 'string', description: 'Path in the repository, e.g. Tests/SQLiteTests/Verification/F07Tests.swift' },
    test_file_content: { type: 'string', description: 'Exact content of the proof file' },
    test_command: { type: 'string', description: 'Exact command that runs the proof, e.g. swift test --filter F07Tests' },
    failure_output: { type: 'string', description: 'Verbatim failure lines from running the proof' },
    configuration: { type: 'string', description: 'The trait or platform the proof fails under, e.g. default (system SQLite 3.54.0)' },
    fix_check: { type: 'string', enum: ['passes-with-fix', 'still-fails-with-fix', 'not-attempted'] },
    fix_diff: { type: 'string', description: 'The minimal fix you tried, as a unified diff, or empty' },
    copied_to_proofs_dir: { type: 'boolean' },
    notes: { type: 'string' },
  },
  required: ['verdict', 'refined_title', 'refined_expected', 'refined_actual', 'severity', 'test_file_path', 'test_file_content', 'test_command', 'failure_output', 'configuration', 'fix_check', 'fix_diff', 'copied_to_proofs_dir', 'notes'],
}

const REVIEW_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['upheld', 'upheld-with-changes', 'refuted'] },
    severity: { type: 'string', enum: ['critical', 'high', 'medium', 'low'] },
    rationale: { type: 'string', description: 'Why, with the sources you checked' },
    expectation_correct: { type: 'boolean' },
    test_fails_for_stated_reason: { type: 'boolean' },
    reran_proof: { type: 'boolean' },
    rerun_output: { type: 'string' },
    corrected_test_file_content: { type: 'string', description: 'Full corrected proof file if you changed it; empty otherwise' },
    corrected_copied_to_proofs_dir: { type: 'boolean' },
  },
  required: ['verdict', 'severity', 'rationale', 'expectation_correct', 'test_fails_for_stated_reason', 'reran_proof', 'rerun_output', 'corrected_test_file_content', 'corrected_copied_to_proofs_dir'],
}

const INTEGRATE_SCHEMA = {
  type: 'object',
  properties: {
    report_path: { type: 'string' },
    proofs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          file: { type: 'string' },
          fails_now: { type: 'boolean' },
          first_failure_line: { type: 'string' },
        },
        required: ['id', 'file', 'fails_now', 'first_failure_line'],
      },
    },
    full_suite: { type: 'string', description: 'The Executed line of the full run and the failing test names' },
    non_proof_failures: { type: 'array', items: { type: 'string' } },
    notes: { type: 'string' },
  },
  required: ['report_path', 'proofs', 'full_suite', 'non_proof_failures', 'notes'],
}

const bullets = list => list.map(s => '- ' + s).join('\n')

function finderPrompt(lens, area) {
  return `You are one of twelve independent verifiers auditing a Swift package. You work alone: the others cover other areas or use the other lens, and you will not see their results.

${FACTS}

${RULES}

${lens.text}

## Your area: ${area.name}
Files in scope: ${area.files}
Plan sections: ${area.plan}
Documentation: ${area.docs}
Existing tests (read them to learn what is covered; a defect they miss is still a finding): ${area.tests}

Starting points (ideas, not conclusions; go beyond them):
${bullets(area[lens.key])}

${FINDING_RULES}

Set area to "${area.key}" on every finding. Return the structured output. If nothing survives your own scrutiny, return an empty findings list and say in coverage_notes what you checked.`
}

function gapPrompt(lens, clusters, notes) {
  return `You are the completeness pass of the ${lens.name}. Twelve verifiers audited this repository in six areas, six with your lens and six with the other lens. Find the defects they missed; do not repeat theirs.

${FACTS}

${RULES}

${lens.text}

## Already reported (do not report these again)
${JSON.stringify(clusters.map(c => ({ id: c.id, title: c.title, locations: c.locations })), null, 1)}

## What the verifiers say they checked
${notes.map(n => '- [' + n.lens + '/' + n.area + '] ' + cut(n.coverage_notes, 1500)).join('\n')}

## Where to look
1. Interactions between areas, which no single-area verifier owned: a builder from one area used inside another (CASE or iif in a trigger body or WHEN; raise inside CASE inside a trigger; a window function inside CASE or ORDER BY; row values in a trigger WHEN or body; printf or CASE in a CHECK, DEFAULT, generated column or partial-index WHERE built with ColumnSpec or createIndex; a window over a CASE; NEW and OLD inside CASE and row values). These go through the literal-inlining path (asSQL) or the bindings path; check both.
2. Public entry points or promises the coverage notes do not mention.
3. Anything the notes say could not be checked, if you can check it.
Set area to the area of the main defective code, or "cross-area".

${FINDING_RULES}

Return the structured output; an empty findings list is a valid answer.`
}

function dedupPrompt(items, existing) {
  const compact = items.map((f, i) => ({
    index: i, lens: f.lens, area: f.area, title: f.title, severity: f.severity, kind: f.kind,
    locations: f.locations, expected: cut(f.expected, 700), actual: cut(f.actual, 700),
  }))
  const earlier = existing.length
    ? `\nClusters from the earlier round already exist. A new finding that duplicates one of them goes in its own cluster with duplicate_of set to that id:\n${JSON.stringify(existing.map(c => ({ id: c.id, title: c.title, locations: c.locations })), null, 1)}\n`
    : ''
  return `You merge audit findings that describe the same defect. Below are ${items.length} findings from independent verifiers (two lenses, contract and engine, over six areas of a Swift SQLite library). Two findings belong in one cluster when fixing one root cause would fix both, even if they were found through different APIs or lenses. Do not merge findings that merely touch the same file or API but would need separate fixes.

Return clusters that use every index from 0 to ${items.length - 1} exactly once. For each cluster give a one-line title that states the defect, the severity (the highest its members justify; lower it if a member overstated it: critical = data loss, injection or a crash on ordinary input; high = wrong SQL or results on ordinary input or a broken central promise; medium = an edge case of real use or a wrong doc example; low = cosmetic), and a one-sentence reason for the grouping.
${earlier}
Findings:
${JSON.stringify(compact, null, 1)}`
}

function provePrompt(c) {
  return `You turn one audit finding into a proof: an XCTest in the upstream style that fails today because of the defect and would pass once it is fixed.

${FACTS}

${RULES}
- Exception: you also write your final proof file(s) to ${PROOFS}/ (create the directory if needed).

## Finding ${c.id}: ${c.title}
Severity claimed: ${c.severity}. Found by the ${c.lenses.join(' and ')} lens${c.lenses.length > 1 ? 'es independently' : ''}.
Reports (JSON):
${JSON.stringify(c.members.map(m => ({ lens: m.lens, area: m.area, title: m.title, kind: m.kind, locations: m.locations, expected: m.expected, actual: m.actual, evidence: cut(m.evidence, 4000), repro: cut(m.repro, 3000), candidate_test: cut(m.candidate_test, 5000), pre_existing_upstream: m.pre_existing_upstream })), null, 1)}

## Steps
1. Reproduce the defect in your worktree first. If it does not reproduce, or the expected behaviour in the reports is wrong (check SQLite's documentation and sqlite3 :memory:, the plan, upstream behaviour), stop and return verdict "not-reproduced" with your evidence in notes and refined_actual.
2. Write the proof at Tests/SQLiteTests/Verification/${c.id}Tests.swift: final class ${c.id}Tests, a subclass of SQLiteTestCase (or XCTestCase when no database is needed), with methods named test_${c.id}_<behaviour>. Each assertion states the correct behaviour, and its message starts with "${c.id}:" and shows what happened. Keep every helper private inside the class and declare nothing at top level. Use the smallest test that shows the defect: one to three test methods.
   - Assert observable behaviour: the SQL prepares and runs, the rows or values returned, the error thrown. Pin an exact SQL string only when the exact text is itself the promise (the plan's expected SQL, a documentation example), and say so in a comment.
   - A crash (fatalError, precondition, trap) kills the test process. For a crash, copy ${REPO}/Tests/SQLiteTests/Verification/ChildProcessProof.swift (read it) unchanged into the same folder of your worktree, put the crashing code in a method that begins with: try XCTSkipUnless(ChildProcessProof.isChild), and have the proof method call: ChildProcessProof.assertNoCrash("${c.id}Tests", "<crashing method name>").
   - If the defect exists only under a trait or SQLite version, write the test so it fails in that configuration and say so in configuration; prefer a test that fails in the default configuration (swift test, system SQLite 3.54.0) whenever the defect shows there.
   - Build, tooling and documentation findings (project file, Makefile, lint, podspec, docs): an XCTest can read repository files relative to #filePath, or run a short Process under #if os(macOS). Only if no XCTest can show it, write Tests/Verification/${c.id}.sh instead (bash, exits non-zero today, prints why) and set test_command accordingly.
3. Run the proof (swift test --filter ${c.id}Tests, with the trait if needed) and keep the verbatim failure lines.
4. Check the proof fails for the stated reason: make the smallest fix you can in Sources/ (or the tooling file), rerun, expect a pass, then revert the fix with git checkout. Put the fix in fix_diff. If a fix would take more than about 15 minutes, skip it and set fix_check to not-attempted.
5. With the proof in place run swift build --build-tests, to be sure it compiles next to every other test file.
6. Copy the final proof file(s) to ${PROOFS}/ (${c.id}Tests.swift, or ${c.id}.sh), then delete them from your worktree and revert everything so git status --porcelain prints nothing.

Return the structured output; test_file_content is the exact content of the proof file.`
}

function skepticPrompt(c, p) {
  return `You are a skeptical reviewer. Another agent claims a defect in this repository and wrote a test that fails today. Try to refute the claim; uphold it only if it survives.

${FACTS}

${RULES}
- Exception: if you correct the proof, you overwrite ${PROOFS}/${basename(p.test_file_path) || c.id + 'Tests.swift'} with your corrected version.

## Claimed finding ${c.id}: ${p.refined_title || c.title}
Expected (per the claim): ${p.refined_expected}
Actual (per the claim): ${p.refined_actual}
Configuration: ${p.configuration}
Original reports: ${JSON.stringify(c.members.map(m => ({ lens: m.lens, expected: cut(m.expected, 1200), actual: cut(m.actual, 1200), locations: m.locations })), null, 1)}

Proof (${p.test_file_path}):
------
${p.test_file_content}
------
Failure output reported by the prover:
${cut(p.failure_output, 3000)}
Fix the prover used to check the test (${p.fix_check}):
${cut(p.fix_diff, 3000)}

## Answer these
1. Is the expected behaviour actually correct? Check SQLite's documentation and sqlite3 :memory:, the plan (${PLAN}), and upstream behaviour at fa0763a (git show fa0763a:<path>).
2. Does the test fail for the stated reason, and would every correct implementation pass it? A test that pins incidental formatting (parentheses, quoting style, whitespace) where other SQL would be equally correct is too strict, unless that exact text is the documented promise.
3. Is the behaviour intended, or documented as a limitation (doc comments, Documentation/Index.md, the plan)?
4. Is it reachable through public API in realistic use? Is the severity right (critical = data loss, injection or a crash on ordinary input; high = wrong SQL or results on ordinary input or a broken central promise; medium = an edge case of real use or a wrong doc example; low = cosmetic)?
Run the proof yourself: write it into Tests/SQLiteTests/Verification/ in your worktree (with ChildProcessProof.swift from ${REPO}/Tests/SQLiteTests/Verification/ if it uses it) and run its command.
If the test is wrong or too strict but a real defect remains, write a corrected proof, run it (it must fail today, for the stated reason), copy it to ${PROOFS}/ as described, return verdict upheld-with-changes and its full content in corrected_test_file_content.
Return refuted if the claim rests on a wrong reading of SQLite or of the promise, if the behaviour is intended and documented, or if the test cannot fail for the stated reason.
Before finishing, revert your worktree so git status --porcelain prints nothing.`
}

function integratePrompt(upheld, rejected, dupes, notes) {
  return `You integrate the proofs of a two-lens audit into the main checkout and write the audit report.
Your working directory is the main checkout ${REPO}. You may create or edit only files in Tests/SQLiteTests/Verification/, Tests/Verification/ and ${REPORT}. Do not commit, push, or change git state.

${FACTS}

## Method that produced the findings (describe it in the report)
Two independent lenses. Contract lens: does the code keep the promises in the plan, the README fork note, the CHANGELOG, Documentation/Index.md and the doc comments. Engine lens: is the behaviour right with SQLite itself as the oracle (adversarial inputs on a real connection, differential comparison with upstream fa0763a, the CI build matrix). Six areas per lens (schema G1+G8, triggers G2, window G3, CASE G4, row values/printf/connection state G5-G7, tooling G9), each finder alone in its own git worktree, then a completeness pass per lens aimed at cross-area interactions. Findings sharing a root cause were merged. Each merged finding was reproduced by a separate agent that wrote a now-failing XCTest and checked it against a minimal fix, then challenged by a skeptic that tried to refute it and re-ran the proof.

## Steps
1. Copy each upheld proof from ${PROOFS}/ into the checkout: <ID>Tests.swift into Tests/SQLiteTests/Verification/, <ID>.sh into Tests/Verification/. If a manifest entry carries file_content_if_not_copied, write that content instead. ChildProcessProof.swift is already in Tests/SQLiteTests/Verification/; leave it unchanged. Do not copy proofs of rejected findings, and delete any stray file in ${PROOFS} you do not use from consideration (do not copy it).
2. swift build --build-tests. If the proofs fail to compile together, fix only the compile problem (a name clash, a missing import); never change what a test asserts.
3. For each upheld finding run its test_command and keep the first failure lines verbatim. It must fail. If it passes, delete its file and list it in the report under "Not reproduced at integration".
4. Run the full suite once (swift test 2>&1 | tail -n 40, plus grep for lines containing "error: -[" ). Record the final "Executed ..." line and the failing test names. Confirm every failing test belongs to a proof class (F<NN>Tests) and that no other test fails. Expected: the 809 baseline tests, with 5 skipped, plus the proofs; child methods of crash proofs show as skipped.
5. Write ${REPORT} in GitHub-flavoured Markdown:
   - Title "Verification report: ZTronSQLiteSwift", then date 2026-11-22, commit d5b4f3c, scope (the fork's changes fa0763a..d5b4f3c), environment (Swift 6.4, Xcode 27.0, macOS 27 arm64, system SQLite 3.54.0, embedded CSQLite 3.53.4) and the method above in a short paragraph.
   - A summary table: ID, severity, title, lens(es), area, proof file (a relative link), status. In ID order.
   - "Running the proofs": all proofs with swift test --filter 'F[0-9]+Tests'; one with swift test --filter F07Tests (example); any proof that needs a trait or a script, with its command; and the full-suite numbers from step 4.
   - One section per upheld finding, in ID order, headed "F07: <title>": a line with severity, lens(es) (say "found independently by both lenses" when both found it), area and kind; Location(s) as Markdown links relative to the repository root, e.g. [Sources/SQLite/Typed/Trigger.swift:540](Sources/SQLite/Typed/Trigger.swift#L540); Expected (with its source); Actual; Evidence (verbatim output in fenced blocks: the original experiment, then the proof's failure lines from step 3); How to reproduce (numbered steps with a minimal Swift snippet and the exact command); Proof (file link, what it asserts); Suggested fix (one short paragraph based on the fix the prover tried, and whether the proof passed with it); Review (the skeptic's verdict and its reason in one or two sentences). Mark findings that also exist upstream at fa0763a.
   - "Considered and rejected": each rejected finding in one or two lines with the reason.
   - "Coverage": per lens and area, what was checked and found correct, and what was not run, condensed from the notes below.
   Write plainly and precisely. Every output in the report must come from a command you or an earlier agent actually ran; do not invent results.

## Upheld findings (manifest)
${JSON.stringify(upheld, null, 1)}

## Rejected findings
${JSON.stringify(rejected, null, 1)}

## Gap-pass findings that duplicated an existing finding (independent re-discovery)
${JSON.stringify(dupes, null, 1)}

## Coverage notes from the finders
${notes.map(n => '- [' + n.lens + '/' + n.area + '] ' + cut(n.coverage_notes, 2500)).join('\n')}

Return the structured output.`
}

async function dedup(items, existing, label) {
  if (!items.length) return []
  const res = await agent(dedupPrompt(items, existing), { label, phase: 'Dedup', schema: CLUSTERS_SCHEMA })
  const seen = new Set()
  const raw = []
  for (const c of (res && res.clusters) || []) {
    const members = (c.members || []).filter(i => Number.isInteger(i) && i >= 0 && i < items.length && !seen.has(i))
    if (!members.length) continue
    members.forEach(i => seen.add(i))
    raw.push({ title: c.title, severity: c.severity, duplicate_of: (c.duplicate_of || '').trim() || null, members })
  }
  items.forEach((f, i) => {
    if (!seen.has(i)) raw.push({ title: f.title, severity: f.severity, duplicate_of: null, members: [i] })
  })
  return raw.map(c => {
    const ms = c.members.map(i => items[i])
    return {
      title: c.title,
      severity: c.severity,
      duplicate_of: c.duplicate_of,
      lenses: [...new Set(ms.map(m => m.lens))],
      areas: [...new Set(ms.map(m => m.area))],
      locations: [...new Set(ms.flatMap(m => m.locations || []))],
      members: ms,
    }
  })
}

function assignIds(clusters, start) {
  const sorted = [...clusters].sort((a, b) =>
    ((SEV[a.severity] ?? 9) - (SEV[b.severity] ?? 9)) ||
    (AREA_ORDER.indexOf(a.areas[0]) - AREA_ORDER.indexOf(b.areas[0])) ||
    String(a.title).localeCompare(String(b.title)))
  return sorted.map((c, i) => ({ ...c, id: 'F' + String(start + i).padStart(2, '0') }))
}

const prove = c =>
  agent(provePrompt(c), { label: 'prove:' + c.id, phase: 'Prove', schema: PROOF_SCHEMA, isolation: 'worktree' })
    .then(p => p || agent(provePrompt(c), { label: 'prove-retry:' + c.id, phase: 'Prove', schema: PROOF_SCHEMA, isolation: 'worktree' }))
    .then(p => ({ cluster: c, proof: p }))

const challenge = r => {
  if (!r || !r.proof || r.proof.verdict !== 'reproduced') return { ...r, review: null }
  return agent(skepticPrompt(r.cluster, r.proof), { label: 'challenge:' + r.cluster.id, phase: 'Challenge', schema: REVIEW_SCHEMA, isolation: 'worktree' })
    .then(v => ({ ...r, review: v }))
}

// ---------- Find ----------
phase('Find')
const jobs = []
for (const area of AREAS) for (const lens of [LENSES[1], LENSES[0]]) jobs.push({ lens, area })
const finderResults = await parallel(jobs.map(({ lens, area }) => () => {
  const opts = { label: 'find:' + lens.key + ':' + area.key, phase: 'Find', schema: FINDINGS_SCHEMA, isolation: 'worktree' }
  return agent(finderPrompt(lens, area), opts)
    .then(r => r || agent(finderPrompt(lens, area), { ...opts, label: opts.label + ':retry' }))
    .then(r => r && { lens: lens.key, area: area.key, ...r })
}))
const items1 = []
const notes = []
finderResults.forEach((r, i) => {
  if (!r) { log('finder ' + jobs[i].lens.key + '/' + jobs[i].area.key + ' returned nothing; that slice is uncovered'); return }
  notes.push({ lens: r.lens, area: r.area, coverage_notes: r.coverage_notes })
  for (const f of r.findings || []) items1.push({ ...f, lens: r.lens, area: r.area, round: 'main' })
})
log(items1.length + ' raw findings from ' + finderResults.filter(Boolean).length + '/' + jobs.length + ' finders')

// ---------- Dedup ----------
phase('Dedup')
const clusters1 = assignIds(await dedup(items1, [], 'dedup:main'), 1)
log(clusters1.length + ' distinct findings after merging; ' + clusters1.filter(c => c.lenses.length > 1).length + ' found by both lenses')

// ---------- Prove + Challenge (round 1) alongside the gap passes ----------
const [round1, gapRaw] = await parallel([
  () => pipeline(clusters1, prove, challenge),
  () => parallel(LENSES.map(lens => () =>
    agent(gapPrompt(lens, clusters1, notes), { label: 'gaps:' + lens.key, phase: 'Gaps', schema: FINDINGS_SCHEMA, isolation: 'worktree' })
      .then(r => r && { lens: lens.key, ...r }))),
])

const items2 = []
for (const r of (gapRaw || []).filter(Boolean)) {
  notes.push({ lens: r.lens, area: 'gap pass', coverage_notes: r.coverage_notes })
  for (const f of r.findings || []) items2.push({ ...f, lens: r.lens, area: f.area || 'cross-area', round: 'gap' })
}
log(items2.length + ' raw findings from the gap passes')
const merged2 = await dedup(items2, clusters1, 'dedup:gaps')
const dupes = merged2.filter(c => c.duplicate_of).map(c => ({ gap_finding: c.title, lens: c.lenses.join('+'), duplicate_of: c.duplicate_of }))
const clusters2 = assignIds(merged2.filter(c => !c.duplicate_of), clusters1.length + 1)
log(clusters2.length + ' new findings from the gap passes; ' + dupes.length + ' re-found existing ones')
const round2 = clusters2.length ? await pipeline(clusters2, prove, challenge) : []

// ---------- Classify ----------
const all = [...(round1 || []), ...round2].filter(Boolean)
const isUpheld = r => r.proof && r.proof.verdict === 'reproduced' && !(r.review && r.review.verdict === 'refuted')
const upheld = all.filter(isUpheld)
const rejected = all.filter(r => !isUpheld(r))
log(upheld.length + ' upheld, ' + rejected.length + ' rejected')

const manifestEntry = r => {
  const p = r.proof
  const v = r.review
  const c = r.cluster
  const corrected = v && v.corrected_test_file_content && v.corrected_test_file_content.trim()
  const notCopied = corrected ? !v.corrected_copied_to_proofs_dir : !p.copied_to_proofs_dir
  return {
    id: c.id,
    title: p.refined_title || c.title,
    severity: (v && v.severity) || p.severity || c.severity,
    lenses: c.lenses,
    found_by_both_lenses: c.lenses.includes('contract') && c.lenses.includes('engine'),
    round: c.members.some(m => m.round === 'gap') ? 'gap pass' : 'main',
    areas: c.areas,
    kinds: [...new Set(c.members.map(m => m.kind))],
    locations: c.locations,
    expected: p.refined_expected,
    actual: p.refined_actual,
    pre_existing_upstream: c.members.some(m => m.pre_existing_upstream),
    original_evidence: c.members.map(m => ({ lens: m.lens, evidence: cut(m.evidence, 2500), repro: cut(m.repro, 2000) })),
    proof_file: p.test_file_path,
    proof_in_proofs_dir: PROOFS + '/' + basename(p.test_file_path),
    file_content_if_not_copied: notCopied ? (corrected ? v.corrected_test_file_content : p.test_file_content) : '',
    test_command: p.test_command,
    configuration: p.configuration,
    prover_failure_output: cut(p.failure_output, 2500),
    fix_check: p.fix_check,
    fix_diff: cut(p.fix_diff, 3000),
    prover_notes: cut(p.notes, 1000),
    review_verdict: v ? v.verdict : 'not reviewed (the reviewing agent failed)',
    review_rationale: v ? cut(v.rationale, 1500) : '',
    review_corrected_the_test: !!corrected,
  }
}
const rejectedEntry = r => ({
  id: r.cluster.id,
  title: r.cluster.title,
  lenses: r.cluster.lenses,
  areas: r.cluster.areas,
  outcome: !r.proof ? 'the proving agent returned nothing' : (r.proof.verdict !== 'reproduced' ? 'not reproduced by the prover (' + r.proof.verdict + ')' : 'refuted by the skeptic'),
  reason: !r.proof ? '' : (r.proof.verdict !== 'reproduced' ? cut(r.proof.notes + ' | ' + r.proof.refined_actual, 1200) : cut(r.review && r.review.rationale, 1200)),
})

// ---------- Integrate ----------
phase('Integrate')
const upheldManifest = upheld.map(manifestEntry)
const rejectedManifest = rejected.map(rejectedEntry)
const integration = await agent(integratePrompt(upheldManifest, rejectedManifest, dupes, notes), { label: 'integrate+report', phase: 'Integrate', schema: INTEGRATE_SCHEMA })

return {
  counts: {
    finders_ok: finderResults.filter(Boolean).length,
    raw_main: items1.length,
    clusters_main: clusters1.length,
    found_by_both_lenses: clusters1.filter(c => c.lenses.length > 1).length,
    raw_gaps: items2.length,
    clusters_gaps: clusters2.length,
    gap_duplicates: dupes.length,
    upheld: upheld.length,
    rejected: rejected.length,
  },
  upheld: upheldManifest.map(m => ({ id: m.id, severity: m.severity, title: m.title, lenses: m.lenses, areas: m.areas, review: m.review_verdict, fix_check: m.fix_check, command: m.test_command, configuration: m.configuration })),
  rejected: rejectedManifest.map(m => ({ id: m.id, title: m.title, outcome: m.outcome, reason: cut(m.reason, 300) })),
  integration,
}
