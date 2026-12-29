# ZOD-XLS-015 - Implement PNG/PDF screen export (wheel and square)

## Metadata

- **ID:** ZOD-XLS-015
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (host and phone)
- **Scope:** MVP

## Description

Export an image of the wheel or square screen as currently displayed, with a choice of light or dark theme for the exported image independent of the app's current theme.

## Implementation Details

- Render the relevant screen's `RepaintBoundary` to an image (PNG) or wrap it in a single-page PDF.
- Theme choice is a separate, explicit export-time option, not tied to whatever theme the app is currently running in.

## Design Reference

No direct design reference applies to the export mechanism; the rendered output should match whichever theme's screenshot (`design-reference/zodiann/screens/01-zodiac-wheel_*` or `02-square-of-nine_*`) the user selected.

## Acceptance Criteria

- [x] Exported image/PDF visually matches the live screen at the moment of export.
- [x] Choosing "light" theme for the export produces a light-themed image even while the app is running in dark mode, and vice versa.

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) — Build the wheel canvas and proportion system
- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)

## Specification References

- "Other formats" table (png/pdf row)

## Notes

- **Owner decisions (2026-12-29):** (D2) the image is the main panel only: for the wheel the drawing and the readout, for the square the whole grid with its compass frame and legend, not only the scrolled part; (D1) entry points are Export menus in the top bar of both screens; (D3) a Light/Dark dialog, opened on the app's current theme, asked every time, nothing remembered; (D4) the PDF is written by Zodiann itself, no new dependency.
- **Deliberate differences from the live screen:** the wheel is always drawn at the compact width (below 1100), whatever the window; the square uses a fixed export cell size (52, 52 and 58 for numbers, dates and date-time); the background is the panel colour (`surface`); the wheel's notice banner and the controls are not part of the image. Pixel tests show the wheel drawing and the square board are identical to the live ones at those sizes.
- **Files:** `gann-zodiac-wheel_yyyyMMdd-HHmm_<theme>.<png|pdf>` and `gann-square-of-nine_<mode>_<n>x<n>_<theme>.<png|pdf>`. The longest side is capped at 4096 px.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
