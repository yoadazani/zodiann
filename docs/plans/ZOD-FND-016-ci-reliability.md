# ZOD-FND-016 CI Reliability Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, sequentially in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the known ways `Full suite` fails without a failing test: two races in the Dart test tooling and the SQLite download.

**Architecture:** `melos run test` gains a first step that compiles the shared Dart test runner before any package's tests start, so no concurrent process publishes it; `test:dart` runs `ephemeris_astronomy` after the other pure-Dart packages, so the two packages with build hooks never run at once. The `Full suite` job restores the folder where the `sqlite3` build hook keeps its downloaded library; the hook still checks the file's hash. Two existing guards pin both.

**Tech Stack:** Melos 8.10.1, Dart 3.14.0 / Flutter 3.50.0 (`.fvmrc`), `package:test`, GitHub Actions, `actions/cache`.

**Spec:** [the investigation record](../decisions/ZOD-FND-016-ci-reliability.md), [the task file](../development/foundations-architecture/ZOD-FND-016-make-the-ci-checks-reliable.md), `assets/zodiann-specification.md` ("Automated tests in the pipeline", NFR-R3), [`docs/ci.md`](../ci.md).

## Global Constraints

- Criteria, from the task file: (1) `melos run test` compiles the test runner once before any `dart test` runs, nothing replaces it while the tests run, and the two packages with build hooks never run at the same time; (2) a CI run that restores the cache uses the cached SQLite library without downloading it, and a cached file that fails the hash check is not used; (3) a guard fails if the preparation step is removed or moved, if the two packages with build hooks would run together again, or if the cache step is removed or moved after the tests, and the new action is pinned to a commit; (4) causes, decisions and remaining risks are recorded.
- No change under any `lib/`, `hook/`, `native/` or `assets/`; no test, tolerance or check is removed or weakened. The `Full suite` budget stays 240 s and is never raised, and no test, tolerance or check is removed, skipped or weakened to save time (D6). The ruleset is not touched.
- The one new action is `actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9` (v6.1.0, released 2026-06-26). No new pub dependency.
- SDK commands call the pinned SDK by path: in Git Bash from the repository root, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"; export MELOS_SDK_PATH="$HOME/fvm/versions/3.50.0"`; never call `fvm.bat` in that shell (its launcher can report success for a failing run).
- Experiments run in a **new** folder directly under the session scratchpad, filled with `git archive HEAD | tar -x`. In a folder that runs `test:dart`, after `flutter pub get --offline` and from that folder, run `mv apps/astro_mobile/ios/Flutter/ephemeral apps/astro_mobile/ios/Flutter/.ephemeral`: under the scratchpad that generated, untracked folder passes Windows' 260-character limit whatever the folder name, so `native_lock_guard_test.dart` fails; the guard skips names that start with a dot. Remove nothing through a shell variable or a command substitution; leave scratch folders in place.
- Run `test/architecture` with `dart test`. One local test run at a time, except where a step runs the project's own concurrent test script.
- Mutations are restored before each commit and listed in its body. Commit messages are `<type>(ZOD-FND-016): <summary>` plus the session's attribution trailers; staging is by explicit path.
- The repository is public: no device identifiers or user-profile paths. Scan before every push; push by branch name only.
- The SQLite hash check stays mandatory, on every cache hit too (D7): nothing in this task restores, copies, writes or trusts a library without the `sqlite3` build hook checking its SHA-256.
- A CI check that fails without a failing test stops the work for the owner: no rerun beyond the one of Task 3 Step 3 without approval. A `Full suite` timed step over the gate of D6 stops the work for the owner, with alternatives (D6). Never merge the pull request.
- A local run **of the unchanged code** whose only unexpected failure is one of the two races is recorded and run once more; a second occurrence stops the work. With the changes in place, either race stops the work: the fix has failed.

## Decisions

