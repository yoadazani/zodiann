# ZOD-XLS-012 - Enforce Excel formula-compatibility constraints

## Metadata

- **ID:** ZOD-XLS-012
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Implemented, host verified; Excel and Google Sheets checks pending (owner)
- **Scope:** MVP

## Description

Codify and enforce, as a reviewable constraint across all of `excel-export/`, that only basic cross-compatible functions are ever used in generated formulas.

## Implementation Details

- Maintain an explicit allow-list (addition, multiplication, SQRT, MOD, ROUNDUP/ROUNDDOWN, IF, AND, NOT, INT, NOW) used by every formula-writing code path in [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) through 006.
- No dynamic array functions, no custom/user-defined functions, no macros (EX-16) — add a lint/review check over the generated XML that flags any function outside the allow-list.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] An automated check over the generated workbook's formula strings confirms every function used is on the allow-list. (`test/export/formula_policy_audit_test.dart`: all 3 modes x sizes 3, 9, 61; reads cell, conditional-format, data-validation and defined-name formulas and the package parts; mutation tests prove each place and marker is audited.)
- [ ] T-EX-5's cross-app compatibility (Excel/LibreOffice/Google Sheets) continues to pass. (Host evidence: the existing recalculation audit and the whole package suite pass, and the nine generated workbooks are byte-identical to those before this task, so the LibreOffice results of ZOD-XLS-004 to 007 are unchanged; open in Excel and Google Sheets with no error or repair prompt: pending, owner. Not claimed.)

## Dependencies

- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) through [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md)

## Specification References

- EX-16

## Notes

- **From ZOD-XLS-005 (2026-12-27):** the EX-16 allow-list also holds `CHOOSE`, `WEEKDAY`, `ADDRESS`, `ROW`, `COLUMN` and the operators `+`, `*`, `/`, `<`, `=`; the Cell list uses them. Per mode the Cell list's exact function sets are asserted in `test/cell_list/cell_list_sheet_test.dart`.

- **From ZOD-XLS-012 (2026-12-29):** the allow-list is `allowedFormulaFunctions` in `packages/shared_export_xlsx/lib/src/ooxml/formula_policy.dart` (17 functions). To extend it, edit the list **and** `test/ooxml/formula_policy_test.dart`, then the function-set test of the sheet that uses the function. It is enforced twice: the audit test over the written bytes (CI), and a debug-only `assert` in `sheet.dart` (`_formulaText`, the data-validation bounds) and in the workbook writer (defined names), which fire when a sheet or workbook is serialized; release builds compile the asserts out, so release output and speed are unchanged. Operators are not restricted.

- **From ZOD-XLS-006 (2026-12-27):** the allow-list also holds `INDEX`, `MATCH` (exact, one column) and `ISNUMBER`; the Details sheet uses them (with `IF`, `AND`, `INT`, `NOW`). The Details sheet's function set is asserted in `test/details/details_sheet_test.dart`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
