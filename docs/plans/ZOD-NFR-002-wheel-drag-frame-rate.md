# ZOD-NFR-002: Wheel Drag Frame Rate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, in one session (the tasks are sequential). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure the frame times of a full-load wheel drag on a mid-range Android phone, decide NFR-P1 from the numbers and a hand drag, and optimize the painter only if it fails.

**Architecture:** A profile build installed beside the app (`com.zodiann.app.devicetest`). It starts the real app over a fake Swiss calculation source that puts 10 bodies where all 45 pairs aspect, so no provider is overridden and no product code changes. An `integration_test` drags the wheel in a circle with a real gesture and reports `FrameTiming` statistics to logcat. A second entry point starts the same load for a drag by hand.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned), `integration_test`, `flutter_test`'s `FrameTimingSummarizer`, Gradle Kotlin DSL, `adb`.

**Spec:** `assets/zodiann-specification.md`, NFR-P1: "Rotating the wheel by dragging runs smoothly, with no visible jumps, even when all 11 bodies and the aspects are shown. Verification: measure frame rate on a mid-range device." Task file: `docs/development/performance-accessibility-reliability/ZOD-NFR-002-measure-and-tune-wheel-drag-frame-rate.md`.

## Global Constraints

- Branch `task/ZOD-NFR-002-wheel-drag-frame-rate`. Never commit to `main`.
- Flutter and Dart by path: `F=/c/Users/user/fvm/versions/3.50.0/bin`. Run test packages one at a time. After a root `pub get`, restore deleted files with `git checkout -- packages/shared_ui/lib/l10n`.
- Physical phone only, no emulator. Never install over, uninstall, open or clear `com.zodiann.app`. Never use `flutter run`, `flutter test -d`, `flutter drive` or `flutter install`; install with `adb install` after checking the APK's package id.
- The repository is public: write `-d <device id>`, never a serial.
- Frame times come from a profile build only.

## Decisions

- **D1. Device:** Galaxy A51 (SM-A515F, Android 13, arm64-v8a, 60 Hz display). It is the mid-range phone at hand; the Galaxy S22 Ultra is not mid-range.
- **D2. Load:** synthetic positions, not a real date, because no real moment gives the task's "all possible aspect chords". Sun to Pluto at `10, 71, 130, 191, 250, 311, 12, 69, 132, 189` degrees (every pair within 3° of a multiple of 60°, so all 45 pairs aspect), all with speed −0.1 (all 10 planet labels carry ℞). The node is the real mean node: 11 markers, 45 chords. Positions are cached during a rotate drag, so fake positions do not change the cost of a frame. The crossings panel, below the fold, is empty with this source.
- **D3. Rotate-wheel mode only.** NFR-P1 names rotating. The change-date drag recomputes positions and is not measured.
- **D4. Pass rule (NFR-P1 gives no number).** In each of 3 runs of 10 s: 99th percentile build time ≤ 16 ms, 99th percentile raster time ≤ 16 ms, no frame over 32 ms in either (two display frames), **and** the product owner sees no jump when dragging by hand. 16 ms is `FrameTimingSummarizer`'s budget. The frame-interval figures (`worst_interval_ms`, `intervals_over_25ms`) are recorded and explained (Task 3 Step 4); they do not gate.
- **D5. Optimization is not planned in advance.** If D4 fails, stop after Task 3, report the numbers and which of build or raster is over, find the cause with DevTools and `superpowers:systematic-debugging`, and add the optimization to this plan as a new task with its own plan review.
- **D6. `FrameTiming` instead of a DevTools session.** The task file's Implementation Details name the DevTools frame profiler. The test reads the engine's `FrameTiming` figures instead, which can be repeated; DevTools is attached only if a jump is seen.

- **D7. Findings (Task 3; details in `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md`).** D4 fails. UI thread: every wheel label is laid out again on every frame (62 % of paint time). Raster thread: not isolated; the top bar's blur and one draw call per tick are suspects.
- **D8. Fix the proven cause first, then measure again (Tasks 5 and 6).** No raster change is made on a suspicion: if raster still fails, Task 7 measures each suspect alone.
- **D9. Drag by hand replaced by displayed frames (needs the product owner's agreement; replaces D4's last condition).** The owner does not do the manual drag. Instead, in scripted slow (one turn in 6 s) and fast (one turn in 1 s) circular drags through Android's input service, the share of displayed frames coming more than 17 ms after the previous one is at most 3 %, as the median of 3 runs at each speed. The 3 % comes from a baseline: the same injector scrolling the page, with no wheel repaint, gave 0.8 to 2.8 %. This counts skipped frames; it does not judge what a person perceives, and finger-to-screen lag stays unmeasured. D4's build and raster limits are unchanged.

## Review Focus

