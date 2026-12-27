# ZOD-XLS-003 "Square" sheet with the live Anchor input cell: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the visible `Square` worksheet of the Excel export: the grid in the app's layout, the centre cell as the validated, named `Anchor` input, every other cell a live formula over the Anchor and the Helper's `k` (plus a named `StepHours` cell in date-and-time mode), a header (mode, size, live anchor) and a legend, all with exact cached values.

**Architecture:** In `packages/shared_export_xlsx`: `buildSquareSheet(SquareSheetInput)` returns the sheet and the defined names it needs; `SquareSheetInput.fromConfig` turns a `SquareConfig` (and the device time zone) into the Excel anchor and step; a small `excel_dates.dart` converts between calendar values and Excel serials (the 1900 system); the writer gains row heights and a general data validation with an input message; the fixed style sheet gains the cell formats the sheet needs; a dedicated `XlsxExportException` reports an anchor or configuration the file cannot hold. Highlight fills, the centre border and the "today" mark are ZOD-XLS-004; the Helper (ZOD-XLS-002) is not changed. Tests evaluate the written formulas with the existing strict test evaluator (extended for sheet-qualified references) and compare every cell with `gann_core`.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-1, EX-8 to EX-16, "The formulas" table, "Limits that will remain in the file", Appendix E, T-EX-1, 2, 3, 6; SQ-8 (spiral orientation); L-15, L-16. Task file: `docs/development/excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md` (with the numeric-anchor decision in its Notes: geometry belongs to the position). Skeleton and findings: `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`, `docs/spikes/ZOD-XLS-002-helper-sheet.md`. Design reference: `design-reference/zodiann/screens/02-square-of-nine_*` and `MASTER.md` section 2.2 (light-theme colours). Date limits: `docs/decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md` (Q3, Q4).

## Global Constraints

- **Numeric-anchor decision (resolved): geometry belongs to the spiral position.** No value-based geometry formula anywhere; the Helper is unchanged. Changing the anchor changes values only.
- EX-16: the Square formulas use only `+ * /`, names and references, exactly `Anchor+<Helper k>` and `Anchor+<Helper k>*StepHours/24`; no function is called.
- EX-15: every formula cell carries `<f>` and an exactly correct cached `<v>` (LibreOffice does not recalculate on open, spike F1). The cache is the value the formula gives: the same IEEE operations in the same order (`anchor + (k * step) / 24`).
- EX-8 and EX-10: one input only (the centre cell, defined name `Anchor`); everything else follows it with no macro. `StepHours` (date-and-time mode only) is the single second parameter (EX-12).
- **Date limits:** the only export limit in the spec is "an anchor date before the year 1900 is not supported in Excel"; Square anchors are not limited to the ephemeris range 1900 to 2100 (FND-011, Q3). The file's own technical ceiling is Excel's last day, 9999-12-31 (serial 2958465).
- Build only through the package writer; `lib/` stays pure Dart (`archive_import_test`); no URL literal outside `namespaces.dart` (`no_runtime_loading_test`). Colours are literals copied from `MASTER.md` section 2.2 (light theme), as in `styles.dart`; the package never imports `shared_ui`.
- Defined names and formulas stay English and locale-independent (L-16, ZOD-XLS-016). Visible texts are English defaults passed through `SquareSheetText`, so ZOD-XLS-016 can supply translations without changing the builder.
- Dependencies: none added. `dart test test/architecture` stays green.
- Run the pinned SDK by path (`.fvm/flutter_sdk/bin/...`; the `fvm` launcher swallows exit codes), one test process at a time (low memory). Public repo: no device identifiers in any document. No approval history in the plan or PROGRESS. Stage files explicitly (two untracked preview files in `apps/astro_mobile/tool` must stay out of every commit).
- Acceptance criteria in the task file are not changed. The host proves the value half of T-EX-1 to T-EX-3 and T-EX-6 with the evaluator and, for recalculation, in LibreOffice (Task 7); **the colour half of T-EX-2 and the today-mark half of T-EX-3 need the conditional formats of ZOD-XLS-004 and are verified there** (its T-EX-4 and today criteria); T-EX-2 and T-EX-3 stay unticked until then (D3). Excel and Google Sheets stay pending the owner.

