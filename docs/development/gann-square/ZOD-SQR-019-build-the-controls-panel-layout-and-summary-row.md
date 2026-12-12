# ZOD-SQR-019 - Build the controls-panel layout and summary row

## Metadata

- **ID:** ZOD-SQR-019
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Assemble Mode, Anchor, Size, Cells, and "Show up to today" into the single wrapping control row, plus the summary rule/line below it.

## Implementation Details

- One wrapping row: Mode | Anchor + shortcut (date modes only) | Size | Cells | Show up to today (date modes only).
- Below a horizontal rule: actual count + dimensions, Today tag + today's cell number (when applicable).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (full controls panel, top of the screen).

## Acceptance Criteria

- [x] Row wraps gracefully at narrow widths without overlapping controls.
- [x] Mode-conditional visibility (anchor, Show up to today) matches ZOD-SQR-002/004.

## Dependencies

- [ZOD-SQR-001](../gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md) — Build the mode switcher with state preservation
- [ZOD-SQR-002](../gann-square/ZOD-SQR-002-build-the-anchor-field-and-anchor-to-today-now-shortcut.md) — Build the anchor field and "Anchor to today/now" shortcut
- [ZOD-SQR-003](../gann-square/ZOD-SQR-003-build-the-square-size-selector-presets-custom.md) — Build the square-size selector (presets + custom)
- [ZOD-SQR-004](../gann-square/ZOD-SQR-004-implement-show-up-to-today-show-up-to-now.md) — Implement "Show up to today" / "Show up to now"
- [ZOD-SQR-009](../gann-square/ZOD-SQR-009-implement-the-today-cell-computation-and-live-update.md) — Implement the "today" cell computation and live update

## Specification References

- SQ-10
- MASTER.md §8.1 "Controls panel"

## Notes

_No additional notes._
- **From ZOD-SQR-009 (2026-12-10):** the Today tag and cell number are `SquareTodaySummary`; place it beside `SquareCellsSummary`. It needs a `SquareTodayHost` above it; ZOD-SQR-020 mounts that, so this task mounts none outside its tests. Its screen-reader reading is two stops until a `MergeSemantics` wraps it (ZOD-SQR-009 notes).
- **Done (host) 2026-12-12.** Plan: [`docs/plans/ZOD-SQR-019-controls-panel.md`](../../plans/ZOD-SQR-019-controls-panel.md). `SquareControlsPanel` (exported from `feature_square`) takes `onReveal` and needs a `SquareTodayHost` above it. `SquareSizeField` and `SquareShowTodayButton` gained an optional `arrange`. The Show-up-to message and the anchor's and Cells' errors each take a line of their own. Both criteria are met on the host (widget tests with the real fonts). No device check: nothing mounts the panel until ZOD-SQR-020. The control row mirrors in Hebrew (host, the `L-4` test in `square_controls_panel_test.dart`); ZOD-SQR-016 criterion 2 (panel order on the screen) stays open for ZOD-SQR-020.
- **Deferred minors from the branch review:** the summary row has no run spacing (at text scale 2.0 on a phone the Today tag touches the count); the width matrix runs text scale 2.0 at 320 and 390 only; a tap in the gap between Size and Cells applies a typed count. The anchor button still drops under the anchor error inside its group (ZOD-SQR-002's layout).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*

- **From ZOD-UI-009 (2026-11-17):** the controls-summary Today tag is `ZodiannTag(variant: ZodiannTagVariant.today, label: <localized>)`. UI-009 is not a listed dependency of this task; it is merged before it.
- **From ZOD-SQR-003 (2026-12-10):** the summary line "289 cells, 17 × 17" is `SquareCellsSummary` and the Size control with its Cells field is `SquareSizeField`, both in `feature_square` and exported from `feature_square.dart`. This task places them, draws the rule above the summary, and adds the Today tag and today's cell number beside it (not the selected cell: Implementation Details, MASTER §8.1). `SquareSizeField` lays out as a `Wrap` and, while it shows an error, the Cells field takes the full row; it does not wrap itself for a phone.
- **From ZOD-SQR-004 (2026-12-10):** the "Show up to today / now" control is `SquareShowTodayButton` (dates and date-and-time modes only; it draws nothing in numbers mode). It is a column of the `accentOutline` button at its content width and, under it, the SQ-6 banner while one shows. This task places it, decides its row position and whether it fills the width on a phone (`square.css` `.today-btn { width: 100% }`), and passes `onReveal`.
- **From ZOD-SQR-016:** verify that the control row's order mirrors in Hebrew.
