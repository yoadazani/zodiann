# ZOD-SQR-015 - Implement the square's own horizontal-scroll container

## Metadata

- **ID:** ZOD-SQR-015
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

When the square is wider than the available width, it scrolls horizontally inside its own panel — the page itself must never scroll sideways.

## Implementation Details

- Scrollable container wraps only the square canvas, independent of the page's vertical scroll.
- Phone: show a "Swipe the square sideways" hint per D14/MASTER.md §8.1.
- Scroll origin starts at the left edge even in the Hebrew interface (ties to [ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md)'s LTR-always rule).

## Design Reference

`design-reference/zodiann/responsive/mobile/square-of-nine_*` (visible horizontal-scroll affordance/hint); `design-reference/zodiann/MASTER.md` §8.1 "Phone" bullet.

## Acceptance Criteria

- [x] The page body never scrolls horizontally at any breakpoint (NFR-C2). Container only; the assembled screen is checked by ZOD-SQR-020.
- [x] On phone, the square scrolls sideways within its panel, with the swipe hint shown.
- [x] Scroll starts at the left edge in both Hebrew and English builds.

## Dependencies

- [ZOD-SQR-014](../gann-square/ZOD-SQR-014-implement-responsive-cell-size-rules.md) — Implement responsive cell-size rules

## Specification References

- SQ-20
- SQ-21
- NFR-C2
- MASTER.md §8.1

## Notes

- **From ZOD-SQR-004 (2026-12-10):** the "Show up to today / now" button resizes and selects today's cell, then calls `SquareShowTodayButton.onReveal(cell)` with that cell number. It does not scroll. This task owns the scroll container: wire `onReveal` to scroll the container so the cell is centered (SQ-6). Plan: `docs/plans/ZOD-UI-012-ZOD-SQR-004-banner-and-show-up-to-today.md`.
- **From ZOD-SQR-010 (2026-12-11):** wrap `SquareBoard` in the scroll container. Taps and drags are already told apart (a drag selects nothing), and a tap after a scroll hits the cell under the finger.
- **From ZOD-SQR-014 (2026-12-11):** put `SquareCellSizer(builder: ...)` outside the scroll view and `SquareBoard(cellSize:, labelFontSize:)` inside; `sizing.scrolls` says when to show the swipe hint. Any horizontal padding inside the sizer (the kit's phone 12 px each side, 24) must be passed in `reservedWidth`, or `sizing.scrolls` is wrong.
- **From ZOD-SQR-015 (2026-12-12):** **Done (host).** Code head `54e0b18`; plan `docs/plans/ZOD-SQR-015-square-scroll-container.md`. `SquareScroller` and `SquareScrollerController` in `feature_square`. No device check is possible: nothing mounts the square until ZOD-SQR-020.
  - The swipe hint shows on a phone only when the square scrolls (the kit shows it on every phone layout, but never draws a square that fits).
  - A reveal centres the cell sideways in the square and up or down in the page; it animates for 240 ms and jumps with animations off or motion reduced.
  - A square that fits is centred above phone width and starts at the left on a phone.
  - Deferred review minors: the vertical reveal measures against the nearest viewport of either direction (wrong only if a horizontal pager sat between the page and the square; none exists); a reveal does nothing while the scroller is not built (a lazy page); `_cellSize` is written in the sizer's builder.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
