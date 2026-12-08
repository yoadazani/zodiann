# ZOD-WHL-022 - Implement tap-crossing-row-to-navigate interaction

## Metadata

- **ID:** ZOD-WHL-022
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Tapping a degree-crossing row sets the wheel's time to that crossing's moment, rotates the wheel so that degree sits under the pointer, and scrolls the screen up to the wheel.

## Implementation Details

- Reuses the snap-animation behavior from [ZOD-WHL-019](../zodiac-wheel/ZOD-WHL-019-implement-tap-row-to-snap-wheel-animation.md) (same 450ms/reduced-motion rule) but targets a specific degree rather than "wherever a body currently is."
- Scroll-to-wheel must work from any scroll position, including deep in a long crossings list.

## Design Reference

No new visual element — this is an interaction wired across the already-specified wheel ([ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md)–019) and crossings list ([ZOD-WHL-021](../zodiac-wheel/ZOD-WHL-021-build-the-degree-crossings-results-table-list-and-moon-exclusion-rule.md)).

## Acceptance Criteria

- [x] Tapping a row sets the date/time field to that exact crossing moment.
- [x] The wheel rotates (animated per ZOD-WHL-019's rules) so the crossing's degree is under the pointer.
- [x] The screen auto-scrolls to bring the wheel into view.

## Dependencies

- [ZOD-WHL-019](../zodiac-wheel/ZOD-WHL-019-implement-tap-row-to-snap-wheel-animation.md) — Implement tap-row-to-snap wheel animation
- [ZOD-WHL-021](../zodiac-wheel/ZOD-WHL-021-build-the-degree-crossings-results-table-list-and-moon-exclusion-rule.md) — Build the degree-crossings results table/list and Moon-exclusion rule

## Specification References

- WH-19

## Notes

- **From ZOD-WHL-019 (2026-12-07):** call `snapTo(degree, animate:)`, with `animate` false when `MediaQuery.disableAnimationsOf` or `MediaQuery.reduceMotionOf` is set. `snapTo` does not pause playback: decide here whether a crossing row does.
- **From ZOD-WHL-021 (2026-12-07):** add the tap to `WheelCrossingResults` rows; the rows are read-only today. Set the time to `crossingDisplayInstant`, which differs from criterion 1's "exact crossing moment" by up to 0.5 s (settle that here), and decide whether playback pauses.
- **Done (host) 2026-12-08, code head `2a3168c`:** the time set is the row's (`crossingDisplayInstant`, the crossing to the nearest second), so field and row show the same minute; that is what criterion 1's "exact crossing moment" means here. A tap pauses playback. The criteria are ticked on host tests, **not on a device** (nothing mounts the panel before ZOD-WHL-025).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
