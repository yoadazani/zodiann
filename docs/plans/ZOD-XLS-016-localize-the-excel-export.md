# ZOD-XLS-016 Localize the Excel Export Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax. No task is independent enough for subagents: Tasks 2 to 4 share the one `XlsxExportText` type and the same ARB keys.

**Goal:** An export made while the app is in Hebrew has Hebrew sheet names, headers and notes and right-to-left Cell list and Details sheets, while its formulas, defined names and the Square grid stay as in the English export (only the sheet-name tokens inside formulas follow the translated names, D2). The Cell list CSV takes the same Hebrew headers.

**Architecture:** `shared_export_xlsx` already takes every visible string as data (`SquareSheetText`, `CellListText`, `DetailsSheetText`, three sheet names, `rightToLeft`); it stays free of `shared_ui` (answers the ZOD-L10-001 note: the caller passes the strings). The app gets one mapper, `XlsxExportText exportTextFor(ZodiannLocalizations l)`, that fills those objects from ARB strings, and `ExportController` passes it to the xlsx builder and the cell-list CSV builder. New ARB keys (English and Hebrew) cover only the strings no existing key already holds.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK called by path, see memory "FVM launcher swallows exit codes"), `gen-l10n` in `packages/shared_ui`, Riverpod 3.5.0.

**Spec:** `assets/zodiann-specification.md` L-15, L-16, L-17 (lines 590 to 592), EX-16 (formulas in standard English syntax); task file `docs/development/excel-export/ZOD-XLS-016-localize-the-excel-export-sheet-names-headers-notes-direction.md`.

## Global Constraints

- Formulas are written in standard English function syntax and are the same in every language; defined names `Anchor` and `StepHours` and the sheet `Helper` (and its headers: hidden, formula-facing) stay English (L-15, L-17).
- The Square sheet's grid is left to right in every language (ZOD-SQR-016, SQ-21); only the Cell list and the Details sheet follow the language's direction (L-16).
- Visible strings go through ARB files in English and Hebrew (L-8). English output must stay byte-identical to today's.
- `shared_export_xlsx` gets no new dependency and imports no feature package. Heavy work stays in `Isolate.run` with plain-data arguments (ARCH-1): the text objects are strings, lists and a bool, so they cross the isolate.
- Excel limits: a sheet name is 1 to 31 characters, without `\ / ? * [ ] :`; a data-validation title is at most 32 characters and a message at most 255 (the package already throws otherwise).
- No commit or push to `main`; no new dependency; no change to the formulas' construction.

## Decisions (D)

