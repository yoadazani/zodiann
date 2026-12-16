# ZOD-NFR-003 - Measure square refresh latency on date/mode change

## Metadata

- **ID:** ZOD-NFR-003
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Measure time from a date/mode-changing touch event to the square's redraw, ensuring no noticeable delay.

## Implementation Details

- Instrument the touch-to-paint latency for mode switches, anchor changes, and size changes at the maximum 61×61 size.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] NFR-P2 passes: measured latency shows no noticeable delay at any tested size/mode combination. _All 170 timed events (17 kinds, 10 each, cold first event included) took at most 78.7 ms touch to paint against the agreed limit of 100 ms, on a Galaxy A51 at code `e88a76d`. Not judged by eye; finger-to-screen latency of the touch hardware is not included. The numbers size-up is typed through the field's text-input entry point (a stand-in for keystrokes); its commit is a real touch. Closed by the product owner on 2026-12-16. [Record](../../spikes/ZOD-NFR-003-square-refresh-latency.md)._

## Dependencies

- [ZOD-SQR-001](../gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md) — Build the mode switcher with state preservation
- [ZOD-SQR-002](../gann-square/ZOD-SQR-002-build-the-anchor-field-and-anchor-to-today-now-shortcut.md) — Build the anchor field and "Anchor to today/now" shortcut
- [ZOD-SQR-003](../gann-square/ZOD-SQR-003-build-the-square-size-selector-presets-custom.md) — Build the square-size selector (presets + custom)
- [ZOD-SQR-005](../gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md) — Build the square canvas (single-canvas cell grid)

## Specification References

- NFR-P2

## Notes

- This task does not measure the speed of the degree-crossing query; that budget is ZOD-NFR-004.
- The code changed after the measurement (the label reuse of `f1be9ae` and the one-cell margin of `5b42fa4`); NFR-003 was not measured again on it (the closing instruction was to use the existing evidence).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
