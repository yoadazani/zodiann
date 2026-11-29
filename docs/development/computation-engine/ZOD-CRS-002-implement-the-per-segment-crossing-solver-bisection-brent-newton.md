# ZOD-CRS-002 - Implement the per-segment crossing solver (bisection/Brent + Newton refinement)

## Metadata

- **ID:** ZOD-CRS-002
- **Category:** [Computation Engine](../README.md#computation-engine) (`computation-engine/`)
- **Phase:** Phase 1
- **Priority:** Critical
- **Status:** In Progress
- **Scope:** MVP

## Description

Within a single monotonic segment (from [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md)), find the exact moment longitude equals a target whole degree, to the required precision.

## Implementation Details

- Initial estimate: linear interpolation of the moment a whole degree is crossed within the segment.
- Refine up to three times: `t ← t − (l(t) − d) ÷ v`, where `v` is the instantaneous rate measured over one minute.
- Use a guaranteed-convergent bracketed method (bisection or Brent) within the segment, down to 0.01 arcseconds of longitude (CRS-A3).
- A fixed time-step scan must **not** be the primary method — it's only used as the independent oracle in tests (T-CRS-2).
- Display the resulting moment to the second (CRS-A5).
- Explicitly handle the 359.9999° → 0° wraparound: the degree of a body is `floor(longitude)`, and crossing from 359.9999 into the next whole revolution returns degree `0`, never `360` or a negative value (CRS-A5, T-CRS-3).

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] T-CRS-1 passes: longitude at every reported crossing moment is within the defined tolerance of the requested degree.
- [x] T-CRS-3 passes: a crossing at the 359.9999→0 boundary reports degree 0.
- [x] Convergence is to 0.01 arcseconds (CRS-A3), independent of the initial step size used by ZOD-CRS-001.

## Dependencies

- [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md) — Implement segment splitting at stationary points

## Specification References

- "Degree crossings" (refinement formula)
- CRS-A1 to CRS-A5
- T-CRS-1
- T-CRS-3

## Notes

- **Status (2026-11-29):** implemented, verified on the host and independently reviewed; **In Progress until device verification passes** (owner decision, 2026-11-29). Criteria 2 and 3 are verified with synthetic ports; T-CRS-1 stays unticked until the production port is checked on a device. The device test `apps/astro_mobile/integration_test/crossing_solver_test.dart` has not been run: the app is present on the owner's phone, and nothing may overwrite it without the owner's approval. That run also closes ZOD-CRS-001 criterion 1.
- **Departures from the text above (owner decisions, 2026-11-29):** corrections use the ephemeris speed (CRS-A1), not a rate measured over one minute; the core keeps the moment at full precision and only the screen and the export round it to the second (CRS-A5).
- **Direction:** each result carries `retrograde` from the longitude; at a turning point exactly on a degree it is the direction after the turn, wherever the range ends. Design: [`docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md`](../../superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md).
- **From ZOD-CRS-001 (owner decision, 2026-11-29):** its acceptance criterion 1 ("the solver finds all three crossings of a degree the body passes three times") stays unticked until this task finds those moments. This task's plan includes that test (Mercury, April and May 2023, degree 40) and ticks it. After verification it sets ZOD-CRS-001 to Done in its task file, in `TASKS.md` and in `docs/PROGRESS.md` (Completed Tasks). The implemented, verified and reviewed splitter satisfies this task's dependency on ZOD-CRS-001 (owner decision, 2026-11-29). Hand-offs: ZOD-CRS-001 [design](../../superpowers/specs/2026-11-28-zod-crs-001-segment-splitting-design.md) section 9.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Computation Engine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
