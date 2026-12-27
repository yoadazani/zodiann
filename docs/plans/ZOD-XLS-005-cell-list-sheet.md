# ZOD-XLS-005 "Cell list" sheet: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the visible `Cell list` worksheet: one row per grid cell whose square, square root, ring, angle, direction, highlight and position-in-the-Square columns are live formulas (each with an exact cached value), with a frozen header row, an AutoFilter, sortable rows, date, weekday and time columns in the date modes, and a right-to-left view when asked.

**Architecture:** In `packages/shared_export_xlsx`. A new `buildCellListSheet(SquareSheetInput, ...)` (folder `lib/src/cell_list/`) reads only two things: the Square grid through `SquareLayout.cellRef(size, k, absolute: true)` (the displayed value) and the hidden Helper through `HelperLayout.ref(..., absolute: true)` (`k`, ring, index, angle, flags). It never computes geometry and never reads `Anchor` itself (EX-11, EX-14); the cached values come from `gann_core`. The OOXML writer gains four small primitives (a text-result formula cell, a frozen header, an AutoFilter, a right-to-left view) and two number formats.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-2, EX-9, EX-11, EX-14, EX-15, EX-16, L-16, Appendix E; SQ-17 (what the app shows per cell). Task file: `docs/development/excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md`.

## Global Constraints

