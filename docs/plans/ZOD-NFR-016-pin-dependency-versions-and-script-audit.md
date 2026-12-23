# ZOD-NFR-016 Pin all dependency versions and audit for runtime script loading Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Make NFR-R3's two remaining clauses true and keep them true: every `pubspec.yaml` dependency is an exact version (equal to the version in `pubspec.lock`), and nothing in the shipped app loads code or a resource from the network at runtime.

**Architecture:** Two architecture tests next to the existing DAT-011 and FND-007 ones, with helpers in the same style. (1) `pinned_versions_test.dart` reads every workspace `pubspec.yaml` and `pubspec.lock`. (2) `no_runtime_loading_test.dart` scans the app's and packages' production Dart sources, the pubspec asset and font lists, and the Android and iOS config. A short section in `docs/privacy/dependency-audit.md` records the audit and the build-time facts (D5). One CI line makes CI refuse a lockfile drift.

**Tech Stack:** Dart (`package:test`, `package:yaml`, already a root dev dependency), `dart pub`.

**Task:** `docs/development/performance-accessibility-reliability/ZOD-NFR-016-pin-all-dependency-versions-and-audit-for-runtime-network-script.md`. **Spec:** NFR-R3. **Depends on:** ZOD-DAT-011 (merged; its ledger and D5 are the starting inventory).

## Scope

In:
- Replace every caret or range constraint on a package in the 11 pubspecs (root, `apps/astro_mobile`, 9 packages) with the exact version `pubspec.lock` holds today. Runtime and dev dependencies both (decision D1). No lockfile content changes: the pins equal the locked versions.
- A test that fails on any non-exact constraint, any constraint that differs from the lock, any `git:` or non-pub.dev `hosted:` dependency, any `dependency_overrides`, and any lock entry whose source is not pub.dev, the SDK, or the workspace.
- A runtime-loading audit test (what it looks for is listed in Task 3), with the one-line reason for any allowlist entry.
- The audit record, and the build-time facts: D5 (`sqlite3` build hook downloads a library, checked against shipped SHA-256s) and the SDK and CI pins.
- `flutter pub get --enforce-lockfile` in the CI jobs that run `pub get`, if it works with the workspace (Task 4).

Out:
- Any change to runtime app code. A finding that needs one goes to the owner.
- Gradle and CocoaPods version management beyond a check that no dynamic version (`+`, `latest.release`, ranges) is declared in our own Gradle files. Plugin Maven artifacts are resolved by Flutter plugins; DAT-011 already listed the graph.
- Replacing the `sqlite3` build-hook download (D5). Recorded, not changed.
- The `environment:` SDK constraints (`sdk: ^3.14.0`, `flutter: ">=3.50.0"`). They are not package dependencies; the toolchain is pinned by `.fvmrc` (3.50.0) and the CI flutter-action version.

## Decisions

- **D1 (needs owner confirmation).** Pin dev dependencies as well as runtime ones. The criterion only requires production dependencies, but dev dependencies run on the developer's machine and in CI (`melos`, `build_runner`, `drift_dev`, build hooks), so an unpinned one is the same supply-chain gap. Cost: bumping a dev dependency becomes an explicit edit. Recommended: pin all.
- **D2.** "Exact" means a bare version (`1.2.3`, with `-pre` or `+build` allowed), not `^`, `>=`, `<`, `any` or empty. The pin must equal the lock version, so the pubspec cannot drift from what is built.
- **D3.** Workspace members refer to each other by `resolution: workspace`, not by version. They are exempt from the version rule; the test checks that they carry no version constraint.
- **D4.** Where a package is held below the latest (for example `test`, see PROGRESS Technical Decisions), keep the held version and move its explanatory comment to the pinned line.
- **D5 (inherited).** The `sqlite3` build-hook download is a build-time, hash-checked fetch. It is documented as an accepted trust point, not removed.

## Files

