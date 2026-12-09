# ZOD-WHL-011: Change-date drag mode — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In "Change date" mode, dragging the wheel counter-clockwise moves the moment forward at exactly 1° of drag per day, clockwise backward; the wheel's orientation stays fixed while the bodies, aspects, readout, positions table and date field follow the moment (WH-9, T-UI-2).

**Architecture:** A small pure class, `WheelDateDrag`, in `geometry/wheel_drag.dart` turns a finger's angle into a moment: it sums the signed angle swept since the grab (so full turns count), clamps the sum to the supported range, and adds it to the grab's moment at 86 400 000 000 µs per degree. `WheelDragSurface` gets a second branch that feeds it and writes the result through `WheelController.setMoment`, the call the Time panel's controls use. No new state field, no new provider, no new string.

**Tech Stack:** Flutter 3.50.0 (FVM pin), Riverpod `Notifier`, `RawGestureDetector`, `signedDegreesBetween` / `normalizeDegrees` and `SupportedDateRange` from `astro_core`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-011-implement-change-date-drag-mode.md`; specification WH-9, T-UI-2; `design-reference/zodiann/MASTER.md` §7.3 and `_source/wheel.html:109` (the change-date hint and the same `.drag-hint` style).

**Branch:** `task/ZOD-WHL-011-change-date-drag` (from `main` @ `54e0e76`).

**Dependencies:** ZOD-WHL-010 and ZOD-WHL-014 are merged (both still In Progress only for device checks that wait for ZOD-WHL-025, which this task does not need).

## Global Constraints

- Ratio: 1° of drag = 1 day = 24 h of absolute time (86 400 000 000 µs), whatever the step control says. Counter-clockwise advances, clockwise goes back (WH-9, T-UI-2).
- The supported range is 1900-01-01T00:00:00Z to the last microsecond of 2100-12-31 (`SupportedDateRange`).
- Date-and-time moments move in absolute time; across a DST change the shown hour jumps by one, which is the documented, accepted behavior (ZOD-GAN-003, 2026-11-12). The drag does not correct it.
- The wheel never mirrors in Hebrew (L-6); the drag turns the same way in both languages.
- One screen-state provider (ARCH-3; `test/architecture/wheel_single_provider_test.dart` stays unchanged).
- No new string: `wheelDragChangeDate` and `wheelDragChangeDateHint` exist (ZOD-WHL-010) and are covered by `test/wheel_drag_mode_bar_test.dart`.
- No new dependency; no change to any painter or its fidelity fixtures.
- Keep each ARB and source file's line endings.

## Decisions

- **D1:** in change-date mode the pointer longitude does not change. The wheel keeps its orientation; the planetary positions, aspect chords, readout, positions table and date field update continuously during the drag, on every move event, through `setMoment`.
- **D2:** the drag is continuous, not whole days: 15° of drag is 15 days, 0.5° is 12 h. It is anchored at the grab like the rotate drag (the moment at the grab is the origin), so no drift builds up: the moment is always `anchor + sweep`, never the previous moment plus a rounded step.
- **D3:** the sweep is the **unwrapped** sum of the signed angle between consecutive move events (each in (−180, 180]), so a full turn of the finger is 360 days. The rotate drag's modulo-360 anchor cannot do that.
- **D4:** the sweep is clamped to the range from the grab's moment: it cannot take the moment before 1900-01-01T00:00:00Z or after the range's last microsecond. The clamp is on the sum, so reversing the finger leaves the limit at once; the finger does not have to unwind an overshoot. At a limit the moment is exactly `SupportedDateRange.start` or `.end`.
- **D5:** a drag that takes hold **pauses playback** (`pause()`), as a finger holding the wheel stops a snap. It stays paused after the finger lifts. A drag that does not take hold (outside the start radius, a second finger, rotate-mode rules) pauses nothing. Back, Forward, Now and a typed date still do not pause (ZOD-WHL-017).
- **D6:** a finger landing in change-date mode also calls `cancelSnap()` (ZOD-WHL-019 note); a snap is a pointer animation and the drag never moves the pointer, but the order matters if a snap was running when the mode was switched.
- **D7:** a finger landing calls `leaveTextField()` first, as the step buttons do, so a typed but uncommitted date is applied or dropped before the drag moves the moment, and the field follows the dragged moment.
- **D8:** start rules are the rotate drag's: the same start radius (`wheelDragStartsAt`), the same dead zone (`inDeadZone`; the anchor is taken at the first point outside it), one finger (`_WheelPanRecognizer`), and a mode change ends the gesture. The recognizer takes the gesture in both modes.
- **D9:** the existing edge from the ZOD-WHL-019 review (a snap started while a finger already holds the wheel in **rotate** mode turns the wheel under the finger, and its next move jumps back) belongs to rotate mode only. This task does not change rotate mode; it is recorded as open and handed to ZOD-WHL-012 (the keyboard Enter is one way to reach it) and ZOD-WHL-025.
- **D10:** screen-reader and keyboard date actions are ZOD-WHL-013 and ZOD-WHL-012; this task adds none. The 1900 to 2100 edge for them is theirs to decide with `stepBy`'s existing rule.

## Review Focus

1. A finger that passes the 180° line between two move events (a fast flick) must not flip the sign: the sweep takes the shortest arc per event (Task 1).
2. Dragging past 2100-12-31 and then back: the moment sits at the limit while pushed, and leaves it on the first reverse move (Task 1).
3. A drag across a DST change: the moment moves by absolute time, not by calendar day (Task 2).
4. A typed, uncommitted date in the field when the finger lands: the field ends up showing the dragged moment, not the typed text (Task 2).
5. Switching the mode back and forth mid-drag, and a second finger: no jump of the moment (Task 2).

## Execution

Sequential, in the current session: Task 2 consumes Task 1's interface. No subagent implementation.

---

### Task 1: `WheelDateDrag`, the angle-to-moment arithmetic

**Files:**
- Modify: `packages/feature_wheel/lib/src/geometry/wheel_drag.dart`
- Create: `packages/feature_wheel/test/geometry/wheel_date_drag_test.dart`

**Interfaces (produces):**
```dart
/// The moment a change-date drag shows for the finger's angle (ZOD-WHL-011).
final class WheelDateDrag {
  /// A drag that took hold at [touchAngle] degrees (counter-clockwise from +x, in [0, 360))
  /// while [moment] (UTC) was shown.
  WheelDateDrag({required double touchAngle, required DateTime moment});

