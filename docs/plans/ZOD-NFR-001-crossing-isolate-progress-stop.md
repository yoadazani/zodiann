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
- Results are derived and never persisted (DATA-2). New user-facing strings go in `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`, with the copy in D4.
- Commands: call the pinned SDK by path (`<pinned SDK>/bin/flutter`, `<pinned SDK>/bin/dart`, as in `docs/plans/ZOD-UI-011-toast-feedback-component.md` line 17), not the FVM launcher; architecture tests run with `dart test test/architecture` from the repo root, never `flutter test`.
- Swiss library calls are serialized by a lock in the C layer, and `Isolate.kill` takes effect when a native call returns, so a killed isolate never holds the lock.
- Host tests run one package at a time (low memory); the pinned SDK is called by path (see memory notes). The device check uses the physical phone only and must not overwrite or remove the installed app without approval.

## Decisions

- **D1 Cancellation mechanism (a justified deviation from ARCH-1's `Isolate.run` wording, recorded as a Technical Decision):** ARCH-1 and the task description say `Isolate.run`; `Isolate.run` returns no handle, so it cannot satisfy criterion 2 (the task Note of 2026-11-29 says the same). This plan uses `Isolate.spawn` with one `ReceivePort` (messages: progress `double`, result, error), `onExit` and `onError` on the same port, `errorsAreFatal: true`. Stop = `isolate.kill(priority: Isolate.immediate)`, close the port, complete the run's result with `CrossingRunCanceled`.
- **D2 Progress granularity:** per body, `done / total` (up to 10 steps for "all except the Moon"; a single body has only 0 and 1). Matches the ZOD-CRS-004 note; per-segment progress would change the solver and is not done. Bodies cost unequally, so the bar is uneven.
- **D3 When the toast shows:** only if the search is still running after **600 ms** (a constant in the reporter), so the default query on opening the panel and fast filter changes show no toast. Progress updates are throttled to at most one per 100 ms. The delay and throttle are the plan's choice, not the spec's.
- **D4 Copy:** `crossingsComputingToast`: EN "Computing crossings… {percent}%", HE "מחשב חציות… {percent}%" (superseded by the owner-approved wording as shipped: "מחשבים מעברים… {percent}%", "עצירה", "החישוב בוטל. שנו את המסננים או התאריכים כדי לחשב שוב.") (the sheet's "Computing crossings for 10 years, 18%" is not used: the range length would need a years string); `crossingsStop`: EN "Stop", HE "עצור"; `crossingsCanceled`: EN "Computation canceled. Change the filters or dates to compute again.", HE "החישוב בוטל. שנה את המסננים או התאריכים כדי לחשב שוב." (the English matches the Hebrew). The existing `crossingsComputing` stays as the inline message while computing.
- **D5 Stop outcome:** Stop turns the existing progress toast into the ZOD-UI-011 `canceled` terminal toast (`ZodiannToastSpec.canceled`: `crossingsCanceled` text and a dismiss label). It stays until the user dismisses it. **No separate inline status message:** after Stop the results area shows the filters only, with no rows, no counter and no message. Finish and failure (and a superseding request or the panel's disposal) dismiss the toast; the inline area already says the result or the failure. One more string, `toastDismiss` ("Dismiss" / "סגור"), is the canceled toast's dismiss label; no existing string fits, and its copy is shown with the result. Repeated Stops leave several canceled toasts, one per Stop; accepted, the controller has no cap.
- **D6 Superseded and abandoned queries:** a new `request` cancels the running isolate and starts the newest query at once (replaces "remember only the newest next one"). `dispose` (the panel leaves the screen) cancels the run and ends the toast. Two isolates may briefly overlap (the old one dies at its next Dart safepoint); the Pluto cache is already filled at startup and Swiss calls are locked, so this is safe.
- **D7 Injection:** `wheelToastControllerProvider` (feature_wheel, unbound throws, like `wheelCrossingSearchProvider`); the app binds it to `toastControllerProvider`. The stop and progress callbacks never cross the isolate boundary.
- **D8 No range cutting:** the query is not split into several isolate calls, so the shared-instant duplicate duty from ZOD-CRS-004 does not arise.
- **D9 Out of scope:** NFR-004 (timing budget), export (ZOD-XLS-013), the Square screen (it has no crossing table).

## Review Focus

- Stop tapped twice, or at the instant the result arrives: one cancel, the toast is gone, no stale rows. Test in Task 3 and 4.
- A filter change while a query runs: the old isolate is killed, only the newest answer shows, one toast at most. Task 3.
- The panel is disposed (navigate away) while computing: isolate killed, toast gone, no `setState` after dispose. Tasks 3 and 4.
- The isolate throws or dies without an answer: the search shows the failure line and the toast is dismissed. Tasks 2 and 3.
- Reduced motion, 2.0 text scale and Hebrew (RTL) with the progress and the canceled toast: no overflow (the toast widget is tested in ZOD-UI-011; here the strings only). Task 4.

---

### Task 1: Per-body progress in `queryCrossings`

**Files:**
- Modify: `packages/astro_core/lib/src/crossings/query_crossings.dart`
- Test: `packages/astro_core/test/crossings/query_crossings_test.dart`

**Interfaces:**
- Produces: `queryCrossings(EphemerisPort port, CrossingQuery query, {LeapSecondTable? leapSeconds, void Function(int done, int total)? onBodyDone})`. `onBodyDone` is called after each body finishes successfully, with `done` from 1 to `total` = `query.bodies.included.length`. Not called for a rejected query, and not for the body that fails or after it. Existing callers are unchanged.

- [ ] **Step 1: Write failing tests** in `query_crossings_test.dart`: (a) all-except-Moon over a short range calls `onBodyDone` 10 times with `(1,10)` … `(10,10)`, in order, and the rows equal those of a call without the callback; (b) a rejected range calls it zero times; (c) a failing body (use the existing failing-port support in `query_crossings_failures_test.dart`) stops the calls: the callback runs once for each body before it in `Body` order and never for it (confirm the count against the `Body` enum and assert that number).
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

- [ ] **Step 1: Write failing tests** (`crossing_run_test.dart`, plain `test`, real isolates): (a) a `compute` returning a `CrossingQuerySuccess` after calling `onProgress(0.5)` yields that result and the progress value; (b) `compute` that throws makes `result` fail with that error text, no hang; (c) `cancel()` mid-run completes `result` with `CrossingRunCanceled` within 1 s; (d) **the isolate really stops**: `compute` appends a byte to a temp file path (a captured `String`) every 20 ms forever; after `cancel()` and a 300 ms wait, the file's length no longer grows over a further 300 ms (the test deletes the file afterwards); every `compute` is built by a top-level helper function (never in a test body or `setUp`, whose closure context may hold unsendable objects); (e) `cancel()` twice and after completion does nothing and does not throw; (f) after `cancel()` no further `onProgress` calls arrive.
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
- Produces: `CrossingSearch(this._run)`; new state `CrossingSearchStopped` (a `const` subclass of `CrossingSearchState`); `double get progress` (0 to 1 of the running query, 0 when idle); `int get runId`, which changes on every `request` (the first one included) and is how the panel tells one run from the next, because the first request and a request made while another runs leave the state `Computing` and `_show` ignores an identical state; `void stop()` (cancels the running query, state becomes `CrossingSearchStopped`; no-op when nothing runs); `request(query)` cancels any running query, starts the new one immediately, increments `runId`, resets `progress` to 0 and **always notifies**; `dispose()` cancels the run. `CrossingSearch` is still a `ChangeNotifier`; progress changes notify.

- [ ] **Step 1: Write failing tests** with a fake `WheelCrossingSearch` returning a controllable `CrossingRun` (a completer, a `cancelCount`, and a way to push progress): (a) progress values reach `progress` and notify; (b) `stop()` while running calls `cancel()` once, state is `CrossingSearchStopped`, a later result from the fake is ignored; (c) `stop()` twice, and `stop()` after done, change nothing; (d) `request` while running cancels the old run, starts the new one at once, and only the newest answer is shown; (e) the old run's late progress does not change `progress`; (f) an error result gives `CrossingSearchError`, a `CrossingRunCanceled` error caused by our own cancel does not; (g) `dispose()` while running cancels once and no notification follows; (h) the first request and a request while another runs each change `runId` and notify.
- [ ] **Step 2: Run** the file; FAIL.
- [ ] **Step 3: Implement.** Each run gets a generation number; a result, error or progress from an older generation is dropped. Remove the `_next`/`_running` queue.
- [ ] **Step 4: Fix** the harnesses so `flutter test test/crossings` compiles; run `crossing_search_test.dart` and the whole `test/crossings` folder; PASS.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-001): stop and supersede a running crossing search`.

### Task 4: The progress toast, injection and the panel

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_progress_reporter.dart`, `packages/feature_wheel/lib/src/crossings/crossing_toast_provider.dart` (`wheelToastControllerProvider`)
- Modify: `packages/feature_wheel/lib/src/crossings/wheel_crossings_panel.dart`, `packages/feature_wheel/lib/feature_wheel.dart`, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (and the generated localizations as the repo does), `test/architecture/wheel_single_provider.dart` (add `wheelToastControllerProvider` with a reason to the `injectionProviders` map at lines 43-57, or the single-provider guard fails), `packages/feature_wheel/test/support/crossings_harness.dart` (both `ProviderScope` override lists) and `screen_harness.dart` (override `wheelToastControllerProvider` with a real `ZodiannToastController`, exposed to tests)
- Test: `packages/feature_wheel/test/crossings/crossing_progress_reporter_test.dart`, `packages/feature_wheel/test/crossings/wheel_crossings_panel_test.dart`

**Interfaces:**
- Consumes: `CrossingSearch` (`state`, `progress`, `stop()`), `ZodiannToastController`, `ZodiannToastSpec.computing`.
- Produces: `final class CrossingProgressReporter { CrossingProgressReporter({required ZodiannToastController toasts, required String Function(int percent) message, required String stopLabel, required String canceledMessage, required String dismissLabel, required VoidCallback onStop, Duration delay = const Duration(milliseconds: 600), Duration throttle = const Duration(milliseconds: 100)}); void started(); void progressed(double fraction); void canceled(); void ended(); }`. `canceled` updates the shown toast to `ZodiannToastSpec.canceled(message: canceledMessage, dismissLabel: dismissLabel)` and forgets the handle, so the user alone dismisses it and a later `ended` or `started` never touches it; with no toast shown (the timer still armed) it only cancels the timer. It also cancels the delay timer and any pending throttled update, so no later update can overwrite the canceled toast. `started` arms the delay timer (called while a toast is shown it keeps that toast and resets it to 0%; called while the timer is armed it re-arms the timer; it never creates a second handle); after it elapses and the search is still running, one toast is shown; `progressed` updates it (throttled); `ended` cancels the timer and dismisses the handle if any; every method is safe to call in any order and after `ended`. `wheelToastControllerProvider`: `Provider<ZodiannToastController>`, unbound throws a `StateError` naming the binding site.
- Strings: `crossingsComputingToast(int percent)`, `crossingsStop`, `crossingsCanceled`, `toastDismiss` (D4, D5).

- [ ] **Step 1: Write failing reporter tests** (`fakeAsync`): no toast before 600 ms, one toast after; `ended` before 600 ms shows none; progress updates are throttled and the message carries the rounded percent; `ended` dismisses (`handle.isActive` false); `progressed(0.5)` inside the throttle window, then `canceled()`, then the throttle elapses: the toast is still kind `canceled` with the canceled text; `canceled` leaves one toast of kind `canceled` with the message and dismiss label, which `ended`, a later `started` and a throttled `progressed` do not remove or change, and which a user dismissal (`dismissByUser`) removes; `onStop` is called on a tap of Stop (use `controller.fireAction`); a second `started` after `ended` works; `started` while a toast is shown keeps one toast at 0%, and `started` while the timer is armed re-arms it; `try { started; progressed; throw } finally { ended }` leaves `handle.isActive` false.
- [ ] **Step 2: Write failing panel tests** (pump the panel with a fake search from Task 3's harness and a real `ZodiannToastController` override **and a real `ZodiannToastHost` mounted over it**, as `ToastLayer` does in the app; in (b) to (e) assert `tester.takeException()` is null): (a) a query slower than 600 ms shows a toast with Stop, a faster one none; (b) tapping Stop cancels the fake run, the toast becomes the canceled toast (kind `canceled`, `crossingsCanceled` text) and stays until dismissed, and the area shows the filters only: no rows, no counter, no message (no `crossingsComputing` text left over); a later request leaves the canceled toast in place and gets its own progress toast after 600 ms; (b2) two Stops leave two canceled toasts; (c) the result arriving ends the toast; (d) a failure ends the toast and shows `crossingsFailed`; (e) disposing the panel while computing cancels the run and the toast ends (`isActive` false) with no framework assertion; (e2) the very first request of a new panel and a request made while one runs both start the reporter; (f) a filter change while computing leaves at most one toast; (g) the Hebrew locale builds the new strings without overflow at text scale 2.0.
- [ ] **Step 3: Run** both files; FAIL.
- [ ] **Step 4: Implement** the reporter, the provider, the ARB strings (EN and HE; run the generator and checks exactly as `docs/plans/ZOD-UI-011-toast-feedback-component.md` does, including the `l10n:check` Melos script and the ZOD-L10-014 missing-key test; a root `pub get` deletes the tracked generated l10n files, restore them with `git checkout -- packages/shared_ui/lib/l10n`), and the panel wiring: the panel calls one idempotent `_syncReporter()` right after `listenManual(... fireImmediately)` in `initState` and on every `CrossingSearch` notification: while the state is `Computing` it calls `started()` once per `runId` and `progressed(progress)`; for `CrossingSearchStopped` it calls `canceled()`, for any other state `ended()`; the panel shows nothing under the filters for `CrossingSearchStopped` (no message, D5); the strings `crossingsComputingToast`, `crossingsStop`, `crossingsCanceled` and `toastDismiss` are passed to the reporter from `ZodiannLocalizations`; `dispose` cancels the search, then ends the reporter with a flag that dismisses the handle in a post-frame callback (a toast host `setState` during `finalizeTree` asserts); the handle must be inactive after that frame. The panel redraws on each progress notification, at most about ten times per query, which is accepted.
- [ ] **Step 5: Run** the two test files plus `flutter analyze` in `feature_wheel`; PASS. Commit `feat(ZOD-NFR-001): crossing progress toast with Stop`.

### Task 5: App wiring

**Files:**
- Modify: `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`, `apps/astro_mobile/lib/src/di/app_overrides.dart` (the toast binding goes in `appOverrides`, not in `ephemerisOverrides`, whose file is the position-source choice only), `apps/astro_mobile/test/di/crossing_search_wiring_test.dart`, `apps/astro_mobile/test/navigation/wheel_route_test.dart` (override `wheelToastControllerProvider` too), `apps/astro_mobile/test/di/astronomy_swap_test.dart` (lines 117-119) and `apps/astro_mobile/test/di/ephemeris_providers_test.dart` (lines 58-61), whose `expect(appOverrides, isEmpty)` assertions change to "`appOverrides` binds neither the ephemeris port nor `wheelCrossingSearchProvider`" (keep the test titles' intent), and the `app_overrides.dart` dartdoc, which now says it binds `wheelToastControllerProvider`, `test/architecture/*` as the guards require
- Test: `apps/astro_mobile/test/di/crossing_search_wiring_test.dart`

**Interfaces:**
- Consumes: `startCrossingIsolate`, `queryCrossings(..., onBodyDone:)`, `toastControllerProvider`.
- Produces: the top-level `CrossingRun _searchInIsolate(SwissCalculationSource swiss, BodyStateSource? backup, LeapSecondTable leapSeconds, CrossingQuery query, void Function(double) onProgress)`, which builds the compute closure inside itself. Its only free variables are `swiss`, `backup`, `leapSeconds` and `query`; it must not capture `onProgress` or anything from the async `ephemerisOverrides` scope (a spawned closure's whole context is copied to the isolate). The compute closure calls `queryCrossings(<port built inside, as today>, query, leapSeconds: leapSeconds, onBodyDone: (done, total) => report(done / total))`. The binding is `(query, onProgress) => _searchInIsolate(swiss, backup, leapSeconds, query, onProgress)`.
- Produces also: `wheelToastControllerProvider.overrideWith((ref) => ref.watch(toastControllerProvider))`.

- [ ] **Step 1: Adapt and extend the wiring tests**: the existing assertions (primary, backup, no source, failing source, Pluto cache) now read `.result`; add (a) a multi-body query over a fake source reports increasing progress ending at 1.0 before the result; (b) timing-dependent, named so: a fake source built by a top-level helper sleeps per call so that the uncancelled query takes at least 5 s; `cancel()` after 200 ms completes `result` with `CrossingRunCanceled` within 1 s (the real evidence that the isolate stops is Task 2 test (d)); (c) `wheelToastControllerProvider` resolves to the same controller as `toastControllerProvider` in one container.
- [ ] **Step 2: Run** `flutter test test/di` in `apps/astro_mobile`; FAIL.
- [ ] **Step 3: Implement** the binding; rewrite the existing top-level `_searchInIsolate` (`ephemeris_wiring.dart:180`) to the new signature, with no `Isolate.run`; remove the `dart:isolate` import (the spawn is in `feature_wheel`); keep the comment that the closure holds only sendable values.
- [ ] **Step 4: Fix** `wheel_route_test.dart` and any other override site; run, one package at a time: `apps/astro_mobile` `flutter test` (full), `flutter analyze`, `dart test test/architecture` at the repo root, `dart run melos run lint`. Expected: all exit 0.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-001): bind the cancellable crossing search and the toast`.

### Task 6: Device check, review gate, documentation

**Files:**
- Create: `docs/spikes/ZOD-NFR-001-crossing-isolate-check.md` (the measured result)
- Modify (only after verification): the task file (criteria, Notes), `docs/development/TASKS.md`, `docs/PROGRESS.md`

- [ ] **Step 1: Device check, NFR-P3 and criterion 2** on the physical phone, profile build, following the method recorded in `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md` (read it first; reuse its drag script and frame-timing capture). Use `-d <device id>`; install only as the separate test application id used before (`com.zodiann.app.devicetest`), never over the installed app. Cases: (1) the maximum range, all bodies except the Moon, a drag gesture in parallel: frame rate and the longest gap against the NFR-002 thresholds; the toast appears, its percent rises, the page stays responsive; (2) Stop during case 1: the toast becomes the canceled toast and stays until dismissed, and CPU of the app drops (record `adb shell top` or the profile timeline showing the isolate ended); **cancellation latency**: the time from the Stop tap to the isolate's exit, over several runs, and in particular whether a Stop that lands while the isolate is inside a native Swiss Ephemeris call waits for that call to return (record the longest delay seen and say plainly if the limit could not be provoked); use only the `com.zodiann.app.devicetest` application, never the production app or its data. **Latency method:** temporary, uncommitted log lines in the devicetest build only: a monotonic `Stopwatch` timestamp (microseconds) with the `runId` when `onStop` fires and when the run's port receives the isolate's `onExit` message; read them with `adb -s <device id> logcat -s flutter`. Do at least 10 Stops at varied progress points and report min, median and max. To approach the native-call limit, Stop right after a body starts, with the maximum range and all bodies. Say plainly if a Stop inside a Swiss call could not be provoked or told apart from a Dart-side exit. Remove the log lines before committing; (3) a second search right after Stop returns correct rows. Record counts, thresholds and misses plainly; do not pass a miss silently.
- [ ] **Step 2: Whole-branch review** with `requesting-code-review` (fresh reviewer); fix Critical and Important findings test-first.
- [ ] **Step 3: Verify** with `verification-before-completion`: `melos run lint`, `melos run test` per package (low memory: one package at a time, after an interruption rerun only what is left), `dart test test/architecture`; record commands, results and the head commit.
- [ ] **Step 4: Update documentation:** tick criteria 1 and 2 only if Step 1 supports them; add the closing note to the task file; set the status in `TASKS.md`; update `PROGRESS.md` (Completed Tasks, Current Task, Next Recommended Task: ZOD-NFR-004 now has both dependencies, Git State, Technical Decisions D1 to D7 and an Architecture Conventions line: crossing work runs through `startCrossingIsolate`; every caller of a computing toast ends its handle in `finally`). Keep approval history out of the docs.
- [ ] **Step 5: Commit** `docs(ZOD-NFR-001): record the verification`. **The work stays local: do not push and do not open a PR without explicit approval**; never merge without approval. Git State in PROGRESS records the branch as unpushed.

## Risks

- Killing an isolate that is inside a long native Swiss call waits for the call to return; calls are short (one position), so the delay is milliseconds. The device check measures it.
- Coarse progress: a single-body query shows 0 then done; the toast still appears for slow ones only.
- `toastDismiss` ("Dismiss" / "סגור") and the English `crossingsCanceled` text are new copy, shown with the result.
- After Stop the results area is empty under the filters (D5, no inline message); the canceled toast is the only status, and it persists until dismissed, including across later searches. Repeated Stops stack canceled toasts.
- The device check needs the physical phone; if it is unavailable, criteria 1 and 2 stay open and the task stays In Progress.

## Plan review

### Round 1 (comprehensive) — verdict: needs user decision

| ID | Severity | Finding | Outcome |
|----|----------|---------|---------|
| I1 | Important | The reporter was never started for the first request or a request while one runs (`_show` ignores an identical state) | Applied: `CrossingSearch.runId`, `request` always notifies, test (h), idempotent `_syncReporter()` in the panel, test (e2) |
| I2 | Important | The app binding could send an unsendable closure context | Applied: top-level `_searchInIsolate(...)` with named free variables; test compute closures built in top-level helpers |
| I3 | Important | Dismissing the toast from `dispose()` can assert while the tree is locked | Applied: post-frame dismiss on dispose; panel tests mount a real `ZodiannToastHost` and check `takeException()` |
| I4 | Important | The unbound toast provider breaks every existing panel and screen test; guard step was a hedge | Applied: harness and `wheel_route_test` overrides listed; guard map step made definite; binding placed in `appOverrides` |
| M1-M6 | Minor | Pinned-SDK commands, l10n generator and check, orphan reporter test, test (b) numbers, test (c) count, rebuild note | Applied |
| M7 | Minor | Plan wording versus the ZOD-UI-011 note on the final toast | Folded into D5 |
| U1 | Needs user decision | `Isolate.spawn` instead of the spec's literal `Isolate.run` | Marked D1 `[call]`; reviewer recommends accepting |
| U2 | Needs user decision | D5: dismiss plus inline line, or a canceled toast | Marked D5 `[call]`; reviewer recommends dismiss plus inline line |

Open items after round 1: none beyond D1 to D5, since decided.

### Round 2 (focused on the revision) — verdict: needs user decision

| ID | Severity | Finding | Outcome |
|----|----------|---------|---------|
| I1 | Important | The `appOverrides` binding breaks `astronomy_swap_test.dart` and `ephemeris_providers_test.dart` (`appOverrides` isEmpty) | Applied: both tests and the `app_overrides.dart` dartdoc added to Task 5 |
| M1 | Minor | Task 5 Step 3 said delete `_searchInIsolate`, against its own Interfaces | Applied: rewrite it, drop the `dart:isolate` import |
| M2 | Minor | `started()` undefined while a toast is already shown | Applied: contract and test added |

Round 1's four Important findings were confirmed resolved. Two rounds are used; nothing was left unresolved.

### Revision 1

D5 changed: Stop ends on the `canceled` toast, no inline message. Added `CrossingProgressReporter.canceled()`, the strings `crossingsCanceled` and `toastDismiss`, an empty results area after Stop, a latency measurement in the device check, and local-only work. Review: Approve after corrections. I1 (latency method) and I2 (a pending throttle must not overwrite the canceled toast) applied; M1 to M4 applied (stale PROGRESS line, approval labels removed, stacked canceled toasts, new copy noted).
## Outcome (2026-12-17)

Implemented as planned. Criterion 2 (Stop) passed. Criterion 1 (NFR-P3 smoothness) was not met (build p99 while computing 19.2, 19.1, 21.5 ms against 16; worst frame 37.2, 32.5, 32.6 ms against 32) and is closed as an accepted exception by the owner, not as a pass; the criterion is unchanged. See `docs/spikes/ZOD-NFR-001-crossing-isolate-check.md`.

The whole-branch review (Task 6, Step 2) was done by a fresh reviewer on PR #145: no Critical or code findings; documentation findings were fixed.
