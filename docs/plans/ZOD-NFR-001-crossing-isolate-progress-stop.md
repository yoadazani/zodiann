# ZOD-NFR-001 Crossing computation: progress and a real Stop — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential). The tasks share interfaces and files; none is independent, so subagent-driven execution is not justified. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The degree-crossings search keeps running in a background isolate (ARCH-1), shows a progress toast with Stop while it is long, and Stop kills the isolate.

**Architecture:** `queryCrossings` gets an optional per-body progress callback (pure, isolate-safe). A small cancellable isolate runner replaces `Isolate.run` (which returns no handle): `Isolate.spawn` plus a `ReceivePort`, progress and result as messages, `Isolate.kill(priority: immediate)` to stop. `CrossingSearch` owns the running search and its cancellation; a `CrossingProgressReporter` shows the ZOD-UI-011 toast after a delay and always ends it. The feature package receives the toast controller by injection; the app binds it.

**Tech Stack:** Dart 3 `dart:isolate`, Riverpod, the existing `ZodiannToastController` (`shared_ui`), ARB strings (EN, HE).

**Spec:** `assets/zodiann-specification.md` ARCH-1 (line 549), NFR-P3 (line 611); task file `docs/development/performance-accessibility-reliability/ZOD-NFR-001-move-crossing-table-computation-to-a-background-isolate.md` (Notes of 2026-11-29, 2026-12-07, 2026-12-17); design `design-reference/zodiann/MASTER.md` lines 316-317 and `_source/components.html` line 182 (the "Computing crossings … 18%" toast with Stop).

## Global Constraints

- ARCH-1: heavy computation never on the UI thread, in a separate isolate. ARCH-2: `astro_core` is pure Dart, no Flutter, no `dart:ui`.
- NFR-P3: a long-range crossing table does not block the interface and the user sees progress. Maximum range is `CrossingQuery.maxSpan` = 3660 days; the default body filter is "all except the Moon".
- Criterion 2: Stop kills the isolate computation, not just the toast.
- A feature package cannot import the app (`apps/astro_mobile`); it receives the toast controller by injection.
- Toast contract (ZOD-UI-011): end the handle on every path (`try`/`finally`); an active toast has no timeout and the user cannot dismiss it; Stop is drawn disabled after one tap, so the code must update or dismiss the handle itself; progress is determinate, 0 to 1; throttling is the caller's.
- Results are derived and never persisted (DATA-2). New user-facing strings go in `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`, with copy approved by the owner (Decisions D4).
- Swiss library calls are serialized by a lock in the C layer, and `Isolate.kill` takes effect when a native call returns, so a killed isolate never holds the lock.
- Host tests run one package at a time (low memory); the pinned SDK is called by path (see memory notes). The device check uses the physical phone only and must not overwrite or remove the installed app without approval.

## Decisions (this plan; items marked [call] need the owner's approval)