| ID | Decision |
|---|---|
| D1 | A Melos script `test:prepare`, `dart test --version`, is the first step of the `test` script. It is inside the timed `full-suite` step, so the 240 s measurement stays comparable, and it covers local runs. |
| D2 | The `full` job caches `.dart_tool/hooks_runner/shared/sqlite3` with key `sqlite3-${{ runner.os }}-${{ hashFiles('pubspec.lock') }}` and `restore-keys: sqlite3-${{ runner.os }}-`. An older cache is harmless: a new library version has its own `download-<hash>` folder, and a file whose hash differs is downloaded again; restored old folders are saved again with the next key. |
| D3 | `Core` is unchanged: it runs on Linux, where the runner is published in one atomic rename. `Lint` runs no tests. |
| D4 | The `native_assets.yaml` race is removed: the `test:dart` script runs `dart run melos exec --dir-exists=test --no-flutter --ignore=ephemeris_astronomy "dart test" && dart run melos exec --scope=ephemeris_astronomy "dart test"`. One script keeps `test:dart` meaning every pure-Dart package. Nothing is reported to the Dart project. |
| D5 | The branch is pushed and a draft pull request into `main` opened after Task 2, to show the cache on the runner. The cache evidence needs one rerun of the `Full suite` job. |
| D6 | **The time limit.** The 240 s budget is not raised, and no test is weakened. D4 adds time (section "The cost of D4"), so Task 3 is a gate: if the timed step of any `Full suite` run of this task, evidence run or not, passes **230 s** (a plan margin of 10 s under the 240 s budget), the work stops at once, nothing further is run or pushed, and the logs, the per-phase times and the alternatives of section "Alternatives held ready" go to the owner to choose. Nothing is merged on a run over the gate. |
| D7 | **The SQLite hash check is mandatory.** The cache is only storage for the folder the hook already uses: the hook, unchanged, hashes whatever file it finds there against the SHA-256 shipped in the package, on a hit as on a miss, and downloads again on a difference. No step, flag or environment variable of this task turns that check off or hands the hook a file it did not check. Task 2 proves a bad copy is rejected, and Task 3 compares the restored file's hash with the shipped one. |

## Measured while planning

| Check | Result |
|---|---|
| `dart test --version` as a Melos script (Melos treats `--version` specially in `melos exec`) | Runs, prints `1.32.0`, creates the runner |
| Real `melos run test:dart` from a clean state | Runner published 5 times, seen missing twice; 55 s |
| The same after the preparation step, twice | Never replaced; `package_config.json` unchanged; 37 and 44 s |
| SQLite: download blocked, no cache / cached / changed cached file | Fails / 19 tests pass / fails |
| The `native_assets.yaml` race after root preparation, file absent | 2 of 12 real `test:dart` runs (record section 3) |
| Pure-Dart phase from a cold state, scratch folder, 3 trials each (section "The cost of D4") | Now 53.2, 47.8, 49.8 s; D4 60.3, 60.2, 58.5 s |
| A `&&` Melos script: first part fails / second part fails | Exit 1 and the second part not run / exit 1 |
| `Full suite` timed step, last four passing runs | 174.3, 211.2, 208.8, 210.8 s |
| `Full suite` timed step, two runs that failed from a download | 232.0 and 252.1 s |

## The cost of D4

Measured on the development computer (Windows, scratch copy of `HEAD`, the CI start state: no compiled runner, no built hooks, no shared yaml), the pure-Dart phase only (`melos exec` of every package but the Flutter ones), 3 cold trials each, every trial exiting 0 with both `melos exec` runs in the log where the variant has two:

| Arrangement | Trials (s) | Mean |
|---|---|---|
| Now: every package at once | 53.2, 47.8, 49.8 | 50.3 |
| The runner compiled first, every package at once | 48.2, 46.9, 48.3 | 47.8 |
| **D4**: the runner compiled first, every package but `ephemeris_astronomy`, then that one | 60.3, 60.2, 58.5 | 59.7 |
| Both hook packages prepared one at a time, then D4 | 58.2, 59.8, 59.1 | 59.0 |
| The runner compiled inside `ephemeris_swiss` only, every package at once | 53.1, 52.8, 53.3 | 53.1 |

