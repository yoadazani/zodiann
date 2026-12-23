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
- **D3.** Workspace members refer to each other with `path: ../../packages/x`; each member declares `resolution: workspace`. A `path:` dependency is exempt from the version rule only when it resolves to a member listed in the root `workspace:`; any other `path:` fails, and a member without `resolution: workspace` fails.
- **D4.** Where a package is held below the latest (for example `test`, held at the locked 1.32.x, not 1.33.0; see PROGRESS Technical Decisions), keep the held version and keep its explanatory comment on the pinned line.
- **D2a.** `environment:` constraints (`sdk: ^3.14.0`, `flutter: ">=3.50.0"`) are exempt: the test reads only `dependencies`, `dev_dependencies` and `dependency_overrides`. `sdk: flutter` entries are sdk-source and exempt.
- **D6. Commands.** Every command in Tasks 1 to 6 is read with the pinned-SDK prefix below. Every command runs from the repo root with the pinned SDK by path: `.fvm/flutter_sdk/bin/dart test <file>`, `.fvm/flutter_sdk/bin/dart run melos run analyze`, `.fvm/flutter_sdk/bin/dart run melos run format:check`, `.fvm/flutter_sdk/bin/flutter pub get`, `.fvm/flutter_sdk/bin/flutter test` (the global `dart` is 3.6.0 and cannot run this workspace; the FVM launcher swallows exit codes). Architecture tests use `dart test`, never `flutter test`.
- **D5 (inherited).** The `sqlite3` build-hook download is a build-time, hash-checked fetch. It is documented as an accepted trust point, not removed.

## Files

- Modify: the 11 `pubspec.yaml` files (constraints only); `docs/privacy/dependency-audit.md`; `.github/workflows/ci.yml` (Task 4); `docs/development/TASKS.md`, the task file status and `docs/PROGRESS.md` at the end.
- Modify too: `test/architecture/dependency_audit.dart` (`LockEntry.url`), `test/architecture/ci_workflow_test.dart`, `test/architecture/no_network_test.dart` (`webview_flutter`).
- Create: `test/architecture/pinned_versions.dart` (helpers), `test/architecture/pinned_versions_test.dart`, `test/architecture/no_runtime_loading_test.dart`, plus `test/architecture/fixtures/` samples for the helper tests if the existing fixtures pattern calls for them.

## Tasks

### Task 1: Pinning test (red)

- [ ] **Step 1:** Write `pinned_versions.dart`: parse a pubspec's `dependencies`, `dev_dependencies`, `dependency_overrides` with `package:yaml`; classify each entry (hosted version string, workspace, sdk, path, git, other). Read the lock with `parseLock` from `dependency_audit.dart`, extended with `final String url`, an optional named constructor parameter defaulting to `''` so existing constructions compile (`parseLock` reads `description:` then `url:` of a hosted entry; an sdk entry has no url and keeps `''`), so the pub.dev rule can be checked; `dependency_audit_test.dart` must stay green after the extension.
- [ ] **Step 2:** Write `pinned_versions_test.dart`. Helper tests first, on inline strings: `^1.2.3`, `>=1.0.0 <2.0.0`, `any`, empty and a `git:` entry are violations; `1.2.3`, `1.2.3-beta.1`, `1.2.3+4` pass. Repo tests: every package dependency in every workspace pubspec is exact; equals the lock version; every lock entry is `hosted` with `url == https://pub.dev`, or `sdk`, and nothing else (the lock holds no path or workspace entries today: 150 hosted, 8 sdk); a direct dependency with no lock entry fails (not skipped); no `dependency_overrides` anywhere; `path:` and `resolution: workspace` follow D3. Helper samples also cover a `hosted:` map with a non-pub.dev URL, a `git:` entry, and a lock entry with a non-pub.dev URL.
- [ ] **Step 3:** Run `.fvm/flutter_sdk/bin/dart test test/architecture/pinned_versions_test.dart`. Expected: the repo tests fail on the caret constraints, the helper tests pass. Record the count of violations.

### Task 2: Pin the versions (green)

- [ ] **Step 1:** For each pubspec, set every package constraint to the version in `pubspec.lock`. Edit by hand from the lock, not by running an upgrade.
- [ ] **Step 2:** Run `.fvm/flutter_sdk/bin/flutter pub get` from the repo root. Expected: resolves, and `git diff pubspec.lock` is empty. A lock change means a pin was wrong: fix the pin, never the lock.
- [ ] **Step 3:** Run the pinning test: green. Run `dart test test/architecture` (D6), then `dart run melos run analyze` and `dart run melos run format:check`.

### Task 3: Runtime-loading audit (red then green)

