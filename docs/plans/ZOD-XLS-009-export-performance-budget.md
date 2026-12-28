# ZOD-XLS-009 Export performance budget (≤3 s at 61×61, non-blocking): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One asynchronous entry point that turns a `SquareSheetInput` into the finished `.xlsx` bytes on a background isolate, and a measurement on the phone that shows the 61×61 export finishes within 3 seconds while the interface keeps drawing frames.

**Architecture:** In `packages/shared_export_xlsx`, a new `lib/src/export/export_bytes.dart` with `buildExportBytes(...)`: the same arguments as `buildExportWorkbook`, it runs `buildExportWorkbook(...).build()` inside `Isolate.run` (ARCH-1) and returns the bytes. The synchronous builders stay as they are (the tests and the probes use them). ZOD-XLS-010 and 011 call `buildExportBytes` and never run the builders on the UI isolate. The measurement is a profile-build integration test in `apps/astro_mobile/integration_test/`, run on the phone with the method of ZOD-NFR-002 and ZOD-NFR-004. Optimisation of the pipeline happens **only if the phone figure needs it** (Task 3).

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `dart:isolate`; `archive` 4.7.1 (already used by the writer); `integration_test` in `apps/astro_mobile`.

**Spec:** `assets/zodiann-specification.md` EX-5 ("Exporting a square of the maximum size (61×61, 3,721 cells) completes within three seconds on a mid-range device, and the interface does not freeze during that time"), ARCH-1 (heavy computation in `Isolate.run`), NFR-P3 (the interface is not blocked; the frame rule is the one of ZOD-NFR-002). Task file: `docs/development/excel-export/ZOD-XLS-009-meet-the-export-performance-budget-3s-at-61-61-non-blocking.md`.

## Global Constraints

- **Acceptance criteria (unchanged):** (1) "EX-5 passes: 61×61 export completes within 3 seconds on a mid-range device." (2) "The UI thread remains responsive (no dropped frames) during the export."
- **No workbook content changes.** The bytes of an export must stay identical to `buildExportWorkbook(...).build()` for the same input (the cached-value audit of ZOD-XLS-007 and every sheet test stay green). An optimisation may change only how the ZIP is packed or how XML text is built, never what the file says, unless Task 3 is reopened with the user.
- **`lib/` stays pure Dart** (no `dart:ui`, no Flutter import in `shared_export_xlsx/lib`): `dart:isolate` is allowed. No new dependency in `shared_export_xlsx`. `test/architecture` stays green.
- **Device testing rules (memory: no data loss):** the owner's physical phone only, no emulator; the side-by-side test application id `com.zodiann.app.devicetest` (build `--profile`/`--debug` with `-PzodiannDeviceTest=true`; `aapt dump badging` shows that package before every `adb install`); never uninstall or overwrite `com.zodiann.app`. No device serial or id is written in any document or commit (write `-d <device id>`).
- Runner (from the package): `../../.fvm/flutter_sdk/bin/flutter test <path>`, `../../.fvm/flutter_sdk/bin/flutter analyze`, `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .` (call the pinned SDK by path). One package at a time (low memory).
- Excel and Google Sheets checks are not involved unless Task 3 changes the packing (then one LibreOffice open of the 61×61 file, as in ZOD-XLS-007).

## Decisions made in this plan

