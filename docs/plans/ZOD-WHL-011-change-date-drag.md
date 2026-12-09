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

- **D1:** in change-date mode the pointer longitude does not change. The wheel keeps its orientation; the planetary positions, aspect chords, positions table and date field update (the under-pointer readout does not change: its input is the fixed pointer, D10) continuously during the drag, on every move event, through `setMoment`.
- **D2:** the drag is continuous, not whole days: 15° of drag is 15 days, 0.5° is 12 h. It is anchored at the grab like the rotate drag (the moment at the grab is the origin), so no drift builds up: the moment is always `anchor + sweep`, never the previous moment plus a rounded step.
- **D3:** the sweep is the **unwrapped** sum of the signed angle between consecutive move events (each in (−180, 180]), so a full turn of the finger is 360 days. The rotate drag's modulo-360 anchor cannot do that.
- **D4:** the sweep is clamped to the range from the grab's moment: it cannot take the moment before 1900-01-01T00:00:00Z or after the range's last microsecond. The clamp is on the sum, so reversing the finger leaves the limit at once; the finger does not have to unwind an overshoot. At a limit the moment is exactly `SupportedDateRange.start` or `.end`.
- **D5:** a drag that takes hold **pauses playback** (`pause()`), as a finger holding the wheel stops a snap. It stays paused after the finger lifts. A drag that does not take hold (outside the start radius, a second finger, rotate-mode rules) pauses nothing. Back, Forward, Now and a typed date still do not pause (ZOD-WHL-017).
- **D6:** a finger landing in change-date mode also calls `cancelSnap()` (ZOD-WHL-019 note); a snap is a pointer animation and the drag never moves the pointer, but the order matters if a snap was running when the mode was switched.
- **D7:** a finger landing calls `leaveTextField()` first, as the step buttons do (a valid typed date is applied), and then `goToMoment(state.moment)` once, which counts a reset so the field drops any typed or **rejected** text and its error row (`WheelTimeField._syncText` refuses to overwrite text that differs from the canonical one, so without the reset an invalid entry would stand against the dragged moment). Every move after that uses `setMoment`.
- **D8:** start rules are the rotate drag's: the same start radius (`wheelDragStartsAt`), the same dead zone (`inDeadZone`; the anchor is taken at the first point outside it), one finger (`_WheelPanRecognizer`), and a mode change ends the gesture. The recognizer takes the gesture in both modes.
- **D9:** the existing edge from the ZOD-WHL-019 review (a snap started while a finger already holds the wheel in **rotate** mode turns the wheel under the finger, and its next move jumps back) belongs to rotate mode only. This task does not change rotate mode; it is recorded as open and handed to ZOD-WHL-012 (the keyboard Enter is one way to reach it) and ZOD-WHL-025.
- **D10:** the under-pointer readout needs no change: its input is the pointer longitude, which D1 keeps fixed. Wiring the readout, table and time field into one screen is ZOD-WHL-025, so criterion 3 is proven here at the state-plus-widget level (the table and field mounted beside the drag surface over the same provider).
- **D11:** screen-reader and keyboard date actions are ZOD-WHL-013 and ZOD-WHL-012; this task adds none. The 1900 to 2100 edge for them is theirs to decide with `stepBy`'s existing rule.

## Review Focus

1. A finger that passes the 180° line between two move events (a fast flick) must not flip the sign: the sweep takes the shortest arc per event (Task 1).
2. Dragging past 2100-12-31 and then back: the moment sits at the limit while pushed, and leaves it on the first reverse move (Task 1).
3. A drag across a DST change: the moment moves by absolute time, not by calendar day (Task 2).
4. A typed date, valid or invalid, in the field when the finger lands: the field ends up showing the dragged moment, with no error row (Task 2).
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
`momentFor` is stateful: it adds the signed shortest arc from the previous angle to the sweep, then clamps the sweep. An ambiguous half turn in one event takes the negative way (`signedDegreesBetween` returns [−180, 180)); a dead-zone exit on the far side of the centre can produce it. Document this on the class.

