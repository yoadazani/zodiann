# ZOD-WHL-019 - Implement tap-row-to-snap wheel animation

## Metadata

- **ID:** ZOD-WHL-019
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Tapping a positions-table row rotates the wheel until that body sits under the pointer, animated.

## Implementation Details

- Animation: 450ms, `easeInOutCubic`, taking the shortest rotational arc to the target.
- Under reduced motion (system setting), the wheel jumps instantly with no animation (WH-13's explicit accessibility carve-out).

## Design Reference

`design-reference/zodiann/MASTER.md` §12 "Motion" ("Wheel snap to a body (WH-13): 450ms, easeInOutCubic, taking the shortest arc").

## Acceptance Criteria

- [x] Tapping any row rotates the wheel to put that body under the pointer within 450ms via the shortest arc. (Host: 450 ms is the animation's duration; from tap to landing is a frame or two more. Every row with a position, the arc across 0° in both directions and the curve are tested. A body with no position has no tap.)
- [x] With reduced motion enabled, the same tap produces an instant jump with no animation frames. (Host: Android's "Remove animations" and iOS's "Reduce Motion", each one state change and no frame callback left.)

## Dependencies

- [ZOD-WHL-018](../zodiac-wheel/ZOD-WHL-018-build-the-positions-table.md) — Build the positions table
- [ZOD-WHL-010](../zodiac-wheel/ZOD-WHL-010-implement-wheel-rotation-via-drag-rotate-wheel-mode.md) — Implement wheel rotation via drag (rotate-wheel mode)

## Specification References

- WH-13
- MASTER.md §12

## Notes

- **From ZOD-WHL-018 (2026-12-06, owner decision):** the positions table ships with read-only rows (`WheelPositionsTable`, `feature_wheel`); **this task owns the row tap**, which ZOD-UI-010's note had given to ZOD-WHL-018. Add an `onTap` (the callback that starts the snap) and a localized `semanticLabel` for each row (a screen reader announces it with "button"), and the focus and keyboard behaviour (`ZodiannTableRow` already gives Enter and Space, the focus ring and the hover fill once `onTap` is set). The rows are keyed by `Body`; the table gets its positions as `Map<Body, EphemerisResult> results`, so the longitude to rotate to is in that map. A body whose position failed has no longitude: give it no `onTap`.
- **State (2026-12-07):** Done (host). Plan: `docs/plans/ZOD-WHL-019-row-snap.md`. Not mounted on a screen until ZOD-WHL-025, so no device check.
- **What exists:** `WheelController.snapTo(longitude, animate:)`, `cancelSnap` and `snapDuration`; a finger landing on the wheel stops a snap; the positions table's rows pause playback and turn the wheel, reading the target after the next frame; the string `wheelSnapToBody`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
