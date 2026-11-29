# ZOD-CRS-003 - Implement the retrograde mark on crossing results

## Metadata

- **ID:** ZOD-CRS-003
- **Category:** [Computation Engine](../README.md#computation-engine) (`computation-engine/`)
- **Phase:** Phase 1
- **Priority:** Medium
- **Status:** In Progress
- **Scope:** MVP

## Description

Tag each found crossing with whether the body was moving backward at that moment.

## Implementation Details

- Determine the mark by the sign of the difference in the step (i.e., which direction the segment from [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md) was moving), not a fresh speed lookup.
- Populate the `Crossing.retrograde` field from the data model ([ZOD-FND-012](../foundations-architecture/ZOD-FND-012-define-usersettings-squareconfig-highlightrule-crossing-dart-data.md)).

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] A crossing found inside a backward-moving segment is marked retrograde; one in a forward segment is not.
- [ ] Covered by T-CRS-2 (no crossing is missing or mismarked across a retrograde period).

## Dependencies

- [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md) — Implement segment splitting at stationary points
- [ZOD-CRS-002](../computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md) — Implement the per-segment crossing solver (bisection/Brent + Newton refinement)

## Specification References

- "The retrograde mark is determined by the sign of the difference in the step"

## Notes

- **From ZOD-CRS-002 (2026-11-29):** the mark is the event's `retrograde` from `findDegreeCrossings`, not `MotionSegment.retrograde`; near a turn the two can differ. This supersedes the wording of the first acceptance criterion, "inside a backward-moving segment". A crossing exactly at a turning point carries the direction after the turn (ZOD-CRS-002 design section 4). A `touch` and a `DegreeJump` need a display decision.
- **Start condition (owner decision, 2026-11-29):** met; ZOD-CRS-002 is Done since 2026-11-29.
- **Status (2026-11-29):** `crossingsFrom` is implemented, verified on the host and independently reviewed (`6e6c9a3`). Criterion 1 is verified, read with the event's direction as the first note says. Design: [`docs/superpowers/specs/2026-11-29-zod-crs-003-retrograde-mark-design.md`](../../superpowers/specs/2026-11-29-zod-crs-003-retrograde-mark-design.md).
- **Touch and jump:** both are ordinary rows (design section 4).
- **Criterion 2 is open:** it closes with the comparison of [ZOD-TST-007](../testing-qa/ZOD-TST-007-author-the-dense-scan-crossing-completeness-oracle-t-crs-2-acc-4.md), which then sets this task Done. The synthetic one-minute comparison (`crossings_dense_scan_test.dart`) does not close it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Computation Engine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
