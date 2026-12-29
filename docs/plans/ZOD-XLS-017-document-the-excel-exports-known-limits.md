# ZOD-XLS-017 Document the Excel Export's Known Limits Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential). No task is independent enough for subagents: Tasks 2 to 4 share the same ARB keys and the same `DetailsSheetText` type.

**Goal:** The user is told about the Excel file's three known limits at the right moments: an anchor before 1900 is refused before any file is built, with a message that names the cause and the remedy; and the `Details` sheet says, in plain language and in the app's language, that the file must be exported again to change its size or mode, and that it has no time zone.

**Architecture:** Nothing new is validated: `SquareSheetInput.fromConfig` already throws `XlsxExportException(anchorBefore1900)` while `ExportController._runJob` is still in `prepare()`, before the "preparing" toast and before the builder isolate starts. What is missing is the message: today it ends as the generic `ExportFailure.unsupported` toast. The plan gives that one problem its own failure and toast, and adds two rows to the `Details` sheet, written through the same `DetailsSheetText` / `XlsxExportText` path ZOD-XLS-016 built. The other two refusals (`rangeBeyondExcelMax`, `crossesFebruary1900`, `stepHoursOutOfRange`, `unsupportedOrientation`) keep the generic toast.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned SDK called by path, see memory "FVM launcher swallows exit codes"), `gen-l10n` in `packages/shared_ui`, Riverpod 3.5.0.

**Spec:** `assets/zodiann-specification.md`, "Limits that will remain in the file" (line 253); EX-6 (error with explanation); task file `docs/development/excel-export/ZOD-XLS-017-document-the-excel-exports-known-limits.md`. Dependencies ZOD-XLS-006 (Details sheet) and ZOD-XLS-010 (toast states) are Done and merged; ZOD-XLS-016 (merged, PR #195) is the localization this builds on.

## Global Constraints

- Formulas, defined names and the hidden Helper sheet do not change (L-15, L-17, EX-16). Only visible text in the Details sheet changes.
- Visible strings go through ARB files in English and Hebrew (L-8).
- The Details sheet keeps its existing rows and formulas; the new rows are inserted before "Not advice", which stays last and separate (ZOD-XLS-017 Notes: the disclaimer is not a file limit). Every row number is read through `DetailsLayout.rowOf`, so the today formulas follow.
- The sheet carries no other limits text than the two below (no third row for 1900: an export with an anchor before 1900 never produces a file).
- No new dependency; no commit or push to `main`.

## Decisions (D)

- **D1 Where the 1900 check lives:** nowhere new. It already runs before file generation (in `prepare()`, on the main isolate, before the toast); Task 2 proves that with a test (the builder is never called, no "preparing" toast is shown) instead of adding a second check.
- **D2 The 1900 message:** a new `ExportFailure.anchorBeforeExcelStart` mapped from `XlsxExportProblem.anchorBefore1900`, with its own toast `exportErrorAnchorBefore1900`: "Export failed: Excel can't hold dates before 1900. Choose a later anchor date and try again." (cause and remedy, as EX-6 and the existing three toasts). It applies to the `.csv` cell-list export too, because that export shares the snapshot and its refusals today (`cell_list_csv_export_test.dart:171`); the wording is therefore about the anchor date, not about the file format.
- **D3 Two Details rows, no export-time toast for the other limits:** the task's Implementation Details say "Details sheet and/or export-time copy". These two are properties of the file, not failures of an export, so they get a row each and no toast.
  - `limitReExport` (every mode): label "Changing size or mode", value "The size and the mode can't be changed inside this file. Export again from the app to change them."
  - `limitNoTimeZone` (**date-and-time mode only**, like `step`): label "No time zone", value "This file has no time zone. On days when the clock jumps for daylight saving, a cell may show a different hour than the app."
- **D4 Time zone row only in date-and-time mode (needs owner confirmation, see open items):** the limit exists only where a time of day exists; the Dates and Numbers sheets have no hour to be wrong. The spec lists the limit without a mode, so the alternative is the row in every mode.
- **D5 Hebrew wording** is mine and goes to the owner for review, as ZOD-XLS-016's did; it is not final until the owner has read it.
- **D6 Row order:** `... readingNote, limitReExport, limitNoTimeZone, notAdvice`. English output of the existing rows stays byte-identical except that "Not advice" (and nothing else) moves down by one or two rows.

## Review Focus

- That D1 is true: no path reaches the builder or shows the "preparing" toast with an anchor before 1900, in dates and date-and-time mode, from both the xlsx and the csv entries.
- Row shifts: every consumer of `DetailsField` order (layout, sheet, text and audit tests, `export_bytes`, `cached_values_audit`) and the today formulas' row references.
- Hebrew right-to-left rendering of the long rows (wrapping, row height, as the existing `readingNote` row does with `longText`).

## File structure

| File | Change |
|---|---|
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated `zodiann_localizations*.dart`) | 5 keys: `exportErrorAnchorBefore1900`, `xlsDetailsLimitReExportLabel`, `xlsDetailsLimitReExport`, `xlsDetailsLimitNoTimeZoneLabel`, `xlsDetailsLimitNoTimeZone` |
| `apps/astro_mobile/lib/src/export/export_failure.dart` | new `ExportFailure.anchorBeforeExcelStart`; `exportFailureOf` maps the problem |
| `apps/astro_mobile/lib/src/export/export_controller.dart` | `_showError` case |
| `apps/astro_mobile/lib/src/export/xlsx_export_text.dart` | pass the four Details strings |
| `packages/shared_export_xlsx/lib/src/details/details_layout.dart` | two `DetailsField` values, `fields()` omits `limitNoTimeZone` outside date-and-time |
| `packages/shared_export_xlsx/lib/src/details/details_sheet_text.dart` | four fields with English defaults, `label()` cases |
| `packages/shared_export_xlsx/lib/src/details/details_sheet.dart` | write the two rows (long text) |
| Tests | `export_failure_test`, `export_controller_test`, `cell_list_csv_export_test`, `xlsx_export_text_test`, `details_layout_test`, `details_sheet_test`, `details_text_test`, `export_bytes_test`, `cached_values_audit_test`, the translated-names audit |

