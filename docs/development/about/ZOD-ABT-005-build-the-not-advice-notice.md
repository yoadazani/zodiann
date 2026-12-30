# ZOD-ABT-005 - Build the "Not advice" notice

## Metadata

- **ID:** ZOD-ABT-005
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (About page on the host and a phone; the Details sheet sentence in English and Hebrew in Excel desktop and LibreOffice, 2026-12-30)
- **Scope:** MVP

## Description

Build the fixed disclaimer addressing R-5 (users mistaking a result for financial/astrological advice).

## Implementation Details

- Fixed copy, warning-icon treatment: "Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell."
- Cross-reference with the Excel export: the spec implies this disclaimer concept should also appear in exports (R-5's mitigation says "a fixed disclaimer on the About page **and in the export**") — verify [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) (Details sheet) or [ZOD-XLS-017](../excel-export/ZOD-XLS-017-document-the-excel-exports-known-limits.md) includes equivalent wording; if it currently doesn't, file that gap against those tasks.

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Not advice" notice block (exact copy and warning-icon treatment).

## Acceptance Criteria

- [x] Notice text matches the reference screenshot's copy and tone.
- [x] The equivalent disclaimer is confirmed present somewhere in the Excel export (Details sheet), closing the loop on R-5's full mitigation — not just the About page.

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- [ZOD-XLS-006](../excel-export/ZOD-XLS-006-implement-the-details-sheet.md) — Implement the "Details" sheet

## Specification References

- R-5
- MASTER.md §9

## Notes

- **About-page portion done on the host (2026-12-24; plan `docs/plans/ZOD-ABT-005-not-advice-notice.md`).** `AboutScreen` shows the notice between the hero and the Privacy block: `AboutNote` with the `alert` icon, the kit's English and Hebrew copy (`aboutNotAdviceTitle`, `aboutNotAdviceText`). Criterion 1 is met.
- **Criterion 2: the Details sheet carries the sentence (ZOD-XLS-006, 2026-12-27, English, static text, checked against `aboutNotAdviceText`); the Hebrew text in a Hebrew export is wired by ZOD-XLS-016, and the sentence has not been seen in Excel or Google Sheets by a person yet.** (2026-12-30: Excel 16.0 and LibreOffice 26.8: the English and the Hebrew sentence are the last Details row, equal to the app strings and shown in full; Hebrew has a cosmetic reading-order point; Google Sheets not tested. Criterion 2 ticked on this evidence: `docs/spikes/ZOD-XLS-verification-2026-12-30-excel-export.md`.) Earlier note: **Criterion 2 is pending ZOD-XLS-006.** The export has no disclaimer today: EX-3's field list, ZOD-XLS-006 and ZOD-XLS-017 had none. The gap is filed (2026-12-24): ZOD-XLS-006 now requires the same sentence on the Details sheet, localized through ZOD-XLS-016, and ZOD-XLS-017 carries a cross-reference. This task stays In progress until ZOD-XLS-006 ships it; do not mark it Done from the About page alone.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
