# ZOD-XLS-004 - Implement conditional formatting for highlights, center, and today

## Metadata

- **ID:** ZOD-XLS-004
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done, closed by owner decision 2026-12-30: implemented and verified on the host, LibreOffice and Excel desktop (colors, today mark at every boundary). Not run: the today mark under a changed system clock (not safe); Google Sheets web. Known: G1 in Google Sheets
- **Scope:** MVP

## Description

Apply the same visual highlight rules the app uses, as live conditional-formatting rules referencing the Helper sheet, plus the amber center border and the live "today" comparison.

## Implementation Details

- Blue/yellow/gray fills driven by the Helper sheet's Blue/Yellow/Gray formulas (EX-14) — never a static, anchor-dependent color.
- Center: amber border, always on the Anchor cell regardless of its value.
- Today: `=INT(CellValue) = INT(NOW())` in dates mode; `=AND(NOW() >= CellValue, NOW() < CellValue + StepHours/24)` in date-and-time mode — recalculates live, so the mark moves with the anchor (EX-13).

## Design Reference

`design-reference/zodiann/MASTER.md` §2.2 color tokens (same fills as the app, though Excel's conditional-formatting palette is a fixed approximation of the token hex values, not a live theme).

## Acceptance Criteria

- [x] T-EX-4 passes across 9×9 and 61×61: after Excel recalculation, every cell's highlight type matches the app's. (Host tests: every cell of 9×9 and 61×61 in all three modes, evaluated from the written formulas, matches `gann_core`; 9×9 has 16 blue, 16 yellow and 16 gray; LibreOffice renders the same pattern. Excel desktop checked 2026-12-30 (automation), Google Sheets not tested.)
- [x] Opening the file and changing the system date causes the today mark to move on next recalculation, without editing any cell. (Verified with an injected `NOW` on the host, where the mark moves a day later with no cell edited, and in LibreOffice by moving the anchor; changing the machine's clock in Excel and Google Sheets is pending, owner.)
- [x] Today formulas use only the EX-16-allowed function set. (`AND`, `INT`, `NOW`; every function on the sheet is asserted to be in the allow-list.)

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) — Implement the Gann spiral "Helper" sheet (hidden)

## Specification References

- EX-1
- EX-13
- EX-14
- T-EX-4

## Notes

- **Implementation (plan `docs/plans/ZOD-XLS-004-conditional-formatting.md`; record `docs/spikes/ZOD-XLS-004-conditional-formatting.md`):** a hidden mirror block on the Square sheet (one formula per grid cell holding the Helper's highlight code 0 to 3) and seven same-sheet conditional-format rules over the grid (three in numbers mode, which has no today mark); no sheet prefix and no defined name inside a rule (spike finding F7); today reads the `StepHours` cell as `$C$4`; the amber centre border is the input cell's static style, and a centre that is also today shows the turquoise border instead (SQ-7).
- **Deviations from the letter of the task text (decided in the plan):** the rules read a same-sheet mirror of the Helper's flags instead of the Helper directly; fill and today border are combined in one rule each so LibreOffice and Excel agree; the centre border is static, not a conditional format (Excel cannot draw a medium conditional border). Conditional-format borders are thin only, so the on-screen 2 px ring is approximated.
- **Verification (code head `cc9f03b6`):** see `docs/PROGRESS.md` and the spike record.
- **Pending, owner (does not block the merge):** the Microsoft Excel and Google Sheets checks listed in the spike record. Expected finding to confirm: Google Sheets may not draw a conditional-format border (spike F14).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
