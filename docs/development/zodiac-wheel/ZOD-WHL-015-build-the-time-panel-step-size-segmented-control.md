# ZOD-WHL-015 - Build the Time panel: step-size segmented control

## Metadata

- **ID:** ZOD-WHL-015
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Build the Hour/Day/Week/30 days step-size selector that governs the back/forward buttons and playback speed-of-advance.

## Implementation Details

- Full-width segmented control ([ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md)) with four options: Hour, Day, Week, 30 days.
- Selected step size is read by [ZOD-WHL-016](../zodiac-wheel/ZOD-WHL-016-build-the-time-panel-back-forward-step-buttons.md) (back/forward) and [ZOD-WHL-017](../zodiac-wheel/ZOD-WHL-017-build-automatic-playback-play-pause.md) (playback).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` "Step" row (Hour / Day selected / Week / 30 days).

## Acceptance Criteria

- [x] Matches the reference screenshot exactly (default selection: Day). (Host only, not checked on a device: positions measured from the English and Hebrew desktop screens, `wheel_step_control_fidelity_test.dart`. One accepted difference in Hebrew: the short "יום" keeps a 44 px touch slot, so "שבוע" and "30 יום" sit about 5 px further along than drawn.)
- [x] Selecting a step size immediately changes the back/forward button's time delta. (Host tests, not on a device: ZOD-WHL-016, "choosing another step changes what a tap moves".)

## Dependencies

- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-WHL-014](../zodiac-wheel/ZOD-WHL-014-build-the-time-panel-date-time-field-and-now-button.md) — Build the Time panel: date/time field and Now button

## Specification References

- WH-11
- MASTER.md §7.3

## Notes

- **State (2026-12-07):** Done on host evidence; criterion 2 closed with ZOD-WHL-016. Plan: `docs/plans/ZOD-WHL-015-step-size-control.md`.
- **Large text (2026-12-20):** the step control's labels are ellipsized at large text scale and narrow widths while `ZodiannSegmentedControl` ellipsizes. [ZOD-UI-016](../shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md) replaces that with wrapping, then stacking; `tightSegments` is kept. Re-run this control's tests and goldens when it lands.
- **What exists:** `WheelStep` (fixed durations: 1, 24, 168 and 720 hours), `WheelState.step`, `setStep` and `stepBy`; `WheelStepControl`; `ZodiannSegmentedControl.tightSegments`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
