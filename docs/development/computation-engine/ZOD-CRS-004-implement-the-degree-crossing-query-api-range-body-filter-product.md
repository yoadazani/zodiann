# ZOD-CRS-004 - Implement the degree-crossing query API (range, body filter, product limits)

## Metadata

- **ID:** ZOD-CRS-004
- **Category:** [Computation Engine](../README.md#computation-engine) (`computation-engine/`)
- **Phase:** Phase 1
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Expose the public entry point the wheel screen calls: "for this body (or all bodies), find every crossing of every whole degree in this date range," with the spec's hard limits enforced in the core (not just the UI).

## Implementation Details

- Accept: one body or "all" (Moon excluded from "all" per WH-20 — enforced here, not just filtered in the UI, so a background computation never wastes time on a Moon-in-"all" case), a date range up to 3,660 days, an optional sign/degree-within-sign filter.
- Internally: for "all," run [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md)/002/003 once per included body per requested degree(s), merging results sorted by time.
- Cap returned rows at 2,500 but also return the true total count (for the UI's "43 crossings" counter) — capping must not silently distort the count shown to the user.
- Designed to run inside an `Isolate` (actual isolate wiring is [ZOD-NFR-001](../performance-accessibility-reliability/ZOD-NFR-001-move-crossing-table-computation-to-a-background-isolate.md), but this API must be isolate-safe: no closures over non-sendable state).

## Design Reference

No direct design reference applies — this is the core API consumed by `design-reference/zodiann/screens/01-zodiac-wheel_*` "Degree crossings" panel, built in [ZOD-WHL-022](../zodiac-wheel/ZOD-WHL-022-implement-tap-crossing-row-to-navigate-interaction.md) onward.

## Acceptance Criteria

- [x] Requesting "all" never computes the Moon.
- [x] A query spanning the full 3,660-day limit returns within the 2-second-per-year budget scaled appropriately (performance verified in ZOD-NFR-004).
- [x] The row cap (2,500) and the true total are both correctly reported for a query that exceeds the cap.
- [x] T-CRS-2 passes using this API end-to-end against the small-step-scan oracle.

## Dependencies

- [ZOD-CRS-001](../computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md) — Implement segment splitting at stationary points
- [ZOD-CRS-002](../computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md) — Implement the per-segment crossing solver (bisection/Brent + Newton refinement)
- [ZOD-CRS-003](../computation-engine/ZOD-CRS-003-implement-the-retrograde-mark-on-crossing-results.md) — Implement the retrograde mark on crossing results

## Specification References

- WH-16
- WH-17
- WH-20
- "Product limits" (Degree crossings section)

## Notes

- **From ZOD-CRS-002 (2026-11-29):** call `splitIntoSegments`, then `findDegreeCrossings`, passing sign and degree filters as the degree set. Handle both event types (`DegreeCrossing`, `DegreeJump`) and all three failures (`CrossingEphemerisFailure`, `CrossingUnexplainedJump`, `CrossingUnshownReversal`); never show a failure as an empty table. Two adjacent date ranges that share an end instant can each report a crossing on it: deduplicate when joining ranges.
- **Start condition (owner decision, 2026-11-29):** met for ZOD-CRS-002, which is Done since 2026-11-29. Its other dependencies still apply.
- **From ZOD-CRS-003 (2026-11-29):** call `crossingsFrom` on each body's success, after handling failures; merge by time; remove the duplicate on an instant two ranges share. Rows do not say touch or jump. Start condition: ZOD-CRS-003 implemented, host tests passing and code review passed (met, `6e6c9a3`). Criterion 4 here is T-CRS-2, authored by ZOD-TST-007, which depends on this task: settle at planning how the two close.
- **Status (2026-11-29):** implemented and independently reviewed on `task/ZOD-CRS-004-crossing-query-api`; criteria 1 and 3 are verified by host tests and on a physical Android device (code head `fe56900`). The task stayed In Progress until criterion 2 was verified (2026-12-18).
- **Criterion 2 was open (owner decision, 2026-11-29; verified 2026-12-18, see below):** it has not been independently verified. Timings by the implementing session, one run each, Galaxy S22 Ultra, debug build, 3,660 days: phone awake, the Moon 1,986 ms capped and 2,073 ms with all rows, all except the Moon 1,289 ms; an earlier run with the phone asleep took 120,816 ms for the Moon and failed the 20-second limit (`docs/PROGRESS.md`, Verification). The mid-range measurement is ZOD-NFR-004's. The criterion also names ZOD-NFR-003, which measures the Square. This supersedes the line of design section 5 that closes this criterion by the device timing.
- **Criterion 4 verified (2026-11-29, ZOD-TST-007, code head `6a1abf8`):** `queryCrossings` for each body on its own, with all rows, in consecutive 3,660-day pieces, matched the small-step scan on a physical Android device. This task is Done when criterion 2 is ticked too.
- **Criterion 2 verified (2026-12-18, this task's own measurement, code head `0bdb4c1`):** the full 3,660-day query through the production search on a Galaxy A51 (profile build), every body at every degree and at degree 0 and all except the Moon, from 2026 and from 2000, three launches of 288 runs: the slowest of 864 runs was 6,081.6 ms (the Moon at every degree, 2,500 rows of 48,227), against the scaled limit of 20 s. Record: [`docs/spikes/ZOD-CRS-004-full-range-budget.md`](../../spikes/ZOD-CRS-004-full-range-budget.md). All four criteria are verified; the task is Done. The sentence of the earlier note that says the criterion also names ZOD-NFR-003 is wrong: it names only ZOD-NFR-004.
- **Mid-range timing (2026-12-18, ZOD-NFR-004):** one body over one year, every degree, through the production search on a Galaxy A51 (profile build): the slowest of 828 runs was 587.4 ms (the Moon), against 2,000 ms. This one-year figure is corroborating context only; criterion 2 is verified by the full-range measurement above. Record: `docs/spikes/ZOD-NFR-004-crossing-year-budget.md`. This is a pointer only; the criterion above is not ticked and the status is unchanged.
- **Shared-instant duplicates** (the ZOD-CRS-002 and 003 notes above) do not arise inside one query, which never cuts its range; the duty passes to callers that join queries (ZOD-NFR-001, ZOD-TST-007).
- **Downstream start condition (owner decision, 2026-11-29):** dependent tasks may start once this task's implementation, host tests and independent code review have passed (met). It stays In Progress until criteria 2 and 4 are satisfied.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Computation Engine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
