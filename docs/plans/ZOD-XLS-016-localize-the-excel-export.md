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
- **D4 Reuse before new keys:** a package field reuses an existing key when the English text is identical and the meaning the same; the rest get the new `xls...` keys of the table in Task 1 (the single source for key names). Reused keys: `squareModeLabel/Numbers/Dates/DateTime` (also the Details mode names and label); `squareAnchorLabel` (the Anchor label, the Anchor prompt title, the Details label); `squareSizeLabel` (Square and Details); legend `squareLegendAxis/AxisAngles/Diagonal/DiagonalAngles/Eighth/EighthAngles/Center/Today/AngleRule` (`squareLegendAngleRule` also feeds the Details angle rule, one text); compass `directionWest` to `directionSouthWest` in `CellListText.directions` order; `tagCenter` (center, Cell list); `tagAxis/tagDiag/tagEighth`; `squareDirectionBetween`; `aboutNotAdviceText` (disclaimer) and `aboutNotAdviceTitle` (Details "Not advice" label); `squareDetailsRoot`, `squareDetailsRing`, `squareDetailsAngle`, `squareDetailsDirection` (Cell list headers). The mapper's doc comment lists every package field against its key.
- **D5 English parity:** the English ARB values equal the package defaults character for character (they are the same sentences), checked by a test, so the English export does not change.
- **D6 CSV:** the cell-list CSV takes `exportTextFor(l).cellListText`, so its headers and labels follow the language; its dates stay ISO and its numbers invariant (ZOD-XLS-014 D5).
- **D7 Hebrew copy:** the Hebrew strings are drafted by the implementer and flagged for the owner's review (open item 1); formulas and tests do not depend on their wording, only on the limits above. Exception: the Details label "Today's position in the Square sheet" names a sheet, so its key has one placeholder, `{square}`, which the mapper fills with the translated Square sheet name (English result unchanged); a test checks the Hebrew label contains the Hebrew Square name.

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
| `apps/astro_mobile/test/export/export_controller_test.dart` and the other overriding tests listed in Task 4 (adjust the overrides) | language of the tap reaches both builders, Review Focus 5 |
| `docs/development/...XLS-016...md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status, criterion reading, evidence (Task 5) |

## Task 1: ARB strings

**Files:** modify both ARB files; regenerated files under `packages/shared_ui/lib/l10n/` (committed; `l10n:check` fails if stale); guards: `test/architecture/l10n_key_parity_test.dart` and `test/architecture/arb_keys_test.dart` (workspace root) and the `l10n:check` Melos script (`dart run tool/check_l10n.dart`).

**Interfaces:** Produces these getters on `ZodiannLocalizations` (English text = the package default it feeds; none has a placeholder except `xlsDetailsTodayPosition`, a method taking the Square sheet name):

| Key | English | Feeds |
|---|---|---|
| `xlsSheetSquare` / `xlsSheetCellList` / `xlsSheetDetails` | Square / Cell list / Details | the three sheet names |
| `xlsHeaderNumber`, `xlsHeaderSquare`, `xlsHeaderDate`, `xlsHeaderWeekday`, `xlsHeaderTime`, `xlsHeaderHighlight`, `xlsHeaderPosition` | Number, Square, Date, Day, Time, Highlight, Position | `CellListText.header...` (Square root, Ring, Angle, Direction reuse D4 keys) |
| `xlsWeekdaySunday` to `xlsWeekdaySaturday` | Sunday ... Saturday | `CellListText.weekdays` |
| `xlsStepHoursLabel` | Step (hours) | `SquareSheetText.stepHoursLabel`, `DetailsSheetText.labelStep` |
| `xlsSquareHint` | Change the amber center cell to move the square. | `hint` |
| `xlsAnchorPrompt` | Change here | `anchorPrompt` |
| `xlsErrorTitle` | Not allowed | `errorTitle` |
| `xlsNumberError`, `xlsDateError`, `xlsDateTimeError`, `xlsStepHoursError` | Enter a number. / Enter a valid date. / Enter a valid date and time. / Enter a whole number of hours from 1 to 24. | the four errors |
| `xlsDetailsTodayCell` | Today's cell | `labelTodayCell` |
| `xlsDetailsTodayPosition` (`{square}`) | Today's position in the {square} sheet | `labelTodayPosition` |
| `xlsDetailsSpiralLabel` | Spiral direction | `labelSpiralDirection` |
| `xlsDetailsAngleRuleLabel` | How the angle is measured | `labelAngleRule` |
| `xlsDetailsCreated` | Created | `labelCreated` |
| `xlsDetailsReadingNoteLabel` | Reading note | `labelReadingNote` |
| `xlsDetailsTodayNotInSquare` | Not in this square | `todayNotInSquare` |
| `xlsDetailsTodayNotApplicable` | Numbers mode has no today | `todayNotApplicable` |
| `xlsDetailsSpiral` | Starts west of the center and runs clockwise. | `spiralDirection` |
| `xlsDetailsReadingNote` | the package default `readingNote` sentence, verbatim | `readingNote` |

- [ ] **Step 1:** Baseline. Run (pinned SDK by path): `<flutter> test test/architecture/l10n_key_parity_test.dart test/architecture/arb_keys_test.dart` from the workspace root and `<dart> run tool/check_l10n.dart`. Expected: all pass.
- [ ] **Step 2:** Add the English keys of the table (with `@` descriptions as the file does; the English text copied from the package defaults; `xlsDetailsTodayPosition` carries `@` metadata with a `square` String placeholder, `"example": "Square"`, as the placeholder entries near `exportPreparing` do, in both files, the Hebrew value containing `{square}`; its generated getter is the method `xlsDetailsTodayPosition(String square)`) and the Hebrew keys.
- [ ] **Step 3:** Run `<flutter> gen-l10n` in `packages/shared_ui`, then the same two tests and `check_l10n`. Expected: pass.
- [ ] **Step 4:** Commit `feat(ZOD-XLS-016): add the export's strings in English and Hebrew`.

