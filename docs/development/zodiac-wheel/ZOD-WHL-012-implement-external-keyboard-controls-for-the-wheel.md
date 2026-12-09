# ZOD-WHL-012 - Implement external-keyboard controls for the wheel

## Metadata

- **ID:** ZOD-WHL-012
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

When the wheel has keyboard focus, left/right arrows move one degree (ten with Shift), honoring whichever drag mode is currently selected.

## Implementation Details

- Arrow key = 1° step; Shift+arrow = 10° step.
- Behavior depends on the active mode exactly as the touch-drag does: rotate-wheel mode moves the display, change-date mode moves time by the equivalent days.
- A visible dashed `focus` ring renders outside the rim when the wheel holds keyboard focus.

## Design Reference

`design-reference/zodiann/MASTER.md` §7.2 "Focus (WH-10)" row for the dashed-ring treatment.

## Acceptance Criteria

- [x] Arrow keys move the wheel/date by exactly 1° (10° with Shift), matching the active mode. *(Host, 2026-12-09: `test/state/wheel_turn_by_test.dart` and `test/wheel_keyboard_surface_test.dart`: rotate mode lowers or raises the longitude by exactly 1 or 10; change-date mode moves 1 or 10 days; Left is counter-clockwise.)*
- [x] Focus ring appears exactly per the MASTER.md spec when the wheel is focused via Tab. *(Host: `test/canvas/wheel_focus_ring_test.dart`: dashed, `focus` colour, 2 px, outside the rim, inside the box, shown after Tab. The dash pattern, 6 px dash and 4 px gap, is a design gap: MASTER says only "dashed".)*
- [x] Behavior is equivalent whether triggered by physical keyboard or an external Bluetooth keyboard on mobile. *(Host: the handler reads logical keys only; the same keys sent as android, windows, linux and macos give identical results. A real Bluetooth keyboard on a phone is a device check for ZOD-WHL-025.)*

## Dependencies

- [ZOD-WHL-010](../zodiac-wheel/ZOD-WHL-010-implement-wheel-rotation-via-drag-rotate-wheel-mode.md) — Implement wheel rotation via drag (rotate-wheel mode)
- [ZOD-WHL-011](../zodiac-wheel/ZOD-WHL-011-implement-change-date-drag-mode.md) — Implement change-date drag mode

## Specification References

- WH-10
- MASTER.md §7.2

## Notes

- **From ZOD-WHL-017 (2026-12-07):** decide here whether keyboard and screen-reader date actions stop playback (the buttons and the date field do not). Holding Enter or Space on play repeats the toggle (a deferred review minor).
- **From ZOD-WHL-016 (2026-12-07):** `setMoment` applies no date-range limit (only `stepBy` does): decide here what happens at the 1900 to 2100 edge.
- **From ZOD-WHL-010 (2026-12-06):** the drag mode is `WheelState.dragMode` (`WheelDragMode.rotateWheel` / `changeDate`). Arrow keys follow it. In rotate mode, one degree is `setPointerLongitude(current ∓ 1)`; a counter-clockwise turn lowers the pointer longitude, as a drag does. `WheelDragSurface` is where the wheel's gestures live.
- **From ZOD-WHL-019 (2026-12-07):** turn the wheel through `setPointerLongitude`, which cancels a running snap.
- **Implemented (2026-12-09):** `WheelController.turnBy(int degrees)` (positive is counter-clockwise; rotate mode lowers the longitude, change-date mode moves days, clamps at 1900 to 2100 and pauses playback), a `Focus` on `WheelDragSurface` (Left/Right, Shift for ten, key repeat steps again, Control/Alt/Meta and Up/Down ignored), and `WheelFocusRing`. A mouse press on the wheel gives it focus; a touch does not. Decisions: `docs/plans/ZOD-WHL-012-external-keyboard-controls.md`.
- **Settled here:** the ZOD-WHL-017 note (keys pause playback in change-date mode only) and the ZOD-WHL-016 note (a change-date key press clamps at the edge).
- **For ZOD-WHL-013:** call `WheelController.turnBy` for the screen-reader actions, so they get the same mode, clamp and pause rules. The wheel's `Focus` currently gives TalkBack an unlabelled stop; label it there.
- **Deferred minors:** the `Stack` in `WheelDragSurface` keeps the default clip (use `Clip.none` if a layer ever paints outside the canvas box); three tests are weaker than they could be (the date-field and mode-bar arrow tests do not assert the caret or selection moved; the ring paint test matches one arc, not its centre or count); nothing covers the highlight-mode listener switching from touch to keyboard. Holding Enter or Space on the play button still repeats the toggle (ZOD-WHL-017, transport row, not the wheel).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