- Modify: the 11 `pubspec.yaml` files (constraints only); `docs/privacy/dependency-audit.md`; `.github/workflows/ci.yml` (Task 4); `docs/development/TASKS.md`, the task file status and `docs/PROGRESS.md` at the end.
- Create: `test/architecture/pinned_versions.dart` (helpers), `test/architecture/pinned_versions_test.dart`, `test/architecture/no_runtime_loading_test.dart`, plus `test/architecture/fixtures/` samples for the helper tests if the existing fixtures pattern calls for them.

## Tasks

### Task 1: Pinning test (red)

- [ ] **Step 1:** Write `pinned_versions.dart`: parse a pubspec's `dependencies`, `dev_dependencies`, `dependency_overrides` with `package:yaml`; classify each entry (hosted version string, workspace, sdk, path, git, other). Parse the lock with the existing `parseLock` from `dependency_audit.dart` (reuse, do not copy).
- [ ] **Step 2:** Write `pinned_versions_test.dart`. Helper tests first, on inline strings: `^1.2.3`, `>=1.0.0 <2.0.0`, `any`, empty and a `git:` entry are violations; `1.2.3`, `1.2.3-beta.1`, `1.2.3+4` pass. Repo tests: every package dependency in every workspace pubspec is exact; equals the lock version; the lock has no entry with a source other than `hosted` (pub.dev URL), `sdk` or the workspace path form; no `dependency_overrides` anywhere; workspace members carry no version.
- [ ] **Step 3:** Run `dart test test/architecture/pinned_versions_test.dart` (never `flutter test` here). Expected: the repo tests fail on the caret constraints, the helper tests pass. Record the count of violations.

### Task 2: Pin the versions (green)

- [ ] **Step 1:** For each pubspec, set every package constraint to the version in `pubspec.lock`. Edit by hand from the lock, not by running an upgrade.
- [ ] **Step 2:** Run `flutter pub get` from the repo root with the pinned SDK (call the pinned SDK by path, see the FVM launcher note). Expected: resolves, and `git diff pubspec.lock` is empty. A lock change means a pin was wrong: fix the pin, never the lock.
- [ ] **Step 3:** Run the pinning test: green. Run `dart test test/architecture` one package at a time as the low-memory note requires, and `melos run analyze` and `melos run format:check`.

### Task 3: Runtime-loading audit (red then green)

- [ ] **Step 1:** Write `no_runtime_loading_test.dart` over the production sources of `apps/astro_mobile/lib` and `packages/*/lib` (reuse `production_sources.dart`). It fails on: `dart:mirrors`; `Isolate.spawnUri`; `loadLibrary` (deferred imports); `DynamicLibrary.open` or `.process`/`.executable` with a path that is not a literal bundled library name (the native hooks load by asset id); `Image.network`, `NetworkImage`, `NetworkAssetBundle`; any `http:`/`https:`/`ws:` URL literal outside comments; `package:http`, `package:dio`, `package:webview_flutter`, `package:google_fonts` imports.
- [ ] **Step 2:** Pubspec checks: every `flutter: assets:` entry exists in the repo as a file or directory and is a relative path; every font family declares only bundled files; no `google_fonts`-style runtime font package in any closure (`dart pub deps --json` runtime edges, same approach as `no_network_test.dart`).
- [ ] **Step 3:** Native checks: the Android manifest and Gradle files we own declare no dynamic version (`+`, `latest.release`) and no `usesCleartextTraffic`; the iOS `Info.plist` has no `NSAppTransportSecurity` exception and no `UIBackgroundModes` that imply fetching.
- [ ] **Step 4:** Prove each check can fail: for each rule, a fixture or inline sample that triggers it (the helper-test pattern of `dependency_audit_test.dart`). Run the test against the real tree; read every hit, allowlist only with a reason, stop and ask the owner on a real runtime load.

### Task 4: CI lockfile guard

