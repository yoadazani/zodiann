# ZOD-UI-017 - Keep the radio list badge from squeezing the option label

## Metadata

- **ID:** ZOD-UI-017
- **Category:** [Shared UI & Design System](../README.md#shared-ui-design-system) (`shared-ui-design-system/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see task notes)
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

- [x] At 390 dp and text scale 1.0, the English and Hebrew goldens and the existing `radio_sheet_test.dart` measurements are unchanged.
- [x] At 320 dp width and text scale 2.0, in English and Hebrew, no label breaks mid-word and every badge shows whole ("Recommended", "Backup" and their Hebrew strings); every row is at least 44 dp high.
- [x] When the badge moves below the label it is aligned with the label's start edge and the label still wraps only at word boundaries.
- [x] Single selection, tap, click, Enter and Space, arrow keys (wrapping, mirrored in Hebrew), the radio-group semantics and the badge as the semantic hint all still work.
- [x] Widget tests run at text scale 1.0, 1.5 and 2.0 at 320 dp and 390 dp, in English and Hebrew; one fails if a label breaks mid-word or a badge is cut. A golden covers the badge-below form in both themes and both languages.
- [x] Verified on the owner's Galaxy A51 at about 320 dp (density 540) and text scale 2.0, in English and Hebrew, with a side-by-side `com.zodiann.app.devicetest` build.

## Implementation and verification

Plan: `docs/plans/ZOD-UI-017-radio-badge-no-squeeze.md`. Code: `packages/shared_ui/lib/src/widgets/zodiann_radio_list.dart`; tests: `packages/shared_ui/test/widgets/radio_badge_layout_test.dart` (new), one rewritten test in `radio_list_test.dart`; one new golden case `badge_below` (4 images).

- **Rule.** A row with a badge measures, in layouts without a width limit, the label's longest word, the badge's natural width and the room right of the dot. The badge stays beside the label when the word, a 12 dp gap and the badge fit; otherwise it moves below the label on the label's start edge, 4 dp under it. Each row decides alone and the decision follows width, text scale, bold text and installed fonts. A hyphenated label counts as one word, so its badge may drop although a break at the hyphen would fit (documented in the class doc).
- **Criterion 1:** `radio_sheet_test.dart` (the design-mock measurements at 390 dp) passes unmodified, and so do the existing `states` and `focus` goldens; the beside tree is the old tree.
- **Criteria 2, 3, 5:** `radio_badge_layout_test.dart` runs both languages at list widths 256 (a 320 dp phone's Settings panel), 320 and 390 and at text scales 1.0, 1.5 and 2.0: every label breaks only at a space or hyphen, every badge is whole and on one line, label and badge never overlap, every row is at least 44 dp high, and the placement equals the rule worked out from separate measurements; the below form is start-aligned (left in English, right in Hebrew) with 4 dp between label and badge. The `badge_below` golden covers it in both themes and languages. Boundaries are pinned at the exact flip width, for regular and bold text.
- **Criterion 4:** tap, arrow keys (wrapping, mirrored in Hebrew), Enter and Space with a rejecting parent, the radio-group and per-row semantics with the badge as hint, and a live change of width and scale (selection, focus and dot state survive) are tested with every badge below.
- **Criterion 6 (device):** on the owner's Galaxy A51 at 320 dp (density 540) and text scale 2.0, in a throwaway preview built as the side-by-side `com.zodiann.app.devicetest`, English and Hebrew: no word broken ("Swiss Ephemeris," and "astronomy-engine" break only at the space and the hyphen), every badge whole, "Recommended" and "Backup" below their labels and start-aligned, the short Hebrew "מומלץ" still beside its label. Density and font scale were restored afterwards. No iOS, tablet or screen-reader verification is claimed.
- **Not covered by this task.** A label that is a single word wider than the whole row still breaks inside that word. A badged row cannot be placed inside `IntrinsicHeight` or `IntrinsicWidth` (the class doc says so); an `AlertDialog` wraps its content in `IntrinsicWidth`, so ZOD-SET-006 must not put the list in one. Open item O1 (owner): the dot position (centred on the whole row) and the 4 dp gap of the below form have no mock.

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
