# ZOD-TST-005 - Author the astronomy-engine backup comparison suite (ACC-2)

## Metadata

- **ID:** ZOD-TST-005
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Run the same T-EPH-1 reference set against the astronomy-engine adapter, at the looser arcminute tolerance, to catch a fault in the backup source.

## Implementation Details

- Reuses [ZOD-TST-001](../testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md)'s fixture, swapping the `EphemerisPort` implementation under test to [ZOD-EPH-004](../computation-engine/ZOD-EPH-004-spike-implement-the-astronomy-engine-ephemerisport-adapter-backup.md)'s adapter.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] Every body in the fixture is within 1 arcminute of the JPL Horizons reference using the astronomy-engine adapter, at every fixture instant within the adapter's covered range (1899-12-31T12:00Z to 2100-01-01T12:00Z); the adapter refuses the later instants as `OutOfCoveredRange`. *(Phone: `integration_test/astronomy_accuracy_test.dart`, 610 rows at 60 arcseconds, largest 17.589 (Neptune), ZOD-EPH-006's run at `e5dff46` on a Galaxy A51, reused at `fc758fc` where only comments differ in the phone build's paths. Host: `apps/astro_mobile/test/backup_reference_test.dart` pins the 610 rows and the bound and shows the other 30 rows refused; `horizons_reference_match_test.dart` keeps the device copy equal to the dataset.)*

## Dependencies

- [ZOD-EPH-004](../computation-engine/ZOD-EPH-004-spike-implement-the-astronomy-engine-ephemerisport-adapter-backup.md) — Spike + implement the astronomy-engine `EphemerisPort` adapter (backup/oracle)
- [ZOD-TST-001](../testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md) — Build the JPL Horizons reference dataset (T-EPH-1 / ACC-1)

## Specification References

- ACC-2

## Notes

- **2026-11-22, from ZOD-EPH-004 (owner decision D12, Option 2): ΔT and the time scale of the comparison.** At **UT instants** the astronomy-engine adapter's Moon exceeds the 60-arcsecond bound of ACC-2 against JPL Horizons late in the range (78.6 arcseconds at 2099-12-31T23:59:59Z; about 3 arcseconds at 2025) because the library's UT-to-TT model (ΔT, 202.65 s at 2100) differs from Horizons's (about 69.18 s, held constant for the future); Swiss Ephemeris shows the same effect smaller (about 14 arcseconds at 2100). The theory is not at fault: asked at the same TT, every body is within 17.6 arcseconds over the 53 instants. ZOD-EPH-004 therefore judged its own ACC-2 test at **equivalent TT instants** (the adapter is called with the UTC instant; Horizons is asked at the TT the adapter's own conversion assigns, pinned by a device test), and documented ΔT separately in [`docs/spikes/ZOD-EPH-004-delta-t.md`](../../spikes/ZOD-EPH-004-delta-t.md). **This task must decide how its own T-EPH-1 comparison treats ΔT** (a TT-consistent reference as in ZOD-EPH-004, a restricted range for the Moon, or another bound), because a comparison at UT instants will meet the same effect. The specification's literal ACC-1 and ACC-2 text and ZOD-TST-001 are unchanged by that decision.
- **2026-11-21, from ZOD-EPH-004 (owner decision D6, Option A): the T-EPH-1 run stays here.** ZOD-EPH-004 proves ACC-2's bound with its own Horizons fixture and device test (all 53 instants of `reference_dates.json`, ten physical bodies, 60 arcseconds) and amended its first criterion to say so; this task keeps the shared T-EPH-1 comparison suite run against the astronomy-engine adapter. See the 2026-11-22 note above for the time scale.
- **From ZOD-EPH-006 (2026-12-01):** the backup now uses the primary's time conversion from 1972, so the delta T question above is settled. The device ACC-2 gate (`apps/astro_mobile/integration_test/astronomy_accuracy_test.dart`) already reads the shared dataset at 60″ for the ten bodies at the 61 instants in the backup's range (all within 17.589″ on an arm64 phone). The three later instants and the node stay with this task. The TT fetch tool is removed; the UT fetch tool remains, and the hardening noted earlier still applies before it is run. [Record](../../decisions/ZOD-EPH-006-backup-time-scale.md).
- **2026-12-01, owner decisions at planning:** (1) the backup's covered range is unchanged and the acceptance criterion is worded to it: 61 of the 64 instants are judged, and the three after the range are refused. ACC-2's specification text ("the same set") is unchanged; the backup is not validated after 2100-01-01T12:00Z. (2) The mean node is checked through the backup adapter against the Swiss Ephemeris mean node at all 64 instants, 0.01°. (3) The backup's Universal Time fetch tool is removed instead of hardened; its fixture and device copy stay, frozen. This supersedes the hardening noted above. [Plan](../../plans/ZOD-TST-005-backup-comparison-suite.md).
- **Done 2026-12-01** (branch `task/ZOD-TST-005-backup-comparison-suite`). The mean node check is `packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart` (64 instants, largest 0.0022°). Limits: the backup is not validated after 2100-01-01T12:00Z; the ten-body comparison runs on a phone only (ZOD-TST-017); iOS and x86_64 are unverified.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
