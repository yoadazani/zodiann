# ZOD-XLS-013 Degree-Crossing Table Export (xlsx/csv) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax. No task is independent enough for subagents (each builds on the previous one's interface).

**Goal:** An Export button in the wheel's "Degree crossings" panel head exports every crossing of the currently applied filter (no 2,500-row cap), with the on-screen columns, as `.xlsx` or `.csv` chosen from a two-item menu, and hands it to the existing save/share flow.

**Architecture:** Three layers, each in the package that may own it. `shared_export_xlsx` gets a plain-data `CrossingTable` (headers + string rows) and builds its `.xlsx` (one sheet of static text cells, no formulas) or `.csv` bytes on a background isolate. `feature_wheel` turns `Crossing`s into that table with the same formatters the on-screen rows use (so the text matches), and shows the button, which calls an injected `wheelCrossingExportProvider` (unbound = no button, the same inject-from-the-app pattern as `wheelCrossingSearchProvider`). The app binds it: the `ExportController` runs the filter's query with `allRows: true` through the existing isolate search, builds the bytes, and reuses the preparing/saved/error toast flow and `ExportDelivery`.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK, called by path, see memory "FVM launcher swallows exit codes"), Riverpod 3.5.0, `archive` (via the existing `XlsxWorkbook`), `shared_ui` toast and `ZodiannPanelHead.end`.

**Spec:** `assets/zodiann-specification.md` "Other formats" table (line 264: "xlsx or csv — Degree table on the wheel — the same columns as the table, all results and not only the first 2,500"), WH-17 (2,500 display cap), EX-6/EX-7 (status toast, share), EX-16 (no formulas needed here). Task: `docs/development/excel-export/ZOD-XLS-013-implement-degree-crossing-table-export-xlsx-csv.md`. Design: `design-reference/zodiann/MASTER.md` §7.3 (panel head: title, counter, small Export button).

## Global Constraints

