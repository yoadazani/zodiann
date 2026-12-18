# ZOD-NFR-004 - Validate the 2-second-per-year crossing-table budget

## Metadata

- **ID:** ZOD-NFR-004
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Verify the degree-crossing table for one planet over one year computes in under two seconds on a mid-range phone, per the product's stated success criterion.

## Implementation Details

- Benchmark [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md)'s query for a single body over a 1-year range on representative mid-range hardware (or an equivalent emulator profile).
- If the budget isn't met, profile [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md)/002 for the bottleneck (likely segment-splitting sample density) before optimizing.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] A single-body, one-year crossing query completes in under 2 seconds on the target mid-range profile.

## Dependencies

- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)
- [ZOD-NFR-001](../performance-accessibility-reliability/ZOD-NFR-001-move-crossing-table-computation-to-a-background-isolate.md) — Move crossing-table computation to a background isolate

## Specification References

- "Success criteria (measurable targets)" (2-second budget)

## Notes

- **From ZOD-CRS-004 (2026-11-29):** ZOD-CRS-004 criterion 2 is open and names this task for its verification. (Update 2026-12-18: criterion 2 was verified by ZOD-CRS-004's own full-range measurement, `docs/spikes/ZOD-CRS-004-full-range-budget.md`.) Earlier timings, Galaxy S22 Ultra (not mid-range), debug build of `fe56900`, 3,660 days from 2020-01-01, every degree, one run each: phone awake, all except the Moon 1,289 ms (15,090 rows) and the Moon 1,986 ms capped, 2,073 ms with all rows (48,230 crossings); phone asleep, 7,252 ms and 120,816 ms. Time only while the phone is awake and the app is in front.
- **Start condition (owner decision, 2026-11-29):** this task may start once ZOD-CRS-004 has its implementation, host tests and independent code review passed, even while its criteria 2 and 4 are open (met, `7a57df7`; `fe56900` changed the device test only). Its other dependencies still apply.
- **Result (2026-12-18):** met. Interpretation used: Galaxy A51 (SM-A515F), profile build; the slowest of the 11 bodies, each over 365 days at every degree (and at degree 0 as a reference); through the production search (the ZOD-NFR-001 isolate), isolate start-up and row transfer included, drawing the rows not; the first (cold) run of each of three launches counted; the slowest of 828 runs decides. Slowest: the Moon, 587.4 ms, against 2,000 ms; no run over 600 ms. Record: `docs/spikes/ZOD-NFR-004-crossing-year-budget.md`. The test is `apps/astro_mobile/integration_test/crossing_year_budget_test.dart`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
