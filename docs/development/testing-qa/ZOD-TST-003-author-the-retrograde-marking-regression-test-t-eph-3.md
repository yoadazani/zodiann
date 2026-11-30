# ZOD-TST-003 - Author the retrograde-marking regression test (T-EPH-3)

## Metadata

- **ID:** ZOD-TST-003
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Verify retrograde marking against a known, published Venus or Mercury retrograde window.

## Implementation Details

- Source a published retrograde start/end date pair (e.g., a well-documented Mercury retrograde) as the fixture.
- Assert direct/retrograde/direct transitions land on the correct sides of the known boundary dates.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] Test fails if retrograde detection logic (ZOD-EPH-005) is broken or inverted.
- [x] Covers at least one full retrograde cycle (direct → retrograde → direct).

## Dependencies

- [ZOD-EPH-005](../computation-engine/ZOD-EPH-005-implement-retrograde-detection-and-position-formatting.md) — Implement retrograde detection and position formatting

## Specification References

- T-EPH-3

## Notes

- **Done 2026-11-30, together with ZOD-EPH-005.** Published table: SkyEye (Obliquity, JPL DE406) stations in ecliptic longitude, Venus 2023-07-23 to 09-04, Mercury 2023-04-21 to 05-15 and 08-23 to 09-15, each judged from 30 days before to 30 days after, station days left out (`integration_test/support/retrograde_windows.dart`). Criterion 1: with `motionOf` inverted (M2) or always direct (M4) the same judgement fails on the host; criterion 2: the three windows. Phone run (code head `d5c2e41`): 102, 83 and 82 samples (42, 23, 22 retrograde), no mismatch. The comparison with the Swiss Ephemeris runs only on a phone (`integration_test/retrograde_marking_test.dart`).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