- Commands: `<flutter>` and `<dart>` mean the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter` and `dart`, with that folder on `PATH` for nested calls); `gen-l10n` runs in `packages/shared_ui`. Run one package at a time (low memory).
- Heavy work never runs on the UI isolate (ARCH-1): the full query and the file build run in isolates.
- Visible strings go through ARB files, English and Hebrew (L-8); no string literals in widgets. The file name is never translated (EX-4 style).
- `shared_export_xlsx` depends only on `archive`, `gann_core`, `flutter`; it must not import `astro_core` or any feature package. `feature_wheel` must not import the app or `shared_export_xlsx`.
- Every cell this export writes is a static text value: no formula, so the EX-16 allow-list audit is untouched (the sheet writer's debug assert must still pass).
- Rows come from `queryCrossings(... allRows: true)` (CRS-004 note); a range over 3,660 days is already rejected by the filter's date limits.
- No new dependency; no change to the Square export's behavior; no commit/push to `main`.

## Decisions (D)

- **D1 Formats (owner, 2026-12-29):** both, from a two-item menu on the Export button (Excel `.xlsx`, CSV `.csv`).
- **D2 Filter (owner, 2026-12-29):** the filter applied at the tap (snapshot of `wheelStateProvider.crossingFilter`), same body/dates/sign/degree as the table, with the cap lifted.
- **D3 Columns:** five, in the table's order and with its headers (`crossingsColumnDateTime`, `tableColumnBody`, `tableColumnSign`, `crossingsFilterDegree`, `tableColumnMotion`). Cell text equals what the table shows: date and time as `formatWallDate` + two spaces + `formatWallTime` of `localWallClock(crossingDisplayInstant(c), zone)` (one column, as on screen); `bodyName`; `signName`; `wholeDegree` (`5°`); motion as `℞ <word>` for retrograde and mean retrograde, `<word>` for direct (the table draws ℞ as a mark before the word). In the `.xlsx` everything is a text cell in the export-time language, so Excel cannot reformat a date. **CSV date (owner, 2026-12-29):** the CSV has no cell types, and Excel would read `05.01.2026` as May 1 or January 5 by locale, so the CSV writes the same moment as ISO `yyyy-mm-dd HH:mm` (local wall clock, the table's rounding and zone); every other CSV column equals the on-screen text. The acceptance criterion 2 is read as same columns and same values, with that one notation difference in the CSV; the task Notes record it.
- **D4 File names:** `gann-degree-crossings_<yyyyMMdd>_<yyyyMMdd>.<xlsx|csv>` from the filter's From/To dates (the same prefix style as EX-4; body, sign and degree are left out to keep the name short and ASCII). Owner-decided: dates as `yyyyMMdd`, for example `gann-degree-crossings_20260101_20261231.xlsx`.
- **D5 CSV:** UTF-8 with a byte-order mark (Excel needs it to read Hebrew), comma separator, CRLF line ends, RFC 4180 quoting (a field with a comma, quote or line break is quoted, quotes doubled), a header row, a trailing CRLF. MIME `text/csv`.
- **D6 XLSX:** one visible sheet named from a new ARB string (`crossingsExportSheetName`, "Degree crossings", at most 31 characters and no `[]:*?/\`), bold header row (`XlsxStyle.headerLabel`), frozen header, column widths, right-to-left in Hebrew (`rightToLeft`, L-16), no auto-filter needed; `XlsxWorkbook(fullCalcOnLoad: false)` (the file has no formulas, so Excel must not ask to save on close).
- **D7 Button state:** enabled only when the panel shows a non-empty successful result and no export runs; hidden when the export is unbound (tests, previews). One export at a time across both screens: the Square and crossing exports share the controller's in-flight flag.
- **D8 Non-success query:** a `Rejected`, `Failed` or empty result at tap time (the filter changed under the button) ends as the existing "unexpected" error toast and is reported; no new error copy.
- **D9 No cancel (owner-decided; no Stop or Cancel action is shown):** like the Square export, the build and query are not stoppable; the busiest filter the panel offers (the Moon at one degree of every sign over 3,650 days, about 1,600 rows) takes about 3.5 s end to end on the reference phone, shown by the indeterminate "Preparing" toast. A Stop action would not genuinely stop the build, so none is shown.
- **D10 MIME type:** the share step takes the MIME type from the file extension (`.csv` is `text/csv`, `.xlsx` unchanged).
- **D11 Language flag (I3):** `hebrew = l.localeName.startsWith('he')`, derived once from the `l` captured at the tap; it feeds `crossingExportTable(hebrew:)` and `buildCrossingTableBytes(rightToLeft:)`. A Hebrew `l` gives Hebrew text and an RTL sheet; an English `l` gives English text and an LTR sheet. The CSV always has the BOM (D5).
- **D12 Where the table text is built (I4):** `crossingExportTable` runs in the controller on the UI isolate (it needs `ZodiannLocalizations`), for up to about 1,600 rows (the panel's filter holds one degree, so no filter reaches the 2,500-row display cap) in the Moon case. Task 6 measures it on the phone, together with the whole export; if the table step is a visible stall, it moves into the isolate by passing the plain strings it needs (headers, motion words, per-row body and sign names), as a follow-up recorded in the notes, not silently.

## Review Focus

- CSV dates are ISO `yyyy-mm-dd HH:mm`, not reordered by a spreadsheet locale; the xlsx dates are on-screen text cells (Tasks 3 and 5).
- A 2,600-row result exports 2,600 rows, not 2,500 (the stubbed search returns them; the query asked for `allRows: true`).
- A name with a comma/quote in Hebrew or English never breaks a CSV line (quoting test with `,`, `"`, line break).
- Hebrew export: CSV starts with the BOM; the xlsx sheet is right-to-left and the sheet name is valid.
- The filter changes while the export runs: the file uses the filter taken at the tap.
- The share sheet gets the right MIME type for a `.csv` (an `.xlsx` MIME would make mail apps mislabel it).
- Zero rows / failed query at tap time: error toast, button re-enabled, no stuck "Preparing" toast.

---

## File structure

- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table.dart`: `CrossingTable`.
- Create `packages/shared_export_xlsx/lib/src/crossings/csv_encoder.dart`: `encodeCsv` (generic RFC 4180 writer, reusable by ZOD-XLS-014).
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_csv.dart`: `buildCrossingTableCsv`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_sheet.dart`: `buildCrossingTableWorkbook`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_bytes.dart`: `buildCrossingTableBytes` (imports `CrossingExportFormat` from `crossing_export_file_name.dart`).
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_export_file_name.dart`: `CrossingExportFormat`, `crossingExportFileName`.
- Modify `packages/shared_export_xlsx/lib/shared_export_xlsx.dart`: exports.
- Create `packages/feature_wheel/lib/src/crossings/crossing_export_table.dart`: `crossingExportTable`.
- Create `packages/feature_wheel/lib/src/crossings/crossing_export_provider.dart`: `WheelCrossingExport`, `wheelCrossingExportProvider`.
- Modify `packages/feature_wheel/lib/src/crossings/wheel_crossings_panel.dart`: button and menu in the head's `end`.
- Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ regenerated localizations): new strings.
- Modify `apps/astro_mobile/lib/src/export/export_controller.dart`: shared job runner and `runCrossings`.
- Modify `apps/astro_mobile/lib/src/export_files/export_gateways.dart`: MIME by extension.
- Modify `apps/astro_mobile/lib/src/di/app_overrides.dart` (or `ephemeris_wiring.dart`): bind `wheelCrossingExportProvider`.
- Tests under each package's `test/` mirroring the above, plus `apps/astro_mobile/test/export/`.

---

### Task 1: `CrossingTable`, file name, CSV

**Files:** `crossing_table.dart`, `csv_encoder.dart`, `crossing_table_csv.dart`, `crossing_export_file_name.dart` (which holds `CrossingExportFormat`), the barrel (all exported here), tests in `packages/shared_export_xlsx/test/crossings/`.

**Interfaces:**
- Produces: `final class CrossingTable { const CrossingTable({required List<String> headers, required List<List<String>> rows}); }` (asserts every row has `headers.length` cells).
- Produces: `String encodeCsv(List<String> headers, List<List<String>> rows)` (RFC 4180, CRLF, no BOM) and `Uint8List buildCrossingTableCsv(CrossingTable table)` (BOM + `encodeCsv`, UTF-8). The table's rows already hold the CSV date text; the encoder knows nothing of dates.
- Produces: `String crossingExportFileName(DateTime from, DateTime to, CrossingExportFormat format)` (dates are UTC-flagged calendar dates as in `CrossingFilter`; throws `ArgumentError` when `to` is before `from`).
- Produces (declared in `crossing_export_file_name.dart`, used by Task 2): `enum CrossingExportFormat { xlsx, csv }` with `String get extension` (`xlsx`, `csv`).

- [ ] **Step 1: Failing tests.** `crossing_table_csv_test.dart`: `starts with the UTF-8 BOM`; `rows end with CRLF, header first`; `quotes a field with comma, quote and line break and doubles the quote` (field `a,"b"\nc` becomes `"a,""b""\nc"`); `keeps Hebrew and ℞ intact` (decode UTF-8 after BOM and compare); `2,600 rows give 2,601 lines`; `CrossingTable rejects a short row`. `crossing_export_file_name_test.dart`: `2026-01-05 to 2026-12-31 as xlsx is gann-degree-crossings_20260105_20261231.xlsx`, the csv extension, and the reversed range throws.
- [ ] **Step 2:** Run `<flutter> test test/crossings` in `packages/shared_export_xlsx`; expect compile failures (types undefined).
- [ ] **Step 3:** Implement the three units to D3 to D5; hand-written CSV encoder (no new dependency), `utf8.encode` after prepending U+FEFF.
- [ ] **Step 4:** Run the tests; expect PASS. Run `<dart> analyze` and `<dart> format --set-exit-if-changed` on the package.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): crossing table model, csv and file name`.

### Task 2: The `.xlsx` sheet and bytes on an isolate

**Files:** `crossing_table_sheet.dart`, `crossing_table_bytes.dart`, barrel, tests `crossing_table_sheet_test.dart`, `crossing_table_bytes_test.dart`.

**Interfaces:**
- Consumes: `CrossingTable`, `CrossingExportFormat` (Task 1), `XlsxWorkbook`, `XlsxSheet`, `XlsxText`, `XlsxStyle.headerLabel` (existing, `ooxml/`).
- Produces: `XlsxWorkbook buildCrossingTableWorkbook(CrossingTable table, {required String sheetName, bool rightToLeft = false})` (throws `ArgumentError` for an invalid sheet name, as `buildCellListSheet` does).
- Produces: `Future<Uint8List> buildCrossingTableBytes(CrossingTable table, CrossingExportFormat format, {required String sheetName, bool rightToLeft = false})`, running on `Isolate.run`, plain-data arguments only (a CSV ignores the sheet arguments).

- [ ] **Step 1: Failing tests.** Read back the built `.xlsx` with the existing test helpers (`xml` + `archive`, as `cell_list_sheet_test.dart` does): `one sheet with header and N rows as text cells`; `no cell has a formula`; `header row is bold and frozen`; `rightToLeft sets the sheet view`; `2,600 rows are all present`; `bytes on an isolate equal the direct build` for both formats; `an invalid sheet name throws`.
- [ ] **Step 2:** Run; expect FAIL (undefined).
- [ ] **Step 3:** Implement per D6 (widths: 22, 12, 12, 8, 16 characters, from the longest English text; constants named in the file).
- [ ] **Step 4:** Run the package's whole test suite (`<flutter> test` in `packages/shared_export_xlsx`), the formula allow-list audit included; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): crossing table xlsx sheet and isolate bytes`.

