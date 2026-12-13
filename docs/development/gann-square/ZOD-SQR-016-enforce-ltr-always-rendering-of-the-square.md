# ZOD-SQR-016 - Enforce LTR-always rendering of the square

## Metadata

- **ID:** ZOD-SQR-016
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

The square is always displayed left to right, even in the Hebrew interface, so the geometric spiral layout is preserved.

## Implementation Details

- Wrap the square's canvas (and any text drawn on it) in `Directionality(textDirection: TextDirection.ltr)`, mirroring the wheel's approach ([ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md)).
- Verify this holds for the controls panel's field *order* too, where applicable — only the square grid itself is exempted from mirroring; surrounding chrome (labels, buttons) still mirrors normally per L-4.

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_he_dark.png` (compare directly against the `_en_` version — the square grid itself must be pixel-identical, only the surrounding panel chrome mirrors); `design-reference/zodiann/MASTER.md` §8.2 "Direction".

## Acceptance Criteria

- [x] The square grid is pixel-identical between the English and Hebrew screenshots.
- [x] Surrounding controls (labels, buttons, panel order) still mirror correctly per L-4.

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)

## Specification References

- SQ-21
- L-6
- MASTER.md §8.2

## Notes

- **From ZOD-SQR-005 (2026-12-10):** `SquareCanvas` already builds the left-to-right `Directionality` island and draws its text with `TextDirection.ltr`; this task verifies it under the Hebrew interface and adds that test.
- **From ZOD-SQR-015 (2026-12-12):** `SquareScroller` puts its scroll view left to right, and tests show it starts at the left in Hebrew. The pixel comparison of the two languages remains.
- **Status 2026-12-12:** criterion 1 is verified on the host (`square_ltr_test.dart`: the board's pixels match in English and Hebrew; no device run), and the Hebrew render was compared by eye with the reference. No production code changed. Criterion 2 stays open: the existing controls are verified to mirror (`square_mirroring_test.dart` and the controls' own tests), and the panel order waits for ZOD-SQR-020.
- **2026-12-13:** criterion 2 verified with the assembled screen (ZOD-SQR-020), on the host and on an Android phone in Hebrew: controls and panels mirror, the square stays left to right.
- **Deferred minors (code review):** the reveal test's on-screen check follows from the offset it already compares and hard-codes the 38 px cell (it does not assert the cell is centred); that test calls `reveal` directly in numbers mode, not through the "Show up to today" press; the phone comparison also compares the board's top, which sits under the translated swipe hint.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
