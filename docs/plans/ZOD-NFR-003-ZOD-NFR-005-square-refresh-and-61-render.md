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
- **D3. Setup is not timed.** Anything that is not the event under test (a mode, an anchor, the 61×61 size) is set through the `ProviderContainer` (`ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))`) outside the timed window, followed by a 1 s wait. The timed event is always a real touch on a real widget. "One day back" is `todayAnchor(clock().subtract(const Duration(days: 1)), zone)` in dates and `nowAnchor(clock().subtract(const Duration(days: 1)), zone)` in date and time, with `clock` and `zone` read from `squareClockProvider` and `squareTimeZoneProvider`; "4,000 / 700 days before" is the same with that many days. The page is one long scroll view, so each event first brings its target into view with `bringIntoView` (Task 1) and the touch point is the target's own on-screen centre, below the top bar and inside the viewport.
- **D3a. Waiting for timings.** Frame timings arrive in batches. After every event, and in every other measured window, the test waits `_timingsDrain` (a named constant, 2 s) before it removes its callback. `changeFrame == null` fails the test: an event is never skipped and never counted as fast.
- **D4. What is timed (NFR-P2).** At 61×61 unless the event is the size change itself:
  - **Mode:** tap a segment of the Mode control; all six ordered transitions (numbers to dates, dates to date-and-time, date-and-time to numbers, numbers to date-and-time, date-and-time to dates, dates to numbers).
  - **Anchor:** tap "Anchor to today" (dates) and "Anchor to now" (date and time), after setup has put the anchor on another day (a different minute is not enough in dates mode; setup moves it one day back). Typing an anchor is a keyboard commit, not a touch; it is not timed.
  - **Size down:** tap the 21×21 preset, from 61×61, in each mode.
  - **Size up:** dates and date and time: start from 17×17 (set by setup), tap "Show up to today / now" with the anchor set so far in the past that today is beyond the largest square (dates: 4,000 days before today; date and time: 700 days, the step is 4 h), which the controller turns into 61×61. Numbers: start from `customSize: true` at 17×17 (the Cells field is enabled only in Custom), enter 3721 in the Cells field, then tap the cells summary text (outside the field), which commits by blur on the pointer-down. If that commit does not happen on the phone, the change assertion fails; the numbers size-up is then recorded as not measured and the NFR-003 gate is not met (D8); no controller call stands in for it.
  - **Coverage.** 61×61 is the worst case, as the task's Implementation Details say; the record states that its figures are not the small squares' figures. Only the size events involve another side (21×21 and 17×17).
  - **Where `t0` is read:** immediately before the pointer-up for tap-on-release widgets (segments, buttons, cells), and immediately before the pointer-down for the numbers blur commit.
  - **Reference (no label rebuild):** tap a cell at 61×61. The label cache key does not change, so this is the frame cost of a repaint without the 3,721 labels being laid out again; it tells the figures of the events above apart from it. Two visible cells alternate; setup scrolls them into view.
  - 10 repeats of each event in each mode where it applies, in one session; the first event of the run is the **cold** one and is recorded separately as well.
- **D5. Every timed event must change something.** The controller returns early for the same mode, size or anchor. Before and after each event the driver reads the `SquareCanvas` widget's `mode`, `side`, `anchor`, `cellSize` and `selectedCell` and the test asserts the expected field changed (and for a reference tap, that only `selectedCell` changed). A run whose event changed nothing fails; it is never counted as a fast one.
- **D6. How a latency is measured.** `t0 = Timeline.now` is read as D4 says; the change happens in the event handler. The frame that shows the change is the first `FrameTiming` whose `buildStart` is after `t0`. Reported per event: wait for the next frame (`vsyncStart - t0`), build (`buildFinish - buildStart`; layout and paint of the Dart side are in it), the gap to the raster thread, raster (`rasterFinish - rasterStart`), and **total (`rasterFinish - t0`)**.
  - This is only meaningful if `Timeline.now` and the `FrameTiming` timestamps share a clock. Task 2 Step 1 checks that on the phone (each of five `Timeline.now` readings pairs with exactly one frame whose `vsyncStart` lies within 17 ms of them) and the test stops with a failure if it does not hold; no figure is reported on an unchecked clock. The check cannot detect an offset smaller than 17 ms; the record says so. A change frame whose `vsyncStart - t0` is over 40 ms is reported as "late placed" and counted separately.
  - Not measured: the OS's input dispatch before the app sees the touch, the display's scan-out after `rasterFinish` (up to one more frame), a real finger, TalkBack on, any other phone, iOS, a release build.
- **D7. What is timed (NFR-P4).**
  - **First render:** a fresh app start at `/square` with a start state of 61×61 in the mode (a `SquareController` subclass override of `squareStateProvider`), three times in each mode, plus a **control** start at 17×17 in each mode measured the same way. Before every start the previous app is unmounted (`pumpWidget(const SizedBox.shrink())` and a pump) and the new `ProviderScope` has a fresh `UniqueKey`, so nothing is reused. The figures are the first 2 s (`_timingsDrain` after) from `pumpWidget`; the slowest frame is the result, and the control's slowest frame is the startup's share, printed beside it. The first start of the process includes font loading and cold caches, so the modes run in rotated order across the three rounds (numbers-dates-datetime, dates-datetime-numbers, datetime-numbers-dates) and the very first start is also printed as `cold`. Each round runs, per mode, the 61×61 start and then its 17×17 control; the cold start has no earlier control, so its startup share is itself cold, and it is recorded, not gated, unless U2 says otherwise.
  - **Scroll:** at 61×61 in each mode, three horizontal and three vertical runs of 10 s, finger down throughout, one `moveTo` and one `pump()` per frame as ZOD-NFR-002's `spin`; warm-up 3 s. The finger path is a triangle wave of 300 dp amplitude and a 2 s period over the canvas (horizontal: the square's own scroller; vertical: the page), kept inside the scroll extent; each run asserts the position moved at least 100 dp in its first second and that the position was clamped at an end for no more than a tenth of the run (overscroll frames cost nothing and would flatter the figures).
  - **Resize (stand-in):** the test sets `tester.view.physicalSize` (in physical pixels: dp × `devicePixelRatio`) through widths from 320 dp to 1,400 dp in steps of 20 dp, in each mode, and measures the first frame after each step as in D6. It is synthetic: it stands in for a window being resized, which a phone does not do (rotation is one step, not measured). Two series: **61×61**, where the cell size is the breakpoint's normal size (a 61-side grid never fits, below) and so changes, and the 3,721 labels are laid out again, only where the breakpoint changes (at 700 and 1,100 dp); each step prints whether `cellSize` and the breakpoint changed, and the steps that did are the gated ones; and **21×21**, whose grid fits at the minimum cell size in every mode (652, 862 and 988 dp against the 1,440 dp content cap), so its cell size steps, which is the case ZOD-SQR-014's note describes (each step lays out every label again); it has 441 labels, so it measures the resize relayout and not the 3,721-label cost; recorded as "not 61×61". (31×31 would not do: in date and time mode its grid needs 1,458 dp at the minimum and never fits.) If the device ignores the override (the rendered width does not change), the resize is dropped and recorded as not measured, which leaves NFR-005 unverified (D8).
  - **Layout.** A 61-side grid needs at least 61 × the mode's minimum cell (30, 40 and 46 dp) plus gaps, 1,892, 2,502 and 2,868 dp, and the page's content is at most 1,440 dp wide, so a 61×61 square can never fit any viewport and its own scroller always scrolls. "No unnecessary horizontal scroll" is therefore read as: the page has no horizontal scroll of its own, the square's scroller is the only horizontal mover, and a smaller square that fits does not scroll (U4). The test asserts, in each mode: (a) at 61×61, at every resize step, `squareCellSizing(...).scrolls` is true and the scroller's `maxScrollExtent` is above 0; (b) at every step, a horizontal drag outside the square moves nothing and the `SquareScroller` is the only horizontal scrollable that moves; (c) at 17×17 in each mode, `maxScrollExtent == 0` exactly when `scrolls == false`, at widths stepped as above (the expected result computed from `squareCellSizing` with `availableWidth = tester.getSize(find.byType(SquareCellSizer)).width - sizer.reservedWidth`, the public field, not the view width). The host evidence of ZOD-SQR-014 and ZOD-SQR-015 is the evidence for the fit; the device confirms the build agrees.
