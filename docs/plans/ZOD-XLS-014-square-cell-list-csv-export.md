# ZOD-XLS-014 Square of Nine "Cell list" CSV Export Implementation Plan

> **Superseded 2026-12-30.** The owner decided that the only export is the Excel workbook; the feature this plan describes was removed (see `docs/development/excel-export/ZOD-XLS-014-implement-square-of-nine-cell-list-csv-export.md`). The plan is kept as history.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax. No task is independent enough for subagents (each builds on the previous one's interface).

**Goal:** From the Square of Nine screen, the user can export the cell list alone, as a plain data `.csv` (no formulas, no formatting), through a two-item menu on the existing Export button, and hand it to the existing save/share flow.

**Architecture:** `shared_export_xlsx` gets a pure CSV builder next to the Cell list sheet: it turns the same `SquareSheetInput` the xlsx export uses into the Cell list's columns as static values and encodes them with the existing `encodeCsv` (ZOD-XLS-013), on a background isolate. The app's `ExportController` gets a third entry point on the shared `_runJob` flow (the toast, the delivery and the error handling are reused as they are). `shared_ui`'s `ZodiannTopBarAction` gets an optional menu, so the primary Export action opens "Export to Excel / Export cell list (CSV)"; the app shell supplies the two items.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK, called by path, see memory "FVM launcher swallows exit codes"), Riverpod 3.5.0, `shared_ui` `MenuAnchor`-based menu.

**Spec:** `assets/zodiann-specification.md` "Other formats" table (line 265: "csv, Square of Nine, The cell list only"), EX-2 (the Cell list's columns), EX-4 (file name style), EX-6/EX-7 (status toast, share). Task: `docs/development/excel-export/ZOD-XLS-014-implement-square-of-nine-cell-list-csv-export.md`. Sheet it flattens: `docs/plans/ZOD-XLS-005-cell-list-sheet.md`. Design: `design-reference/zodiann/MASTER.md` section 5 (screen actions: Save and Export to Excel); it has no CSV entry point, so the menu is a decision (D1).

## Global Constraints

- Commands: `<flutter>` and `<dart>` mean the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter` and `dart`, with that folder on `PATH` for nested calls); `gen-l10n` runs in `packages/shared_ui`. Run one package at a time (low memory).
- Heavy work never runs on the UI isolate (ARCH-1): the CSV is built in `Isolate.run`, with plain-data arguments only.
- Visible strings go through ARB files, English and Hebrew (L-8). The file name is never translated.
- `shared_export_xlsx` depends only on `archive`, `gann_core`, `flutter`; it imports no feature package. The CSV builder adds no dependency (it uses `encodeCsv`).
- No formula and no style in the CSV, so the EX-16 allow-list audit (xlsx only) is untouched. The xlsx export's behaviour and its files do not change; `buildCellListSheet` is not edited.
- No commit or push to `main`; no new dependency.

## Decisions (D)

- **D1 Entry point:** the Square screen's primary top-bar action "Export to Excel" opens a menu with two items: "Export to Excel" (today's behaviour, unchanged) and "Export cell list (CSV)". On a phone the action is the same icon button and opens the same menu. Above phone width the button keeps its label and gains no new chevron or icon (the design reference has none; the menu is exposed to assistive technology by a semantics hint and the expanded state, Task 2). The menu has the look of the app's other menus (`surface-2`, `line` outline, `ZodiannRadius.control`, `MenuItemButton`, 44 px items, as `CrossingExportButton` and `saved_square_row.dart` do).
- **D2 Columns:** the Cell list sheet's columns for the mode, in the sheet's order and with its headers: numbers mode `Number, Square, Square root, Ring, Angle, Direction, Highlight, Position`; dates `Number, Date, Day, Ring, ...`; date and time `Number, Date, Day, Time, Ring, ...`. One row per cell in spiral order (`k = 0` first, the centre), `size * size` rows, a header row. The columns come from `CellListLayout.columns(mode)`, so a change to the sheet changes the CSV with it. The hidden label column is not a data column and is not written. "Position" is the cell's address in the exported workbook's Square sheet (`SquareLayout.cellRef`), exactly as in the Cell list sheet; the task says "same columns", so it stays, and it is recorded as the reading of the criterion (the CSV carries no Square sheet, the address is still the cell's place in the grid).
- **D3 Values:** static, computed once at export time, with the same arithmetic as the sheet's cached values (the sheet itself is not changed; a parity test, Task 1, fails if the two ever differ for serials 61 and later; D7 covers the weekday below). Numbers are written invariantly: `.` as the decimal separator, no grouping, an integer valued number without `.0`, a fractional one with Dart's shortest round-trip text (`1.4142135623730951`). Square root of a negative number is an empty field, as in the sheet. Date as `yyyy-mm-dd`, time as `HH:mm` (a spreadsheet cannot reorder an ISO date by its locale; the same rule as the crossings CSV, ZOD-XLS-013 D3), the weekday as its name, the direction and highlight as their texts. The Cell list sheet's Date and Time columns hold date and time values, so the CSV text is the one place the two differ, and the reason is recorded in the task Notes. A field never starts with `=`, `+`, `@` (the app writes all of them); a negative number legitimately starts with `-` and is not text (the formula-injection note of `encodeCsv` still applies: no user text is written).
- **D4 Language:** the headers and labels are the `CellListText` defaults (English), because the xlsx Cell list is English-only until ZOD-XLS-016. The builder takes the optional `CellListText` the sheet takes, so ZOD-XLS-016 passes one translation to both. The CSV is not translated here, and a mixed state (Hebrew toast, English headers) is the same as the xlsx's today.
- **D5 CSV format:** the same as ZOD-XLS-013 D5: UTF-8 with a byte-order mark, comma separator, CRLF line ends, RFC 4180 quoting through `encodeCsv`, a header row, a trailing CRLF. MIME `text/csv` (the delivery already chooses it from the `.csv` extension, ZOD-XLS-013 D10).
- **D6 File name:** `gann-square-of-nine_<mode>_<size>x<size>_cell-list.csv`, for example `gann-square-of-nine_dates_43x43_cell-list.csv`: the xlsx name (EX-4) with a `_cell-list` part and the `.csv` extension, so the two files of one square sit side by side and cannot be mistaken for each other. Fixed text, an enum name and digits only; never translated. The share-cache cleanup (`export_directory.dart`) already matches the `gann-square-of-nine_` prefix and `.csv` (ZOD-XLS-013), and a test pins it.
- **D7 Same limits as the xlsx:** the CSV is built from the same `SquareSheetInput.fromConfig`, so the same refusals apply (an anchor before 1900-01-01, a grid past 9999-12-31, a grid crossing the non-existent 29.2.1900, an unsupported spiral orientation) and end as the same error toast. A CSV has no Excel date system, so these limits are stricter than it needs; relaxing them for the CSV is a separate product decision and is not made here. In the date modes the weekday comes from the calendar date of the serial (`excelDateOfSerial`), never from serial arithmetic. **Before 1900-03-01 this differs from the xlsx Cell list:** Excel's 1900 leap-year bug makes the sheet's weekday one day off there (serial 1, 1900-01-01, shows Sunday; it was a Monday), and the CSV shows the true weekday so its date and weekday agree. A grid may end before serial 60 and still export, so the case is reachable; the difference is recorded in the task Notes.
- **D8 One export at a time:** the three entry points share the controller's in-flight flag (`exportControllerProvider`); the Export action is disabled while one runs, as today. The menu items are disabled with it.
- **D9 No cancel:** as for the other exports, the build is not stoppable and no Stop action is shown. A 61 by 61 square is 3,721 rows of a few short fields; Task 4 measures it on the phone.

## Review Focus

- The CSV's rows equal the xlsx Cell list's cached values for the same input in every mode (the parity test, sizes 3, 9 and 61, a numbers anchor and a date and date-and-time anchor, all at serial 61 or later; below serial 60 the weekday differs on purpose, D7, and has its own calendar test), so "values matching the cell list" is checked by a test and not by eye.
- The date text is ISO and does not depend on the device locale; the weekday is the true calendar weekday on both sides of 1900-03-01 (D7) and in a leap year.
- The BOM is first, quoting is applied by `encodeCsv`, the line count is `size * size + 1`.
- The existing Excel export through the same button still works and still reaches the same file, name and toast (regression test over the menu), and a keyboard reaches both menu items.
- A refused input (anchor before 1900) gives the existing error toast on the CSV path, frees the controller and leaves the buttons enabled.
- No change to the xlsx sheets, the Helper or the formula audit.

---

## File structure

- Create `packages/shared_export_xlsx/lib/src/cell_list/cell_list_csv.dart`: `cellListCsvTable`, `buildCellListCsv`, `cellListCsvFileName`.
- Create `packages/shared_export_xlsx/lib/src/cell_list/cell_list_csv_bytes.dart`: `buildCellListCsvBytes` (isolate).
- Modify `packages/shared_export_xlsx/lib/shared_export_xlsx.dart`: exports.
- Modify `packages/shared_ui/lib/src/widgets/zodiann_top_bar.dart`: `ZodiannTopBarAction.menu`.
- Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ regenerated localizations): new strings.
- Modify `apps/astro_mobile/lib/src/export/export_controller.dart`: `runCellListCsv`, a builder provider.
- Modify `apps/astro_mobile/lib/src/navigation/app_shell.dart`: the Square action's menu.
- Tests: `packages/shared_export_xlsx/test/cell_list/`, `packages/shared_ui/test/widgets/`, `apps/astro_mobile/test/export/`, `apps/astro_mobile/test/navigation/`, and an integration test in `apps/astro_mobile/integration_test/`.

---

### Task 1: The CSV builder, file name and isolate bytes

**Files:** `cell_list_csv.dart`, `cell_list_csv_bytes.dart`, the barrel, tests `cell_list_csv_test.dart`, `cell_list_csv_bytes_test.dart` in `packages/shared_export_xlsx/test/cell_list/`.

**Interfaces:**
- Consumes: `SquareSheetInput`, `CellListLayout`, `CellListText`, `SquareLayout.cellRef`, `encodeCsv`, `excelDateOfSerial`, `spiralCell`, `classifyHighlight` (`gann_core`), all existing.
- Produces: `({List<String> headers, List<List<String>> rows}) cellListCsvTable(SquareSheetInput input, {CellListText? text})` (a record, so tests read the cells without decoding bytes).
- Produces: `Uint8List buildCellListCsv(SquareSheetInput input, {CellListText? text})`: BOM, then `encodeCsv(headers, rows)` as UTF-8.
- Produces: `String cellListCsvFileName(SquareMode mode, int size)`: D6, with the same size validation and `ArgumentError` as `exportFileName` (it calls `exportFileName` and swaps the extension, so the rule lives in one place).
- Produces: `Future<Uint8List> buildCellListCsvBytes(SquareSheetInput input, {CellListText? text})` on `Isolate.run`, result equal to `buildCellListCsv(...)`.

- [ ] **Step 1: Failing tests.** `cell_list_csv_test.dart`: `numbers mode has Number, Square, Square root, Ring, Angle, Direction, Highlight, Position`; `dates mode swaps Square and root for Date and Day`; `date and time adds Time`; `row count is size squared, first row is the centre`; `starts with the UTF-8 BOM, CRLF line ends, line count size squared plus 1`; `numbers are invariant text` (`2`, `1.4142135623730951`, `22.5`, `-0.0` and an integer-valued double without `.0`, no grouping), plus a `SquareSheetInput` built directly with a negative numbers anchor (the app's `fromConfig` always uses 1) proving the empty root field and a leading `-`; `ISO date and HH:mm time`; `weekday from the calendar date` (1900-01-01 is Monday for a grid ending before serial 60, the one place it differs from the sheet; dates after 1900-03-01; 2000-02-29; a Sunday and a Saturday); `time rounds to the minute as the sheet does` (a sub-minute anchor in date-and-time mode shows the previous-day-safe minute, spike F2a); `parity with the xlsx`: for modes numbers, dates, datetime and sizes 3, 9, 61, with date and date-and-time anchors on or after 1900-03-01 (serial 61 or later, so the sheet's weekday is the true weekday; below serial 60 the weekday differs on purpose, D7), read back `buildCellListSheet(input)`'s cached values with `readCells` from `test/support/sheet_read.dart` (the private `Fixture` of `cell_list_sheet_test.dart` is not reusable) and assert every CSV field equals the formatted cached value (numbers by `num` equality, text exactly, Date and Time by their ISO conversion); `a text with a comma is quoted` (a `CellListText` with `,` and `"` in a header and a direction); `CellListText` translation changes headers and labels only. `cell_list_csv_bytes_test.dart`: `bytes on an isolate equal the direct build` for all three modes; `an invalid input throws the same type`. File name tests: `gann-square-of-nine_dates_43x43_cell-list.csv`, the three modes, an even or out-of-range size throws `ArgumentError`.
- [ ] **Step 2:** Run `<flutter> test test/cell_list` in `packages/shared_export_xlsx`; expect compile failures (undefined).
- [ ] **Step 3:** Implement D2 to D7; a private `_number(num)` formatter (integer-valued becomes `toInt().toString()`, else `toString()`).
- [ ] **Step 4:** Run the tests, then the package's whole suite (`<flutter> test` in `packages/shared_export_xlsx`; the sheet, the formula audit and the XLS-013 tests included) and `<dart> analyze` plus `<dart> format --set-exit-if-changed`; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-014): cell list csv builder, file name and isolate bytes`.

### Task 2: Strings and the top-bar menu (shared_ui)

**Files:** both ARB files (+ regenerate with the project's l10n command; list the generated files in the commit), `zodiann_top_bar.dart`, tests `zodiann_top_bar_menu_test.dart`.

**Interfaces:**
- New ARB keys (en + he, each with an `@key` description): `actionExportCellListCsv` ("Export cell list (CSV)"; Hebrew proposal "ייצוא רשימת תאים ל-CSV"), `actionExportMenuSemantics` ("Export options"; Hebrew "אפשרויות ייצוא"). The Excel item reuses `actionExportXlsx`. The Hebrew copy is a proposal for the owner to confirm, like the crossings menu labels.
- Produces: `final class ZodiannTopBarMenuItem { const ZodiannTopBarMenuItem({required String label, required VoidCallback? onPressed}); }` and an optional `List<ZodiannTopBarMenuItem> menu` on `ZodiannTopBarAction` (default empty = today's behaviour: a tap calls `onPressed`). With a non-empty `menu`, `onPressed` is ignored, a tap opens the menu (a `MenuAnchor` with the look of D1, first item auto-focused so the keyboard that opened it reaches the items), and the action is disabled when every item's `onPressed` is null. The semantics carry a hint that a menu opens (the action's `label` stays its name). With a non-empty menu the rendered button or icon button keeps `label` as its name and has a non-null `onPressed` (it opens the menu) while any item is enabled, and null when all are null, so the existing `top_bar_shell_test` assertions on `onPressed` and `isSemantics(label:, isButton: true, isEnabled: true)` stay valid.

- [ ] **Step 1: Failing widget tests:** `an action without a menu behaves as before` (the existing top-bar tests stay green); `with a menu, a tap opens it and shows the items`; `choosing an item calls its callback once and closes the menu`; `the keyboard opens it and reaches the first item`; `all items null disables the action`; `phone width shows the icon button and opens the same menu`; `Hebrew layout mirrors`; `the label is the accessible name and the menu is exposed (expanded state)`.
- [ ] **Step 2:** Run in `packages/shared_ui`; expect FAIL.
- [ ] **Step 3:** Implement and add the ARB keys; regenerate.
- [ ] **Step 4:** Run `shared_ui`'s whole suite, the root architecture tests (`<dart> test test/architecture`, `arb_keys_test.dart` included) and `<dart> run melos run l10n:check`; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-014): menu on the top-bar action and its strings`.

### Task 3: Controller and the Square screen's menu (app)

**Files:** `export_controller.dart`, `app_shell.dart`, `lib/src/export_files/export_directory.dart` (read only, pinned by a test), new test `apps/astro_mobile/test/export/cell_list_csv_export_test.dart`, and the existing tests the menu changes: `test/export/export_button_test.dart` (taps the button, lines 64 and 144), `test/navigation/top_bar_shell_test.dart` (button labels and enabled state, lines 116, 143, 152), `test/export_files/export_directory_test.dart` (the D6 cleanup test), `integration_test/export_share_test.dart` and `integration_test/export_status_test.dart` (tap the labelled button and expect an export). Each of those taps the button and then the menu item; with the menu open the text "Export to Excel" appears twice, so their finders name the menu item (`find.descendant(of: find.byType(MenuItemButton), ...)`) and the button by its type.

**Interfaces:**
- Consumes: Task 1 and 2; `_runJob`, `exportDeliveryProvider`, `squareStateProvider`, `squareTimeZoneProvider`, `squareClockProvider`, `squareConfigFromState` (existing).
- Produces: `ExportController.runCellListCsv(ZodiannLocalizations l)` on `_runJob` with the context string `'while exporting the cell list'`. It reads the Square state, zone and clock before the first `await` (the dispose-safety rule), builds the `SquareSheetInput` as `run` does, names the file with `cellListCsvFileName`, and builds through a new `cellListCsvBuilderProvider` (default `buildCellListCsvBytes`; tests replace it so they need no isolate).
- The `run`'s input-building code is shared with `runCellListCsv` through one private method (both need `SquareSheetInput.fromConfig`), so the two cannot drift.
- `app_shell.dart`: the Square route's primary action gets `menu: [Excel item (run), CSV item (runCellListCsv)]`, both `null` while `exporting`; `onPressed` is no longer used for it.

- [ ] **Step 1: Failing tests** (fake delivery, fake toast controller, fake builder, as `export_controller_test.dart` does): `runCellListCsv hands a .csv named for the mode and size to the delivery` (acceptance 1's file and name); `the bytes are those of the builder fed the current square's input`; `toast goes preparing, then saved with Share`; `a refused input (anchor before 1900) shows the existing error toast, frees the controller and does not call the builder`; `a second export while one runs does nothing, across Excel, crossings and CSV`; `the file saved from the real builder starts with the BOM and has size squared plus one lines` (real builder, no isolate stub, one test); the shell: `the Export action opens a menu with both items`, `Excel item still exports the xlsx exactly as before` (the existing shell test keeps its assertions, now through the menu), `CSV item exports the csv`, `both items are disabled while an export runs`; (in `export_files/export_directory_test.dart`) the cleanup removes a `gann-square-of-nine_*_cell-list.csv` older than the cutoff and keeps a fresh one (pins D6).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run all of `apps/astro_mobile`'s tests (one package at a time, low memory), then `<dart> analyze` and format over every changed package, and the root architecture tests; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-014): export the cell list as csv from the square screen`.

### Task 4: Device check, docs, verification

- [ ] **Step 1:** On the physical phone (side-by-side test app only; never replace or remove the installed app): first rerun the two updated integration tests, `export_share_test.dart` and `export_status_test.dart`; then `apps/astro_mobile/integration_test/cell_list_csv_export_test.dart` runs the real builder on an isolate and the real delivery for the largest square (61 by 61, 3,721 rows) in each mode, clears the export folder first, and asserts that each written file's data-line count is `3,721` and its first line is the mode's header row; it prints the whole-export time, recorded in the task notes (the build is expected to be far under the xlsx's 3 s budget).
- [ ] **Step 2:** Open a produced `.csv` in LibreOffice (headless convert, compare with the xlsx's Cell list sheet converted the same way) and note the Excel and Google Sheets openings, and Excel in a locale whose list separator is `;`, as owner checks, the way earlier XLS tasks did. This is where the task's single criterion ("opens cleanly ... values matching the cell list") is split into what is proven (host parity, LibreOffice, phone) and what stays with the owner.
- [ ] **Step 3:** Update the task file (status, criteria ticks, notes: the ISO date reading, the Position column, the English headers until ZOD-XLS-016, the same limits as the xlsx, and the true calendar weekday in the CSV against the xlsx Cell list's Excel-bug weekday before 1900-03-01, D7), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, plan path, Technical Decisions D1 to D9, Verification with commands and the commit they cover, Git State). No approval history in the docs.
- [ ] **Step 4:** Whole-branch independent code review (`requesting-code-review`), fix important findings test-first, rerun verification (`verification-before-completion`), then commit, push and open the PR per Section 8 of the workflow. Scan the diff for device identifiers before the push.

## Risks and open items

- **Entry point and Hebrew copy (D1, Task 2):** the menu is a new pattern on the top bar and the design reference does not show it; the Hebrew strings are proposals.
- The top-bar label stays "Export to Excel" and its wording is not changed here; the menu hint carries the second item (D1).
- **File name (D6)** and **the Position column (D2)** are choices within the task's wording; both are easy to change.
- **ZOD-XLS-016** will translate the headers and labels of both the xlsx Cell list and this CSV through the one `CellListText`; until then both are English (D4).
- A third copy of the app menu look now exists (`CrossingExportButton`, `saved_square_row.dart`, the top bar). Extracting one shared menu style is a worthwhile follow-up and is out of this task's scope.
- Excel and Google Sheets openings, and Excel in a `;` list-separator locale (which opens a comma CSV in one column), are owner checks.

## Plan review

### Round 1 (comprehensive) - verdict: needs user decision, now resolved

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | D7 (calendar weekday) and the parity test contradicted each other for dates before 1900-03-01, where Excel's 1900 leap-year bug makes the sheet's weekday one day off. | Needs user decision, decided: true calendar weekday. D7 states the rule, the parity test covers serial 61 and later, a separate calendar test covers dates below serial 60, and the difference is recorded in the task Notes. |
| I2 | Important | The menu breaks existing tests the plan did not list (`export_button_test`, `top_bar_shell_test`, two integration tests), and "Export to Excel" appears twice with the menu open. | Applied: Task 3 lists the four files, their finders name the menu item, and Task 4 reruns the two integration tests on the phone. |
| I3 | Important | The parity test named a private test fixture. | Applied: it reads cached values with `readCells` (`test/support/sheet_read.dart`). |
| I4 | Important | `melos run l10n:check` breaks the project's command convention. | Applied: `<dart> run melos run l10n:check`. |
| M1 | Minor | The D6 cleanup test belongs in `test/export_files/export_directory_test.dart`. | Applied. |
| M2 | Minor | Edge cases of the number text (`-0.0`, `22.5`, a negative numbers anchor) were not named. | Applied in Task 1. |
| M3 | Minor | The button's accessible name stays "Export to Excel" while the menu holds a CSV item. | Recorded in the risks: the label is not changed here and the menu hint carries the second item. |

Open items: the file name (D6), the Position column (D2), the English headers (D4) and the Hebrew copy are my proposals and are listed under Risks.

### Round 2 (focused) - verdict: approve after corrections, applied

Round 1's findings were confirmed resolved; the Task 3 test-impact list was checked against a repo-wide search and is complete.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | D1 pointed at D8 for the menu's accessibility; that is now Task 2. | Applied. |
| I2 | Important | D3 and the parity test did not state the serial-61 precondition D7 relies on. | Applied in D3 and Task 1. |
| M1 | Minor | The weekday difference was missing from Task 4's list of task Notes. | Applied. |
| M2 | Minor | A menu action must keep a non-null `onPressed` and its label so the `top_bar_shell_test` assertions hold. | Applied in Task 2. |

No open items beyond those under Risks.

## Implementation record

Built as planned, in four commits on the task branch (builder and isolate bytes; menu on the top-bar action and its strings; controller and shell; device tests), then the review fixes. Deviations from the plan, none of them a change of decision:

- The menu items have their own strings (`actionExportMenuXlsx`, `actionExportMenuCellListCsv`, `actionExportMenuHint`) instead of reusing `actionExportXlsx`, so the Hebrew menu label can read `ייצוא ל-Excel` while the top-bar label stays as it was. The hint is passed to the action as `menuHint`.
- `top_bar_shell_test.dart` needed no change: its assertions on the Export button (non-null `onPressed`, the label as its name) hold with the menu. `export_button_test.dart` and the two integration tests start the export through the menu; their assertions are unchanged.
- The widget tests pump fixed frames instead of `pumpAndSettle` once the menu is open with an export running (the indeterminate toast never settles).
- `export_status_test.dart` (on the phone) had overridden `exportDeliveryProvider` a second time since ZOD-XLS-011 and failed; it now fakes `fileExportDeliveryProvider`, with its assertions unchanged.
- The plan's LibreOffice check could not run (LibreOffice is not installed on this machine); the CSVs were parsed by an independent strict CSV reader instead, and the Excel and Google Sheets openings stay open for the owner.

## Code review (whole branch, one fresh reviewer, `ca018cff..1eab5b01`)

No Critical and no Important findings. Minor findings:

| # | Finding | Done |
|---|---|---|
| 1 | A whole double of 1e15 or more printed with `.0` or an exponent (unreachable from the app: the numbers anchor is always 1). | Applied test-first: whole numbers below 1e21 print without `.0`; `-0` is `0`. |
| 2 | With the first menu item disabled and the second enabled, nothing took the focus (unreachable today: the app disables both together). | Applied test-first: the first enabled item takes the focus. |
| 3 | `ZodiannButton` gets no `expanded` argument as `ZodiannIconButton` does; the state is reported through the outer `Semantics` and has a test. | Not changed (cosmetic). |
| 4 | No test reached a value of 1e15 or more. | Covered by the test added for finding 1. |
