# ZOD-WHL-019: Tap a positions-table row to snap the wheel — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tapping a body's row in the positions table turns the wheel until that body is under the pointer (WH-13).

**Architecture:** `WheelController` owns the snap, as it owns the playback timer: `snapTo(longitude, animate:)` drives a `Ticker` that writes `WheelState.pointerLongitude` each frame. No new state field and no new provider. The tapping widget reads the reduced-motion setting and passes `animate`; a finger landing on the wheel cancels a running snap.

**Tech Stack:** Flutter 3.50.0 (FVM pin), Riverpod `Notifier`, `Ticker` and `Curves.easeInOutCubic`, `signedDegreesBetween` and `normalizeDegrees` from `astro_core`, gen-l10n in `shared_ui`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-019-implement-tap-row-to-snap-wheel-animation.md`; specification WH-13; `design-reference/zodiann/MASTER.md` §12.

**Branch:** `task/ZOD-WHL-019-row-snap` (from `main` @ `36d9a12`).

**Dependencies:** ZOD-WHL-010 is Done. ZOD-WHL-018 is merged and stays In Progress only for its phone-screenshot criterion, which this task does not need.

## Global Constraints

- Snap: 450 ms, `easeInOutCubic`, the shortest arc (WH-13, MASTER §12).
- Reduced motion (`MediaQuery.disableAnimationsOf`): an instant jump with no animation frames.
- A row whose body has no position gets no `onTap` and no `semanticLabel`.
- One screen-state provider (ARCH-3; `test/architecture/wheel_single_provider_test.dart` stays unchanged).
- Strings come from `ZodiannLocalizations`, in EN and HE (L-8). Keep each ARB file's line endings.
- No new dependency; no change to the table's drawing (its fidelity test stays unchanged).

## Decisions

- **D1 (owner):** a row tap during playback pauses, then turns. Playback does not resume by itself. Back, Forward, Now, a typed date and a step change still do not pause (ZOD-WHL-017).
- **D2 (owner):** the row's spoken name is `Rotate wheel to {body}` / `סיבוב הגלגל אל {body}`, key `wheelSnapToBody`. The kit has no such string, so it is not added to `screen_copy_test.dart`.
- **D3:** the controller owns the animation. A widget-owned `AnimationController` would need a state field to carry the request from the table to the wheel (siblings under ZOD-WHL-025) and to learn of a drag. With the controller, ZOD-WHL-022 calls `snapTo` with a degree and ZOD-WHL-023 calls it with `animate: false`.
- **D4:** the table pauses, then reads the target **after the next frame**, from the `results` it has then. A playback tick (or a date committed by the same touch) can move the moment before the table has rebuilt; reading at tap time would aim at the old position, up to 13° off for the Moon at the Day step. This relies on the table's parent computing `results` from `WheelState.moment` (a ZOD-WHL-025 hand-off).
- **D5:** `snapTo` itself does not pause: playback never moves the pointer. Whether another caller pauses is that caller's decision.
- **D6:** at exactly 180° the longitude decreases (what `signedDegreesBetween` returns, −180).
- **D7:** `setPointerLongitude` cancels a running snap, so any direct turn of the wheel wins. Step buttons, Now and a typed date do not cancel it: the target is a fixed longitude.
- **D8:** the screen does not scroll to the wheel (the specification asks that only for a crossing row, WH-19).

## Review Focus

1. A tap just after a playback tick, before the rebuild: the wheel must land on the body at the paused moment (Task 2).
2. A finger landing on the wheel mid-snap: the wheel stops where it is and does not creep under a still finger (Task 1).
3. A second row tapped mid-snap: it turns from where the wheel is now to the new body (Task 1).
4. The app hidden or frames stalled mid-snap: the next frame lands exactly on the target (Task 1).
5. The scope disposed mid-snap: no ticker left running (Task 1).

## Execution

Sequential, in the current session: Task 2 consumes Task 1's interface. No subagent implementation.

---

### Task 1: The snap in the wheel's controller

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Modify: `packages/feature_wheel/lib/src/wheel_drag_surface.dart` (`_start`)
- Create: `packages/feature_wheel/test/state/wheel_snap_test.dart`
- Test: `packages/feature_wheel/test/wheel_drag_surface_test.dart`

**Interfaces (produces):**
- `static const Duration WheelController.snapDuration` (450 ms)
- `void WheelController.snapTo(double longitude, {required bool animate})`
- `void WheelController.cancelSnap()`: the wheel stays where it is; safe with no snap running.

- [ ] **Step 1: Write the failing tests** in `wheel_snap_test.dart`, with the container setup of `wheel_playback_test.dart` and a `snapTest` wrapper like its `playbackTest` (calls `cancelSnap()` in `finally`). `p()` is the state's `pointerLongitude`; `start(from, to)` is `setPointerLongitude(from); snapTo(to, animate: true); await tester.pump();`.

| Test name | Steps and assertions |
| --- | --- |
| `the duration is 450 ms` | `snapDuration == Duration(milliseconds: 450)` |
| `crosses 0° on the short arc and lands at 450 ms` | `start(350, 10)`; pump 225 ms: `degreesApart(p(), 0) < 0.1`; pump 224 ms: `p() != 10`; pump 1 ms: `p() == 10` exactly, `tester.binding.transientCallbackCount == 0` |
| `goes the short way downwards` | `start(10, 350)`; pump 225 ms: `degreesApart(p(), 0) < 0.1` |
| `eases in and out` | `start(0, 100)`; pump 112 500 µs: `p()` is `closeTo(100 * Curves.easeInOutCubic.transform(0.25), 1e-6)` and `< 25` |
| `at 180° the longitude decreases` | `start(0, 180)`; pump 225 ms: `p()` is `closeTo(270, 0.5)` |
| `without animation it jumps in one change` | listen to `wheelStateProvider`; `snapTo(200, animate: false)`: `p() == 200` at once, exactly one notification after the call, `transientCallbackCount == 0` |
| `no turn when the target is already there` | pointer 40, `snapTo(40, animate: true)`: no notification, `transientCallbackCount == 0` |
| `normalises the target and refuses NaN` | `snapTo(370, animate: false)` gives 10; `snapTo(double.nan, animate: true)` throws `ArgumentError`, `p()` unchanged |
| `a second snap starts from where the wheel is` | `start(0, 100)`; pump 225 ms; `mid = p()`; `snapTo(20, animate: true)`; pump: `p() == mid`; pump 450 ms: `p() == 20` |
| `a direct turn cancels it` | `start(0, 100)`; pump 100 ms; `setPointerLongitude(300)`; pump 500 ms: `p() == 300`, `transientCallbackCount == 0` |
| `cancelSnap leaves the wheel where it is` | `start(0, 100)`; pump 225 ms; `mid = p()`; `cancelSnap()`; pump 500 ms: `p() == mid` |
| `a late frame lands on the target` | `start(0, 100)`; pump 5 s: `p() == 100`, `transientCallbackCount == 0` |
| `a step during the snap does not stop it` | `start(0, 100)`; `stepBy(1)`; pump 450 ms: `p() == 100`, moment is `testMoment` + 24 h |
| `disposing the scope stops it` | `start(0, 100)`; `container.dispose()`; pump 500 ms: no exception, `transientCallbackCount == 0` (this test makes its own container) |

In `wheel_drag_surface_test.dart` (harness `support/drag_harness.dart`), add:
- `a finger landing on the wheel stops a snap`: `snapTo(100, animate: true)`, pump, pump 150 ms; `final g = await tester.startGesture(pointAt(drawnGeometry(tester), 0, 0.6))`; `await tester.pump()`; record `mid`; pump 500 ms: pointer still `mid`, and `mid < 100`; `g.up()`.
- `a finger beside the wheel leaves a snap running`: same with the gesture outside the disc (a point `drawnGeometry(tester)` places at radius fraction 1.2): after 500 ms the pointer is 100.

- [ ] **Step 2: Run and confirm the failure**

Run: `cd packages/feature_wheel && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/state/wheel_snap_test.dart test/wheel_drag_surface_test.dart`
Expected: non-zero exit; compile errors naming `snapTo`, `cancelSnap`, `snapDuration`.

- [ ] **Step 3: Implement**

In `WheelController`, with a `Ticker? _snap` field (`package:flutter/scheduler.dart`):

```dart
void snapTo(double longitude, {required bool animate}) {
  final target = normalizeDegrees(longitude); // throws before anything changes
  cancelSnap();
  final from = state.pointerLongitude;
  final arc = signedDegreesBetween(from, target);
  if (!animate || arc == 0) {
    _show(state.copyWith(pointerLongitude: target));
    return;
  }
  _snap = Ticker((elapsed) {
    final t = elapsed.inMicroseconds / snapDuration.inMicroseconds;
    final done = t >= 1;
    if (done) cancelSnap();
    _show(state.copyWith(
      pointerLongitude: done
          ? target
          : normalizeDegrees(from + arc * Curves.easeInOutCubic.transform(t)),
    ));
  })..start();
}
```

`cancelSnap` disposes the ticker (stopping it first) and nulls the field. `setPointerLongitude` normalises, then calls `cancelSnap`, then shows (a rejected NaN leaves a running snap alone). `build`'s `ref.onDispose` also cancels the snap, without reading `state`. In `WheelDragSurface._start`, when `_allowed`, call `cancelSnap()` **before** the anchor is read, so the dead zone counts too. Update the doc comments of `WheelController.setPointerLongitude` and `WheelState` where they now say less than is true.

- [ ] **Step 4: Run the tests of Step 2, then the whole package**

Run: `"$HOME/fvm/versions/3.50.0/bin/flutter" test` in `packages/feature_wheel`
Expected: exit 0.

- [ ] **Step 5: Commit** `feat(ZOD-WHL-019): add the wheel snap to the controller`

---

### Task 2: The row tap

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, and the generated `zodiann_localizations*.dart`
- Modify: `packages/feature_wheel/lib/src/table/wheel_positions_table.dart`
- Modify: `packages/feature_wheel/test/support/table_harness.dart`
- Create: `packages/feature_wheel/test/table/wheel_positions_table_tap_test.dart`

**Interfaces:**
- Consumes: `WheelController.snapTo(double, {required bool animate})`, `pause()`.
- Produces: `String ZodiannLocalizations.wheelSnapToBody(String body)`. `WheelPositionsTable`'s constructor is unchanged; it becomes a `ConsumerStatefulWidget`.

- [ ] **Step 1: Extend the harness.** `pumpPositionsTable` gains `bool reducedMotion = false` (sets `disableAnimations` in the existing `MediaQuery` copy) and `Map<Body, EphemerisResult> Function(DateTime moment)? resultsAt` (when given, the table sits in a `Consumer` that watches the state's moment and builds `results` from it; `results` is then ignored).

- [ ] **Step 2: Write the failing tests** in `wheel_positions_table_tap_test.dart`. Targets are `kitResults()` literals. `afterTap()` is `await tester.pump(); await tester.pump();` (the frame that reads the target, then the ticker's first frame). Reset the pointer with `setTablePointer`.

| Test name | Assertions |
| --- | --- |
| `a tap turns the wheel to the body in 450 ms` | pointer 0; tap the Moon row; `afterTap()`; pump 225 ms: pointer strictly inside (228.69, 360); pump 225 ms: pointer `== 228.69`; the Moon or Sun selection is the one `bodyUnderPointer` gives (Sun is 1.64° off: Moon is selected) |
| `every row with a position turns to its body` | for each `Body`: `setTablePointer(0)`, tap, `afterTap()`, pump 450 ms, pointer equals that body's `kitResults()` longitude |
| `reduced motion jumps in one change` | `reducedMotion: true`; record the pointer values the provider notifies; tap Pluto; `await tester.pump()`: recorded `== [302.87]`, `tester.binding.transientCallbackCount == 0` |
| `a tap pauses playback` | `play()`; tap Mars; `afterTap()`: `playing == false`; pump 450 ms: pointer 138.45; pump 500 ms: moment unchanged since the tap |
| `aims at the paused moment, not the last drawn one` | `resultsAt: (m) => {Body.sun: at(m == testMoment ? 100 : 113)}`; `play()`; `stepBy(1)` with **no pump**; tap the Sun row; `afterTap()`; pump 450 ms: pointer `== 113` |
| `Enter and Space activate a row` | Tab once (the Sun row), Enter, `afterTap()`, pump 450 ms: 227.05. `setTablePointer(0)`, Space, same: 227.05 |
| `a row is a button named for the turn` | `ensureSemantics`; the Moon row's node (the first `Semantics` in the row, as `_selected` finds it) is `isSemantics(label: 'Rotate wheel to Moon', isButton: true, hasTapAction: true)` |
| `the Hebrew name` | `locale: Locale('he')`; the Moon row's label is `'סיבוב הגלגל אל ירח'` (the body name as `ZodiannEntityNames.bodyName` gives it; use that getter's value if it differs) |
| `a body with no position is not a button` | `results` with the Moon removed: its node has `isButton: false`, `hasTapAction: false`; tapping it and `afterTap()`, pump 450 ms leaves the pointer at 0 |

- [ ] **Step 3: Run and confirm the failure**

Run: `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/table/wheel_positions_table_tap_test.dart`
Expected: non-zero exit; the pointer stays 0 and the rows are not buttons.

- [ ] **Step 4: Add the string.** `app_en.arb`: `"wheelSnapToBody": "Rotate wheel to {body}"` with `@wheelSnapToBody` (description: the spoken name of a positions-table row, which turns the wheel to that body; not in the kit; ZOD-WHL-019) and a `String` placeholder `body`, example `Moon`. `app_he.arb`: `"wheelSnapToBody": "סיבוב הגלגל אל {body}"`. Run `"$HOME/fvm/versions/3.50.0/bin/flutter" gen-l10n` in `packages/shared_ui`.

- [ ] **Step 5: Wire the rows.** For a row with a position: `onTap` and `semanticLabel: strings.wheelSnapToBody(strings.bodyName(row.body))`; otherwise both null. `animate` is `!MediaQuery.disableAnimationsOf(context)`, read in `build`. The tap handler (D1, D4):

```dart
void _snapToBody(Body body, {required bool animate}) {
  final controller = ref.read(wheelStateProvider.notifier)..pause();
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.results[body] case EphemerisSuccess(:final position)) {
        controller.snapTo(position.longitude, animate: animate);
      }
    })
    ..scheduleFrame(); // a post-frame callback alone asks for no frame
}
```

Replace the class comment's "Rows are read-only: tapping a row is ZOD-WHL-019" with what the tap does.

- [ ] **Step 6: Run** the new test, then `flutter test` in `packages/feature_wheel` and in `packages/shared_ui` (one at a time). Expected: exit 0 for each; the table's existing tests and fidelity tests unchanged.

- [ ] **Step 7: Commit** `feat(ZOD-WHL-019): turn the wheel to a tapped body`

---

### Task 3: Review, verification and records

- [ ] **Step 1:** Independent whole-branch review (superpowers:requesting-code-review) of `36d9a12..HEAD`; fix important findings test-first.
- [ ] **Step 2:** Verify, one package at a time, recording exit codes, counts and the head commit: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root; `dart run melos run lint`. Call the pinned SDK by path, with its `bin` on `PATH` for Melos.
- [ ] **Step 3:** Records. Task file: tick the two criteria with host evidence (not on a device: nothing mounts the table before ZOD-WHL-025), status Done (host). `docs/development/TASKS.md` and `docs/PROGRESS.md` (plan path, decisions, verification, next task, Git State). Task notes:
  - ZOD-WHL-011: a change-date drag must call `cancelSnap()` when the finger lands.
  - ZOD-WHL-012: turn the wheel through `setPointerLongitude`, which cancels a snap.
  - ZOD-WHL-022: call `snapTo(degree, animate:)` with `animate` from `MediaQuery.disableAnimationsOf`; decide there whether it pauses.
  - ZOD-WHL-023: `snapTo(sunLongitude, animate: false)` for the first position.
  - ZOD-WHL-025: pass the table `results` computed from `WheelState.moment`, rebuilt in the same frame as the state changes (D4); a device check of the tap and of reduced motion.
- [ ] **Step 4:** Commit, push and open the PR (zodiann-development §8).

## Acceptance criteria to tests

| Criterion | Evidence |
| --- | --- |
| Tapping any row rotates the wheel to that body within 450 ms via the shortest arc | Task 1 (arc, duration, curve); Task 2 (`every row…`, `a tap turns…`) |
| With reduced motion, an instant jump with no animation frames | Task 2 `reduced motion jumps in one change`; Task 1 `without animation…` |

## Risks

- The 450 ms runs from the first animation frame, one frame after the tap (D4).
- No device check is possible until ZOD-WHL-025 mounts the table.
