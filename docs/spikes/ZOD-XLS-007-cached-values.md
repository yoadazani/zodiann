# ZOD-XLS-007: cached values, the recalculate-on-open flag and the workbook assembler

Code: `packages/shared_export_xlsx/lib/src/export/export_workbook.dart` (`buildExportWorkbook`). Tests: `test/export/` (`export_workbook_test.dart`, `cached_values_audit_test.dart`, `write_export_file_test.dart`) and the test support `test/support/{workbook_bytes,cache_audit}.dart`. Plan: `docs/plans/ZOD-XLS-007-cached-values-recalculate-on-open.md`.

## What exists

* The writer already stored every formula with its result (`XlsxFormula`, `XlsxTextFormula` and `XlsxBoolFormula` require `cached`) and `XlsxWorkbook` already wrote `<calcPr calcId="191029" fullCalcOnLoad="1"/>`. This task proves both for the whole workbook and adds the one function that builds it.
* `buildExportWorkbook(input, exportedAt:, ...)` returns the workbook: Square, Cell list, Details, then the hidden Helper; the Square's defined names (`Anchor`, and `StepHours` in date-and-time); `fullCalcOnLoad` always on (no parameter); sheet names, texts and `rightToLeft` passed through (`rightToLeft` reaches the Cell list and the Details only). It throws `ArgumentError` for any two equal sheet names, the Helper's included, compared without case (the per-sheet builders catch only some pairs). It closes the sheet-order criterion left open by ZOD-XLS-006.

## T-EX-5 is read at the export moment (owner decision, 2026-12-28)

* Cached-value preservation is relative to the export moment. Every ordinary formula keeps exact cached-value consistency: recalculating it gives the cache, with no tolerance.
* The Details sheet's `NOW()`-dependent cells (today's cell and today's position in the Square sheet) are an intentional volatile exception. Their cache is exact at the export moment (`exportedAt`) and they legitimately change when the workbook is opened on a later day or block (EX-13).
* The Square sheet's "today" mark is a conditional format, not a cell: it has no cache and also follows the clock.
* The audit therefore evaluates every formula with `now = exportedAt`. The three-app checks use the export moment as the reference: a later-day change in the today cells is not a cache-integrity failure.

## The audit (host)

`auditCaches(bytes, now:, overrides:)` unzips the bytes the writer produced, reads `xl/workbook.xml`, its relationships and every worksheet part (the hidden Helper included), recalculates every formula cell from its written text with the strict test evaluator (never from the cache) and returns each cell whose cache differs: no `<v>`, another cache type (`t="str"` text, `t="b"` Boolean, none for a number), or another value. Numbers use `==`; a Boolean cache must be `0` or `1`. Cases: all three modes at 3x3, 9x9 and 61x61 (date-and-time with step 6), plus dates 9x9 with the export before the anchor and after the last cell, and date-and-time after the last block (the "Not in this square" text cache). Every case returns no mismatch, so no builder needed a change. A count of formula cells per sheet keeps the audit from passing on an empty walk. A tampering test changes one cached number, text and Boolean in turn and the audit returns exactly that cell each time. With the Anchor overridden, the cells that differ are exactly the anchor-dependent ones; the Helper, the Cell list's ring, angle, direction, highlight and position columns and the static Details rows do not.
* **Naive preview:** reading only `<v>` (no formulas), the Square centre shows the anchor and cell `k` shows `anchor + k` (days) or `anchor + k*step/24`; the Cell list's Number column and the Details anchor, size, creation date and today's cell read correctly in all three modes.

## LibreOffice 26.8.4 (headless, the unpacked build, nothing installed)

Two private profiles, `OOXMLRecalcMode` 0 (always recalculate) and 1 (never). Command, one process at a time, every sheet (the hidden Helper too) to its own `<file>-<Sheet>.csv`:

```
soffice.exe --headless -env:UserInstallation=file:///<profile> \
  --convert-to 'csv:Text - txt - csv (StarCalc):44,34,76,1,,0,false,true,false,false,false,-1' \
  --outdir <dir> <file.xlsx>
```

Files written by `write_export_file_test.dart` with the device clock (`ZODIANN_XLSX_EXPORT_OUT`, `_MODE`, `_SIZE`, `_STEP`) and converted within a minute of writing, away from a day or block edge.

| Check | Result |
|---|---|
| numbers, dates and date-and-time (step 6) each at 3x3, 9x9 and 61x61: always-recalculate against never-recalculate, all four sheets | 36 of 36 CSVs identical: the caches equal what LibreOffice computes |
| Error values (`#NAME?`, `#REF!`, `#VALUE!`, `#DIV/0!`, `#N/A`, `#NUM!`, `Err:`) in any CSV | none |
| Details cells that read the clock, file cache against LibreOffice's value (dates: today's cell 2, position D10; date-and-time: 4, E9; numbers: the static "Numbers mode has no today") | equal |
| Control: one cached value of the Square changed in the file | never-recalculate shows the changed value (2 CSV lines differ); always-recalculate restores it (0 lines differ), so the two profiles do differ when a cache is wrong |

LibreOffice recalculates `NOW()` cells even under never-recalculate (ZOD-XLS-006 F4), which is why the two clock-dependent Details cells were also compared with the file's cache directly.

## Not verified

* **Excel and Google Sheets** (the owner's half of T-EX-5): open each probe file, expect no error or repair prompt, and expect no visible change after open on the export day. A viewer that does not calculate (file-manager or mail preview) should show the values. Google Sheets ignores the flag and always recalculates.
* A formula cell with no `<v>` cannot be built through the writer (the cell types require `cached`); the audit checks for it on the written bytes, but no test builds such a file.