- **D8. Pass limits (NFR-P2 and NFR-P4 give no number). Agreed by the product owner (Plan review, U1 to U4).**
  - **NFR-003 gate:** in each event and mode, all 10 repeats have total (D6) at most **100 ms**; the cold event is included. Reason: 100 ms is the usual bound under which a response to a touch reads as immediate, and it is six frames at 60 Hz, so one skipped frame does not fail it. The reference tap and the build/raster split are recorded, not gated.
  - **NFR-005 gate:** first render: the slowest frame in the first 2 s has build at most 100 ms and raster at most 100 ms, in every run except the cold start; scroll: the limits of ZOD-NFR-002's D4 (per run: build and raster p99 at most 16 ms, no frame over 32 ms in either); resize: in both series, every step at which `cellSize` or the breakpoint changed has total at most 100 ms; steps with no change are recorded, not gated, and a series with fewer than 3 changed steps is reported as "not exercised"; layout: the assertions of D7 hold. The scroll limits are ZOD-NFR-002's D4, which that plan's D9 still lists as proposed; reusing them ties the two. The frame-interval figures of ZOD-NFR-002 (`worst_interval_ms`, `intervals_over_25ms`) are recorded, not gated. A frame over a limit fails the gate; the set is not repeated to get a clean one. **An event, series or step recorded as "not measured" (the numbers size-up, the resize) means that task's gate is not met and the criterion stays unverified, unless the owner accepts the gap; Task 6 does not close it.** If a 61×61 first render is over its limit and its 17×17 control is too, the record says the startup is over, not the square.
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
- Create: `apps/astro_mobile/test/perf/square_timing_test.dart` and `apps/astro_mobile/test/perf/square_load_test.dart`

**Interfaces:**
- Consumes: `buildAppRouter`, `appScreenFor`, `appRouterProvider`, `AppRoute` (`src/navigation/app_router.dart`, `app_route.dart`); `bootstrapOverrides` (`src/bootstrap.dart`); `fullLoadDependencies()` (`support/full_load.dart`); `squareStateProvider`, `SquareController`, `SquareState`, `SquareScreen`, `SquareCanvas`, `SquareGridGeometry`, `squareCellSizing` (`package:feature_square`); `todayAnchor`, `nowAnchor`, `squareClockProvider`, `squareTimeZoneProvider`.
- Produces:
  - `List<Override> squareOverrides({required List<Override> base, SquareMode? mode, int? side})`: adds the router override of D2 and, when `mode` and `side` are given, a `squareStateProvider` override whose `build()` returns that start state at today's anchor (with `customSize: true` for a non-preset side).
  - `SquareInputs readSquareInputs(WidgetTester)`: `(mode, side, anchor, cellSize, selectedCell)` of the one `SquareCanvas`.
  - `Future<Offset> bringIntoView(WidgetTester, Finder)` for a control or summary (scrolls the page, then returns the target's centre, which is below the top bar and inside the viewport) and `Future<Offset> cellPoint(WidgetTester, int cell)` (scrolls the page and the square's scroller so the cell is visible, and returns `canvasTopLeft + SquareGridGeometry(...).cellRectFor(cell).center` in global coordinates). A point outside the viewport is an error, not a tap.
  - `Future<void> setUpSquare(WidgetTester, {mode, side, customSize, anchorDaysBack})`: the container calls of D3 and the wait.
  - In `square_timing.dart`: `FrameTiming? changeFrame(List<FrameTiming> timings, int t0Micros)` (the first with `buildStart` after `t0`), `LatencyParts latencyOf(FrameTiming frame, int t0Micros)` (`wait`, `build`, `gap`, `raster`, `total`, all in ms), and `Map<String, Object?> latencyJson(...)` limited to a whitelist of keys so one logcat line holds it.

