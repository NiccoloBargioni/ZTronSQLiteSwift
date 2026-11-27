# Handoff: two-lens verification audit (cut off by usage limit)

## What the user asked (session bd6039f7, "Independent verification audit", 2026-11-22)
> Run two lenses of independent verification against this repo. Report .md, evidence, how to
> reproduce, write a now failing test as proof for each finding

It ran as workflow `wf_f107ba32-7cd` (74 agents, ~3.6 h). Phases: Find → Dedup → Prove → Challenge →
Gaps → Integrate. Everything up to Challenge finished; then the weekly limit hit.

## State
| Step | Status |
|---|---|
| Find (contract + engine lens × 6 areas), Dedup, Gaps | done: 46 raw → 26 clusters, +3 from gaps (F27–F29) |
| Prove F01–F27 | done, all "reproduced", each checked against a minimal fix (`passes-with-fix`) |
| Challenge F01–F26 | done: F20, F23 rejected; 7 upheld-with-changes (corrected proofs) |
| Challenge F27 | **not run** (usage limit) |
| Prove F28, F29 | **not finished** — partial drafts salvaged in `partial/` |
| Integrate + write `VERIFICATION_REPORT.md` | **not run** — `integration: null` |

The workflow's proofs folder lived in a cleared /tmp and is gone. It was rebuilt here from the
agents' structured outputs (skeptic's corrected file used where one exists).

## Files in this folder
- `proofs/F01Tests.swift … F27Tests.swift` — 25 upheld proofs, ready to copy into
  `Tests/SQLiteTests/Verification/` (F20, F23 excluded as rejected). F02, F03, F04, F06, F11, F14 use
  `ChildProcessProof.swift`, which is already in the main checkout at
  `Tests/SQLiteTests/Verification/ChildProcessProof.swift` (untracked; keep unchanged).
- `partial/F28Tests.swift` — draft proof: `raiseWhen` returns `some TriggerStatement`, which needs
  tvOS 13, but Package.swift/podspec/xcodeproj declare tvOS 12. Typechecks with
  `xcrun --sdk appletvos swiftc -target arm64-apple-tvos12.0`. Unverified.
- `partial/F29Tests.swift`, `partial/ZZF29Probe.swift` (scratch), `partial/F29-fix-attempt.diff`
  (doc-only fix on `over(_:)` in WindowFunctions.swift) — F29: aggregates made with
  `createAggregation` can't be used under `OVER`. Unverified.
- `workflow-result.json` — final result: counts, the upheld manifest (id, severity, title, lenses,
  areas, review verdict, test command, configuration) and the rejected list with reasons.
- `agent_outputs.json` — every agent's structured output keyed by label (`find:<lens>:<area>`,
  `dedup:*`, `gaps:*`, `prove:Fxx`, `challenge:Fxx`). Prove entries hold expected/actual,
  failure_output, fix_diff, notes; challenge entries hold rationale and rerun_output; finders hold
  coverage notes. This is the raw material for the report's Evidence, Suggested fix, Review and
  Coverage sections.
- `workflow-script.js` — the original script. `integratePrompt()` (line ~469) is the exact spec for
  the remaining work and the report format.

Context the script relied on: plan at `/Users/admin/Documents/ZTronDataModel/SQLITE_SWIFT_FORK_PLAN.md`;
upstream base `fa0763a`, audited HEAD `d5b4f3c` (still HEAD of main); Swift 6.4, Xcode 27.0, system
SQLite 3.54.0, embedded CSQLite 3.53.4; baseline suite 809 tests, 5 skipped.

## Remaining work (for the next chat)
1. Challenge F27 (lag/lead(spec) default offset 0 returns the current row): skeptic re-runs
   `proofs/F27Tests.swift`, confirms against sqlite.org window-function docs.
2. Finish F28 and F29: run the drafts, confirm they fail for the stated reason and pass with the
   minimal fix, then challenge them. Decide to keep or reject each.
3. Integrate (per `integratePrompt` steps 1–4): copy proofs into `Tests/SQLiteTests/Verification/`,
   `swift build --build-tests`, run each `swift test --filter FxxTests` and keep the first failure
   lines, then the full suite once; only F<NN>Tests may fail. Register the new files in
   SQLite.xcodeproj only if the user wants (earlier commits did that for new tests).
4. Write `VERIFICATION_REPORT.md` at the repo root in the format `integratePrompt` step 5 gives
   (summary table, running the proofs, one section per finding, rejected, coverage).
5. Clean up: the leftover worktrees `.claude/worktrees/wf_f107ba32-7cd-69` and `-70` (branches
   `worktree-wf_f107ba32-7cd-69/-70`, no commits, only the F28/F29 drafts already copied here) can be
   removed with `git worktree remove --force` + `git branch -D` once the user agrees.
6. Nothing is committed; ask before committing.

## Prompt to paste into the next chat
> Continue the verification audit from `.claude/audit-recovery/HANDOFF.md`: finish F27–F29, integrate
> the proofs, run them, and write VERIFICATION_REPORT.md.