## Decisions on the three open points (decided)

- **D1: the "Change here" note (decided).** EX-8 and the task file say "a cell note". Decided: the data validation's **input message** plus **one visible hint line in the header** (row 5), no legacy comment. A comment needs three more parts (comments, a VML drawing with a hand-written shape, a legacy-drawing relationship) and a wrong shape makes Excel repair the file, which the host cannot check. The input message appears only while the cell is selected, hence the hint line. Alternatives: (a) the input message alone; (b) a real comment later (writer work, no layout change).
- **D2: grids that cross Excel's non-existent 29.2.1900 (decided; the bounds live in one place, `lib/src/ooxml/excel_dates.dart`, as named constants that the validation, the exporter checks and the tests all read, so they can be relaxed together after the three-app check).** Cells are `Anchor + k`; any grid that reaches serial 60 shows every later date one day late in Excel, and serials 1 to 59 display a day earlier in LibreOffice and Google Sheets (spike F3). Decided: **reject at export**, in dates and date-and-time modes only (numbers mode is never checked), when `floor(a) < 60 && last >= 60`, where `a` is the exported anchor serial and `last` is the last cell's value (`a + (size*size - 1)` in dates mode, `a + ((size*size - 1) * step) / 24` in date-and-time mode); `XlsxExportException`, problem `crossesFebruary1900`, ZOD-XLS-017 words the message. A grid entirely below serial 60 is accepted (size 3, serials 1 to 51). Consequences you should know: for the default 9x9 square every anchor from 1900-01-01 to 1900-02-28 is rejected, in practice moving the usable floor to 1900-03-01; the anchor cell's own validation follows (lower bound 61, 1900-03-01, in dates and date-and-time modes), so a user typing an earlier date into the file cannot silently get a day-late grid; the spec's floor (1900-01-01) stays in the code constants and both bounds are relaxed together only after your three-app check. Alternatives: (b) raise the floor to 1900-03-01 outright; (c) allow it and record a known limit (silent off-by-one).
- **D3: ticking T-EX-2 and T-EX-3 (decided, modified).** T-EX-2 and T-EX-3 stay **unticked** until ZOD-XLS-004 completes the colour half (T-EX-2) and the today-mark half (T-EX-3). The task file Notes record separately what the host has verified (the value halves: the formulas follow the anchor and `StepHours`, in the evaluator and in LibreOffice) without marking the full criteria complete. T-EX-1 and T-EX-6 are ticked on the host and LibreOffice evidence once verified; Excel and Google Sheets stay pending the owner.

## Review Focus

- **Excel serials and the 1900 rule** (owner decision Q4): 1900-01-01 = serial 1; dates before 1900-03-01 count from 1899-12-31, later ones from 1899-12-30; serial 60 is never produced for an anchor; with D2 no grid may reach it. Cached dates must agree with `gann_core`'s `cellDate` for every cell (T-EX-1), including an anchor after 2100.
- **Floating-point equality of the date-and-time cache** with what a spreadsheet computes (`k*step/24`, then add).
- **The orientation of the grid**: cell `k` goes to `(row, column) = (centreRow + y, centreCol + x)` with `x, y` from `spiralCell(k + 1)`. Because the library check alone cannot catch a consistently flipped axis, a hand-written 3x3 expectation from SQ-8 is part of the test.
- **Data validation XML** (type, operator, bounds, order of attributes and children) for numbers, dates and date-and-time, and Excel's length limits (title 32, message 255, prompt title 32, prompt 255).
- **The two-line date-and-time cell** (Decision 2): a numeric cell cannot wrap, so the line break lives in the number format; verify it renders in LibreOffice and that no cell shows `###`.
- **Boundaries with ZOD-XLS-004, 007, 016 and 017**: no fills or conditional formats here; the cached-value rule is met here, ZOD-XLS-007's remaining job is the cross-sheet audit; texts are parameters; the user-facing messages for `XlsxExportException` belong to XLS-010 and 017.

