# ZOD-XLS-002 - Implement the Gann spiral "Helper" sheet (hidden)

## Metadata

- **ID:** ZOD-XLS-002
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done, closed by owner decision 2026-12-30 with known external limitations: implemented and verified on the host, LibreOffice and Excel desktop (positions at 3x3, 9x9, 61x61). Not passed, recorded as limitations: Google Sheets web NOT RUN; Google Sheets Android 9x9 viewed, 61x61 does not stay open on the test phone (G4), `NOW()` cells follow the spreadsheet time zone (G1)
- **Scope:** MVP

## Description

Generate the hidden helper sheet holding, for every cell, its constant `k` plus formulas for ring, index, angle, and highlight type — the geometric foundation every other sheet's live formulas reference.

## Implementation Details

- One row per cell (up to 3,721), columns: `k` (a stored constant, computed once at export time from [ZOD-GAN-001](../computation-engine/ZOD-GAN-001-implement-the-gann-spiral-position-formulas-k-j-i.md) — not a formula, since it's a property of position, not of the anchor), then live formulas for ring `r`, index `i`, angle, Blue/Yellow/Gray, exactly as given in "The formulas" table: `r = IF(k=0, 0, ROUNDUP((SQRT(k+1)-1)/2, 0))`, `i = IF(r=0, 0, MOD(k-(2r-1)^2-(r-1), 8r))`, `angle = IF(r=0, 0, 45*i/r)`, `Blue = AND(r>0, MOD(i, 2r)=0)`, `Yellow = AND(r>0, NOT(Blue), MOD(i, r)=0)`, `Gray = AND(r>0, NOT(Blue), NOT(Yellow), MOD(2i, r)=0)`.
- Only basic functions (addition, multiplication, SQRT, MOD, ROUNDUP, IF, AND, NOT) — no dynamic arrays, no custom functions, no macros (EX-16).
- Sheet is hidden from normal view but still computes.

## Design Reference

No direct design reference applies — this sheet is never shown to the user; its existence and structure are specified in Appendix E "Building the Excel file".

## Acceptance Criteria

- [ ] Helper sheet formulas evaluate correctly in Excel, LibreOffice, and Google Sheets (verified via the ZOD-XLS-001 spike harness). (2026-12-30: Excel 16.0 and LibreOffice 26.8 pass on 15 generated workbooks, sizes 3, 9 and 61, all modes, English and Hebrew: every cell equals anchor + k x step and the spiral is contiguous. Google Sheets not tested, so not ticked; see `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`.)
- [x] T-EX-4 passes for a 9×9 square: recalculated highlight types total 16 blue, 16 yellow, 16 gray.
- [x] Every formula uses only the EX-16-allowed function set.

## Dependencies

- [ZOD-XLS-001](../excel-export/ZOD-XLS-001-spike-ooxml-xlsx-generation-via-raw-archive-xml.md) — Spike: OOXML (xlsx) generation via raw archive + XML
- [ZOD-GAN-001](../computation-engine/ZOD-GAN-001-implement-the-gann-spiral-position-formulas-k-j-i.md) — Implement the Gann spiral position formulas (k, j, i, θ)
- [ZOD-GAN-002](../computation-engine/ZOD-GAN-002-implement-gann-highlight-classification-blue-yellow-gray.md) — Implement Gann highlight classification (blue/yellow/gray)

## Specification References

- EX-9
- EX-14
- EX-16
- Appendix E
- "The formulas" table

## Notes

The Blue, Yellow and Gray formulas carry an `IF(r=0, FALSE, ...)` guard and `(2*r-1)^2` is written as a product; see `docs/spikes/ZOD-XLS-002-helper-sheet.md`. Criterion 1 is verified in LibreOffice only; the Excel and Google Sheets checks are pending with the owner.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
