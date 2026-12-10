# ZOD-WHL-018 - Build the positions table

## Metadata

- **ID:** ZOD-WHL-018
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the 11-row table listing every body's glyph, name, sign, position, and motion state.

## Implementation Details

- Columns: Body (glyph + name), Sign (glyph + name), Position (`14°32′`, 500 weight), Motion (Direct in `text-2` / `℞ Retrograde` / `℞ Mean` for the node).
- The row corresponding to the body currently under the pointer is selected (`accent-soft` + start-edge accent bar) — ties the table to the readout (DESIGN_DECISIONS D8).
- On phone, the Motion column and sign names are dropped; ℞ moves next to the position value instead (responsive content reduction, not just visual scaling).
- Minute is floored per [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md), not rounded.

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` "Positions" panel (full 11-row table with Sun selected); `design-reference/zodiann/responsive/mobile/zodiac-wheel_mobile_*` for the phone column-drop variant; `design-reference/zodiann/MASTER.md` §7.3 "Positions table" and `DESIGN_DECISIONS.md` D8.

## Acceptance Criteria

- [x] All 11 rows render with correct data, matching the live positions. (Host: widget tests over the positions `computeWheelPositions` gives and over hand-built results for the motion; a failed body keeps its row. The agreement with the app's real port is checked where the screen's map reaches the table, ZOD-WHL-025.)
- [x] Row under the pointer is selected and updates live as the wheel rotates. (Host: the nearest body within 3°, the earlier body on a tie; it follows `setPointerLongitude`; a drag within one selection rebuilds nothing.)
- [x] Phone layout correctly drops Motion/sign-name columns and relocates ℞, matching the mobile screenshot. (Device, 2026-12-10: on the phone, in English and Hebrew, the table shows Body, Sign (glyph only) and Position with the ℞ after the value and no Motion column, as the designer's full-page mobile screenshot does; compared by eye, no pixel diff. At the tablet panel width the position cell was cut and was fixed by scaling it to fit, `5885619`. Earlier, on the host: the layout is built and tested, and its column edges, glyph boxes and rows are within 4 px of Chrome's measurement of the kit at 390 px.)

## Dependencies

- [ZOD-UI-010](../shared-ui-design-system/ZOD-UI-010-implement-the-table-component-header-rows-hover-selected.md) — Implement the table component (header, rows, hover, selected)
- [ZOD-WHL-009](../zodiac-wheel/ZOD-WHL-009-implement-the-fixed-pointer-and-under-the-pointer-readout.md) — Implement the fixed pointer and "under the pointer" readout
- [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md) — Implement retrograde detection and position formatting

## Specification References

- WH-15
- DESIGN_DECISIONS.md D8
- MASTER.md §7.3

## Notes

- **From ZOD-UI-010 (2026-11-23):** build it with `ZodiannTable` (`columns` of `ZodiannTableColumn`, one `ZodiannTableRow` per body with `selected` for the body under the pointer, `onTap` plus a localized `semanticLabel` to rotate the wheel, `ZodiannTableDensity.compact` below the kit's `max-width: 1100px`). The table needs a bounded width and does not clip: give its panel `clipBehavior: Clip.antiAlias`. The sheet's column ratios (183 / 152 / 104 / 149 / 302 flex) are in `table_sheet_test.dart`.
- **From ZOD-L10-007 (2026-11-14):** row names come from `ZodiannLocalizations.bodyName(Body)` and `signName(ZodiacSign)` (`ZodiannEntityNames`, `shared_ui`). Rows are keyed by the enum, never by the translated string.
- **From ZOD-EPH-005 (2026-11-30):** positions come from `ZodiacPosition.fromLongitude` and `degreeMinute` (check it in the Hebrew layout); the three motion labels map from `BodyMotion` (`motionOf`) and are localized here.
- **From ZOD-WHL-009 (2026-12-06):** `bodiesNearPointer` can return several bodies while the table selects one row: decide which. **Decided (ZOD-WHL-018):** the nearest to the pointer within 3°; on an exact tie the earlier body in `Body` order.
- **State (2026-12-06):** implemented and verified on the host (plan `docs/plans/ZOD-WHL-018-positions-table.md`, two plan-review rounds, one independent whole-branch review with no Critical or Important finding). Not mounted on a screen until ZOD-WHL-025, so no device check; criterion 3 stays open until then. **Owner decision:** the row tap (`onTap`, `semanticLabel`, focus and keyboard behaviour) is ZOD-WHL-019's, not this task's; the note above from ZOD-UI-010 is superseded on that point. Two deliberate differences from the kit: the sign is spoken on a phone where the kit's `display: none` removes it for everyone, and an unfit position with its ℞ scales down on a phone rather than being cut. **Closed 2026-12-10:** criterion 3 was ticked after the device check in ZOD-WHL-025 (PR #111, merged `cdc66ed`).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
