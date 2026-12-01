# ZOD-FND-016 CI Reliability Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, sequentially in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the two known ways `Full suite` fails without a failing test: the test-runner race and the SQLite download.

**Architecture:** `melos run test` gains a first step that compiles the shared Dart test runner before any package's tests start, so no concurrent process publishes it. The `Full suite` job restores the folder where the `sqlite3` build hook keeps its downloaded library; the hook still checks the file's hash. Two existing guards pin both.

**Tech Stack:** Melos 8.10.1, Dart 3.14.0 / Flutter 3.50.0 (`.fvmrc`), `package:test`, GitHub Actions, `actions/cache`.

**Spec:** [the investigation record](../decisions/ZOD-FND-016-ci-reliability.md), [the task file](../development/foundations-architecture/ZOD-FND-016-make-the-ci-checks-reliable.md), `assets/zodiann-specification.md` ("Automated tests in the pipeline", NFR-R3), [`docs/ci.md`](../ci.md).

## Global Constraints

- Criteria, from the task file: (1) `melos run test` compiles the test runner once before any `dart test` runs, and nothing replaces it while the tests run; (2) a CI run that restores the cache uses the cached SQLite library without downloading it, and a cached file that fails the hash check is not used; (3) a guard fails if the preparation step is removed or moved, or if the cache step is removed or moved after the tests, and the new action is pinned to a commit; (4) causes, decisions and remaining risks are recorded.
- No change under any `lib/`, `hook/`, `native/` or `assets/`; no test, tolerance or check is removed or weakened. The `Full suite` budget stays 240 s. The ruleset is not touched.
- The one new action is `actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9` (v6.1.0, released 2026-06-26). No new pub dependency.
- SDK commands call the pinned SDK by path: in Git Bash from the repository root, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"; export MELOS_SDK_PATH="$HOME/fvm/versions/3.50.0"`; never call `fvm.bat` in that shell.
- Experiments run in a **new** folder under the session scratchpad, filled with `git archive HEAD | tar -x`. Remove nothing through a shell variable or a command substitution; leave scratch folders in place.
- Run `test/architecture` with `dart test`. One local test run at a time, except where a step runs the project's own concurrent test script.
- Mutations are restored before each commit and listed in its body. Commit messages are `<type>(ZOD-FND-016): <summary>` plus the session's attribution trailers; staging is by explicit path.
- The repository is public: no device identifiers or user-profile paths. Scan before every push; push by branch name only.
- A CI check that fails without a failing test, or a `Full suite` timed step over 240 s, stops the work for the owner: no rerun without approval. Never merge the pull request.

## Decisions

| ID | Decision |
|---|---|
| D1 | A Melos script `test:prepare`, `dart test --version`, is the first step of the `test` script. It is inside the timed `full-suite` step, so the 240 s measurement stays comparable, and it covers local runs. |
| D2 | The `full` job caches `.dart_tool/hooks_runner/shared/sqlite3` with key `sqlite3-${{ runner.os }}-${{ hashFiles('pubspec.lock') }}` and `restore-keys: sqlite3-${{ runner.os }}-`. An older cache is harmless: the hook rejects a file whose hash differs. |
| D3 | `Core` is unchanged: it runs on Linux, where the runner is published in one atomic rename. `Lint` runs no tests. |
| D4 | The `native_assets.yaml` race is recorded, not fixed. Nothing is reported to the Dart project. |
| D5 | The branch is pushed and a draft pull request into `main` opened after Task 2, to show the cache on the runner. The cache evidence needs one rerun of the `Full suite` job. |

## Measured while planning

| Check | Result |
|---|---|
| `dart test --version` as a Melos script (Melos treats `--version` specially in `melos exec`) | Runs, prints `1.32.0`, creates the runner |
| Real `melos run test:dart` from a clean state | Runner published 5 times, seen missing twice; 55 s |
| The same after the preparation step, twice | Never replaced; `package_config.json` unchanged; 37 and 44 s |
| SQLite: download blocked, no cache / cached / changed cached file | Fails / 19 tests pass / fails |
| `Full suite` timed step, last four passing runs | 174.3, 211.2, 208.8, 210.8 s |

## Review Focus

1. The preparation step fails: `melos run test` exits non-zero and runs no tests (Task 1 Step 6).
2. A cached library that no longer matches the package: the hook rejects it and downloads (Task 2 Step 5).
3. Something rewrites `package_config.json` during the tests, making the runner stale: it would be replaced again (Task 1 Step 5 watches for it).
4. The cache step is moved after the tests, or its path changes: a guard fails (Task 2).
5. A developer runs `dart test` in two shells on a clean Windows checkout: the race remains there; the convention is recorded (Task 4).

