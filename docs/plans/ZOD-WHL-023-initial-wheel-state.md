# ZOD-WHL-023: Initial wheel state on screen open — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The first time the wheel screen opens, the time is the current moment and the Sun is under the pointer, already in place on the first frame (WH-14). Coming back to the screen keeps what was last viewed.

**Architecture:** The wheel's state is created lazily, the first time the screen reads `wheelStateProvider`, and it outlives the screen (the provider is not `autoDispose`; `WheelPlaybackGuard` and `screen_switch_test.dart` already rely on both). So the cold-open state is simply what `WheelController.build()` returns. `build()` already takes the moment from `wheelClockProvider`; it now also sets `pointerLongitude` to the Sun's longitude at that moment, read from `wheelEphemerisProvider`. No `snapTo`, no `Ticker`, no new state field, no new provider. Returning to the screen needs no code: the existing state is simply read again; this task adds the tests that pin it.

**Tech Stack:** Flutter 3.50.0 (FVM pin), Riverpod `Notifier`, `EphemerisPort` from `astro_core`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-023-implement-initial-wheel-state-on-screen-open.md`; specification WH-14.

**Branch:** `task/ZOD-WHL-023-initial-wheel-state` (from `main` @ `f8df885`, which holds the merged ZOD-WHL-022).

**Dependencies:** ZOD-WHL-019 is Done and merged (its `snapTo(..., animate: false)` is the equivalent the task file names; see D2). ZOD-WHL-014 is implemented and merged, In Progress only for its device check, which waits for ZOD-WHL-025 to mount the screen; no start condition covers ZOD-WHL-023, and the user asked to plan it.

## Global Constraints

- No animation on open: the first frame already shows the Sun under the pointer. No ticker is started.
- One screen-state provider (ARCH-3; `test/architecture/wheel_single_provider_test.dart` stays unchanged). `wheelEphemerisProvider` is already on its injection allowlist.
- No new dependency, no new string, no change to what `Now` (`setNow`) does.
- Keep each file's line endings.

## Decisions

- **D1:** the initial state is built in `WheelController.build()`, not by the screen after its first frame. A post-frame call would draw one frame with the pointer at 0° and then jump; `build()` gives the right first frame and keeps the "created when the wheel is first shown" rule of `WheelPlaybackGuard` (its `.exists` check exists so the state's "now" is not fixed before the wheel was shown).
- **D2:** it does not call `snapTo`. `snapTo(sun, animate: false)` is the task file's equivalent, but it needs a built state first, so it would be a second change after the first frame. The result is the same state: `pointerLongitude` is the Sun's normalised longitude, exactly what `snapTo` would store. The `ZOD-WHL-019` hand-off is met in effect.
- **D3:** the Sun's longitude comes from one `port.position(Body.sun, moment)` call, not from `computeWheelPositions` (ten bodies). `WheelScreen`'s cache will compute all bodies again for the same moment on its first build; that duplicate is one Sun call and is accepted.
- **D4:** when the Sun has no position (the port fails: the device clock is outside 1900 to 2100, or the source errors), the pointer stays at 0° and the moment is still now. The screen already names the failed bodies (ZOD-WHL-014 D10). Nothing is retried.
- **D5:** an unbound `wheelEphemerisProvider` still throws its `StateError` (its own contract: an unbound source must never produce positions); `build()` does not catch it. The app binds it in `bootstrapOverrides`, and `WheelScreen` already reads it, so an unbound app fails there too. The test harnesses and the containers in the unit tests that read the controller without a port must bind a `FakePort` (Task 2).
- **D6:** returning to the screen preserves the state because the provider outlives the screen. This task changes nothing for it but pins it with tests at the widget and the app level. The warm-link and relaunch cases belong to other tasks (ZOD-NAV-003, ZOD-DAT-007).
- **D7:** the moment is read when the state is created. If anything reads `wheelStateProvider` before the screen is shown, "now" is fixed early. Today only the wheel does (the guard checks `.exists`); ZOD-WHL-025 must keep it so. Recorded as a hand-off.

## Review Focus

1. The first frame of a cold open already has the Sun under the pointer, with no frame in between (Task 1 widget test).
2. No code path starts a `Ticker` or timer on open (`transientCallbackCount`).
3. Every test container that builds the controller binds a port, and none was weakened to do it (Task 2).
4. The return test would fail if the state were rebuilt on remount.

## Execution

Sequential, in the current session. No subagent implementation: one small interface and its consumers.

---

### Task 1: The Sun under the pointer on open

**Files:**
- Modify: `packages/feature_wheel/lib/src/time/wheel_positions.dart` (add `sunLongitudeAt`)
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart` (`WheelController.build`)
- Create: `packages/feature_wheel/test/state/wheel_initial_state_test.dart`
- Test: `packages/feature_wheel/test/time/wheel_positions_test.dart` (the helper)