## Decisions made in this plan (flag to the owner)

1. **The "Change here" note: see D1.**
2. **Date-and-time cells show two lines through a line break inside the number format** (`d.m.yy` newline `hh:mm`, wrap text on, taller rows), because EX-1 asks for two lines and EX-9 requires a live numeric cell (a `TEXT()` formula would depend on the locale). If LibreOffice does not render it, the fallback is one line `d.m.yy hh:mm` in wider columns, recorded in the spike document.
3. **The legend has five entries (Axes, Diagonals, Eighths, Center, Today) and the angle rule; there is no "Selected" entry**, because a file has no selection (the app's ZOD-SQR-018 legend has six). Texts are the app's English strings (`app_en.arb`, `squareLegend*`): "Axes" `+` "0°, 90°, 180°, 270°"; "Diagonals" `×` "45°, 135°, 225°, 315°"; "Eighths" "other multiples of 22.5°"; "Center"; "Today"; and "Angle = 45° × i ÷ k, where k is the ring and i counts steps clockwise from the axis of cell 2, west of the center." They are `SquareSheetText` defaults and asserted by test. The legend swatches are static fills (the `+` and `×` marks are written in the swatch cells, NFR-X4); the grid's own fills are ZOD-XLS-004. The angle rule stays correct under the position-based decision.
4. **The Excel anchor is derived at export time:** numbers mode: `1` (the app hides the anchor in numbers mode, D15; the example in T-EX-2 starts at 1; `config.anchor` is ignored); dates mode: `anchor.wallClock` (the anchor's own calendar date, as `cellDate` does); date-and-time mode: `localWallClock(anchor.instant, zone)` (the anchor's wall clock in the device's current zone, as the app shows it; the file has no time zone and does not model a daylight-saving jump, a limit the spec keeps). `StepHours` starts at the square's own step (`SquareConfig.stepHours`), not a literal 4.
5. **Only the default spiral orientation is supported** (start left, clockwise; SQ-8): another `spiralStart` or `spiralRotation` throws `XlsxExportException` (`unsupportedOrientation`); `gann_core` has no other orientation yet (ZOD-EXT-010) and the Helper's geometry is fixed.
6. **Validation bounds:** numbers: decimal within +-1E+15; dates mode: `type="date"` between serial 61 (1900-03-01, following D2; relaxed to 1 with it) and 2958465 (9999-12-31); date-and-time: `type="decimal"` between 61 and `2958465.99999999` (above 23:59:59, which is 0.99998842, so every time on the last day is accepted); `StepHours`: whole number 1 to 24 (SET-004). A date typed with a time in dates mode is accepted by Excel's date validation; the formulas still work. Typing an anchor so late that its grid passes 9999-12-31 is not stopped by the validation; those cells show `###` (a limit for the spike record; the exporter itself refuses such an anchor, Decision 7).
7. **Export exceptions:** `XlsxExportException(problem, message)` with problems `anchorBefore1900`, `rangeBeyondExcelMax` (the last cell's value is 2958466 or more), `crossesFebruary1900` (the exact condition is in D2), `stepHoursOutOfRange` (above 24; `SquareConfig` only requires 1 or more), `unsupportedOrientation`. XLS-010 and 017 map them to the user's message.
8. **Layout (rows 1 to 5 header, grid from row 6), every grid column 10 characters wide:** `A1` mode text, `A2` size text, `A3` "Anchor" with its live mirror in `C3` (`=Anchor`, in the mode's format; two lines and a taller row in date-and-time mode), `A4` "Step (hours)" with the named `StepHours` input in `C4` (date-and-time mode only), `A5` the hint line (D1); labels overflow into the empty `B`; the grid below, `size` rows by `size` columns starting at column A; the legend two rows below the grid. `buildSquareSheet` takes the sheet name as a parameter (default `Square`) and quotes it in defined names when needed (ZOD-XLS-016 supplies the translated name).

## Layout contract (what Task 5 builds; ZOD-XLS-004, 005, 006 consume)

`SquareLayout` (pure functions of `size`): `headerRows = 5`, `gridFirstRow = 6`, the centre at 1-based grid index `(size - 1) ~/ 2 + 1` in both directions, `cellRef(k)` (the A1 reference of step `k`), `anchorRef` (`$<col>$<row>` of the centre), `anchorMirrorRef` (`$C$3`), `stepHoursRef` (`$C$4`), `gridRange` (`A6:<last>`), `legendFirstRow = gridFirstRow + size + 1`. ZOD-XLS-004 colours `gridRange` by the Helper flags and marks the centre and today; ZOD-XLS-005 and 006 point at `cellRef(k)` for "the position of the cell in the first sheet".

| Item | Content |
|---|---|
| Centre cell (`k = 0`) | the input constant (`XlsxNumber`), defined name `Anchor`, the input style of the mode, validation with the input message |
| Other cell `k` (numbers, dates) | `XlsxFormula('Anchor+Helper!$A$<k+2>', cached: anchor + k)` |
| Other cell `k` (date-and-time) | `XlsxFormula('Anchor+Helper!$A$<k+2>*StepHours/24', cached: anchor + (k * step) / 24)` |
| `C3` | `XlsxFormula('Anchor', cached: anchor)` in the mode's header format |
| `C4` (date-and-time) | `XlsxNumber(step)`, defined name `StepHours`, whole-number validation 1 to 24 |

The Helper reference is built with `HelperLayout.ref(HelperColumn.k, k, absolute: true)`; it is never typed twice.

## File structure

| File | Responsibility |
|---|---|
| `lib/src/ooxml/sheet.dart` | add `setRowHeight`; add `addValidation` (decimal, whole, date) with an input message; keep `addDecimalValidation` as a wrapper |
| `lib/src/ooxml/styles.dart` | append the cell formats (indexes after the existing three), new number formats |
| `lib/src/ooxml/excel_dates.dart` | Excel serial from a calendar date or wall clock, and back; the 1900 rule |
| `lib/src/square/xlsx_export_exception.dart` | `XlsxExportException`, `XlsxExportProblem` |
| `lib/src/square/square_layout.dart` | `SquareLayout` |
| `lib/src/square/square_sheet_text.dart` | `SquareSheetText`: the visible English texts, overridable |
| `lib/src/square/square_sheet_input.dart` | `SquareSheetInput` and `fromConfig` |
| `lib/src/square/square_sheet.dart` | `buildSquareSheet`, `SquareSheet` (sheet and defined names) |
| `lib/shared_export_xlsx.dart` | export the new public types |
| `test/support/formula_eval.dart` | extend: sheet-qualified references (`Helper!A5`, quoted names) |
| `test/ooxml/validation_test.dart`, `row_height_test.dart`, `excel_dates_test.dart`, extended `styles_test.dart` | writer and date tests |
| `test/square/*_test.dart` | layout, input, sheet, whole-sheet evaluation (T-EX-1/2/3/6) |
| `test/square/write_square_file_test.dart` | writes the probe workbook only when `ZODIANN_XLSX_SQUARE_OUT` is set (Task 7) |
| `docs/spikes/ZOD-XLS-003-square-sheet.md` | layout, findings, verification record, the owner's Excel and Google Sheets checklist |

## Procedure for every task (the Tasks below name only what differs)

1. Write the test file(s) first. **Run:** `cd packages/shared_export_xlsx; ../../.fvm/flutter_sdk/bin/flutter test test/<path>`. **Expected (red):** a compile error such as `isn't defined` or `Target of URI doesn't exist` for a new symbol or file (the reason is stated per task); never a pass.
2. Implement the minimum; run the same command (green), then the whole package suite (`flutter test`), `flutter analyze`, `dart format --set-exit-if-changed .`.
3. Stage only that task's files by name (never `git add -A`; two untracked preview files must stay out) and commit `feat(ZOD-XLS-003): <what>` (or `test(...)`/`docs(...)`) with the project trailer.

## Tasks

### Task 1: Writer: row heights and a general validation

Red reason: `The method 'setRowHeight' isn't defined`, `The method 'addValidation' isn't defined`.

- [ ] `test/ooxml/row_height_test.dart`: `setRowHeight(3, 30)` writes `<row r="3" ht="30" customHeight="1">`; a row with a height and no cell is still written; a non-positive or NaN height or a row below 1 throws.
- [ ] `test/ooxml/validation_test.dart`: `addValidation` writes `type="decimal|whole|date"`, `operator="between"`, `allowBlank="1"`, `showInputMessage="1"` with `promptTitle`/`prompt` when given, `showErrorMessage="1"`, `errorTitle`, `error`, `sqref`, then `formula1` and `formula2`; the result parses as XML (`xml`) and `dataValidations count` is right; title and message limits (32, 255, prompt title 32, prompt 255) throw; `addDecimalValidation` output is byte-identical to before (the spike test stays green).
- [ ] Implement in `sheet.dart`.

### Task 2: Styles

Red reason: the new `XlsxStyle` constants are not defined.

- [ ] Extend `styles_test.dart`: `xlsxCellXfCount` matches the written `cellXfs count`; every new index is below it; the three existing indexes keep their meaning; the two-line format code carries `&#10;`; each `numFmt` id is unique.
- [ ] Append to `styles.dart` (indexes 0 to 2 unchanged): `gridCell` (centred, thin grey border, General), `gridDate` (`d.m.yy`), `gridDateTime` (`d.m.yy` newline `hh:mm`, wrap text), `inputNumber`, `inputDate`, `inputDateTime` (bold, amber medium border, centred, the mode's format, the date-and-time one two lines), `stepInput` (bold, thin border, `0`), `headerLabel` (bold), `headerNumber`, `headerDate`, `headerDateTime` (two lines), `swatchAxis`, `swatchDiagonal`, `swatchEighth` (fills `#DCE8FF`, `#FBEFC2`, `#ECEDF0`), `swatchCenter` (amber border), `swatchToday` (turquoise `#0E9F8E` border). Colours are literals from `MASTER.md` 2.2.

### Task 3: Excel dates

Red reason: `Target of URI doesn't exist: .../excel_dates.dart`.

- [ ] `test/ooxml/excel_dates_test.dart`: `excelSerialOfDate(DateTime.utc(1900,1,1)) == 1`, `1900-02-28 == 59`, `1900-03-01 == 61` (60 never produced), `2026-12-27 == 46383`, `2100-12-31 == 73415`, `9999-12-31 == 2958465`; `excelSerialOfWallClock(9999-12-31 23:59:59)` is at most `2958465.99999999` (the validation bound) and below 2958466; `excelSerialOfWallClock` adds the time-of-day fraction (`12:00` is `.5`; `18:30` within `1e-12` of `18.5/24`, the production fraction being whole milliseconds over `86400000`); a date before 1900-01-01 throws `ArgumentError`; round trip `excelDateOfSerial(serial)` for every day from 1900-01-01 (skipping 60) to 2100-12-31 and for 9999-12-31; serial 0, 60, a negative serial and one above 2958465 throw.
- [ ] Implement `excel_dates.dart` in whole-day integer arithmetic (the fraction only for the clock).

### Task 4: Extend the test evaluator

Red reason: `StateError`/`FormatException` on `Helper!$A$5` in the new cases.

- [ ] Evidence first: the evaluator already resolves bare names (so `Anchor` and `StepHours`) through the lookup and already drops `$`. The missing pieces are only the `Sheet!` prefix and quoted sheet names: add cases `Helper!$A$5` reaching the lookup as `Helper!A5`, `Square!$C$3` likewise, `'My Sheet'!A1` as `My Sheet!A1`; an unknown name still throws `StateError`.
- [ ] Extend the tokenizer for `!` and quotes; the Helper tests stay green.

### Task 5: The Square sheet

Red reason: `Target of URI doesn't exist` for the three new `square/` files.

- [ ] `test/square/square_layout_test.dart`: for sizes 3, 9, 61 the centre, `cellRef(0)`, `anchorRef`, `gridRange`, `legendFirstRow` match the contract; `cellRef(k)` equals `(centreRow + y, centreCol + x)` of `spiralCell(k + 1)` and `spiralNumberAt(x, y) == k + 1` for every `k` at sizes 3, 9, 43, 61. **Plus a literal 3x3 expectation from SQ-8 written by hand** (cell numbers `3 4 5 / 2 1 6 / 9 8 7`, so `k` = number minus 1), checked once against `spiralCell` while writing the test.
- [ ] `test/square/square_sheet_test.dart` (written XML read back as in the Helper tests): per mode, size 9: the centre cell is a constant `XlsxNumber` carrying the anchor; every other cell is a formula with exactly the planned text and `HelperLayout`'s reference for its `k`; the cache equals the evaluated value (bit for bit in date-and-time); `Anchor` is defined as the centre cell and `StepHours` only in date-and-time mode; `C3` is `Anchor` with the mode's format and the right cache; validation per mode (type, bounds from Decision 6, the input message "Change here", an error message, `StepHours` whole 1 to 24); the hint line in `A5`; the legend texts and marks from Decision 3 (asserted literally) and the swatch styles; row heights (date-and-time grid rows and row 3 taller, other modes not); **structural geometry checks:** no Helper formula contains `Anchor` or `StepHours`, every Square formula matches `^Anchor\+Helper!\$A\$\d+$` (or the `*StepHours/24` form), `functionNames` of every Square formula is empty and none contains `^`; this builder adds no conditional formatting; the sheet name parameter is quoted in the defined name when it has a space.
- [ ] Implement `square_layout.dart`, `square_sheet_text.dart`, `xlsx_export_exception.dart` (just the type here), `square_sheet.dart` (input as primitives: mode, size, anchor, step, text).

### Task 6: From the app's configuration

Red reason: `The getter 'fromConfig' isn't defined` / `XlsxExportException` problems missing.

- [ ] `test/square/square_sheet_input_test.dart`: `fromConfig` for numbers (anchor 1, ignoring `config.anchor`), dates (the anchor's `wallClock` date as a serial), date-and-time (`localWallClock` in the given `LocalTimeZone` as serial plus fraction; step from the config); **one test with an anchor whose offset differs from the device zone shows the two modes differ as in `cell_values.dart`**; `XlsxExportException` for: an anchor before 1900-01-01 (`anchorBefore1900`); a last cell past 9999-12-31 (`rangeBeyondExcelMax`); a grid that reaches serial 60 (`crossesFebruary1900`), with these boundary cases: size 9 dates, serial 59 (1900-02-28) rejected and serial 61 (1900-03-01) accepted, and 1900-02-20 (serial 51) rejected; size 3 dates, serial 51 (1900-02-20, last cell 59) accepted and serial 52 (last cell 60) rejected; size 9 date-and-time with step 4, anchor serial 59.5 rejected and 61.0 accepted; numbers mode is never rejected for this reason; `stepHours` 30 (`stepHoursOutOfRange`); another `spiralStart` or `spiralRotation` (`unsupportedOrientation`). **An anchor of 2101-06-01 is accepted** and every cell equals `cellDate`.
- [ ] `test/square/square_behaviour_test.dart` (the host form of T-EX-1, 2, 3, 6):
  - **T-EX-1:** dates, sizes 9 and 61: evaluate every cell with `Anchor` = the exported serial, convert each result with `excelDateOfSerial`, require equality with `cellDate(anchor, k + 1)` (what the app shows); then set `Anchor` to another date and require the same for the new anchor.
  - **T-EX-2 (value half):** numbers, `Anchor` 1 then 100 (and 0, -5, 2.5): every cell is `Anchor + k`; the geometry assertions are the structural ones of Task 5 (the Helper cannot depend on the anchor). The colour half is ZOD-XLS-004.
  - **T-EX-3 (value half):** date-and-time, a fixed-offset zone, `StepHours` 4 then 6: every cell follows (`Anchor + k*6/24`) and matches `cellMoment` plus `localWallClock`. The today-mark half is ZOD-XLS-004.
  - **T-EX-6:** the validation of each mode is one that rejects text (`date` or `decimal`, never `any`), checked on the XML; the in-Excel typing check stays in the owner's list.
  - **No daylight-saving claim:** a test with a daylight-saving zone asserts only that the file equals the linear model (anchor plus steps), documenting the spec's limit.
- [ ] Implement `square_sheet_input.dart` and the exception's problems; whole package suite, analyzer and formatter.

### Task 7: Probe file, LibreOffice check, records

- [ ] `write_square_file_test.dart` writes a workbook (`Square` first, hidden `Helper` second) per mode and size when `ZODIANN_XLSX_SQUARE_OUT` (and `..._MODE`, `..._SIZE`) are set; a second build is byte-identical.
- [ ] LibreOffice (the unpacked build from ZOD-XLS-001 if still present, otherwise re-unpack the official MSI into the scratchpad; nothing installed; a private profile with "always recalculate"): (a) corrupt every cached Square value in a copy, recalculate, require the CSV of `Square` to equal the CSV of the uncorrupted file; (b) **change the anchor cell in a copy** (numbers 1 to 100; dates to another date) and `StepHours` 4 to 6, leave every cache stale, recalculate, and require every cell to follow (T-EX-1 to T-EX-3, value halves, on a real spreadsheet engine); (c) render each mode to an image and look at it (layout, the two-line cells, the legend, the hint, **no `###` and no `1E+..` in the default sizes**); (d) read back the `fods` export of the probe and confirm the validation type, bounds, input message and error text (T-EX-6 evidence beyond the XML). Record the results; if the two-line format fails to render, apply the fallback of Decision 2 and say so.
- [ ] `docs/spikes/ZOD-XLS-003-square-sheet.md`: the layout, the deviations from the letter of the task text (the input message and hint line for the note; five legend entries; the export limits and the February 1900 rejection), the Excel and Google Sheets checklist for the owner (opens without a repair prompt; the input message appears on selecting the centre cell; text in the anchor cell is rejected; changing the anchor and `StepHours` updates every cell; Google Sheets keeps the validation, the defined names and the two-line cells; the 1900 boundary agrees with the app), and the verification record.
- [ ] Documentation after verification only: task file status and Notes (the host-verified halves of T-EX-2 and T-EX-3 recorded separately, those two criteria left unticked, D3), `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification with commands and head commit).

## Execution method

Sequential and native (`executing-plans`), one session. No subagent split: Tasks 1 to 6 share the writer, the styles and the sheet. After implementation: one independent whole-branch code review by a fresh reviewer (separate from the plan review), then verification.

## Verification (Task 7 and before completion)

From `packages/shared_export_xlsx`: `../../.fvm/flutter_sdk/bin/flutter test`, `../../.fvm/flutter_sdk/bin/flutter analyze`, `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`. From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture`. From `packages/gann_core` (must stay unchanged): `../../.fvm/flutter_sdk/bin/dart test`. One process at a time.

## Risks and open items

- **Excel and Google Sheets cannot be run here.** The checks the host cannot make: no repair prompt, the validation rejecting text and showing the input message, and Google Sheets keeping the defined names and the two-line format. The owner's checklist covers them. An input message shows only while the cell is selected, a comment would show a marker (D1).
- **Number formats with a line break** are the least portable piece (Decision 2); the LibreOffice render decides whether the fallback is needed.
- **Date-and-time across a daylight-saving change:** the file models plain addition (a spec limit); the app shows a one-hour jump. Not a defect, documented in the spike record and left to ZOD-XLS-017 for the user-facing note.
- **February 1900 (D2):** rejected at export under the recommended default; relaxing it is a one-line bound change after the owner's three-app check.
- **Cached-value cross-checks (ZOD-XLS-007):** this task meets the rule for the Square; XLS-007 audits every sheet together.
- **Boundaries:** fills, the centre border beyond the input style, and "today" are ZOD-XLS-004; the translated texts, sheet name and the messages for `XlsxExportException` are ZOD-XLS-016, 010 and 017; the explanatory note that colours follow the position, not the number, belongs to the Details sheet (ZOD-XLS-006) or a later legend task, and is not added here.

## Plan review

### Round 1 (comprehensive): needs user decision; 1 Critical, 6 Important, 7 Minor, 3 needs user decision

- **C1 (the 2100 export ceiling was invented; FND-011 says Square anchors are not limited to 1900 to 2100):** applied. Only anchors before 1900-01-01 and a last cell past 9999-12-31 are rejected; validation bounds and Task 6 follow; a dedicated `XlsxExportException`.
- **I1 (a grid that crosses the non-existent 29.2.1900 is silently wrong in Excel):** applied as the recommended default of D2 (reject at export), with the consequence stated; a test with an anchor of 1900-02-20.
- **I2 (the "geometry unchanged" test was vacuous; the colour and today halves have no evidence here):** applied. Replaced by structural assertions (no `Anchor` in the Helper, the exact Square formula shape, no functions, no `^`); the colour and today halves are stated as ZOD-XLS-004's (D3).
- **I3 (date-and-time validation rejected part of its own range):** applied (decimal bound with the last second of the last day).
- **I4 (no run lines, expected red reasons or commit steps):** applied (the procedure section and a red reason per task).
- **I5 (legend texts unspecified; the orientation test was self-referential):** applied (the six app strings as defaults, asserted literally; a hand-written 3x3 expectation from SQ-8).
- **I6 (`stepHours` above 24):** applied (`stepHoursOutOfRange`).
- **M1 (header columns could show `###`):** applied (column width 10, the header value in `C`, the two-line header mirror, the render looks for `###`). **M2** (tolerance for the clock fraction), **M3** (no assertion about conditional formatting beyond "this builder adds none"), **M4** (the input-message claim reworded), **M5** (the `fods` read-back), **M6** (wall clock versus local wall clock documented and tested), **M7** (the evaluator extension narrowed to the sheet prefix and quoted names): applied.
- **D1 ("Change here" as an input message), D2 (the February 1900 behaviour), D3 (ticking T-EX-2 and T-EX-3):** open for the owner; the plan carries the recommended default of each, labelled.

### Round 2 (focused on the revision): approve after corrections; 0 Critical, 2 Important, 3 Minor, 3 needs user decision (unchanged)

- Round-1 findings C1, I2, I4 to I6, M1 to M7: confirmed resolved; I1 and I3 resolved in substance, with the two gaps below.
- **I7 (the serial-60 reject condition was not precise, nor limited to the modes it applies to):** applied. D2 now states `floor(a) < 60 && last >= 60` for dates and date-and-time modes only, with `last` defined per mode; Task 6 names the boundary cases (size 9 serials 59 and 61, size 3 serials 51 and 52, a fractional date-and-time anchor); the consequence names the default 9x9 square.
- **I8 (the date-and-time upper bound was below 23:59:59):** applied. The bound is `2958465.99999999`; `rangeBeyondExcelMax` triggers at 2958466 or more; a Task 3 test pins the last second.
- **M8 (the validation lower bound contradicted D2):** applied. The lower bound is 61 for dates and date-and-time and relaxes together with D2; the late-anchor `###` limit is noted for the spike record. **M9** (named sizes for the boundary tests): applied. **M10** (the serial constants 46383, 73415, 2958465 are consistent): no change.
- D1, D2 and D3: open for the owner; the reviewer agrees with the three recommended defaults.

## Implementation decisions of record

D1, D2 and D3 above are decided as written. In particular: no legacy comment (D1); the February 1900 rule and the anchor validation floor are one named constant set in `excel_dates.dart` (D2); T-EX-2 and T-EX-3 stay unticked until ZOD-XLS-004 (D3).