## Task 2: the mapper, test-first

**Files:** create `xlsx_export_text.dart` and its test.

**Interfaces:** Produces `final class XlsxExportText { const XlsxExportText({required squareText, required cellListText, required detailsText, required squareSheetName, required cellListSheetName, required detailsSheetName, required rightToLeft}) }` and `XlsxExportText exportTextFor(ZodiannLocalizations l)`.

- [ ] **Step 1:** Write `xlsx_export_text_test.dart`, with `ZodiannLocalizationsEn()` and `ZodiannLocalizationsHe()` built directly:
  - `English text equals the package defaults`: every field of `exportTextFor(en)` equals the default of `SquareSheetText()`, `CellListText()`, `DetailsSheetText()`, and the names are `Square`, `Cell list`, `Details` (compare field by field; list the fields in the test so a new field fails it); `rightToLeft` is false.
  - `Hebrew sets right to left and differs from English` (the three names differ from English; `rightToLeft` true; the Details today-position label contains the Hebrew Square sheet name, and the English one is the package default).
  - For both languages: each sheet name is 1 to 31 characters, has none of `\ / ? * [ ] :`, does not start or end with `'`, is not `History`, and the three names plus `Helper` are distinct ignoring case; the validation titles are at most 32 characters, the messages at most 255; `weekdays` has 7 and `directions` 8 entries (Review Focus 1).
  - For both languages: no string of the three text objects, the lists included, starts with `=`, `+`, `-` or `@` (Review Focus 3). Collect the strings with one helper in the test that reads every field, so a new field is covered.
- [ ] **Step 2:** Run it: FAIL (the file does not exist).
- [ ] **Step 3:** Implement the class and `exportTextFor` (`detailsText.labelTodayPosition` is `l.xlsDetailsTodayPosition(l.xlsSheetSquare)`, so the label follows the translated Square sheet name); the doc comment lists each package field against its ARB key (D4). `rightToLeft` is `l.localeName.startsWith('he')`.
- [ ] **Step 4:** Run it: PASS. If the English parity test fails on one string, fix the ARB value, not the package default.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-016): map the app language to the export's texts`.

## Task 3: the localized workbook (criteria 1 and 2), test-first

**Files:** create `localized_export_test.dart`.

**Consumes:** `buildExportWorkbook(SquareSheetInput, exportedAt:, squareText:, cellListText:, detailsText:, squareSheetName:, cellListSheetName:, detailsSheetName:, rightToLeft:)`, `exportTextFor`. Take the input and the way to read formulas out of the built bytes from `packages/shared_export_xlsx/test/export/formula_policy_audit_test.dart` (the EX-16 audit already reads every formula); copy the helper, do not import across packages' tests. Use one input per mode (numbers, dates, datetime) at a small size.

- [ ] **Step 1:** Write the tests:
  - `Hebrew export has Hebrew sheet names and headers`: the workbook's visible sheet names are the Hebrew ones, in the order Square, Cell list, Details, then the hidden `Helper`; a Cell list header cell and a Details label are the Hebrew strings (criterion 1).
  - `directions`: in Hebrew the Cell list and Details sheets carry `rightToLeft="1"`, the Square and Helper do not; in English none does (Review Focus 4).
  - `formulas are identical after the sheet names are mapped back` (criterion 2): for each mode, collect every `<f>`, every conditional-format and validation `formula`, and every defined name (name and target) of both workbooks; first assert the Hebrew collection contains, for each of the three names, the prefix `quoteSheetName(he) + '!'` (Hebrew names are always quoted, while `Square!` and `Details!` are bare in English and `'Cell list'!` is quoted) and the Square defined-name targets; then replace, for each of the three, the exact prefix `quoteSheetName(he) + '!'` by `quoteSheetName(en) + '!'`, in formulas and in defined-name targets; assert no Hebrew character remains in the mapped collection (an unmatched replacement cannot pass silently) and that the two collections are equal and non-empty. A second test asserts the Square sheet's formulas are equal with no replacement, and that the defined-name names are exactly `Anchor` and `StepHours` in both.
  - `names with an apostrophe are quoted and doubled`: build with a Cell list name `It's` (and the Details name Hebrew) and assert the references written contain `'It''s'!` (Review Focus 2).
  - `values do not change with the language`: the cached values of the Cell list's numeric columns are equal in both exports (only label cells differ).