- **EX-14 / EX-11:** ring, angle, direction and highlight come from the Helper; the square and root from the number; the position from the Square cell. Nothing is a static copy, and nothing reads `Anchor` directly (the Square cell already does). A test proves the geometry columns do not change when `Anchor` changes.
- **EX-16:** only functions that Excel, LibreOffice and Google Sheets all have, no dynamic arrays, no macros. This task extends the ZOD-XLS-012 allow-list `{IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW}` with `CHOOSE`, `WEEKDAY`, `ADDRESS`, `ROW`, `COLUMN`, and the operators `+`, `*`, `/`, `<`, `=`. No `^`, no `TEXT` (its format codes are locale-dependent, L-16), no `&`.
- **L-16 and ZOD-XLS-016:** formulas are written in standard English syntax and are byte-identical in every language: no localized text inside a formula. Every label a formula returns lives in a cell (D10). Only cell text and the sheet view direction follow the language.
- **EX-15:** every formula cell carries an exact cached value (LibreOffice does not recalculate on open). Text results use a `t="str"` cached value.
- **Sorting:** a formula in a row may reference its own row relatively; every reference to another row or sheet is absolute (`$`), so Excel's sort keeps every formula correct.
- Build only through the package writer; `lib/` stays pure Dart; no URL literal outside `namespaces.dart`; no new dependency; the root `test/architecture` suite stays green and is run in Verification.
- Runner: this is a Flutter package. From `packages/shared_export_xlsx` run `../../.fvm/flutter_sdk/bin/flutter test <path>`, `../../.fvm/flutter_sdk/bin/flutter analyze` and `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`; from the repo root run `.fvm/flutter_sdk/bin/dart test test/architecture`. Call the pinned SDK by path (the `fvm` launcher swallows exit codes), one test process at a time (low memory). Every `dart test` below means this `flutter test` form. Public repo: no device identifiers in any document. Stage files explicitly (two untracked preview files in `apps/astro_mobile/tool/` are not this task's).
- Acceptance criteria in the task file are not changed. Excel and Google Sheets checks stay pending the owner and do not block the merge (as for ZOD-XLS-001 to 004).

## Decisions made in this plan

1. **Square and square root exist in numbers mode only.** Dates and date-and-time exports carry date, weekday (and time) columns instead, matching the app (SQ-17, P11). EX-2 names both for every mode; the task file's note is resolved this way and the specification is not edited (the owner may later align EX-2).
2. **Direction** is a compass name where the angle is a multiple of 45° (axis or diagonal), the centre label at the centre, and a localized "between the axes and the diagonals" label otherwise.
3. **D1: the "Number" column.** Numbers mode: the live value of the Square cell (`=Square!$E$10`; with the default anchor 1 it is the cell number, after the user moves the Anchor it is the displayed value, which EX-14's "number squared" refers to). Date modes: the cell number, `=Helper!$A$r+1` (the date is shown in its own column).
4. **D2: Position** is one text column, the A1 address of the cell in the Square: `=ADDRESS(ROW(Square!$E$10),COLUMN(Square!$E$10),4)` gives `E10`. It is a reference, not a stored string (EX-14, task text). Alternative rejected: `CELL("address",...)` (locale-dependent text in some builds, and not in the common subset).
5. **D3: weekday by `CHOOSE(WEEKDAY(x),...)`** over seven localized names, because `TEXT(x,"dddd")` depends on the Excel language (L-16). `WEEKDAY` default type (Sunday = 1).
6. **D4: direction from the integers `i` and `r`, not the float angle.** `MOD(i, r) = 0` decides "multiple of 45°"; `i/r` is then 0 to 7 and indexes the compass names in `CompassDirection` order (west, north-west, north, north-east, east, south-east, south, south-west). Avoids a float compare.
7. **D5: the centre row.** Ring 0, angle 0 (what the Helper holds), direction the localized "Center" label, highlight empty. The angle is not blanked, to keep the column numeric for sorting.
8. **D6: negative anchors.** The Anchor is a live input that accepts ±1E+15, so a negative number can be typed after export. In numbers mode the root is always `IF(N<0,"",SQRT(N))` (shown empty), whatever the exported anchor; the cached value is the number, or an empty text where N is negative (the builder picks the cell type per row). Squares stay numeric.
9. **D7: RTL is a builder flag** (`rightToLeft: bool`, default false). Wiring the flag to the export language is ZOD-XLS-016; this task proves the sheet view XML and a LibreOffice open. The "Hebrew export is right-to-left" criterion is therefore verified at the sheet level here and end to end in ZOD-XLS-016.
10. **D8: column order.** Numbers: Number, Square, Square root, Ring, Angle, Direction, Highlight, Position. Dates: Number, Date, Weekday, Ring, Angle, Direction, Highlight, Position. Date and time: Number, Date, Weekday, Time, Ring, ... Position. The Date column is `INT(v)` in date-and-time mode and the value itself in dates mode; Time is `MOD(v,1)`.
12. **D10: labels live in cells, not in formulas.** The weekday names, the eight compass names, Center, Between and the Axis, Diagonal and Eighth highlight names sit in a hidden label column on the Cell list sheet (two empty columns after the table, hidden like the Square's mirror, so a filter cannot hide them and a sort cannot move them; the label column is `K` for numbers and dates, `L` for date-and-time). Fixed rows: weekdays 2 to 8 (Sunday first), compass names 9 to 16 (west first), Between 17, Center 18, Axis 19, Diagonal 20, Eighth 21. Grids smaller than 20 cells (a 3×3 grid has 9 data rows) have label rows below the last data row, in the hidden column, outside the AutoFilter and sort range. The sort is safe only through the filter arrows or a selection of the table columns (the Task 5 checklist says so). Formulas reference them absolutely (`CHOOSE(WEEKDAY(S),$K$2,...,$K$8)`). A test builds with an English and a translated `CellListText` and asserts the formula XML is byte-identical.
11. **D9: no composition entry point yet.** There is no function that assembles the three visible sheets and the Helper into a workbook (a later task owns it). This task adds the sheet builder and a file-writing test (as `write_square_file_test.dart` does) that assembles Square + Cell list + Helper, for the LibreOffice check.

## Review Focus

- **Filter and sort:** sorting the 3,721 rows by any column must not break a formula (relative own-row refs only); the AutoFilter range must cover the header and every data row exactly.
- **Float time of day:** `MOD(v,1)` of `anchor + k*step/24` must not show `03:59` for `04:00` (cached and recomputed values agree; the format rounds to the minute).
- **Weekday on early serials:** serials 1 to 59 and Excel's phantom 29.2.1900 (the export already refuses grids crossing it; weekday must match for serials ≥ 61 against `DateTime`).
- **Negative or fractional numbers anchor:** root empty, square still computed, nothing `#NUM!`.
- **Quoted Square sheet name:** a translated name with spaces or Hebrew letters is quoted in every cross-sheet formula (reuse the one quoting helper); a name that looks like a cell reference.
- **61×61 size (3,721 rows):** file builds and the formulas evaluate; build time is recorded for ZOD-XLS-009.

## Layout contract (what Tasks 3 and 4 build; ZOD-XLS-006, 007, 016 consume)

`CellListLayout` (new, `lib/src/cell_list/cell_list_layout.dart`):

| Item | Value |
|---|---|
| `sheetName` default | `Cell list` (translated by ZOD-XLS-016) |
| `headerRow` / `firstDataRow` | 1 / 2 |
| `rowOf(k)` | `2 + k`, so the row order is the spiral order (k = 0 first) |
| `columns(mode)` | the ordered `List<CellListColumn>` of D8 |
| `CellListColumn` enum | `number, square, squareRoot, date, weekday, time, ring, angle, direction, highlight, position` |
| `columnNumber(mode, column)` | 1-based position in `columns(mode)`; throws `ArgumentError` for a column the mode lacks |
| `labelColumn(mode)` / `labelRow(CellListLabel)` | `columns(mode).length + 3` (two empty columns between the table and the labels: K = 11 for 8 columns, L = 12 for 9) / the fixed rows of D10; `enum CellListLabel` names each weekday (0 to 6), compass name (0 to 7), `between`, `center`, `axis`, `diagonal`, `eighth` |
| `dataRange(mode, size)` | `A1:H3722`-style range of header plus data (the AutoFilter range) |

## Execution method

Sequential, native (`executing-plans`). The tasks share the writer primitives and the builder's interfaces in order; nothing is genuinely independent.

---

### Task 1: Writer primitives

**Files:**
- Modify: `lib/src/ooxml/cells.dart`, `lib/src/ooxml/sheet.dart`, `lib/src/ooxml/styles.dart`, `lib/shared_export_xlsx.dart`
- Create: `lib/src/ooxml/sheet_names.dart` (moves `_quoteSheetName`, `_plainSheetName`, `_looksLikeReference` out of `square_sheet.dart`; `square_sheet.dart` imports it)
- Test: `test/ooxml/sheet_test.dart`, `test/ooxml/styles_test.dart`, `test/ooxml/sheet_names_test.dart`

**Interfaces:**
- Produces: `final class XlsxTextFormula extends XlsxCell { const XlsxTextFormula(String formula, {required String cached, super.style}); }` written as `<c t="str"><f>…</f><v>cached</v></c>` (an empty cached string writes `<v></v>`).
- Produces on `XlsxSheet`: `void freezeHeaderRow()` (pane `ySplit="1"`, `topLeftCell="A2"`, `activePane="bottomLeft"`, `state="frozen"`); `void setAutoFilter(String range)` (written after `sheetData`, before `conditionalFormatting`); constructor flag `XlsxSheet(name, {hidden = false, rightToLeft = false})` writing `rightToLeft="1"` on `sheetView`.
- Produces: `XlsxStyle.time` (`hh:mm`, centred not required) and `XlsxStyle.rootNumber` (`0.0000`); `xlsxCellXfCount` becomes 21; `String quoteSheetName(String)` (public, in `sheet_names.dart`).

- [ ] **Step 1: Write failing tests**: `XlsxTextFormula` XML (escapes `"` and `<`, `t="str"`, empty cache); `freezeHeaderRow` emits a `<pane .../>` and a `<selection pane="bottomLeft"/>` inside `sheetView`; `setAutoFilter('A1:H10')` appears after `</sheetData>` and before any `conditionalFormatting`; `rightToLeft` attribute present only when set; styles XML has `numFmtId` 167 `hh:mm` and 168 `0.0000`, and `cellXfs count="21"`; `quoteSheetName` cases moved from the Square tests (plain, space, Hebrew, apostrophe, `A1`-like, `R1C1`-like).
- [ ] **Step 2: Run** `.fvm/flutter_sdk/bin/dart test test/ooxml` in the package; expected: the new tests FAIL (undefined symbols), the old ones pass.
- [ ] **Step 3: Implement** the signatures above. Pane XML order inside `sheetView`: `pane` then `selection`. Existing cell/style indexes do not move (new xfs append).
- [ ] **Step 4: Run** `dart test test/ooxml test/square`; expected: all PASS (the Square tests prove the moved quoting helper).
- [ ] **Step 5: Commit** `feat(ZOD-XLS-005): writer primitives for the Cell list (text formula, frozen header, AutoFilter, RTL view, formats)`.

### Task 2: Test evaluator functions

**Files:**
- Modify: `test/support/formula_eval.dart`, `test/support/workbook_eval.dart` (only if cross-sheet refs need it)
- Test: `test/support/formula_eval_test.dart`

**Interfaces:**
- Produces: the evaluator supports `CHOOSE(i,a,b,...)` (1-based, error on out of range), `WEEKDAY(serial)` (type 1; `((floor(serial)-1) mod 7)+1`), `ADDRESS(row,col,4)` (relative A1 text; other abs types throw "unsupported"), `ROW(ref)`, `COLUMN(ref)` (the referenced cell's coordinates, including a sheet-qualified ref), string literals with `""` escapes, the `<` and `=` comparisons on numbers and strings, and string results. The evaluator's `supportedFunctions` gains exactly these names (`helper_sheet_test` and `square_highlight_test` keep their own, unchanged, sets). Add a test for a sheet name with an escaped apostrophe (`'It''s'!A1`) and fix the tokenizer if it fails.

- [ ] **Step 1: Write failing tests** in `formula_eval_test.dart`: `CHOOSE(2,"a","b")='b'`; `IF(1=1,5,MOD(1,0))=5` (the unselected branch is not evaluated); `WEEKDAY(61)=5` (Thursday, 1 March 1900); `WEEKDAY(45000)` equals `DateTime` based Sunday=1 for a 2023 date; `ADDRESS(ROW(B7),COLUMN(B7),4)='B7'` and for a sheet-qualified ref; `ADDRESS(1,28,4)='AB1'`; `IF(1<0,"",2)=2`; `CHOOSE(9,...)` errors.
- [ ] **Step 2: Run** `dart test test/support/formula_eval_test.dart`; expected FAIL.
- [ ] **Step 3: Implement** in the evaluator; reuse the existing column-letter helper. Do not loosen existing unsupported-function failures.
- [ ] **Step 4: Run** `dart test test/support test/helper test/square`; expected PASS.
- [ ] **Step 5: Commit** `test(ZOD-XLS-005): evaluator support for CHOOSE, WEEKDAY, ADDRESS, ROW, COLUMN`.

### Task 3: Layout and text

**Files:**
- Create: `lib/src/cell_list/cell_list_layout.dart`, `lib/src/cell_list/cell_list_text.dart`
- Modify: `lib/shared_export_xlsx.dart` (exports)
- Test: `test/cell_list/cell_list_layout_test.dart`

**Interfaces:**
- Produces: `enum CellListColumn` and `abstract final class CellListLayout` as in the contract table; `final class CellListText` (const constructor, English defaults, like `SquareSheetText`) with: `headerNumber`, `headerSquare`, `headerSquareRoot`, `headerDate`, `headerWeekday`, `headerTime`, `headerRing`, `headerAngle`, `headerDirection`, `headerHighlight`, `headerPosition`; `weekdays` (`List<String>`, seven, Sunday first, asserted length 7; written to the label cells, D10); `directions` (`List<String>`, eight, west first, asserted length 8); `directionBetween` (`Between the axes and the diagonals`); `directionCenter` (`Center`); `highlightAxis` (`Axis`), `highlightDiagonal` (`Diagonal`), `highlightEighth` (`Eighth`).

- [ ] **Step 1: Write failing tests**: label rows and `labelColumn` (D10): `labelColumn` is 11 (K) for numbers and dates and 12 (L) for date-and-time; column lists per mode (D8, exact order); `columnNumber` throws for `square` in dates mode; `rowOf(0)=2`, `rowOf(3720)=3722`; `dataRange(SquareMode.numbers, 61)` is `A1:H3722`, dates mode 61 is `A1:H3722`, date-and-time `A1:I3722` (the column counts are 8, 8, 9); `CellListText` rejects a `weekdays` list that is not 7 long.
- [ ] **Step 2: Run** `dart test test/cell_list`; expected FAIL.
- [ ] **Step 3: Implement** the signatures.
- [ ] **Step 4: Run** the same; PASS.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-005): Cell list layout and texts`.

### Task 4: `buildCellListSheet`

**Files:**
- Create: `lib/src/cell_list/cell_list_sheet.dart`
- Modify: `lib/shared_export_xlsx.dart`
- Test: `test/cell_list/cell_list_sheet_test.dart`

**Interfaces:**
- Consumes: `SquareSheetInput` (mode, size, anchor, stepHours), `SquareLayout.cellRef(size, k, absolute: true)`, `HelperLayout.ref(HelperColumn.*, k, absolute: true)`, `quoteSheetName`, `XlsxTextFormula`, the writer primitives of Task 1.
- Produces: `XlsxSheet buildCellListSheet(SquareSheetInput input, {CellListText text = const CellListText(), String sheetName = 'Cell list', String squareSheetName = 'Square', bool rightToLeft = false})`. Throws `ArgumentError` when `sheetName` equals `squareSheetName` or `Helper` (case-insensitive).

Formulas per row `r = CellListLayout.rowOf(k)`, with `S` = the quoted absolute Square ref of step `k`, `H(c)` = the absolute Helper ref (column `c`, step `k`), `N` = this row's Number cell:

| Column | Formula |
|---|---|
| Number (numbers) | `S` |
| Number (dates) | `H(k)+1` |
| Square | `N*N` (numbers only; style normal) |
| Square root | `IF(N<0,"",SQRT(N))` always (D6); numeric cell when N ≥ 0 at export, `XlsxTextFormula` with empty cache otherwise; style `rootNumber` |
| Date | dates mode `S`, date-and-time mode `INT(S)`; style `XlsxStyle.date` |
| Weekday | `CHOOSE(WEEKDAY(S),$K$2,…,$K$8)` (label cells, D10) |
| Time | `MOD(S,1)`; style `time` |
| Ring | `H(ring)` |
| Angle | `H(angle)` |
| Direction | `IF(H(ring)=0,$K$18,IF(MOD(H(index),H(ring))=0,CHOOSE(H(index)/H(ring)+1,$K$9,…,$K$16),$K$17))` |
| Highlight | `IF(H(blue),$K$19,IF(H(yellow),$K$20,IF(H(gray),$K$21,"")))` |
| Position | `ADDRESS(ROW(S),COLUMN(S),4)` |

The only string literal in a formula is the empty `""`. The label column is `CellListLayout.labelColumn(mode)`; the `$K$` in the table stands for `$<label column letter>$`: K for numbers and dates, L for date-and-time. A code comment in the builder says the labels are safe only because the sort range is the table. The label block is written from `CellListText` and its column hidden. The header row uses `XlsxStyle.headerLabel`; `freezeHeaderRow()`, `setAutoFilter(CellListLayout.dataRange(...))` and `rightToLeft` are applied. Column widths set per column (text columns wider). Cached values: numbers from `SquareSheetInput.anchor`/`stepHours` exactly as `buildSquareSheet` computes them (`anchor + k`, `anchor + k*step/24`); ring, angle, direction and highlight from `spiralCell(k+1)`, `CompassDirection.atAngle`, `classifyHighlight`; weekday from the serial arithmetic of the Task 2 evaluator; position from `SquareLayout`.

- [ ] **Step 1: Write failing tests** (one group per mode, sizes 9 and 61; helper functions in `test/support/` evaluate a workbook through `workbook_eval.dart`):
  1. every formula cell's recomputed value equals its cached value (numbers, dates, date-and-time; sizes 9 and 61);
  2. column set and order per mode, header texts, `'Square'` and `'Square root'` absent in dates modes;
  3. numbers mode k=8 (n=9): square `81`, root `3`, ring 1, angle `315`, direction `south-west`; k=0 row: ring 0, direction "Center", highlight empty; one row on a 22.5° cell has direction "Between…" and highlight "Eighth";
  4. changing the Anchor to 100 (numbers) re-evaluates: Number, Square, Root change; Ring, Angle, Direction, Highlight, Position do not (EX-11); same for a dates anchor (Date and Weekday change, geometry does not);
  5. numbers file exported with anchor 1, re-evaluated through `WorkbookEval` with an `overrides` entry `Anchor = -50` (and separately `Anchor = 100`): no `FormulaError` anywhere, root empty where N is negative, squares computed; a file exported with a negative anchor has the same formula text;
  6. weekday of every row in dates mode matches `DateTime` for an anchor far from 1900; in date-and-time mode, for step 4 and one other step, `round(MOD(S,1)*1440)` equals the expected minute of day and `abs(MOD(S,1)*1440 - round(...)) < 1e-6`;
  7. sorting safety: every reference in every formula either is sheet-qualified or `$`-absolute, or is the row's own Number cell (parse the formulas, assert no relative ref to another row);
  8. XML: `<pane` with `activePane="bottomLeft"`, `<autoFilter ref="A1:H3722"`, `rightToLeft="1"` only when requested; allow-list: per mode the set of functions used equals the exact expected set, a subset of `{IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW, CHOOSE, WEEKDAY, ADDRESS, ROW, COLUMN}`;
  8c. date-and-time formulas contain `$L$2` and no `$K$`; numbers and dates formulas contain `$K$` and no `$L$`;
  8b. an English and a translated `CellListText` (same `sheetName` and `squareSheetName` in both builds) give byte-identical formula XML and different label-cell text; the label column is hidden and lies outside the AutoFilter range;
  10. size 3 in each mode: every formula's recomputed value equals its cached value, the label cells in rows 11 to 21 exist and are hidden, and neither the sheet dimension nor the AutoFilter range (`A1:H10`) covers them as table;
  9. a Square sheet named `Square plan` and `A1` is quoted correctly in every ref (an apostrophe name is covered by the Task 1 and 2 unit tests); same name for both sheets throws.
- [ ] **Step 2: Run** `dart test test/cell_list/cell_list_sheet_test.dart`; expected FAIL (undefined builder).
- [ ] **Step 3: Implement** `buildCellListSheet` and its private per-column writers (one small function per column group). Build the weekday and direction `CHOOSE` literals once per call.
- [ ] **Step 4: Run** `dart test test/cell_list` then `dart test` (whole package, one process); expected all PASS. Record the 61×61 build time.
- [ ] **Step 5: Commit** `feat(ZOD-XLS-005): the Cell list sheet`.

### Task 5: File for LibreOffice, and the live-anchor check

**Files:**
- Create: `test/cell_list/write_cell_list_file_test.dart` (mirror `test/square/write_square_file_test.dart`: assemble Square + Cell list + Helper into one workbook and write it to the scratchpad / `build/` only when an environment variable asks, as the existing writers do)
- Test: same file asserts the workbook builds, reopens through `archive_import`, and the sheet order is Square, Cell list, Helper (hidden last).

- [ ] **Step 1: Write the test.** It is an artifact-writing test with no red phase; it asserts the workbook builds and reopens.
- [ ] **Step 2: Build one file per mode** (9×9 dates, 9×9 numbers, 9×9 date-and-time with RTL, and a 61×61 numbers file) and open each in LibreOffice headless: convert to PDF/CSV and check that the CSV of `Cell list` equals the cached values; change the Anchor in a copy (edit the `Square` anchor cell value in the unzipped XML and reconvert with the always-recalculate LibreOffice profile used for ZOD-XLS-003; first run a control without recalculation and show the values stay stale, so the check proves recalculation) and confirm Number, Square and Root change in the numbers file and Date and Weekday in the date files while Ring, Angle, Direction, Highlight, Position stay. Record exact commands and results in PROGRESS.
- [ ] **Step 3: Owner checklist** (not blocking): in Excel and Google Sheets sort only through the filter arrows (a manual select-all sort would also move the hidden label column), and confirm the frozen header, filter, sort by Ring, sort by Number descending (all formulas still correct), RTL flip, and that no `Repair` prompt appears.
- [ ] **Step 4: Commit** `test(ZOD-XLS-005): write the Cell list file for the LibreOffice check`.

### Task 6: Documentation

**Files:**
- Modify: `docs/development/excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md` (Status, criteria ticked only where verified, notes resolved), `docs/development/TASKS.md` (status row), `docs/PROGRESS.md` (Completed/Current Task, Technical Decisions D1 to D10, Verification with commands and the head commit, Git State), the ZOD-XLS-012 task file (add the new functions and the division operator to the allow-list note) and the ZOD-XLS-016 task file (RTL flag and the new `CellListText` strings).
- Do not rewrite acceptance criteria or requirements.

- [ ] **Step 1**: after the independent whole-branch review and full verification, update the documents above, with the Excel and Google Sheets checks recorded as pending the owner.
- [ ] **Step 2**: commit `docs(ZOD-XLS-005): status, verification record, decisions`, push, open the PR, then `docs(ZOD-XLS-005): record PR link`.

## Verification (end of task)

`flutter analyze` (no issues), `dart format --set-exit-if-changed .`, `flutter test` for `packages/shared_export_xlsx` (all green, counts recorded), `dart test test/architecture` from the repo root, the LibreOffice conversions of Task 5, and the 61×61 build time. Static analysis and tests also run for packages that depend on `shared_export_xlsx` (none today besides it; confirmed by `grep` of the pubspecs).

## Acceptance mapping

| Criterion | Evidence |
|---|---|
| Square and root are live formulas; changing the Anchor updates this sheet | Task 4 tests 1 and 4; Task 5 LibreOffice copy with a changed Anchor |
| Header frozen; filter and sort work in Excel | Task 4 test 7 and 8 on the host (pane, autoFilter, sort-safe references); Excel itself pending the owner |
| A Hebrew export is laid out right-to-left | Task 4 test 8 and Task 5 (sheet-level `rightToLeft`); end to end after ZOD-XLS-016 wires the language |

## Plan review

### Round 1 (verdict: needs user decision; corrections applied)

- **C1 (Critical), wrong test runner and paths:** applied. Flutter package, runner stated once in Global Constraints, `test/architecture` run from the repo root in Verification.
- **I1 (Important), guarded root only for a negative export:** applied. The guard is always written (D6); tests re-evaluate with `Anchor = -50` and `100`.
- **I2 (Important), stale caches in the LibreOffice check:** applied. Always-recalculate profile plus a stale control (Task 5).
- **I3 (Important), wrong allow-list statements:** applied. `supportedFunctions` wording, exact per-mode expected set (Task 2, Task 4 test 8).
- **M1 to M4 (Minor):** applied (`activePane`, the minute-of-day check, the apostrophe sheet name case, the vacuous red phase of Task 5).
- **D-A (needs a decision), localized text inside formulas vs ZOD-XLS-016:** resolved to label cells; applied as D10 (hidden label column, formulas byte-identical across languages).
- **D-B (needs a decision), extending the allow-list:** resolved to extend it (CHOOSE, WEEKDAY, ADDRESS, ROW, COLUMN); recorded in Global Constraints and Task 6 updates the ZOD-XLS-012 note.
- The numbers-mode-only square and root and the Direction labels are Decisions 1 and 2.
- Open items: none.

### Round 2 (verdict: approve after corrections; all applied; no user decision needed)

- **I1 (Important), label column letter off by one:** applied. `labelColumn(mode)` is `columns(mode).length + 3` (K for numbers and dates, L for date-and-time), with tests on the letter and on `$L$2` / `$K$`.
- **I2 (Important), small grids put label rows below the data:** applied. D10 states it; Task 4 test 10 covers a 3×3 grid in each mode.
- **M1 to M5 (Minor):** applied (division and `+` in the operator list and in the ZOD-XLS-012 note, D9/D10 order and Task 6 range, same sheet names in the byte-identical test, sort-through-the-filter-arrows note and code comment, a lazy-`IF` evaluator test).
- Two rounds are used; no third round. Open items: none. A translated Square sheet name would make formulas differ by that name; ZOD-XLS-016 resolves it (the Square name stays `Square` per its own note).

## Implementation notes

- The Time column is `MOD(M,1440)/1440` with `M = INT(INT(S*86400+0.5)/60)`, not `MOD(S,1)`: LibreOffice truncates `hh:mm` and `MOD(S,1)` of `46383.25 + 4/24` is 09:59:59.9999998. In date-and-time mode the Date and Day columns use the same `M` (`INT(M/1440)`), so a sub-minute anchor cannot show `00:00` on the previous day. Only `INT`, `MOD` and arithmetic are used.
- `CellListText` is not a const constructor and throws `ArgumentError` for a wrong-length list; the label groups live in one table, `CellListLayout.labelGroups`.
- Record and verification: `docs/spikes/ZOD-XLS-005-cell-list-sheet.md` and the PROGRESS Verification entry.
