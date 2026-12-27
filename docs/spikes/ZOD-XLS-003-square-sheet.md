# ZOD-XLS-003: the Square sheet with the live Anchor input cell

The visible sheet of the Excel export. Code: `packages/shared_export_xlsx/lib/src/square/` (`square_layout.dart`, `square_sheet.dart`, `square_sheet_input.dart`, `square_sheet_text.dart`, `xlsx_export_exception.dart`) and `lib/src/ooxml/excel_dates.dart`; plan: `docs/plans/ZOD-XLS-003-square-sheet-live-anchor.md`.

## Layout (the contract for ZOD-XLS-004, 005, 006, 007 and 011)

Sheet `Square` (the name is a parameter; ZOD-XLS-016 translates it). `SquareLayout` is the only owner of positions.

| Rows | Content |
|---|---|
| 1 | `Mode: <mode>` |
| 2 | `Size: n × n` |
| 3 | `Anchor` label in A3, the live mirror `=Anchor` in C3 |
| 4 | date-and-time only: `Step (hours)` in A4, the named input `StepHours` in C4 |
| 5 | the hint line |
| 6 to 5+n | the grid, from column A; centre at row `6 + (n-1)/2`, column `(n-1)/2 + 1` |
| 7+n to 11+n | the legend: five entries, each a swatch in column A and its text in column B |
| 12+n | the angle rule |

Cell for step `k` (`k` = cell number minus 1): `SquareLayout.cellRef(size, k)`. The centre cell is the constant `Anchor` (defined name `Anchor`); every other cell is `=Anchor+Helper!$A$<k+2>` (numbers, dates) or `=Anchor+Helper!$A$<k+2>*StepHours/24` (date and time), with the exact value cached. Geometry (ring, angle, highlights) is the Helper's and belongs to the position, never to the value (TASKS.md §6.2, Option A).

## Owner decisions applied

* **D1.** The anchor cell carries a validation input message ("Change here") and the sheet one header hint line. No legacy cell comment.
* **D2.** Dates and date-and-time exports are refused when the generated grid reaches Excel serial 60 (the non-existent 29.2.1900): `anchor.floor() <= 60 && lastValue >= 60`, so an anchor on serial 60 itself is refused too. The anchor cell's validation floor is serial 61 (1900-03-01) to agree. Numbers mode is never checked. The bounds are the named constants of `ExcelDateLimits`; to relax them after the Excel and Google Sheets checks set `anchorFloorSerial` to `1` and `rejectGridCrossingPhantomDay` to `false` (the tests read the same constants for the validation, but the boundary tests state the current rule by value and will need to follow).
* **D3.** T-EX-2 and T-EX-3 stay unticked until ZOD-XLS-004 (colours, today mark). The value halves verified here are recorded in the task Notes.

## Findings

* **F8.** `anchorFloorSerial = 61` keeps every accepted grid clear of serial 60, where LibreOffice and Google Sheets show serials 1 to 59 one day early (F3).
* **F9. LibreOffice ignores the line break inside a number format.** The two-line date-and-time display is `d.m.yy &#10;hh:mm` on a wrapped cell: Excel is expected to break the line, LibreOffice shows one line (`27.12.26 06:00`) and, in a 10-character column, `###`. Fixes applied: a space before the break (without it LibreOffice ran the year into the time, `27.12.2606:00`) and a 15-character column in date-and-time mode (`31.12.26 23:00` fits). Whether Excel and Google Sheets show two lines is for the owner's checks.
* **F10.** LibreOffice's flat-ODF export writes the validation's `base-cell-address` as `Helper.E10` although the validation is attached to the Square cell; the condition and messages are right. A LibreOffice export quirk, not a file defect.

## Verification record

Code head `d1142a4f`. Host: `flutter test` in `packages/shared_export_xlsx` 231 passed, 3 skipped; `flutter analyze` clean; `dart format` 0 changed; root `dart test test/architecture` 449 passed; `packages/gann_core` `dart test` 210 passed. LibreOffice 26.8 (headless, sizes 9 and 61, three modes): corrupted caches recalculated equal the original on both sheets; an edited Anchor and StepHours over stale caches equal a freshly built file; a render shows no `###` (after F9); the flat-ODF read-back shows the validations and names. Independent review: no Critical or Important findings.

## Still pending, owner (Microsoft Excel and Google Sheets)

Write the probe from `packages/shared_export_xlsx`: `ZODIANN_XLSX_SQUARE_OUT=<absolute path>/square.xlsx [ZODIANN_XLSX_SQUARE_MODE=numbers|dates|datetime] [ZODIANN_XLSX_SQUARE_SIZE=9] [ZODIANN_XLSX_SQUARE_ANCHOR=<Excel value>] [ZODIANN_XLSX_SQUARE_STEP=4] .fvm/flutter_sdk/bin/flutter test test/square/write_square_file_test.dart`. Check dates, date-and-time and numbers files, in Excel and in Google Sheets.

1. The file opens with no repair prompt or warning; the Helper sheet is hidden.
2. Click the amber centre cell: the input message "Change here" appears. Type a new value (a date, a moment, a number): every cell and the header mirror in C3 move at once, with no `#NAME?`, `#VALUE!`, `#REF!` or `###`.
3. Dates: the grid shows `d.m.yy`; the cell to the left of the centre is the day before. Typing text, or a date before 1900-03-01, is rejected with the error message.
4. Date and time: each cell shows date and time, on two lines in Excel (record whether Google Sheets shows one or two). Change `Step (hours)` in C4: the cells follow; 0 or 25 is rejected.
5. Numbers: 3 4 5 / 2 1 6 / 9 8 7 around the centre for a 3 × 3 file; a negative or decimal anchor works.
6. Record whether the app recalculates on open (a changed cached value is replaced), and whether a conditional-format rule across sheets works in Google Sheets (F7, ZOD-XLS-004).