- [ ] **Step 0 (overlap):** `no_network_test.dart` (FND-007) already owns: `NetworkImage(`, `Image.network(`, `NetworkAssetBundle(`, `package:http` and `package:google_fonts` imports, the iOS `NSAppTransportSecurity` key, and the closure check for `http`, `dio` and `google_fonts`. This task references them in the audit record and does not re-implement them; if a package name must be added, extend that test's `networkPackages` list rather than copy it. Add `webview_flutter` to `networkPackages` and extend `_networkApis`' import regex (`http|google_fonts`) with it, with a red sample so the extension is tested.
- [ ] **Step 1:** Write `no_runtime_loading_test.dart` over the production sources of `apps/astro_mobile/lib` and `packages/*/lib` (reuse `production_sources.dart`). It fails on what the existing tests do not cover: `dart:mirrors`; `Isolate.spawnUri`; `loadLibrary` (deferred imports); `DynamicLibrary.open`, `.process` or `.executable` with a path that is not a literal bundled library name; any `http:`/`https:`/`ws:`/`wss:` URL literal in code. Comment handling: add `stripDartComments(String)` to `dart_source.dart`. It removes `//`, `///` and `/* */` comments, including trailing comments and multi-line blocks, keeps string contents, and respects quotes and raw strings, so `'http://x//y'` is not cut at `//` (implement it with the same scanning loop as `cleanDartSource` plus a flag that keeps strings, so the two stay in step). Scan its output for `\b(https?|wss?)://`. Do not use `cleanDartSource` (it blanks strings) or `_commentOnly` (line-based). Helper samples: `//`, `///`, a trailing `//` after code, a multi-line `/* */` (all pass); a string holding a URL (fails); a string containing `//` that is not a comment (passes).
- [ ] **Step 2:** Pubspec checks: every `flutter: assets:` entry exists in the repo as a file or directory and is a relative path; every `fonts:` `asset:` entry is a relative path to an existing file. `fonts:` entries exist today in `packages/shared_ui/pubspec.yaml` (5 families, 9 files, all under `assets/fonts/`). Negative samples (absolute path, `http:` URL, missing file) prove the rule can fail, for `assets:` and `fonts:` alike.
- [ ] **Step 3:** Native checks: the Android manifest and Gradle files we own declare no dynamic version (`+`, `latest.release`) and no `usesCleartextTraffic`; the iOS `Info.plist` has no `NSAppTransportSecurity` exception and no `UIBackgroundModes` that imply fetching.
- [ ] **Step 4:** Prove each check can fail: for each rule, a fixture or inline sample that triggers it (the helper-test pattern of `dependency_audit_test.dart`). Run the test against the real tree. A scan of `lib/` found none of these constructs and one URL, in a comment (`shared_storage/lib/src/storage_exception.dart`), so expect an empty allowlist; read any unexpected hit, allowlist only with a reason, stop and ask the owner on a real runtime load.

### Task 4: CI lockfile guard

- [ ] **Step 1:** Run `.fvm/flutter_sdk/bin/flutter pub get --enforce-lockfile` locally. If it works with the workspace, change the three `flutter pub get` lines in `.github/workflows/ci.yml`; if it does not, record why in the audit and skip this task (pins plus the test already cover pubspec drift).
- [ ] **Step 2:** Change `test/architecture/ci_workflow_test.dart` first (red): it asserts the exact string `flutter pub get` (`contains` near line 148, `indexOf` near line 150, `runs` near line 231). Use `flutter pub get --enforce-lockfile` at all three, keep the assertion that `dart pub get` is absent, and add one that every job's pub-get command carries `--enforce-lockfile`. Then change the workflow (green). The `sqlite3` cache key on `hashFiles('pubspec.lock')` is unaffected. Also confirm every `uses:` is a 40-character commit SHA (all seven are today); add the assertion if absent.

### Task 5: Audit record and documents

- [ ] **Step 1:** In `docs/privacy/dependency-audit.md` replace the "belong to ZOD-NFR-016" lines with a section: the pin rule, how to add or upgrade a dependency now (edit the pubspec to the new exact version, `pub get`, update the ledger row), the runtime-loading audit (what is scanned, what is not: reflection and string-built names, the Flutter engine), D5 and the toolchain pins, and the standing checklist addition. Add a checklist step 8 for pinning.
- [ ] **Step 2:** Update the DAT-011 plan's "handed to NFR-016" note only if it now reads as open (a one-line pointer, no history).

### Task 6: Verify and close

- [ ] **Step 1:** Run in this order (D6, low memory, one at a time): `dart test test/architecture/pinned_versions_test.dart`, then `.../no_runtime_loading_test.dart`, then the rest of `test/architecture`; `dart run melos run analyze`; `dart run melos run format:check`; then `flutter test` in each package whose pubspec changed, `apps/astro_mobile` last (the pins change no code, so this is a regression check). Record command, exit code, counts, and the commit they cover.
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

- "NFR-R3 passes: no network data transmission, all dependencies pinned, no runtime external script loading": DAT-011's tests and capture (no transmission), `no_network_test.dart` and `dependency_audit_test.dart` (no transmission), `pinned_versions_test.dart` (pinned), `no_runtime_loading_test.dart` plus the FND-007 scans it references (no runtime loading), audit record.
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

**Round 2 (plan-reviewer, 9576e10..525f4c2): approve after corrections.** Round 1 findings I1, I3, I4, I6 and M1 to M5 confirmed resolved; I2 resolved with M6; I5 not resolved (I8). Applied:
- I7 (the `fonts:` rule is not vacuous: shared_ui declares 5 families, 9 files): applied, Task 3 Step 2.
- I8 (`cleanDartSource` blanks strings, `_commentOnly` is line-based): applied; new `stripDartComments` with samples, Task 3 Step 1.
- M6 (`LockEntry.url` optional named parameter), M7 (D6 prefix applies to every command, Task 4 Step 1 spelled out), M8 (D2a, `environment:` exempt), M9 (extend `_networkApis` with a red sample): applied.

**Open:** D1 (pin dev dependencies too) awaits the owner. Nothing else is open; the cycle is at its two-round limit.