- [ ] **Step 0: Start the tasks.** Set both task files and `docs/development/TASKS.md` to In Progress and record the plan path and the branch in PROGRESS (Current Task, Git State).
- [ ] **Step 1: Failing host tests.**
  - `square_timing_test.dart`: `changeFrame` returns the first frame whose `buildStart` is after `t0` and ignores an earlier frame that finished after `t0`; it returns null when none qualifies; `latencyOf` returns the five parts for hand-made timings (`FrameTiming` can be built with `FrameTiming(vsyncStart:…, buildStart:…, buildFinish:…, rasterStart:…, rasterFinish:…, rasterFinishWallTime:…)`; read the constructor in the pinned SDK first); the JSON has exactly the whitelisted keys.
  - `square_load_test.dart` (host, `testWidgets`; set up as `test/navigation/square_route_test.dart` does: the real cell fonts through `loadCellFonts`, a 390×844 view at device pixel ratio 1 restored with `addTearDown(tester.view.reset)`, a fixed `squareClockProvider` and `squareTimeZoneProvider`): `bringIntoView` and `cellPoint` return points inside the viewport and below the top bar at 61×61 with the page scrolled and the square scrolled sideways; a second start after unmounting builds a new `SquareCanvas` state; with `squareOverrides` the app shows `SquareScreen` and not `WheelScreen`, and with `mode: dates, side: 61` the one `SquareCanvas` has `side` 61 in each of the three modes; `readSquareInputs` reports a different `mode` after tapping another mode segment, a different `side` after tapping the 21×21 preset, and only a different `selectedCell` after a cell tap (this is D5's assertion, so it is written against the real widgets here, on the host, before the phone).
- [ ] **Step 2: Run them and see them fail** (`"$F/flutter" test test/perf/square_timing_test.dart test/perf/square_load_test.dart` in `apps/astro_mobile`): the imported files do not exist.
- [ ] **Step 3: Write the support files.** Run the tests again. Expected: all pass. The finders use the strings from `ZodiannLocalizations` (never hard-coded English), and the cell's tap point is `canvasTopLeft + SquareGridGeometry(side: 61, cellSize: …).cellRectFor(n).center` of the canvas inputs.
- [ ] **Step 4: Lint.** Root: `"$F/dart" run melos run lint` exit 0 and `"$F/dart" test test/architecture` passes. Commit `test(ZOD-NFR-003): build the square measurement harness`.

### Task 2: The refresh latency test (NFR-003)

**Files:**
- Create: `apps/astro_mobile/integration_test/square_refresh_latency_test.dart`

- [ ] **Step 1: The clock check.** First stage of the test, before anything else counts. Register one timings callback for the whole check. Five times: read `Timeline.now` (`before`), change the mode through the container (a change that forces a frame; a tap on the segment already selected does not), `await tester.pump()`, read `Timeline.now` (`after`), then wait 1 s. After `_timingsDrain`, pair each reading with the frames whose `vsyncStart` lies in `[before - 17 ms, after]`; fail the test, printing the five readings and all `vsyncStart`s, unless every pair has exactly one frame.
- [ ] **Step 2: The run.** `IntegrationTestWidgetsFlutterBinding`, `framePolicy = fullyLive`, one `testWidgets` with `semanticsEnabled: false`. Start with `bootstrapOverrides(..., ephemeris: fullLoadDependencies())` plus `squareOverrides`, pump, wait 1 s. Print `PERF env` (refresh rate, logical size, device pixel ratio, `semantics`). For each event of D4, in each mode where it applies:
  1. setup through the container, `await tester.pump()`, `Future.delayed(1 s)`;
  2. `readSquareInputs` before; register a timings callback;
  3. `startGesture` on the target (`PointerDeviceKind.touch`), with `t0 = Timeline.now` read where D4 says, `up()`, `await tester.pump()`, `Future.delayed(_timingsDrain)`, remove the callback;
  4. `readSquareInputs` after, assert D5;
  5. `changeFrame` (null fails the test, D3a), `latencyOf`, print `PERF event <name> <mode> <n> <json>`. The first event of the run also prints `PERF cold`.
  - After the last event print `PERF summary <event> <mode>` with the median, the maximum and the count over 100 ms of the totals (so a reader need not parse the lines).
- [ ] **Step 3: Lint and build.** Root lint and architecture test as Task 1. In `apps/astro_mobile`: `"$F/flutter" build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_refresh_latency_test.dart` succeeds and `"$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/aapt2" dump packagename build/app/outputs/flutter-apk/app-profile.apk` prints `com.zodiann.app.devicetest`. No device command.
- [ ] **Step 4: Commit** `test(ZOD-NFR-003): measure square refresh latency`.

### Task 3: The 61×61 rendering test (NFR-005)

**Files:**
- Create: `apps/astro_mobile/integration_test/square_render_performance_test.dart`

- [ ] **Step 1: First render** (D7): the rotated mode order, three rounds of three modes at 61×61 and three controls at 17×17 per mode, each unmounted first and with a timings callback registered before `pumpWidget` and drained `_timingsDrain` after the first 2 s; print `PERF mount <mode> <side> <n> <json>` with the slowest frame's build and raster, the first five frames' totals (`rasterFinish - vsyncStart`) and the frame count, and `PERF mount cold` for the process's first start.
- [ ] **Step 2: Scroll** (D7): for each mode, set up 61×61 and put the canvas under the finger's path (the page scrolled so the canvas fills the viewport's middle); a 3 s warm-up, then three horizontal and three vertical runs of 10 s with the triangle wave, with ZOD-NFR-002's summary keys (`FrameTimingSummarizer`, whitelist) and its two interval figures; the movement and clamping assertions of D7. Print `PERF scroll <mode> <axis> <n> <json>`.
- [ ] **Step 3: Resize stand-in** (D7): `tester.view.physicalSize` through 320 to 1,400 dp in 20 dp steps (and `addTearDown(tester.view.resetPhysicalSize)`), per mode, two series (61×61, and 21×21 recorded as "not 61×61"); each step waits `_timingsDrain`; print the D6 parts and whether `cellSize` and the breakpoint changed. First assert that the rendered width follows the override; if not, print `PERF resize unsupported` and skip (D8).
- [ ] **Step 4: Layout checks** (D7 (a), (b) and (c)), as assertions. Print `PERF layout <mode> <json>`.
- [ ] **Step 5: Lint and build** as Task 2 Step 3 with `-t integration_test/square_render_performance_test.dart`. **Commit** `test(ZOD-NFR-005): measure 61×61 square rendering`.

### Task 4: Measure NFR-003 on the phone

**Files:**
- Create: `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`

- [ ] **Step 1: Preconditions** (as ZOD-NFR-002 Task 3): `ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"`; `"$ADB" devices` shows `device`; `"$ADB" -s <device id> shell getprop ro.product.model` prints `SM-A515F`; TalkBack off, battery saver off, screen awake; `settings get secure enabled_accessibility_services` prints `null` or nothing (record what it prints otherwise). Ask the owner before installing: the phone already holds a test build as `com.zodiann.app.devicetest`, and this replaces it. `com.zodiann.app` is never touched.
- [ ] **Step 2: Install and run:** build (Task 2 Step 3), check the package id, `"$ADB" -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk`, `logcat -c`, `shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`.
- [ ] **Step 3: Read the result** after the run (10 to 15 minutes: 170 events at about 3.5 to 4 s each; wait for `All tests passed!` or the failure): `logcat -d -s flutter`. If the profile build prints no test output, stop and report; do not switch to a debug build. If the clock check fails, stop: nothing is reported (D6).
- [ ] **Step 4: Record** `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`: device, Android version, commit, build command, backend line, `semantics`, the clock check's readings, a table of every event and mode (median, maximum, count over 100 ms of the total, and the wait, build, raster parts of the slowest), the cold event, the reference taps, the count of "late placed", the verdict against D8 stated as "against the proposed limit" until U1 is resolved, and what was not measured (D6's list).
- [ ] **Step 5: Commit** `docs(ZOD-NFR-003): record the square refresh measurement`. If the gate failed, stop here (D9).

### Task 5: Measure NFR-005 on the phone

**Files:**
- Create: `docs/spikes/ZOD-NFR-005-square-61-rendering.md`

