# ZOD-SQR-008 - Implement cell border stacking (selected, today, center)

## Metadata

- **ID:** ZOD-SQR-008
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Implement the exact inset-from-outside-in border stacking for every combination of selected/today/center state.

## Implementation Details

- Stacking order, outside in: Selected → Today → Center (D12).
- Selected: 2px `sel-outer` + 2px `sel-inner`. Selected + Today: 2px `sel-outer` + 2px `today`. Today alone: 2px `today`. Center alone: 2px `center` (amber). Center that is also today: double turquoise border, 2px + 2px gap + 2px (SQ-7's explicit double-border rule).
- Light theme's selection treatment per D11: keep the white `sel-outer` line and add a 2px ink outline outside it (because a pure white border is invisible on the light theme's white cells) — **flagged as needing approval**; if the product owner wants selection to stay strictly white in light theme, the square's background behind it needs to change instead.

## Design Reference

`design-reference/zodiann/MASTER.md` §8.2 "Borders" (complete stacking table); `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (visible selected cell `31.8.26` with white border, today cell `9.11.26` with turquoise border); `design-reference/zodiann/DESIGN_DECISIONS.md` D11, D12.

## Acceptance Criteria

- [x] All five border combinations render pixel-for-pixel matching MASTER.md §8.2 in the dark theme.
- [x] Light-theme selection uses the white+ink double treatment per D11 pending approval.
- [x] A center cell that is also today shows the double-turquoise treatment, matching SQ-7 exactly.

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)
- [ZOD-UI-001](../shared-ui-design-system/ZOD-UI-001-implement-the-color-token-values-dark-light.md) — Implement the color token values (dark + light)

## Specification References

- SQ-7
- DESIGN_DECISIONS.md D11
- D12

## Notes

- This task touches an item flagged **needing approval** in `design-reference/zodiann/DESIGN_DECISIONS.md` — confirm the interpretation above with the product owner before implementing.

- **Product decisions (2026-12-10):** the light theme follows D11 (ink line outside a white line). A cell that is selected, today and the center shows 2px `sel-outer`, then the double turquoise inside it (2px `today`, 2px gap, 2px `today`).
- **Superseded by ZOD-SQR-020 Follow-up 1 (2026-12-13):** criterion 3 and the decision above on the centre cell that is today. It now has one 2px `today` ring (the selection line outside it when selected), and its date is fitted inside the rings (SQ-7, D12).

- **From ZOD-SQR-005 (2026-12-10):** the borders are a further `SquareLayer` over the fills; `SquareGridGeometry.cellRectFor(n)` gives each cell's area (the 1 px gaps lie outside it), and the bold centre label is drawn by the labels layer (see the note in ZOD-SQR-006).
- **From ZOD-SQR-006 (2026-12-10):** the centre cell is still drawn plain. The kit's `.cell.center` also gives its text the `text` colour at weight 600: extend the label cache's per-cell style (`_primaryStyleOf`) rather than drawing a second text. The cache receives only `SquareColors`, which does not hold `text`. Borders are a further `SquareLayer`; a canvas test asserts the default layer list.
- **From ZOD-SQR-007 (2026-12-10):** the default layers are grid, fills, labels, marks. Put the border layer after the fills and before the labels, so the marks paint over it, and check by eye that a mark stays legible on selected and today cells (it sits inside the inset border).
- **Done (host) 2026-12-10.** `SquareBorderLayer` sits between the fills and the text; `squareCellBorder` gives the bands of each state; `SquareCanvas` takes `selectedCell` and `todayCell`; the centre's text is `text` at weight 600. No device check is possible: nothing mounts the canvas until ZOD-SQR-020.
- **No anti-aliasing on the bands:** at a 2.625 pixel ratio, two smoothed edges let the cell fill show between the bands.
- **Evidence:** criteria 1 to 3, the pixel tests in `square_border_layer_test.dart` (every band of every state, both themes, MASTER colours as literals) and a by-eye comparison with `02-square-of-nine_dates_desktop_en_dark.png` and `_en_light.png`. The `+` and `×` marks stay legible on selected and today cells; only their edge touches the inner band.
- **Deferred minors (code review):** the bands snap to whole device pixels at a fractional ratio while the fills stay smoothed; the `SquareLayer` doc comment still says later tasks add borders and marks; no test shows the centre label is laid out in the SemiBold face; each band allocates a `Paint`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
