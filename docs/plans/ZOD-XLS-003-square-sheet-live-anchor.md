# ZOD-XLS-003 "Square" sheet with the live Anchor input cell: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the visible `Square` worksheet of the Excel export: the grid in the app's layout, the centre cell as the validated, named `Anchor` input, every other cell a live formula over the Anchor and the Helper's `k` (plus a named `StepHours` cell in date-and-time mode), a header (mode, size, live anchor) and a legend, all with exact cached values.

**Architecture:** In `packages/shared_export_xlsx`: `buildSquareSheet(SquareSheetInput)` returns the sheet and the defined names it needs; `SquareSheetInput.fromConfig` turns a `SquareConfig` (and the device time zone) into the Excel anchor and step; a small `excel_dates.dart` converts between calendar values and Excel serials (the 1900 system); the writer gains row heights and a general data validation with an input message; the fixed style sheet gains the cell formats the sheet needs. Highlight fills, the centre border and the "today" mark are ZOD-XLS-004; the Helper (ZOD-XLS-002) is not changed. Tests evaluate the written formulas with the existing strict test evaluator (extended for defined names and sheet-qualified references) and compare every cell with `gann_core`.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-1, EX-8 to EX-16, "The formulas" table, "Limits that will remain in the file", Appendix E, T-EX-1, 2, 3, 6; SQ-8 (spiral orientation); L-15, L-16. Task file: `docs/development/excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md` (with the numeric-anchor decision in its Notes: geometry belongs to the position). Skeleton and findings: `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`, `docs/spikes/ZOD-XLS-002-helper-sheet.md`. Design reference: `design-reference/zodiann/screens/02-square-of-nine_*` and `MASTER.md` section 2.2 (light-theme colours).

## Global Constraints

- **Numeric-anchor decision (resolved): geometry belongs to the spiral position.** No value-based geometry formula anywhere; the Helper is unchanged. Changing the anchor changes values only.
- EX-16: formulas use only `+ - * /`, names and references (no new function is needed). The Square formulas are exactly `Anchor+<Helper k>` and `Anchor+<Helper k>*StepHours/24`.
- EX-15: every formula cell carries `<f>` and an exactly correct cached `<v>` (LibreOffice does not recalculate on open, spike F1). The cache is the value the formula gives: the same IEEE operations in the same order (`anchor + (k * step) / 24`).
- EX-8 and EX-10: one input only (the centre cell, defined name `Anchor`); everything else follows it with no macro. `StepHours` (date-and-time mode only) is the single second parameter (EX-12).
- Build only through the package writer; `lib/` stays pure Dart (`archive_import_test`); no URL literal outside `namespaces.dart` (`no_runtime_loading_test`). Colours are literals copied from `MASTER.md` section 2.2 (light theme), as in `styles.dart`; the package never imports `shared_ui`.
- Defined names and formulas stay English and locale-independent (L-16, ZOD-XLS-016). Visible texts are English defaults passed through `SquareSheetText`, so ZOD-XLS-016 can supply translations without changing the builder.
- Dependencies: none added. `dart test test/architecture` stays green.
- Run the pinned SDK by path (`.fvm/flutter_sdk/bin/...`; the `fvm` launcher swallows exit codes), one test process at a time (low memory). Public repo: no device identifiers in any document. No approval history in the plan or PROGRESS.
- Acceptance criteria in the task file are not changed. T-EX-1 to T-EX-3 and T-EX-6 involve changing a cell in Excel; the host proves them with the evaluator and, for the recalculation, in LibreOffice (Task 7). Excel and Google Sheets stay pending the owner.

## Review Focus

