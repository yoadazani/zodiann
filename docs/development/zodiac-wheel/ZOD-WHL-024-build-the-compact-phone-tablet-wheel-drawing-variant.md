# ZOD-WHL-024 - Build the compact (phone/tablet) wheel drawing variant

## Metadata

- **ID:** ZOD-WHL-024
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Apply the compact proportion set from [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) across every wheel-drawing task so the wheel reads correctly on small screens, per the documented D6 deviation.

## Implementation Details

- Switch all radius fractions, glyph sizes, and label sizes to the "Compact" column of MASTER.md §7.2's table at the tablet/phone breakpoints.
- Apply the 16° (not 11°) display-spread threshold from [ZOD-WHL-005](../zodiac-wheel/ZOD-WHL-005-implement-the-body-display-spread-collision-avoidance-algorithm.md) only in this compact mode.

## Design Reference

`design-reference/zodiann/responsive/mobile/zodiac-wheel_mobile_{en,he}_{dark,light}.png` and `responsive/tablet/zodiac-wheel_{tablet,tablet-landscape}_*`; `design-reference/zodiann/MASTER.md` §7.2 compact column; `DESIGN_DECISIONS.md` D6.

## Acceptance Criteria

- [x] Rendered phone/tablet wheel matches the responsive screenshots' proportions. (Host, code head `f2d46a8`: `WheelScreen` draws the compact table with 16° at 1100 and narrower; each layer's compact render is compared with the kit; `test/design/wheel_compact_png_test.dart` shows the phone and tablet screenshots use that drawing; by eye, the app wheel with the kit's sample data at 390 and 834 matches them, except that ℞ is sans in the app and serif in the screenshots. Not checked on a device.)
- [x] Glyphs are legible (not the ~9px desktop-scaled-down size D6 explicitly rejects). (Host: about 14.9 px on a 390 px phone and 12.0 px on a 320 px one, `compact_glyph_size_test.dart`.)

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) through [ZOD-WHL-009](../zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md)

## Specification References

- DESIGN_DECISIONS.md D6
- MASTER.md §7.2

## Notes

- **From ZOD-WHL-009 planning (2026-12-06):** ZOD-WHL-009 stops blocking this task once its implementation, host tests and independent code review pass, even while it is In Progress. ZOD-WHL-005 to 008 must still be Done. (Superseded for ZOD-WHL-005 only: its last criterion could close only through this task. ZOD-WHL-001 to 004 and 006 to 009 were Done when it started.)
ZOD-WHL-001 owns the desktop / compact proportion-table switch at the 1100 breakpoint (`WheelScreen`, decided 2026-11-17). This task applies the compact sizes inside each layer and applies ZOD-WHL-005's 16° display-spread threshold in compact mode (design decision D6); it does not re-implement the switch.

**From ZOD-WHL-005 planning (2026-12-06):** ZOD-WHL-005 defines `BodySpread.compactSeparation` (16°) but does not wire it: until this task, `WheelScreen` spreads at `BodySpread.desktopSeparation` (11°) at every width, so the phone and tablet wheel spreads at 11° and close discs can overlap there (at the compact disc size 11° is narrower than a disc). This task wired the 16° constant in compact mode. The spread function is the kit's exact algorithm, including the compact Sun and Moon swap with crossed connectors; keep it.

**From ZOD-UI-010 (2026-11-23):** the kit's compact table range is `max-width: 1100px` (inclusive, `wheel.html`), while `ZodiannBreakpoint` treats 1100 as desktop. `ZodiannTable` does not read the breakpoint: the screen passes `ZodiannTableDensity.compact`, so this task decides the exact width.

**From ZOD-WHL-004 (2026-12-05):** `BodyMarkersLayer` already applies the compact body sizes from the table.

**From ZOD-WHL-006 (2026-12-07):** `29°℞` is about 43.5 units wide at the compact label size, while neighbouring label points are about 26.8 units apart at an 11° spread and 39.0 at 16°, so retrograde labels can overlap on phone and tablet. Check this when wiring the compact drawing.

**Implemented (2026-12-08, plan `docs/plans/ZOD-WHL-024-compact-wheel.md`).** Decisions: 16° on the compact wheel (design decision D6); the wheel is compact at 1100 px and narrower, desktop above, as the kit and the other wheel panels do (MASTER §6 lists 1100 as desktop). Known limit: two neighbouring two-digit retrograde labels near the top or bottom can overlap by about 2.5 px on a phone, as in the kit.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
