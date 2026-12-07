# ZOD-WHL-009 - Implement the fixed pointer and "under the pointer" readout

## Metadata

- **ID:** ZOD-WHL-009
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

Draw the fixed pointer at 12 o'clock (which never moves — the wheel rotates under it) and the readout panel showing exactly what's under it.

## Implementation Details

- Pointer: `accent`-colored 18×18 triangle above the rim, plus a 1.5px `accent` line across the sign band at 12 o'clock.
- Readout: label "Under the pointer," then position in display type (44/300): `17°03′`, sign glyph in element color, sign name at 26 in `text-2`.
- Below it: "Within 3° of the pointer" with one pill chip per body currently within 3° of the pointer (glyph, name, position).
- Degree/minute under the pointer is derived purely from current wheel rotation + fixed body positions — it is not a separate computation (reuses [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md)'s formatting).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` ("17°03′ Scorpio" readout and the "Sun 17°03′ / Moon 18°41′" pill chips below it); `design-reference/zodiann/MASTER.md` §7.2 "Pointer" and §7.3 "Readout".

## Acceptance Criteria

- [x] Pointer position is fixed on screen at all times; only the wheel rotates beneath it.
- [x] Readout text updates live as the wheel rotates (drag or playback).
- [x] Pill chips appear/disappear correctly as bodies cross the 3° threshold.

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) — Build the wheel canvas and proportion system
- [ZOD-WHL-004](../zodiac-wheel/ZOD-WHL-004-render-body-markers-glyph-degree-label-connector-true-position-dot.md) — Render body markers (glyph, degree label, connector, true-position dot)

## Specification References

- WH-7
- MASTER.md §7.2, §7.3

## Notes

- **Done (2026-12-07, host):** criterion 2's playback half is closed by `wheel_playback_screen_test.dart` (ZOD-WHL-017). No device run; nothing mounts the readout before ZOD-WHL-025.
- **Drag half closed (2026-12-06, ZOD-WHL-010):** `wheel_drag_surface_test.dart` shows `UnderPointerReadout`'s text changing during a drag. Criterion 2 stays open for the playback half (ZOD-WHL-017).
- **State (2026-12-06):** implemented and verified on the host. Criteria 1 and 3 are met. Criterion 2 stays open: the readout follows the state's pointer longitude, but drag (ZOD-WHL-010) and playback (ZOD-WHL-017) do not exist yet.
- **A chip never cuts a body name:** when the name and position do not fit on one line, the position moves under the name.
- **From ZOD-L10-007 (2026-11-14):** the sign under the pointer is a `ZodiacSign`; display it with `ZodiannLocalizations.signName`. Never keep or compare a display name.
- **From ZOD-EPH-005 (2026-11-30):** the readout and the chips use `ZodiacPosition.fromLongitude` and its `degreeMinute`; check the string in the Hebrew layout.
- **Decisions from planning (2026-12-06; [plan](../../plans/ZOD-WHL-009-pointer-readout.md)):**
  - With no body within 3°, the "Within 3°" heading stays and the chip row keeps one chip's height, with no new wording.
  - The degree is 44 on desktop, 38 on tablet and 34 on phone.
  - A reading too wide for one line moves the sign glyph and name below the degree, which keeps its size.
  - This task also draws the kit's centre dot (radius 2.5, `accent`).
  - The readout takes the body longitudes as an input; ZOD-WHL-014 supplies real positions.
  - Criterion 2 is closed by ZOD-WHL-010 (drag) and ZOD-WHL-017 (playback). ZOD-WHL-010, 014 and 018 may start once this task's implementation, host tests and independent code review pass; the same lifts ZOD-WHL-024's dependency on this task.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