- **D1 Cancellation mechanism:** `Isolate.spawn` with one `ReceivePort` (messages: progress `double`, result, error), `onExit` and `onError` on the same port, `errorsAreFatal: true`. Stop = `isolate.kill(priority: Isolate.immediate)`, close the port, complete the run's result with `CrossingRunCanceled`.
- **D2 Progress granularity [call]:** per body, `done / total` (up to 10 steps for "all except the Moon"; a single body has only 0 and 1). Matches the ZOD-CRS-004 note; per-segment progress would change the solver and is not done. Bodies cost unequally, so the bar is uneven. Accepted unless the owner wants finer progress.
- **D3 When the toast shows [call]:** only if the search is still running after **600 ms** (a constant in the reporter), so the default query on opening the panel and fast filter changes show no toast. Progress updates are throttled to at most one per 100 ms. The delay and throttle are the plan's choice, not the spec's.
- **D4 Copy [call]:** three new strings. `crossingsComputingToast`: "Computing crossings… {percent}%" (the sheet's "Computing crossings for 10 years, 18%" is not used: the range length would need a years string); `crossingsStop`: "Stop"; `crossingsStopped`: "Stopped. Change the filters or dates to compute again." Hebrew written by the implementer and shown to the owner for approval, as in ZOD-NFR-014/017. The existing `crossingsComputing` stays as the inline message.
- **D5 Stop outcome:** the toast is dismissed (not turned into a "canceled" toast) and the results area shows `crossingsStopped` as an announced line (live region, like the existing messages). No rows from a stopped query are ever shown. Finish and failure also dismiss the toast; the inline area already says the result or the failure.
- **D6 Superseded and abandoned queries:** a new `request` cancels the running isolate and starts the newest query at once (replaces "remember only the newest next one"). `dispose` (the panel leaves the screen) cancels the run and ends the toast. Two isolates may briefly overlap (the old one dies at its next Dart safepoint); the Pluto cache is already filled at startup and Swiss calls are locked, so this is safe.
- **D7 Injection:** `wheelToastControllerProvider` (feature_wheel, unbound throws, like `wheelCrossingSearchProvider`); the app binds it to `toastControllerProvider`. The stop and progress callbacks never cross the isolate boundary.
- **D8 No range cutting:** the query is not split into several isolate calls, so the shared-instant duplicate duty from ZOD-CRS-004 does not arise.
- **D9 Out of scope:** NFR-004 (timing budget), export (ZOD-XLS-013), the Square screen (it has no crossing table).

## Review Focus

- Stop tapped twice, or at the instant the result arrives: one cancel, the toast is gone, no stale rows. Test in Task 3 and 4.
- A filter change while a query runs: the old isolate is killed, only the newest answer shows, one toast at most. Task 3.
- The panel is disposed (navigate away) while computing: isolate killed, toast gone, no `setState` after dispose. Tasks 3 and 4.
- The isolate throws or dies without an answer: the search shows the failure line and the toast is dismissed. Tasks 2 and 3.
- Reduced motion, 2.0 text scale and Hebrew (RTL) with the toast and the stopped line: no overflow (the toast widget is tested in ZOD-UI-011; here the strings only). Task 4.

---

### Task 1: Per-body progress in `queryCrossings`

**Files:**
- Modify: `packages/astro_core/lib/src/crossings/query_crossings.dart`
- Test: `packages/astro_core/test/crossings/query_crossings_test.dart`

**Interfaces:**
- Produces: `queryCrossings(EphemerisPort port, CrossingQuery query, {LeapSecondTable? leapSeconds, void Function(int done, int total)? onBodyDone})`. `onBodyDone` is called after each body finishes successfully, with `done` from 1 to `total` = `query.bodies.included.length`. Not called for a rejected query, and not for the body that fails or after it. Existing callers are unchanged.

- [ ] **Step 1: Write failing tests** in `query_crossings_test.dart`: (a) all-except-Moon over a short range calls `onBodyDone` 10 times with `(1,10)` … `(10,10)`, in order, and the rows equal those of a call without the callback; (b) a rejected range calls it zero times; (c) a failing body (use the existing failing-port support in `query_crossings_failures_test.dart`) stops the calls at the bodies before it.
- [ ] **Step 2: Run** `dart test test/crossings/query_crossings_test.dart` in `packages/astro_core`. Expected: FAIL (no such parameter).
- [ ] **Step 3: Implement** the parameter and the call after `rows.addAll(...)`. Document it in the dartdoc, including that the callback runs in the computing isolate.
- [ ] **Step 4: Run** the two crossing test files and `dart analyze`. Expected: PASS, clean.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-001): report per-body progress from queryCrossings`.

### Task 2: A cancellable isolate runner

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_run.dart`
- Modify: `packages/feature_wheel/lib/src/crossings/crossing_search_provider.dart`, `packages/feature_wheel/lib/feature_wheel.dart` (export)
- Test: `packages/feature_wheel/test/crossings/crossing_run_test.dart`

