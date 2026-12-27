# ZOD-XLS-006 "Details" sheet: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the visible `Details` worksheet: mode, size, the live anchor (and step), today's cell and its position in the Square as live formulas, the spiral direction, how the angle is measured, the creation date, a "colours follow the position" note and the fixed "Not advice" disclaimer.

**Architecture:** In `packages/shared_export_xlsx`. A new `buildDetailsSheet(SquareSheetInput, {exportedAt, ...})` (folder `lib/src/details/`) writes a two-column sheet (label, value). Static facts are plain cells. The anchor and step read the defined names `Anchor` and `StepHours`. Today's cell is computed from `NOW()` and the Anchor with the same blocks as the Square's "today" conditional format (EX-13); its position is looked up in the Cell list's Number and Position columns with `INDEX`/`MATCH`, so it survives a sort of the Cell list. Every formula carries an exact cached value computed from `exportedAt`.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-3, EX-10, EX-11, EX-13, EX-14, EX-15, EX-16, L-15, L-16, R-5, Appendix E. Task file: `docs/development/excel-export/ZOD-XLS-006-implement-the-details-sheet.md`. Neighbours: ZOD-XLS-003 Notes (the position-not-number note is left to this task), ZOD-XLS-012, 016, 017, ZOD-ABT-005.

## Global Constraints

