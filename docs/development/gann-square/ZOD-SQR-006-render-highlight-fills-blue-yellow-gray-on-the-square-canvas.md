# ZOD-SQR-006 - Render highlight fills (blue/yellow/gray) on the square canvas

## Metadata

- **ID:** ZOD-SQR-006
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Apply the angle-based highlight fill to every cell, using `SquareColors` tokens, with weight-500 text on highlighted cells.

## Implementation Details

- Consume [ZOD-GAN-002](../computation-engine/ZOD-GAN-002-implement-gann-highlight-classification-blue-yellow-gray.md)'s classification per cell; apply `axis-fill`/`diag-fill`/`eighth-fill` with their matching `-ink` text color.
- Unhighlighted cells use `cell-fill`/`cell-ink`.
- Verify the 9×9 totals (16/16/16) render visually identically to the component sheet's mini 9×9 reference.

## Design Reference

`design-reference/zodiann/components/components_dark.png` "Square of Nine cells" mini 9×9 grid (ground truth for the highlight pattern); `design-reference/zodiann/screens/02-square-of-nine_numbers_desktop_en_dark.png` for the full-size result; `design-reference/zodiann/MASTER.md` §2.2 token table.

## Acceptance Criteria

- [x] A rendered 9×9 square visually matches the component sheet's reference grid exactly.
- [x] Highlighted-cell text uses the `-ink` token (sufficient contrast against its fill, NFR-X5).

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)
- [ZOD-GAN-002](../computation-engine/ZOD-GAN-002-implement-gann-highlight-classification-blue-yellow-gray.md) — Implement Gann highlight classification (blue/yellow/gray)
- [ZOD-UI-001](../shared-ui-design-system/ZOD-UI-001-implement-the-color-token-values-dark-light.md) — Implement the color token values (dark + light)

## Specification References

- SQ-12 to SQ-15
- MASTER.md §2.2
- NFR-X5

## Notes

- **From ZOD-SQR-005 (2026-12-10):** add the fills as a further `SquareLayer` after `SquareGridLayer` (no painter change). `SquareLabelsLayer` draws every label in `cell-ink` at weight 400 from one `SquareLabelCache`; highlighted cells need their own ink and weight 500, so this task extends the cache (a per-cell style) rather than drawing a second text over the first. Colours reach a layer through `SquareDrawing.colors` (`SquareColors`).
- **Done 2026-12-10 (host only; nothing mounts the canvas until ZOD-SQR-020).** `SquareHighlightLayer` and `square_highlight_style.dart`; `SquareLabelEntry.highlight` carries each cell's category (by position), and `SquareLabelCache` inks highlighted labels at weight 500. Criterion 1 covers the highlight fills: a pixel test compares all 81 fills, in both themes, with the pattern read from the dark component sheet, and a render was compared by eye; the sheet's `+` / `×` marks (ZOD-SQR-007) and centre and selection borders (ZOD-SQR-008) are not drawn yet. Eighth cells use weight 500 (MASTER) although `kit.css` leaves them at 400. Custom highlight rules are not read (ZOD-EXT-008).
- **For the owner (predates this task):** the time line on plain cells (ink at 0.78 opacity, from the kit) measures 3.99:1 in graphite and 3.43:1 in porcelain, under NFR-X5's 4.5:1 (figures from the code review).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