1. **D1: the entry point is `Future<Uint8List> buildExportBytes(SquareSheetInput input, {required DateTime exportedAt, SquareSheetText squareText, CellListText? cellListText, DetailsSheetText detailsText, String squareSheetName, String cellListSheetName, String detailsSheetName, bool rightToLeft})`**, the parameters of `buildExportWorkbook`, run with `Isolate.run`. `Isolate.run` (not `Isolate.spawn`) is what ARCH-1 names. The result is returned with the isolate's own exit (no copy of the bytes).
2. **D2: no cancel and no progress fraction.** `Isolate.run` returns no handle and the build reports no fraction. EX-6's "canceled" is the user closing the save or share dialog (ZOD-XLS-011); nothing here needs to stop a build of at most 3 s. **Hand-off to ZOD-XLS-010:** the "preparing" toast has no fraction to show, so it needs the indeterminate bar that ZOD-UI-011 (D6) left for this task to add if the export cannot report a fraction. That bar is a UI component and is built in ZOD-XLS-010, not here (this task has no UI). Decided by the owner: ZOD-XLS-010 builds the indeterminate bar; a one-line Note is added to the ZOD-XLS-010 task file.
3. **D3: what is timed.** "Completes" = from the call of `buildExportBytes` to the bytes written to a file in the application's temporary directory (isolate start-up, the build, the transfer back and the write; the share sheet and the user's choice are not part of it). The test writes and deletes its own file under `Directory.systemTemp`, never anything of the user's.
4. **D4: what is measured on the phone.** All three modes at 61×61 (date-and-time is expected to be the heaviest: 465 ms on the host in ZOD-XLS-005; Tasks 1 and 3 settle which mode is), six runs each (one `cold`, the first of the launch, then five warm). The budget applies to every run, the cold one included. "Mid-range device" is the Galaxy A51 used by ZOD-NFR-004 (Android 13, arm64-v8a).
5. **D5: the gate for criterion 2 as approved before any measurement (decided by the owner; later amended, see "Implementation notes", where the result against both is recorded).** Two parts, both must hold: (a) ZOD-NFR-002's duration rule on each of the build and raster threads, p99 ≤ 16 ms and worst frame ≤ 32 ms, measured with `FrameTimingSummarizer` over the export window; (b) an interval cap: the export window's `worst_interval_ms` (vsyncStart to vsyncStart between consecutive frames) must be ≤ max(33.4 ms, the worst interval of that repetition's own paired baseline), and its `intervals_over_33_4ms` must not exceed the paired baseline's count per second of window (33.4 ms is two display frames; the exception exists so a phone that already misses a vsync while idle does not fail the export for it, and is evaluated per repetition against its own pair, never against another repetition's baseline). Part (b) is what catches a frozen UI thread, because `FrameTimingSummarizer` sees only frames that were drawn. The page under test animates continuously (a rotating widget). The baseline is recorded for comparison and is not itself a gate. The rule is not relaxed here; if it fails, Task 4's diagnosis decides, and the user decides about an exception (the ZOD-NFR-001 precedent was an owner-accepted exception).
6. **D6: the host guard against a regression to the UI isolate** counts timer ticks while the export awaits (a `Timer.periodic` of 1 ms): a synchronous build on the UI isolate lets zero ticks fire during the call, the isolate lets many. It asserts "at least 5 ticks", not a duration, so it does not depend on the speed of the machine.
7. **D7: the phone test needs `shared_export_xlsx` as a dependency of `apps/astro_mobile`.** It is added now as a `dev_dependency` (only the integration test uses it); ZOD-XLS-010 moves it to `dependencies` when the app calls it, and **ZOD-XLS-010 repeats the runtime-closure audit** (`docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`) at that move, since it is the first task that puts the package in the app's runtime closure. No production app code changes in this task.

## Review Focus

1. **Sendability.** The closure passed to `Isolate.run` may capture only sendable values: the input's enum, numbers, and the three text objects (Strings only). Test with non-default Hebrew texts and `rightToLeft: true`, not only the defaults.
2. **Errors cross the isolate.** `ArgumentError` (equal sheet names) must reach the caller as `ArgumentError`, not as a `RemoteError`; a test pins it. `XlsxExportException` cannot occur inside the isolate (only the `SquareSheetInput` constructor throws it, before the call). The reviewer's scratch run on the pinned SDK showed `Isolate.run` keeps the type, so no catch-and-rethrow is planned.
3. **Identical bytes.** The async result equals the synchronous `buildExportWorkbook(...).build()` byte for byte (the ZIP time stamp is fixed), in all three modes at 9×9 and 61×61.
4. **The 3 s figure is the worst of all runs on the phone, cold included**, not the median.
5. **Whether the cost is in building or in ZIP packing** (the stage profile in Task 1 decides where Task 3 looks, and Task 3 may be a no-op).
6. **No claim the phone did not give.** If the phone is not connected, criterion 1 and 2 stay unticked and the record says so (as ZOD-XLS-005 to 007 recorded the owner's pending checks).

## File Structure

- Create: `packages/shared_export_xlsx/lib/src/export/export_bytes.dart`.
- Modify: `packages/shared_export_xlsx/lib/shared_export_xlsx.dart` (one `export` line, after `export_file_name.dart`).
- Create: `packages/shared_export_xlsx/test/export/export_bytes_test.dart`.
- Create: `packages/shared_export_xlsx/test/export/export_stage_timing_test.dart` (a probe, skipped unless `ZODIANN_XLSX_TIMING=1`; prints the stage times).
- Create: `apps/astro_mobile/integration_test/export_budget_test.dart`; modify `apps/astro_mobile/pubspec.yaml` (dev dependency) and the workspace lock.
- Create: `docs/spikes/ZOD-XLS-009-export-performance.md` (figures, method, the owner's rerun command).
- Modify at the end: the task file status and ticked criteria, `docs/development/TASKS.md`, `docs/PROGRESS.md`.
- Modify (notes only, no requirement text): the ZOD-XLS-010 task file Notes (one line: it builds the indeterminate "preparing" bar, calls `buildExportBytes`, moves `shared_export_xlsx` to `dependencies` and repeats the closure audit); `docs/privacy/dependency-audit.md` (line about the member not being a dependency of `apps/astro_mobile` yet: now a dev dependency; the runtime closure re-audit falls to ZOD-XLS-010, not 011) and `docs/licensing/third-party-inventory.md` (the `archive` row: still not in the runtime closure; a dev-only dependency of the app).
- Modify only if Task 3 is needed: `packages/shared_export_xlsx/lib/src/ooxml/workbook.dart` and whatever the profile names.

### Task 1: Stage profile on the host

**Files:** `test/export/export_stage_timing_test.dart`.

- [ ] **Step 1:** Write the probe: for each mode at 61×61, time (a) `buildExportWorkbook`, (b) each public `sheet.toXml(tabSelected:)`, (c) the whole `XlsxWorkbook.build()`, with the ZIP packing reported as `build()` minus the sum of the `toXml` times (an approximation: the part builders are private, so the remaining non-ZIP work is counted in it), (d) the byte count. Skipped unless `ZODIANN_XLSX_TIMING=1`; prints one line per stage. It asserts only that the bytes are non-empty.
- [ ] **Step 2:** Run it with the variable set; record the host figures in the spike record. They name the dominant stage for Task 3. No red/green here (a measurement, not behavior).

### Task 2: `buildExportBytes` on an isolate (TDD)

**Files:** the three code files above.

**Interfaces:**
- Consumes: `buildExportWorkbook`, `XlsxWorkbook.build()`, `SquareSheetInput`, the three text classes.
- Produces: `Future<Uint8List> buildExportBytes(...)`. ZOD-XLS-010 and 011 call it.

- [ ] **Step 1: Write the failing tests** in `test/export/export_bytes_test.dart`:
  - `bytes equal the synchronous build`: for numbers, dates and date-and-time at 9×9 and 61×61, `await buildExportBytes(input, exportedAt: t)` equals `buildExportWorkbook(input, exportedAt: t).build()`. The comparison checks the lengths first and then reports the first differing index (never `expect(bytes, equals(...))` on 100 KB, whose failure prints a huge diff).
  - `texts and direction cross the isolate`: Hebrew texts, custom sheet names and `rightToLeft: true` give the same bytes as the synchronous build.
  - `an invalid sheet name set throws the same type`: `await expectLater(buildExportBytes(input, exportedAt: t, cellListSheetName: 'Square'), throwsA(isA<ArgumentError>()))`, and the thrown error is not a `RemoteError`. An input the file cannot hold is refused by the `SquareSheetInput` constructor before the call (so only the names case reaches the isolate).
  - `the interface isolate stays free (D6)`: start a `Timer.periodic(Duration(milliseconds: 1))` counter, `await buildExportBytes` at 61×61 date-and-time, expect `ticks >= 5`.
- [ ] **Step 2: Run to verify it fails.** `../../.fvm/flutter_sdk/bin/flutter test test/export/export_bytes_test.dart`. Expected: FAIL, `buildExportBytes` is not defined (compile error).
- [ ] **Step 3: Implement** `lib/src/export/export_bytes.dart`: `Isolate.run(() => buildExportWorkbook(...).build())` capturing only the sendable parameters (no `this`, no local function that closes over a non-sendable). Add the barrel line. Doc comment cites EX-5, ARCH-1 and D2.
- [ ] **Step 4: Run to verify it passes.** Same command. Then the **mutation check**: temporarily replace `Isolate.run(f)` by `Future.value(f())`; the tick test must fail (restore afterwards).
- [ ] **Step 5: Regression and static checks.** `flutter test` for the whole package, `flutter analyze`, `dart format --set-exit-if-changed .`, and from the repository root `.fvm/flutter_sdk/bin/dart test test/architecture`.
- [ ] **Step 6: Commit.** `feat(ZOD-XLS-009): build the export bytes on a background isolate`.

### Task 3: Phone measurement (profile build, owner's phone)

**Files:** `apps/astro_mobile/integration_test/export_budget_test.dart`, `apps/astro_mobile/pubspec.yaml`.

- [ ] **Step 1:** Add `shared_export_xlsx` (path, workspace) to the app's `dev_dependencies`; run `flutter pub get` from the repository root; run `test/architecture` (the dependency guards must stay green).
- [ ] **Step 2: Write the test** (modeled on `crossing_year_budget_test.dart` and the frame method of `crossing_stop_performance_test.dart` / `support/square_timing.dart`): for each mode at 61×61, six runs; each times `buildExportBytes` plus writing the bytes to a file under `Directory.systemTemp` (then deletes it); prints `XLS009 <mode> <cold|runN> <ms> ms <bytes> bytes`. It asserts what was computed (bytes begin with the ZIP signature `PK`, the size is above 0, the file reads back the same length), not the time; the verdict is made from the printed figures so one slow run cannot hide the others. A second part is the frame test (method of `crossing_stop_performance_test.dart` and `wheel_drag_performance_test.dart`): `testWidgets(..., semanticsEnabled: false)` with `binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive`, a continuously rotating widget, a 3 s warm-up, then **three repetitions of a pair**: a 3 s baseline (nothing exporting) and an export window that runs from the call of `buildExportBytes` to the file written (D3), using the date-and-time 61×61 export (or the slowest mode if Task 1 or 3 shows another). It prints, for baseline and export, `frame_count`, build and raster p99 and worst, `worst_interval_ms` and `intervals_over_33_4ms`, with a local `_figures` copied from `wheel_drag_performance_test.dart` and changed so the interval threshold is 33,400 µs and the key is `intervals_over_33_4ms` (the existing `_figures` helpers are private and hard-code 25 ms; `support/square_timing.dart` has no interval helper). The frame list of a window is every `FrameTiming` whose vsyncStart lies within [window start − one display frame, window end], including the last frame before the call, so a freeze right at the start is counted. Timings are collected with `addTimingsCallback` as in `wheel_drag_performance_test.dart`, with a 2 s `Future.delayed` after each window so batched timings arrive before `removeTimingsCallback`. If a single export is too short for a meaningful p99, the window is the same export repeated back to back (the file written and deleted between repetitions, inside the window) and counts as one window; the baseline window is then the same length.
- [ ] **Step 3: Build, install and run** under the no-data-loss rules: `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_budget_test.dart` from `apps/astro_mobile`; `aapt dump badging` shows `com.zodiann.app.devicetest`; `adb -s <device id> install -r`; start the app with the phone awake and in front; read `adb logcat -d -s flutter`. The first time the test is red-checked by running the first part with a deliberately too-small asserted size; then restored.
- [ ] **Step 4: Decide from the figures** (the rule is fixed here, before the numbers): criterion 1 is met if the worst of the 18 runs is ≤ 3,000 ms; criterion 2 is met if, in all three repetitions, both parts of D5 hold (durations on both threads, and the interval cap with its exception evaluated against that repetition's paired baseline). If criterion 1 is not met, go to Task 4. If the phone is not connected, record both criteria as pending the phone and finish the rest (Tasks 1, 2, 5).

### Task 4: Optimise only if Task 3 says so

Skipped when criterion 1 is met with the stated rule. Otherwise, in this order, each as its own test-first change that keeps the bytes' content identical (verified by the cached-value audit, the sheet tests and one LibreOffice open of the 61×61 file):

- [ ] The stage profile (Task 1, on the phone if the host does not show the same split) names the dominant stage. The candidates: the ZIP compression level for the large sheet parts (level and size trade-off; the file size is recorded before and after), string building in the sheet writers (avoid repeated concatenation and intermediate lists), and recomputing the same value in several sheets (compute once).
- [ ] A change is kept only if the phone figure moves; each change is committed on its own with its measured effect in the spike record.
- [ ] If no safe change brings the worst run under 3,000 ms, stop and bring the figures to the user: the budget, the file content or the device class is the user's decision, not this plan's.

### Task 5: Documentation

- [ ] **Step 1:** Write `docs/spikes/ZOD-XLS-009-export-performance.md`: method, host stage figures, phone figures (every run), frame figures, the commands (with `<device id>`), what is not verified (iOS; a second device).
- [ ] **Step 2:** Tick a criterion in the task file only if its measured rule is met; set the status Done only when both are ticked, otherwise In Progress with the open criterion named. Update `docs/development/TASKS.md` to match. Do not edit the requirement or criteria text.
- [ ] **Step 3:** Update `docs/PROGRESS.md`: Current Task, Completed Tasks (commands, results and the code head they cover), Technical Decisions (D1, D2, D5, D7 and the hand-off to ZOD-XLS-010: the indeterminate bar), Next Recommended Task, Git State. Commit `docs(ZOD-XLS-009): status and verification record`; push, PR and the PR-link commit follow Section 8 of the workflow after the independent whole-branch review and verification.

## Execution method

Default: sequential and native. The tasks depend on each other (the phone test needs the entry point, the optimisation needs the figures); nothing is independent, so subagent-driven execution is not justified. The mandatory fresh whole-branch review still applies.

## Risks and open items

- **The phone has to be connected** for the two criteria; without it they stay open (Review Focus 6).
- **The frame rule may fail for a reason outside the isolate** (the ZOD-NFR-001 precedent: the cost was building the result rows on the UI thread). Here the result is bytes with no rows, so the expected cost on the UI isolate is the receive and the file write; Task 3's baseline comparison shows it. If the rule fails, the owner decides about an exception; this plan does not relax the rule.
- **`Isolate.run` cannot be cancelled** (D2); acceptable for a build of at most 3 s.
- **Criterion 2 decision (closed 2026-12-28 by an owner-approved exception; not passed, not proven; see `docs/spikes/ZOD-XLS-009-export-performance.md`, "Closure of criterion 2"; the rest of this item is the historical statement of the then-open decision):** the evidence does not demonstrate D5 as approved and does not demonstrate clause (b) of the amendment. The owner decides how criterion 2 is closed: for example a numeric definition of "no worse than idle" with a re-measurement, a different test that can separate the export from idle, or an explicit accepted exception on the recorded figures. None of these is assumed here. A test plan for the second option, a better test that separates the export from idle variability, is in `docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md` (reviewed; only its pilot recorder is built and two pilots were run; the study is left open and not pursued, and the owner's decisions D-A to D-F stay unresolved as history). PR #186 is merged into `main` (merge commit `3af35ef7`); criterion 2 is closed by the owner-approved exception, not by the merge. The indeterminate bar belongs to ZOD-XLS-010 (D2), decided by the owner.
- No unmerged dependency: ZOD-XLS-003, 005, 006 and 007 are merged (PR #185, the naming task, is merged too).

## Plan review

### Round 1 (comprehensive)

Verdict: needs user decision (D2 and D5 only). No Critical finding. The reviewer verified the isolate claims with a scratch run on the pinned SDK (`ArgumentError` keeps its type through `Isolate.run`; a 1 ms timer ticked 23 times during a 300 ms job; the `Future.value(f())` mutation gives 0 ticks) and that the D7 dev dependency passes every `test/architecture` guard.

- **I1 (Important), D5 gated only drawn-frame durations, so a frozen UI thread could pass:** applied. D5 now has an interval cap (no gap over 33.4 ms unless the baseline shows it) next to the NFR-002 duration rule.
- **I2 (Important), the frame test was underspecified:** applied. `fullyLive` policy, `semanticsEnabled: false`, three baseline and export pairs, the baseline is a reference, the window runs from the call to the file written, the printed figures are listed.
- **M1, error propagation wording and the unneeded rethrow fallback:** applied (Review Focus 2, Task 2 Step 3).
- **M2, stale wording ("the probe needs the entry point"; "the heaviest"):** applied.
- **M3, Task 1 stage split:** applied (public `toXml` times and the whole `build()`; the ZIP time is the difference, stated as approximate).
- **M4, documents that go stale with D7** (`docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`): applied (File Structure; the closure audit is ZOD-XLS-010's).
- **M5, large byte comparison:** applied (lengths first, then the first differing index).
- **M6, concrete assertion for the error test:** applied.
- **D2 (needs user decision), who builds the indeterminate bar:** decided by the owner: ZOD-XLS-010; a Note goes to its task file.
- **D5 (needs user decision), what "no dropped frames" gates on:** decided by the owner: the NFR-002 durations plus the interval cap, fixed before any measurement.

### Round 2 (focused)

Verdict: approve after corrections. No Critical finding and no owner decision. Round 1 findings I1, I2, M1 to M6 confirmed resolved in design.

- **I3 (Important), "the same `_figures` helper" does not exist as shared code** (private copies, hard-coded 25 ms, and a window list that misses a freeze right at its start): applied. Task 3 Step 2 now specifies a local copy with 33,400 µs and `intervals_over_33_4ms`, the window including the last frame before the call, and the timings collection with a 2 s wait.
- **I4 (Important), the baseline exception in D5(b) was ambiguous** (which baseline, what cap, absent from Step 4): applied. The cap is max(33.4 ms, the paired baseline's worst interval), the over-cap count must not exceed the paired baseline's per second, evaluated per repetition; Step 4 says the same. This only makes the owner's decision ("unless the baseline shows the same") precise.
- **M7 ("probe" for the phone test) and M9 (a repeated export counts as one window):** applied.
- **Noted, not a plan change:** the ZOD-XLS-010 Note (the indeterminate bar) and the two stale-document edits are scheduled in File Structure and are done in Task 5 / at implementation, before the PR.

Two rounds are used; nothing is left open for a third.

## Implementation notes

- **Owner amendment of D5 (2026-12-28):** after the phone diagnosis (18 real-export pairs: raster p99 over 16 ms in 9 windows against 8 idle, gaps over 33.4 ms in 4 against 4) the owner chose to judge criterion 2 on (a) the **build (UI) thread** meeting ZOD-NFR-002's rule in every export window (p99 at most 16 ms, worst at most 32 ms) and (b) the **raster thread and the frame gaps being no worse than the idle windows across all pairs**. The amendment set no numeric meaning for "no worse" and did not change the 33.4 ms cap or the NFR-002 thresholds, which stay as D5 states them. It is **not** an accepted exception (the plan reserves that for an explicit owner approval, which has not been given) and it does not make criterion 2 passed.
- **Result against D5 as approved (24 real-export pairs, 18 of them seen by the owner when amending):** both parts held in 9 of 24 pairs (part (a) in 10, part (b) in 19) and the plan requires them in every repetition, so D5 was not met as measured; it is recorded as **not demonstrated**, because 18 of the 24 windows used the late window start (part (b) cannot be shown from them) and the idle windows alone meet part (a) in only 12 of 24, which the test cannot attribute to the export. Raster p99 over 16 ms in 14 of 24 export windows against 11 of 24 idle ones, and higher with the export in 15 of 24 pairs; 6 of 24 export windows (and 6 of 24 idle) exceed the 33.4 ms cap.
- **Result against the amendment:** clause (a), the UI thread, **passed** (all 24 export windows: build p99 at most 12.6 ms, worst at most 22.7 ms). Clause (b), the raster thread and the gaps against idle, **not demonstrated**: the figures are inconclusive (no threshold; 24 pairs; the export raises the raster p99 in 15 of 24 pairs and fails its limit in 14 against 11). The figures do not support saying the failures are conclusively the phone's noise floor, that raster and gaps are "no worse than idle", or that criterion 2 is met under the amended gate.
- **Status:** criterion 1 Passed; criterion 2 **not demonstrated by the measurements and closed by an owner-approved exception (task Done)**. The historical owner decisions are listed under "Risks and open items". Evidence: `docs/spikes/ZOD-XLS-009-evidence/` (raw logs, scripts and per-window results; the excluded launch L1 is explained there).
- **Ruling (Task 4 not run):** the slowest of 54 time runs was 1,010 ms, so no optimisation was needed.
- **Ruling (test variants):** the phone test gained `XLS009_VARIANTS` (`export`, `spin`, `bytes`), `XLS009_PAIRS` and `XLS009_SKIP_TIME` defines for the diagnosis; the defaults reproduce the plan's test.
- **Ruling (logcat):** `logcat -d` lost lines on this phone; the run records are captured to a file while the test runs.
- **Ruling (window start, found in the whole-branch review):** the frame window began at the engine's frame time, which is the vsync target and one frame after the frame's `vsyncStart`, so the last frame before the call was dropped. It now starts 20 ms earlier and the whole test was rerun on the phone (launch L6, "launch 3" in the spike record). **Only those last six pairs use the corrected start**; the other 18 export windows (L2 to L5) began one frame late and could have missed a freeze at the call. The earlier launch L1 (a different test version) is excluded; see the evidence README.
