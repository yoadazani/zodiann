# ZOD-UI-017 - Keep the radio list badge from squeezing the option label

## Metadata

- **ID:** ZOD-UI-017
- **Category:** [Shared UI & Design System](../README.md#shared-ui-design-system) (`shared-ui-design-system/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Fix `ZodiannRadioList` so that a trailing badge ("Recommended", "Backup") never squeezes its option label. The badge keeps its natural width, the label wraps only at word boundaries, and when label and badge do not fit together the badge moves below the label. The owner decided on 2026-12-20 that text scaling up to 2.0, including at 320 dp width, is a supported requirement.

Found on the owner's Galaxy A51 during the ZOD-SET-001 device check (2026-12-20): at about 320 dp and text scale 2.0 the "Recommended" badge took the row's width and the label "Swiss Ephemeris, data files" broke in the middle of words ("Swi / ss / Eph / em / eris"). The cause is that the label is `Expanded` and the badge sits beside it in the same row.

## Implementation Details

- Keep the row as in [ZOD-UI-008](ZOD-UI-008-implement-the-radio-list-component-ephemeris-source-selector.md) when the badge fits beside the label: dot, label wrapping at word boundaries, badge on the end edge. At normal widths and text scales the look does not change.
- Give the badge its natural width, never narrower than its text. Give the label the remaining width.
- When the label would wrap mid-word, or the label could not keep its words whole in the width the badge leaves, move the badge to its own line below the label, aligned with the label's start edge, instead of squeezing either.
- The row height is at least 44 dp (it grows with the content); the 44 dp target and the row-to-row spacing decision O1 of ZOD-UI-008 (no gap, waived for full-width radio rows) are kept.
- Selection, the roving tab stop, arrow keys that select and wrap (mirrored in RTL), the `radioGroup` and per-row semantics, and the badge as the row's semantic hint do not change.
- Every new public variant needs a golden spec ([ZOD-UI-015](ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md) guard).

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Ephemeris source" section and `components/components_dark.png` "Others" row for the unchanged look; the badge-below form has no mock and uses the same tokens.

## Acceptance Criteria

- [ ] At 390 dp and text scale 1.0, the English and Hebrew goldens and the existing `radio_sheet_test.dart` measurements are unchanged.
- [ ] At 320 dp width and text scale 2.0, in English and Hebrew, no label breaks mid-word and every badge shows whole ("Recommended", "Backup" and their Hebrew strings); every row is at least 44 dp high.
- [ ] When the badge moves below the label it is aligned with the label's start edge and the label still wraps only at word boundaries.
- [ ] Single selection, tap, click, Enter and Space, arrow keys (wrapping, mirrored in Hebrew), the radio-group semantics and the badge as the semantic hint all still work.
- [ ] Widget tests run at text scale 1.0, 1.5 and 2.0 at 320 dp and 390 dp, in English and Hebrew; one fails if a label breaks mid-word or a badge is cut. A golden covers the badge-below form in both themes and both languages.
- [ ] Verified on the owner's Galaxy A51 at about 320 dp (density 540) and text scale 2.0, in English and Hebrew, with a side-by-side `com.zodiann.app.devicetest` build.

## Dependencies

- [ZOD-UI-008](ZOD-UI-008-implement-the-radio-list-component-ephemeris-source-selector.md) — Implement the radio list component (ephemeris source selector)
- [ZOD-UI-015](ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md) — Build the automated light/dark, EN/HE visual regression harness

## Specification References

- MASTER.md §10, §14
- NFR-C2 (responsive layout); the owner's large-text decision of 2026-12-20, recorded in `docs/PROGRESS.md`

## Notes

- Execution position: before [ZOD-SET-006](../settings-persistence/ZOD-SET-006-build-the-wheel-and-computation-panel.md), which now depends on it. Independent of [ZOD-UI-016](ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md).
- Evidence for the defect: the "On-device verification" section of [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Shared UI & Design System" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