- **Excel serials and the 1900 rule** (owner decision Q4, `docs/decisions/ZOD-FND-011-...`): the export floor is 1900-01-01 = serial 1; dates before 1900-03-01 use `days since 1899-12-31`, later ones `days since 1899-12-30`; serial 60 (the non-existent 29.2.1900) is never produced. Cached dates must agree with `gann_core`'s `cellDate` for every cell (T-EX-1).
- **Floating-point equality of the date-and-time cache** with what a spreadsheet computes (`k*step/24` then add).
- **The orientation of the grid**: cell `k` goes to `(row, column) = (centreRow + y, centreCol + x)` with `x, y` from `spiralCell(k + 1)`; checked against `spiralNumberAt` (the inverse) for every cell.
- **Data validation XML** (type, operator, bounds, order of attributes and children) for numbers, dates and date-and-time, and the length limits Excel enforces (title 32, message 255, prompt title 32, prompt 255).
- **The two-line date-and-time cell** (Decision 2): a numeric cell cannot wrap, so the line break lives in the number format; verify it renders in LibreOffice.
- **Boundaries with ZOD-XLS-004, 007 and 016**: no fills or conditional formats here; the cached-value rule is met here, ZOD-XLS-007's remaining job is the cross-sheet audit and the recalculation flag (already on); texts are parameters.

## Decisions made in this plan (flag to the owner)

