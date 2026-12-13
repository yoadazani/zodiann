# ZOD-SQR-017 - Build the compass axis labels around the square

## Metadata

- **ID:** ZOD-SQR-017
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Build the four edge labels ("90° N" top, "270° S" bottom, "0° W" start, "180° E" end) that put Appendix C's directions directly on the square.

## Implementation Details

- 24px band outside the square on each edge; degree number in `axis` token, direction letter in `text-3`.
- Start/end edges' labels are rotated (per the mockup) and sit on the square's fixed left/right sides (since the square never mirrors — "start"/"end" here means the square's own fixed west/east, not RTL-logical start/end).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (visible "90° N" top, "270° S" bottom, "0° W" rotated left, "180° E" rotated right); `design-reference/zodiann/MASTER.md` §8.2 "Axis labels"; `design-reference/zodiann/DESIGN_DECISIONS.md` D13 for the rationale (also demonstrates the square doesn't mirror in Hebrew).

## Acceptance Criteria

- [x] All four labels render at the correct edges with correct rotation, matching the reference screenshot.
- [x] Labels remain on the same physical edges in both Hebrew and English builds.

## Dependencies

- [ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md) — Enforce LTR-always rendering of the square
- [ZOD-GAN-002](../computation-engine/ZOD-GAN-002-implement-gann-highlight-classification-blue-yellow-gray.md) — Implement Gann highlight classification (blue/yellow/gray)

## Specification References

- Appendix C
- DESIGN_DECISIONS.md D13
- MASTER.md §8.2

## Notes

- **From ZOD-L10-007 (2026-11-14):** `CompassDirection` (`gann_core`) may identify the edge, but the abbreviated labels (W / N / E / S, Hebrew מע׳ / צפ׳ / מז׳ / דר׳, kit.js `axW` …) are this task's own ARB keys, not `directionName`.
- **From ZOD-SQR-014 (2026-12-11):** add 48 (the two 24 px axis bands) to `SquareCellSizer`'s `reservedWidth`, on top of any scroll padding ZOD-SQR-015 passes; do not pad around the sizer.
- **From ZOD-SQR-015 (2026-12-12):** put the axis bands inside `SquareScroller`'s scroll view, around `SquareBoard`, and add 48 to the `reservedWidth` it passes to `SquareCellSizer`. The reveal measures the board itself, so the bands need no change there.
- **Delivered (2026-12-13):** `SquareAxisFrame` (`feature_square`, exported) inside `SquareScroller`; `ZodiannSize.squareAxisBand`; ARB keys `squareAxisWest/North/East/South`. The degree is weight 500 (MASTER §3), lighter than the mockups' 600. Screen readers hear the full direction name. Verified on the host only: nothing mounts the square until ZOD-SQR-020.
- **Deferred review minors:** the frame's colour-and-weight test runs in English only; the scroller's 61×61 test checks the bands, not the text inside them.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
