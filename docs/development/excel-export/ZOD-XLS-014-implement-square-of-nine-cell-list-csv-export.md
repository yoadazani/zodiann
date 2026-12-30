# ZOD-XLS-014 - Implement Square of Nine "Cell list" CSV export (REMOVED)

## Metadata

- **ID:** ZOD-XLS-014
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Low
- **Status:** Removed by owner decision on 2026-12-30. The CSV export was implemented and tested, then taken out of the product; its code, menu item, strings and tests were deleted. Its acceptance criterion was **not met and is no longer applicable**: it is not ticked and no pass is claimed.
- **Scope:** MVP

## Description

Export the cell-list data alone (no formulas, no formatting) as a plain CSV, for users who just want the raw data.

## Implementation Details

- Same columns as [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md)'s Cell list sheet, flattened to static CSV values (CSV has no live formulas, so values are computed once at export time).

## Design Reference

No direct design reference applies — CSV is a secondary, data-only export alongside the full xlsx.

## Acceptance Criteria

- [ ] ~~CSV opens cleanly in a spreadsheet app with correct column headers and values matching the on-screen cell list for that square.~~ **Removed, not applicable (2026-12-30).** The feature does not exist any more. For the record, when it existed: its headers and values were right in Excel, but the Date column displayed `########` in the dates and date-and-time modes, because a CSV cannot carry a column width; that was never resolved, and the owner chose to remove the CSV rather than keep it. (Excel 16.0, 2026-12-30: headers equal the workbook's in English and Hebrew and 3,753 cells equal the workbook's Cell list, 0 mismatches; but the Date column displays `########` in 54 of 81 rows (dates) and 27 of 81 (date and time) at 9x9 until the column is widened. Not ticked: see `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`. Google Sheets not tested.)

## Dependencies

- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — Implement the "Cell list" sheet

## Specification References

- "Other formats" table (Square of Nine CSV row)

## Notes

- **Implementation (2026-12-29):** plan `docs/plans/ZOD-XLS-014-square-cell-list-csv-export.md`. The Square screen's Export action now opens a menu ("Export to Excel", "Export cell list (CSV)"); the file is `gann-square-of-nine_<mode>_<size>x<size>_cell-list.csv`, UTF-8 with a byte-order mark, CRLF, RFC 4180 quoting, built on an isolate from the same `SquareSheetInput` as the xlsx, so the date limits are exactly the xlsx's (an anchor before 1900 is refused with the same error toast). `buildCellListSheet` and the xlsx file are unchanged.
- **Reading of the criterion (no on-screen cell list exists):** "values matching the cell list" is checked against the xlsx Cell list sheet's own cached values (a parity test over the three modes at sizes 3, 9 and 61, anchors from 1900-03-01 on), because the app shows no cell list.
- **Differences from the Cell list sheet, all decided:** (1) A date is ISO text `yyyy-mm-dd` and a time `HH:mm`, so a spreadsheet cannot read `05.01.2026` as May 1 or January 5 by its locale (the rule of the crossings CSV). (2) The weekday is the true calendar weekday. Excel's 1900 leap-year bug makes the sheet's weekday one day off before 1900-03-01 (serial 1, 1900-01-01, shows Sunday; it was a Monday), so for a grid that ends before serial 60 the two files differ on that column. (3) Headers and labels are English, as the sheet's, until ZOD-XLS-016 translates both through the one `CellListText`.
- **Position column:** kept, as the task says "same columns". It is the cell's address in the Square sheet of the xlsx export (`SquareLayout.cellRef`), the same text as in the sheet; the CSV contains no Square sheet, so it is not a position in this file.
- **Verification (see PROGRESS):** host tests and lint; the largest square (61 by 61) in each mode on a physical phone, through the real isolate build and delivery (3,721 data lines each, whole export 221 to 487 ms); the three CSVs written on the host were also read by a strict independent CSV parser. LibreOffice was not available on this machine for the check the plan lists. **Open (owner):** opening the file in Excel and Google Sheets (including Excel in a locale whose list separator is `;`, which opens a comma CSV in one column), so the criterion stays unticked.
- **Found on the way:** the on-device test `export_status_test.dart` had overridden `exportDeliveryProvider` a second time since ZOD-XLS-011 bound it in the app's own overrides, and failed on the phone; it now fakes `fileExportDeliveryProvider`. Its assertions are unchanged.

- **Owner decision, 2026-12-30: task removed.** The only export format of the product is the Excel workbook (`.xlsx`). The two CSV exports were removed (their menu items, code, localization strings and tests were deleted), and the standalone Cell list `.xlsx` that had been added the same day was not kept. The Square screen's Export menu now lists "Export to Excel" first, followed by the image items of ZOD-XLS-015 (PNG, PDF); it has no cell-list item. The full workbook keeps its own Cell list sheet (ZOD-XLS-005), which is not affected. Everything in the notes above describes the work as it was before the removal and is kept as history.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