**Interfaces (produces):** `double? sunLongitudeAt(EphemerisPort port, DateTime utc)`, exported with the file; null when the Sun's result is not a success.

- [ ] **Step 1: Write the failing tests.**

In `wheel_positions_test.dart`: `sunLongitudeAt` returns the Sun's longitude from a `FakePort(longitudes: {Body.sun: 123.5})`; returns null with `FakePort(failing: {Body.sun})`; makes exactly one port call (`port.calls == 1`); asks for the given instant (default `FakePort` longitude depends on the day, so two instants differ).

In `wheel_initial_state_test.dart`, with a container that overrides `wheelClockProvider` (`testMoment`), `wheelTimeZoneProvider` (`FixedOffsetTimeZone(0)`) and `wheelEphemerisProvider` (a `FakePort(longitudes: {Body.sun: 200.25})`):

| Test name | Assertions |
| --- | --- |
| `a fresh state shows now with the Sun under the pointer` | `moment == testMoment`, `pointerLongitude == 200.25`, `playing` false, `dragMode` rotate-wheel |
| `the Sun is read at the clock's moment, not before` | the default `FakePort` (position depends on the day): `pointerLongitude == normalizeDegrees(Body.sun.index * 10 + day)` for `testMoment` |
| `opening starts no animation and no timer` | after the first read, `tester.binding.transientCallbackCount == 0` (a `testWidgets`) and no `Timer` pending (the test ends without the pending-timer failure) |
| `a Sun with no position leaves the pointer at 0 and the moment at now` | `FakePort(failing: {Body.sun})`: `pointerLongitude == 0`, `moment == testMoment` |
| `a later clock does not change an existing state` | read the state, then override-free: change what the clock returns (a mutable variable in the closure), read again: same state object |
| `an unbound source still throws` | a container with no `wheelEphemerisProvider` override: reading the state throws `StateError` |

Widget tests in `wheel_screen_test.dart` (or a new `wheel_initial_screen_test.dart` using `pumpDragWheel` with `port: FakePort(longitudes: {Body.sun: 200.25})`):

- `the first frame already has the Sun under the pointer`: after the single `pumpWidget` inside the harness, with no further `pump`, the `WheelCanvas`'s `state.pointerLongitude == 200.25`, and the `UnderPointerReadout` names the Sun.
- `coming back keeps what was last viewed`: pump the screen; `setPointerLongitude(10)` and `setMoment(testMoment + 5 days)`; replace the tree with an empty `SizedBox` (the screen unmounts, the scope stays) and pump; mount the screen again; the pointer is still 10 and the moment is still `testMoment + 5 days`, not the Sun and not now. This test fails if `build()` ran again (the pointer would be 200.25).

- [ ] **Step 2: Run and confirm the failure.**

Run: `cd packages/feature_wheel && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/time/wheel_positions_test.dart test/state/wheel_initial_state_test.dart`
Expected: non-zero exit; a compile error naming `sunLongitudeAt` first, then (after a stub) the pointer assertions failing with 0 instead of 200.25. Confirm the "returns after remount" test passes already on the unchanged controller once the helper stub exists (it pins existing behaviour; it must fail only if `build()` re-ran).

- [ ] **Step 3: Implement.**

```dart
/// The Sun's longitude at [utc] from [port], or null when its position failed
/// (ZOD-WHL-023). One port call.
double? sunLongitudeAt(EphemerisPort port, DateTime utc) =>
    switch (port.position(Body.sun, utc)) {
      EphemerisSuccess(:final position) => position.longitude,
      _ => null,
    };
```

In `WheelController.build()`, after `now`:

```dart
final sun = sunLongitudeAt(ref.read(wheelEphemerisProvider), now);
return WheelState(
  moment: now,
  // The wheel opens with the Sun under the pointer (WH-14, ZOD-WHL-023), in
  // place on the first frame: no snap.
  pointerLongitude: sun == null ? 0 : normalizeDegrees(sun),
  crossingFilter: ...,
);
```

Import `wheel_positions.dart` into `wheel_state.dart`; check there is no import cycle (`wheel_positions.dart` imports canvas files, not the state). If there is one, put `sunLongitudeAt` in its own file `lib/src/time/wheel_sun.dart` and export that.