- D4 costs **about 9 s** against now and 12 s against the runner-first variant. `ephemeris_astronomy` ran alone for 7 to 10 s (its build hook included); sharing the runner it spans 28 to 30 s. Preparing both hooks first saves nothing: the hook build moves, the total does not.
- On the CI runner `ephemeris_astronomy` took 32 to 52 s while sharing (a factor of 1.1 to 1.8 over the local 28 to 30 s). Applied to its 7 to 10 s alone that gives **8 to 18 s**, and with the second Melos start about **10 to 20 s** added to the timed step. The earlier estimate of 20 to 40 s took the shared span for the alone span and is withdrawn.
- On the last three passing runs (208.8 to 211.2 s) the projection is **219 to 231 s**: under 240 s, with 9 to 21 s of margin. That window is narrow: the passing runs of 222.4 s (46666780544, attempt 2) and 234.7 s, and the earlier ones of 195.6, 195.3, 178.9, 200.7 and 146.3 s, are not in it. The run of 222.4 s plus 10 to 20 s is 232 to 242 s, and the top of the window (231 s) is already over the 230 s gate. A run under 230 s is therefore not assured. The cache restore runs before the timed step, and a cache hit removes the download inside it, which only helps; neither is measured. Two earlier runs took 232.0 and 252.1 s (both on download failures): a runner that slow would pass 240 s with D4.
- **Conclusion:** D4 is likely under 240 s on a typical runner, but the margin is thin, the slow tail is real, and against the 230 s gate the odds on a slower typical run are about even. It is a projection from local numbers, not a measurement of the runner; Task 3 measures it and D6 is the gate.

## Alternatives held ready (D6)

Presented to the owner if the gate stops the work. None weakens a test or raises the timeout.

| | Alternative | Cost and risk |
|---|---|---|
| A | Compile the runner inside `ephemeris_swiss` only, and run every package at once | 52.8 to 53.3 s locally (3 s over now); CI not measured. It does not remove the `native_assets.yaml` race by construction: 0 of 12 runs hit it with the shared file present, and the cold CI state (file absent, hooks unbuilt) was run 3 times for timing only, all exit 0, not tested for the race. |
| B | Run `ephemeris_astronomy` at the same time as the Flutter phase | Not measured; expected to save its alone time. Both phases build hooks into the same `.dart_tool` and the root `native_assets.yaml`, so it may only move the race. Needs its own measurement first. |
| C | Keep the compiled hook outputs between CI runs too (`.dart_tool/hooks_runner/**/build`) | Not measured on the runner; the two hook builds took 12 to 16 s locally. A new cache of compiled code needs its own review of the hook's input check. |
| D | Split `Full suite` into two Windows jobs (pure Dart, Flutter) | Not measured; each is expected to be well under 240 s (a recorded slow run had a Flutter phase of about 177 s). Needs a new required check in the ruleset: the owner's decision. |

## Review Focus

1. The preparation step fails: `melos run test` exits non-zero and runs no tests (Task 1 Step 6).
2. A changed cached library: the hook rejects it and downloads (Task 2 Step 5).
3. Something rewrites `package_config.json` during the tests, making the runner stale: it would be replaced again (Task 1 Step 5 watches for it).
4. The cache step is moved after the tests, or its path changes: a guard fails (Task 2).
5. A developer runs `dart test` in two shells on a clean Windows checkout: the races remain there; the convention is recorded (Task 4).
6. A failing test in either half of `test:dart` fails `melos run test` (Task 1 Step 6).
7. The time gate (D6): its threshold, that Task 3 cannot continue past it, and that nothing in the plan raises the budget or weakens a test.
8. The hash check on cache hits (D7): that no step bypasses the hook, and that Task 2 and Task 3 show the bad copy rejected and the restored file's hash.

---

### Task 1: Compile the runner first, and keep the hook packages apart

