# ZOD-XLS-012 - Enforce Excel formula-compatibility constraints

## Metadata

- **ID:** ZOD-XLS-012
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Not Started
- **Scope:** MVP

## Description

Codify and enforce, as a reviewable constraint across all of `excel-export/`, that only basic cross-compatible functions are ever used in generated formulas.

## Implementation Details

- Maintain an explicit allow-list (addition, multiplication, SQRT, MOD, ROUNDUP/ROUNDDOWN, IF, AND, NOT, INT, NOW) used by every formula-writing code path in [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) through 006.
- No dynamic array functions, no custom/user-defined functions, no macros (EX-16) — add a lint/review check over the generated XML that flags any function outside the allow-list.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] An automated check over the generated workbook's formula strings confirms every function used is on the allow-list.
- [ ] T-EX-5's cross-app compatibility (Excel/LibreOffice/Google Sheets) continues to pass.

## Dependencies

- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) through [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md)

## Specification References

- EX-16

## Notes

- **From ZOD-XLS-005 (2026-12-27):** the EX-16 allow-list also holds `CHOOSE`, `WEEKDAY`, `ADDRESS`, `ROW`, `COLUMN` and the operators `+`, `*`, `/`, `<`, `=`; the Cell list uses them. Per mode the Cell list's exact function sets are asserted in `test/cell_list/cell_list_sheet_test.dart`.

_No additional notes._

- **From ZOD-XLS-006 (2026-12-27):** the allow-list also holds `INDEX`, `MATCH` (exact, one column) and `ISNUMBER`; the Details sheet uses them (with `IF`, `AND`, `INT`, `NOW`). The Details sheet's function set is asserted in `test/details/details_sheet_test.dart`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
