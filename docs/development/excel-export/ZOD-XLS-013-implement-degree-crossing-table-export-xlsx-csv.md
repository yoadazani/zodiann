# ZOD-XLS-013 - Implement degree-crossing table export (xlsx; the csv was removed)

## Metadata

- **ID:** ZOD-XLS-013
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 2
- **Priority:** Medium
- **Status:** Done: implemented as an Excel workbook (`.xlsx`), host and phone verified; Excel desktop and LibreOffice checked (set column widths, no `########`, Hebrew right to left); Google Sheets Android first rows viewed, web NOT RUN. The CSV half was removed by owner decision on 2026-12-30 (see Notes): its criteria are not claimed
- **Scope:** MVP

## Description

Export the wheel's degree-crossing results — all matching rows, not just the first 2,500 shown on screen — to xlsx. (The task asked for xlsx or CSV; the CSV was removed on 2026-12-30, see Notes.)

## Implementation Details

- Same columns as the on-screen table ([ZOD-WHL-021](../zodiac-wheel/ZOD-WHL-021-build-the-degree-crossings-results-table-list-and-moon-exclusion-rule.md)): local date/time, body, sign, degree, motion.
- Must run the full (uncapped) query against [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md), bypassing the 2,500-row UI display cap, since the export's whole purpose is to give the complete result set.
- Export button sits in the "Degree crossings" panel head (already visible in the wheel mockup).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` "Export" button in the Degree crossings panel head.

## Acceptance Criteria

- [x] Export contains every crossing in the filtered range, not capped at 2,500.
- [x] Columns match the on-screen table exactly.

## Dependencies

- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)
- [ZOD-XLS-001](../excel-export/ZOD-XLS-001-spike-ooxml-xlsx-generation-via-raw-archive-xml.md) — Spike: OOXML (xlsx) generation via raw archive + XML

## Specification References

- "Other formats" table (Degree table row)

## Notes

- **From ZOD-CRS-003 (2026-11-29):** a touch and a leap-second jump are ordinary `Crossing` rows. Round to the second for the export only; rounding a jump's moment to the nearest second shows the instant after the leap second. The node's rows are all retrograde, and the export shows them as mean ℞ (spec "Retrograde").
- **From ZOD-CRS-004 (2026-11-29):** ask `queryCrossings` for `allRows: true`; a range over 3,660 days is rejected.
- **Start condition (owner decision, 2026-11-29):** this task may start once ZOD-CRS-004 has its implementation, host tests and independent code review passed, even while its criteria 2 and 4 are open (met, `7a57df7`; `fe56900` changed the device test only). Its other dependencies still apply.
- **From ZOD-EPH-005 (2026-11-30):** take a row's sign and degree from `Crossing.degree`, not by splitting the longitude at the crossing moment, which can sit just below the degree and floor to the one before.
- **From ZOD-EPH-006 (2026-12-01):** the backup source now has the primary's leap-second steps from 1972, a 26 ms step at 1972-01-01, and small steps before it (up to 88 ms, at its delta T joins). A crossing search on the backup near the pre-1972 ones is untested. [Record](../../decisions/ZOD-EPH-006-backup-time-scale.md) section 3.
- **From ZOD-WHL-021 (2026-12-07):** the Export button goes in the `end` slot of `WheelCrossingsPanel`'s head.

- **From ZOD-XLS-013 (2026-12-29, implemented; plan `docs/plans/ZOD-XLS-013-degree-crossing-table-export.md`):**
  - **Formats and menu:** the panel head's Export button opens a menu with Excel (`.xlsx`) and CSV (`.csv`). It exports the filter applied at the tap, as a full query (`allRows: true`).
  - **Criterion 1:** the controller test hands 2,600 crossings through and all 2,600 reach the file. The panel's filter holds one degree, so no filter reaches 2,500 rows today (the busiest, the Moon at one degree of every sign over 3,650 days, is about 1,600); on the phone that filter's CSV and `.xlsx` hold every row the query found (1,603 crossings, 1,604 sheet rows with the header, read back from the written files).
  - **Criterion 2:** same five columns, same headers and same cell text as the table (date and time as one cell, `5°`, the motion word with `℞` for retrograde and the node), with one notation difference decided by the owner: the CSV writes the date and time as ISO `yyyy-mm-dd HH:mm`, because a spreadsheet reads `05/01/2026` as 5 January or 1 May by locale. The `.xlsx` keeps the on-screen text in text cells. The time is rounded to the minute as the table shows it (the ZOD-CRS-003 note asked for the second, which the table does not show).
  - **File name:** `gann-degree-crossings_<yyyyMMdd>_<yyyyMMdd>.<xlsx|csv>` from the filter's dates. **No Stop action:** the build cannot be stopped, so none is shown; the existing Preparing, Saved and Share toasts are reused.
  - **CSV:** UTF-8 with a byte-order mark (Excel reads Hebrew), comma separated, CRLF, RFC 4180 quoting. Excel in a locale whose list separator is `;` opens a comma CSV in one column: part of the owner's Excel check.
  - **Share copies:** the cleanup and the "Delete all data" wipe of the `share_plus` copies now match `gann-degree-crossings_` and `.csv` as well as the Square names; the protection of files a share still uses is unchanged.
  - **Device (Galaxy A51, the side-by-side test app only):** the busiest export took about 3.3 s (CSV) and 3.8 s (xlsx) from the tap to the saved file, query and file build included.
  - **Open (owner):** opening the `.xlsx` in Excel and Google Sheets, and the CSV in Excel; LibreOffice was not installed on this machine, so the file was checked structurally (one sheet, header and rows as text cells, no formula, no recalculate-on-open flag).

- **Owner decision, 2026-12-30: CSV removed.** The only export format of the product is the Excel workbook (`.xlsx`). The two CSV exports were removed (their menu items, code, localization strings and tests were deleted), and the standalone Cell list `.xlsx` that had been added the same day was not kept. For this task: the Export button's menu now has one item, "Export to Excel"; `CrossingExportFormat`, `WheelCrossingExportFormat`, `buildCrossingTableCsv`, `encodeCsv`, the ISO-date option of the table text and the "Export to CSV" string are deleted; the file name function and the isolate build take no format. The two acceptance criteria concern the content of the export and are met by the `.xlsx` (verified above and in the record `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`); nothing recorded above about the CSV (its notation, its byte-order mark, its device timing, the `########` date column in Excel) describes shipped behaviour any more. The cleanup of leftover export files still recognizes `.csv`, so a file an earlier build wrote is removed.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
