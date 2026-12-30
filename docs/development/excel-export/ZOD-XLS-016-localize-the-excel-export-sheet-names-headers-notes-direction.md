# ZOD-XLS-016 - Localize the Excel export (sheet names, headers, notes, direction)

## Metadata

- **ID:** ZOD-XLS-016
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done: verified on the host, in Excel desktop and LibreOffice (2026-12-30); fixed on the way: D1 (Hebrew Square text cut), D2 (Hebrew "Not advice" reading order), D4 (Hebrew Cell list header under the filter arrow); Google Sheets Android 9x9 viewed, web NOT RUN
- **Scope:** MVP

## Description

Write all user-facing export text in the app's language at export time, while keeping formulas and defined names in fixed, locale-independent English.

## Implementation Details

- Sheet names, column headers, and notes are written in the app language at export time (e.g., "Square" sheet stays "Square" in English; translate per L-15).
- Sheet reading direction (RTL/LTR) is set by the export language (L-16) — **this is distinct from the Square sheet's own LTR-always grid ([ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md)/SQ-21)**, which stays LTR regardless; only the surrounding sheet chrome (Cell list, Details) follows language direction.
- Defined names (`Anchor`, `StepHours`) stay in English in both languages, so formulas remain byte-identical and functional in any Excel locale (EX-17 equivalent / L-17).

## Design Reference

No direct design reference applies to file content; translated string sourcing follows the ARB-file pattern from `localization/` (ZOD-L10-001).

## Acceptance Criteria

- [x] A Hebrew-language export has translated sheet names/headers/notes, RTL sheet direction, but formulas and defined names unchanged from the English export.
  Verified on the written XML (all three modes). 2026-12-30: Excel 16.0 and LibreOffice 26.8 opened 6 Hebrew workbooks (sizes 9 and 61, all modes): sheet names, direction, formulas and validation correct; found and fixed the cut text on the Square sheet (see the verification record). Google Sheets not tested.
- [x] The underlying formula syntax is verified identical byte-for-byte between an English and a Hebrew export of the same square (only labels/direction differ).

**Reading of criterion 2 (owner decision, 2026-12-29):** the Square, Cell list and Details sheet names are translated (the Helper stays `Helper`), and the Cell list and Details formulas, the conditional-format and validation formulas and the defined-name targets contain those names. Criterion 2 therefore holds as: identical once the translated sheet names are mapped back to the English ones; the Square sheet's own formulas and the Helper's are identical with no mapping, and the defined names stay `Anchor` and `StepHours`. Verified by `apps/astro_mobile/test/export/localized_export_test.dart`.

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — Implement the "Cell list" sheet
- [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) — Implement the "Details" sheet
- ZOD-L10-001

## Specification References

- L-15
- L-16
- L-17

## Notes

- **From ZOD-XLS-005 (2026-12-27):** the Cell list takes `CellListText` (headers, seven weekday names Sunday first, eight compass names west first, the Center, Between and highlight names) and a `rightToLeft` flag; the translated texts sit in a hidden label column, so the formulas are byte-identical in every language (a test asserts it for the same sheet names). If the Square sheet's name is translated, the Cell list's formulas differ by that name; pass it as `squareSheetName` and settle it here.

- **From ZOD-L10-001 (2026-11-14):** the app's translations live in `packages/shared_ui/lib/l10n/` (`ZodiannLocalizations`, `package:shared_ui`; PO decision N1). This task decides how `shared_export_xlsx` gets the sheet names and headers: either the caller passes in localized strings, or the package depends on `shared_ui` if it is a Flutter package.

- **From ZOD-L10-007 (2026-11-14):** entity names (signs, bodies, aspects, directions) come from `ZodiannLocalizations` via `ZodiannEntityNames` by key. The export layer receives keys and localizes at export time. The Cell list direction column is a live formula (EX-14), and `directionName` supplies the labels it selects from.

- **From ZOD-XLS-006 (2026-12-27):** the Details sheet takes `DetailsSheetText` (the field labels, the three mode names, the two "today" texts, the spiral-direction sentence, the angle rule, the reading note and the disclaimer) and a `rightToLeft` flag; the Hebrew disclaimer is `aboutNotAdviceText` of `app_he.arb`, the angle rule is shared with the Square legend. The sheet name defaults to `Details` and the other sheets' names are parameters (`squareSheetName`, `cellListSheetName`), also used in the lookup formula.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