- [ ] **Step 1: Write the failing tests** in `wheel_date_drag_test.dart` (anchor moment `DateTime.utc(2000, 1, 1, 12)` unless stated):
  - `momentFor(angle0)` right after the grab equals the anchor.
  - `touchAngle: 90`; `momentFor(105)` is `anchor + 15 days`; then `momentFor(90)` is the anchor again (clockwise goes back).
  - `momentFor(90.5)` from `touchAngle: 90` is `anchor + 12 hours` (continuous, not whole days).
  - A full counter-clockwise turn in steps of 30° (`touchAngle: 10`, `momentFor(40)`, `momentFor(70)`, … 12 calls ending at 10) is `anchor + 360 days`.
  - The shortest arc per event: `touchAngle: 350`, `momentFor(10)` is `anchor + 20 days`; `touchAngle: 10`, `momentFor(350)` is `anchor − 20 days`; and a crossing of the 180° line mid-drag, `touchAngle: 175`, `momentFor(185)`, `momentFor(195)`, is `anchor + 20 days`.
  - A jump of exactly 180° in one event counts as −180 (`signedDegreesBetween` returns [−180, 180)): `touchAngle: 0`, `momentFor(180)` is `anchor − 180 days`.
  - Clamp, upper: `moment: DateTime.utc(2100, 12, 30)`, `touchAngle: 0`; `momentFor(90)` equals `SupportedDateRange.end`; then `momentFor(80)` is `SupportedDateRange.end − 10 days` to within 1 µs (the first reverse move leaves the limit).
  - Clamp, lower: `moment: DateTime.utc(1900, 1, 2)`; `touchAngle: 90`; `momentFor(30)` equals `SupportedDateRange.start`.
  - The result is UTC (`isUtc`), and the constructor throws `ArgumentError` for a non-UTC moment.
- [ ] **Step 2:** Run `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/geometry/wheel_date_drag_test.dart` in `packages/feature_wheel` (the FVM launcher swallows exit codes). Expected: FAIL, `WheelDateDrag` undefined.
- [ ] **Step 3:** Implement `WheelDateDrag` in `wheel_drag.dart`. Sweep limits are computed once in the constructor in degrees: `(SupportedDateRange.start − moment) / 1 day` and `(SupportedDateRange.end − moment) / 1 day` (from `Duration.inMicroseconds / 86400000000`). `momentFor`: `sweep = clamp(sweep + signedDegreesBetween(previous, angle), lower, upper)`; return `start` / `end` exactly when the sweep sits on a limit, else `moment + Duration(microseconds: (sweep * 86400000000).round())` (at 200 years the value is about 6.3e15 µs, below 2^53, so the rounding is exact enough for whole-degree equality tests). Import `signedDegreesBetween` from `astro_core` (already imported file) and `SupportedDateRange`.
- [ ] **Step 4:** Re-run the file (same command). Expected: PASS.
- [ ] **Step 5:** Commit: `feat(ZOD-WHL-011): add the change-date drag arithmetic`.

### Task 2: The change-date branch of `WheelDragSurface`

**Files:**
- Modify: `packages/feature_wheel/lib/src/wheel_drag_surface.dart`
- Modify: `packages/feature_wheel/test/wheel_drag_surface_test.dart` (replace the test `change-date mode ignores the drag`, which pins the old behavior; no other assertion changes)
- Modify: `packages/feature_wheel/test/support/drag_harness.dart` (`pumpDragWheel` gets an optional `LocalTimeZone? zone`, default `FixedOffsetTimeZone(0)`, today hard-coded)
- Create: `packages/feature_wheel/test/wheel_date_drag_surface_test.dart`