1. **The "Change here" note is the validation's input message, not a legacy cell comment.** A comment needs three more parts (comments, a VML drawing with a hand-written shape per comment, a legacy-drawing relationship) and a wrong shape makes Excel repair the file; Excel cannot be run on the host. The input message shows the same words in the same place whenever the cell is selected, in Excel, LibreOffice and Google Sheets. Cost if wrong: add the comment parts later (writer work, no layout change).
2. **Date-and-time cells show two lines through a line break inside the number format** (`d.m.yy` newline `hh:mm`, wrap text on, taller rows), because EX-1 asks for two lines and EX-9 requires a live numeric cell (a `TEXT()` formula would depend on the locale). If LibreOffice does not render it, the fallback is one line `d.m.yy hh:mm` in wider columns, recorded in the spike document.
3. **The legend has five entries (Axes, Diagonals, Eighths, Center, Today) and the angle rule; there is no "Selected" entry**, because a file has no selection (the app's ZOD-SQR-018 legend has six). The legend swatches are static fills; the grid's own fills are ZOD-XLS-004.
4. **The Excel anchor is derived at export time:** numbers mode: `1` (the app hides the anchor in numbers mode, D15; the example in T-EX-2 starts at 1); dates mode: the anchor's calendar date as an Excel serial; date-and-time mode: the anchor's wall clock in the device's current zone (the file has no time zone and does not model a daylight-saving jump, a limit the spec keeps). `StepHours` starts at the square's own step (`SquareConfig.stepHours`), not a literal 4.
5. **Only the default spiral orientation is supported** (start left, clockwise; SQ-8). A `SquareConfig` with another `spiralStart` or `spiralRotation` makes `fromConfig` throw `ArgumentError`: `gann_core` has no other orientation yet (ZOD-EXT-010) and the Helper's geometry is fixed.
6. **Validation bounds:** numbers: decimal within +-1E+15; dates and date-and-time: an Excel date from 1900-01-01 (serial 1) to 2100-12-31 (the supported range, FND-011); `StepHours`: whole number 1 to 24 (SET-004). A date-only anchor typed with a time in dates mode is accepted by Excel's date validation; the formulas still work.
7. **Layout (rows 1 to 5 header, grid from row 6):** `A1` mode text, `A2` size text, `A3` "Anchor" and `B3` its live mirror (`=Anchor`, shown in the mode's format), `A4` "Step (hours)" and `B4` the named `StepHours` input (date-and-time mode only; blank row otherwise), row 5 blank; the grid below, `size` rows by `size` columns starting at column A; the legend two rows below the grid. All columns are `size`-independent equal width. `buildSquareSheet` takes the sheet name as a parameter (default `Square`) and quotes it in defined names when needed (ZOD-XLS-016 supplies the translated name).

## Layout contract (what Task 5 builds; ZOD-XLS-004, 005, 006 consume)

`SquareLayout` (pure functions of `size`): `headerRows = 5`, `gridFirstRow = 6`, `centre = ((size - 1) ~/ 2 + 1)` for both row offset and column offset (1-based grid index), `cellRef(k)` (the A1 reference of step `k`), `anchorRef` (`$<col>$<row>` of the centre), `stepHoursRef` (`$B$4`), `gridRange` (`A6:<last>`), `legendFirstRow = gridFirstRow + size + 1`. ZOD-XLS-004 colours `gridRange` by the Helper flags and marks the centre and today; ZOD-XLS-005 and 006 point at `cellRef(k)` for "the position of the cell in the first sheet".

| Item | Content |
|---|---|
| Centre cell (`k = 0`) | the input constant (`XlsxNumber`), defined name `Anchor`, input style of the mode, validation with input message |
| Other cell `k` (numbers, dates) | `XlsxFormula('Anchor+Helper!$A$<k+2>', cached: anchor + k)` |
| Other cell `k` (date-and-time) | `XlsxFormula('Anchor+Helper!$A$<k+2>*StepHours/24', cached: anchor + (k * step) / 24)` |
| `B3` | `XlsxFormula('Anchor', cached: anchor)` in the mode's format |
| `B4` (date-and-time) | `XlsxNumber(step)`, defined name `StepHours`, whole-number validation 1 to 24 |

The Helper reference is built with `HelperLayout.ref(HelperColumn.k, k, absolute: true)`; it is never typed twice.

## File structure

| File | Responsibility |
|---|---|
| `lib/src/ooxml/sheet.dart` | add `setRowHeight`; add `addValidation` (decimal, whole, date) with an input message; keep `addDecimalValidation` as a wrapper |
| `lib/src/ooxml/styles.dart` | append the cell formats (indexes after the existing three), new number formats |
| `lib/src/ooxml/excel_dates.dart` | Excel serial from a calendar date or wall clock, and back; the 1900 rule |
| `lib/src/square/square_layout.dart` | `SquareLayout` |
| `lib/src/square/square_sheet_text.dart` | `SquareSheetText`: the visible English texts, overridable |
| `lib/src/square/square_sheet_input.dart` | `SquareSheetInput` and `fromConfig` |
| `lib/src/square/square_sheet.dart` | `buildSquareSheet`, `SquareSheet` (sheet and defined names) |
| `lib/shared_export_xlsx.dart` | export the new public types |
| `test/support/formula_eval.dart` | extend: defined names and sheet-qualified references (`Helper!A5`, `$`) |
| `test/ooxml/validation_test.dart`, `row_height_test.dart`, `excel_dates_test.dart`, extended `styles_test.dart` | writer and date tests |
| `test/square/*_test.dart` | layout, input, sheet, whole-sheet evaluation (T-EX-1/2/3) |
| `test/square/write_square_file_test.dart` | writes the probe workbook only when `ZODIANN_XLSX_SQUARE_OUT` is set (Task 7) |
| `docs/spikes/ZOD-XLS-003-square-sheet.md` | layout, findings, verification record, the owner's Excel and Google Sheets checklist |

## Tasks

### Task 1: Writer: row heights and a general validation (test first)

- [ ] `test/ooxml/row_height_test.dart`: `setRowHeight(3, 30)` writes `<row r="3" ht="30" customHeight="1">`; a row with a height and no cell is still written; non-positive, NaN or row below 1 throws.
- [ ] `test/ooxml/validation_test.dart`: `addValidation` writes `type="decimal|whole|date"`, `operator="between"`, `allowBlank="1"`, `showInputMessage="1"` with `promptTitle`/`prompt` when given, `showErrorMessage="1"`, `errorTitle`, `error`, `sqref`, then `formula1` and `formula2`; the attribute order and the `dataValidations` count stay valid XML (parsed with `xml`); title and message limits (32, 255) throw; the old `addDecimalValidation` output is byte-identical to before (the spike test stays green).
- [ ] Run, see them fail; implement in `sheet.dart`; run again; whole package suite.

### Task 2: Styles (test first)

- [ ] Extend `styles_test.dart`: `xlsxCellXfCount` matches the written `cellXfs count`; every new index is below it; the three existing indexes are unchanged; every number format code is a legal string; the two-line format carries `&#10;`.
- [ ] Append to `styles.dart` (existing indexes 0 to 2 keep their meaning): `gridCell` (centred, thin grey border, General), `gridDate` (`d.m.yy`), `gridDateTime` (`d.m.yy` newline `hh:mm`, wrap text), `inputNumber`, `inputDate`, `inputDateTime` (bold, amber medium border, centred, and the mode's format), `stepInput` (bold, thin border, `0`), `headerLabel` (bold), `headerNumber`, `headerDate`, `headerDateTime` (`d.m.yy hh:mm`), `swatchAxis`, `swatchDiagonal`, `swatchEighth` (fills `#DCE8FF`, `#FBEFC2`, `#ECEDF0`), `swatchCenter` (amber border), `swatchToday` (turquoise `#0E9F8E` border). Colours are literals from `MASTER.md` 2.2.

### Task 3: Excel dates (test first)

- [ ] `test/ooxml/excel_dates_test.dart`: `excelSerialOfDate(DateTime.utc(1900,1,1)) == 1`, `1900-02-28 == 59`, `1900-03-01 == 61` (60 never produced), `2026-12-27` against a hand-computed serial, `2100-12-31` against a hand-computed serial; `excelSerialOfWallClock` adds the time-of-day fraction (`12:00` is `.5`, `18:30` against `18.5/24`); a date before 1900-01-01 throws `ArgumentError`; round trip `excelDateOfSerial(serial)` for every day from 1900-01-01 to 2100-12-31; serial 0, 60 and a negative serial throw.
- [ ] Implement `excel_dates.dart` in whole-day integer arithmetic (the fraction only for the clock); green.

### Task 4: Extend the test evaluator (test first)

- [ ] `formula_eval_test.dart`: a defined name resolves through the lookup (`Anchor+1`); `Helper!$A$5` reaches the lookup as `Helper!A5`; `Square!$B$1` likewise; a quoted sheet name `'My Sheet'!A1` is passed through unquoted-and-trimmed as `My Sheet!A1`; an unknown name throws `StateError`.
- [ ] Extend the tokenizer (`!`, quotes); green; the Helper tests still pass.

### Task 5: The Square sheet (test first)

- [ ] `test/square/square_layout_test.dart`: for sizes 3, 9, 61 the centre, `cellRef(0)`, `anchorRef`, `gridRange`, `legendFirstRow` match the table above; `cellRef(k)` equals `(centreRow + y, centreCol + x)` of `spiralCell(k + 1)` for every `k`, and `spiralNumberAt(x, y) == k + 1` (inverse), at sizes 3, 9, 43, 61.
- [ ] `test/square/square_sheet_test.dart` (written XML read back as in the Helper tests): per mode, size 9: the centre cell is a constant `XlsxNumber` carrying the anchor; every other cell is a formula with exactly the planned text and `HelperLayout`'s reference for its `k`; the cache equals the evaluated value (bit for bit in date-and-time); `Anchor` is defined as the centre cell and `StepHours` only in date-and-time mode; `B3` is `Anchor` with the mode's format and the right cache; validation per mode (type, bounds, the input message "Change here" and an error message, `StepHours` whole 1 to 24); texts and fills of the legend (five swatches, the angle rule); row heights (date-and-time rows are taller, others not); no cell has a conditional format; the sheet name parameter is quoted in the defined name when it has a space.
- [ ] Implement `square_layout.dart`, `square_sheet_text.dart`, `square_sheet.dart` (input as primitives: mode, size, anchor serial or number, step, text); green.

### Task 6: From the app's configuration (test first)

- [ ] `test/square/square_sheet_input_test.dart`: `fromConfig` for numbers (anchor 1, ignoring `config.anchor`), dates (the anchor's wall-clock date as a serial), date-and-time (`localWallClock` in the given `LocalTimeZone` as serial plus fraction; step from the config); a non-default `spiralStart` or `spiralRotation`, or a date outside 1900-01-01 to 2100-12-31, throws `ArgumentError`.
- [ ] `test/square/square_behaviour_test.dart` (the host form of T-EX-1, 2, 3, 6):
  - **T-EX-1:** dates, sizes 9 and 61: evaluate every cell with `Anchor` = the exported serial, convert each result with `excelDateOfSerial` and require equality with `cellDate(anchor, k + 1)` (what the app shows); then set `Anchor` to another date and require the same equality for the new anchor.
  - **T-EX-2:** numbers, `Anchor` 1 then 100 (and 0, -5, 2.5): every cell is `Anchor + k`, and the Helper's flags for every row are identical before and after (geometry unchanged, by reading the Helper sheet).
  - **T-EX-3:** date-and-time, a fixed-offset zone, `StepHours` 4 then 6: every cell follows (`Anchor + k*6/24`) and matches `cellMoment` plus `localWallClock`.
  - **T-EX-6:** the validation of each mode is the one that rejects text (type `date` or `decimal`, never `any`), checked on the XML; the in-Excel typing check stays in the owner's list.
  - **No daylight-saving claim:** a test with a daylight-saving zone asserts only that the file equals the linear model (anchor plus steps), documenting the spec's limit.
- [ ] Implement `square_sheet_input.dart`; green. Whole package suite, analyzer and formatter.

### Task 7: Probe file, LibreOffice check, records

- [ ] `write_square_file_test.dart` writes a workbook (`Square` first, hidden `Helper` second) per mode and size when `ZODIANN_XLSX_SQUARE_OUT` (and `..._MODE`, `..._SIZE`) are set; a second build is byte-identical.
- [ ] LibreOffice (the unpacked build from ZOD-XLS-001, nothing installed; a private profile with "always recalculate"): (a) corrupt every cached Square value in a copy, recalculate, and require the CSV of `Square` to equal the CSV of the uncorrupted file; (b) **change the anchor cell in a copy** (numbers 1 to 100; dates to another date) and `StepHours` 4 to 6, leave every cache stale, recalculate, and require every cell to follow (this is T-EX-1 to T-EX-3 on a real spreadsheet engine); (c) render the sheet to an image for each mode and look at it (layout, the two-line cells, the legend, no `###`). Record the result; if the two-line format fails to render, apply the fallback of Decision 2 and say so.
- [ ] `docs/spikes/ZOD-XLS-003-square-sheet.md`: the layout, the two deviations from the letter of the task text (the input message for the note, Decision 1; five legend entries, Decision 3), the Excel and Google Sheets checklist for the owner (open without a repair prompt; the note text appears on selecting the centre cell; typing text in the anchor cell is rejected; changing the anchor, and `StepHours`, updates every cell; Google Sheets keeps the validation, the defined names and the two-line cells; the 1900 date probe agrees with the app), and the verification record.
- [ ] Documentation after verification only: task file status and Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification with commands and head commit).

## Execution method

Sequential and native (`executing-plans`), one session. No subagent split: Tasks 1 to 6 share the writer, the styles and the sheet. After implementation: one independent whole-branch code review by a fresh reviewer (separate from the plan review), then verification.

## Verification (Task 7 and before completion)

From `packages/shared_export_xlsx`: `.fvm/flutter_sdk/bin/flutter test`, `.fvm/flutter_sdk/bin/flutter analyze`, `.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`. From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture`. From `packages/gann_core` (must stay unchanged): `.fvm/flutter_sdk/bin/dart test`. One process at a time.

## Risks and open items

- **Excel and Google Sheets cannot be run here.** The three checks the host cannot make: no repair prompt, the validation rejecting text and showing the input message, and Google Sheets keeping the named ranges and the two-line format. The owner's checklist covers them.
- **Number formats with a line break** are the least portable piece (Decision 2); the LibreOffice render decides whether the fallback is needed, and Excel and Google Sheets are the owner's check.
- **Date-and-time across a daylight-saving change:** the file models plain addition (a spec limit); the app shows a one-hour jump. Not a defect, documented in the spike record and left to ZOD-XLS-017 for the user-facing note.
- **Cached-value cross-checks (ZOD-XLS-007):** this task meets the rule for the Square; XLS-007 audits every sheet together.
- **Boundaries:** fills, the centre border beyond the input style, and "today" are ZOD-XLS-004; the translated texts and sheet name are ZOD-XLS-016; the explanatory note that colours follow the position, not the number, belongs to the Details sheet (ZOD-XLS-006) or a later legend task, and is not added here.
