# ZOD-XLS-001 - Spike: OOXML (xlsx) generation via raw archive + XML

## Metadata

- **ID:** ZOD-XLS-001
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done, closed by owner decision 2026-12-30 with known external limitations: implemented and verified on the host, LibreOffice, Excel desktop and a phone. Not passed, recorded as limitations: Google Sheets web NOT RUN; Google Sheets Android 9x9 viewed, 61x61 does not stay open on the test phone (G4), `NOW()` cells follow the spreadsheet time zone (G1); criteria 1 and 2 are therefore not ticked for Google Sheets
- **Scope:** MVP

## Description

De-risk R-8 before building the real exporter: prove a hand-built OOXML file with a defined name, a live formula, and conditional formatting opens correctly in Excel, LibreOffice, and Google Sheets.

## Implementation Details

- Use the `archive` (ZIP) package plus hand-written XML parts (`[Content_Types].xml`, `workbook.xml`, `sheet1.xml`, `styles.xml`) to build a minimal file with: one defined name, one formula cell referencing it, one conditional-formatting rule.
- Open the result in real Excel, LibreOffice Calc, and Google Sheets (via upload) and confirm no repair prompt, no formula error, and correct conditional formatting.
- Document the minimal working XML skeleton for [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) onward to build from.

## Design Reference

No direct design reference applies — file-format spike.

## Acceptance Criteria

- [ ] The spike file opens with no warnings/repair prompts in all three target apps.
- [ ] The formula and conditional formatting both evaluate correctly after opening.
- [x] A reusable XML-building utility/template exists for the rest of `excel-export/`.

## Dependencies

- [ZOD-FND-001](../foundations-architecture/ZOD-FND-001-set-up-the-melos-monorepo-workspace.md) — Set up the Melos monorepo workspace

## Specification References

- R-8
- EX-16

## Notes

- **Status of the criteria.** Criterion 3 is met (`packages/shared_export_xlsx/lib/src/ooxml/`, with the skeleton in `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`). Criteria 1 and 2 are verified in LibreOffice 26.8.4.1 (opens with no message; formulas, cached values, defined name, validation, hidden sheet and both conditional-format rules behave as expected, including after a forced recalculation), by the Open XML SDK 2.20.0 schema validator (0 errors, Office 2007 to 2019) and by a run on a physical Android phone. **Update 2026-12-30:** Microsoft Excel 16.0 opened generated workbooks with no repair prompt (alerts on, no repair log, automation, not a human look) and both criteria hold there and in LibreOffice 26.8; Google Sheets is not tested, so criteria 1 and 2 stay open (see `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`). Earlier text: they are **not yet checked in Microsoft Excel or Google Sheets**: the owner performs those two manual checks, using the checklist in the skeleton document. They are not a blocker for the work that builds on this spike; if either app reports a problem, the owner records it and ZOD-XLS-002 onward adjust.
- **January and February 1900 (owner decision Q4).** Recorded, not judged: LibreOffice shows serials 1 to 59 one day earlier than Excel and serial 60 as 28.2.1900 where Excel shows the non-existent 29.2.1900; they agree from 61. The Excel and Google Sheets rows of that table are in the same owner checklist.
- **For the tasks that build on it:** LibreOffice does not recalculate on open and ignores `fullCalcOnLoad`, so every cached `<v>` must be exact (ZOD-XLS-007); Google Sheets may not keep a conditional-format rule that reads another sheet or a defined name (ZOD-XLS-004); ZOD-XLS-011 repeats the dependency-closure audit and the Android check when it wires the package into the app.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
