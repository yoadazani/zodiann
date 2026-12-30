# ZOD-XLS-005 - Implement the "Cell list" sheet

## Metadata

- **ID:** ZOD-XLS-005
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done: verified on the host, LibreOffice and Excel desktop (2026-12-30); Google Sheets Android 9x9 viewed, web NOT RUN
- **Scope:** MVP

## Description

Build the row-per-cell sheet with live formulas for square/root/ring/angle/direction/highlight, filtering, sorting, and RTL support.

## Implementation Details

- Columns: number, square (live `=n^2`), square root (live `=SQRT(n)`), ring, angle, direction, highlight, and the cell's position in the Square sheet (a cross-sheet reference, not a duplicated static value, per EX-14).
- Date modes add date and weekday columns; hour mode additionally adds a time column.
- Frozen header row, AutoFilter enabled, sortable.
- Sheet direction (RTL/LTR) is set by the export language (L-16), independent of the formulas themselves (which stay standard English syntax so they work in any Excel locale, per L-16).

## Design Reference

No visual design reference in `design-reference/` (this is a data sheet, not a screen mockup) — structure and content are fully specified textually in EX-2 and Appendix E.

## Acceptance Criteria

- [x] Square and root columns are live formulas, not cached static numbers (verified by changing the Anchor and confirming this sheet updates too). (Host: every formula recomputes to its cached value in all modes at sizes 3, 9 and 61, and a new Anchor, including negative ones, moves the Number, Square and Root columns and no geometry column. LibreOffice: the Anchor edited from 1 to 100 stays stale without recalculation and shows 100, 10000, 10 with it. Square and root exist in numbers mode only, as in SQ-17.)
- [x] Header row stays frozen while scrolling; filter/sort both function in Excel. (Host and LibreOffice: the frozen pane, the AutoFilter over the table, and sort-safe references are verified. Excel 16.0, 2026-12-30, driven through its API: frozen pane and AutoFilter present; sort by Ring descending leaves the Square unchanged and every row still points at its own Square cell; filter Highlight = Axis shows 16 rows. Google Sheets not tested.)
- [x] A Hebrew-language export has this sheet laid out right-to-left. (The builder's `rightToLeft` flag is verified in the XML and in LibreOffice, which renders the sheet right to left; the flag is passed from the export language by ZOD-XLS-016; Excel 16.0, 2026-12-30: the sheet is right to left and its rendered image reads right to left, in 6 Hebrew workbooks.)

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) — Implement the Gann spiral "Helper" sheet (hidden)

## Specification References

- EX-2
- EX-14
- L-16

## Notes

- **From ZOD-L10-007 (2026-11-14):** the Cell list direction column is a live formula pointing back to the cell (EX-14). `CompassDirection` and `ZodiannLocalizations.directionName` supply the localized labels the formula selects from, not stored values. Localized at export time (XLS-016).
- **From ZOD-SQR-020 Follow-up 2 (2026-12-13), resolved:** the square and the square root exist in numbers mode only; date modes carry date, day (and time) columns instead. The specification's EX-2 text is not edited.
- **Implementation (2026-12-27):** plan `docs/plans/ZOD-XLS-005-cell-list-sheet.md`, record `docs/spikes/ZOD-XLS-005-cell-list-sheet.md`. Direction is a compass name, a Center label or a "between the axes and the diagonals" label; the labels the formulas select from sit in a hidden label column, so formulas are identical in every language; the EX-16 function set gained `CHOOSE`, `WEEKDAY`, `ADDRESS`, `ROW`, `COLUMN`. The Time column rounds to the minute because LibreOffice truncates `hh:mm` of a bare time fraction (spike F1). The Square sheet does not need the same change: it was checked in LibreOffice and shows the exact minute (spike F2). A later sheet that extracts a time from a date-time value must round to the whole minute first (spike F2a).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
