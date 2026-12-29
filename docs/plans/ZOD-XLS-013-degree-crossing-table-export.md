# ZOD-XLS-013 Degree-Crossing Table Export (xlsx/csv) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax. No task is independent enough for subagents (each builds on the previous one's interface).

**Goal:** An Export button in the wheel's "Degree crossings" panel head exports every crossing of the currently applied filter (no 2,500-row cap), with the on-screen columns, as `.xlsx` or `.csv` chosen from a two-item menu, and hands it to the existing save/share flow.

**Architecture:** Three layers, each in the package that may own it. `shared_export_xlsx` gets a plain-data `CrossingTable` (headers + string rows) and builds its `.xlsx` (one sheet of static text cells, no formulas) or `.csv` bytes on a background isolate. `feature_wheel` turns `Crossing`s into that table with the same formatters the on-screen rows use (so the text matches), and shows the button, which calls an injected `wheelCrossingExportProvider` (unbound = no button, the same inject-from-the-app pattern as `wheelCrossingSearchProvider`). The app binds it: the `ExportController` runs the filter's query with `allRows: true` through the existing isolate search, builds the bytes, and reuses the preparing/saved/error toast flow and `ExportDelivery`.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK, called by path, see memory "FVM launcher swallows exit codes"), Riverpod 3.5.0, `archive` (via the existing `XlsxWorkbook`), `shared_ui` toast and `ZodiannPanelHead.end`.

**Spec:** `assets/zodiann-specification.md` "Other formats" table (line 264: "xlsx or csv — Degree table on the wheel — the same columns as the table, all results and not only the first 2,500"), WH-17 (2,500 display cap), EX-6/EX-7 (status toast, share), EX-16 (no formulas needed here). Task: `docs/development/excel-export/ZOD-XLS-013-implement-degree-crossing-table-export-xlsx-csv.md`. Design: `design-reference/zodiann/MASTER.md` §7.3 (panel head: title, counter, small Export button).

## Global Constraints

