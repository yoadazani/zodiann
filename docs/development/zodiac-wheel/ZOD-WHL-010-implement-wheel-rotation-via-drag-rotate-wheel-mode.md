# ZOD-WHL-010 - Implement wheel rotation via drag (rotate-wheel mode)

## Metadata

- **ID:** ZOD-WHL-010
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

Implement the primary touch interaction: dragging rotates the wheel around its center, following the angle of the touch point, with time held fixed.

## Implementation Details

- Compute rotation from the angle between the wheel's center and the current touch point, updated continuously during the drag (not just on release).
- Active only in "Rotate wheel" mode (the other mode is [ZOD-WHL-011](../zodiac-wheel/ZOD-WHL-011-implement-change-date-drag-mode.md)); mode is chosen via the segmented control in the wheel panel head (WH-9).
- Must sustain 60fps-class smoothness with all 11 bodies and aspect chords visible (performance budget verified in [ZOD-NFR-002](../performance-accessibility-reliability/ZOD-NFR-002-measure-and-tune-wheel-drag-frame-rate.md)).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` ("Rotate wheel" segmented control, selected, with the hint text "Drag to turn the wheel. Time stays fixed." at the top-right of the panel); `design-reference/zodiann/MASTER.md` §7.3 "Drag mode".

## Acceptance Criteria

- [x] T-UI-2 passes (rotate-mode portion): dragging rotates the wheel display; underlying time does not change. (Closed by ZOD-WHL-014, 2026-12-06: `wheel_drag_surface_test.dart` "only the pointer longitude changes" now also asserts that `WheelState.moment` is unchanged by a drag.)
- [x] Rotation tracks the touch angle continuously and smoothly during the drag. (Host tests: the state changes on every move and the wheel repaints once per move; the 60 fps measurement is ZOD-NFR-002.)
- [x] Hint text updates to match the active mode, per the screenshot. (Verified on `WheelDragModeBar` alone: it is not in the running app until ZOD-WHL-025 places it.)

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) — Build the wheel canvas and proportion system
- [ZOD-WHL-009](../zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md) — Implement the fixed pointer and "under the pointer" readout
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component

## Specification References

- WH-8
- WH-9
- T-UI-2
- MASTER.md §7.3

## Notes

- **State (2026-12-06, closed by ZOD-WHL-014):** Done. Criterion 1 was closed when ZOD-WHL-014 gave the state a time and extended the drag test to it. Earlier state: implemented and verified on the host. Criteria 2 and 3 are met. Criterion 1 stays open: the rotation half is verified, but "time does not change" is checked only as "no `WheelState` field except the pointer longitude changes", because the state has no time until ZOD-WHL-014. ZOD-WHL-014 extends `wheel_drag_surface_test.dart` ("only the pointer longitude changes") to the time field and ticks criterion 1, which sets this task Done. Plan: `docs/plans/ZOD-WHL-010-drag-rotate-wheel.md`.
- **What exists:** `WheelDragSurface` (inside `WheelScreen`; takes a single finger on the wheel at once, so a scroll parent cannot beat it), `WheelDragMode` in `WheelState` with `setDragMode`, `WheelDragModeBar` (a `ZodiannPanelHead`: control at the start, hint at the end edge, below it on a phone), the ARB keys `wheelDragRotate`, `wheelDragChangeDate`, `wheelDragRotateHint`, `wheelDragChangeDateHint`, and the tokens `ZodiannSize.wheelDragSlop` and `wheelDragDeadZone`.
- **Hand-offs:** ZOD-WHL-011 fills the `changeDate` branch of the surface (it ignores the drag today) and uses the two `changeDate` ARB keys; it does not add the hint again. ZOD-WHL-025 puts `WheelDragModeBar` at the top of the wheel `ZodiannPanel` and must check on a device that a drag started on the wheel in a scrolling phone page turns the wheel while a drag from beside the disc scrolls the page.
- **Deferred review minors:** the "surface agrees with the painter" test re-fits the geometry instead of reading the painted box; a mode change during a drag is untested; no Hebrew semantics assertions; the barrel exports the generic names `touchAngle`, `inDeadZone` and `wheelDragStartsAt`.
- **No group label:** the segmented control has no screen-reader group name, because the owner's rule is copy from the kit only and the kit has none.

- **From ZOD-WHL-009 (2026-12-06):** `PointerLayer` and `UnderPointerReadout` follow `wheelStateProvider`'s pointer longitude. This task closes the drag half of ZOD-WHL-009 criterion 2 with a host widget test: the draggable wheel and `UnderPointerReadout` under one `ProviderScope`, the readout's text changing during a drag. If ZOD-WHL-017's playback test already exists, tick that criterion and set ZOD-WHL-009 Done. The readout's height changes when chips wrap to a second row, or when a chip grows at large text.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