**Interfaces (consumes):** `WheelDateDrag(touchAngle:, moment:)` and `.momentFor(angle)` (Task 1); `WheelController.setMoment(DateTime utc)`, `pause()`, `cancelSnap()`; `leaveTextField()` from `time/leave_text_field.dart`; `wheelDragStartsAt`, `inDeadZone`, `touchAngle`; test support `pumpDragWheel`, `drawnGeometry`, `pointAt`, `dragThrough`, `containerOf`, `wheelState`, `pointerLongitude`, `setPointer` (`test/support/drag_harness.dart`); `RuleZone.israel2026()` (`test/support/fake_zone.dart`, DST starts 2026-03-27T00:00Z); `FakePort` (`test/support/fake_port.dart`, its positions depend on the moment).
**Interfaces (produces):** none; behavior only.

- [ ] **Step 1: Write the failing tests** in `wheel_date_drag_surface_test.dart`, each after `setDragMode(WheelDragMode.changeDate)` and a pump; the moment is pinned with `setMoment` (a fixed UTC value, so tests do not depend on the clock):
  - `a quarter turn counter-clockwise advances the moment by 90 days`: `dragThrough(…, 90, [105, 120, …, 180])`; `wheelState(tester).moment == start + 90 days`.
  - `clockwise goes back` (−45° is −45 days).
  - `the pointer longitude does not change` (`pointerLongitude(tester)` equals its start value after a drag), and the drawn wheel did not turn.
  - `the moment changes once per move, not on release` (a `ProviderObserver` counts updates: read the count after `startGesture`, because the grab itself counts one, from `goToMoment`, then assert `updates - afterGrab == i` after each of 4 moves; a move inside the dead zone adds none).
  - `the date field and the positions table follow during the drag`: `pumpDragWheel(wrap: …)` with `Column(children: [SizedBox(width: 700, height: 720, child: screen), WheelTimeField(), SizedBox(width: 700, child: Consumer(…))])`, the `Consumer` building `WheelPositionsTable(results: computeWheelPositions(port, ref.watch(wheelStateProvider).moment))` over the shared `FakePort` (its positions vary with the moment); assert the field text and the Sun's degree text changed mid-drag, before `up()`.
  - `a full turn is 360 days`.
  - `a drag pauses playback, and it stays paused after release`: `play()` first; after the finger lands `wheelState.playing` is false; after `up()` still false.
  - `a touch outside the start radius, and a second finger, change nothing and do not pause`.
  - `the dead zone: nothing changes inside it; the anchor is taken at the first point outside`.
  - `switching the mode mid-drag ends the gesture: the moment stops moving`.
  - `a finger landing cancels a running snap`.
  - `a valid typed date is applied when the finger lands, and the field then follows the drag`.
  - `an invalid typed date is dropped when the finger lands and the field follows the drag`, two cases: (a) typed while still focused: land the finger (`leaveTextField` commits and fails, `goToMoment` clears it), drag, expect the field text to equal the formatted dragged moment and no error row; (b) type `99/99/9999`, blur with `tester.testTextInput.receiveAction(TextInputAction.done)` so the error row shows, assert it, then drag and expect the same end state. Case (b) is the one that needs `goToMoment`.
  - `the 2100 limit`: start at `DateTime.utc(2100, 12, 30)`, drag 90° counter-clockwise: the moment equals `SupportedDateRange.end` and the state is still valid; a reverse move leaves the limit at once. `the 1900 limit` likewise.
  - `DST`: under `RuleZone.israel2026()` (via the new `zone:` parameter) with the time field mounted, start at 2026-03-26T12:00Z and drag +24°: the moment equals the start + 576 h exactly, and the field's local hour has jumped by one across the boundary (14:00 to 15:00), the documented ZOD-GAN-003 behavior.
  - `Hebrew turns the date the same way`.
  - In `wheel_drag_surface_test.dart`, replace `change-date mode ignores the drag` with `change-date mode does not turn the wheel` (pointer unchanged after a drag; the moment assertions live in the new file).
