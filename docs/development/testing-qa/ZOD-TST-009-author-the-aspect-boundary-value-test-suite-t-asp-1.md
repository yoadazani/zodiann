# ZOD-TST-009 - Author the aspect boundary-value test suite (T-ASP-1)

## Metadata

- **ID:** ZOD-TST-009
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Dedicated test asserting every row of the aspects table is tested exactly at its orb boundary and just outside it, per the spec's explicit per-row requirement.

## Implementation Details

- For each of the five aspects (conjunction/sextile/square/trine/opposition), construct a body pair exactly at `angle ± orb` (should detect) and at `angle ± orb + ε` (should not detect).
- Must be parameterized/looped per row so adding a future aspect type to the table automatically gets this coverage (per "every row in the aspects table in this document requires a test").

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] All five aspects have both an in-bounds and an out-of-bounds boundary case tested. *(`packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart`, 21 tests: each row detected exactly at `angle − orb` and `angle + orb`, and not detected one step outside either, in both body orders. Mutants M1 to M16 each failed it, listed in `72af84a`.)*
- [x] Test structure makes it obvious a new aspect-table row needs a corresponding case added. *(The tests are generated from `AspectKind.values` and read a literal copy of the table. Mutant M17, a sixth kind, failed the coverage test and the new kind's four cases, each naming it; with its one literal row added, all 25 passed.)*

## Dependencies

- [ZOD-ASP-001](../computation-engine/ZOD-ASP-001-implement-aspect-detection-between-body-pairs.md) — Implement aspect detection between body pairs

## Specification References

- T-ASP-1

## Notes

- **From ZOD-ASP-001 (2026-12-01):**
  - **API (`astro_core`):** `aspectBetween(first, second, orbs:)` and `findAspects(positions, orbs:)`; the angle and default orb are on `AspectKind`.
  - The edges in `packages/astro_core/test/aspects/find_aspects_test.dart` are that task's own tests. This task's suite goes in `test/accuracy/`, takes literal values from the specification, loops per row, fails when a row has no case, and closes ZOD-ASP-001 criterion 1.
  - Build boundary pairs whose separation is exact in doubles (one body at 0°, or whole degrees such as 358° and edge − 2). The rule has no tolerance, so an arbitrary decimal pair on an edge can fall outside: 10.1° and 18.1° are `8.000000000000002°` apart.
  - Conjunction −8° and opposition +8° are not reachable separations (Δ is in `[0, 180]`); they give the same Δ as the reachable edges.
  - It may start once ZOD-ASP-001's implementation, host tests and independent code review have passed (its other dependencies still apply).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