**Interfaces:**
- Produces:
  - `abstract interface class CrossingRun { Future<CrossingQueryResult> get result; void cancel(); }`. `result` completes with the answer, or with an error; after `cancel()` it completes with error `CrossingRunCanceled` and never hangs. `cancel()` after completion is a no-op and may be called repeatedly.
  - `final class CrossingRunCanceled implements Exception`.
  - `CrossingRun startCrossingIsolate(CrossingQueryResult Function(void Function(double fraction) onProgress) compute, {void Function(double fraction)? onProgress})`: spawns an isolate that runs `compute`, forwarding each fraction to the caller's `onProgress` on the calling isolate. `compute` is sent to the isolate: it may capture only sendable values.
  - `typedef WheelCrossingSearch = CrossingRun Function(CrossingQuery query, void Function(double fraction) onProgress)` replacing the current `Future`-returning typedef.

- [ ] **Step 1: Write failing tests** (`crossing_run_test.dart`, plain `test`, real isolates): (a) a `compute` returning a `CrossingQuerySuccess` after calling `onProgress(0.5)` yields that result and the progress value; (b) `compute` that throws makes `result` fail with that error text, no hang; (c) `cancel()` mid-run completes `result` with `CrossingRunCanceled` within 1 s; (d) **the isolate really stops**: `compute` appends a byte to a temp file path (a captured `String`) every 20 ms forever; after `cancel()` and a 300 ms wait, the file's length no longer grows over a further 300 ms (the test deletes the file afterwards); (e) `cancel()` twice and after completion does nothing and does not throw; (f) after `cancel()` no further `onProgress` calls arrive.
- [ ] **Step 2: Run** `flutter test test/crossings/crossing_run_test.dart` in `packages/feature_wheel`. Expected: FAIL (file missing).
- [ ] **Step 3: Implement** `startCrossingIsolate` per D1. The isolate entry is a top-level function taking one record (`SendPort`, `compute`); it catches every throw and sends it as text, then exits. Port messages are distinguished by type (`double` progress, `CrossingQueryResult` result, `List` error from `onError`, `null` from `onExit`); an exit with no result completes `result` with a `StateError`. Close the port on every end path. Check `test/architecture` guards for a ban on `dart:isolate` in feature packages and extend an allowance only for this file if one exists.
- [ ] **Step 4: Change the typedef** in `crossing_search_provider.dart` and update its doc. (Compile errors in tests and the app are fixed in Tasks 3 and 5.)
- [ ] **Step 5: Run** the new test file; PASS. Commit `feat(ZOD-NFR-001): cancellable crossing isolate runner`.

### Task 3: `CrossingSearch` owns the run and can stop it

**Files:**
- Modify: `packages/feature_wheel/lib/src/crossings/crossing_search.dart`, `packages/feature_wheel/test/support/screen_harness.dart`, `packages/feature_wheel/test/support/crossings_harness.dart` (adapt fakes to the new typedef)
- Test: `packages/feature_wheel/test/crossings/crossing_search_test.dart`

**Interfaces:**
- Consumes: `WheelCrossingSearch`, `CrossingRun` (Task 2).
- Produces: `CrossingSearch(this._run)`; new state `CrossingSearchStopped` (a `const` subclass of `CrossingSearchState`); `double get progress` (0 to 1 of the running query, 0 when idle); `void stop()` (cancels the running query, state becomes `CrossingSearchStopped`; no-op when nothing runs); `request(query)` cancels any running query and starts the new one immediately; `dispose()` cancels the run. `CrossingSearch` is still a `ChangeNotifier`; progress changes notify.

- [ ] **Step 1: Write failing tests** with a fake `WheelCrossingSearch` returning a controllable `CrossingRun` (a completer, a `cancelCount`, and a way to push progress): (a) progress values reach `progress` and notify; (b) `stop()` while running calls `cancel()` once, state is `CrossingSearchStopped`, a later result from the fake is ignored; (c) `stop()` twice, and `stop()` after done, change nothing; (d) `request` while running cancels the old run, starts the new one at once, and only the newest answer is shown; (e) the old run's late progress does not change `progress`; (f) an error result gives `CrossingSearchError`, a `CrossingRunCanceled` error caused by our own cancel does not; (g) `dispose()` while running cancels once and no notification follows.
- [ ] **Step 2: Run** the file; FAIL.
- [ ] **Step 3: Implement.** Each run gets a generation number; a result, error or progress from an older generation is dropped. Remove the `_next`/`_running` queue.
- [ ] **Step 4: Fix** the harnesses so `flutter test test/crossings` compiles; run `crossing_search_test.dart` and the whole `test/crossings` folder; PASS.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-001): stop and supersede a running crossing search`.

### Task 4: The progress toast, injection and the panel

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_progress_reporter.dart`, `packages/feature_wheel/lib/src/crossings/crossing_toast_provider.dart` (`wheelToastControllerProvider`)
- Modify: `packages/feature_wheel/lib/src/crossings/wheel_crossings_panel.dart`, `packages/feature_wheel/lib/feature_wheel.dart`, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (and the generated localizations as the repo does), `test/architecture/wheel_single_provider.dart` (add the new named injection provider if the guard lists them)
- Test: `packages/feature_wheel/test/crossings/crossing_progress_reporter_test.dart`, `packages/feature_wheel/test/crossings/wheel_crossings_panel_test.dart`