- **EX-10 / EX-14 (owner decision, this conversation):** anchor, step, today's cell and its position are live formulas. Mode, size, spiral direction, angle rule, creation date and disclaimer are static (the file cannot change mode or size; the creation date is a fact of the export). The task note's "static" is overridden for the live fields because EX-10 names "the details" among what the Anchor updates.
- **EX-16:** only functions all three apps have. Allow-list after ZOD-XLS-005: `IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW, CHOOSE, WEEKDAY, ADDRESS, ROW, COLUMN`. This task adds `INDEX`, `MATCH` and `ISNUMBER` (ZOD-XLS-012's task note is updated). No dynamic arrays, `TEXT`, `INDIRECT`, `&`.
- **L-16 / ZOD-XLS-016:** formulas are byte-identical in every language; any text a formula returns sits in a cell (D10 pattern).
- **EX-15:** every formula cell has an exact cached value; text results use `XlsxTextFormula`.
- **R-5:** the disclaimer is the exact sentence of `aboutNotAdviceText`, static text.
- Geometry stays position-based (EX-11): this sheet shows no ring, angle or highlight of its own.
- Build only through the package writer; `lib/` stays pure Dart; no URL literal outside `namespaces.dart`; no new dependency; `test/architecture` stays green.
- Runner (Flutter package, from `packages/shared_export_xlsx`): `../../.fvm/flutter_sdk/bin/flutter test <path>`, `../../.fvm/flutter_sdk/bin/flutter analyze`, `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`; from the repo root `.fvm/flutter_sdk/bin/dart test test/architecture`. Call the pinned SDK by path (the `fvm` launcher swallows exit codes); one test process at a time (low memory).
- Acceptance criteria in the task file are not changed. Excel and Google Sheets checks stay pending the owner and do not block the merge (as for ZOD-XLS-001 to 005).

## Decisions made in this plan

1. **D1: live fields** as above. Today's cell number, dates mode: `d = INT(NOW())-INT(Anchor)+1` (`INT(Anchor)` so a fractional Anchor typed later matches the Square's `INT(cell)=INT(NOW())` rule); date-and-time mode: `d = INT((NOW()-Anchor)*24/StepHours)+1`; valid when `1 <= d <= size*size` (the same blocks as the Square's today rule; at an exact block edge the spreadsheet's own float rounding may differ by one block, the same limit the Square's conditional format has). Outside, the cell shows the label "Not in this square" and the position cell the same.
2. **D2: position** = `INDEX('Cell list'!$P$2:$P$M, MATCH(B_today,'Cell list'!$A$2:$A$M, 0))` where `P` is the Position column and `A` the Number column. In date modes the Number column is the cell number (`Helper!k+1`), stable under Anchor changes and sorting; the lookup does not depend on row order. `M = size*size + 1`.
3. **D3: numbers mode has no today** (the app shows none): both cells are static text "Numbers mode has no today", no formulas.
4. **D4: `exportedAt`** is a required `DateTime` (UTC-flagged wall-clock fields, as `gann_core` returns them, in the device's zone); it gives the creation date (`excelSerialOfDate`, day only, format `d.m.yyyy`) and the cached "today". The package does not read the clock. An `exportedAt` outside 1900-01-01..9999-12-31 throws `ArgumentError`.
5. **D5: rows** (column A label, column B value), in order: Mode, Size, Anchor, Step (date-and-time only), Today's cell, Today's position in the Square sheet, Spiral direction, How the angle is measured, Created, Reading note, Not advice. The hidden label cell `D1` holds "Not in this square" (D10 pattern: a formula returns a cell, not a literal).
6. **D6: anchor cell** uses the Square header's styles (`headerNumber`, `headerDate`, `headerDateTime`); step uses the plain number style.
7. **D7: texts.** `DetailsSheetText` (English defaults; ZOD-XLS-016 passes translations). The angle rule is shared with the Square legend through one top-level constant so the two sheets cannot drift; the spiral-direction sentence ("Starts west of the center and runs clockwise") is new here. The disclaimer default is checked against `packages/shared_ui/lib/l10n/app_en.arb` by a test.
8. **D8: reading note** answers the ZOD-XLS-003 carry-over: "Colours, rings and angles belong to a cell's position, not to its value; changing the Anchor changes the values only." ZOD-XLS-017's limits text is not added here (kept apart, per its cross-reference).
9. **D9: no composition entry point yet.** As in ZOD-XLS-005 D9, this task adds the builder and a file-writing test that assembles Square, Cell list, Details and Helper; the sheet-order criterion is asserted on that assembly. The real assembler belongs to the export orchestration task.
10. **D10: wrapped text rows** get an explicit row height from a line estimate (`ceil(chars / charsPerLine) * 15`), because LibreOffice and Excel do not reliably auto-fit rows on load.

## Review Focus

1. Today before the anchor or after the last cell (dates and date-and-time): the sheet shows the label, not an error or a number outside the grid.
2. Numbers mode: no formula referencing `NOW()`; the static "no today" text.
3. Anchor moved in the file: the today number, position and anchor mirror follow without any other change (evaluator with a changed Anchor and clock).
4. Cell list rows sorted or reordered: the position lookup still returns the right cell.
5. `exportedAt` edges: midnight, a step-block edge, 1900-01-01, 9999-12-31, before 1900 (throws), time zone untouched (fields are used as given).
6. A sheet name that collides with Square, Cell list or Helper (compared without case) throws; a name with an apostrophe is quoted in the `INDEX`/`MATCH` formulas.

## Execution method

Sequential, native (`executing-plans`). The tasks share the evaluator and the builder interfaces in order; nothing is genuinely independent.

---

### Task 1: Test evaluator: `ISNUMBER`, `INDEX`, `MATCH`, ranges

**Files:**
- Modify: `test/support/formula_eval.dart`, `test/support/workbook_eval.dart` (only if range reads need the workbook)
- Test: `test/support/formula_eval_test.dart`

**Interfaces:**
- Produces: the evaluator supports range references (`Sheet!$A$2:$A$10`, `'Cell list'!$A$2:$A$10`, one column), `INDEX(range, n)` (1-based, error out of range), `MATCH(x, range, 0)` (exact, 1-based, `#N/A` when missing), `ISNUMBER(x)` (true for numbers, false for text). (`>=` and `<=` already work; the tests below only pin them.) `supportedFunctions` gains exactly `ISNUMBER`, `INDEX`, `MATCH`; other tests keep their own sets.

- [ ] **Step 1: Write failing tests** in `formula_eval_test.dart`: `INDEX(A1:A3,2)` returns the second cell; `MATCH(5,A1:A3,0)` returns its position, a missing value is an error; `ISNUMBER("")=false`, `ISNUMBER(3)=true`; regression tests `IF(3>=3,1,0)=1`, `IF(3<=2,1,0)=0`; a sheet-qualified quoted range with an escaped apostrophe resolves.
- [ ] **Step 2: Run** `flutter test test/support/formula_eval_test.dart`; expected FAIL (unsupported function).
- [ ] **Step 3: Implement** in the evaluator: a range value type of one column, resolved through the existing cell reader; do not loosen the unsupported-function failure.
- [ ] **Step 4: Run** `flutter test test/support test/cell_list test/square test/helper` (one at a time); expected PASS.
- [ ] **Step 5: Commit** `test(ZOD-XLS-006): evaluator support for ISNUMBER, INDEX, MATCH and ranges`.

### Task 2: Writer style for wrapped detail text

**Files:**
- Modify: `lib/src/ooxml/styles.dart`
- Test: `test/ooxml/styles_test.dart`, `test/ooxml/cell_list_primitives_test.dart` (its two assertions of 21, at lines ~121 and ~124, become 22)

**Interfaces:**
- Produces: `XlsxStyle.detailText` (index 21: general format, left, vertical top, wrap); `xlsxCellXfCount` becomes 22. Existing indexes do not move.

- [ ] **Step 1: Write failing tests:** update the two `21` assertions in `cell_list_primitives_test.dart` to 22; add `XlsxStyle.detailText` to the exhaustive `all` list in `styles_test.dart` (the test that asserts `xlsxCellXfCount == all.length`); the styles XML has `cellXfs count="22"` and the new xf carries `wrapText="1"` and `vertical="top"`.
- [ ] **Step 2: Run** `flutter test test/ooxml/styles_test.dart test/ooxml/cell_list_primitives_test.dart`; expected FAIL.
- [ ] **Step 3: Implement** by appending one `_xf` (the helper already supports `wrap`; add a `vertical` parameter if missing).
- [ ] **Step 4: Run** `flutter test test/ooxml`, then the full `flutter test` of the package; expected PASS.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-006): wrapped detail text style`.

### Task 3: Layout and text

**Files:**
- Create: `lib/src/details/details_layout.dart`, `lib/src/details/details_sheet_text.dart`
- Modify: `lib/src/square/square_sheet_text.dart` (the angle rule moves to a top-level `const defaultAngleRule`, used as the `SquareSheetText.legendAngleRule` default; no text change), `lib/shared_export_xlsx.dart` (exports)
- Test: `test/details/details_layout_test.dart`, `test/details/details_text_test.dart`

**Interfaces:**
- Produces: `enum DetailsField { mode, size, anchor, step, todayCell, todayPosition, spiralDirection, angleRule, created, readingNote, notAdvice }`; `abstract final class DetailsLayout { static const sheetName = 'Details'; static List<DetailsField> fields(SquareMode mode)` (step only in date-and-time); `static int rowOf(SquareMode mode, DetailsField f)`; `static const labelColumn = 1; valueColumn = 2; hiddenLabelRef = r'$D$1'; static const hiddenLabelColumn = 4; }`; `rowOf` throws `ArgumentError` for a field the mode does not have (step outside date-and-time); the hidden label cell `D1` is written only in date modes.
- Produces: `final class DetailsSheetText` (const constructor, English defaults) with `label(DetailsField)`, `modeName(SquareMode)`, `sizeValue(int)` (`9 × 9`), `todayNotInSquare` ("Not in this square"), `todayNotApplicable` ("Numbers mode has no today"), `spiralDirection`, `angleRule`, `readingNote`, `notAdvice` (title) and `disclaimer`.

- [ ] **Step 1: Write failing tests:** `fields` per mode (numbers and dates 10 rows, date-and-time 11, step at index 3); `rowOf` is 1-based, matches the order and throws for `step` in dates mode; the default `disclaimer` equals `aboutNotAdviceText` read from `../shared_ui/lib/l10n/app_en.arb` (decode the JSON; a known key proves the file was read); `DetailsSheetText().angleRule == SquareSheetText().legendAngleRule`.
- [ ] **Step 2: Run** `flutter test test/details`; expected FAIL (missing files).
- [ ] **Step 3: Implement** the files above and the constant move. The disclaimer text is exactly: "Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell."
- [ ] **Step 4: Run** `flutter test test/details test/square`; expected PASS.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-006): Details layout and text`.

### Task 4: `buildDetailsSheet`

**Files:**
- Create: `lib/src/details/details_sheet.dart`; export it from `lib/shared_export_xlsx.dart`
- Test: `test/details/details_sheet_test.dart`

**Interfaces:**
- Consumes: `SquareSheetInput`, `CellListLayout.columnLetter(mode, CellListColumn.number|position)`, `CellListLayout.firstDataRow`, `quoteSheetName`, `SquareLayout.cellRef(size, k)`, `excelSerialOfDate`, `excelSerialOfWallClock`, `XlsxStyle.*`, `XlsxTextFormula`.
- Produces: `XlsxSheet buildDetailsSheet(SquareSheetInput input, {required DateTime exportedAt, DetailsSheetText text = const DetailsSheetText(), String sheetName = DetailsLayout.sheetName, String squareSheetName = 'Square', String cellListSheetName = CellListLayout.sheetName, bool rightToLeft = false})`. Throws `ArgumentError` when `sheetName` equals (case-insensitively) the Square, Cell list or Helper name, or `exportedAt` is outside the Excel range.

- [ ] **Step 1: Write failing tests** (evaluator for formulas, XML for structure):
  1. Static cells: mode name, `9 × 9`, spiral direction, angle rule, reading note, disclaimer (exact sentence, not a formula), creation date serial equal to `excelSerialOfDate(exportedAt)` with `XlsxStyle.date` (numFmt 164, `d.m.yyyy`); labels in column A.
  2. Anchor row is `=Anchor` with cached `input.anchor`; the step row (date-and-time only) is `=StepHours` with cached `stepHours`; numbers mode has no step row.
  3. Dates mode, `exportedAt` 3 days after the anchor: today's number evaluates to 4 and the position to `SquareLayout.cellRef(size, 3)`; cached values equal the evaluated ones.
  4. Date-and-time mode with `stepHours` 6 and `exportedAt` 13 hours after the anchor: number 3; at exactly 12 hours: 3; at 11:59: 2 (anchors are binary-exact, a quarter-day fraction, so the block edges are exact); before the anchor and after the last block: the formula and cache give "Not in this square" (cached as text formula).
  5. Numbers mode: both cells are static `todayNotApplicable`; no cell in the sheet has a formula that mentions `NOW`.
  6. Live anchor: evaluating with a changed `Anchor` and the same clock moves today's number and position (dates, date-and-time); a fractional Anchor typed in dates mode gives the same day as the Square's `INT(cell)=INT(NOW())` rule; the evaluator reads the Cell list rows from a workbook built with `buildCellListSheet`.
  7. Sorting: reverse the Cell list's data rows in the evaluated workbook; the position result is unchanged.
  8. Agreement with the app: for ten sampled instants, each at least one minute away from a block edge (an edge instant may differ by the spreadsheet's own float rounding, as the Square's conditional format may), the number equals `todayCellInDatesMode` and `nowCellInDateTimeMode` (anchor and zone fixed, UTC zone).
  9. Names: collisions throw; a Cell list name `It's` is quoted `'It''s'!` in the formula; `exportedAt` of 1899-12-31 throws; year 9999-12-31 works.
  10. Row heights: the angle rule, reading note and disclaimer rows have an explicit height of at least two lines; the formulas pass the extended allow-list (`INDEX`, `MATCH`, `ISNUMBER`, `NOW`, `INT`, `IF`, `AND`).
- [ ] **Step 2: Run** `flutter test test/details/details_sheet_test.dart`; expected FAIL.
- [ ] **Step 3: Implement** `buildDetailsSheet`. Today formulas (`$D$1` is the hidden label cell; `M = size*size + 1`; sheet prefix `quoteSheetName(cellListSheetName)`):
  - number cell, dates: `IF(AND(INT(NOW())-INT(Anchor)+1>=1,INT(NOW())-INT(Anchor)+1<=N),INT(NOW())-INT(Anchor)+1,$D$1)`; date-and-time: the same with `INT((NOW()-Anchor)*24/StepHours)+1` as `d`; `N = size*size`.
  - position cell: `IF(ISNUMBER(B<todayRow>),INDEX(<list>!$P$2:$P$M,MATCH(B<todayRow>,<list>!$A$2:$A$M,0)),$D$1)` with `A` and `P` from `CellListLayout.columnLetter`.
  - Cached values: `d` computed in `double` in the formulas' own order from `exportedAt` (dates: `excelSerialOfDate`; date-and-time: `excelSerialOfWallClock`); the number cell uses `XlsxFormula` when valid and `XlsxTextFormula` with the label when not; the position cell `XlsxTextFormula`. Widths A 34, B 70, D hidden; row heights per D10.
- [ ] **Step 4: Run** `flutter test test/details`, then `flutter test test/cell_list test/square test/helper test/ooxml`; expected PASS.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-006): the Details sheet`.

### Task 5: File for LibreOffice, and the live check

**Files:**
- Create: `test/details/write_details_file_test.dart` (mirror `write_cell_list_file_test.dart`: Square, Cell list, Details, Helper assembled in that order, written only when `ZODIANN_XLSX_DETAILS_OUT` names a path; mode, size, anchor, step and `exportedAt` through environment variables)
- Test: same file asserts the visible sheet order is Square, Cell list, Details with the Helper hidden last, and that the workbook reopens.

- [ ] **Step 1: Write the test** (an artifact-writing test; it asserts order and reopen).
- [ ] **Step 2: Build** a dates file with the anchor 3 days before today, a date-and-time file, a numbers file and a 61×61 dates file; convert each in LibreOffice headless to CSV per sheet, first without recalculation (cached values) and then with the always-recalculate profile used for ZOD-XLS-003; confirm Details matches the cached values, the live anchor/today/position, and that after editing the Anchor in a copy today's cell and position change. Record exact commands and results in PROGRESS.
- [ ] **Step 3: Owner checklist** (not blocking): Excel and Google Sheets show the same Details, no repair prompt, wrapped rows readable, today's position follows the anchor.
- [ ] **Step 4: Commit** `test(ZOD-XLS-006): write the Details file for the LibreOffice check`.

### Task 6: Documentation

**Files:**
- Modify: `docs/development/excel-export/ZOD-XLS-006-implement-the-details-sheet.md` (Status, criteria ticked where verified, notes), `docs/development/TASKS.md` (status row), `docs/development/about/ZOD-ABT-005-build-the-not-advice-notice.md` and the TASKS row (criterion 2 status), `docs/PROGRESS.md`, the ZOD-XLS-012 task file (allow-list note) and the ZOD-XLS-016 task file (the new `DetailsSheetText` strings), a spike record `docs/spikes/ZOD-XLS-006-details-sheet.md`.
- Do not rewrite acceptance criteria.

- [ ] **Step 1:** after the independent whole-branch review and full verification, update the documents above, with the Excel and Google Sheets checks pending the owner. In the task file: add ZOD-XLS-002 and ZOD-XLS-005 under Dependencies (the plan consumes the Helper, the Cell list and `SquareSheet.definedNames`); replace the "Static-at-export-time content (not live formulas)" line with the owner decision (anchor, step, today's cell and today's position are live per EX-10 and Appendix E; the rest is static); state that the three acceptance criteria are unchanged. In PROGRESS Technical Decisions record the same decision and the allow-list addition (`INDEX`, `MATCH`, `ISNUMBER`), and note it in the ZOD-XLS-012 task file.
- [ ] **Step 2:** commit `docs(ZOD-XLS-006): status, verification record, decisions`, push, open the PR, then `docs(ZOD-XLS-006): record PR link`.

## Verification (end of task)

`flutter analyze` (no issues), `dart format --set-exit-if-changed .`, `flutter test` for `packages/shared_export_xlsx` (counts recorded), `dart test test/architecture` from the repo root, the LibreOffice conversions of Task 5.

## Acceptance mapping

| Criterion | Evidence |
|---|---|
| All EX-3 fields present with correct values | Task 4 tests 1 to 5 (mode, size, anchor, today and position, spiral direction, angle rule, creation date) |
| Sheet order Square, Cell list, Details | Task 5 assembly test; the real assembler is a later task (D9) |
| Same disclaimer as About, static, in the export's language | Task 3 test against `app_en.arb`; Task 4 test 1 (not a formula); the Hebrew text is wired by ZOD-XLS-016 |

## Plan review

### Round 1 (verdict: approve after corrections; 0 Critical, 3 Important, 5 Minor; no user decision needed)

- **I1** (Task 2 breaks `cell_list_primitives_test.dart` assertions of 21): applied; the file and its two assertions are in Task 2.
- **I2** (hidden dependency on XLS-002 and XLS-005; task file still says "static"): applied in Task 6 Step 1; the three acceptance criteria stay unchanged.
- **I3** (block-edge float risk; "same rule" overstated): applied; "same blocks", binary-exact anchors in test 4, samples at least a minute from an edge in test 8, the limit stated in D1.
- **M1** applied (`INT(Anchor)` in the dates formula, test 6). **M2** applied (`>=` and `<=` already work; Task 1 pins them). **M3** applied (`XlsxStyle.date` is numFmt 164, `d.m.yyyy`). **M4** applied (`const`, `rowOf` throws for an absent field, `D1` only in date modes). **M5** applied (full package test at the end of Task 2; Task 4 runs the neighbours).
- Open items: none.

### Round 2 (focused; verdict: approve after one correction; no user decision needed)

- Round 1's I1 to I3 and M1 to M5 were checked and are resolved.
- **I4** (Task 2 omits the exhaustive `all` style list in `styles_test.dart`): applied in Task 2 Step 1.
- **M6** (doc comment): no plan change; the new `detailText` doc comment stays free of a date format.
- Open items: none.