- **D1 Export language:** the app language at the tap, i.e. the `ZodiannLocalizations l` the controller already receives (`l.localeName`); Hebrew means `localeName.startsWith('he')`, as the crossings export decides. A language change during an export leaves that export as it was.
- **D2 Sheet names are translated, and the criterion 2 reading (owner decision, 2026-12-29):** Square, Cell list and Details get translated names (criterion 1, L-15); the Helper stays `Helper`. The Cell list's and the Details sheet's formulas contain the Square sheet's name (and Details' also the Cell list's), and the defined names' targets contain the Square sheet's name, so those tokens follow the translation. Criterion 2 is therefore tested as: after replacing the translated sheet names by the English ones, every formula, every conditional-format and validation formula and every defined name is byte-identical between the English and the Hebrew export; and the Square sheet's own formulas are byte-identical with no replacement. The task file's criterion 2 gets this reading written beside it (Task 5).
- **D3 One bundle:** `XlsxExportText` (app side, `apps/astro_mobile/lib/src/export/xlsx_export_text.dart`) holds `squareText`, `cellListText`, `detailsText`, `squareSheetName`, `cellListSheetName`, `detailsSheetName`, `rightToLeft`. The package's builder signatures do not change.
- **D4 Reuse before new keys:** a package field reuses an existing key when the English text is identical and the meaning the same; the rest get new `xls...` keys. Reuse table: modes `squareModeLabel/Numbers/Dates/DateTime`; `squareAnchorLabel`; legend `squareLegendAxis/AxisAngles/Diagonal/DiagonalAngles/Eighth/EighthAngles/Center/Today/AngleRule` (the same text as the Details angle rule); compass `directionWest` to `directionSouthWest` in `CellListText.directions` order; `directionCenter` from `tagCenter`; highlights `tagAxis/tagDiag/tagEighth`; between `squareDirectionBetween`; disclaimer `aboutNotAdviceText` (the Details sheet's text already is that sentence); `squareDetailsRoot`, `squareDetailsRing`, `squareDetailsAngle` for the Cell list headers of the same words. New keys, all prefixed `xls`: the three sheet names; the other Cell list headers (Number, Square, Date, Day, Time, Direction, Highlight, Position); the seven weekday names; the Square sheet's size label, step label, hint, input prompt, validation title and four errors; the Details labels, the two "today" texts, the spiral-direction sentence and the reading note. The implementer lists each package field against its key in the mapper's doc comment.
- **D5 English parity:** the English ARB values equal the package defaults character for character (they are the same sentences), checked by a test, so the English export does not change.
- **D6 CSV:** the cell-list CSV takes `exportTextFor(l).cellListText`, so its headers and labels follow the language; its dates stay ISO and its numbers invariant (ZOD-XLS-014 D5).
- **D7 Hebrew copy:** the Hebrew strings are drafted by the implementer and flagged for the owner's review (open item 1); formulas and tests do not depend on their wording, only on the limits above.

## Review Focus

1. A translated sheet name that Excel rejects (over 31 characters, a forbidden character, a duplicate of another sheet's name ignoring case, or equal to `Helper`) turns the export into the generic error: test every name in both languages against the limits and against each other.
2. A Hebrew sheet name inside a formula must be quoted, and a name with an apostrophe must double it: test the references the Cell list, Details and the defined names carry, with a name containing `'`.
3. A translated label that begins with `=`, `+`, `-` or `@` would be read as a formula: test that no string of the text objects (both languages) starts with one of them.
4. Mixed-direction text (Latin words, `°`, `×`, `÷`, numbers) inside Hebrew cells and the Square sheet's grid staying left to right: test the Square sheet has no `rightToLeft` and the other two have it in Hebrew only; check reading order by eye in LibreOffice.
5. A language change while an export runs, and the CSV: test that the file built is in the language of the tap and that the Hebrew CSV header row is Hebrew.

## File structure

| File | Change |
|---|---|
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` | add the `xls...` keys (D4), with `@` descriptions as the file does; regenerate (`gen-l10n`) |
| `apps/astro_mobile/lib/src/export/xlsx_export_text.dart` | new: `XlsxExportText`, `exportTextFor(ZodiannLocalizations)` |
| `apps/astro_mobile/lib/src/export/export_controller.dart` | `ExportBuilder` and `CellListCsvBuilder` typedefs take the text; `run` and `runCellListCsv` pass `exportTextFor(l)` |
| `apps/astro_mobile/test/export/xlsx_export_text_test.dart` | new: D5 parity, limits, Review Focus 1 and 3 |
| `apps/astro_mobile/test/export/localized_export_test.dart` | new: criterion 1 and 2 on a real workbook, Review Focus 2 and 4 |
| `apps/astro_mobile/test/export/export_controller_test.dart` (existing; adjust the overrides) | language of the tap reaches both builders, Review Focus 5 |
| `docs/development/...XLS-016...md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status, criterion reading, evidence (Task 5) |

## Task 1: ARB strings

**Files:** modify both ARB files; regenerated files under `packages/shared_ui/lib/l10n/`; test: the existing ARB key-parity test (find it with `grep -rl "app_he.arb" packages/shared_ui/test`).

**Interfaces:** Produces `ZodiannLocalizations.xlsSheetSquare`, `xlsSheetCellList`, `xlsSheetDetails`, `xlsCell...` headers, `xlsWeekday0` to `xlsWeekday6` (Sunday first), `xlsSquare...` and `xlsDetails...` strings, as D4 lists them; the exact names are the implementer's, chosen once here and used unchanged in Tasks 2 and 3.

- [ ] **Step 1:** Run the ARB parity test first and note it passes (baseline).
- [ ] **Step 2:** Add the English keys with the package defaults' exact text (copy from `SquareSheetText`, `CellListText`, `DetailsSheetText`; the sheet names are `Square`, `Cell list`, `Details`), and the Hebrew keys; no placeholders are needed except none.
- [ ] **Step 3:** Run `gen-l10n` in `packages/shared_ui`, then the parity test: PASS.
- [ ] **Step 4:** Commit `feat(ZOD-XLS-016): add the export's strings in English and Hebrew`.

## Task 2: the mapper, test-first

**Files:** create `xlsx_export_text.dart` and its test.

**Interfaces:** Produces `final class XlsxExportText { const XlsxExportText({required squareText, required cellListText, required detailsText, required squareSheetName, required cellListSheetName, required detailsSheetName, required rightToLeft}) }` and `XlsxExportText exportTextFor(ZodiannLocalizations l)`.

- [ ] **Step 1:** Write `xlsx_export_text_test.dart`, with `ZodiannLocalizationsEn()` and `ZodiannLocalizationsHe()` built directly:
  - `English text equals the package defaults`: every field of `exportTextFor(en)` equals the default of `SquareSheetText()`, `CellListText()`, `DetailsSheetText()`, and the names are `Square`, `Cell list`, `Details` (compare field by field; list the fields in the test so a new field fails it); `rightToLeft` is false.
  - `Hebrew sets right to left and differs from English` (the three names differ from English; `rightToLeft` true).
  - For both languages: each sheet name is 1 to 31 characters, has none of `\ / ? * [ ] :`, and the three names plus `Helper` are distinct ignoring case; the validation titles are at most 32 characters, the messages at most 255; `weekdays` has 7 and `directions` 8 entries (Review Focus 1).
  - For both languages: no string of the three text objects, the lists included, starts with `=`, `+`, `-` or `@` (Review Focus 3). Collect the strings with one helper in the test that reads every field, so a new field is covered.
- [ ] **Step 2:** Run it: FAIL (the file does not exist).
- [ ] **Step 3:** Implement the class and `exportTextFor`; the doc comment lists each package field against its ARB key (D4). `rightToLeft` is `l.localeName.startsWith('he')`.
- [ ] **Step 4:** Run it: PASS. If the English parity test fails on one string, fix the ARB value, not the package default.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-016): map the app language to the export's texts`.

## Task 3: the localized workbook (criteria 1 and 2), test-first

**Files:** create `localized_export_test.dart`.

**Consumes:** `buildExportWorkbook(SquareSheetInput, exportedAt:, squareText:, cellListText:, detailsText:, squareSheetName:, cellListSheetName:, detailsSheetName:, rightToLeft:)`, `exportTextFor`. Take the input and the way to read formulas out of the built bytes from `packages/shared_export_xlsx/test/export/formula_policy_audit_test.dart` (the EX-16 audit already reads every formula); copy the helper, do not import across packages' tests. Use one input per mode (numbers, dates, datetime) at a small size.

- [ ] **Step 1:** Write the tests:
  - `Hebrew export has Hebrew sheet names and headers`: the workbook's visible sheet names are the Hebrew ones, in the order Square, Cell list, Details, then the hidden `Helper`; a Cell list header cell and a Details label are the Hebrew strings (criterion 1).
  - `directions`: in Hebrew the Cell list and Details sheets carry `rightToLeft="1"`, the Square and Helper do not; in English none does (Review Focus 4).
  - `formulas are identical after the sheet names are mapped back` (criterion 2): for each mode, collect every `<f>`, every conditional-format and validation `formula`, and every defined name (name and target) of both workbooks; replace, in the Hebrew collection, each quoted Hebrew sheet name by the English one; assert the two collections are equal and non-empty. A second test asserts the Square sheet's formulas are equal with no replacement, and that the defined-name names are exactly `Anchor` and `StepHours` in both.
  - `names with an apostrophe are quoted and doubled`: build with a Cell list name `It's` (and the Details name Hebrew) and assert the references written contain `'It''s'!` (Review Focus 2).
  - `values do not change with the language`: the cached values of the Cell list's numeric columns are equal in both exports (only label cells differ).
- [ ] **Step 2:** Run: expected to PASS already for the package part, FAIL only where the Task 1 or 2 strings are missing; if the tests pass at once, break the assertion once on purpose (compare against the wrong sheet) to see it fail for the expected reason, then restore.
- [ ] **Step 3:** If any assertion shows a real defect (for example a formula text that embeds a translated label), fix it in the package test-first with a package test, and record it in the plan's implementation record. Expect none: the Cell list keeps its texts in label cells (ZOD-XLS-005 D10).
- [ ] **Step 4:** Commit `test(ZOD-XLS-016): a Hebrew export differs from the English one only in its labels and sheet names`.

## Task 4: wire the controller, test-first

**Files:** `export_controller.dart`; the controller's existing tests and any integration test that overrides `exportBuilderProvider` or `cellListCsvBuilderProvider` (find with `grep -rn "exportBuilderProvider\|cellListCsvBuilderProvider" apps`).

**Interfaces:** `typedef ExportBuilder = Future<Uint8List> Function(SquareSheetInput input, {required DateTime exportedAt, required XlsxExportText text})`; `typedef CellListCsvBuilder = Future<Uint8List> Function(SquareSheetInput input, {required CellListText text})`; the default providers pass `text` to `buildExportBytes` (its seven named arguments) and to `buildCellListCsvBytes(input, text:)`.

- [ ] **Step 1:** Write the failing tests: with a Hebrew `l`, `run` calls the builder with `text.rightToLeft == true` and the Hebrew names; `runCellListCsv` calls its builder with a Hebrew `cellListText`; with an English `l` both get the English text; the text is taken before the first `await` (build with `l` Hebrew, then the test changes nothing after: assert the builder received Hebrew even though the test's active locale is switched to English before the builder completes) (Review Focus 5). One end-to-end case through the real default builders: a Hebrew `.csv` header row is the Hebrew headers.
- [ ] **Step 2:** Run them: FAIL (typedef mismatch / compile error).
- [ ] **Step 3:** Change the typedefs and `run`, `runCellListCsv`: compute `exportTextFor(l)` inside `prepare` (so it is read before the first `await`) and pass it. Update every override found in Step "Files".
- [ ] **Step 4:** Run the astro_mobile export tests, then `shared_export_xlsx` and `shared_ui` suites, one package at a time (memory: low memory; rerun only what was not run): all PASS; run `flutter analyze` and `dart format` on the three packages: clean.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-016): write the export in the language of the app`.

## Task 5: verification and documents

- [ ] **Step 1:** In LibreOffice (as ZOD-XLS-003 to 007 did; the earlier spike records say how), open a Hebrew and an English export of the same square, recalculate, and compare the computed values of the Cell list and the Details sheet: equal except labels. Check by eye that the Cell list and Details sheets read right to left and the Square grid left to right. Record the commands and results in the plan's implementation record.
- [ ] **Step 2:** On the physical phone (never the emulator; never overwrite or remove the installed app without the owner's approval, per memory), export from Hebrew and English if the owner approves an install; otherwise record that the phone check was not run.
- [ ] **Step 3:** Update the task file (status, criteria ticked as verified, the D2 reading beside criterion 2), `docs/development/TASKS.md` (row), and `docs/PROGRESS.md` (Current Task, Technical Decisions D2, Verification with commands and the code head, Git State, Next Recommended Task). Excel and Google Sheets openings of a Hebrew file stay owner items, not claimed.
- [ ] **Step 4:** One independent whole-branch code review by a fresh reviewer; fix important findings test-first; verify (`verification-before-completion`); commit, push, open the PR.

## Risks and open items

1. **Hebrew copy** is drafted here and needs the owner's review (D7); changing a string changes only ARB values and the parity test is for English.
2. **Excel and Google Sheets** are not available here: a Hebrew sheet name in quoted references and the right-to-left sheet view are verified in LibreOffice only; the owner opens a Hebrew file in each and records it (as for ZOD-XLS-003 to 007).
3. **Scope note:** translating the cell-list CSV (D6) follows the ZOD-XLS-014 and ZOD-XLS-016 notes; the crossings export is already localized (ZOD-XLS-013) and is not touched.
4. The English ARB strings become a second copy of the package defaults; the parity test (Task 2) is what keeps them equal.

## Plan review

(filled after the review cycle)
