# ZOD-TST-007 - Author the dense-scan crossing-completeness oracle (T-CRS-2 / ACC-4)

## Metadata

- **ID:** ZOD-TST-007
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1
- **Priority:** Critical
- **Status:** Not Started
- **Scope:** MVP

## Description

Build the very-small-step brute-force scan (test-only, never shipped as the production method) used to verify the real solver never misses or invents a crossing — directly targeting R-1's named risk.

## Implementation Details

- Implement a naive fixed-step scanner (fine enough to not itself miss a double-crossing near a station) as a test utility, explicitly isolated from production code so it can never accidentally become the shipped algorithm (the spec explicitly forbids that: "a fixed time-step scan is not the primary method").
- Run for every body, including during a known retrograde period, and diff the oracle's crossing count/times against [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md)'s real output.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] T-CRS-2 passes: no missing or extra crossing for a fast body (e.g., Moon) and a retrograde body, across the full tested range.
- [ ] ACC-4 passes for every one of the ten bodies.
- [ ] The oracle scanner lives only in test code, never imported by production code paths.

## Dependencies

- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)

## Specification References

- T-CRS-2
- ACC-4
- R-1

## Notes

- **From ZOD-CRS-003 (2026-11-29):** this comparison closes [ZOD-CRS-003](../computation-engine/ZOD-CRS-003-implement-the-retrograde-mark-on-crossing-results.md) criterion 2: compare the retrograde marks as well as counts and times, then tick it and set ZOD-CRS-003 Done in its task file, `TASKS.md` and `docs/PROGRESS.md`. A touch is one row. Near a turning point and at a time step the oracle needs its own tolerance.
- **From ZOD-CRS-004 (2026-11-29):** compare against `queryCrossings` with `allRows: true`. This comparison closes ZOD-CRS-004 criterion 4 as well as ZOD-CRS-003 criterion 2: tick both; ZOD-CRS-003 is then Done, and ZOD-CRS-004 once its criterion 2 is ticked too. Start condition: ZOD-CRS-004 host tests and code review passed (met, `7a57df7`). `queryCrossings` rejects a span over 3,660 days, so a longer tested range is several queries: start each at the previous one's end instant and remove each row repeated on that shared instant, matched on body, degree and instant. Leave no gap between queries (such as a start one microsecond later): a degree passed in it would be reported by neither.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