---

### Task 1: Compile the test runner before the tests

**Files:**
- Modify: `test/architecture/gate_1_checker_test.dart` (fixture `_pubspec` and the narrowed cases), `test/architecture/gate_1.dart` (`_testScripts`), `pubspec.yaml` (Melos `scripts`), `docs/ci.md` (section 1, the local reproduction block of section 2, section 9's guard sentence)

**Interfaces:**
- Produces: Melos script `test:prepare` with `run: dart test --version`; `test` steps exactly `[test:prepare, test:dart, test:flutter]`. `_testScripts` gains `'test:prepare': 'dart test --version'` as its **first** entry: `pipelineProblems` already compares the step list to the map's keys in order, and each script's `run` and keys.

- [ ] **Step 1: Write the failing test.** Add `test:prepare` to the checker's `_pubspec` fixture and its `test` steps, and add narrowed cases, each expecting exactly one problem: the `- test:prepare` step removed; the step moved after `- test:dart`; its command changed to `dart test --help`.
- [ ] **Step 2: Run** `dart test test/architecture/gate_1_checker_test.dart`. Expected: `'the checker sees a narrowed pipeline'` fails.
- [ ] **Step 3: Add the map entry.** Run both `gate_1_checker_test.dart` and `gate_1_guard_test.dart`. Expected: the checker passes; `'the pipeline runs the whole suite'` fails naming `test:prepare`.
- [ ] **Step 4: Change `pubspec.yaml`** (the script, with a description naming this task, and the step). Run `dart test test/architecture`. Expected: all pass.
- [ ] **Step 5: Show nothing replaces the runner.** In a new scratch folder (`git stash create` is not used: commit first if needed, or copy the two changed files over the archive), `flutter pub get --offline`, copy `packages/shared_ui/lib/l10n` from the checkout (a root resolve deletes it). Write this watcher in the scratchpad and run it on the folder's `.dart_tool/dartdev/bin/test/bin/test.dart.snapshot` while `dart run melos run test:dart` runs: every 2 ms it reads the file's change time and size, counts each new value as one publication and each absence as one miss, until a stop file appears.
  - Control, from a folder with no compiled runner: expect more than one publication.
  - With `dart run melos run test:prepare` first, twice, each in a state with no compiled runner (a new folder each time): expect exactly 1 publication seen (the file as prepared), 0 misses, `package_config.json` unchanged.
  - Record the counts and times. A failing test in the scratch copy that passes in the checkout is reported, not fixed.
- [ ] **Step 6: Prove the failures show.** One at a time, restore after each: remove `- test:prepare` from the real `pubspec.yaml` → the guard fails; set its command to `dart test --no-such-flag` → `dart run melos run test` exits non-zero before any package's tests.
- [ ] **Step 7: Update `docs/ci.md`** as listed under Files: what the step is for, one line pointing to the record.
- [ ] **Step 8:** `dart run melos run lint` and `dart run melos run test`; both exit 0, record the counts. Commit `fix(ZOD-FND-016): compile the test runner before the tests`.

### Task 2: Keep the SQLite library between CI runs

**Files:**
- Modify: `test/architecture/ci_workflow_test.dart`, `.github/workflows/ci.yml` (job `full` only), `docs/ci.md` (section 1 and the action pin table of section 1), `docs/licensing/third-party-inventory.md` (the "SQLite binary" paragraph)

**Interfaces:**
- Produces, in job `full`, after `Resolve the workspace` and before `Full test suite`:
  - a step `Reuse the downloaded SQLite library` using the pinned action (`# v6.1.0`) with exactly the `path`, `key` and `restore-keys` of D2;
  - after `Show the timing`, a step `Show the reused files`, `if: always()`, running
    `ls -l --time-style=full-iso .dart_tool/dartdev/bin/test/bin/test.dart.snapshot .dart_tool/hooks_runner/shared/sqlite3/build/*/sqlite3.dll || true`.

- [ ] **Step 1: Write the failing test** in the `lint and full jobs` group of `ci_workflow_test.dart`: `'full restores the SQLite library before the tests'`: exactly one step of `full` whose `uses` starts with `actions/cache@`; its `with` has `path` `.dart_tool/hooks_runner/shared/sqlite3`, the `key` and `restore-keys` of D2 as literals; it has no `if`; it comes after the step running `flutter pub get` and before the step running `melos run test`.
- [ ] **Step 2: Run** `dart test test/architecture/ci_workflow_test.dart`. Expected: the new test fails.
- [ ] **Step 3: Add the two steps** to `ci.yml`.
- [ ] **Step 4: Run** `dart test test/architecture`. Expected: all pass. Then, one at a time and restored: remove the cache step; move it after `Full test suite`; replace its SHA with `v6.1.0` → each fails a named test.
- [ ] **Step 5: Repeat the hash check** in a new scratch folder, in `packages/shared_storage`, with `HTTPS_PROXY` and `HTTP_PROXY` set to `http://127.0.0.1:9` and `NO_PROXY=127.0.0.1,localhost,::1`, running `flutter test --no-pub test/storage_exception_test.dart`: with `.dart_tool/hooks_runner/shared/sqlite3` copied from the checkout, expect success; after appending a line to the copied `sqlite3.dll`, expect failure with `Original cause: SocketException`.
- [ ] **Step 6: Update the documents.** `docs/ci.md`: the cache (what, key, that the hook checks the hash, when it still downloads) and the pin table row `actions/cache | v6.1.0 | 55cc8345863c7cc4c66a329aec7e433d2d1c52a9`. Inventory: CI keeps a copy of the same downloaded file; source and check unchanged.
- [ ] **Step 7:** `dart run melos run lint` and `dart test test/architecture`. Commit `build(ZOD-FND-016): keep the SQLite library between CI runs`.

### Task 3: Evidence on the runner

- [ ] **Step 1:** Scan `git log -p origin/main..HEAD`. `git push -u origin task/ZOD-FND-016-ci-reliability`; open a **draft** pull request into `main`.
- [ ] **Step 2: First run** (no cache yet). Expect all three checks to pass; in `Full suite`: the cache step reports no cache found, the post step reports it saved, `Show the reused files` lists both files, and the runner's time is within the first seconds of `Full test suite`. Record the timed step.
- [ ] **Step 3: Second run:** `gh run rerun <run id> --job <Full suite job id>`, once. Expect: the cache restored; the listed `sqlite3.dll` time earlier than this job's start (the restored file, not a new download); the check passes. Record the timed step.
- [ ] **Step 4:** Add both runs to the timing table of `docs/ci.md` section 1. Commit `docs(ZOD-FND-016): record the CI runs with the cache`.

### Task 4: Review, verification and records

- [ ] **Step 1:** `requesting-code-review`: one fresh reviewer over the branch from `07c4111`, scoped to the implementation. Resolve Critical and Important findings, defects test-first.
- [ ] **Step 2:** `verification-before-completion` on the final code head: `dart run melos run lint`, `dart run melos run test`, both exit 0; `git diff --stat 07c4111..HEAD -- 'apps/*/lib/*' 'packages/*/lib/*' 'apps/*/assets/*' 'packages/*/assets/*' 'packages/*/hook/*' native` is empty.
- [ ] **Step 3: Records** (no requirement or criterion text is rewritten): the task file (criteria with evidence, status); `TASKS.md` status; the decision record (what the CI runs showed); `docs/PROGRESS.md`: Project Status, Current Task, Completed Tasks, Next Recommended Task (Gate 1 for wheel work still undecided), Blockers (the unowned flakiness item resolved, the open risks of the record), Technical Decisions (D1 to D5), Architecture Conventions ("On Windows, never start `dart test` in several packages before the runner is compiled: use `melos run test`, or run `dart test --version` first"), Verification, Git State.
- [ ] **Step 4:** Commit, scan, push; add the PR link to Git State. The push starts the third CI run; report its result.

---

## Acceptance criteria

| Criterion | Where |
|---|---|
| 1. Runner compiled once, never replaced during tests | Task 1 Steps 4 to 6; Task 3 Step 2 |
| 2. Cached library used; a bad copy rejected | Task 2 Step 5; Task 3 Step 3 |
| 3. Guards and pin | Task 1 Steps 1 to 6; Task 2 Steps 1 to 4 |
| 4. Record | The decision record; Task 4 Step 3 |

## Risks and limits

- The crash was never reproduced naturally on the development computer, and its onset is unexplained; only many runs show it is gone.
- The `native_assets.yaml` race remains (D4).
- A first run after a cache miss still downloads, and several Flutter packages may then download at once. GitHub drops caches unused for seven days. A pull request sees its own caches and those saved on `main`; the first run on `main` after the merge saves it there.
- `Full suite` has run at 208 to 252 s against its 240 s warning budget on slow runners; the preparation step adds one compile that the concurrent packages previously did several times.
- Starting `dart test` outside `melos run test` on a clean Windows checkout can still race.

## Execution

Sequential, in this session (`executing-plans`): four short tasks that share two files and one pull request.