- [ ] **Step 4: Run** the two test files, expect exit 0. **Step 5: Commit** `feat(ZOD-WHL-023): open the wheel with the Sun under the pointer` (tests and code together once green; the red run is recorded in the PROGRESS evidence).

### Task 2: Bind a port where the controller is built

**Files:** every test file that builds `wheelStateProvider` without `wheelEphemerisProvider` (found by running the package suite; expected: `test/state/wheel_state_test.dart`, `wheel_playback_test.dart`, `wheel_snap_test.dart`, `wheel_crossing_filter_test.dart`, harnesses in `test/support/`, and the app tests that read the state).

- [ ] **Step 1:** Run `flutter test` in `packages/feature_wheel`. Expected: failures with `No EphemerisPort is bound for the wheel`. List them.
- [ ] **Step 2:** Add `wheelEphemerisProvider.overrideWithValue(FakePort())` to each failing container or harness (the app's tests use the real wiring or their existing fake; check `apps/astro_mobile/test/navigation/screen_switch_test.dart` and `test/di/wheel_wiring_test.dart`). Do not change any assertion. Tests that assert `pointerLongitude == 0` after construction (for example `wheel_state_test.dart`) must be changed to set the pointer explicitly or to read the new documented initial value; say which in the commit.
- [ ] **Step 3:** Run, one package at a time: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root. Expected exit 0.
- [ ] **Step 4:** Commit `test(ZOD-WHL-023): bind a port wherever the wheel state is built`.

### Task 3: The app-level return

**Files:** Test: `apps/astro_mobile/test/navigation/screen_switch_test.dart` (or a sibling file reusing its `_pump`).

- [ ] **Step 1:** Add `returning to the wheel keeps the last-viewed time`: open the wheel (the state is created), `setMoment(now + 3 days)` and `setPointerLongitude(77)`, go to another screen (`_viaGo`) and back; the state is unchanged. Also assert `wheelStateProvider.exists` is false before the first visit (already covered at line 270: leave as is).
- [ ] **Step 2:** Run it (expected pass: pins existing behaviour; mutate `build()` locally to read the clock on every access to see it fail, then revert). Commit `test(ZOD-WHL-023): pin the preserved time on return`.

### Task 4: Review, verification and records

- [ ] **Step 1:** Independent whole-branch review (`requesting-code-review`, fresh reviewer, `main..HEAD`); fix important findings test-first.
- [ ] **Step 2:** Verify, one package at a time, recording exit codes, counts and the head commit: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root; `dart run melos run lint`. Call the pinned SDK by path, with its `bin` on `PATH` for Melos. Format check on the changed files.
- [ ] **Step 3:** Records: tick the two acceptance criteria in the task file with the evidence (host; no device check applies, this is state); set the task Done (host) and update `TASKS.md`; update `docs/PROGRESS.md` (Current Task, Completed, Verification, Git State, Technical Decisions D1 to D7 in brief, Next Recommended Task). Hand-offs in the task notes: ZOD-WHL-025 must not read `wheelStateProvider` before the wheel is shown (D7), and mounts the screen over the same provider; ZOD-WHL-014's device check also covers the open state once the screen is mounted.
- [ ] **Step 3b:** Never record approval history in the plan or PROGRESS beyond the decisions themselves.
- [ ] **Step 4:** Push the branch and open the PR per the skill's Section 8; add the PR link in a follow-up commit.

## Acceptance criteria to tests

| Criterion | Tests |
| --- | --- |
| Fresh open: current moment, Sun under the pointer, no animation flourish | `a fresh state shows now with the Sun under the pointer`; `opening starts no animation and no timer`; `the first frame already has the Sun under the pointer` |
| Returning preserves the last-viewed time | `coming back keeps what was last viewed` (widget); `returning to the wheel keeps the last-viewed time` (app) |

## Risks

- **Test churn (D5).** Many containers build the controller without a port. Mitigation: the run in Task 2 step 1 lists them all; a shared override is one line each, and no assertion is weakened. If the count is larger than expected, a shared `wheelTestOverrides()` helper in `test/support/` is allowed.
- **Early read of the state (D7).** Anything that reads the provider before the wheel is shown fixes "now" early. Only the wheel reads it today.
- **Sun failure on open (D4).** The pointer stays at 0° with positions unavailable; matches how the screen already treats a failed body. Not retried when the source recovers.
- **Spec reading.** WH-14 says "rotated so the Sun is under the pointer": the pointer longitude equals the Sun's longitude, as for `snapTo`; the wheel's rotation is derived from it.

## Plan review

_To be filled by the plan-reviewer cycle._