- [ ] **Step 2:** This task is characterization evidence, not red-green: the package already supports every language input, so the tests are expected to pass. Prove they can fail: once, compare the Hebrew Cell list formulas with the unmapped English ones and expect a failure that shows the sheet-name difference; then restore.
- [ ] **Step 3:** If any assertion shows a real defect (for example a formula text that embeds a translated label), fix it in the package test-first with a package test, and record it in the plan's implementation record. Expect none: the Cell list keeps its texts in label cells (ZOD-XLS-005 D10).
- [ ] **Step 4:** Commit `test(ZOD-XLS-016): a Hebrew export differs from the English one only in its labels and sheet names`.

## Task 4: wire the controller, test-first

**Files:** `export_controller.dart`; every override of `exportBuilderProvider` or `cellListCsvBuilderProvider`, several as positional closures such as `(input) => gate.future`, which stop compiling: `apps/astro_mobile/test/export/cell_list_csv_export_test.dart`, `crossing_export_test.dart`, `export_button_test.dart`, `export_controller_test.dart`, `test/export_files/export_delivery_integration_test.dart`, and `integration_test/export_budget_test.dart`, `export_frame_study_test.dart`, `export_status_test.dart` (the integration tests are not run by `flutter test`: compile-check them with `flutter analyze`). Re-run `grep -rn "exportBuilderProvider\|cellListCsvBuilderProvider" apps` to catch others.

**Interfaces:** `typedef ExportBuilder = Future<Uint8List> Function(SquareSheetInput input, {required DateTime exportedAt, required XlsxExportText text})`; `typedef CellListCsvBuilder = Future<Uint8List> Function(SquareSheetInput input, {required CellListText text})`; the default providers pass `text` to `buildExportBytes` (its seven named arguments) and to `buildCellListCsvBytes(input, text:)`.

- [ ] **Step 1:** Write the failing tests: with a Hebrew `l`, `run` calls the builder with `text.rightToLeft == true` and the Hebrew names; `runCellListCsv` calls its builder with a Hebrew `cellListText`; with an English `l` both get the English text; the text is taken before the first `await` (the builder is invoked with the text computed from the `l` argument, and a spy subclass of `ZodiannLocalizationsHe` that records which `xls*` getters were read proves the text is read before the first `await`: call `final f = controller.run(spy);` without awaiting, assert at once that the spy has recorded xls reads, clear its log, `await f`, and assert the log stayed empty and the builder received the Hebrew text; the toast getters, which are legitimately read after the awaits, are not part of the check) (Review Focus 5). One end-to-end case through the real default builders: a Hebrew `.csv` header row is the Hebrew headers.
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

Two rounds, reviewer `plan-reviewer`. Owner decision D2 (translate sheet names; criterion 2 read after mapping the sheet names back) was given to the reviewer and not re-examined.

**Round 1 (6a2bebd6): Approve after corrections. No Critical.**
- I1 (Important): the ARB parity test path was wrong and no commands were given. Applied: Task 1 names `test/architecture/l10n_key_parity_test.dart`, `arb_keys_test.dart` and `check_l10n`, with commands and expectations.
- I2 (Important): the sheet-name mapping rule was ambiguous (bare English names, always-quoted Hebrew ones). Applied: exact `quoteSheetName(he) + '!'` prefix replacement, a pre-check that the prefixes exist and a no-Hebrew-left assertion.
- I3 (Important): ARB key names were not chosen. Applied: the key table in Task 1.
- M1 (reuse `squareSizeLabel`, `squareDetailsDirection`, anchor and mode labels): applied in D4. M2 (a Details label embeds a sheet name): applied as the `{square}` placeholder (D7). M3 (weak language-at-tap test): applied, then corrected in round 2. M4 (full list of override tests): applied. M5 (Task 3 is characterization): applied. `History` added to the name checks.

**Round 2 (b9550470): Approve after corrections. No Critical.** All round 1 findings confirmed resolved except as below.
- I4 (Important): the "throwing fake" language-at-tap test would fail for the wrong reason, as the controller reads `l` for toasts after its awaits. Applied: a spy that records `xls*` reads, asserted before and after the first `await`.
- M6 (the `@` placeholder metadata of `xlsDetailsTodayPosition`): applied in Task 1 Step 2. M7 (the mapper must fill `{square}`): applied in Task 2 Step 3.

**Open items:** none needing a user decision. The Hebrew copy needs the owner's review (risk 1); Excel and Google Sheets checks of a Hebrew file stay with the owner (risk 2).

**Implementation record.** Host verification and the independent branch review are in `docs/PROGRESS.md` (Verification, ZOD-XLS-016). LibreOffice was not available, so Review Focus 4 (reading order by eye) was not done; the XML-level tests and a phone run of `integration_test/localized_export_test.dart` (the real app, Hebrew and English, sheet views and file contents read back) stand in for it.
