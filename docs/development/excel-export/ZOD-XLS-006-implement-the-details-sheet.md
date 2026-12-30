# ZOD-XLS-006 - Implement the "Details" sheet

## Metadata

- **ID:** ZOD-XLS-006
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Done: verified on the host, LibreOffice and Excel desktop (2026-12-30; the date-and-time Anchor row height fixed as D5); Google Sheets Android 9x9 viewed, web NOT RUN; Hebrew wording and sheet direction in ZOD-XLS-016
- **Scope:** MVP

## Description

Build the metadata sheet: mode, size, anchor, today's cell and position, spiral direction, angle-measurement explanation, and creation date.

## Implementation Details

- **Owner decision (2026-12-27): the anchor, the step, today's cell and its position in the Square are live formulas** (EX-10 and Appendix E: the details recalculate when the Anchor moves); the mode, the size, the spiral direction, how the angle is measured, the creation date and the disclaimer are static text or values written at export (the file cannot change mode or size). The EX-3 field list is the literal field list: mode, size, anchor date, the cell of today and its position in the first sheet, the spiral direction, how the angle is measured, the creation date.
- **Disclaimer (R-5).** The sheet also carries the fixed disclaimer, the same sentence as the About screen's "Not advice" notice (ZOD-ABT-005; ARB key `aboutNotAdviceText`): "Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell." R-5's mitigation says "a fixed disclaimer on the About page and in the export", and EX-3's field list has none, so this is an R-5 addition to that list. Localized through ZOD-XLS-016.

## Design Reference

No direct design reference in `design-reference/` — structure fully specified in EX-3 and Appendix E.

## Acceptance Criteria

- [x] All fields listed in EX-3 are present with correct values for the exported square. (Host: field, formula and cached-value tests for the three modes; LibreOffice: the Details CSV of a dates, a date-and-time, a numbers and a 61×61 file equals the cached values with and without recalculation; Excel desktop checked 2026-12-30 (automation), Google Sheets not tested.)
- [x] Sheet order is Square, Cell list, Details — exactly as Appendix E specifies. (Asserted on the real assembler, `buildExportWorkbook` (ZOD-XLS-007): Square, Cell list, Details, Helper hidden last.)
- [x] (English verified against `aboutNotAdviceText` in `app_en.arb`, static text; the export-language wiring is ZOD-XLS-016; Excel 16.0, 2026-12-30: the English and the Hebrew sentence read from the file equal the app strings and show in full as the last row; the Hebrew sentence starts with "Zodiann", so Excel draws its closing period at the wrong end, a cosmetic point recorded in the verification record) The Details sheet carries the same disclaimer sentence as the About screen's "Not advice" notice (R-5; not an EX-3 field), in the export's language (ZOD-XLS-016); it is static text, not a formula.

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) — the Helper sheet (the Cell list's Number column reads it)
- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — the Cell list (today's position is looked up in its Number and Position columns)

## Specification References

- EX-3
- Appendix E

## Notes

- **Gap filed by ZOD-ABT-005 (2026-12-24).** The disclaimer above was missing from this task, EX-3 and ZOD-XLS-017. ZOD-ABT-005's criterion 2 (the disclaimer is confirmed in the export) stays open until this task ships it.

- **Implemented 2026-12-27** (plan `docs/plans/ZOD-XLS-006-details-sheet.md`, record `docs/spikes/ZOD-XLS-006-details-sheet.md`). The three acceptance criteria are unchanged; the notes beside them say what was verified. The "colors follow the position, not the value" note that ZOD-XLS-003 left for this task is the Details "Reading note" row.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
