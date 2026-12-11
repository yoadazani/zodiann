# ZOD-NFR-005 - Validate 61×61 square rendering performance (NFR-P4)

## Metadata

- **ID:** ZOD-NFR-005
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Confirm the maximum square size renders with no unnecessary horizontal scroll and no slowdown, across all three modes.

## Implementation Details

- Open a 61×61 square in each of Numbers, Dates, and Date-and-time modes on a representative device/viewport and measure render time and scroll behavior.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] NFR-P4 passes in all three modes at 61×61.

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)
- [ZOD-SQR-014](../gann-square/ZOD-SQR-014-implement-responsive-cell-size-rules.md) — Implement responsive cell-size rules
- [ZOD-SQR-015](../gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md) — Implement the square's own horizontal-scroll container

## Specification References

- NFR-P4

## Notes

- **From ZOD-SQR-014 (2026-12-11):** this task owns the "no slowdown" half of NFR-P4. Resizing a window steps through cell sizes, and each step lays out every label again (up to 3,721 cells); measure it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