### Task 3: Strings and the table text (feature_wheel)

**Files:** both ARB files (+ regenerate with the project's l10n command; list the generated files in the commit), `crossing_export_table.dart`, barrel export in `feature_wheel.dart`, test `crossing_export_table_test.dart`.

**Interfaces:**
- Consumes: `Crossing`, `crossingDisplayInstant`, `crossingMotion`, `crossingPosition`, `wholeDegree`, `formatWallDate`, `formatWallTime`, `ZodiannLocalizations`, `LocalTimeZone`, `localWallClock` (all existing).
- Produces: `({List<String> headers, List<List<String>> rows}) crossingExportTable(List<Crossing> crossings, ZodiannLocalizations l10n, LocalTimeZone zone, {required bool hebrew, required bool isoDate})` (a record, so `feature_wheel` need not know `CrossingTable`; the app converts). `isoDate: false` gives the on-screen date text (xlsx), `true` gives `yyyy-mm-dd HH:mm` (CSV).
- New ARB keys (en + he, each with `@key` description): `crossingsExportSheetName` ("Degree crossings"), `crossingsExport` ("Export"), `crossingsExportXlsx` ("Excel (.xlsx)"), `crossingsExportCsv` ("CSV (.csv)"), `crossingsExportSemantics` ("Export the degree crossings"). The Hebrew menu labels are owner-decided: `ייצוא ל-Excel` and `ייצוא ל-CSV`; English `Export to Excel` and `Export to CSV`.

- [ ] **Step 1: Failing test** `crossing_export_table_test.dart`: given crossings with a direct row, a retrograde row and a node row (mean), a zone with a UTC offset, English and Hebrew: headers equal the five localized header strings; row 1 cells equal the strings the on-screen table shows (assert against `wholeDegree`, `bodyName`, `signName`, the formatted date `d.M.yyyy  HH:mm` in the zone); retrograde cell is `℞ Retrograde`, node `℞ Mean`, direct `Direct`; `isoDate: true` gives `2026-01-05 14:30` for the same row and leaves every other cell unchanged; a crossing 0.4 s before a minute shows that minute (rounding via `crossingDisplayInstant`); both ARB values of `crossingsExportSheetName` are at most 31 characters and contain none of `[]:*?/\`; 2,600 inputs give 2,600 rows in order.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement; add the ARB keys and regenerate.
- [ ] **Step 4:** Run `feature_wheel` and `shared_ui` tests, then the root architecture tests (`<dart> test test/architecture` at the repo root, which include `arb_keys_test.dart`) and `melos run l10n:check`; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): crossing table text and export strings`.

### Task 4: The Export button and menu (feature_wheel)

**Files:** `crossing_export_provider.dart`, `wheel_crossings_panel.dart`, tests `wheel_crossings_panel_export_test.dart`.

**Interfaces:**
- Produces: `enum WheelCrossingExportFormat { xlsx, csv }` (feature-local, so `feature_wheel` does not import `shared_export_xlsx`; the app maps it). `final class WheelCrossingExport { const WheelCrossingExport({required this.run, required this.busy}); final Future<void> Function(WheelCrossingExportFormat format, ZodiannLocalizations l10n) run; final ProviderListenable<bool> busy; }`. `final Provider<WheelCrossingExport?> wheelCrossingExportProvider`, default `null` (unbound: no button).
- Consumes: Task 3 strings; `ZodiannPanelHead(end:)`; `ZodiannButton(size: ZodiannButtonSize.small)` (32 px, MASTER §7.3 "Export (small)"). **Menu (decided, I5):** the button opens a `MenuAnchor` styled as `apps/astro_mobile/lib/src/saved/saved_square_row.dart` does (`surface-2`, `line` outline, `ZodiannRadius.control`, `MenuItemButton`, 44 px items), with items `crossingsExportXlsx` and `crossingsExportCsv`; it opens from the keyboard and the button carries `crossingsExportSemantics`. It is a new pattern in `feature_wheel`, so it lives in its own file `crossing_export_button.dart` with the test `crossing_export_button_test.dart`.
- Also modifies the root guard `test/architecture/wheel_single_provider.dart`: add `'wheelCrossingExportProvider': 'runs the crossing export, bound by the app (ZOD-XLS-013)'` to `injectionProviders` (I2).

- [ ] **Step 1: Failing widget tests** (override the search with a stub returning rows, bind a fake export): `no button when the export is unbound`; `no button when unbound`; `button enabled when rows are shown`; `disabled while computing, with no rows, on a rejection, and while busy`; `a second tap while busy does nothing`; `tap opens a menu with two items; choosing Excel calls run(xlsx, l10n) once, CSV calls run(csv)`; `the button is reachable by keyboard and has the semantics label`; `Hebrew layout mirrors (button at the start edge)`; `golden-free check that the head still shows title and counter`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement: the head's `end` is the Export button, shown only when `wheelCrossingExportProvider != null`; `ref.watch(export.busy)` disables it. Update the panel doc comment ("The Export button is ZOD-XLS-013's").
- [ ] **Step 4:** Run all `feature_wheel` tests and the root architecture tests (`<dart> test test/architecture`), the ARCH-3 guard included; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): export button and format menu in the crossings panel`.

### Task 5: Controller, delivery MIME, wiring (app)

**Files:** `export_controller.dart`, `export_gateways.dart`, `export_directory.dart`, the DI file that binds providers, tests `apps/astro_mobile/test/export/crossing_export_test.dart` and the existing controller/gateway tests.

**Interfaces:**
- Consumes: `wheelCrossingSearchProvider` (`CrossingRun Function(CrossingQuery, onProgress)`), `crossingQueryFor(filter, zone, allRows: true)`, `wheelStateProvider`, `wheelTimeZoneProvider`, `crossingExportTable`, `buildCrossingTableBytes`, `crossingExportFileName`, `exportDeliveryProvider`, `toastControllerProvider` (all existing or from Tasks 1 to 4).
- Produces: `ExportController.runCrossings(ZodiannLocalizations l, WheelCrossingExportFormat format)`; the Square `run` keeps its signature. Internals: extract the preparing, build, save, toast and error flow into one private `_runJob(name, Future<ExportFile> Function() build, l)`; both entry points call it. A `crossingTableBuilderProvider` (default `buildCrossingTableBytes`) lets tests avoid isolates, as `exportBuilderProvider` does.
- Produces: `wheelCrossingExportProvider` bound in the app overrides to `WheelCrossingExport(run: ..., busy: exportControllerProvider)`.
- `_runJob` takes the error-report context string ("while exporting the square" / "while exporting the degree crossings"); the `ExportFile.bytes` and controller doc comments no longer say "`.xlsx`" only (M3).
- Cleanup (I1): `export_directory.dart` (age cleanup of the `share_plus` cache, and `_deleteShareCopies` of "Delete all data", ZOD-XLS-011 D10d) matches the prefixes `gann-square-of-nine_` and `gann-degree-crossings_` and the extensions `.xlsx` and `.csv`.
- Table text (D11, D12): the controller builds the table once per export: `crossingExportTable(..., hebrew: <D11>, isoDate: format == csv)`.
- MIME: `exportMimeType(File file)` by extension in `export_gateways.dart` (`.csv` → `text/csv`, otherwise the xlsx type).

- [ ] **Step 1: Failing tests** (fake search run, fake delivery, fake toast controller, as `export_controller_test.dart` does): `asks for allRows: true with the current filter`; `a 2,600-row answer is built and delivered whole` (acceptance 1; the table handed to the builder has 2,600 rows); `columns equal crossingExportTable's output` (acceptance 2, with Task 3's own tests); `file name is gann-degree-crossings_<from>_<to>.csv`; `filter changed after the tap does not change the file`; `Rejected, Failed and empty answers show the unexpected error toast, free the controller and are reported`; `a second export while one runs does nothing (also across Square and crossings)`; `toast goes preparing, then saved with Share`; MIME test for `.csv` and `.xlsx`; `a Hebrew l gives Hebrew text and an RTL sheet; an English l gives English text and an LTR sheet; the CSV has the BOM in both` (I3); `csv export hands the builder ISO dates (yyyy-mm-dd HH:mm), xlsx export hands it the on-screen date text, all other cells equal in both, and the WheelCrossingExportFormat to CrossingExportFormat mapping is csv to csv, xlsx to xlsx` (through the fake table builder); `an old gann-degree-crossings_*.csv in the share_plus folder is removed by the age cleanup and by Delete all data, and a non-export file stays` (next to the existing `export_directory` tests); `the error is reported under the crossings context`; a binding test that `appOverrides` binds `wheelCrossingExportProvider`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement. Read everything (filter, zone, clock, l10n, search, delivery) before the first `await` (existing D9 dispose-safety rule); await `run.result`, with the search run's isolate error also ending as the unexpected failure.
- [ ] **Step 4:** Run all of `apps/astro_mobile`'s tests, one package at a time (low memory), plus `<dart> analyze` and format over the changed packages; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): run the crossing export through the shared export flow`.

