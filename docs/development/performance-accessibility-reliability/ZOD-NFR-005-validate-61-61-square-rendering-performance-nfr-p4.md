# ZOD-NFR-005 - Validate 61×61 square rendering performance (NFR-P4)

## Metadata

- **ID:** ZOD-NFR-005
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Confirm the maximum square size renders with no unnecessary horizontal scroll and no slowdown, across all three modes.

## Implementation Details

- Open a 61×61 square in each of Numbers, Dates, and Date-and-time modes on a representative device/viewport and measure render time and scroll behavior.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] NFR-P4 passes in all three modes at 61×61. _**Closed by the product owner on 2026-12-16 with two accepted exceptions: the original thresholds were not met, and this is not a claim that the criterion fully passed.** Met: first render of every gated start (slowest build at most 82.8 ms, raster at most 29.3 ms, limit 100), the scroll build side (p99 at most 9.8 ms), the layout checks, and every resize step except the one below. Not met, accepted: (1) the scroll raster p99 of 16.8 to 24.6 ms (limit 16) in 18 of 18 runs, with a raster frame over 32 ms in 4 of 18, on the shipped OpenGLES backend; (2) the 700 dp step of the numbers resize series, 114 ms at 61×61 and 116 ms at 21×21 (limit 100). Galaxy A51; not judged by eye. [Record](../../spikes/ZOD-NFR-005-square-61-rendering.md)._

## Dependencies

- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)
- [ZOD-SQR-014](../gann-square/ZOD-SQR-014-implement-responsive-cell-size-rules.md) — Implement responsive cell-size rules
- [ZOD-SQR-015](../gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md) — Implement the square's own horizontal-scroll container

## Specification References

- NFR-P4

## Notes

- The two accepted exceptions are documented with their evidence in the record and in `docs/spikes/ZOD-NFR-005-profiler-investigation.md`.
- The measurement of the shipped code (label reuse `f1be9ae`, one-cell margin `5b42fa4`, OpenGLES) is partly composed from two runs; see the record.
- **From ZOD-SQR-014 (2026-12-11):** this task owns the "no slowdown" half of NFR-P4. Resizing a window steps through cell sizes, and each step lays out every label again (up to 3,721 cells); measure it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
