# ZOD-NFR-002: Wheel Drag Frame Rate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, in one session (the tasks are sequential). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure the frame times of a full-load wheel drag on a mid-range Android phone, decide NFR-P1 from the numbers and a drag on the phone (D9), and optimize the painter only if it fails.

**Architecture:** A profile build installed beside the app (`com.zodiann.app.devicetest`). It starts the real app over a fake Swiss calculation source that puts 10 bodies where all 45 pairs aspect, so no provider is overridden and the harness changes no product code. An `integration_test` drags the wheel in a circle with a real gesture and reports `FrameTiming` statistics to logcat. A second entry point starts the same load for a drag by hand.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned), `integration_test`, `flutter_test`'s `FrameTimingSummarizer`, Gradle Kotlin DSL, `adb`.

**Spec:** `assets/zodiann-specification.md`, NFR-P1: "Rotating the wheel by dragging runs smoothly, with no visible jumps, even when all 11 bodies and the aspects are shown. Verification: measure frame rate on a mid-range device." Task file: `docs/development/performance-accessibility-reliability/ZOD-NFR-002-measure-and-tune-wheel-drag-frame-rate.md`.

## Global Constraints

- Branch `task/ZOD-NFR-002-wheel-drag-frame-rate`. Never commit to `main`.
- Flutter and Dart by path: `F=/c/Users/user/fvm/versions/3.50.0/bin`. Run test packages one at a time. After a root `pub get`, restore deleted files with `git checkout -- packages/shared_ui/lib/l10n`.
- Physical phone only, no emulator. Never install over, uninstall, open or clear `com.zodiann.app`. Never use `flutter run`, `flutter test -d`, `flutter drive` or `flutter install`; install with `adb install` after checking the APK's package id.
- The repository is public: write `<device id>` (`adb -s`, `flutter -d`), never a serial.
- Frame times come from a profile build only.

## Decisions

- **D1. Device:** Galaxy A51 (SM-A515F, Android 13, arm64-v8a, 60 Hz display). It is the mid-range phone at hand; the Galaxy S22 Ultra is not mid-range.
- **D2. Load:** synthetic positions, not a real date, because no real moment gives the task's "all possible aspect chords". Sun to Pluto at `10, 71, 130, 191, 250, 311, 12, 69, 132, 189` degrees (every pair within 3° of a multiple of 60°, so all 45 pairs aspect), all with speed −0.1 (all 10 planet labels carry ℞). The node is the real mean node: 11 markers, 45 chords. Positions are cached during a rotate drag, so fake positions do not change the cost of a frame. The crossings panel, below the fold, is empty with this source.
- **D3. Rotate-wheel mode only.** NFR-P1 names rotating. The change-date drag recomputes positions and is not measured.
- **D4. Pass rule (NFR-P1 gives no number).** In each of 3 runs of 10 s: 99th percentile build time ≤ 16 ms, 99th percentile raster time ≤ 16 ms, no frame over 32 ms in either (two display frames), **and** the product owner sees no jump when dragging by hand (last condition: see D9). 16 ms is `FrameTimingSummarizer`'s budget. The frame-interval figures (`worst_interval_ms`, `intervals_over_25ms`) are recorded and explained (Task 3 Step 4); they do not gate.
- **D5. Optimization is not planned in advance.** If D4 fails, stop after Task 3, report the numbers and which of build or raster is over, find the cause with DevTools and `superpowers:systematic-debugging`, and add the optimization to this plan as a new task with its own plan review.
- **D6. `FrameTiming` instead of a DevTools session.** The task file's Implementation Details name the DevTools frame profiler. The test reads the engine's `FrameTiming` figures instead, which can be repeated; DevTools is attached only if a jump is seen.

