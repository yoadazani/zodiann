# ZOD-SQR-007 - Render non-color highlight marks (+ and ×)

## Metadata

- **ID:** ZOD-SQR-007
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Draw the small corner glyph that lets highlights be distinguished without relying on color alone (NFR-X4).

## Implementation Details

- 9px glyph in the cell's top-end corner (logical "end," flips under RTL cell-content orientation — though the square itself never mirrors, per SQ-21/[ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md), so confirm this corner is consistently the same physical corner in both languages) at 70% opacity.
- `+` marks an axis cell (blue), `×` marks a diagonal cell (yellow); an eighth (gray) carries no glyph, relying on its distinct lighter neutral fill instead.

## Design Reference

`design-reference/zodiann/components/components_dark.png` "Square of Nine cells" (visible + and × marks on sample cells); `design-reference/zodiann/DESIGN_DECISIONS.md` D10 for the rationale (marks echo the meaning: + is the cross of the axes, × the diagonals).

## Acceptance Criteria

- [x] Every blue cell shows a + mark; every yellow cell shows a ×; gray cells show neither.
- [x] Marks remain legible (70% opacity, correct contrast) in both themes (NFR-X5).
- [x] Since the square never mirrors (SQ-21), the mark's corner position is identical in Hebrew and English builds.

## Dependencies

- [ZOD-SQR-006](../gann-square/ZOD-SQR-006-render-highlight-fills-blue-yellow-gray-on-the-square-canvas.md) — Render highlight fills (blue/yellow/gray) on the square canvas

## Specification References

- NFR-X4
- DESIGN_DECISIONS.md D10
- SQ-21

## Notes

- **From ZOD-SQR-006 (2026-12-10):** each cell's category is on `SquareLabelEntry.highlight` and the colours come from `square_highlight_style.dart`. Draw the marks as a further `SquareLayer` above `SquareHighlightLayer` in `SquareCanvas`'s default list (a canvas test asserts that list). The kit's `.cell .mk`: 9 px, weight 500, opacity 0.7, top 1 px, right 3 px (the grid is always left to right).
- **Done (host) 2026-12-10.** `SquareMarksLayer` is the top layer of `SquareCanvas`; the two mark painters come from `SquareLabelCache.markFor`; the mapping and measurements are in `square_highlight_style.dart`. No device check is possible: nothing mounts the canvas until ZOD-SQR-020.
- **Contrast:** the marks are non-text indicators held to 3:1 (WCAG 1.4.11) at 70 % opacity: graphite 5.83 (`+`) and 5.60 (`×`), porcelain 4.32 and 3.75.
- **Evidence:** criterion 1, cell-by-cell tests in `square_marks_layer_test.dart`; criterion 2, the style test, `square_highlight_contrast_test.dart` and a by-eye comparison with the component sheet; criterion 3, the English and Hebrew canvas test.
- **Deferred minors (code review):** one comment line in `recolor` is over 80 columns; the mark's line height is a literal `1`; the right-to-left wrapper in the Hebrew test has no effect (the canvas fixes left to right), so only the font switch is exercised.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
