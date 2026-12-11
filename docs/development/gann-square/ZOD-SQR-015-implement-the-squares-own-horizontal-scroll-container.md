# ZOD-SQR-015 - Implement the square's own horizontal-scroll container

## Metadata

- **ID:** ZOD-SQR-015
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Not Started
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

- [ ] The page body never scrolls horizontally at any breakpoint (NFR-C2).
- [ ] On phone, the square scrolls sideways within its panel, with the swipe hint shown.
- [ ] Scroll starts at the left edge in both Hebrew and English builds.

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

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
