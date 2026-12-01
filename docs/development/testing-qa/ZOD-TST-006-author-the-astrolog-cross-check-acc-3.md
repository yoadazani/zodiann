# ZOD-TST-006 - Author the Astrolog cross-check (ACC-3)

## Metadata

- **ID:** ZOD-TST-006
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Compare the app's output against Astrolog under identical settings (geocentric, tropical, same node type), requiring any gap above one arcsecond to be explained.

## Implementation Details

- Produce an Astrolog-generated reference set under matched settings.
- Any discrepancy beyond 1 arcsecond must be investigated and documented (not silently accepted) before this test is considered passing.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] Comparison fixture exists and runs in CI. *(`packages/astro_core/test/fixtures/astrolog_reference.json`; `astro_core/test/accuracy/astrolog_reference_test.dart` checks it and the node in `Core`; `ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart` compares the app's adapter, over the vendored library compiled with `gcc`, in `Full suite`: passed on `windows-latest` in [run 46662103436](https://github.com/yoadazani/zodiann/actions/runs/46662103436) at `f875e4e`, where the library is compiled once and the `Full suite` timed step was 178.9 s of 240 s. The Android library itself is compared only on a phone: Galaxy A51, 2 of 2, at `a910a5e`.)*
- [x] Any gap beyond the 1-arcsecond threshold has a written explanation attached (comment or linked doc), not a loosened tolerance. *([Record](../../decisions/ZOD-TST-006-astrolog-cross-check.md), section 3: Astrolog's default time convention (39 rows, pinned by a test) and the lunar node (nutation plus the specification's formula, each part tested). At matched time all ten bodies are within 1 arcsecond with no exception.)*

## Dependencies

- [ZOD-EPH-002](../computation-engine/ZOD-EPH-002-implement-the-swiss-ephemeris-ephemerisport-adapter-data-file-mode.md) — Implement the Swiss Ephemeris `EphemerisPort` adapter (data-file mode)
- [ZOD-TST-001](../testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md) — Build the JPL Horizons reference dataset (T-EPH-1 / ACC-1)

## Specification References

- ACC-3

## Notes

- 2026-12-01 (owner decisions): Astrolog 8.00, the official command-line build, pinned by hash and never committed.
- 2026-12-01: two runs are compared: at the app's TT (ten bodies within 1 arcsecond), and with Astrolog's own delta T (every difference accounted for by the time convention).
- 2026-12-01: CI compares the app's adapter over the vendored Swiss source compiled with `gcc`; a phone test covers the Android library.
- 2026-12-01: the node gap is explained and tested, the app is unchanged, and the difference from astrology tools is noted in the record with no new task.
- ACC-3 as implemented checks the app's settings, adapter, node and request times. It is not an independent check of the astronomy (Astrolog uses the same library; ACC-1 is) nor of the time conversion.
- 2026-12-01 (ZOD-TST-017): `astrolog_cross_check_test.dart` in `packages/ephemeris_swiss/test/accuracy/`, named in the first criterion's evidence, is now `swiss_host_accuracy_test.dart`, which also holds T-EPH-1 and T-EPH-3.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
