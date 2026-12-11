# ZOD-SQR-014 - Implement responsive cell-size rules

## Metadata

- **ID:** ZOD-SQR-014
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Pick the largest cell size that fits the available width within each mode's allowed range, falling back to horizontal scroll ([ZOD-SQR-015](../gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md)) when even the minimum doesn't fit.

## Implementation Details

- Numbers: 30–56px (desktop 50, tablet 52, phone 38). Dates: 40–64px (desktop/tablet 52, phone 44). Date and time: 46–72px (desktop/tablet 58, phone 50).
- Selection algorithm: "use the largest size in range that fits the available width; if even the minimum doesn't fit, scroll" (explicit rule from MASTER.md §8.2). Refined by D1 (see Notes): the table value is the cap.

## Design Reference

`design-reference/zodiann/MASTER.md` §8.2 "Cell sizes" table (exact per-mode, per-breakpoint values and the selection rule).

## Acceptance Criteria

- [x] At each tested viewport width, the rendered cell size matches the table's desktop/tablet/phone value for the active mode.
- [x] NFR-P4 (layout): the 61×61 maximum size renders with no unnecessary horizontal scroll at an appropriately sized viewport. The "no slowdown" part of NFR-P4 is verified by [ZOD-NFR-005](../performance-accessibility-reliability/ZOD-NFR-005-validate-61-61-square-rendering-performance-nfr-p4.md).

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)

## Specification References

- SQ-20
- NFR-P4
- MASTER.md §8.2

## Notes

- **Done (host) 2026-12-11.** Code head `7b9d316`; plan `docs/plans/ZOD-SQR-014-responsive-cell-size.md`. No device check is possible: nothing mounts the square until ZOD-SQR-020.
- **Cell size rule (D1):** the table value is the normal size and cells never grow past it. They shrink toward the range minimum only to avoid scrolling; if even the minimum does not fit, they use the table value and the square scrolls. So at widths where cells shrink, the size is below the table value (criterion 1 holds at the design widths), and the range maximums are never reached.
- **Phone label type (D2):** 12 px for numbers and 11 px for the date modes, as the kit draws them; 11.5 px elsewhere.
- **Deferred review minors:** `SquareCellSizer` does not assert that `reservedWidth` is finite and not negative; the unbounded-width test accepts any assertion; the sizer test's `_last` is not reset between tests; the barrel's `layout/` exports are out of alphabetical order.
- **From ZOD-SQR-005 (2026-12-10):** (1) at the SQ-20 minimum cell sizes the widest labels do not fit (measured with the real fonts: `3,721` 30.7 px in 30; `28.12.99` 47.7 px in 40 and in 46), so the canvas scales a wider label down; the kit uses a smaller font on phones instead and `SquareCanvas` has no font-size input; decide between relying on the scaling and adding one. (2) Pass a whole-number `cellSize`: the 1 px gaps and the border fall between pixels and blur at a fractional size. (3) `cellSize` is a cell's own area; the grid is `side * cellSize + (side - 1) + 2` wide (`SquareGridGeometry.gridSize`).
- **From ZOD-SQR-006 (2026-12-10):** highlighted labels are weight 500 and a little wider: `3,721` measures 30.9 px in a 30 px cell and `28.12.99` 48.1 px (cells of 40 and 46 px), so at the SQ-20 minimums they are scaled down by the labels layer.
- **From ZOD-SQR-007 (2026-12-10):** the `+` / `×` mark is a fixed 9 px in the top-right corner. At 30 px with four-digit numbers it sits close above the digits without overlapping (rendered by eye, numbers mode only); recheck if the label size or the cell sizes change.
- **From ZOD-SQR-008 (2026-12-10):** on a centre cell that is also today (the default screen's cell 1), a date label runs over the inner border bands at 40 to 52 px, more so when the cell is also selected (8 px of border on each side).
- **From ZOD-SQR-010 (2026-12-11):** `SquareGridGeometry.cellAt` (tap hit-testing) is the inverse of `cellRect`; any change to where cells sit must keep the two in step (the round-trip tests in `square_grid_geometry_test.dart` check it).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