- [ ] **Step 2:** Run both files with `"$HOME/fvm/versions/3.50.0/bin/flutter" test <files>` in `packages/feature_wheel`. Expected: FAIL for the tests that move the moment, pause playback or follow it (quarter turn, clockwise, full turn, pause, follow, limits, DST, Hebrew, typed text); the no-op tests (outside radius, second finger, mode switch, pointer unchanged) and the replaced one pass already.
- [ ] **Step 3:** Implement in `wheel_drag_surface.dart`. `_startsInside` drops its mode condition (the geometry test only); `_start` branches on `dragMode`. Change-date branch: `cancelSnap()`, `leaveTextField()`, `goToMoment(state.moment)`, `pause()`, **in that order**, then, if the down point is not in the dead zone, `_dateDrag = WheelDateDrag(touchAngle: touchAngle(point, center), moment: wheelState.moment)` (the grab is the down point, as in rotate mode, because the recognizer uses `DragStartBehavior.down`). Rotate branch unchanged (`cancelSnap()` then the anchor). Keep one gesture state: add `WheelDateDrag? _dateDrag` beside `_anchor`, cleared in `_end`. `_update`, change-date branch: return while in the dead zone; `_dateDrag ??=` the same construction at the first point outside it; then `setMoment(_dateDrag.momentFor(touchAngle(point, center)))`. Update the class doc comment (it still says change-date is ZOD-WHL-011). The mode listener's `_end()` stays.
- [ ] **Step 4:** Re-run both files. Expected: PASS.
- [ ] **Step 5:** Run the whole `packages/feature_wheel` suite once, with the pinned SDK path. Expected: exit 0, no existing assertion changed except the one replaced above.
- [ ] **Step 6:** Commit: `feat(ZOD-WHL-011): drag the date in change-date mode`.

### Task 3: App-level check, whole-branch review, verification, records

**Files:**
- Modify: `docs/development/zodiac-wheel/ZOD-WHL-011-implement-change-date-drag-mode.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md`
- Test: none new (the screen-level behavior is covered in Task 2; nothing mounts the screen in the app before ZOD-WHL-025)

