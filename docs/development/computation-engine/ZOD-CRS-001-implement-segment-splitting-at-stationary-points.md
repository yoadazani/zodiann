# ZOD-CRS-001 - Implement segment splitting at stationary points

## Metadata

- **ID:** ZOD-CRS-001
- **Category:** [Computation Engine](../README.md#computation-engine) (`computation-engine/`)
- **Phase:** Phase 1
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

Split a search range into segments where the longitude speed doesn't change sign, so each segment has at most one crossing per degree and a double crossing near a station is never missed (R-1).

## Implementation Details

- Walk the range at a step small enough that no body moves more than 0.7° per step (per the spec's chosen step bound).
- Detect sign changes in speed between samples; bisect/refine to locate the stationary point precisely (CRS-A4) and store it.
- When the instantaneous rate is close to zero, sample more densely around that point (explicit mitigation for R-1 called out in "Degree crossings").
- Output: an ordered list of segments, each monotonic in longitude, plus the list of stationary points found (needed for CRS-A4 and T-CRS-2 double-crossing tests).
- Turning points alone do not give one crossing per segment (the Sun, the Moon and the node never turn, and Venus and Mars move forward for more than a full circle), so a segment also ends at each completed 360° of unwrapped longitude. The two boundary kinds are distinct: `StationaryBoundary` (a significant direction reversal) and `FullRevolutionBoundary` (a completed revolution, which is not a stationary point).

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] For a known retrograde body/period, the solver finds all three crossings of a degree the body passes three times (direct, then backward, then direct again).
- [x] Stationary points are stored and retrievable (not just used internally and discarded).
- [x] No segment contains an internal speed-sign change, other than a reversal under 0.01″ that contains no whole degree.
- [x] Each segment contains at most one crossing of any whole zodiac degree (CRS-A2): it ends at a `StationaryBoundary`, at a `FullRevolutionBoundary`, or at the range end, and a revolution boundary is not a stationary point. Three exceptions, finer than the split resolves: the up to 0.0011″ between the zero of the speed and the true turning point; the 46 ms backward TT step at 1972-01-01 (Moon 0.027″); and a reversal the sampling cannot detect (shorter than 1 minute, or shorter than the body's base step with a speed changing faster than the body's bound).
- [x] No crossing is duplicated or lost at a boundary that two segments share.

## Dependencies

- [ZOD-EPH-002](../computation-engine/ZOD-EPH-002-implement-the-swiss-ephemeris-ephemerisport-adapter-data-file-mode.md) — Implement the Swiss Ephemeris `EphemerisPort` adapter (data-file mode)

## Specification References

- "Degree crossings" (segment splitting)
- CRS-A2
- CRS-A4
- R-1

## Notes

- **A small reversal with no whole degree in it is ignored (owner decisions, 2026-11-28).** Two consecutive stations between which the body travels less than CRS-A3's 0.01″, with no whole degree between their longitudes (either station's longitude included), are dropped and the segments around them joined. A small reversal that contains a whole degree is kept. Acceptance criterion 3, CRS-A4 and the first sentence of CRS-A2 (no speed-sign change inside a segment) carry this exception; CRS-A2's one crossing per segment does not. The one known case from 1900 to 2100 is Neptune on 1920-08-03 (0.0066″, behind the Sun, from the library's light-deflection model; no whole degree within 971″).
- **Acceptance criterion 1** names the solver, which is ZOD-CRS-002, and stays unticked until that task finds the three moments (owner decision, 2026-11-29). This task supplies and tests what it rests on: three segments (direct, retrograde, direct) each containing the degree. Until then this task stays In Progress; the implemented, verified and reviewed splitter (criteria 2 to 5) satisfies ZOD-CRS-002's dependency on it (owner decision, 2026-11-29).
- **One crossing per segment (owner decision, 2026-11-28).** CRS-A2 holds for every returned segment, by splitting at completed revolutions as well as at stationary points; it is not read as a property between neighbouring samples. A segment owns its instants up to, not including, its closing boundary.
- **Criterion 4's first two exceptions.** From 1900 to 2100 neither contains a whole degree with the primary source (nearest 1.18″ for a turning point, 176″ at the 1972 step); the device test checks this. The backup source was not measured.
- **Sampling limit.** A reversal shorter than 1 minute, or shorter than the body's base step with an acceleration above the body's bound, can be missed. The sampled scans from 1900 to 2100 found one such reversal, Neptune's above, which holds no whole degree. This limit applies to criterion 3 as well as criterion 4.
- **Criterion 1 verified (2026-11-29)** through ZOD-CRS-002 on a physical Android device: Mercury reaches 40° three times in April and May 2023, forward, retrograde, forward (`apps/astro_mobile/integration_test/crossing_solver_test.dart`, `e1cfd88`).
- **Time-scale steps** ([record](../../decisions/ZOD-EPH-002-time-scale.md) section 4) add no segment boundary: no speed sign changes there and no jump contains a whole degree. ZOD-CRS-002 stops on time resolution.
- **Speed glitches near solar conjunction** create no station from 1900 to 2100 except the case above ([measurements](../../spikes/ZOD-CRS-001-station-scan.md)).
- Design: [`docs/superpowers/specs/2026-11-28-zod-crs-001-segment-splitting-design.md`](../../superpowers/specs/2026-11-28-zod-crs-001-segment-splitting-design.md).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Computation Engine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
