# ZOD-UI-016 - Make the segmented control adaptive at large text and narrow widths

## Metadata

- **ID:** ZOD-UI-016
- **Category:** [Shared UI & Design System](../README.md#shared-ui-design-system) (`shared-ui-design-system/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Make `ZodiannSegmentedControl` keep every option readable at narrow widths and large text scales. At the standard text scale, on a parent wide enough for the labels, it keeps today's one-line, equal-width look. When labels do not fit, it adapts its layout instead of ellipsizing. The owner decided on 2026-12-20 that text scaling up to 2.0, including at 320 dp width, is a supported requirement and that the ellipsis of [ZOD-UI-006](ZOD-UI-006-implement-the-segmented-control-component.md) (owner default O5, "a narrow parent ellipsizes on one line") is no longer acceptable for essential segment labels.

Found on the owner's Galaxy A51 during the ZOD-SET-001 device check (2026-12-20): "Date and ti…" at about 411 dp and text scale 1.1; "Syst…", "Day/mont…", "13…" at 2.0; "Sy…", "En…" (and a selected segment that looks blank) at about 320 dp and 2.0. ZOD-WHL-020 had already listed the mode bar and step control labels as ellipsized at 320 dp and 2.0.

## Implementation Details

- **Mode 1, unchanged (normal):** one line, equal-width segments, as in [ZOD-UI-006](ZOD-UI-006-implement-the-segmented-control-component.md). Used whenever every label fits its segment at the current width and text scale.
- **Mode 2, wrapped:** when any label does not fit on one line, keep the segments side by side and wrap labels onto at most two lines, **at word boundaries only**. The thumb and track grow with the text, as they already do with the text scale, and the layout height stays at least 44 dp.
- **Mode 3, stacked:** when Mode 2 still cannot show every label whole (a word wider than its segment, or more than two lines), stack the segments vertically, each full width and at least 44 dp high, with at least 8 dp between targets ([MASTER.md](../../../design-reference/zodiann/MASTER.md) §14). The selected, unselected and planned looks are kept.
- The mode is chosen by measuring the labels at the current width and text scale, in the way the control already measures text. It is re-chosen when the width or the scale changes. There is no new public parameter that is required; `tightSegments` and `expand` keep their meaning.
- Truncation is tolerated only for a single word wider than the whole row, which no layout can show (the label stays whole in the semantics).
- A segment's icon, the planned (disabled) option at 40% opacity, one tab stop per enabled segment, Left/Right moving focus, and RTL segment order all work in every mode. In Mode 3 the order follows reading order top to bottom and Up/Down move focus between segments.
- Supersede, without deleting, the O5 text in [ZOD-UI-006](ZOD-UI-006-implement-the-segmented-control-component.md) (a note, marked superseded by this task). Update the notes of [ZOD-WHL-015](../zodiac-wheel/ZOD-WHL-015-build-the-time-panel-step-size-segmented-control.md) and [ZOD-WHL-020](../zodiac-wheel/ZOD-WHL-020-build-the-degree-crossings-filter-row.md) where they record ellipsis.
- Every new public widget or variant needs a golden spec (the [ZOD-UI-015](ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md) guard enforces it).

## Design Reference

`design-reference/zodiann/MASTER.md` §10 "Segmented control", §6 (breakpoints) and §14 (touch targets); `design-reference/zodiann/components/components_dark.png` / `_light.png` ("Segmented, mode" row) for Mode 1, which must not change. Modes 2 and 3 have no mock; they are a documented extension, so their look follows the same track, thumb and tokens.

## Acceptance Criteria

- [x] At text scale 1.0 and 1.1 on a 390 dp phone, the component sheet and every existing golden of the control are unchanged, and no label is clipped (including "Date and time").
- [x] At 320 dp width and text scale 2.0, in English and Hebrew, every label of the language, theme, date-order, mode, size and step-size controls is fully readable: no ellipsis and no mid-word break.
- [x] Mode 2 wraps only at word boundaries and shows at most two lines per label; Mode 3 stacks the segments and is used only when Mode 2 cannot show every label whole.
- [x] Every segment keeps a hit area of at least 44 × 44 dp, and the stacked segments keep at least 8 dp between targets, in every mode.
- [x] Selection, keyboard interaction (including Up/Down in the stacked mode), the disabled "planned" option, focus ring and RTL order work in every mode.
- [x] Widget tests assert the chosen mode and run at text scale 1.0, 1.5 and 2.0 at 320 dp and at 390 dp, in English and Hebrew; one fails if any label is ellipsized. Golden specs cover each mode in both themes and both languages.
- [x] Regression: the ZOD-WHL-015 step control and the wheel mode bar (ZOD-WHL-025) still pass their tests and goldens at text scale 1.0.
- [x] Verified on the owner's Galaxy A51 at about 320 dp (density 540) and text scale 2.0, in English and Hebrew, with a side-by-side `com.zodiann.app.devicetest` build.

## Implementation and verification

Plan: [docs/plans/ZOD-UI-016-adaptive-segmented-control.md](../../plans/ZOD-UI-016-adaptive-segmented-control.md). Code head `251ecf2` (branch `task/ZOD-UI-016-adaptive-segmented-control`). Evidence per criterion:

1. One line unchanged: the `states` and `focus` goldens are byte-identical; every real set is one line at 390 and 411 dp, text scale 1.0 (asserted); "Date and time" whole at 411 dp and 1.1.
2. 320 dp at 2.0, EN and HE: 126 real-set cells (7 sets x EN/HE x 320/390/411 dp x 1.0/1.5/2.0) check no ellipsis and no mid-word break; the plan holds the measured mode table. The language, theme and date-order labels are fixtures until ZOD-SET-002 to 004 and must be re-measured there.
3. Wrapped at word boundaries and at most two lines; stacked only when wrapped cannot show every label whole (hand-calculated boundaries at the exact dp).
4. Every slot at least 44 x 44 dp, stacked rows 8 dp apart: tests in every mode; on the phone the slots measured 45.9 dp high.
5. Selection, keyboard (Up/Down in a stack, leaving the stack at its ends, Left/Right to the outer handler), planned option, focus ring and RTL order: tests in every mode, plus live width and scale changes that keep focus and state.
6. Tests at scales 1.0, 1.5 and 2.0 at 320, 390 and 411 dp, EN and HE; goldens for wrapped and stacked in both themes and languages (8 images).
7. Step control and wheel mode bar: `feature_wheel` 1025 passed; 320 dp at 2.0 whole-label pins added.
8. Galaxy A51, side-by-side `com.zodiann.app.devicetest` build (package confirmed with `aapt`), 2026-12-20: 320 dp screen (control about 287 dp inside the page padding), text scale 2.0, English and Hebrew, all control sets; a tap selected a segment; also 390 dp at 1.0 in Hebrew (all one line). The first run found "System" broken mid-word (see the plan, "Device finding"); fixed and re-checked. Not tried: a physical keyboard, TalkBack, iOS, a tablet. The phone's font scale, density and locale were restored.

## Dependencies

- [ZOD-UI-006](ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-UI-015](ZOD-UI-015-build-the-automated-light-dark-en-he-visual-regression-harness.md) — Build the automated light/dark, EN/HE visual regression harness

## Specification References

- MASTER.md §6, §10, §14
- NFR-C2 (responsive layout); the owner's large-text decision of 2026-12-20, recorded in `docs/PROGRESS.md`

## Notes

- Execution position: before ZOD-SET-002, 003, 004 and 006, which now depend on it. Independent of [ZOD-UI-017](ZOD-UI-017-keep-the-radio-list-badge-from-squeezing-the-option-label.md).
- Evidence for the defect: the "On-device verification" section of [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Shared UI & Design System" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