- [ ] **Step 1:** One independent review of the whole branch (`main..HEAD`) by a fresh reviewer; resolve Important findings test-first.
- [ ] **Step 2:** Verify, one package at a time, recording exit codes, counts and the head commit: `flutter test` in `packages/feature_wheel`, `packages/shared_ui` and `apps/astro_mobile`; `dart test test/architecture` at the root; `dart run melos run lint`; a format check on the changed files. Call the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter`), with its `bin` on `PATH` for Melos, because the FVM launcher swallows exit codes.
- [ ] **Step 3:** Records, only after Step 2: tick the three acceptance criteria in the task file with the evidence (criterion 2, the hint text, is covered by the existing `wheel_drag_mode_bar_test.dart`); **replace the task file's "explicit design gap" Notes bullet and its Design Reference wording, and the `TASKS.md` design-reference-coverage paragraph (line 576, "change-date-mode hint styling"), with the finding that the kit covers the mode (`_source/wheel.html:109`) and that no further visual treatment is specified**; set the task Done (host) and update `TASKS.md`; update `docs/PROGRESS.md` (Current Task, Completed, Verification, Git State, Technical Decisions D1 to D11 in brief, Next Recommended Task). Task notes: ZOD-WHL-012 inherits D4 to D6 and the open rotate-mode snap edge (D9); ZOD-WHL-013 and ZOD-WHL-012 read `stepBy`'s range rule for the 1900 to 2100 edge; ZOD-WHL-025 mounts the screen for the device check.
- [ ] **Step 4:** Push the branch and open the PR (Section 8 of the skill); add the PR link in a follow-up commit.

## Acceptance criteria to tests

| Criterion | Test |
|---|---|
| T-UI-2 (change-date portion): dragging moves the date at 1° per day | `wheel_date_drag_test.dart` (arithmetic), `wheel_date_drag_surface_test.dart` quarter turn, clockwise, full turn |
| Switching to this mode changes the hint | existing `wheel_drag_mode_bar_test.dart` (`tapping Change date switches the mode and the hint`) |
| Date changes are reflected immediately in the date field and the positions table | `wheel_date_drag_surface_test.dart` follow-during-drag test (state plus the two widgets over one provider), one update per move. Wiring them into the screen is ZOD-WHL-025 (D10) |

## Risks

- **A move event per frame calls `setMoment`, which resolves positions for the new moment** (`WheelPositionsCache`). The rotate drag has the same one-update-per-move shape; a drag is bounded by the display's frame rate, and the cache is already shared with the Time panel. If a device check (after ZOD-WHL-025) shows jank, coalescing moves to one per frame is the fix; not planned now.
- **Hebrew field text and the time zone label** are not touched; the DST test uses the existing fake zone.
- **The rotate-mode snap-under-finger edge (D9)** stays open.

## Plan review

### Round 1 (comprehensive; plan at `f12aeae`)

**Verdict:** approve after corrections. No Critical finding; nothing needed a product-owner decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The date drag was anchored at the first move, not the finger-down point (the recognizer uses `DragStartBehavior.down`), so a quarter turn would give +75 days, not +90 | Applied: `_start` creates the drag at the down point; `_update` creates it at the first point outside the dead zone otherwise (Task 2 Step 3) |
| I2 | Important | The screen mounts neither the readout nor the table, and `pumpDragWheel` cannot show them following | Applied: the readout is dropped from the test (D10); the table and field are wired in the test through `wrap:` over one provider; screen wiring is ZOD-WHL-025 (criterion 3 row) |
| I3 | Important | A rejected typed date would stand against the dragged moment (`_syncText` keeps text that differs from the canonical one) | Applied: `goToMoment(state.moment)` at the grab after `leaveTextField()` (D7); a valid and an invalid typed-date test |
| I4 | Important | The DST test passed whatever the implementation did, and the harness cannot set a zone | Applied: `zone:` parameter on `pumpDragWheel`; the test asserts the shown local hour jumps under `RuleZone.israel2026()` |
| M1 | Minor | Step 2's expected failures were wrong | Applied |
| M2 | Minor | Bare `flutter test` in steps | Applied: pinned SDK path |
| M3 | Minor | The 170 to 190 flick test could not tell shortest-arc from a naive difference | Applied: 350 to 10, 10 to 350 and a mid-drag crossing |
| M4 | Minor | A jump of exactly 180° counts as −180 | Applied: test and class doc note |
| M5 | Minor | Precision of the microsecond rounding | Applied: one sentence in Task 1 Step 3 |
| M6 | Minor | Name both places in `TASKS.md`/the task file that call the gap | Applied: Task 3 Step 3 |

### Round 2 (focused; revision `f12aeae..6969fb8`)

**Verdict:** approve after corrections. Round-1 findings I1 to I4 and M1 to M6 confirmed resolved; the grab-time `goToMoment` is sound (the field resets, no tick can intervene, only `WheelTimeField` consumes `momentResets`). No product-owner decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I5 | Important | The one-update-per-move test would be off by one: the grab's `goToMoment` counts an update | Applied: count after `startGesture`; a dead-zone move adds none |
| I6 | Important | The invalid-typed-date test asserted an error row that exists only after a blur | Applied: two cases, typed while focused and blurred first with an error row |
| M7 | Minor | The `wrap:` content needed bounded sizes | Applied: 700 × 720 screen box, 700-wide table |
| M8 | Minor | D1 still said the readout updates | Applied |
| M9 | Minor | Record the new findings | This table |

**Open items:** the rotate-mode snap-under-finger edge (D9) stays open by design.