- [ ] **Step 1:** Run `flutter pub get --enforce-lockfile` locally with the pinned SDK. If it works with the workspace, change the three `flutter pub get` lines in `.github/workflows/ci.yml`; if it does not, record why in the audit and skip this task (pins plus the test already cover pubspec drift).
- [ ] **Step 2:** Run `test/architecture/ci_workflow_test.dart`; update it only if it asserts the exact command line. Also confirm the existing workflow test or this task's test keeps every `uses:` pinned to a commit SHA (they are today); add the assertion if absent.

### Task 5: Audit record and documents

- [ ] **Step 1:** In `docs/privacy/dependency-audit.md` replace the "belong to ZOD-NFR-016" lines with a section: the pin rule, how to add or upgrade a dependency now (edit the pubspec to the new exact version, `pub get`, update the ledger row), the runtime-loading audit (what is scanned, what is not: reflection and string-built names, the Flutter engine), D5 and the toolchain pins, and the standing checklist addition. Add a checklist step 8 for pinning.
- [ ] **Step 2:** Update the DAT-011 plan's "handed to NFR-016" note only if it now reads as open (a one-line pointer, no history).

### Task 6: Verify and close

- [ ] **Step 1:** Run, one package at a time: `dart test test/architecture`; `melos run analyze`; `melos run format:check`; `flutter test` in `apps/astro_mobile` and in the packages whose pubspecs changed (the pins change no code, so this is a regression check). Record command, exit code, counts, and the commit they cover.
- [ ] **Step 2:** Mutation check: put `^` back on one dependency, confirm the pinning test fails; add `Image.network` to a scratch production file, confirm the audit fails; revert both.
- [ ] **Step 3:** `flutter build apk --release` is not needed (no code or lock change); state that in PROGRESS with the evidence that the lock is unchanged.
- [ ] **Step 4:** Whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first.
- [ ] **Step 5:** Update the task file, `TASKS.md`, `PROGRESS.md`; commit, push, open the PR, record the link.

## Execution mode

Sequential, native (`executing-plans`). The tasks share the pubspecs and the test helper, so there is no independent work to hand to subagents.

## Risks

- A pin that differs from the lock changes resolution. Mitigation: Task 2 step 2 requires an empty `pubspec.lock` diff.
- Exact pins make a transitive constraint conflict visible only when a dependency is bumped later. That is the intent; the audit doc's upgrade checklist covers it.
- The runtime scan is a tripwire, not proof (reflection, string-built names, engine). Stated in the audit record, as DAT-011 does.
- `--enforce-lockfile` may not behave with the workspace or the `sqlite3` cache key; Task 4 is conditional for that reason.
- Windows low memory: run test packages one at a time.

## Acceptance mapping

- "NFR-R3 passes: no network data transmission, all dependencies pinned, no runtime external script loading": DAT-011's tests and capture (no transmission), `pinned_versions_test.dart` (pinned), `no_runtime_loading_test.dart` (no runtime loading), audit record.
- "`pubspec.yaml` contains no unpinned (`^`-only) version constraint for a production dependency": `pinned_versions_test.dart`, which also covers dev dependencies (D1).

## Open items

- D1 needs the owner's confirmation (pin dev dependencies too).

## Plan review

**Round 1 (plan-reviewer, commit 9576e10): needs user decision (D1 only).** Applied:
- I1 (bare `dart`/`melos` commands): applied; D6 states every command with the pinned SDK by path.
- I2 (lock source rule; `parseLock` has no URL): applied; `LockEntry.url`, the rule is hosted at pub.dev or sdk, helper samples added.
- I3 (`ci_workflow_test` asserts the exact `flutter pub get`): applied in Task 4.
- I4 (overlap with `no_network_test.dart`): applied; Task 3 Step 0 states what is referenced and what is new.
- I5 (URL scanner and comment rule): applied in Task 3 Step 1.
- I6 (`path:` workspace form, missing lock entry, non-pub.dev samples): applied; D3 reworded.
- M1 to M5: applied (order of runs, empty allowlist expectation, `no_network_test` in the acceptance mapping, vacuous fonts rule, `test` pin note).

**Open:** D1 (pin dev dependencies too) awaits the owner.