- [ ] **Steps 1 to 5** as Task 4, with `-t integration_test/square_render_performance_test.dart` (20 to 30 minutes), and a record that holds the first-render table with its controls, the scroll runs, the resize steps (or "unsupported"), the layout assertions' results, the verdict against D8, and what was not measured (rotation, a window resize, a release build, TalkBack on, another phone, iOS, a hand check).
- [ ] **Step 6: Commit** `docs(ZOD-NFR-005): record the 61×61 rendering measurement`. If the gate failed, stop here (D9).

### Task 6: Close the tasks

Runs last, once per task whose gate passed and whose limits the owner has agreed (U1 to U3). A task whose gate failed stays In Progress and goes to D9.

**Files:**
- Modify: both task files (status; each criterion with one line of evidence and a link to its record), `docs/development/TASKS.md` (statuses), `docs/PROGRESS.md` (Current Task, Next Recommended Task, Verification, Git State; under Architecture Conventions: rerun the two device tests as **profile** APKs after a change to the square's canvas, label cache, sizer, scroller or state events).

- [ ] **Step 1: Verify** with `superpowers:verification-before-completion`: root `"$F/dart" run melos run lint` and `"$F/dart" test test/architecture`; then, one at a time, `"$F/flutter" test` in `apps/astro_mobile` and `git diff --stat main -- ':(glob)apps/*/lib/**' ':(glob)packages/*/lib/**'` listing nothing (no product change).
- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`, a fresh reviewer); resolve Critical and Important findings.
- [ ] **Step 3: Update the documents.** Add a Notes line to ZOD-NFR-003: it does not measure the crossing-query speed, which ZOD-NFR-004 owns. The ZOD-CRS-004 criterion 2 pointer ("ZOD-NFR-003/004") is corrected only as U4 decides. Scan `git log -p origin/main..HEAD` for device serials, commit `docs(ZOD-NFR-003): record completion`, push, open the PR, record its link in PROGRESS as a small follow-up commit.

## Plan review

**Round 1: needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | A 61×61 square never fits any viewport, so the "fits, no scroll" check could not pass | Applied: D7 Layout rewritten (assertions (a) to (c)) |
| I1 | Important | The 61×61 resize relays out labels only at breakpoint changes | Applied: gated steps, plus a 21×21 series (31×31 replaced in round 2) |
| I2 | Important | A 1 s wait can lose the change frame; null was undefined | Applied: D3a |
| I3 | Important | No helper to bring targets into view; size-up start states missing | Applied: Task 1, D4 |
| I4 | Important | "Not measured" left the gate undefined | Applied: D8 |
| I5 | Important | First-render starts were not fresh; cold cost landed on one mode | Applied: D7 |
| I6 | Important | Host tests lacked the square's test environment | Applied: Task 1 |
| I7 | Important | The scroll drag's shape was unspecified | Applied: D7 |
| I8 | Important | The clock check was underspecified | Applied: Task 2 Step 1, D6 |
| M1–M8 | Minor | Hand-look entry point dropped; run counts, `t0` placement, physical pixels, task statuses, coverage note, anchor arithmetic | Applied |
| U1 | User decision | NFR-P2 limit and whether the cold event counts | Open; plan proposes 100 ms, cold included |
| U2 | User decision | NFR-P4 limits and first-render startup handling | Open; plan proposes D8, raw slowest frame with the control beside it |
| U3 | User decision | Hand check or displayed-frame check | Open; recommended none for NFR-003, an optional hand drag for NFR-005 |
| U4 | User decision | (i) the ZOD-CRS-004 pointer fix; (ii) the reading of "no unnecessary horizontal scroll" | Open; recommended: correct the pointer, confirm the reading |

**Round 2 (focused): needs user decision.** No Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | 31×31 does not step through cell sizes in dates and date-and-time mode | Applied: a 21×21 series |
| I2 | Important | A helper named `setUp` collides with flutter_test | Applied: `setUpSquare` |
| I3 | Important | D7 and D8 disagreed on which resize steps are gated | Applied: D8 |
| M1–M3 | Minor | How `availableWidth` is read; control order and the cold start; run durations | Applied |

**Resolved by the product owner:** U1 (100 ms, cold event included), U2 (as D8), U3 (no hand check; recorded as verified by FrameTiming measurements only), U4 (the ZOD-CRS-004 pointer is corrected to ZOD-NFR-004; the horizontal-scroll reading of D7 is confirmed). A failed criterion stops the work and is reported; no further optimization or measurement cycle starts without approval. Installing the test app is asked first; the production app and its data are never touched. **Open items:** none.

## Notes from implementation

Details settled while writing the tests; none changes a decision, a limit or a gate.

- Waits use `tester.pump(duration)` (`pause` in `square_load.dart`), not `Future.delayed`: on the live binding that is real time, on the host fake time, so the same helper serves both.
- The clock check waits a real 100 ms (`Future.delayed`, no pump) before each reading, so no earlier frame lies within the 17 ms window.
- The six mode transitions are chained (each event's end state is the next one's start), ten laps, instead of a setup before each event.
- The scroll sweep is 300 dp peak to peak on a 2 s triangle wave (300 dp/s); each 10 s run is five whole periods and the warm-up is two (4 s).
- Check (b), a horizontal drag outside the square, runs on the phone as it is and at 320, 700, 1,100 and 1,400 dp; the structural check (no horizontal scroller but the square's and text fields') runs at every resize step.
- The layout helpers (`expectScrollsAsSized`, `expectNoPageHorizontalScroll`, `dragOutsideSquare`) are in `square_load.dart` and tested on the host at widths from 320 to 1,400 dp.
- The first phone run stopped at the clock check: a mode change is followed by a short run of frames, so "exactly one frame within 17 ms" (D6, Task 2 Step 1) failed on reading 1, which matched two frames. With the product owner's approval the check is now: the 100 ms of idle before each reading has no frame, and the first frame at or after the reading starts no later than 17 ms after the end of the pump that produced it. Five of five readings must pass. Only the offsets are printed, because the frame list is longer than one logcat line. No limit or gate changed.

## Revision 2: causes found by the profiler, and the proposed fix

**Status: proposed. Nothing in this revision is implemented, and the product code is unchanged.** It is the "new task with its own plan review" that D9 requires after a failed gate. Both gates stay not met and both tasks stay In Progress until the fix is approved, built and measured.

### What the measurements and the profiler show

Evidence: `docs/spikes/ZOD-NFR-005-profiler-investigation.md` (the sampling profiler on the phone's main isolate, and the engine's raster timeline), `docs/spikes/ZOD-NFR-005-square-61-rendering.md` and `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`.

| # | Finding | Status |
|---|---|---|
| F1 | `SquareLabelCache._build` lays out all 3,721 labels (7,442 lines in date and time mode) with `TextPainter` on the first paint after any change of the cache key (mode, side, cell size, anchor, zone, style). It is 91 to 96 % of the paint time of every slow event: the first render (738 to 1,041 ms), the mode changes (about 700 to 975 ms), the anchor changes, a resize that changes the cell size (729 to 943 ms) and the size reductions (130 to 217 ms). The cost is about 0.18 to 0.28 ms per cell (0.28 dates, 0.20 date and time, 0.18 numbers, 0.28 for the 17×17 control), so it scales with the cell count. | **Confirmed** by the profiler for the first render, the mode changes and one cell-size change. The anchor changes and the 21×21 size reductions were not profiled; they are **consistent with** it (the same rebuild, 0.28 ms × 441 cells ≈ 120 ms, and frame times that agree). |
| F2 | Of that per-cell cost, text layout is about 60 % and paragraph creation (`TextSpan.build`, `pushStyle`, `build`) about 40 % in numbers and dates mode, and about 40 % and 60 % in date and time mode. Building the strings and the highlight class is about 3 %. | **Confirmed** |
| F3 | The first reader of the cache is `SquareHighlightLayer`, which only needs each cell's highlight category (a cheap function of the cell number); reading `entries` for it forces every label's layout. The labels layer would force the same layout right after, so this is not a separate cost: it is why making labels lazy needs the layers to read only the cells they paint (Fix B). | **Confirmed** (the profile's call chain) as a fact; no gain by itself |
| F4 | Every repaint, even a selection change, records all 3,721 labels (46 of its 67 ms at 61×61 date and time), whether or not they are on screen. | **Confirmed** |
| F5 | Every scroll frame costs about 12 ms of raster time on average (encoding 11 ms, of it 7 ms running GL commands) for a picture that holds all 3,721 cells, of which about 120 to 290 (3 to 8 %) are in view. | The 12 ms **confirmed**; that the off-screen cells are most of it is **a hypothesis** (the engine gives no per-draw cost) |
| F6 | The four scroll runs with a raster frame over 32 ms (32.5 to 40.2 ms). | **Not explained** |
| F7 | NFR-003 has the same cause: its mode, anchor and size events each rebuild the label cache. Its numbers size-up still did not commit on the phone (the count typed into the Cells field was not applied when the field was left), for a reason not investigated. | F1 confirmed for the 110 events measured; the numbers size-up cause is **open** |

### The fix

All of it is in `packages/feature_square` (product code of the Done tasks ZOD-SQR-005, -007, -008 and -011, changed inside this validation task because D9 requires it; no other package changes). No behaviour changes: what is drawn inside the viewport is identical. The package has no golden images (its layer tests read a recording canvas), so "identical" is shown by new tests that paint the same painter with and without a view range and compare the recorded draw calls (Task 8).

**Fix A (F1 to F3): lay labels out lazily, per cell, and decouple the highlight from the text.**
- `SquareLabelCache` keeps a per-cell entry, built on first request and kept (`entryAt(n)`), instead of building all of them in `entries`. The highlight category of a cell becomes `highlightOf(n)`, computed without a `TextPainter`, and `SquareHighlightLayer` and `SquareMarksLayer` read that.
- `recolor`, `dispose` and the key keep their meaning; they work on the entries built so far. `entries` stays as an eager `@visibleForTesting` getter built from `entryAt`, so the roughly 40 existing test uses (`square_label_cache_test.dart`, `square_canvas_test.dart`, `square_labels_layer_test.dart`) stay unchanged; the production layers never call it, and a test with a counting `painterFactory` shows it.
- Fix A alone gives no speed-up (the labels layer still walks all cells); it is the enabler of Fix B.

**Fix B (F1, F4, F5): paint only the cells that can be seen, plus a margin.**
- **Mechanism.** `SquareCanvas` gets an optional `ValueListenable<SquareCellRange?> viewRange` (null: the whole grid, as now). The notifier holds the **view rectangle in the canvas's pixel coordinates**, not a cell range. A small render-object wrapper around the `CustomPaint` computes it in its `paint`, with `getTransformTo` against the `RenderAbstractViewport` ancestors (so the axis frame and sticky row offsets are counted; the page viewport includes the area under the top bar and the bottom navigation, a safe superset, so no inset is subtracted), and sets the value **without notifying** before it paints its child; so the first paint, and the first paint after a `cellSize` or `side` change, already know the view. Scroll listeners (`Scrollable.maybeOf(context, axis: …)?.position` for each axis, re-attached when the position object changes, because `SquareBoard` owns no `ScrollController`) and layout changes publish **only when the view leaves the pixel rectangle last painted**. The painter reads the value and the current geometry in `paint`, turns the rectangle into a column and row range inflated by a **margin of 3 cells on each side**, and `shouldRepaint` compares only the notifier's identity, like its other fields (`repaint: viewRange`; the painter stays `const`-constructible). A scroll frame inside the painted rectangle replays the existing picture with no Dart paint.
- **Layers.** `SquareDrawing` carries the range (ARCH-5 and 7: layers read only the drawing). The grid layer, the highlight layer, the marks layer and the labels layer iterate the (column, row) range and get the cell number from the inverse of `cellAt`'s mapping; the outer border and the background stay whole (cheap). The border and focus layers draw the selected, today, centre and focused cells only when their rect, inflated by the border bands and the focus ring, intersects the range.
- The result is about 400 laid-out cells for a first paint on the phone (the view of 120 to 290 cells plus the 3-cell margin), against 3,721.

**Expected effect (an estimate, to be shown by Task 9, not claimed):** about 72 to 115 ms of label layout for about 400 cells at 0.18 to 0.28 ms per cell (numbers about 72 ms, date and time about 80 ms, dates about 112 ms), so the 100 ms first-render limit is **likely not met in dates mode and at risk in date and time mode on the first paint alone**. The margin is the dominant term: a 1-cell margin gives about 260 cells (47 to 73 ms) but republishes the view range about every 0.14 s of a 300 dp/s scroll instead of 0.4 s. The choice of 3 favours scrolling over the first paint; **it is an open decision for the product owner (O1)**, and if Task 9 shows the first paint over the limit, Fix D (the margin laid out on later frames) is the proposed answer. The gated quantity is the whole frame, though: the vsync wait (6 to 15 ms), the rest of the build, disposing the replaced cache and the raster of the new picture (14 to 33 ms) come on top, so a mode, anchor or size change can still sit near or over 100 ms, date and time mode most of all. If Task 9 shows that, the gate stays not met and Fix C and D are proposed; this is not a surprise to be explained afterwards.

**Held in reserve, not planned (needs the owner's approval if Task 9 shows it is needed):**
- Fix C: build paragraphs with one shared `ui.ParagraphStyle` and prepared `ui.TextStyle`s through `dart:ui` instead of `TextPainter` (removes part of the 40 % creation share; changes how labels are made, so it is a larger change than A and B).
- Fix D: lay the margin out on later frames, so the first frame holds only the cells in view.
- A look at the four over-32 ms scroll frames (F6) if they remain after A and B.

**Risks.**
- The 100 ms first-render limit is close to the 17×17 control's own frame (79 to 133 ms). If the control's startup cost is above the limit, the record says the startup is over, not the square (D8). The date and time mode has two paragraphs per cell and is the likeliest to stay over.
- On a wide window the view can hold 500 or more cells (a 1,440 dp content width at 46 dp cells); the gate is the phone (D1), so the wide case is measured by the resize series and not promised.
- With TalkBack on, `SquareCellSemantics` builds a node per cell for the whole grid. This revision does not change it and does not measure it; it is a separate accessibility concern.
- Each republish exposes at least 3 new columns or rows (about 48 to 80 cells, 10 to 16 ms of layout the first time they are seen) plus about 5 ms to re-record about 400 cells. In the gate's back-and-forth sweep over the same 300 dp, the cells are cached after the first leg, so the gate mostly sees about 5 ms; scrolling into cells not yet seen is not gated and may exceed 16 ms. Today's scroll build p99 is 1.6 to 5.8 ms with no Dart paint at all, so about 4 % of frames (a republish every 0.4 s) could now set the p99 and the worst-frame figure; Fix B may move the failing gate from raster to build. A host test bounds the repaints of a 10 s sweep at 30 and counts the `painterFactory` calls per republish; the margin is changed only by a new measurement.
- The tap target and `cellAt` use the geometry, not the painted region, so selecting a cell is unchanged; a host test covers it.

### Tasks (sequential; none starts before approval)

### Task 7: Lazy labels and the highlight without text (Fix A)

**Files:** modify `canvas/square_label_cache.dart`, `canvas/square_highlight_layer.dart`, `canvas/square_marks_layer.dart`, `canvas/square_labels_layer.dart`; tests `test/canvas/square_label_cache_test.dart`, `square_highlight_layer_test.dart`, `square_marks_layer_test.dart`, `square_labels_layer_test.dart`.

- [ ] **Step 0:** Task 7 is an enabler: no speed-up and no device run is expected before Task 8, and its commit says so. (Tasks 7 and 8 may be merged into one commit if the split proves artificial.)
- [ ] **Step 1 (red):** in `square_label_cache_test.dart`, with the existing `painterFactory` counter: reading `highlightOf` for every cell lays out nothing; `entryAt(n)` lays out that cell once and returns the same entry the second time; the entries built before `recolor` are recoloured and the others are built with the new colours; `dispose` disposes only what was built. Also: painting a drawing through the production layers never calls `entries` (counting `painterFactory`). Run, and see them fail because the API does not exist.
- [ ] **Step 2 (green):** implement `highlightOf` and `entryAt`; move the highlight and marks layers to `highlightOf`; the labels layer reads `entryAt`. `entries` stays as the eager `@visibleForTesting` getter (no caller outside `feature_square` reads it; checked by search).
- [ ] **Step 3:** `"$F/flutter" test` in `packages/feature_square`; every existing test passes unchanged. Lint. Commit `perf(ZOD-NFR-005): lay the square's labels out per cell on first use`.

### Task 8: Paint only the cells in view (Fix B)

**Files:** modify `canvas/square_layer.dart` (`SquareDrawing` gains the cell range), `canvas/square_painter.dart`, `canvas/square_canvas.dart`, the six layers, `board/square_board.dart` and the scroller wiring; tests in `test/canvas/` and `test/board/`.

- [ ] **Step 1 (red):** host tests, each failing first:
  - the range function: the (column, row) to cell-number map is a bijection onto 1 to side² for 9×9, 21×21 and 61×61, and the range of a view rectangle plus the margin is as stated;
  - equivalence: one `SquarePainter` painted twice onto a recording canvas, with no range and with a range, in all three modes and for each of the six layers, with the selected, today, focused and centre cells inside and outside the range: the ranged draw calls are a subset of the full ones with equal arguments, every cell that meets the view is present, and nothing outside the range is drawn; calls are compared by method name, geometry arguments and `Paint` colour, style, stroke width and anti-aliasing, not by identity, `save`, `scale` and `restore` included (a selected cell just outside the range appears once a scroll brings it in);
  - laid-out cells: a first paint with a range lays out only the cells in it (counting `painterFactory`);
  - repaint: a scroll inside the published range does not repaint and one that leaves it does; the page scroll alone, the horizontal scroll alone, a canvas that starts below the fold, and a resize; a 10 s sweep at 300 dp/s repaints at most 30 times;
  - the first paint of a fresh board lays out only the cells in the range (no second paint after a post-frame callback), and a `cellSize` change and a `side` change paint the right cells in the same frame;
  - `cellAt` and selection work for a cell outside the painted range, and all cell semantics nodes still exist (`SquarePainter.semanticsBuilder` uses the geometry);
  - recolouring after a theme change reaches the cells painted so far and those painted later.
- [ ] **Step 2 (green):** implement. The range is a pure function of the view's rectangle, the geometry and the margin, tested on its own.
- [ ] **Step 3:** whole `feature_square` suite (`test/layout/square_scroller_test.dart` and `square_scroller_reveal_test.dart` included, since a reveal now drives a repaint), `astro_mobile` host tests (`test/perf` included), lint, `"$F/dart" test test/architecture`. Commit `perf(ZOD-NFR-005): paint only the visible cells of the square`.

### Task 9: Measure again (one cycle, with the owner's approval)

- [ ] **Step 0 (before any device run): the numbers size-up.** Reproduce on the host why a count typed into the Cells field is not applied when a touch lands outside (a widget test with `enterText` and a pointer-down on the cells summary against `square_size_field.dart`, then the same through the app's tree). Decide whether it is a defect of the harness (a test fix) or of the product (a plan item of its own, with review). Without this NFR-003 cannot close, whatever the label work gives.
- [ ] **Step 1:** build the two profile APKs as before and install them one after the other over `com.zodiann.app.devicetest` only; capture logcat to a file from before the app starts. Run NFR-003 first, then NFR-005, against the **unchanged limits U1 and U2**. Do not repeat a set to get a clean one.
- [ ] **Step 2:** run `square_cpu_profile_test.dart` again to show where the time went after the change, and the scroll's raster time, so F5's hypothesis is shown or dropped.
- [ ] **Step 3:** record the figures in the two records and set each gate's verdict. A gate still not met stops here (D9) with the figures; Fix C and D are then proposed to the owner, not started.

### Task 10: Close the tasks

Task 6 as written, for each task whose gate passed. `docs/PROGRESS.md` (Architecture Conventions) already asks for the device tests to be rerun after a change to the canvas or label cache; this task satisfies it. The `vm_service` dev dependency and `square_cpu_profile_test.dart` stay as the investigation tool, documented in the NFR-005 record.

### Review focus for the plan reviewer

1. F1 to F5 against the profiler record (round 2: the corrections of round 1): is each marked confirmed only where the profile shows it?
2. Fix B: do the six layers and `cellAt`, selection, the focus ring, the today border and the semantics keep their behaviour when only part of the grid is painted? Is "identical inside the viewport" testable with the recording-canvas equivalence tests of Task 8?
3. Does anything outside `feature_square` read `SquareLabelCache.entries` or paint the canvas?
4. Are the Task 9 gates the same limits as U1 and U2, and is the numbers size-up cause treated as its own step?
5. Is the scope the smallest that can pass the gates, with C and D kept out until measured?

### Revision 2 review

**Round 1: approve after corrections.** One Critical, eight Important; no product-owner decision beyond the approval of the revision itself.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The package has no golden images; "goldens unchanged" was not evidence | Applied: equivalence tests on a recording canvas (Task 8 Step 1), goldens removed from the text |
| I1 | Important | Task 7 contradicted itself about `entries` | Applied: it stays as an eager `@visibleForTesting` getter, the layers never call it, a test shows it |
| I2 | Important | Fix A alone gives no speed-up; F3 read as a separate cost | Applied: F3 reworded, Task 7 marked as an enabler (Step 0) |
| I3 | Important | How the view range reaches the painter was unspecified | Applied: `viewRange` notifier, `getTransformTo`, republished only on leaving the range |
| I4 | Important | The margin was undecided, and one measurement cycle cannot tune it | Applied: fixed at 3 cells, repaint rate worked out, bounded by a host test |
| I5 | Important | The numbers size-up cause was not a step | Applied: Task 9 Step 0, host reproduction first |
| I6 | Important | "Confirmed" overstated F1 (anchor, size-down not profiled), F2 (inverted in date and time), per-cell figures | Applied in the plan and the record |
| I7 | Important | The expected effect left out the wait, raster and dispose | Applied |
| I8 | Important | Layer loops by cell number versus a rectangular range | Applied: iterate (column, row), number by the inverse map; bijection test; border and focus layers test intersection |
| M1–M5 | Minor | Semantics test, ownership of the Done tasks' code, `$F` form, the estimate after the margin, the scroller tests | Applied |

**Round 2 (focused): approve after corrections; the cycle ends here (two rounds).** No Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The view range did not exist at the first paint or after a cell-size or side change, and `SquareBoard` owns no `ScrollController` | Applied: the notifier holds the pixel rectangle, set in a render-object wrapper's `paint` before the child paints; listeners use `Scrollable.maybeOf`; two new tests |
| I2 | Important | The repaint-frame cost was understated; Fix B may move the failure from the raster gate to the build gate | Applied: re-derived (10 to 21 ms on first sight of new cells, about 5 ms once cached), stated as a risk, a per-republish layout-count test |
| I3 | Important | "25 to 80 ms" did not follow from about 400 cells at 0.18 to 0.28 ms | Applied: 72 to 115 ms, dates likely over and date and time at risk |
| M1–M5 | Minor | Stale wording, how paint calls are compared, `shouldRepaint` identity, a number for the sweep bound (30), the page viewport's superset | Applied |

**Open for the product owner:**
- **O1: the margin.** 3 cells (about 400 cells at first paint, 72 to 115 ms of layout, likely over the 100 ms limit in dates mode, a republish about every 0.4 s of scrolling) or 1 cell (about 260 cells, 47 to 73 ms, a republish about every 0.14 s). The plan keeps 3 until decided; Fix D is the fallback either way.
- **O2: the scope.** Revision 2 changes product code of the Done tasks ZOD-SQR-005, -007, -008 and -011 inside this validation task, and Task 9 is one more device cycle that needs approval.

## Revision 3: what Revision 2 achieved, and what is proposed for the rest

**Status: proposed; none of it is implemented.** Revision 2 (Tasks 7 and 8) is implemented and measured (commits `167be7e`, `e88a76d`; records `docs/spikes/ZOD-NFR-003-square-refresh-latency.md`, `ZOD-NFR-005-square-61-rendering.md`, `ZOD-NFR-005-profiler-investigation.md`).

### Result of Revision 2

| Gate | Result |
|---|---|
| **NFR-003** | **Met.** 170 of 170 timed events at most 79 ms (limit 100 ms), the cold event 41.8 ms, the numbers size-up measured (typed through the field's text input entry point, because `WidgetTester.enterText` reaches no keyboard on the phone; the blur is a real touch) |
| **NFR-005 first render** | **Met** for every gated start (slowest build 82.8 ms, raster 29.3 ms); the cold start, which is not gated, is 155 ms build and 204 ms raster |
| **NFR-005 layout** | **Met** |
| **NFR-005 scroll** | **Not met.** Build is fine (p99 at most 9.7 ms, no frame over 25 ms); raster p99 is 20.3 to 26.6 ms in 18 of 18 runs (limit 16) and two runs have a raster frame over 32 ms |
| **NFR-005 resize** | **Not met.** Over 100 ms at 25 of 27 changed steps of the 21×21 numbers series (slowest 184 ms), 3 of 7 of the 21×21 dates series (114 ms), and both changed steps of the 61×61 numbers series (151 and 126 ms) |

The Revision 2 tests, in the package and on the phone: `feature_square` 678 tests, `astro_mobile` host tests of `test/perf` 28, architecture 347, lint exit 0, all passing.

### What is still wrong, and why

**R1, the resize steps (confirmed by the measurements, not yet by the profiler): the in-view cells are laid out again at every cell-size change.** A 21×21 square on a window of 700 dp or more has all 441 cells in view, and a 61×61 one about 400; each costs about 0.2 to 0.3 ms to lay out. The cache is rebuilt when the cell size changes, although a cell's text depends only on the mode, the anchor, the step, the zone and the text style, and not on the cell size or the side (`squareCellLabel(mode, anchor, n, stepHours, zone)` and the style of cell `n`).

**R2, the 700 dp step: the label font size changes** (the phone sizes 12 and 11 give way to the theme's cell style at the tablet breakpoint), so those labels really are different text and are laid out again, in numbers and dates mode. A reused cache does not help here; only a cheaper layout does.

**R3, the scroll's raster time: not caused by the labels or the cell count** (refuted F5: 12.4 ms on average with 3,721 cells in the picture, 12.2 ms with about 350; a 17×17 square the same). The Square screen costs about 5 ms more per frame than the Settings and About screens (11.2 against 6.5 and 6.8 ms), the cause of the difference is not found, and a plain Settings screen dragged the same way has a raster p99 of 20.3 ms and a worst frame of 44.9 ms. The top bar's backdrop blur and Skia were tried and are not the answer.

### Proposed work

**Fix E (R1): reuse the laid-out labels across a change of cell size or side.**
- **Keys.** `SquareLabelKey` and `key` stay as they are (existing tests rely on them). A new `layoutKey` (mode, anchor instant and offset, step hours, zone, zone revision, the style's layout comparison, with a consistent `hashCode`) says whether two caches can share laid-out entries. `_cacheFor` order: `key` equal: recolour as now; else `layoutKey` equal and the current cache not disposed: adopt; else a fresh cache.
- **Hand-over is a transfer of ownership.** `SquareLabelCache.adopting(previous, geometry:, style:, colors:, centerInk:)` moves the laid-out entries into the new cache and sets the previous cache's slots to null; the previous cache stays an ordinary lazy cache (not retired, nothing throws), so its post-frame `dispose` disposes nothing that was handed over. The new cache's slot list is sized for the largest square (3,721), so a size change lays out only the cells not yet laid out; `dispose` and `recolor` cover every slot, including cells outside a shrunk square. The marks are rebuilt (they are few). If the style, the colours or the centre ink differ from the previous cache's, `adopting` recolours the handed-over entries by the same code as `recolor` before it returns, so a theme change in the same frame as a size change shows the new colours.
- The painter and the canvas keep working as now: a new cache object means a repaint, the entries are the same objects.
- Tests (red first), with a `painterFactory` that counts layouts and a `TextPainter` subclass that counts `dispose` calls: a cell-size change and a side change lay out nothing for the cells already laid out; the painted calls with a reused cache equal those of a fresh cache for the same inputs (recording canvas, all three modes, the six layers, with and without a view range); a cell-size or side change together with a changed text colour or `SquareColors` paints the new colours (primary and secondary lines, highlighted cells, the centre) exactly as a fresh cache does; the old cache's disposal disposes none of the adopted painters and the new cache's entries stay readable; a chain of two adoptions in one build; 61 to 21 to 61 reuses everything laid out before; unmounting the canvas disposes every painter exactly once; after a shrink the entries outside the square are disposed and recoloured; a change of mode, anchor, step, zone or text layout still builds a fresh cache.
- Expected (an estimate, to be shown by Step 4, not claimed): the resize steps that change only the cell size (about 20 steps of the 21×21 numbers series from 720 dp up and its 660 and 680 dp steps on the phone, the 1,100 dp step of the 61×61 numbers series, and the like) cost a repaint of the cells in view, about 5 to 40 ms, against the limit of 100 ms.
- **Fix E alone cannot make the 700 dp step pass** (R2: the label font changes there, so those labels are new text). The NFR-005 resize gate therefore stays not met by design until Fix C or D is decided; Revision 3 cannot close NFR-005 by itself.
- It does not change what is drawn, only how often the text is laid out.

**Fix C or D (R2): only if the 700 dp step is still over 100 ms after Fix E**, which the measurement will show: numbers 61×61 (151 ms before), numbers 21×21 (120 ms) and dates 21×21 (114 ms) are the candidates. C: build the paragraphs through `dart:ui` with prepared styles (removes part of the creation share, 40 to 60 % of the per-cell time). D: lay out the margin cells on later frames. Each needs its own focused plan, review and approval before it starts.

**Investigation for R3 (no code kept):** find, by ablation on the phone with local, reverted experiments, which part of the Square screen's frame costs the extra 5 ms of raster time and the over-32 ms frames: the page widgets other than the canvas (the controls panel, the legend, the details panel, the sticky axis row), the clip layers, and the number of `saveLayer`s per frame. The result is a list with measured shares; a fix that changes how something is drawn is proposed to the owner separately, because it may touch the design.

**Decision for the owner on R3:** the raster p99 limit is 16 ms (ZOD-NFR-002's D4, U2) and a plain Settings screen on this phone already has 20.3 ms. The plan relaxes no limit. If the investigation shows that the extra cost is the app's baseline and not the square's, the owner chooses between: (a) a separate task for the app-wide raster baseline, with NFR-005 staying In Progress until it is done; (b) reading the criterion against the baseline, **which would be a relaxation of U2 and is the owner's alone to make**. Until then the scroll gate stays not met; the scroll gate depends on Task 12 and that decision, and the 700 dp resize step on Fix C or D.

### Task 11: Fix E

- [ ] **Step 1 (red):** add the tests above to `test/canvas/square_label_cache_lazy_test.dart` and `square_view_test.dart`.
- [ ] **Step 2 (green):** `SquareLabelCache.adopting(...)`, the `layoutKey`, `_cacheFor` in `square_canvas.dart` choosing between reuse and a fresh cache; the previous cache's disposal after the frame skips the handed-over entries.
- [ ] **Step 3:** whole `feature_square` suite, `astro_mobile` host tests, lint, architecture test; commit.
- [ ] **Step 4 (with the owner's approval of a device run):** rerun NFR-005 on the phone; record; if the 700 dp step is over, stop and propose Fix C or D.

### Task 12: Investigate R3

- [ ] **Step 1:** with the owner's approval of the device run, installing over `com.zodiann.app.devicetest` only and never touching `com.zodiann.app`: local ablations, each reverted (after each, `git diff --stat` on the product directories is empty), on the raster probe (`square_raster_probe_test.dart`): the canvas not painted; the controls panel not built; the legend and details not built; the sticky axis row; clips removed. Record the raster average of each.
- [ ] **Step 2:** write the measured shares in the profiler record and present the options to the owner.

### Review focus for the plan reviewer

1. Is it true that a cell's laid-out label depends on nothing in the cache key but mode, anchor, step, zone, zone revision and the text style? Check `squareCellLabel`, `_primaryStyleOf`, `_timeStyleOf` and the label layer's scale-to-fit (done at paint, with the cell size).
2. Is the hand-over of entries between caches safe with the post-frame disposal of the replaced cache, `recolor` and a theme change in the same frame?
3. Does Fix E leave the 700 dp step (R2) as stated, and is the plan right to hold C and D back?
4. Is Task 12 contained (no kept product change) and the R3 decision framed fairly, without relaxing any limit?

### Revision 3 review

**Round 1: approve after corrections.** No Critical finding; the central claim (a cell's laid-out text depends on mode, anchor, step, zone, zone revision and text style only, and the label layer reads painter sizes only) holds against the code.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Adoption during a theme change would keep the old colours | Applied: `adopting` recolours when style, colours or centre ink differ; two tests |
| I2 | Important | The hand-over and disposal contract was unspecified | Applied: transfer of ownership, slots sized to 3,721, marks rebuilt, five tests |
| I3 | Important | The key split and the equivalence test were undefined | Applied: `key` unchanged, a new `layoutKey`, `_cacheFor` order, tests with and without a range |
| M1 | Minor | The list of steps Fix E helps was imprecise; it cannot pass the 700 dp step | Applied |
| M2–M5 | Minor | Estimate wording, "add to" the existing test files, device and revert safeguards in Task 12, the R3 options and the relaxation wording | Applied |

**Waiting for the product owner:** approval of Revision 3 (Task 11, Fix E; Task 12, the raster investigation), and, after the measurement, Fix C or D and the R3 decision.
