# ZOD-SQR-018 - Build the square's legend

## Metadata

- **ID:** ZOD-SQR-018
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Low
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the legend row below the square explaining the highlight colors/marks and how the angle is measured.

## Implementation Details

- Six swatches: Axes (+), Diagonals (×), Eighths, Center, Today, Selected — each with its angle list where applicable.
- One line explaining the angle measurement rule (e.g., "Angle = 45° × i ÷ k, where k is the ring and i counts steps clockwise from the axis of cell 2, west of the center").

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` legend row (exact swatch set and angle-measurement sentence).

## Acceptance Criteria

- [x] All six swatches render with correct color/mark and match the reference screenshot.
- [x] Angle-measurement sentence matches the spec's formula description.

## Dependencies

- [ZOD-SQR-006](../gann-square/ZOD-SQR-006-render-highlight-fills-blue-yellow-gray-on-the-square-canvas.md) — Render highlight fills (blue/yellow/gray) on the square canvas
- [ZOD-SQR-007](../gann-square/ZOD-SQR-007-render-non-color-highlight-marks-and.md) — Render non-color highlight marks (+ and ×)
- [ZOD-SQR-008](../gann-square/ZOD-SQR-008-implement-cell-border-stacking-selected-today-center.md) — Implement cell border stacking (selected, today, center)

## Specification References

- SQ-22
- MASTER.md §8.2 "Legend"

## Notes

- **From ZOD-L10-007 (2026-11-14):** the default `HighlightRule.label`s (`axes`, `diagonals`, `eighths`) are stable keys. Translate them for display, and never write a translated label back to the rule.
- **From ZOD-SQR-008 (2026-12-10):** the Center, Today and Selected swatches can take their bands from `squareCellBorder` (`feature_square/lib/src/canvas/square_border_layer.dart`).
- **From ZOD-SQR-020 (2026-12-13):** the legend goes inside the square panel in `square_screen.dart`, below `SquareScroller`, under a rule (`square.html` `.legend-wrap`). On a phone the panel has no side padding, so the legend adds `s4` at the sides.
- **Delivered (2026-12-14), code head `eb126c5`:** `SquareLegend` (`feature_square`, exported) under `SquareScroller`; ten `squareLegend*` ARB keys copied from `kit.js`; `ZodiannSize.legendSwatch`.
  - **Criterion 1:** `square_legend_test.dart` samples each swatch against the named tokens in both themes and pins the sizes and gaps to `kit.css` / `square.html`. Host renders at 390, 834, 1194 and 1440 were compared with the three screenshots (dates in English dark and Hebrew light, numbers in English dark): swatches, order, wrapping and the Hebrew order of the angle lists and of the sentence's formula match.
  - **Criterion 2:** the sentence says what SQ-11 says: 45° × i ÷ k, k the ring, i counting clockwise from the axis of the number 2, left (west) of the center.
  - **Phone (Android, `.devicetest` build, `-d <device id>`):** Hebrew, dark, portrait: the legend matches and the log showed no overflow or crash. Not checked on the phone: English, the light theme, landscape and TalkBack.
  - **Deferred minors (review):** the left-to-right isolate helper is repeated in `feature_wheel` and `feature_square`; the Hebrew test checks item order but not the right-edge alignment or the drawn order within an angle list (both seen in the renders); `legendSwatch` sits inside the ZOD-SQR-020 group in the dimension tokens and their test.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
