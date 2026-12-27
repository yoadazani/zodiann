# ZOD-XLS-007 - Implement cached values + recalculate-on-open flag

## Metadata

- **ID:** ZOD-XLS-007
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Implemented, host + LibreOffice verified; Excel and Google Sheets pending (owner)
- **Scope:** MVP

## Description

Ensure every formula cell also carries a computed cached value at generation time, so the file previews correctly in apps that don't calculate, while still being flagged to recalculate when properly opened.

## Implementation Details

- Write both the formula string and its computed result into every formula cell's XML (standard OOXML `<f>`/`<v>` pair).
- Set the workbook's `fullCalcOnLoad` (or equivalent) flag so Excel/LibreOffice/Google Sheets recalculate on open rather than trusting stale cached values forever.

## Design Reference

No direct design reference applies — file-format correctness requirement.

## Acceptance Criteria

- [ ] T-EX-5 passes: file opens in Excel, LibreOffice, and Google Sheets with no errors; recalculation leaves all cached values unchanged (i.e., they were already correct). (Host: the audit recalculates every formula cell of every sheet of the assembled workbook and equals the cache at the export moment; LibreOffice: always-recalculate and never-recalculate give identical CSVs for all four sheets, no error values; open in Excel and Google Sheets with no error or repair prompt: pending, owner. Read at the export moment, with the Details today cells as the volatile exception: see Notes.)
- [x] A naive preview tool that doesn't execute formulas still shows correct-looking values from the cache. (Host: a reader that takes only the cached values shows the anchor, `anchor + k` in every grid cell, the Cell list numbers and the Details fields in all three modes.)

## Dependencies

- [ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md) — Implement the "Square" sheet with the live Anchor input cell
- [ZOD-XLS-004](../excel-export/ZOD-XLS-004-implement-conditional-formatting-for-highlights-center-and-today.md) — Implement conditional formatting for highlights, center, and today
- [ZOD-XLS-005](../excel-export/ZOD-XLS-005-implement-the-cell-list-sheet.md) — Implement the "Cell list" sheet

## Specification References

- EX-15
- T-EX-5

## Notes

- **Reading of T-EX-5 (owner decision, 2026-12-28).** Cached-value preservation is relative to the export moment. Ordinary formulas keep exact cached-value consistency (recalculation gives the cache, no tolerance). The Details sheet's `NOW()`-dependent cells (today's cell and today's position in the Square sheet) are an intentional volatile exception: their cache is exact at the export moment and they may legitimately change when the workbook is opened on a later date or block. The Square's today mark is a conditional format with no cache. The Excel, Google Sheets and LibreOffice checks use the export moment as their reference and must not treat a later-day change in those cells as a cache-integrity failure.
- **Verification criteria added by this reading (the acceptance criteria above are unchanged):** the automated audit evaluates at `now = exportedAt` and expects zero mismatches; the LibreOffice check converts at once after writing and also compares the clock-dependent Details cells with the file's cache; the owner's three-app check is done on the export day.
- **The workbook assembler lives here (owner decision, 2026-12-28).** `buildExportWorkbook` builds Square, Cell list, Details and the hidden Helper in that order with the defined names and the flag; no other task owns it. It closes the sheet-order criterion of ZOD-XLS-006. Consumers: ZOD-XLS-010 and 011 (bytes), ZOD-XLS-016 (passes the translated sheet names, texts and direction), ZOD-XLS-008 and 009 (file name, timing).
- Builds on ZOD-XLS-002 (Helper) and ZOD-XLS-006 (Details) as well as the dependencies listed above.
- Findings and the LibreOffice commands: `docs/spikes/ZOD-XLS-007-cached-values.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