## Task 1: ARB strings

- [ ] Add the five keys to `app_en.arb` with `@` descriptions (ZOD-XLS-017) and to `app_he.arb`; run `gen-l10n` with the pinned SDK; confirm the generated files change only by these keys.
- [ ] Commit: `feat(ZOD-XLS-017): add the limits strings`.

## Task 2: the 1900 refusal, test-first (criterion 1)

- [ ] **Red:** in `export_failure_test.dart`, `XlsxExportException(anchorBefore1900)` maps to `anchorBeforeExcelStart` while the other problems stay `unsupported`. In `export_controller_test.dart`: with a dates-mode and a date-and-time-mode anchor before 1900 (real `SquareSheetInput.fromConfig`, not a faked builder), `run` shows exactly one toast, the new error text in English and Hebrew, the builder override is never called, no preparing toast appears, the button is enabled again. Same for `runCellListCsv`.
- [ ] Run; confirm they fail because the text is the generic one.
- [ ] **Green:** the enum value, the mapping, the `_showError` case.
- [ ] Run the export tests of `apps/astro_mobile`; commit `feat(ZOD-XLS-017): refuse an anchor before 1900 with its own message`.

## Task 3: the Details rows, test-first (criterion 2)

- [ ] **Red:** `details_layout_test` (order: `limitReExport` and `limitNoTimeZone` sit between `readingNote` and `notAdvice`; `limitNoTimeZone` only in date-and-time), `details_sheet_test` (the rows' label and value in each mode; "Not advice" still last and present; the today formulas point at the right rows), `details_text_test` (English defaults). Update the existing row-number expectations.
- [ ] Run; confirm failure for the missing fields.
- [ ] **Green:** the layout, text and sheet changes; wrap the two values with `longText` as `readingNote` does.
- [ ] Run the package's tests (`export_bytes_test`, `cached_values_audit_test`, the audits) and fix only row-number expectations; commit `feat(ZOD-XLS-017): document the file limits in the Details sheet`.

## Task 4: the localized mapper, test-first

- [ ] **Red:** in `xlsx_export_text_test.dart`, English and Hebrew `exportTextFor` carry the four strings (Hebrew non-empty, different from English, no leftover placeholders).
- [ ] **Green:** pass them in `exportTextFor`.
- [ ] An end-to-end test builds a real Hebrew date-and-time workbook through `buildExportBytes` and checks the two rows in the XML (shared strings), the right-to-left flag and that "Not advice" is the last row.
- [ ] Commit `feat(ZOD-XLS-017): localize the limits rows`.

## Task 5: verification and documents

- [ ] `dart format`, `analyze` and the tests of `shared_export_xlsx`, `shared_ui` and `apps/astro_mobile`, one package at a time (low memory; rerun only what is unrun after an interruption).
- [ ] LibreOffice opens an English and a Hebrew date-and-time export; the two rows are readable and wrap (screenshot into `docs/spikes/ZOD-XLS-017-*` as ZOD-XLS-016 did, if it did).
- [ ] On the physical phone, the side-by-side test app only (`com.zodiann.app.devicetest`, never the installed app): set a dates-mode anchor before 1900, tap Export, see the new toast with no file saved; export a valid date-and-time square and read the rows' text from the saved file.
- [ ] Independent whole-branch code review; resolve the important findings test-first.
- [ ] Tick both criteria in the task file with their evidence; update `TASKS.md` and `PROGRESS.md` (Current Task, Completed, Next Recommended: none remain in Excel Export, Verification, Git State, Technical Decisions D1 to D6). Excel and Google Sheets openings stay pending with the owner, as for every Excel task, and are not claimed.
- [ ] Commit, push, PR; then `docs(ZOD-XLS-017): record PR link`.

## Risks and open items

- **Needs owner decision (D4):** show the no-time-zone row in date-and-time mode only (recommended), or in every mode.
- **Owner review (D5):** the Hebrew wording of the five strings.
- Row shifts in tests are mechanical but wide; the plan relies on `rowOf` and the audits to catch a missed one.
- The 1900 message also appears for the CSV export; if the owner wants the CSV exempt (a CSV has no 1900 limit) that is a separate behavior change, outside this task.
- Excel and Google Sheets openings of the new rows are not claimed (owner).

## Plan review

_Pending._
