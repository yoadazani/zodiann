# ZOD-WHL-016 - Build the Time panel: back/forward step buttons

## Metadata

- **ID:** ZOD-WHL-016
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Build the two transport buttons that step the wheel's time backward/forward by the currently selected step size.

## Implementation Details

- 46px boxed icon buttons, using the `chevL`/`chevR` icons (which already swap sides under RTL per [ZOD-FND-009](../foundations-architecture/ZOD-FND-009-integrate-the-33-icon-set-as-svg-assets.md)).
- Each tap moves time by exactly one unit of the selected step (Hour/Day/Week/30 days).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (back/forward buttons flanking the play button); `design-reference/zodiann/MASTER.md` §7.3 "Transport".

## Acceptance Criteria

- [x] Each tap advances/retreats time by exactly one step unit. (Host tests, not on a device: `wheel_transport_row_test.dart`, all four steps.)
- [x] Buttons visually and functionally swap sides under RTL (back points right in Hebrew). (Host tests, not on a device: order, chevrons, what a tap moves, and positions against the Hebrew desktop screen.)

## Dependencies

- [ZOD-WHL-015](../zodiac-wheel/ZOD-WHL-015-build-the-time-panel-step-size-segmented-control.md) — Build the Time panel: step-size segmented control
- [ZOD-FND-009](../foundations-architecture/ZOD-FND-009-integrate-the-33-icon-set-as-svg-assets.md) — Integrate the 33-icon set as SVG assets

## Specification References

- WH-11
- MASTER.md §7.3
- L-4

## Notes

- **State (2026-12-07):** Done on host evidence; nothing mounts the row before ZOD-WHL-025. Plan: `docs/plans/ZOD-WHL-016-step-buttons.md`. A button is disabled when its next step would leave 1900 to 2100, and `stepBy` refuses that step.
- **From ZOD-WHL-015 (2026-12-07):** the buttons call `WheelController.stepBy(-1)` and `stepBy(1)`; test that changing the step changes what a tap moves, and tick ZOD-WHL-015 criterion 2 (then set that task Done). `stepBy` applies no date-range limit: decide here what a button does at the 1900 to 2100 edge.
- **Icon buttons (ZOD-UI-004):** follow the button state model: `ZodiannStates` (hover brightness 1.12 over 150 ms, pressed 0.94 + 1 px down, disabled 0.42), the keyboard-only 2 px `focus` ring at offset 2 (`ZodiannFocusRingPainter` pattern) and a ≥ 44 × 44 hit target.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
