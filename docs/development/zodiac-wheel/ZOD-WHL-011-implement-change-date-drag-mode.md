# ZOD-WHL-011 - Implement change-date drag mode

## Metadata

- **ID:** ZOD-WHL-011
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Implement the second drag mode: a counterclockwise drag advances time at a fixed ratio of one degree of drag to one day of time, instead of rotating the display.

## Implementation Details

- Selected via the same "Rotate wheel" / "Change date" segmented control as [ZOD-WHL-010](../zodiac-wheel/ZOD-WHL-010-implement-wheel-rotation-via-drag-rotate-wheel-mode.md).
- Counterclockwise drag → time advances; clockwise → time moves backward, at exactly 1°/day.
- Changing time in this mode must update every dependent panel (positions table, readout, time field) through the same state the Time panel controls use ([ZOD-WHL-014](../zodiac-wheel/ZOD-WHL-014-build-the-time-panel-date-time-field-and-now-button.md)), not a separate code path.

## Design Reference

`design-reference/zodiann/MASTER.md` §7.3 "Drag mode" (the hint text changes to describe this mode) and `design-reference/zodiann/_source/wheel.html:109`, which renders the change-date state: the same `.drag-hint` style with its own copy (EN "Drag counterclockwise to move time forward, one degree per day.", HE in the kit). The kit specifies no other visual treatment for this mode, and none was added.

## Acceptance Criteria

- [x] T-UI-2 passes (change-date portion): dragging in this mode moves the date at 1° per day. *(Host, 2026-12-09: `test/geometry/wheel_date_drag_test.dart` and `test/wheel_date_drag_surface_test.dart`: a quarter turn is 90 days, a full turn 360, clockwise goes back.)*
- [x] Switching to this mode changes the hint text to describe date-changing behavior. *(Existing `test/wheel_drag_mode_bar_test.dart`, `tapping Change date switches the mode and the hint`.)*
- [x] Date changes from dragging are reflected immediately in the Time panel's date field and the positions table. *(Host: the field and the table mounted beside the drag surface over the one provider follow on every move. Putting them in one screen is ZOD-WHL-025.)*

## Dependencies

- [ZOD-WHL-010](../zodiac-wheel/ZOD-WHL-010-implement-wheel-rotation-via-drag-rotate-wheel-mode.md) — Implement wheel rotation via drag (rotate-wheel mode)
- [ZOD-WHL-014](../zodiac-wheel/ZOD-WHL-014-build-the-time-panel-date-time-field-and-now-button.md) — Build the Time panel: date/time field and Now button

## Specification References

- WH-9
- T-UI-2

## Notes

- **From ZOD-WHL-017 (2026-12-07):** other time controls do not stop playback, but that was decided before a drag could change the date (a rotate drag only turns the wheel). Decide here what a change-date drag does while playing; `WheelController.pause` stops it.
- **From ZOD-WHL-016 (2026-12-07):** `setMoment` applies no date-range limit (only `stepBy` does): decide here what happens at the 1900 to 2100 edge.
- **From ZOD-WHL-010 (2026-12-06):** the mode switch, the state (`WheelState.dragMode`, `setDragMode`) and the hint copy exist: ARB keys `wheelDragChangeDate` and `wheelDragChangeDateHint` (the kit's wheel.html text). Do not add them again. Fill the `changeDate` branch of `WheelDragSurface` (`lib/src/wheel_drag_surface.dart`): the recognizer already takes the gesture only in rotate-wheel mode, so it must also take it in change-date mode.
- **Design (2026-12-09):** the earlier "explicit design gap" is closed: the kit covers this mode (`_source/wheel.html:109`) and specifies nothing beyond the hint. No visual treatment was invented.
- **Implemented (2026-12-09):** `WheelDateDrag` (`lib/src/geometry/wheel_drag.dart`) and the change-date branch of `WheelDragSurface`. The pointer stays fixed; the moment moves 1° = 24 h of absolute time, continuous, clamped to 1900 to 2100 (the clamp is on the swept sum, so reversing leaves a limit at once); a finger that takes hold pauses playback, applies a typed date and drops typed or rejected field text (`goToMoment`). Plan: `docs/plans/ZOD-WHL-011-change-date-drag.md`.
- **For ZOD-WHL-012:** the keyboard follows the same rules for the 1900 to 2100 edge (`stepBy` refuses a step that would leave the range; a drag clamps). Settle there whether a key stops playback, as a drag does. Open edge, rotate mode only: a snap started while a finger holds the wheel turns the wheel under the finger and the next move jumps back (a keyboard Enter is one way to reach it); a change-date drag does not have it, because the finger never drives the pointer.
- **For ZOD-WHL-025:** mounting the screen puts the table, field and readout over the same provider; the device check of the drag (one `setMoment` per move event, one positions recompute) waits for it. If it janks, coalesce moves to one per frame.
- **Deferred minors:** crossing the dead zone can add up to about 180 days in one event (`WheelDateDrag` is not re-based after the dead zone; documented on the class); a plain tap in this mode counts as a grab (pauses playback, resets the field).
- **From ZOD-WHL-019 (2026-12-07):** a change-date drag must call `cancelSnap()` when the finger lands, as the rotate drag does. Open edge from the review, to settle while touching `WheelDragSurface`: a snap started while a finger already holds the wheel (a second finger on a row, or a keyboard Enter) turns the wheel under that finger, and its next move jumps back to the drag's anchor.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