  /// The moment for a finger now at [angle] degrees: the grab's moment plus
  /// 1 day per degree swept counter-clockwise since the last call, within
  /// [SupportedDateRange]. UTC.
  DateTime momentFor(double angle);
}
```
`momentFor` is stateful: it adds the signed shortest arc from the previous angle to the sweep, then clamps the sweep.

- [ ] **Step 1: Write the failing tests** in `wheel_date_drag_test.dart` (anchor moment `DateTime.utc(2000, 1, 1, 12)` unless stated):
  - `momentFor(angle0)` right after the grab equals the anchor.
  - `touchAngle: 90`; `momentFor(105)` is `anchor + 15 days`; then `momentFor(90)` is the anchor again (clockwise goes back).
  - `momentFor(90.5)` from `touchAngle: 90` is `anchor + 12 hours` (continuous, not whole days).
  - A full counter-clockwise turn in steps of 30° (`touchAngle: 10`, `momentFor(40)`, `momentFor(70)`, … 12 calls ending at 10) is `anchor + 360 days`.
  - Across 0°: `touchAngle: 350`, `momentFor(10)` is `anchor + 20 days`.
  - A flick past the 180° line takes the shortest arc: `touchAngle: 170`, `momentFor(190)` is `anchor + 20 days`; `touchAngle: 190`, `momentFor(170)` is `anchor − 20 days`.
  - Clamp, upper: `moment: DateTime.utc(2100, 12, 30)`, `touchAngle: 0`; `momentFor(90)` equals `SupportedDateRange.end`; then `momentFor(80)` is `SupportedDateRange.end − 10 days` to within 1 µs (the first reverse move leaves the limit).
  - Clamp, lower: `moment: DateTime.utc(1900, 1, 2)`; `touchAngle: 90`; `momentFor(30)` equals `SupportedDateRange.start`.
  - The result is UTC (`isUtc`), and the constructor throws `ArgumentError` for a non-UTC moment.
- [ ] **Step 2:** Run `flutter test test/geometry/wheel_date_drag_test.dart` in `packages/feature_wheel`. Expected: FAIL, `WheelDateDrag` undefined.
- [ ] **Step 3:** Implement `WheelDateDrag` in `wheel_drag.dart`. Sweep limits are computed once in the constructor in degrees: `(SupportedDateRange.start − moment) / 1 day` and `(SupportedDateRange.end − moment) / 1 day` (from `Duration.inMicroseconds / 86400000000`). `momentFor`: `sweep = clamp(sweep + signedDegreesBetween(previous, angle), lower, upper)`; return `start` / `end` exactly when the sweep sits on a limit, else `moment + Duration(microseconds: (sweep * 86400000000).round())`. Import `signedDegreesBetween` from `astro_core` (already imported file) and `SupportedDateRange`.
- [ ] **Step 4:** Re-run the file. Expected: PASS.
- [ ] **Step 5:** Commit: `feat(ZOD-WHL-011): add the change-date drag arithmetic`.

### Task 2: The change-date branch of `WheelDragSurface`

**Files:**
- Modify: `packages/feature_wheel/lib/src/wheel_drag_surface.dart`
- Modify: `packages/feature_wheel/test/wheel_drag_surface_test.dart` (replace the test `change-date mode ignores the drag`, which pins the old behavior; no other assertion changes)
- Create: `packages/feature_wheel/test/wheel_date_drag_surface_test.dart`

**Interfaces (consumes):** `WheelDateDrag(touchAngle:, moment:)` and `.momentFor(angle)` (Task 1); `WheelController.setMoment(DateTime utc)`, `pause()`, `cancelSnap()`; `leaveTextField()` from `time/leave_text_field.dart`; `wheelDragStartsAt`, `inDeadZone`, `touchAngle`; test support `pumpDragWheel`, `drawnGeometry`, `pointAt`, `dragThrough`, `containerOf`, `wheelState`, `pointerLongitude`, `setPointer` (`test/support/drag_harness.dart`).
**Interfaces (produces):** none; behavior only.

- [ ] **Step 1: Write the failing tests** in `wheel_date_drag_surface_test.dart`, each after `setDragMode(WheelDragMode.changeDate)` and a pump; the moment is pinned with `setMoment` (a fixed UTC value, so tests do not depend on the clock):
  - `a quarter turn counter-clockwise advances the moment by 90 days`: `dragThrough(…, 90, [105, 120, …, 180])`; `wheelState(tester).moment == start + 90 days`.
  - `clockwise goes back` (−45° is −45 days).
  - `the pointer longitude does not change` (`pointerLongitude(tester)` equals its start value after a drag), and the drawn wheel did not turn.
  - `the moment changes once per move, not on release` (a `ProviderObserver` counts one update per move, as the rotate test does).
  - `the readout, the positions table and the date field follow during the drag`: mount the table and the time field with the harness the existing tests use for them (`test/support/table_harness.dart`, `time_harness.dart`; if one harness cannot hold all three, mount each in its own test with the same drag); assert the text changed before the finger lifts.
  - `a full turn is 360 days`.
  - `a drag pauses playback, and it stays paused after release`: `play()` first; after the finger lands `wheelState.playing` is false; after `up()` still false.
  - `a touch outside the start radius, and a second finger, change nothing and do not pause`.
  - `the dead zone: nothing changes inside it; the anchor is taken at the first point outside`.
  - `switching the mode mid-drag ends the gesture: the moment stops moving`.
  - `a finger landing cancels a running snap`.
  - `a typed, uncommitted date is applied or dropped when the finger lands, and the field shows the dragged moment` (type a different valid date into the field without leaving it, drag, expect the field text to equal the formatted dragged moment).
  - `the 2100 limit`: start at `DateTime.utc(2100, 12, 30)`, drag 90° counter-clockwise: the moment equals `SupportedDateRange.end` and the state is still valid; a reverse move leaves the limit at once. `the 1900 limit` likewise.
  - `DST`: with the fake zone from `test/support/fake_zone.dart` set to a zone with a spring-forward on a known date, a 24° drag across it moves the moment by exactly 24 × 24 h of absolute time.
  - `Hebrew turns the date the same way`.
  - In `wheel_drag_surface_test.dart`, replace `change-date mode ignores the drag` with `change-date mode does not turn the wheel` (pointer unchanged after a drag; the moment assertions live in the new file).
- [ ] **Step 2:** Run both files. Expected: the new tests FAIL (moment unchanged: the surface still refuses the gesture), the replaced one passes.
- [ ] **Step 3:** Implement in `wheel_drag_surface.dart`. `_startsInside` drops its mode condition (the geometry test only); `_start` branches on `dragMode`: both branches call `cancelSnap()`; the change-date branch also calls `leaveTextField()` and `pause()`, **in that order, before the anchor is read**. Keep one gesture state: add `WheelDateDrag? _dateDrag` beside `_anchor`, cleared in `_end`. In `_update`, rotate mode is unchanged; change-date mode skips the dead zone, creates `_dateDrag ??= WheelDateDrag(touchAngle: touchAngle(point, center), moment: wheelState.moment)` at the first point outside it, then calls `setMoment(_dateDrag.momentFor(angle))`. Update the class doc comment (it still says change-date is ZOD-WHL-011). The mode listener's `_end()` stays.
- [ ] **Step 4:** Re-run both files. Expected: PASS.
- [ ] **Step 5:** Run the whole `packages/feature_wheel` suite once. Expected: exit 0, no existing assertion changed except the one replaced above.
- [ ] **Step 6:** Commit: `feat(ZOD-WHL-011): drag the date in change-date mode`.

### Task 3: App-level check, whole-branch review, verification, records

**Files:**
- Modify: `docs/development/zodiac-wheel/ZOD-WHL-011-implement-change-date-drag-mode.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md`
- Test: none new (the screen-level behavior is covered in Task 2; nothing mounts the screen in the app before ZOD-WHL-025)

- [ ] **Step 1:** One independent review of the whole branch (`main..HEAD`) by a fresh reviewer; resolve Important findings test-first.
- [ ] **Step 2:** Verify, one package at a time, recording exit codes, counts and the head commit: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root; `dart run melos run lint`; a format check on the changed files. Call the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter`), with its `bin` on `PATH` for Melos, because the FVM launcher swallows exit codes.
- [ ] **Step 3:** Records, only after Step 2: tick the three acceptance criteria in the task file with the evidence (criterion 2, the hint text, is covered by the existing `wheel_drag_mode_bar_test.dart`); **replace the task file's "explicit design gap" note and the matching line in `TASKS.md` (§ design reference coverage) with the finding that the kit covers the mode (`_source/wheel.html:109`) and that no further visual treatment is specified**; set the task Done (host) and update `TASKS.md`; update `docs/PROGRESS.md` (Current Task, Completed, Verification, Git State, Technical Decisions D1 to D10 in brief, Next Recommended Task). Task notes: ZOD-WHL-012 inherits D4 to D6 and the open rotate-mode snap edge (D9); ZOD-WHL-013 and ZOD-WHL-012 read `stepBy`'s range rule for the 1900 to 2100 edge; ZOD-WHL-025 mounts the screen for the device check.
- [ ] **Step 4:** Push the branch and open the PR (Section 8 of the skill); add the PR link in a follow-up commit.

## Acceptance criteria to tests

| Criterion | Test |
|---|---|
| T-UI-2 (change-date portion): dragging moves the date at 1° per day | `wheel_date_drag_test.dart` (arithmetic), `wheel_date_drag_surface_test.dart` quarter turn, clockwise, full turn |
| Switching to this mode changes the hint | existing `wheel_drag_mode_bar_test.dart` (`tapping Change date switches the mode and the hint`) |
| Date changes are reflected immediately in the date field and the positions table | `wheel_date_drag_surface_test.dart` follow-during-drag test, one update per move |

## Risks

- **A move event per frame calls `setMoment`, which resolves positions for the new moment** (`WheelPositionsCache`). The rotate drag has the same one-update-per-move shape; a drag is bounded by the display's frame rate, and the cache is already shared with the Time panel. If a device check (after ZOD-WHL-025) shows jank, coalescing moves to one per frame is the fix; not planned now.
- **Hebrew field text and the time zone label** are not touched; the DST test uses the existing fake zone.
- **The rotate-mode snap-under-finger edge (D9)** stays open.

## Plan review

*(to be filled after the plan-reviewer cycle)*
