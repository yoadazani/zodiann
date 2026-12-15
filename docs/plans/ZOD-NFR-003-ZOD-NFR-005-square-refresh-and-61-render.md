# ZOD-NFR-003 and ZOD-NFR-005: Square Refresh Latency and 61×61 Rendering Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, in one session (the tasks are sequential). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure, on a mid-range Android phone, (NFR-003) how long the Square screen takes to show a change of mode, anchor or size, and (NFR-005) how the 61×61 square renders, scrolls and re-lays-out in all three modes. Decide NFR-P2 and NFR-P4 from the numbers, and change product code only if a limit fails.

**Architecture:** The same profile build installed beside the app (`com.zodiann.app.devicetest`) as ZOD-NFR-002. Two `integration_test` files open the real app at `/square` (no wheel, no crossing search) and drive real widgets with touch gestures. They read `FrameTiming` through `SchedulerBinding.addTimingsCallback` and print figures to logcat. A small support layer (the route override, the state setup, the event driver, the frame matcher) is tested on the host. No product code changes.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned), `integration_test`, `flutter_test`'s `FrameTimingSummarizer`, `dart:developer` `Timeline.now`, Gradle Kotlin DSL (already in place), `adb`.

**Spec:** `assets/zodiann-specification.md`.
- NFR-P2: "Changing the date or mode in the square refreshes the display with no noticeable delay. Verification: measure time from the touch event to drawing."
- NFR-P4: "The maximum square size (61 by 61) is drawn with no unnecessary horizontal scroll and no slowdown. Verification: open the square at the maximum size in every mode."

Task files: `docs/development/performance-accessibility-reliability/ZOD-NFR-003-measure-square-refresh-latency-on-date-mode-change.md` and `…/ZOD-NFR-005-validate-61-61-square-rendering-performance-nfr-p4.md`. The two tasks are grouped on one branch because they share the harness; each has its own gate, its own record and its own close-out, so one can pass while the other fails.

## Global Constraints

- Branch `task/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render`. Never commit to `main`.
- Flutter and Dart by path: `F=/c/Users/user/fvm/versions/3.50.0/bin`. Run test packages one at a time. After a root `pub get`, restore deleted files with `git checkout -- packages/shared_ui/lib/l10n`.
- Physical phone only, no emulator. Never install over, uninstall, open or clear `com.zodiann.app`. Never use `flutter run`, `flutter test -d`, `flutter drive` or `flutter install`; install with `adb install` after checking the APK's package id.
- The repository is public: write `<device id>` (`adb -s`, `flutter -d`), never a serial.
- Frame times come from a profile build only.
- No product code changes in Tasks 1 to 6. Only the files named in the tasks change.

## Decisions

- **D1. Device:** Galaxy A51 (SM-A515F, Android 13, arm64-v8a, 60 Hz), the same mid-range phone as ZOD-NFR-002. Figures from another phone are not comparable and are not mixed in.
- **D2. Open the square without the wheel.** `appRouterProvider` is overridable and `buildAppRouter` takes `initialLocation` and `screenBuilder`. The test overrides the provider with `buildAppRouter(initialLocation: AppRoute.square.path, screenBuilder: appScreenFor)` and `ref.onDispose(router.dispose)`, so the wheel screen, its ephemeris work and the crossing search never start. No product change. The app starts with `bootstrapOverrides(...)` and `fullLoadDependencies()` (the existing fake positions), because the bootstrap needs an ephemeris source even though the square does not use one.
- **D3. Setup is not timed.** Anything that is not the event under test (a mode, an anchor, the 61×61 size) is set through the `ProviderContainer` (`ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))`) outside the timed window, followed by a 1 s wait. The timed event is always a real touch on a real widget.
- **D4. What is timed (NFR-P2).** At 61×61 unless the event is the size change itself:
  - **Mode:** tap a segment of the Mode control; all six ordered transitions (numbers to dates, dates to date-and-time, date-and-time to numbers, numbers to date-and-time, date-and-time to dates, dates to numbers).
  - **Anchor:** tap "Anchor to today" (dates) and "Anchor to now" (date and time), after setup has put the anchor on another day (a different minute is not enough in dates mode; setup moves it one day back). Typing an anchor is a keyboard commit, not a touch; it is not timed.
  - **Size down:** tap the 21×21 preset, from 61×61, in each mode.
  - **Size up:** dates and date and time: tap "Show up to today / now" with the anchor set so far in the past that today is beyond the largest square (dates: 4,000 days before today; date and time: 700 days, the step is 4 h), which the controller turns into 61×61. Numbers: enter 3721 in the Cells field, then tap the cells summary text (outside the field), which commits by blur. If that commit does not happen on the phone, the change assertion fails and the numbers size-up is recorded as not measured; no controller call stands in for it.
  - **Reference (no label rebuild):** tap a cell at 61×61. The label cache key does not change, so this is the frame cost of a repaint without the 3,721 labels being laid out again; it tells the figures of the events above apart from it. Two visible cells alternate; setup scrolls them into view.
  - 10 repeats of each event in each mode where it applies, in one session; the first event of the run is the **cold** one and is recorded separately as well.