- The drawn load is lighter than claimed (a failed body, a missing chord): the device test asserts 45 chords and 11 markers before measuring (Task 2).
- A profile build installs over the real app: Gradle test and package id check (Task 1).
- The gesture is refused or starts in the dead zone, so idle frames are measured: the test asserts the pointer longitude changed during each run (Task 2).
- Semantics inflate the build time (the wheel's semantics value changes on every move): the test runs with semantics off, and TalkBack is off on the phone (Task 2, Task 3).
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
- [ ] **Step 5: Hand drag.** Build with `-t integration_test/support/full_load_app.dart`, check the id, install the same way, start it. The owner drags the wheel in circles, slowly and fast, for about 30 s and says whether it jumps. Record it as the owner's report. DevTools' performance view may be attached (`"$F/flutter" attach --profile -d <device id> --app-id com.zodiann.app.devicetest`, which installs nothing) if a jump is seen.
- [ ] **Step 6: Write the record:** device model, Android version, commit, build command, load, the three runs' numbers, rendering backend, the hand-drag report, verdict against D4, that the measured frames include the test binding's pointer overlay, and what was not measured (the crossings table with rows, change-date drag, another phone, iOS, a release build, TalkBack on).
- [ ] **Step 7: Commit** `docs(ZOD-NFR-002): record the wheel drag measurement`. If D4 failed, stop here (D5).

### Task 4: Close the task

Only when D4 (build and raster) and D9 passed.

**Files:**
- Modify: the task file (status, criterion with one line of evidence, link to the record), `docs/development/TASKS.md` (status), `docs/PROGRESS.md` (Current Task, Next Recommended Task, Verification, Git State, and under Architecture Conventions: rerun `wheel_drag_performance_test.dart` on a phone, as a **profile** APK (performance tests only; other device tests stay debug), after a change to the wheel's painter, layers, drag surface or screen rebuild scope)

- [ ] **Step 1: Verify** with `superpowers:verification-before-completion`: `"$F/dart" run melos run lint`, `"$F/dart" test test/architecture`, `"$F/flutter" test` in `apps/astro_mobile`; `git diff --stat main -- 'apps/*/lib' 'packages/*/lib'` is empty.
- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`); resolve Critical and Important findings.
- [ ] **Step 3: Update the documents**, scan `git log -p origin/main..HEAD` for device serials, commit `docs(ZOD-NFR-002): record completion`, push, open the PR, record its link.

### Task 5: Lay each wheel label out once

**Files:**
- Create: `packages/feature_wheel/lib/src/canvas/wheel_text_cache.dart`
- Modify: `canvas/wheel_layer.dart` (`WheelPaintContext`), `canvas/wheel_painter.dart`, `canvas/wheel_canvas.dart`, `canvas/sign_ring_layer.dart`, `canvas/degree_scale_layer.dart`, `canvas/body_markers_layer.dart`
- Test: create `packages/feature_wheel/test/canvas/wheel_text_cache_test.dart`; modify the six files that build a `WheelPaintContext` or `WheelPainter`, to pass a `WheelTextCache()`: `aspect_chords_layer_test.dart`, `body_markers_layer_test.dart`, `degree_scale_layer_test.dart`, `pointer_layer_test.dart`, `sign_ring_layer_test.dart`, `wheel_canvas_test.dart`

**Interfaces:**
- Produces: `final class WheelTextCache` with `TextPainter painterFor(TextSpan span, {required TextDirection textDirection, StrutStyle? strutStyle})` (returns a laid-out painter, the same instance for equal arguments), `void endPaint()` (disposes every painter not requested since the previous call), `void clear()` and `void dispose()` (both dispose everything held), and `int get length`. `WheelPaintContext.text` and `WheelPainter.text` are required and carry it; layers paint the returned painter and never dispose it; `WheelPainter.paint` calls `endPaint()` after the last layer, so the cache holds one frame of labels, however often their text changes (a change-date drag changes the degree labels).
- `WheelCanvas` becomes a `StatefulWidget` that owns the cache, disposes it, and clears it when `PaintingBinding.instance.systemFonts` fires, so the next paint lays out with the new fonts, as today. The cache takes no part in `shouldRepaint`.

- [ ] **Step 1: Failing tests:** equal arguments return the identical painter and `length` stays 1; a different text, colour, size, text direction or strut adds an entry; `endPaint` disposes what was not requested since the last one and keeps the rest; `clear` empties it; painting the full wheel at many pointer longitudes and many sets of body longitudes leaves `length` no larger than one paint of the wheel needs.
- [ ] **Step 2: Run them and see them fail.**
- [ ] **Step 3: Implement.** Keyed by `(span, textDirection, strutStyle)`; `TextSpan` and `StrutStyle` have value equality. These are all the arguments the three layers pass to `TextPainter`, and each calls `layout()` without constraints.
- [ ] **Step 4: Verify:** `"$F/flutter" test` in `packages/feature_wheel` and the root `test/design/wheel_*_png_test.dart` pass **with no reference image or expected drawing changed**; lint and `test/architecture` pass.
- [ ] **Step 5: Commit** `perf(ZOD-NFR-002): lay each wheel label out once`.

### Task 6: Keep the drag driver and measure again

**Files:**
- Create: `tool/wheel_drag/Circle.java` (the injector: arguments centre x, centre y, radius, seconds, seconds per turn; 120 moves a second), `tool/wheel_drag/README.md` (build with `javac` and `d8`, run with `app_process`, count with `timestats`, the scroll baseline of D9, the check that the test app is in front before any touch, removal from the phone)
- Modify: `docs/spikes/ZOD-NFR-002-wheel-drag-frame-rate.md` (an "After the label cache" section)

- [ ] **Step 1:** Add the two files; no change to the app. Commit `test(ZOD-NFR-002): drive circular drags on the phone`.
- [ ] **Step 2:** Run the Task 3 test build (three runs) and the scripted drags (D9) on the Galaxy A51, under the Task 3 preconditions. Record every figure and commit.
- [ ] **Step 3: Gate.** If D4's build and raster limits and D9 all pass, go to Task 4. If build still fails, stop and report. If only raster or D9 fails, go to Task 7.

### Task 7: Isolate the raster cost (only if Task 6 says so)

Throwaway local edits, **never committed**, reverted after each build (`git status --short` clean afterwards).

- [ ] **Step 1:** Build and measure with only the top bar's `BackdropFilter` removed.
- [ ] **Step 2:** Build and measure with only the degree ticks drawn as one path per tick class.
- [ ] **Step 3:** Record both, then **stop**. The chosen change, its effect on the design (the blur is visible when the page is scrolled under the bar) and its tests are added to this plan as a new task, reviewed, and approved before it is made.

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