- **D7. Findings (details in `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md`).** D4 fails. UI thread: every wheel label is laid out again on every frame (62 % of paint time). Raster thread: the 348 separate tick draws; batched into one path per class, raster p99 and worst pass (8.4 ms average, from 13.3). The top bar's blur costs 1 to 1.5 ms and stays: raster passes with it, and it is part of the design.
- **D8. Both causes are known; fix them, then measure.** Order of what remains: Task 5, Task 8, Task 6 Steps 2 and 3, Task 4. No permanent app-code change until the product owner approves Tasks 5 and 8.
- **D9. Displayed frames in place of the hand drag (limits proposed, not yet agreed).** The implementing session performs scripted slow (one turn in 6 s) and fast (one turn in 1 s) circular drags and states what can and cannot be verified. **D4's limits stay as they are: p99 ≤ 16 ms and no frame over 32 ms, build and raster.** Proposed for the displayed frames, 5 runs at each speed: at each speed the median share of late frames (over 17 ms after the previous) is at most **2 %** and no single run is over **3 %**, and no gap is longer than one skipped frame (no count in a histogram bucket above `33ms`; a 32 ms cap on gaps would forbid every skipped frame, which the plain page scroll does not meet). The session counts only if its own scroll baseline (5 runs at each speed) has a median of at most 1 % at each speed. Scroll baselines measured: unchanged build 0.8 to 2.8 % (6 runs, earlier session) and 0 to 3.7 % (20 runs); builds with less raster work 0 to 0.8 % (18 runs, one session), of which the tick-path build, the closest to the planned one, is 6 runs at 0 to 0.3 %. Wheel drags on the unchanged app gave 6 to 30 %. Why 2 % and 3 %: the median limit is about 2.5 times the highest scroll figure of the builds with less raster work (0.8 %), and both limits are well below the lowest wheel figure of the unchanged app (6 %). Not yet shown: that the fixed app reaches the limits; no build has been under 2 % on the fast drag (best 5.6 to 10.4 %, labels unfixed). Run-to-run noise is as large as the limit. This counts skipped frames; it does not judge what a person perceives, and finger-to-screen lag stays unmeasured, so a close by D9 is recorded as "passed by frame count; not judged by eye".

## Review Focus

