# ZOD-SQR-005 - Build the square canvas (single-canvas cell grid)

## Metadata

- **ID:** ZOD-SQR-005
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Render the full spiral grid — up to 3,721 cells — as one `CustomPainter`/`RepaintBoundary`, not individual widgets per cell (ARCH-5).

## Implementation Details

- 1px `cell-line` gaps between cells, 1px `line` outer border; cell content centered at 11.5px (cell type role from [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md)).
- Content per mode (reuses [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md)'s formatting): Numbers → `1,771` (thousands separator); Dates → `4.1.22`; Date and time → date over `HH:MM` at 86% size / 78% opacity.
- Must render the maximum 61×61 (3,721 cells) grid without frame-rate degradation (verified in [ZOD-NFR-005](../performance-accessibility-reliability/ZOD-NFR-005-validate-61-61-square-rendering-performance-nfr-p4.md)/NFR-P4).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (full 17×17 grid, exact cell content formatting); `design-reference/zodiann/MASTER.md` §8.2 "Content" row and §8.1 ARCH-5 note ("the mockup draws it with cells, but the look is what counts").

## Acceptance Criteria

- [x] A 61×61 square renders as a single painter (verified via widget-tree inspection, not 3,721 widgets).
- [x] Cell content matches the exact format strings per mode.
- [x] T-UI-4's rendering portion passes: numbers-mode cells show the correct number.

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) (shared single-canvas pattern)
- [ZOD-GAN-001](../computation-engine/ZOD-GAN-001-implement-the-gann-spiral-position-formulas-k-j-i.md) — Implement the Gann spiral position formulas (k, j, i, θ)
- [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) — Implement Gann date/number mapping per mode
- [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md) — Implement the typography scale

## Specification References

- ARCH-5
- SQ-20 (content)
- T-UI-4

## Notes

- **Plan (2026-12-10):** [`docs/plans/ZOD-SQR-005-square-canvas.md`](../../plans/ZOD-SQR-005-square-canvas.md). Verified on the host only: nothing mounts the canvas until ZOD-SQR-020, so there is no screen to run on a device. Criterion 3 covers T-UI-4's rendering portion (numbers mode shows the right number); its selection and highlight parts belong to ZOD-SQR-006, 008 and 010.
- **What exists:** in `feature_square`, `SquareCanvas` (one `RepaintBoundary`, one left-to-right `Directionality`, one `CustomPaint`, plain-value inputs, exactly `gridSize` large), `SquarePainter` (runs a list of `SquareLayer`s; `SquareGridLayer` and `SquareLabelsLayer` here), `SquareGridGeometry` (`cellRectFor(n)` from `spiralCell`; the 1 px gap and border are outside `cellSize`), `squareCellLabel`, and `SquareLabelCache` (labels laid out once, on the first paint; recoloured, not laid out again, on a theme change; replaced when the key changes and disposed after the frame). In `gann_core`: `formatCellNumber` (fixed comma, L-14), and value equality for `FixedOffsetTimeZone` and `DeviceTimeZone` (the cache key compares zones).
- **Text style:** the `cell` role (11.5 px / 1.12), colour `cell-ink`; the task's "micro type role" wording was stale and is corrected. The time line is 0.86 of the size at 0.78 opacity. The canvas ignores system text scale.
- **Finding for ZOD-SQR-014 (measured with the real fonts):** at the SQ-20 *minimum* cell sizes the widest labels do not fit: `3,721` is 30.7 px in a 30 px cell, `28.12.99` is 47.7 px in a 40 px dates cell and in a 46 px date-and-time cell. The labels layer scales a wider label down (never clips), which the design kit does not do; the kit uses a smaller font on phones instead (`square.html` line 122: 12 / 11; `components.html` line 142: 10.5 at 30 px). `SquareCanvas` has no font-size input, so ZOD-SQR-014 either relies on the scaling or adds one.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