**Files:**
- Modify: `test/architecture/gate_1_checker_test.dart` (fixture `_pubspec` and the narrowed cases), `test/architecture/gate_1.dart` (`_testScripts`), `pubspec.yaml` (Melos `scripts`), `docs/ci.md` (section 1, the local reproduction block of section 2, section 9's guard sentence)

**Interfaces:**
- Produces: Melos script `test:prepare` with `run: dart test --version`; script `test:dart` with the `run` of D4; `test` steps exactly `[test:prepare, test:dart, test:flutter]`. `_testScripts` gains `'test:prepare': 'dart test --version'` as its **first** entry and takes the new `test:dart` string: `pipelineProblems` already compares the step list to the map's keys in order, and each script's `run` and keys.

- [ ] **Step 1: Write the failing test.** In the checker's `_pubspec` fixture add `test:prepare` to the scripts and the `test` steps, and give `test:dart` the D4 string. Narrowed cases, each expecting exactly one problem: the `- test:prepare` step removed; the step moved after `- test:dart`; its command changed to `dart test --help`; `--ignore=ephemeris_astronomy ` removed from `test:dart`; the `&& …` half removed from `test:dart`. Keep the existing `-x slow` case, applied to one `"dart test"`.
- [ ] **Step 2: Run** `dart test test/architecture/gate_1_checker_test.dart`. Expected: `'the checker sees a narrowed pipeline'` fails.
- [ ] **Step 3: Change `_testScripts`.** Run `gate_1_checker_test.dart` and `gate_1_guard_test.dart`. Expected: the checker passes; `'the pipeline runs the whole suite'` fails with three problems: the test script, `test:prepare` and `test:dart`.
- [ ] **Step 4: Change `pubspec.yaml`** (both scripts, each description naming this task and why; the step). Run `dart test test/architecture`. Expected: all pass.
- [ ] **Step 5: Show it on the real suite.** No commit before Step 8. Each trial is a new scratch folder filled with `git archive HEAD`; for the changed trials copy `pubspec.yaml`, `test/architecture/gate_1.dart` and `test/architecture/gate_1_checker_test.dart` from the checkout over it; the control uses the unchanged archive. In each: `flutter pub get --offline`, the `.ephemeral` rename of the global constraints, copy `packages/shared_ui/lib/l10n` from the checkout (a root resolve deletes it). Write this watcher in the scratchpad and run it on the folder's `.dart_tool/dartdev/bin/test/bin/test.dart.snapshot` while the scripts run: every 2 ms it reads `File.statSync` (the `modified` time, the `changed` time and the size), counts each new (`modified`, `changed`, size) value as one publication and each change from present to absent as one miss, until a stop file appears.
  - Control, `dart run melos run test:dart`: expect more than one publication.
  - Three changed trials, `dart run melos run test:prepare`, then, with the watcher started, `dart run melos run test:dart`: expect exactly 1 publication seen (the file as prepared), 0 misses, `package_config.json` unchanged, neither race message, both `melos exec` runs in the log with the script exiting 0, and `ephemeris_astronomy`'s output only after the other packages ended.
  - Record counts and times. In the control the evidence is the watcher, not the exit code. A changed trial counts only if the second `melos exec` ran, because a failed first part skips it. Any other test that fails only in a scratch folder is reported; its cause is removed in the scratch copy only, never in the checkout, and the trial is repeated in a new folder.
- [ ] **Step 6: Prove the failures show.** One at a time, restored after each by reversing the edit, never with `git checkout` (Step 4 is not committed yet; remove a temporary file by its literal path): remove `- test:prepare` from `pubspec.yaml` → the guard fails; set its command to `dart test --no-such-flag` → `dart run melos run test` exits non-zero before any package's tests; a temporary failing test `packages/astro_core/test/zz_fail_test.dart` → `dart run melos run test:dart` exits non-zero; the same in `packages/ephemeris_astronomy/test/` → exits non-zero.
- [ ] **Step 7: Update `docs/ci.md`** as listed under Files: what the two changes are for, one line each pointing to the record. In section 1, say in "It costs step time" that `ephemeris_astronomy` runs after the other pure-Dart packages, so its whole time is added (about 9 s locally, record section 3), and put the "`ephemeris_swiss` is still the last" sentence in the past tense, as true before this task.
- [ ] **Step 8:** `dart run melos run lint` and `dart run melos run test`; both exit 0, record the counts. Commit `fix(ZOD-FND-016): compile the test runner first and keep the hook packages apart`.

### Task 2: Keep the SQLite library between CI runs

**Files:**
- Modify: `test/architecture/ci_workflow_test.dart`, `.github/workflows/ci.yml` (job `full` only), `docs/ci.md` (section 1, with the action pin table and the sentence "downloads only the actions, the Flutter SDK and pub packages"; section 4), `docs/licensing/third-party-inventory.md` (the "SQLite binary" paragraph)

**Interfaces:**
- Produces, in job `full`, after `Resolve the workspace` and before `Full test suite`:
  - a step `Reuse the downloaded SQLite library` using the pinned action (`# v6.1.0`) with exactly the `path`, `key` and `restore-keys` of D2;
  - after `Show the timing`, a step `Show the reused files`, `if: always()`, running
    `ls -l --time-style=full-iso .dart_tool/dartdev/bin/test/bin/test.dart.snapshot .dart_tool/hooks_runner/shared/sqlite3/build/*/sqlite3.dll || true; sha256sum .dart_tool/hooks_runner/shared/sqlite3/build/*/sqlite3.dll || true`.

- [ ] **Step 1: Write the failing test** in the `lint and full jobs` group of `ci_workflow_test.dart`: `'full restores the SQLite library before the tests'`: exactly one step of `full` whose `uses` starts with `actions/cache@`; its `with` has exactly the keys `path` (`.dart_tool/hooks_runner/shared/sqlite3`), `key` and `restore-keys` (the literals of D2) and no other key; it has no `if`; no step of `full` has a `uses` starting `actions/cache/` (the restore and save variants); no step of `full` other than the cache step and the step named `Show the reused files` mentions `hooks_runner` in its `name`, `run`, `with` or `env`; the `run` of `Show the reused files` contains none of `cp`, `mv`, `rm`, `curl`, `wget`, `>`, `tee`, `unzip`, `tar`, `Invoke-`, `cache`; it comes after the step running `flutter pub get` and before the step running `melos run test`.
- [ ] **Step 2: Run** `dart test test/architecture/ci_workflow_test.dart`. Expected: the new test fails.
- [ ] **Step 3: Add the two steps** to `ci.yml`.
- [ ] **Step 4: Run** `dart test test/architecture`. Expected: all pass. Then, one at a time and restored: remove the cache step; move it after `Full test suite`; replace its SHA with `v6.1.0`; add a second key to its `with`; append `cp x .dart_tool/hooks_runner/shared/sqlite3/y` to another step of `full`; add `; cp x y` to the run of `Show the reused files` → each fails a named test.
- [ ] **Step 5: Repeat the hash check** in a new scratch folder, after `flutter pub get --offline` there, in `packages/shared_storage`, with `HTTPS_PROXY` and `HTTP_PROXY` set to `http://127.0.0.1:9` and `NO_PROXY=127.0.0.1,localhost,::1`, running `flutter test --no-pub test/storage_exception_test.dart`: with `.dart_tool/hooks_runner/shared/sqlite3` copied from the checkout, expect success; after appending a line to the copied `sqlite3.dll`, expect failure with `Original cause: SocketException`.
- [ ] **Step 6: Update the documents.** `docs/ci.md`: the cache (what, key, that the hook checks the hash, when it still downloads) and the pin table row `actions/cache | v6.1.0 | 55cc8345863c7cc4c66a329aec7e433d2d1c52a9`, the downloads sentence (the SQLite library and the cache restore), and in section 4 the new cache test with its three mutations. Inventory: CI keeps a copy of the same downloaded file; source and check unchanged.
- [ ] **Step 7:** `dart run melos run lint` and `dart test test/architecture`. Commit `build(ZOD-FND-016): keep the SQLite library between CI runs`.

### Task 3: Evidence on the runner

- [ ] **Step 1:** Scan `git log -p origin/main..HEAD`. `git push -u origin task/ZOD-FND-016-ci-reliability`; open a **draft** pull request into `main`.
- [ ] **Step 2: First run** (no cache yet). Expect all three checks to pass; in `Full suite`: the cache step reports no cache found, the post step reports it saved, `Show the reused files` lists both files, the listed runner time is earlier than the first package test line of `Full test suite` in the job log, and `ephemeris_astronomy` runs after the other pure-Dart packages. Record the timed step, the time from the start of `Full test suite` to the first line of `ephemeris_astronomy`'s tests, and the time `ephemeris_astronomy` ran alone, all from the job log. **Apply the gate of D6:** over 230 s stops the work here.
- [ ] **Step 3: Second run**, only after the Step 2 job succeeded and its post step reported the save (otherwise stop), with nothing pushed in between: `gh run rerun <run id> --job <Full suite job id>`, once. Expect: the cache restored; the listed `sqlite3.dll` time earlier than this job's start (the restored file, not a new download); the check passes. Record the timed step and the same two times; the hash field `sha256sum` prints (the first field of its output) for the restored `sqlite3.dll` equals the entry `sqlite3.x64.windows.dll` in `lib/src/hook/asset_hashes.dart` of the `sqlite3` version in `pubspec.lock` (3.9.1), read from the pub cache. The hash is taken after the tests, and a download after a failed check would match too: the `ls` time before the job's start is what shows the cached copy was used. **Apply the gate of D6** again.
- [ ] **Step 4:** Only if both runs passed the gate. Add both runs to the timing table of `docs/ci.md` section 1, saying how long `ephemeris_astronomy` ran alone and the margin under 240 s. Commit `docs(ZOD-FND-016): record the CI runs with the cache`.

### Task 4: Review, verification and records

- [ ] **Step 0:** Do not start this task after a stop under D6.
- [ ] **Step 1:** `requesting-code-review`: one fresh reviewer over the branch from `07c4111`, scoped to the implementation. Resolve Critical and Important findings, defects test-first.
- [ ] **Step 2:** `verification-before-completion` on the final code head: `dart run melos run lint`, `dart run melos run test`, both exit 0; `git diff --stat 07c4111..HEAD -- 'apps/*/lib/*' 'packages/*/lib/*' 'apps/*/assets/*' 'packages/*/assets/*' 'packages/*/hook/*' native` is empty.
- [ ] **Step 3: Records** (no requirement or criterion text is rewritten): the task file (criteria with evidence, status); `TASKS.md` status; the decision record (what the CI runs showed); `docs/PROGRESS.md`: Project Status, Current Task, Completed Tasks, Next Recommended Task (Gate 1 for wheel work still undecided), Blockers (the unowned flakiness item resolved, the open risks of the record), Technical Decisions (D1 to D7), Architecture Conventions ("Run the pure-Dart tests with `fvm dart run melos run test` (the pinned SDK's `dart` where the FVM launcher is avoided): on Windows, concurrent `dart test` processes race on a cold test runner, and packages with build hooks race on `native_assets.yaml`; a third pure-Dart package that runs hooks runs apart from the other two"), Verification, Git State.
- [ ] **Step 4:** Commit, scan, push; add the PR link to Git State. The push starts the third CI run; report its result. It is subject to D6: if its timed step passes 230 s, report it and stop. A push in Step 1 for a review fix is subject to D6 too.

---

## Acceptance criteria

| Criterion | Where |
|---|---|
| 1. Runner compiled once, never replaced; hook packages apart | Task 1 Steps 4 to 6; Task 3 Step 2 |
| 2. Cached library used; a bad copy rejected | Task 2 Step 5; Task 3 Step 3 |
| 3. Guards and pin | Task 1 Steps 1 to 6; Task 2 Steps 1 to 4 |
| 4. Record | The decision record; Task 4 Step 3 |

## Risks and limits

- The crash was never reproduced naturally on the development computer, and its onset is unexplained; only many runs show it is gone.
- The hook packages are kept apart by name: a third pure-Dart package with hooks would race again, and no guard notices.
- A first run after a cache miss still downloads. GitHub drops caches unused for seven days. A pull request sees its own caches and those saved on `main`; the first run on `main` after the merge saves it there.
- `Full suite` has run at 208 to 252 s against its 240 s budget; D4 adds a projected 10 to 20 s (section "The cost of D4"), leaving 9 to 21 s under the budget on the last three passing runs and none on a slow one; the 230 s gate can trip on ordinary runner variance, not only on D4. The projection is from local numbers; the gate of D6 measures it and stops the work over 230 s.
- A failure in the first part of `test:dart` skips `ephemeris_astronomy`'s tests in that run; the check still fails.
- Starting `dart test` outside `melos run test` on a clean Windows checkout can still race.

## Execution

Sequential, in this session (`executing-plans`): four short tasks that share two files and one pull request.

## Plan review

**Round 1** (head `bbc3b2b`): needed a product decision; 1 Critical, 3 Important, 8 Minor. All applied.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | After the planned preparation, local runs often hit the second race | Applied: D4 removes it; record section 3 |
| I1 | Important | No rule for a race met in a local run | Applied: global constraint |
| I2 | Important | The scratch trial copied too few files | Applied |
| I3 | Important | The watcher could miss an in-place rewrite | Applied |
| M1 | Minor | The second CI run had no precondition | Applied |
| M2 | Minor | The scratch folder was not resolved | Applied |
| M3 | Minor | Wrong account of an old cache | Applied |
| M4 | Minor | Doubtful claim of simultaneous downloads | Applied: removed |
| M5 | Minor | Two parts of `docs/ci.md` missed | Applied |
| M6 | Minor | An expectation that could not be checked | Applied |
| M7 | Minor | No reason for calling the SDK by path | Applied |
| M8 | Minor | Long scratch paths fail a test | Not resolved by a short name; corrected in round 2 |
| U1 | Decision | The second race | Decided: run the hook packages one after the other (D4) |

**Round 2** (focused, `bbc3b2b..1d60fd2`): needed a product decision; every round 1 finding resolved but M8. 1 Critical, 1 Important, 4 Minor, all applied. No open item.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-C1 | Critical | The scratch trials could not show the split: a long generated path fails a test first | Applied: the rename, and when a trial counts |
| R2-I1 | Important | The CI cost of D4 was understated | Applied: plan and record |
| R2-M1 | Minor | Incomplete expected output | Applied |
| R2-M2 | Minor | A skipped second half was not recorded | Applied |
| R2-M3 | Minor | Stale `docs/ci.md` sentences | Applied |
| R2-M4 | Minor | Restoring a mutation could lose uncommitted work | Applied |
| R2-U1 | Decision | The 240 s budget against the cost of D4 | Superseded by the revision below |

**Revision after round 2** (the 240 s limit): the cost of D4 is measured locally and projected for the runner, an overrun is no longer recorded and passed over (D6 is a gate that stops the work and presents alternatives), the budget and the tests stay as they are, and the hash check is mandatory on cache hits (D7). Reviewed in a new cycle, below.

**Revision review, round 1** (`1734e76..e978cd9`): needed a product decision; the measurements reproduce from the logs. 0 Critical, 5 Important, 5 Minor, all applied but M6 (no change needed).

| ID | Severity | Finding | Done |
|---|---|---|---|
| RV-I1 | Important | The new guard failed on the plan's own `Show the reused files` step | Applied: the guard names that step and bans file-writing commands in it; `actions/cache/` variants; two new mutations |
| RV-I2 | Important | The gate left the Task 4 run ungated | Applied: D6 covers every run; Task 4 Step 0 and Step 4 |
| RV-I3 | Important | The shipped hash was looked for in the wrong file | Applied: `lib/src/hook/asset_hashes.dart`; the limit of a hash taken after the tests |
| RV-I4 | Important | Alternative A cited a race count from another state | Applied |
| RV-I5 | Important | The projection rested on the last three runs only | Applied: the window and the odds against the gate |
| RV-M1 to M5 | Minor | D1 to D5 stale; dangling sentence; 230 s labelled as the owner's; alternatives stated as fact; Task 1 Step 7 | Applied |
| RV-R2 | Minor | The ban on file-writing commands in `Show the reused files` had no mutation; the hash format was over-specified | Applied (round 2: no Critical or Important finding) |
| RV-U1 | Decision | Proceed with D4 under the gate, or choose an alternative | Open: the owner |
| RV-U2 | Decision | Confirm 230 s | Open: the owner; kept as a plan margin |