### Task 6: Device check, docs, verification

- [ ] **Step 1:** On the physical phone (the side-by-side test app only): `apps/astro_mobile/integration_test/crossing_export_test.dart` runs the real search, the real isolate build and the real delivery for the busiest filter (the Moon at one degree of every sign over 3,650 days, about 1,600 rows; no filter of the panel reaches 2,500, so the over-2,500 case is the host test with 2,600 rows), clears the export folder first, and asserts that the CSV data-line count and the xlsx row count, both read back from the written files, equal `total`. It prints the whole-export times (query, table text, bytes, save), recorded in the task notes.
- [ ] **Step 2:** Open the produced `.xlsx` in LibreOffice (headless convert to csv and compare) and note Excel/Google Sheets checks as pending for the owner, the same way earlier XLS tasks did.
- [ ] **Step 3:** Update the task file (status, criteria ticks, notes), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, plan path, Technical Decisions D1 to D12 and the CSV date notation (record it in the task Notes as the reading of criterion 2), Verification with commands and the commit they cover, Git State). No approval history in the docs (memory).
- [ ] **Step 4:** Whole-branch independent code review (`requesting-code-review`), fix important findings test-first, rerun verification (`verification-before-completion`), then commit, push and open the PR per Section 8. Scan the diff for device identifiers before the push (memory).