- Heavy work never runs on the UI isolate (ARCH-1): the full query and the file build run in isolates.
- Visible strings go through ARB files, English and Hebrew (L-8); no string literals in widgets. The file name is never translated (EX-4 style).
- `shared_export_xlsx` depends only on `archive`, `gann_core`, `flutter`; it must not import `astro_core` or any feature package. `feature_wheel` must not import the app or `shared_export_xlsx`.
- Every cell this export writes is a static text value: no formula, so the EX-16 allow-list audit is untouched (the sheet writer's debug assert must still pass).
- Rows come from `queryCrossings(... allRows: true)` (CRS-004 note); a range over 3,660 days is already rejected by the filter's date limits.
- No new dependency; no change to the Square export's behavior; no commit/push to `main`.

## Decisions (D)

- **D1 Formats (owner, 2026-12-29):** both, from a two-item menu on the Export button (Excel `.xlsx`, CSV `.csv`).
- **D2 Filter (owner, 2026-12-29):** the filter applied at the tap (snapshot of `wheelStateProvider.crossingFilter`), same body/dates/sign/degree as the table, with the cap lifted.
- **D3 Columns:** five, in the table's order and with its headers (`crossingsColumnDateTime`, `tableColumnBody`, `tableColumnSign`, `crossingsFilterDegree`, `tableColumnMotion`). Cell text equals what the table shows: date and time as `formatWallDate` + two spaces + `formatWallTime` of `localWallClock(crossingDisplayInstant(c), zone)` (one column, as on screen); `bodyName`; `signName`; `wholeDegree` (`5°`); motion as `℞ <word>` for retrograde and mean retrograde, `<word>` for direct (the table draws ℞ as a mark before the word). Everything is text, in the export-time language, so a spreadsheet cannot reformat a date.
- **D4 File names:** `gann-degree-crossings_<yyyy-mm-dd>_<yyyy-mm-dd>.<xlsx|csv>` from the filter's From/To dates (the same prefix style as EX-4; body, sign and degree are left out to keep the name short and ASCII). Not specified by the task or spec: **flagged for the owner to confirm**.
- **D5 CSV:** UTF-8 with a byte-order mark (Excel needs it to read Hebrew), comma separator, CRLF line ends, RFC 4180 quoting (a field with a comma, quote or line break is quoted, quotes doubled), a header row, a trailing CRLF. MIME `text/csv`.
- **D6 XLSX:** one visible sheet named from a new ARB string (`crossingsExportSheetName`, "Degree crossings", at most 31 characters and no `[]:*?/\`), bold header row (`XlsxStyle.headerLabel`), frozen header, column widths, right-to-left in Hebrew (`rightToLeft`, L-16), no auto-filter needed.
- **D7 Button state:** enabled only when the panel shows a non-empty successful result and no export runs; hidden when the export is unbound (tests, previews). One export at a time across both screens: the Square and crossing exports share the controller's in-flight flag.
- **D8 Non-success query:** a `Rejected`, `Failed` or empty result at tap time (the filter changed under the button) ends as the existing "unexpected" error toast and is reported; no new error copy.
- **D9 No cancel:** like the Square export, the build and query are not stoppable; a full 3,660-day, all-bodies query can take up to ~20 s on the reference phone (CRS-004 budget measurement), shown by the indeterminate "Preparing" toast. Adding a Stop action is out of scope; **flagged**.
- **D10 MIME type:** the share step takes the MIME type from the file extension (`.csv` is `text/csv`, `.xlsx` unchanged).

## Review Focus

- A 2,600-row result exports 2,600 rows, not 2,500 (the stubbed search returns them; the query asked for `allRows: true`).
- A name with a comma/quote in Hebrew or English never breaks a CSV line (quoting test with `,`, `"`, line break).
- Hebrew export: CSV starts with the BOM; the xlsx sheet is right-to-left and the sheet name is valid.
- The filter changes while the export runs: the file uses the filter taken at the tap.
- The share sheet gets the right MIME type for a `.csv` (an `.xlsx` MIME would make mail apps mislabel it).
- Zero rows / failed query at tap time: error toast, button re-enabled, no stuck "Preparing" toast.

---

## File structure

- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table.dart`: `CrossingTable`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_csv.dart`: `buildCrossingTableCsv`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_sheet.dart`: `buildCrossingTableWorkbook`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_table_bytes.dart`: `CrossingExportFormat`, `buildCrossingTableBytes`.
- Create `packages/shared_export_xlsx/lib/src/crossings/crossing_export_file_name.dart`: `crossingExportFileName`.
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

**Files:** the three `crossings/` files above (table, csv, file name), the barrel, tests in `packages/shared_export_xlsx/test/crossings/`.

**Interfaces:**
- Produces: `final class CrossingTable { const CrossingTable({required List<String> headers, required List<List<String>> rows}); }` (asserts every row has `headers.length` cells).
- Produces: `Uint8List buildCrossingTableCsv(CrossingTable table)`.
- Produces: `String crossingExportFileName(DateTime from, DateTime to, CrossingExportFormat format)` (dates are UTC-flagged calendar dates as in `CrossingFilter`; throws `ArgumentError` when `to` is before `from`).
- Produces (declared here, used by Task 2): `enum CrossingExportFormat { xlsx, csv }` with `String get extension` (`xlsx`, `csv`).

- [ ] **Step 1: Failing tests.** `crossing_table_csv_test.dart`: `starts with the UTF-8 BOM`; `rows end with CRLF, header first`; `quotes a field with comma, quote and line break and doubles the quote` (field `a,"b"\nc` becomes `"a,""b""\nc"`); `keeps Hebrew and ℞ intact` (decode UTF-8 after BOM and compare); `2,600 rows give 2,601 lines`; `CrossingTable rejects a short row`. `crossing_export_file_name_test.dart`: `2026-01-05 to 2026-12-31 as xlsx is gann-degree-crossings_2026-01-05_2026-12-31.xlsx`, the csv extension, and the reversed range throws.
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
- Produces: `({List<String> headers, List<List<String>> rows}) crossingExportTable(List<Crossing> crossings, ZodiannLocalizations l10n, LocalTimeZone zone, {required bool hebrew})` (a record, so `feature_wheel` need not know `CrossingTable`; the app converts).
- New ARB keys (en + he, each with `@key` description): `crossingsExportSheetName` ("Degree crossings"), `crossingsExport` ("Export"), `crossingsExportXlsx` ("Excel (.xlsx)"), `crossingsExportCsv` ("CSV (.csv)"), `crossingsExportSemantics` ("Export the degree crossings"). Hebrew text is the owner's to approve, as for earlier tasks.

- [ ] **Step 1: Failing test** `crossing_export_table_test.dart`: given crossings with a direct row, a retrograde row and a node row (mean), a zone with a UTC offset, English and Hebrew: headers equal the five localized header strings; row 1 cells equal the strings the on-screen table shows (assert against `wholeDegree`, `bodyName`, `signName`, the formatted date `d.M.yyyy  HH:mm` in the zone); retrograde cell is `℞ Retrograde`, node `℞ Mean`, direct `Direct`; a crossing 0.4 s before a minute shows that minute (rounding via `crossingDisplayInstant`); 2,600 inputs give 2,600 rows in order.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement; add the ARB keys and regenerate.
- [ ] **Step 4:** Run `feature_wheel` and `shared_ui` tests (l10n completeness tests included); expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): crossing table text and export strings`.

### Task 4: The Export button and menu (feature_wheel)

**Files:** `crossing_export_provider.dart`, `wheel_crossings_panel.dart`, tests `wheel_crossings_panel_export_test.dart`.

**Interfaces:**
- Produces: `enum WheelCrossingExportFormat { xlsx, csv }` (feature-local, so `feature_wheel` does not import `shared_export_xlsx`; the app maps it). `final class WheelCrossingExport { const WheelCrossingExport({required this.run, required this.busy}); final Future<void> Function(WheelCrossingExportFormat format, ZodiannLocalizations l10n) run; final ProviderListenable<bool> busy; }`. `final Provider<WheelCrossingExport?> wheelCrossingExportProvider`, default `null` (unbound: no button).
- Consumes: Task 3 strings; `ZodiannPanelHead(end:)`, the small button widget used elsewhere in `shared_ui` (`ZodiannButton`), and the menu widget the app already uses for selects (`ZodiannSelect` pattern in `wheel_crossing_filters.dart`; if no menu exists, a `showMenu`-based popup styled from theme).

- [ ] **Step 1: Failing widget tests** (override the search with a stub returning rows, bind a fake export): `no button when the export is unbound`; `no button... enabled with rows` (button present, enabled); `disabled while computing, with no rows, on a rejection, while busy`; `tap opens a menu with two items; choosing Excel calls run(xlsx, l10n) once, CSV calls run(csv)`; `the button is reachable by keyboard and has the semantics label`; `Hebrew layout mirrors (button at the start edge)`; `golden-free check that the head still shows title and counter`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement: the head's `end` is the Export button, shown only when `wheelCrossingExportProvider != null`; `ref.watch(export.busy)` disables it. Update the panel doc comment ("The Export button is ZOD-XLS-013's").
- [ ] **Step 4:** Run all `feature_wheel` tests and the ARCH-3 guard tests (the new provider must be added to the named-injection list if the guard enumerates them); expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): export button and format menu in the crossings panel`.

### Task 5: Controller, delivery MIME, wiring (app)

**Files:** `export_controller.dart`, `export_gateways.dart`, the DI file that binds providers, tests `apps/astro_mobile/test/export/crossing_export_test.dart` and the existing controller/gateway tests.

**Interfaces:**
- Consumes: `wheelCrossingSearchProvider` (`CrossingRun Function(CrossingQuery, onProgress)`), `crossingQueryFor(filter, zone, allRows: true)`, `wheelStateProvider`, `wheelTimeZoneProvider`, `crossingExportTable`, `buildCrossingTableBytes`, `crossingExportFileName`, `exportDeliveryProvider`, `toastControllerProvider` (all existing or from Tasks 1 to 4).
- Produces: `ExportController.runCrossings(ZodiannLocalizations l, WheelCrossingExportFormat format)`; the Square `run` keeps its signature. Internals: extract the preparing, build, save, toast and error flow into one private `_runJob(name, Future<ExportFile> Function() build, l)`; both entry points call it. A `crossingTableBuilderProvider` (default `buildCrossingTableBytes`) lets tests avoid isolates, as `exportBuilderProvider` does.
- Produces: `wheelCrossingExportProvider` bound in the app overrides to `WheelCrossingExport(run: ..., busy: exportControllerProvider)`.
- MIME: `exportMimeType(File file)` by extension in `export_gateways.dart` (`.csv` → `text/csv`, otherwise the xlsx type).

- [ ] **Step 1: Failing tests** (fake search run, fake delivery, fake toast controller, as `export_controller_test.dart` does): `asks for allRows: true with the current filter`; `a 2,600-row answer is built and delivered whole` (acceptance 1; the table handed to the builder has 2,600 rows); `columns equal crossingExportTable's output` (acceptance 2, with Task 3's own tests); `file name is gann-degree-crossings_<from>_<to>.csv`; `filter changed after the tap does not change the file`; `Rejected, Failed and empty answers show the unexpected error toast, free the controller and are reported`; `a second export while one runs does nothing (also across Square and crossings)`; `toast goes preparing, then saved with Share`; MIME test for `.csv` and `.xlsx`; a binding test that `appOverrides` binds `wheelCrossingExportProvider`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement. Read everything (filter, zone, clock, l10n, search, delivery) before the first `await` (existing D9 dispose-safety rule); await `run.result`, with the search run's isolate error also ending as the unexpected failure.
- [ ] **Step 4:** Run all of `apps/astro_mobile`'s tests, one package at a time (low memory), plus `<dart> analyze` and format over the changed packages; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-013): run the crossing export through the shared export flow`.

### Task 6: Device check, docs, verification

- [ ] **Step 1:** On the physical phone (never an emulator; never overwrite or remove the installed app without approval, per memory): extend `apps/astro_mobile/integration_test/export_status_test.dart` or add `crossing_export_test.dart` that runs the real search for a range with the busiest filter, exports csv and xlsx, and compares the row count to `queryCrossings(allRows: true).total`. A range with more than 2,500 rows may not exist for any single filter; if none does, the criterion is proved by the Task 5 stub test plus the existing CRS-004 `allRows` coverage, and the task notes say so.
- [ ] **Step 2:** Open the produced `.xlsx` in LibreOffice (headless convert to csv and compare) and note Excel/Google Sheets checks as pending for the owner, the same way earlier XLS tasks did.
- [ ] **Step 3:** Update the task file (status, criteria ticks, notes), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, plan path, Technical Decisions D1 to D10, Verification with commands and the commit they cover, Git State). No approval history in the docs (memory).
- [ ] **Step 4:** Whole-branch independent code review (`requesting-code-review`), fix important findings test-first, rerun verification (`verification-before-completion`), then commit, push and open the PR per Section 8. Scan the diff for device identifiers before the push (memory).

## Risks and open items

- **Owner to confirm:** D4 (file name from the date range), D9 (no Stop action for a long full-range query), the Hebrew strings.
- The Excel and Google Sheets openings are owner checks, as for the other export tasks.
- The Moon is excluded by the filter's "all bodies" default (WH-20); the export follows the filter, so a Moon-only export is possible when the Moon is chosen.
- Task 4's menu widget: if `shared_ui` has no popup menu, the task adds the smallest themed one (`showMenu`) rather than a new component; a larger component is a separate task.
