# ZOD-WHL-014 - Build the Time panel: date/time field and Now button

## Metadata

- **ID:** ZOD-WHL-014
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the date-and-time input and Now shortcut that drive the wheel's displayed moment.

## Implementation Details

- Date-and-time field (uses [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md)) bound to the shared wheel-time state.
- **Now** button in accent-outline style ([ZOD-UI-004](../shared-ui-design-system/ZOD-UI-004-implement-the-button-components-primary-secondary-accent-outline-quiet.md)) sets the field to the current device moment.
- Device time zone displayed at the end of the transport row (e.g., "Device time, Asia/Jerusalem (UTC+2)").

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` "Time" panel (date field "09/11/2026 12:00", Now button, time-zone text at the end of the transport row); `design-reference/zodiann/MASTER.md` §7.3 "Time panel".

## Acceptance Criteria

- [x] Field and Now button match the reference screenshot. (Host: layout tests against the kit's CSS and the screenshot's geometry, `wheel_time_field_fidelity_test.dart`, no pixel diff. One deliberate difference: the calendar icon is tappable, so the value starts 8 px further along than the kit draws it. Device, 2026-12-10: the Time panel on the phone (Hebrew and English) was compared by eye with the designer's full-page mobile screenshot: the field with its calendar icon and value, the accent-outline Now button, the step control and the transport row agree; no pixel diff.)
- [x] Changing the field updates the wheel, readout, and positions table immediately. (Scope, owner decision 2026-12-06: verified here are the wheel's body markers and the computed positions, and a readout fed by the same functions, `wheel_time_readout_test.dart`. Nothing from this task is in the running app until ZOD-WHL-025 places it: the readout is mounted by ZOD-WHL-025, and the positions table is ZOD-WHL-018, whose own test closes the table half.)
- [x] Time zone label reflects the actual device zone, not a hard-coded value. (Host: the label reads the injected zone, the injected name and the offset at the shown moment, in several zones. Device, 2026-12-10: on the phone the label read "Device time, Asia/Jerusalem (UTC+2)" through the real `flutter_timezone` lookup, in English and (with the name kept whole by a word joiner) in Hebrew. Only the phone's own zone was observed; other zones are covered by the host tests.)

## Dependencies

- [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md) — Implement the input/field component
- [ZOD-UI-004](../shared-ui-design-system/ZOD-UI-004-implement-the-button-components-primary-secondary-accent-outline-quiet.md) — Implement the button components (primary, secondary, accent-outline, quiet, danger) and their states
- [ZOD-WHL-009](../zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md) — Implement the fixed pointer and "under the pointer" readout

## Specification References

- WH-11
- MASTER.md §7.3

## Notes

- **State (2026-12-06):** implemented and verified on the host; the independent whole-branch review and the device check are outstanding. **Closed 2026-12-10:** the device check ran on the phone as part of ZOD-WHL-025 (PR #111, merged `cdc66ed`) and ticked criteria 1 and 3 (the independent whole-branch review of 2026-12-06 is recorded in PROGRESS.md). Plan: `docs/plans/ZOD-WHL-014-time-panel-field-and-now.md`. Criterion 2 is ticked with its scope; criteria 1 and 3 stay open for the device check.
- **What exists:** `WheelState.moment` (UTC), `setMoment` and `setNow`; `wheelClockProvider`, `wheelTimeZoneProvider` and `deviceZoneNameProvider` (injection points); `wheelEphemerisProvider` (the wheel's own port provider, bound in the app behind the supported-range guard); `computeWheelPositions`, `wheelLongitudes`, `wheelMarkers`, `wheelFailedBodies` and `WheelPositionsCache`; `WheelScreen` drawing `BodyMarkersLayer` (pointer last) and a line naming bodies with no position; `WheelTimeField` (typed or picked, Now) and `WheelTimeZoneLabel`; `ZodiannTextField.onLeadingIconTap`.
- **Hand-offs:** ZOD-WHL-025 places `WheelTimeField`, `WheelTimeZoneLabel` (at the end of the transport row) and the readout, passes the screen's positions down, and decides the failure line's place. ZOD-WHL-018 reads the same positions; its test closes criterion 2's table half. ZOD-WHL-015, 016 and 017 change the time through `setMoment`. ZOD-L10-010 replaces `wheel_time_format.dart` (English day-first and one space between date and time until then). ZOD-WHL-023 builds the screen-open state over `setNow`.
- **Design gaps (recorded, not invented):** the picker dialogs are the stock Material pickers in the app theme (24-hour time); the failure line reuses the field error row's look; the value starts 8 px further along in the field because the icon is tappable.

- **From ZOD-WHL-004 planning (2026-12-05):** this task also computes the body positions for the wheel's time (through `EphemerisPort`) and adds `BodyMarkersLayer`, fed with them, to the screen's layers. No other wheel task owns that wiring. Show a body whose position failed: the layer silently draws whatever subset it is given. From the ZOD-WHL-004 code review: keep the fixed layers (`InnerDiscLayer`, `SignRingLayer`, `DegreeScaleLayer`) `const` in the screen's layer list; they have no `==`, so a non-const instance forces a repaint on every rebuild.
- **From ZOD-WHL-009 (2026-12-06):** compute one `Map<Body, double>` of the successful positions, feed `BodyMarkersLayer` from it, and keep it where the screen layout can pass it to `UnderPointerReadout(longitudes:)`; the readout is not mounted until ZOD-WHL-025 unless this task mounts it. Keep `PointerLayer` last in the wheel's layers. A body with no position has no chip, so show the failure.

- **From ZOD-SQR-020 (2026-12-13), not verified:** `wheel_time_field.dart` places its "Now" button in the same bottom-aligned way the Square's anchor field did, so a validation message probably pushes the button below the field. `ZodiannTextField.trailing` keeps a button level with the box.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
