# ZOD-XLS-006 - Implement the "Details" sheet

## Metadata

- **ID:** ZOD-XLS-006
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Not Started
- **Scope:** MVP

## Description

Build the metadata sheet: mode, size, anchor, today's cell and position, spiral direction, angle-measurement explanation, and creation date.

## Implementation Details

- Static-at-export-time content (not live formulas) per EX-3, except where explicitly noted otherwise is needed — confirm with EX-3's literal field list: mode, size, anchor date, the cell of today and its position in the Square sheet, spiral direction, how the angle is measured, creation date.
- **Disclaimer (R-5).** The sheet also carries the fixed disclaimer, the same sentence as the About screen's "Not advice" notice (ZOD-ABT-005; ARB key `aboutNotAdviceText`): "Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell." R-5's mitigation says "a fixed disclaimer on the About page and in the export", and EX-3's field list has none, so this is an R-5 addition to that list. Localized through ZOD-XLS-016.

## Design Reference

No direct design reference in `design-reference/` — structure fully specified in EX-3 and Appendix E.

## Acceptance Criteria

- [ ] All fields listed in EX-3 are present with correct values for the exported square.
- [ ] Sheet order is Square, Cell list, Details — exactly as Appendix E specifies.
- [ ] The Details sheet carries the same disclaimer sentence as the About screen's "Not advice" notice (R-5; not an EX-3 field), in the export's language (ZOD-XLS-016); it is static text, not a formula.

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell

## Specification References

- EX-3
- Appendix E

## Notes

- **Gap filed by ZOD-ABT-005 (2026-12-24, product-owner approved).** The disclaimer above was missing from this task, EX-3 and ZOD-XLS-017. ZOD-ABT-005's criterion 2 (the disclaimer is confirmed in the export) stays open until this task ships it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