- **D5. Every timed event must change something.** The controller returns early for the same mode, size or anchor. Before and after each event the driver reads the `SquareCanvas` widget's `mode`, `side`, `anchor`, `cellSize` and `selectedCell` and the test asserts the expected field changed (and for a reference tap, that only `selectedCell` changed). A run whose event changed nothing fails; it is never counted as a fast one.
- **D6. How a latency is measured.** `t0 = Timeline.now` is read immediately before the touch goes down; the touch goes up at once and the change happens in the event handler. The frame that shows the change is the first `FrameTiming` whose `buildStart` is after `t0`. Reported per event: wait for the next frame (`vsyncStart - t0`), build (`buildFinish - buildStart`; layout and paint of the Dart side are in it), the gap to the raster thread, raster (`rasterFinish - rasterStart`), and **total (`rasterFinish - t0`)**.
  - This is only meaningful if `Timeline.now` and the `FrameTiming` timestamps share a clock. Task 2 Step 1 checks that on the phone (a frame's `vsyncStart` lies between `Timeline.now` read before and after the `pump` that produced it, within 17 ms, in 5 of 5 tries) and the test stops with a failure if it does not hold; no figure is reported on an unchecked clock. A change frame whose `vsyncStart - t0` is over 40 ms is reported as "late placed" and counted separately.
  - Not measured: the OS's input dispatch before the app sees the touch, the display's scan-out after `rasterFinish` (up to one more frame), a real finger, TalkBack on, any other phone, iOS, a release build.
- **D7. What is timed (NFR-P4).**
  - **First render:** a fresh app start at `/square` with a start state of 61×61 in the mode (a `SquareController` subclass override of `squareStateProvider`), three times in each mode, plus a **control** start at 17×17 in each mode measured the same way. The figures are the first 2 s after `pumpWidget`; the slowest frame is the result, and the control's slowest frame is the startup's share.
  - **Scroll:** at 61×61 in each mode, three runs of 10 s of a back-and-forth drag over the canvas: one horizontal (the square's own scroller) and one vertical (the page), finger down throughout, one `moveTo` and one `pump()` per frame, as ZOD-NFR-002's `spin`. Warm-up 3 s. Each run asserts the scroll position moved.
  - **Resize (stand-in):** the test sets `tester.view.physicalSize` through widths from 320 dp to 1,400 dp in steps of 20 dp, in each mode at 61×61, and measures the first frame after each step as in D6. It is synthetic: it stands in for a window being resized, which a phone does not do (rotation is one step, not measured). If the device ignores the override (the rendered width does not change), it is dropped and recorded as not measured.
  - **Layout:** at 61×61 on the phone the page has no horizontal scroll of its own (a horizontal drag outside the square moves nothing; the square's `SquareScroller` is the only horizontal scroller that moves) and its scroller has a positive `maxScrollExtent`. At a synthetic width taken from `squareCellSizing(...).scrolls == false` (the smallest width where the square fits, found by calling the function per mode), its `maxScrollExtent` is 0. The host evidence of ZOD-SQR-014 and ZOD-SQR-015 remains the evidence for the fit; the device only confirms the build agrees.
- **D8. Pass limits (NFR-P2 and NFR-P4 give no number). These are proposals, not decisions: see Plan review, U1 to U3.**
  - **NFR-003 gate (proposed):** in each event and mode, all 10 repeats have total (D6) at most **100 ms**; the cold event is included. Reason: 100 ms is the usual bound under which a response to a touch reads as immediate, and it is six frames at 60 Hz, so one skipped frame does not fail it. The reference tap and the build/raster split are recorded, not gated.
  - **NFR-005 gate (proposed):** first render: the slowest frame in the first 2 s has build at most 100 ms and raster at most 100 ms, in every run; scroll: the limits of ZOD-NFR-002's D4 (per run: build and raster p99 at most 16 ms, no frame over 32 ms in either); resize: every step's total at most 100 ms; layout: the assertions of D7 hold. The frame-interval figures of ZOD-NFR-002 (`worst_interval_ms`, `intervals_over_25ms`) are recorded, not gated. A frame over a limit fails the gate; the set is not repeated to get a clean one.
- **D9. Optimization is not planned in advance.** If a gate fails, stop after the measurement task, report which event or run, and which thread (build, raster or the wait) is over, find the cause (DevTools and `superpowers:systematic-debugging`; the build figures of the reference tap against the label-rebuilding events separate the 3,721-label relayout from the rest), and add the fix to this plan as a new task with its own plan review. The likely candidate is the label cache's first-paint layout of all 3,721 labels; that is a suspicion, not a finding.
- **D10. Not run by a person.** As in ZOD-NFR-002, a hand check is a product-owner decision (U3). Without it a pass is recorded as "passed by FrameTiming figures; not judged by eye; finger lag not measured".

## Review Focus

- A timed event changes nothing (same mode, size or anchor; a blur that does not commit) and an idle frame is reported as a fast one: D5's assertion in Tasks 1 and 2.
- The latency is subtracted across two clocks: D6's calibration (Task 2 Step 1), and the `late placed` count.
- The wrong frame is chosen (an earlier frame that finished before the change): the `buildStart > t0` rule and its host test (Task 1).
- The route override still starts the wheel or its search, or the app opens at 17×17 instead of 61×61: host test asserts the screen and the start state (Task 1).
- Semantics inflate the build time: the tests run with `semanticsEnabled: false`, and the `semantics` figure is printed (as ZOD-NFR-002).
- The reference tap is not a "no relabel" frame (a changed `SquareLabelKey` input): the assertion that only `selectedCell` changed (D5).
- The scroll drag misses the canvas or starts on a control and scrolls nothing: the position-moved assertion (Task 3).
- The numbers size-up through a blur is flaky and gets replaced by a controller call: D4 forbids it.
- A profile build installs over the real app: the Gradle test and the package id check are unchanged from ZOD-NFR-002; Task 4 and 5 re-check the id before each install.

---

### Task 1: The square harness and its host tests

**Files:**
- Create: `apps/astro_mobile/integration_test/support/square_load.dart` (the route and start-state overrides, container access, the canvas-inputs reader, the cell and control finders)
- Create: `apps/astro_mobile/integration_test/support/square_timing.dart` (pure: the change-frame choice, the latency parts, the whitelisted JSON)
- Create: `apps/astro_mobile/integration_test/support/square_load_app.dart` (entry point that starts the app at `/square` at 61×61 dates, for a look by hand)
- Create: `apps/astro_mobile/test/perf/square_timing_test.dart` and `apps/astro_mobile/test/perf/square_load_test.dart`

**Interfaces:**
- Consumes: `buildAppRouter`, `appScreenFor`, `appRouterProvider`, `AppRoute` (`src/navigation/app_router.dart`, `app_route.dart`); `bootstrapOverrides` (`src/bootstrap.dart`); `fullLoadDependencies()` (`support/full_load.dart`); `squareStateProvider`, `SquareController`, `SquareState`, `SquareScreen`, `SquareCanvas`, `SquareGridGeometry`, `squareCellSizing` (`package:feature_square`); `todayAnchor`, `nowAnchor`, `squareClockProvider`, `squareTimeZoneProvider`.
- Produces:
  - `List<Override> squareOverrides({required List<Override> base, SquareMode? mode, int? side})`: adds the router override of D2 and, when `mode` and `side` are given, a `squareStateProvider` override whose `build()` returns that start state at today's anchor (with `customSize: true` for a non-preset side).
  - `SquareInputs readSquareInputs(WidgetTester)`: `(mode, side, anchor, cellSize, selectedCell)` of the one `SquareCanvas`.
  - In `square_timing.dart`: `FrameTiming? changeFrame(List<FrameTiming> timings, int t0Micros)` (the first with `buildStart` after `t0`), `LatencyParts latencyOf(FrameTiming frame, int t0Micros)` (`wait`, `build`, `gap`, `raster`, `total`, all in ms), and `Map<String, Object?> latencyJson(...)` limited to a whitelist of keys so one logcat line holds it.

- [ ] **Step 1: Failing host tests.**
  - `square_timing_test.dart`: `changeFrame` returns the first frame whose `buildStart` is after `t0` and ignores an earlier frame that finished after `t0`; it returns null when none qualifies; `latencyOf` returns the five parts for hand-made timings (`FrameTiming` can be built with `FrameTiming(vsyncStart:…, buildStart:…, buildFinish:…, rasterStart:…, rasterFinish:…, rasterFinishWallTime:…)`; read the constructor in the pinned SDK first); the JSON has exactly the whitelisted keys.
  - `square_load_test.dart` (host, `testWidgets`): with `squareOverrides` the app shows `SquareScreen` and not `WheelScreen`, and with `mode: dates, side: 61` the one `SquareCanvas` has `side` 61 in each of the three modes; `readSquareInputs` reports a different `mode` after tapping another mode segment, a different `side` after tapping the 21×21 preset, and only a different `selectedCell` after a cell tap (this is D5's assertion, so it is written against the real widgets here, on the host, before the phone).
- [ ] **Step 2: Run them and see them fail** (`"$F/flutter" test test/perf/square_timing_test.dart test/perf/square_load_test.dart` in `apps/astro_mobile`): the imported files do not exist.
- [ ] **Step 3: Write the support files.** Run the tests again. Expected: all pass. The finders use the strings from `ZodiannLocalizations` (never hard-coded English), and the cell's tap point is `canvasTopLeft + SquareGridGeometry(side: 61, cellSize: …).cellRectFor(n).center` of the canvas inputs.
- [ ] **Step 4: Lint.** Root: `"$F/dart" run melos run lint` exit 0 and `"$F/dart" test test/architecture` passes. Commit `test(ZOD-NFR-003): build the square measurement harness`.

### Task 2: The refresh latency test (NFR-003)

**Files:**
- Create: `apps/astro_mobile/integration_test/square_refresh_latency_test.dart`

- [ ] **Step 1: The clock check.** First stage of the test, before anything else counts: five times, read `Timeline.now`, `await tester.pump()` after a `setState`-level change that forces a frame (a tap on a segment already selected does not; switch the mode and back through the container), read `Timeline.now`, and require that the frame's `vsyncStart` lies in `[before - 17 ms, after]`. Fail the test with the five readings if it does not hold in 5 of 5.
- [ ] **Step 2: The run.** `IntegrationTestWidgetsFlutterBinding`, `framePolicy = fullyLive`, one `testWidgets` with `semanticsEnabled: false`. Start with `bootstrapOverrides(..., ephemeris: fullLoadDependencies())` plus `squareOverrides`, pump, wait 1 s. Print `PERF env` (refresh rate, logical size, device pixel ratio, `semantics`). For each event of D4, in each mode where it applies:
  1. setup through the container, `await tester.pump()`, `Future.delayed(1 s)`;
  2. `readSquareInputs` before; register a timings callback;
  3. `t0 = Timeline.now`, `startGesture` on the target (`PointerDeviceKind.touch`), `up()`, `await tester.pump()`, `Future.delayed(1 s)`, remove the callback;
  4. `readSquareInputs` after, assert D5;
  5. `changeFrame`, `latencyOf`, print `PERF event <name> <mode> <n> <json>`. The first event of the run also prints `PERF cold`.
  - After the last event print `PERF summary <event> <mode>` with the median, the maximum and the count over 100 ms of the totals (so a reader need not parse the lines).
- [ ] **Step 3: Lint and build.** Root lint and architecture test as Task 1. In `apps/astro_mobile`: `"$F/flutter" build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_refresh_latency_test.dart` succeeds and `"$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/aapt2" dump packagename build/app/outputs/flutter-apk/app-profile.apk` prints `com.zodiann.app.devicetest`. No device command.
- [ ] **Step 4: Commit** `test(ZOD-NFR-003): measure square refresh latency`.

### Task 3: The 61×61 rendering test (NFR-005)

**Files:**
- Create: `apps/astro_mobile/integration_test/square_render_performance_test.dart`

- [ ] **Step 1: First render** (D7): for each mode, three fresh starts at 61×61 and three controls at 17×17, each with a timings callback registered before `pumpWidget` and drained 2 s after; print `PERF mount <mode> <side> <n> <json>` with the slowest frame's build and raster, the first five frames' totals and the frame count.
- [ ] **Step 2: Scroll** (D7): for each mode, set up 61×61 and put the canvas under the finger's path (the page scrolled so the canvas fills the viewport's middle); a 3 s warm-up, then three runs of 10 s of the horizontal drag and three of the vertical, with ZOD-NFR-002's summary keys (`FrameTimingSummarizer`, whitelist) and its two interval figures; assert the scroller position (horizontal) or the page's vertical position moved by at least 100 dp in each run's first second. Print `PERF scroll <mode> <axis> <n> <json>`.
- [ ] **Step 3: Resize stand-in** (D7): `tester.view.physicalSize` through 320 to 1,400 dp in 20 dp steps (and `addTearDown(tester.view.resetPhysicalSize)`), per mode at 61×61; for each step print the D6 parts and whether `cellSize` changed. First assert that the rendered width follows the override; if not, print `PERF resize unsupported` and skip.
- [ ] **Step 4: Layout checks** (D7), as assertions: horizontal drag outside the square moves no page content; exactly one horizontal `Scrollable` under `SquareScroller` moves; `maxScrollExtent > 0` at phone width; `maxScrollExtent == 0` at the width where `squareCellSizing(..., breakpoint: desktop, availableWidth: w).scrolls` first becomes false, found by stepping `w` per mode in the test. Print `PERF layout <mode> <json>`.
- [ ] **Step 5: Lint and build** as Task 2 Step 3 with `-t integration_test/square_render_performance_test.dart`. **Commit** `test(ZOD-NFR-005): measure 61×61 square rendering`.

### Task 4: Measure NFR-003 on the phone

**Files:**
- Create: `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`

- [ ] **Step 1: Preconditions** (as ZOD-NFR-002 Task 3): `ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"`; `"$ADB" devices` shows `device`; `"$ADB" -s <device id> shell getprop ro.product.model` prints `SM-A515F`; TalkBack off, battery saver off, screen awake; `settings get secure enabled_accessibility_services` prints `null` or nothing (record what it prints otherwise). Ask the owner before installing: the phone already holds a test build as `com.zodiann.app.devicetest`, and this replaces it. `com.zodiann.app` is never touched.
- [ ] **Step 2: Install and run:** build (Task 2 Step 3), check the package id, `"$ADB" -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk`, `logcat -c`, `shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`.
- [ ] **Step 3: Read the result** after the run (about 5 minutes; wait for `All tests passed!` or the failure): `logcat -d -s flutter`. If the profile build prints no test output, stop and report; do not switch to a debug build. If the clock check fails, stop: nothing is reported (D6).
- [ ] **Step 4: Record** `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`: device, Android version, commit, build command, backend line, `semantics`, the clock check's readings, a table of every event and mode (median, maximum, count over 100 ms of the total, and the wait, build, raster parts of the slowest), the cold event, the reference taps, the count of "late placed", the verdict against D8 stated as "against the proposed limit" until U1 is resolved, and what was not measured (D6's list).
- [ ] **Step 5: Commit** `docs(ZOD-NFR-003): record the square refresh measurement`. If the gate failed, stop here (D9).

### Task 5: Measure NFR-005 on the phone

**Files:**
- Create: `docs/spikes/ZOD-NFR-005-square-61-rendering.md`

- [ ] **Steps 1 to 5** as Task 4, with `-t integration_test/square_render_performance_test.dart` (about 10 minutes), and a record that holds the first-render table with its controls, the scroll runs, the resize steps (or "unsupported"), the layout assertions' results, the verdict against D8, and what was not measured (rotation, a window resize, a release build, TalkBack on, another phone, iOS, a hand check).
- [ ] **Step 6: Commit** `docs(ZOD-NFR-005): record the 61×61 rendering measurement`. If the gate failed, stop here (D9).

### Task 6: Close the tasks

Runs last, once per task whose gate passed and whose limits the owner has agreed (U1 to U3). A task whose gate failed stays In Progress and goes to D9.

**Files:**
- Modify: both task files (status; each criterion with one line of evidence and a link to its record), `docs/development/TASKS.md` (statuses), `docs/PROGRESS.md` (Current Task, Next Recommended Task, Verification, Git State; under Architecture Conventions: rerun the two device tests as **profile** APKs after a change to the square's canvas, label cache, sizer, scroller or state events).

- [ ] **Step 1: Verify** with `superpowers:verification-before-completion`: root `"$F/dart" run melos run lint` and `"$F/dart" test test/architecture`; then, one at a time, `"$F/flutter" test` in `apps/astro_mobile` and `git diff --stat main -- ':(glob)apps/*/lib/**' ':(glob)packages/*/lib/**'` listing nothing (no product change).
- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`, a fresh reviewer); resolve Critical and Important findings.
- [ ] **Step 3: Update the documents.** Scan `git log -p origin/main..HEAD` for device serials, commit `docs(ZOD-NFR-003): record completion`, push, open the PR, record its link in PROGRESS as a small follow-up commit.

## Plan review

_Pending: the review cycle has not run yet._