- The drawn load is lighter than claimed (a failed body, a missing chord): the device test asserts 45 chords and 11 markers before measuring (Task 2).
- A profile build installs over the real app: Gradle test and package id check (Task 1).
- The gesture is refused or starts in the dead zone, so idle frames are measured: the test asserts the pointer longitude changed during each run (Task 2).
- Semantics inflate the build time (the wheel's semantics value changes on every move): the test runs with semantics off, and TalkBack is off on the phone (Task 2, Task 3).
- A layer bypasses the label cache: the identical-paragraph test (Task 5).
- A stale or disposed label after a theme, size, motion or font change: the key, `fontsChange` and unmount tests (Task 5).
- The cache grows during a change-date drag: the many-longitudes test (Task 5).
- Batched ticks drift from their places or take the wrong width or colour: the path-contour tests and the unchanged fidelity test (Task 8).
- The scripted drag misses the wheel and only scrolls the page: the before and after screenshots (Task 6).
- Warm-up or late-delivered timings mix into a run: a warm-up spin, then 2 s drains before and after each run (Task 2).

---

### Task 1: A profile build that installs beside the app

**Files:**
- Modify: `apps/astro_mobile/android/app/build.gradle.kts` (a new `androidComponents` block after `android { … }`)
- Create: `apps/astro_mobile/test/device_test_build_test.dart`

**Interfaces:**
- Produces: `flutter build apk --profile -PzodiannDeviceTest=true` yields package `com.zodiann.app.devicetest`.

- [ ] **Step 1: Write the failing test** (read the Gradle file as text, as `platform_versions_test.dart` does):

The test is `apps/astro_mobile/test/device_test_build_test.dart`: the debug block sets the suffix under the property; the profile **variant** gets the id through `androidComponents { onVariants(selector().withBuildType("profile")) … applicationId.set("com.zodiann.app.devicetest") }` under the same property; nothing else changes the id (one `applicationIdSuffix`, one `applicationId.set(`).

- [ ] **Step 2: Run it and see it fail.** In `apps/astro_mobile`: `"$F/flutter" test test/device_test_build_test.dart`. Expected: the profile test and the count test fail, the debug test passes.
- [ ] **Step 3: Add the `androidComponents` block** after `android { … }`, with a comment saying why. A `profile` **build type** block cannot be used: Flutter copies the app's profile build type to every plugin library, and a library refuses an application id suffix. Release stays unchanged.
- [ ] **Step 4: Run the test again.** Expected: 3 passed.
- [ ] **Step 5: Check the real package ids.** In `apps/astro_mobile`, with `AAPT="$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/aapt2"`:
  - `"$F/flutter" build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true` then `"$AAPT" dump packagename build/app/outputs/flutter-apk/app-profile.apk` prints `com.zodiann.app.devicetest`.
  - The same build without `-P` prints `com.zodiann.app`. No device command.
- [ ] **Step 6: Lint and commit.** Root: `"$F/dart" run melos run lint` exit 0, then commit `build(ZOD-NFR-002): give a profile device test build its own id`.

### Task 2: The full load and the measurement

**Files:**
- Create: `apps/astro_mobile/integration_test/support/full_load.dart`
- Create: `apps/astro_mobile/integration_test/support/full_load_app.dart`
- Create: `apps/astro_mobile/integration_test/wheel_drag_performance_test.dart`
- Create: `apps/astro_mobile/test/perf/full_load_test.dart`

**Interfaces:**
- Consumes: `EphemerisDependencies`, `ephemerisOverrides` (`src/di/ephemeris_wiring.dart`); `bootstrapOverrides` (`src/bootstrap.dart`); `startZodiann` (`main.dart`); `SwissCalculationSource`, `SwissCalcResult`, `swissAdapterFlags` (`package:ephemeris_swiss`).
- Produces: `const List<double> fullLoadLongitudes` (index = Swiss body id 0 to 9) and `EphemerisDependencies fullLoadDependencies()`. The dependencies follow `test/di/support/fake_ephemeris_dependencies.dart`: the primary source "loads", its calculation source answers both `calcUt` and `calcTt` with D2's longitude, speed −0.1, `swissAdapterFlags` and an empty error; there is no backup. The source class is `const` and holds no state, because the crossing search sends it to another isolate.

- [ ] **Step 1: Write the failing host test** `test/perf/full_load_test.dart`:

```dart
test('the full load is 11 markers and all 45 chords', () async {
  final container = ProviderContainer.test(
    overrides: await ephemerisOverrides(fullLoadDependencies()),
  );
  final results = computeWheelPositions(
    container.read(wheelEphemerisProvider),
    DateTime.utc(2026, 12, 14),
  );
  expect(wheelFailedBodies(results), isEmpty);
  expect(wheelAspectChords(results), hasLength(45));
  final markers = wheelMarkers(
    results,
    separation: BodySpread.compactSeparation,
  );
  expect(markers, hasLength(11));
  expect(
    markers.where((m) => m.motion == BodyMotion.retrograde),
    hasLength(10),
  );
});
```

- [ ] **Step 2: Run it and see it fail** (`"$F/flutter" test test/perf/full_load_test.dart`): the imported file does not exist.
- [ ] **Step 3: Write `full_load.dart`.** Run the test again. Expected: 1 passed.
- [ ] **Step 4: Write `full_load_app.dart`:** `Future<void> main() => startZodiann(ephemeris: fullLoadDependencies());`, with a comment giving the build command of Task 3 Step 5.
- [ ] **Step 5: Write `wheel_drag_performance_test.dart`.** Head comment: how to build, install, start and read it (Task 3), and that it measures and judges nothing. Contents:
  - `IntegrationTestWidgetsFlutterBinding`, `framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive`; one `testWidgets` with `semanticsEnabled: false`.
  - Start: `bootstrapOverrides(store: PrefsSettingsStore(SharedPreferencesAsync()), deviceLocales: tester.binding.platformDispatcher.locales, ephemeris: fullLoadDependencies())`, then `tester.pumpWidget(ProviderScope(overrides: …, child: const ZodiannApp()))`.
  - Expect `find.byType(WheelScreen)` to find one widget, take `l10n` as `ZodiannLocalizations.of(tester.element(find.byType(WheelScreen)))`, then wait (bounded at 60 s, pumping every 200 ms) until `find.text(l10n.crossingsComputing)` finds nothing.
  - Load check, from the `WheelPainter` of the one `CustomPaint` under `WheelCanvas`: `layers.whereType<AspectChordsLayer>().single.chords` has length 45, `layers.whereType<BodyMarkersLayer>().single.markers` has length 11.
  - Drag path: centre = canvas top-left + `WheelGeometry.fit(canvasSize, painter.proportions).center`; radius = that geometry's `ringRadius(proportions.innerDiscRadius)`; expect the whole circle to be on screen. One touch gesture, one revolution per 3 s, angle taken from one `Stopwatch`, one `moveTo` then one `pump()` per frame.
  - Sequence, finger down throughout: spin 3 s (warm-up); then 3 times: wait 2 s, add a timings callback, spin 10 s, wait 2 s, remove it. Expect the painter's `state.pointerLongitude` to differ between the start of a run and after its first second.
  - Output, one `print` line each (each with `// ignore: avoid_print`, as the other integration tests do): `PERF env` with `refreshRate`, logical size, device pixel ratio and `semantics` (`SemanticsBinding.instance.semanticsEnabled`, expected `false`); `PERF run <n> <json>`, the JSON holding only these keys of `FrameTimingSummarizer(timings).summary`: `frame_count`; `average_`, `90th_percentile_`, `99th_percentile_` and `worst_` for `frame_build_time_millis` and `frame_rasterizer_time_millis`; `missed_frame_build_budget_count`; `missed_frame_rasterizer_budget_count` (a whitelist: the whole map is longer than one logcat line). Add `worst_interval_ms` and `intervals_over_25ms`, from the differences between consecutive `timing.timestampInMicroseconds(FramePhase.vsyncStart)` values of the run's timings.
- [ ] **Step 6: Lint and build.** Root: `"$F/dart" run melos run lint` exit 0, and `"$F/dart" test test/architecture` passes. In `apps/astro_mobile`: the Task 1 profile build with `-t integration_test/wheel_drag_performance_test.dart`, and again with `-t integration_test/support/full_load_app.dart`, both succeed.
- [ ] **Step 7: Commit** `test(ZOD-NFR-002): measure frame times of a full-load wheel drag`.

### Task 3: Measure on the phone

**Files:**
- Create: `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md`

- [ ] **Step 1: Preconditions.** `ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"`; `"$ADB" devices` shows `device` (it showed `offline` on 2026-12-14); `"$ADB" -s <device id> shell getprop ro.product.model` prints `SM-A515F`. TalkBack off, battery saver off, screen kept awake. `"$ADB" -s <device id> shell settings get secure enabled_accessibility_services` prints `null` or nothing; record what it prints otherwise. If Step 3 shows `semantics` true, the measured load is heavier than the app without a service: a result that passes D4 stands and is recorded as such; a result that fails is measured again with the service off (the owner switches it). Ask the owner before installing: this replaces the earlier test build in `com.zodiann.app.devicetest`, if one is there.
- [ ] **Step 2: Install and start the test.** Build the test APK (Task 2 Step 6), check its package id (Task 1 Step 5), then `"$ADB" -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk`, `logcat -c`, `shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`.
- [ ] **Step 3: Read the result** after about 90 s: `logcat -d -s flutter` shows `PERF env`, three `PERF run` lines and `All tests passed!`. If the profile build prints no test output, stop and report; do not switch to a debug build. Also record the rendering backend line logcat prints at start (Impeller, Vulkan or OpenGL ES).
- [ ] **Step 4: Check the numbers make sense:** `refreshRate` is 60; each `frame_count` is near 600. A much lower count, or intervals over 25 ms, is not assumed to be the test's fault: find out whether the test failed to pump every display frame or the app missed frames before judging, and record which.
- [ ] **Step 5: Hand drag.** Not run by the product owner; see D9. (The `full_load_app.dart` build made here is what Task 6 drags.)
- [ ] **Step 6: Write the record:** device model, Android version, commit, build command, load, the three runs' numbers, rendering backend, the hand-drag report, verdict against D4, that the measured frames include the test binding's pointer overlay, and what was not measured (the crossings table with rows, change-date drag, another phone, iOS, a release build, TalkBack on).
- [ ] **Step 7: Commit** `docs(ZOD-NFR-002): record the wheel drag measurement`. If D4 failed, stop here (D5).

### Task 4: Close the task

Runs last (order in D8). Only when D4 (build and raster) and D9 passed.

**Files:**
- Modify: the task file (status, criterion with one line of evidence, link to the record), `docs/development/TASKS.md` (status), `docs/PROGRESS.md` (Current Task, Next Recommended Task, Verification, Git State, and under Architecture Conventions: rerun `wheel_drag_performance_test.dart` on a phone, as a **profile** APK (performance tests only; other device tests stay debug), after a change to the wheel's painter, layers, drag surface or screen rebuild scope)

- [ ] **Step 1: Verify** with `superpowers:verification-before-completion`: `"$F/dart" run melos run lint`, `"$F/dart" test test/architecture`, then, one at a time, `"$F/flutter" test` in `packages/feature_wheel` and in `apps/astro_mobile`. `git diff --stat main -- ':(glob)apps/*/lib/**' ':(glob)packages/*/lib/**'` lists only files under `packages/feature_wheel/lib` (Task 5's), plus those of Task 8.
- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`); resolve Critical and Important findings.
- [ ] **Step 3: Update the documents**; record under Architecture Conventions that wheel layers draw text only through `context.text`, and mark the deferred WHL-002 and WHL-003 `TextPainter` minors in PROGRESS as resolved (Task 8 closes the per-tick `Paint` part of the WHL-003 item; the `degreeTicks()` list stays open). Scan `git log -p origin/main..HEAD` for device serials, commit `docs(ZOD-NFR-002): record completion`, push, open the PR, record its link.

### Task 5: Lay each wheel label out once

Runs first of what remains (D8).

**Files:**
- Create: `packages/feature_wheel/lib/src/canvas/wheel_text_cache.dart`
- Modify: `canvas/wheel_layer.dart` (`WheelPaintContext`), `canvas/wheel_painter.dart`, `canvas/wheel_canvas.dart`, `canvas/sign_ring_layer.dart`, `canvas/degree_scale_layer.dart`, `canvas/body_markers_layer.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export `src/canvas/wheel_text_cache.dart`); the "disposes its paragraphs" comments in `sign_ring_layer_test.dart` and `degree_scale_layer_test.dart`
- Test: create `packages/feature_wheel/test/canvas/wheel_text_cache_test.dart`; modify the six files that build a `WheelPaintContext` or `WheelPainter`, to pass a `WheelTextCache()`: `aspect_chords_layer_test.dart`, `body_markers_layer_test.dart`, `degree_scale_layer_test.dart`, `pointer_layer_test.dart`, `sign_ring_layer_test.dart`, `wheel_canvas_test.dart`

**Interfaces:**
- Produces: `final class WheelTextCache` with `TextPainter painterFor(TextSpan span, {required TextDirection textDirection, StrutStyle? strutStyle})` (returns a laid-out painter, the same instance for equal arguments), `void endPaint()` (disposes every painter not requested since the previous call), `void clear()` and `void dispose()` (both dispose everything held), and `int get length`; `painterFor` after `dispose` throws `StateError`, as `SquareLabelCache` does. `WheelPaintContext.text` and `WheelPainter.text` are required and carry it; layers paint the returned painter and never dispose it; `WheelPainter.paint` calls `endPaint()` after the last layer, so the cache holds one frame of labels, however often their text changes (a change-date drag changes the degree labels).
- `WheelCanvas` becomes a `StatefulWidget` that owns the cache, disposes it, and clears it when `PaintingBinding.instance.systemFonts` fires, so the next paint lays out with the new fonts, as today. The cache takes no part in `shouldRepaint`.

- [ ] **Step 1: Failing tests.** Cache: equal arguments return the identical painter and `length` stays 1; a different text, colour, size, text direction or strut adds an entry; `endPaint` disposes what was not requested since the last one and keeps the rest; `clear` empties it; `painterFor` after `dispose` throws `StateError`. Layers: painting the full wheel (all layers, 11 markers) twice with one cache at different pointer longitudes draws 58 paragraphs per frame, every paragraph of the second frame is `identical` to one of the first, and `length` equals 12 sign glyphs + 2 degree numbers ("10", "20") + 11 body glyphs + the number of distinct body degree labels; after many sets of body longitudes `length` still equals that figure for the last set. `WheelCanvas` widget tests: (a) after a pump, send `{'type': 'fontsChange'}` on the `flutter/system` channel (`tester.binding.defaultBinaryMessenger.handlePlatformMessage`, `JSONMessageCodec`) and expect the painter's `text.length` to be 0; (b) take a painter from the cache, replace the canvas with a `SizedBox`, expect `painter.debugDisposed` and `length` 0, then send `fontsChange` again and expect no exception. Tests that create a `WheelTextCache` dispose it with `addTearDown`.
- [ ] **Step 2: Run them and see them fail.** In `packages/feature_wheel`: `"$F/flutter" test test/canvas/wheel_text_cache_test.dart`. Expected: compile failure, `WheelTextCache` is not defined.
- [ ] **Step 3: Implement.** Keyed by `(span, textDirection, strutStyle)`; `TextSpan` and `StrutStyle` have value equality. These are all the arguments the three layers pass to `TextPainter`, and each calls `layout()` without constraints.
- [ ] **Step 4: Verify:** `"$F/flutter" test` in `packages/feature_wheel` (its layer and `*_fidelity_test.dart` files are the drawing guards), then in `apps/astro_mobile`, all passing with no fixture, tolerance or expected draw changed; root `"$F/dart" run melos run lint` exit 0 and `"$F/dart" test test/architecture` passes.
- [ ] **Step 5: Commit** `perf(ZOD-NFR-002): lay each wheel label out once`.

### Task 6: Keep the drag driver and measure again

Steps 2 and 3 run after Tasks 5 and 8 (D8).

**Files:**
- Create: `tool/wheel_drag/Circle.java` (the injector: arguments centre x, centre y, radius, seconds, seconds per turn; 120 moves a second) and `tool/wheel_drag/README.md`: build with `javac` and `d8` into a temporary directory outside the repository; run with `app_process`; the exact `dumpsys SurfaceFlinger --timestats` enable, clear, dump and disable commands, the layer read, the present-to-present histogram and the first bucket counted as late; a 9 s slow drag (1.5 turns) and a 9.5 s fast drag (9.5 turns), the 6 s window starting 2 s in; the first bucket above `33ms`; how centre and radius in device pixels are obtained; the scroll baseline of D9; `-s <device id>` in every `adb` command; the check that the test app is in front before any touch; removal from the phone
- Modify: `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md` (an "After the fixes" section)

- [x] **Step 1:** Add the two files; no change to the app. Commit `test(ZOD-NFR-002): drive circular drags on the phone`.
- [x] **Step 2:** D9's limits and the single-spike rule are agreed by the product owner before this step. Build the Task 3 test APK, check its id, install, make three runs. Then build with `-t integration_test/support/full_load_app.dart`, check the id, install, and run the D9 drags and the scroll baseline (5 runs of each) in the same session, under the Task 3 preconditions. Scroll the page back to the top after the baseline, before any wheel drag. Each wheel drag lasts a non-whole number of turns, and screenshots before and after it (outside the counted window) show that the wheel turned and the page did not scroll; a run without this proof does not count. Record every figure, the commit, and the battery and thermal state; commit `docs(ZOD-NFR-002): measure after the fixes`.
- [x] **Step 3: Gate.** (Result: not met; see the record. Task 4 does not run.) If D4's build and raster limits and D9 all pass, go to Task 4. A single frame over a limit fails the gate like any other, and is reported with its details; the set is not repeated to get a clean one. If only the session's baseline is over D9's 1 %, the session does not count: repeat the D9 drags and baseline once (the D4 runs stand), then report. Otherwise stop and report; no limit is changed to fit a result.

### Task 7: Isolate the raster cost

Done; results in the record.

Throwaway local edits, **never committed**, reverted after each build (`git status --short` clean afterwards). Under the Task 3 preconditions, each variant and, in the same session, an unedited build are built twice with the same edit: the Task 3 test APK (three runs) and the `full_load_app.dart` APK (the D9 drags). Raster average, p99 and worst from `FrameTiming` decide between the suspects; the D9 figures are recorded only, because the UI thread is still slow at this point. The record (`docs/spikes/…`) holds each edit's diff.

- [x] **Step 1:** Build and measure with only the top bar's `BackdropFilter` removed.
- [x] **Step 2:** Build and measure with only the degree ticks drawn as one path per tick class.
- [x] **Step 3:** Record both (with a combined variant), then **stop**. The fix is Task 8.

### Task 8: Draw the ticks as one path per class

Runs after Task 5 (D8).

**Files:**
- Modify: `packages/feature_wheel/lib/src/canvas/degree_scale_layer.dart`
- Test: `packages/feature_wheel/test/canvas/degree_scale_layer_test.dart`

**Interfaces:**
- Consumes: `context.text` (Task 5) for the labels.
- Produces: `DegreeScaleLayer.paint` calls `drawPath` three times, in `TickClass` order, each path holding that class's ticks as separate contours (`moveTo` the outer end, `lineTo` the inner end) in ascending degree, with that class's width, colour, butt cap and stroke style; then the 24 labels. No `drawLine`. `degreeTicks()` is unchanged.

- [ ] **Step 1: Failing tests.** Replace the `drawLine` reads with the contours of the three paths (`Path.computeMetrics`, the positions at offsets 0 and `length`): 288, 36 and 24 contours at the closed-form points (both tables, pointers 0, 123.4, 359.9, tolerance 0.01); R = 150 halves them; one `Paint` per class with today's width, colour, cap and style in both themes; the draws are exactly three paths and then 24 paragraphs; a radius of 1 gives finite points. In the default-canvas `paints` test, `..line()` becomes `..path()`. No read of `#drawLine` remains in the file except the assertion that there are none; the R = 150 and radius-1 tests assert the contour counts before looping, so they cannot pass on nothing.
- [ ] **Step 2: Run and see them fail:** `"$F/flutter" test test/canvas/degree_scale_layer_test.dart` in `packages/feature_wheel`. Expected: no `drawPath` found.
- [ ] **Step 3: Implement.** Update the class doc ("a tick, then its label"), the "One `Paint` per line" comment and the default-canvas test's "only lines after them" comment. The paths are drawn before the labels, the kit's order; the experiment drew them after, and the difference is assumed negligible, not measured.
- [ ] **Step 4: Verify:** as Task 5 Step 4, except for the degree-scale expectations rewritten in Step 1; `degree_scale_fidelity_test.dart` passes with no fixture or tolerance changed.
- [ ] **Step 5: Commit** `perf(ZOD-NFR-002): draw the degree ticks as one path per class`.

## Plan review

**Round 1: needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The Gradle test pattern could not match past a comment | Applied |
| C2 | Critical | The result line would be cut off in logcat before `frame_count` | Applied: a key whitelist |
| I1 | Important | Skipped frames were not measured | Applied: frame-interval figures, and Task 3 Step 4 reworded |
| M1–M8 | Minor | `print` lint, `l10n` undefined, empty crossings panel, ℞ wording, `flutter attach` flags, pointer overlay, lint before the Task 1 commit, profile APK convention | Applied |
| U1 | User decision | The pass rule | Resolved: D4 |
| U2 | User decision | `FrameTiming` in place of a DevTools session | Resolved: D6 |

**Round 2 (focused): needs user decision.** No Critical or Important finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M9 | Minor | U2 was not stated as a choice; D4 did not say whether the interval figures gate | Applied: D4, D6 |

**Open items:** none.

**Revision (focused):** Task 2 Step 5 and Task 3 Step 1 check that semantics are really off, because an accessibility service on the phone keeps them on whatever the test asks for.

**Revision: findings, label cache and raster isolation. Round 1: needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | Task 4 required an unchanged `lib/` and never ran the `feature_wheel` tests | Applied |
| I1–I2 | Important | Task 5 tests passed with layers ignoring the cache; font change and unmount untested | Applied |
| I3–I4 | Important | Missing barrel export; root PNG tests are not drawing guards; no commands | Applied |
| I5–I6 | Important | D9 could pass without turning the wheel; Tasks 6 and 7 not repeatable | Applied |
| I7 | Important | Review Focus not updated | Applied |
| M1–M7 | Minor | Stale wording, task order, build output, use after dispose, close-out notes | Applied |
| U1 | User decision | D9 in place of the hand drag | Open; D9 now also caps the longest interval |
| U2 | User decision | Raster isolation before or after the label fix | Open; D8 takes "before" |

**Round 2 (focused): needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| I8 | Important | A 9 s fast drag is a whole number of turns | Applied |
| I9–I11 | Important | Task 7 builds and deciding figure; raster task written before Task 5; headers did not show the order | Applied |
| M8–M11 | Minor | Approval gate, alternative's gate, the 50 ms bucket, PROGRESS line | Applied |

**Revision: rendering experiments and Task 8. Round 1: needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The tool README used `adb -d <device id>`, which does not work | Applied; its build commands run |
| I1–I2 | Important | The baseline explanation and D9's justification | Applied |
| I3 | Important | Two old tick tests would pass on no draws | Applied |
| I4 | Important | No rule for the screenshot proof | Applied |
| M1–M7 | Minor | Stale wording and Task 8 details | Applied |
| U1 | User decision | D9's limits | Open |
| U2 | User decision | A single slow frame fails D4 | Open; Step 3 takes "it fails" |

**Open items:** D9's limits; U2.
