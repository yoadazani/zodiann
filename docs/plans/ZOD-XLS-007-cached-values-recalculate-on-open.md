# ZOD-XLS-007 Cached values and recalculate-on-open flag: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the guarantee of EX-15 a verified property of the whole exported workbook: every formula cell carries its formula and an exact cached result, a recalculation changes none of them, and the file is flagged `fullCalcOnLoad`. To test the whole workbook there must be one function that builds it, so this task also adds the workbook assembler (Square, Cell list, Details, Helper hidden last), which closes the sheet-order criterion left open by ZOD-XLS-006.

**Architecture:** In `packages/shared_export_xlsx`. The writer already writes `<f>` and `<v>` together (`XlsxFormula`, `XlsxBoolFormula`, `XlsxTextFormula` require `cached`) and `XlsxWorkbook` already writes `<calcPr calcId="191029" fullCalcOnLoad="1"/>` by default. So the production change is small: one new `buildExportWorkbook(...)` (folder `lib/src/export/`) that fixes the sheet order, the defined names and the flag. Most of the work is the audit: tests that read the written XML and recompute every formula from its text with the strict test evaluator, then compare to the cache.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-15, EX-16, EX-8, EX-10, L-15, L-16, T-EX-5, Appendix E. Task file: `docs/development/excel-export/ZOD-XLS-007-implement-cached-values-recalculate-on-open-flag.md`. Neighbours: ZOD-XLS-006 (its sheet-order criterion waits for this assembler), ZOD-XLS-001 spike findings (LibreOffice does not recalculate on load by default; the writer's `fullCalcOnLoad`), ZOD-XLS-010/011 (the consumers of the assembled bytes), ZOD-XLS-012 (the formula allow-list audit, kept separate), ZOD-XLS-016 (translations and right-to-left, passed through the assembler).

## Global Constraints

- **EX-15:** every formula cell has its exact cached value and the workbook is flagged for recalculation on open. Acceptance criteria in the task file are not changed.
- **EX-16:** this task adds no formula and no function. The allow-list audit stays with ZOD-XLS-012.
- **L-16 / ZOD-XLS-016:** the assembler passes sheet names and texts through; formulas and defined names stay byte-identical in every language. No translation is added here.
- Build only through the package writer; `lib/` stays pure Dart; no URL literal outside `namespaces.dart`; no new dependency; `test/architecture` stays green.
- Runner (Flutter package, from `packages/shared_export_xlsx`): `../../.fvm/flutter_sdk/bin/flutter test <path>`, `../../.fvm/flutter_sdk/bin/flutter analyze`, `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`; from the repo root `.fvm/flutter_sdk/bin/dart test test/architecture`. Call the pinned SDK by path (the `fvm` launcher swallows exit codes); one test process at a time (low memory).
- Excel and Google Sheets checks (the owner's half of T-EX-5) stay pending the owner and do not block the merge, as for ZOD-XLS-001 to 006.

## Decisions made in this plan

1. **D1: "recalculation leaves the cached values unchanged" is evaluated at the export moment.** Two kinds of formula read the clock: today's cell and position on the Details sheet (cache computed from `exportedAt`) and the Square's today conditional format (not a cell, no cache). A spreadsheet opened later recalculates today's cell to the new day, which is the intended live behaviour (EX-13), not a stale cache. The audit therefore evaluates every formula with `now = exportedAt` and expects equality; the file is never claimed to be time-invariant. This is recorded in the task notes and the spike note so T-EX-5 is read the same way by the owner's three-app check (open the file the day it is exported, or compare with the clock in mind).
2. **D2: the assembler lives in this task.** No other task in `excel-export/` owns it (ZOD-XLS-010 and 011 consume bytes; ZOD-XLS-006 D9 deferred it). It is the smallest unit that lets the audit and the sheet-order criterion run on the real workbook, and the three consumers need it anyway. Scope is fixed: order, defined names, flag, pass-through of names, texts and direction. No file naming (ZOD-XLS-008), no isolate or timing (ZOD-XLS-009), no file writing (ZOD-XLS-011).
3. **D3: signature.** `XlsxWorkbook buildExportWorkbook(SquareSheetInput input, {required DateTime exportedAt, SquareSheetText squareText, CellListText? cellListText, DetailsSheetText detailsText, String squareSheetName = 'Square', String cellListSheetName = CellListLayout.sheetName, String detailsSheetName = DetailsLayout.sheetName, bool rightToLeft = false})`. It returns the workbook (not bytes) so callers and tests can inspect sheets; `.build()` gives the bytes. Defaults match each builder's own defaults; the real values come from ZOD-XLS-016. `fullCalcOnLoad` is always on and is not a parameter.
4. **D4: right-to-left follows ZOD-XLS-005/006.** `rightToLeft` goes to the Cell list and Details only; the Square and the Helper stay left to right (ZOD-XLS-016: the Square grid is LTR always).
5. **D5: the audit is test-only.** No production "verify" pass runs at export time (it would cost the 3-second budget of ZOD-XLS-009 for no user value; the cache comes from `gann_core` and the invariant is proven by tests across modes and sizes).
6. **D6: audit matrix.** Numbers 9×9, dates 9×9, date-and-time 9×9 with step 6, dates 61×61 (largest), numbers 3×3 (smallest), and dates 9×9 with an `exportedAt` before the anchor and one after the last block (Details "Not in this square" text cache). The 61×61 case runs once and must stay within a normal test time; if the evaluator is too slow there, a 31×31 case replaces it and the plan notes why.

## Review Focus

1. A formula cell with no cache, or a cache of the wrong type (`t="str"` text, `t="b"` Boolean, plain number), on any of the four sheets.
2. A cache that differs from the recomputed value at the export moment (including float edges in the date-and-time step).
3. Whether the audit really walks every cell of every sheet (no sheet skipped, the hidden Helper included) and fails when a cache is tampered with (mutation test).
4. The assembler: order, hidden Helper last, defined names `Anchor` (and `StepHours` in date-and-time only), flag present, deterministic bytes, name-collision errors surface unchanged.
5. D1: that no acceptance criterion is weakened by the export-moment reading, and that the Square sheet's volatile conditional format is not mistaken for a cached value.

## Execution method

Sequential, native (`executing-plans`). The tasks share the assembler and the workbook evaluator in order; nothing is genuinely independent.

---

### Task 1: The assembler `buildExportWorkbook`

**Files:**
- Create: `lib/src/export/export_workbook.dart`; export it from `lib/shared_export_xlsx.dart`
- Test: `test/export/export_workbook_test.dart`

**Interfaces:**
- Consumes: `buildSquareSheet` (`SquareSheet.sheet`, `.definedNames`), `buildCellListSheet`, `buildDetailsSheet`, `buildHelperSheet`, `XlsxWorkbook`, `SquareSheetInput`.
- Produces: `buildExportWorkbook` as in D3.

- [ ] **Step 1: Write failing tests:** (1) the visible sheets are Square, Cell list, Details, then the hidden Helper; the first is the active tab; (2) `definedNames` equals the Square sheet's (`Anchor`; plus `StepHours` in date-and-time only; none other); (3) the written `workbook.xml` has `calcPr` with `fullCalcOnLoad="1"`; (4) two builds of the same input and `exportedAt` give identical bytes, and `ZipDecoder` with `verify: true` reopens them with every part parsing as XML; (5) renamed sheets (`squareSheetName: 'Cuadrado'`, etc.) flow into the formulas that reference them and into `definedNames`; (6) a name collision (Details named like the Helper) throws the builder's own `ArgumentError`; (7) `rightToLeft: true` sets it on Cell list and Details only (read from the written sheet XML), not on the Square or the Helper.
- [ ] **Step 2: Run** `flutter test test/export/export_workbook_test.dart`; expected FAIL (no such function).
- [ ] **Step 3: Implement** it: build the Square first (its `definedNames` feed the workbook), then add Cell list, Details, Helper in that order. Read each builder's current signature before wiring (they take `squareSheetName`, `cellListSheetName`, `text`, `rightToLeft` as documented in their doc comments).
- [ ] **Step 4: Run** the test; expected PASS. Then run `flutter test test/ooxml test/square test/cell_list test/details test/helper`; expected PASS (no regression).
- [ ] **Step 5: Commit** `feat(ZOD-XLS-007): the export workbook assembler`.

### Task 2: Workbook-level evaluation support in the tests

**Files:**
- Modify: `test/support/workbook_eval.dart` (add a constructor or factory that takes an `XlsxWorkbook` and derives `names` from its `definedNames`)
- Test: `test/support/workbook_eval_test.dart` (new)

**Interfaces:**
- Produces: `WorkbookEval.ofWorkbook(XlsxWorkbook, {required num now, Map<String, num> overrides})`, plus a helper that lists every cell `(sheet, ref, Written)` of every sheet (`readCells` per sheet, the hidden Helper included).

- [ ] **Step 1: Write failing tests** on a small hand-built workbook: names resolve (`Square!$E$10` style references parse into `(sheet, ref)`, including a quoted sheet name); the cell lister returns cells of hidden sheets; an override replaces the Anchor.
- [ ] **Step 2: Run**; expected FAIL.
- [ ] **Step 3: Implement** the factory and lister (parse `'Sheet name'!$A$1` and `Sheet!$A$1`; strip `$`).
- [ ] **Step 4: Run** `flutter test test/support`; expected PASS.
- [ ] **Step 5: Commit** `test(ZOD-XLS-007): evaluate a whole workbook in the tests`.

### Task 3: The cache audit (EX-15, T-EX-5 automated half)

**Files:**
- Create: `test/export/cached_values_audit_test.dart`

**Interfaces:**
- Consumes: Task 1 and 2.

- [ ] **Step 1: Write the audit and its tests** for each case in D6, on the written XML of `buildExportWorkbook(...).sheets`:
  1. **Structure:** every `<c>` that has `<f>` also has a non-empty `<v>` (an empty text result is `<v></v>` with `t="str"`, allowed); the type attribute matches the evaluated result (`str` for text, `b` for Boolean, none for number); no `<f>` cell lacks the cache. Count formula cells per sheet and assert the count is above zero for Square, Cell list, Details (dates and date-and-time) and the Helper, so an empty walk cannot pass.
  2. **Recalculation leaves caches unchanged:** evaluate every formula cell of every sheet with the strict evaluator at `now = excelSerial(exportedAt)` (D1) and assert it equals the cache (numbers within exact equality where the existing per-sheet tests use exact equality, otherwise the same tolerance they use; Booleans and texts exact). The failure message names sheet, cell, formula, cache and recomputed value.
  3. **Live anchor, same audit moved:** with the Anchor overridden to another valid value, the recomputed values differ from the caches in the expected cells only (Square grid, Cell list values, Details anchor and today), and a recalculation of those cells equals what the app computes for that anchor for a sampled set (one dates cell: `Anchor + k` days). This shows the caches are the anchor's, not constants.
  4. **Naive preview:** read each visible sheet as a viewer that ignores `<f>` (take `<v>` or the inline string only): the Square centre shows the anchor; the cell at spiral step `k` shows `anchor + k` (days, or `k*step/24`) as the app's own grid value; the Cell list's number column and the Details anchor, size and creation date read correctly; no visible cell is blank where a formula exists.
  5. **Mutation check:** change one cached `<v>` in the written XML (a copy of the bytes), rerun the audit comparison, and assert it reports exactly that cell. This proves the audit can fail.
- [ ] **Step 2: Run** `flutter test test/export/cached_values_audit_test.dart`; expected FAIL where an assertion is not yet met and PASS for those that the existing writer already satisfies. Any real mismatch found is a defect in a sheet builder: fix it test-first in that builder, record it as a finding in the spike note, and do not weaken the audit.
- [ ] **Step 3: Fix** only what Step 2 proves wrong.
- [ ] **Step 4: Run** the audit, then the whole package `flutter test`; expected PASS.
- [ ] **Step 5: Commit** `test(ZOD-XLS-007): audit every cached value against its formula`.

### Task 4: The flag, unit level and spike-workbook level

**Files:**
- Modify (only if missing): `test/export/export_workbook_test.dart` (the flag test is in Task 1)

- [ ] **Step 1:** confirm the existing tests (`workbook_test.dart`, `spike_workbook_test.dart`) already pin `fullCalcOnLoad="1"` as the default and `false` omitting it; do not duplicate them. Assert in the assembler test that the flag cannot be turned off through `buildExportWorkbook` (there is no parameter; the test reads the XML).
- [ ] **Step 2:** if a gap shows, add the one missing test; otherwise no commit.

### Task 5: File for the LibreOffice check, and the live check

**Files:**
- Create: `test/export/write_export_file_test.dart` (mirror `write_details_file_test.dart`: calls `buildExportWorkbook`, writes only when `ZODIANN_XLSX_EXPORT_OUT` names a path; mode, size, anchor, step and `exportedAt` through environment variables)

- [ ] **Step 1: Write the test** (an artifact-writing test; a default test asserts the order and that the workbook reopens, as in the Details file test).
- [ ] **Step 2: Build** four files (dates 9×9, date-and-time 9×9 step 6, numbers 9×9, dates 61×61), each with `exportedAt` equal to the day of the check. Convert every sheet, the hidden Helper included, to CSV in LibreOffice headless twice with the profiles used for ZOD-XLS-003 and 006 (never-recalculate: shows the caches; always-recalculate), compare per sheet, and confirm identical output. Also open each file once and confirm no repair prompt or error value (`#NAME?`, `#REF!`, `#VALUE!`) appears. The commands and the profile setup are those of `docs/spikes/ZOD-XLS-006-details-sheet.md`; reuse them, do not reinvent.
- [ ] **Step 3: Owner checklist** (not blocking): Excel, Google Sheets and LibreOffice open the file with no error and no repair prompt; with the clock at the export day, nothing visibly changes after open (T-EX-5); previewing the file in a viewer that does not calculate (a file-manager or mail preview) shows the values.
- [ ] **Step 4: Commit** `test(ZOD-XLS-007): write the export file for the LibreOffice check`.

### Task 6: Documentation

**Files:**
- Create: `docs/spikes/ZOD-XLS-007-cached-values.md` (findings, LibreOffice results, D1 reading of T-EX-5)
- Modify: `docs/development/excel-export/ZOD-XLS-007-implement-cached-values-recalculate-on-open-flag.md` (Status, criteria ticked only where verified, notes: the assembler, D1), `docs/development/TASKS.md` (status row), `docs/development/excel-export/ZOD-XLS-006-implement-the-details-sheet.md` (the sheet-order criterion, now verified on the real assembler, with the TASKS row), `docs/development/excel-export/ZOD-XLS-010-...md` and `ZOD-XLS-016-...md` (a note: the assembler exists and takes the translations), `docs/PROGRESS.md`.
- Do not rewrite acceptance criteria.

- [ ] **Step 1:** after the independent whole-branch review and full verification, update the documents above, with the Excel and Google Sheets checks pending the owner (criterion 1 stays open for the three-app half until the owner reports; criterion 2 is closed by the naive-preview test).
- [ ] **Step 2:** commit `docs(ZOD-XLS-007): status, verification record, decisions`, push, open the PR, then `docs(ZOD-XLS-007): record PR link`.

## Verification (end of task)

`flutter analyze` (no issues), `dart format --set-exit-if-changed .`, `flutter test` for `packages/shared_export_xlsx` (counts recorded), `dart test test/architecture` from the repo root, the LibreOffice conversions of Task 5.

## Acceptance mapping

| Criterion | Evidence |
|---|---|
| T-EX-5: opens in Excel, LibreOffice and Google Sheets with no errors; recalculation leaves cached values unchanged | Task 3 (strict recalculation of every formula equals the cache, at the export moment, D1) and Task 5 (LibreOffice, both profiles, identical output, no error values). Excel and Google Sheets: owner checklist, pending |
| A naive preview that does not execute formulas still shows correct-looking values | Task 3 test 4 (viewer reading `<v>` only) and test 1 (every formula cell has a cache) |
| (ZOD-XLS-006) sheet order Square, Cell list, Details | Task 1 test 1 on the real assembler |

## Risks

- **Evaluator speed at 61×61:** about 3,700 cells times five formula columns; if slow, D6's fallback applies.
- **A latent cache mismatch** in an earlier sheet shows up here for the first time because this is the first whole-workbook comparison; Task 3 Step 2 handles it test-first.
- **Reading of T-EX-5 (D1):** a reviewer or the owner may expect time-invariance; the plan states and records why that cannot hold for `NOW()` cells.