## Risks and open items

- Decided: the file name (D4), no Stop action (D9) and the Hebrew menu labels. The Excel and Google Sheets openings, and Excel in a locale whose list separator is `;` (which opens a comma CSV in one column), are owner checks.
- The Excel and Google Sheets openings are owner checks, as for the other export tasks.
- The Moon is excluded by the filter's "all bodies" default (WH-20); the export follows the filter, so a Moon-only export is possible when the Moon is chosen.
- Task 4's menu is the `MenuAnchor` pattern of `saved_square_row.dart` (decided above), not a new `shared_ui` component.
- The busiest export (the Moon, about 1,600 rows) is the worst case for the xlsx size and the UI-isolate table step (D12); it is measured, not assumed.

## Plan review

Reviewed by the `plan-reviewer` subagent before the owner saw it.

**Round 1 (comprehensive): Needs user decision.** 2 Critical, 6 Important, 7 Minor, 1 decision.
- C1 `CrossingExportFormat` declared in a Task 2 file but used by Task 1: applied (moved to `crossing_export_file_name.dart`).
- C2 Task 6 said no single filter exceeds 2,500 rows and its hedge was replaced with a device test on about 33,000 rows: the reviewer's premise was wrong (the panel's filter holds one degree, so the busiest filter gives about 1,600 rows), found on the phone; the device test asserts the file counts equal `total` for that filter, and the over-2,500 case stays the host test with 2,600 rows.
- I1 share-copy cleanup and wipe ignored the new names: applied (`export_directory.dart`, with tests).
- I2 the ARCH-3 `injectionProviders` allowlist and the root architecture tests: applied.
- I3 where the Hebrew flag comes from: applied (D11).
- I4 table text on the UI isolate for up to about 33,000 rows: applied as D12 (measured in Task 6; moved into the isolate only if it stalls).
- I5 undecided menu: applied (`MenuAnchor` as in `saved_square_row.dart`, own file and test).
- I6 `fullCalcOnLoad`: applied (`false`, D6).
- M1 to M7: applied.
- N1 CSV date notation: **decided by the owner (2026-12-29): ISO in the CSV only**; applied (D3, `isoDate`).

**Round 2 (focused): Approve after corrections.** 0 Critical, 2 Important, 3 Minor.
- I1 BOM wording contradicted D5: applied (D11 and the Task 5 test reworded; the CSV always has the BOM).
- I2 no test that the controller picks `isoDate` by format: applied (Task 5 test added).
- M1 decision range D1 to D12, M2 decision order, M3 Review Focus line: applied.

**Open items:** none for the plan; the file name, the missing Stop action and the Hebrew labels were decided before implementation.