**Interfaces:**
- Consumes: `CrossingSearch` (`state`, `progress`, `stop()`), `ZodiannToastController`, `ZodiannToastSpec.computing`.
- Produces: `final class CrossingProgressReporter { CrossingProgressReporter({required ZodiannToastController toasts, required String Function(int percent) message, required String stopLabel, required VoidCallback onStop, Duration delay = const Duration(milliseconds: 600), Duration throttle = const Duration(milliseconds: 100)}); void started(); void progressed(double fraction); void ended(); }`. `started` arms the delay timer; after it elapses and the search is still running, one toast is shown; `progressed` updates it (throttled); `ended` cancels the timer and dismisses the handle if any; every method is safe to call in any order and after `ended`. `wheelToastControllerProvider`: `Provider<ZodiannToastController>`, unbound throws a `StateError` naming the binding site.
- Strings: `crossingsComputingToast(int percent)`, `crossingsStop`, `crossingsStopped` (D4).

- [ ] **Step 1: Write failing reporter tests** (`fakeAsync`): no toast before 600 ms, one toast after; `ended` before 600 ms shows none; progress updates are throttled and the message carries the rounded percent; `ended` dismisses (`handle.isActive` false); `onStop` is called on a tap of Stop (use `controller.fireAction`); a second `started` after `ended` works; **a thrown error between `started` and `ended` that the caller reports through `ended` in a `finally` leaves no toast** (assert via the panel test below).
- [ ] **Step 2: Write failing panel tests** (pump the panel with a fake search from Task 3's harness and a real `ZodiannToastController` override): (a) a query slower than 600 ms shows a toast with Stop, a faster one none; (b) tapping Stop cancels the fake run, the toast is gone, the area shows `crossingsStopped` in a live region, no rows; (c) the result arriving ends the toast; (d) a failure ends the toast and shows `crossingsFailed`; (e) disposing the panel while computing cancels the run and ends the toast; (f) a filter change while computing leaves at most one toast; (g) the Hebrew locale builds the new strings without overflow at text scale 2.0.
- [ ] **Step 3: Run** both files; FAIL.
- [ ] **Step 4: Implement** the reporter, the provider, the ARB strings (EN and HE; run the localization generator the repo uses and the missing-key test ZOD-L10-014), and the panel wiring: the panel's `CrossingSearch` listener drives `started` (state computing), `progressed` (progress), `ended` (done, error, stopped) in a `try/finally`-safe way; `_Message` shows `crossingsStopped` for `CrossingSearchStopped`; dispose ends the reporter before the search.
- [ ] **Step 5: Run** the two test files plus `flutter analyze` in `feature_wheel`; PASS. Commit `feat(ZOD-NFR-001): crossing progress toast with Stop`.

### Task 5: App wiring

**Files:**
- Modify: `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`, `apps/astro_mobile/lib/src/bootstrap.dart` (or wherever `bootstrapOverrides` assembles overrides), `apps/astro_mobile/test/di/crossing_search_wiring_test.dart`, `apps/astro_mobile/test/navigation/wheel_route_test.dart`, `test/architecture/*` as the guards require
- Test: `apps/astro_mobile/test/di/crossing_search_wiring_test.dart`

**Interfaces:**
- Consumes: `startCrossingIsolate`, `queryCrossings(..., onBodyDone:)`, `toastControllerProvider`.
- Produces: `wheelCrossingSearchProvider` bound to `(query, onProgress) => startCrossingIsolate((report) => queryCrossings(<port built inside>, query, leapSeconds: …, onBodyDone: (done, total) => report(done / total)), onProgress: onProgress)` with the existing port construction (`SupportedRangeEphemeris` over Swiss or backup). `wheelToastControllerProvider.overrideWith((ref) => ref.watch(toastControllerProvider))`.

- [ ] **Step 1: Adapt and extend the wiring tests**: the existing assertions (primary, backup, no source, failing source, Pluto cache) now read `.result`; add (a) a multi-body query over a fake source reports increasing progress ending at 1.0 before the result; (b) `cancel()` on a long fake-source query (a source that sleeps per call) completes `result` with `CrossingRunCanceled` and the source stops being asked (the isolate-side count cannot be read, so assert by the wall-clock bound: the result returns within 1 s while the uncancelled query would take longer); (c) `wheelToastControllerProvider` resolves to the same controller as `toastControllerProvider` in one container.
- [ ] **Step 2: Run** `flutter test test/di` in `apps/astro_mobile`; FAIL.
- [ ] **Step 3: Implement** the binding; delete `_searchInIsolate` and the `dart:isolate` import if now unused; keep the comment that the closure holds only sendable values.
- [ ] **Step 4: Fix** `wheel_route_test.dart` and any other override site; run, one package at a time: `apps/astro_mobile` `flutter test` (full), `flutter analyze`, `dart test test/architecture` at the repo root, `dart run melos run lint`. Expected: all exit 0.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-001): bind the cancellable crossing search and the toast`.

### Task 6: Device check, review gate, documentation

**Files:**
- Create: `docs/spikes/ZOD-NFR-001-crossing-isolate-check.md` (the measured result)
- Modify (only after verification): the task file (criteria, Notes), `docs/development/TASKS.md`, `docs/PROGRESS.md`

- [ ] **Step 1: Device check, NFR-P3 and criterion 2** on the physical phone, profile build, following the method recorded in `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md` (read it first; reuse its drag script and frame-timing capture). Use `-d <device id>`; install only as the separate test application id used before (`com.zodiann.app.devicetest`), never over the installed app. Cases: (1) the maximum range, all bodies except the Moon, a drag gesture in parallel: frame rate and the longest gap against the NFR-002 thresholds; the toast appears, its percent rises, the page stays responsive; (2) Stop during case 1: the toast disappears, the stopped line shows, and CPU of the app drops (record `adb shell top` or the profile timeline showing the isolate ended); (3) a second search right after Stop returns correct rows. Record counts, thresholds and misses plainly; do not pass a miss silently.
- [ ] **Step 2: Whole-branch review** with `requesting-code-review` (fresh reviewer); fix Critical and Important findings test-first.
- [ ] **Step 3: Verify** with `verification-before-completion`: `melos run lint`, `melos run test` per package (low memory: one package at a time, after an interruption rerun only what is left), `dart test test/architecture`; record commands, results and the head commit.
- [ ] **Step 4: Update documentation:** tick criteria 1 and 2 only if Step 1 supports them; add the closing note to the task file; set the status in `TASKS.md`; update `PROGRESS.md` (Completed Tasks, Current Task, Next Recommended Task: ZOD-NFR-004 now has both dependencies, Git State, Technical Decisions D1 to D7 and an Architecture Conventions line: crossing work runs through `startCrossingIsolate`; every caller of a computing toast ends its handle in `finally`). Keep approval history out of the docs.
- [ ] **Step 5: Commit** `docs(ZOD-NFR-001): record the verification`, push the branch, open the PR (never merge without approval).

## Risks

- Killing an isolate that is inside a long native Swiss call waits for the call to return; calls are short (one position), so the delay is milliseconds. The device check measures it.
- Coarse progress: a single-body query shows 0 then done; the toast still appears for slow ones only.
- The Hebrew copy is mine until approved.
- The device check needs the physical phone; if it is unavailable, criteria 1 and 2 stay open and the task stays In Progress.
