# ZOD-TST-017 - Wire all unit/accuracy/spiral tests as release-blocking in CI

## Metadata

- **ID:** ZOD-TST-017
- **Category:** [Testing & QA](../README.md#testing-qa) (`testing-qa/`)
- **Phase:** Phase 1, ongoing
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

Confirm Gate 1 ("core passes every accuracy test") is enforced mechanically, not just by policy — every test in [ZOD-TST-001](../testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md) through 013 must block merge/release, not just run and report.

## Implementation Details

- Extends [ZOD-FND-004](../foundations-architecture/ZOD-FND-004-set-up-the-ci-pipeline.md)'s general CI wiring with an explicit "Gate 1" required-checks group covering T-EPH-*, T-CRS-*, T-ASP-1, T-GAN-*, T-FMT-1, and the ACC-* suites.
- Document which checks constitute Gate 1 so a future contributor can see at a glance what "the core passes every accuracy test" means mechanically.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] A PR that breaks any Gate-1 test that CI runs cannot merge; the phone-only comparisons are on the release checklist and must pass on the release head. *(Reworded 2026-12-01, product-owner decision; original wording: "A PR that breaks any Gate-1 test cannot merge.")* *(T-EPH-1 / ACC-1, T-EPH-3 and ACC-2 run in `Full suite` over libraries built on the runner; `test/architecture/gate_1_guard_test.dart` pins the group and the pipeline; the `main` ruleset requires an up-to-date branch and the three checks from GitHub Actions. Proof at `05c50ab`: a passing PR was mergeable ([#83](https://github.com/yoadazani/zodiann/pull/83), `CLEAN`) and three broken ones were `BLOCKED` ([#84](https://github.com/yoadazani/zodiann/pull/84) to [#86](https://github.com/yoadazani/zodiann/pull/86)), `docs/ci.md` section 9. The release checklist is in that section and in a ZOD-REL-007 note. Final code `693e0a5`: [run 46695744008](https://github.com/yoadazani/zodiann/actions/runs/46695744008) passed, timed step 174.3 s.)*
- [x] The Gate-1 check group is documented (e.g., in the CI config or a short README) so its scope is unambiguous. *(`docs/ci.md` section 9: every file, where it runs, what it proves, and the phone-only checklist; the same list is `test/architecture/gate_1.dart`, and the guard fails if a listed file is not named in that section.)*

## Dependencies

- [ZOD-FND-004](../foundations-architecture/ZOD-FND-004-set-up-the-ci-pipeline.md) — Set up the CI pipeline
- [ZOD-TST-001](../testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md) through [ZOD-TST-013](../testing-qa/ZOD-TST-013-author-the-date-format-test-t-fmt-1.md)

## Specification References

- "Roadmap and development phases" Gate 1
- "Automated tests in the pipeline"

## Notes

- **From ZOD-TST-004 (2026-12-01):** the ACC-5 regression test is `apps/astro_mobile/test/accuracy/double_precession_test.dart`, run by `Full suite`; its guard `test/architecture/double_precession_guard_test.dart` runs in `Core` and `Full suite`. The test replays the reference data, so the real libraries' frame is checked only on a phone (`apps/astro_mobile/integration_test/swiss_ephemeris_accuracy_test.dart` and `astronomy_accuracy_test.dart`), which cannot block a pull request.
- **From ZOD-TST-008 (2026-11-30):** T-CRS-1 and T-CRS-3 are `packages/astro_core/test/accuracy/t_crs_1_crossing_precision_test.dart` and `t_crs_3_zero_boundary_test.dart`, run by `Core` on synthetic motion. T-CRS-1 on the shipped ephemeris runs only on a phone (`apps/astro_mobile/integration_test/crossing_solver_test.dart`), so it cannot block a pull request.
- **From ZOD-TST-007 (2026-11-29):** T-CRS-2 and ACC-4 run only on a phone (`apps/astro_mobile/integration_test/crossing_completeness_test.dart`, about 22 minutes on a Galaxy S22 Ultra), so they cannot block a pull request; the host tests in CI cover only the oracle's own rules and its isolation. This departs from the specification's "Automated tests in the pipeline" (all unit tests run on every change; owner decision, 2026-11-29). Criterion 1 here must settle how Gate 1 treats the test.
- **From ZOD-TST-003 (2026-11-30):** T-EPH-3's comparison with the published table runs only on a phone (`apps/astro_mobile/integration_test/retrograde_marking_test.dart`), so it cannot block a pull request; CI runs only the classifier tests and the judgement against a stand-in port. This departs from the specification's "Automated tests in the pipeline" (all unit tests run on every change; owner decision, 2026-11-30). Criterion 1 here must settle how Gate 1 treats the test.
- **From ZOD-TST-009 (2026-12-01):** T-ASP-1 is `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart`, run by `Core` on every pull request; it has no device part.
- **From ZOD-EPH-006 (2026-12-01):** the backup's device tests, ACC-2 among them, run only on a phone, in one build: `apps/astro_mobile/integration_test/backup_suite_test.dart`.
- **From ZOD-TST-005 (2026-12-01):** the host parts of ACC-2 are `apps/astro_mobile/test/backup_reference_test.dart` (the 610 judged rows, the 60-arcsecond bound and the 30 refused rows) and `packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart` (the backup's mean node), both run by `Full suite` and not by `Core`. The ten-body comparison runs only on a phone, in `apps/astro_mobile/integration_test/backup_suite_test.dart`.
- **From ZOD-TST-006 (2026-12-01):** the ten-body ACC-3 comparison is `packages/ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart`, run by `Full suite` and not by `Core`; it compiles the vendored Swiss source and needs `gcc` on the runner. The node part and the fixture checks, `packages/astro_core/test/accuracy/astrolog_reference_test.dart`, run in `Core`. The app's Android library is compared only on a phone (`apps/astro_mobile/integration_test/astrolog_cross_check_test.dart`), so that part cannot block a pull request.
- **CI observation (2026-12-01), cause not confirmed:** on `main` at `1a13997` ([run 46666780544](https://github.com/yoadazani/zodiann/actions/runs/46666780544)), attempt 1 of `Full suite` failed: `ephemeris_astronomy` crashed about 19 s after starting, before reporting any test, with `FileSystemException: File closed, path = '...\dart_native_assets_f94d41f\concatenated.dill'`, and the Flutter packages did not run. Attempt 2 (failed jobs only, same commit) passed (2,998 passed, 4 skipped; timed step 222.4 s of 240 s). `ephemeris_swiss`, which compiles C, was running at the same time. It matters here because these checks are release-blocking.

- **Product-owner decisions (2026-12-01):** (1) T-EPH-1 / ACC-1, T-EPH-3 and ACC-2 are also to run in CI over host-built libraries; T-CRS-1 on the real ephemeris, T-CRS-2 / ACC-4 against real output and the checks of the Android build, binding and lock stay phone runs on a release checklist, a departure from "Automated tests in the pipeline"; (2) Gate 1 is a documented group inside `Core` and `Full suite`, with no new check; (3) the `main` ruleset requires an up-to-date branch and pins the three required checks to the GitHub Actions app; (4) criterion 1 is reworded accordingly (above). Plan: [`../../plans/ZOD-TST-017-gate-1-release-blocking.md`](../../plans/ZOD-TST-017-gate-1-release-blocking.md).
- **Completion (2026-12-01):** Done at code head `693e0a5`. Gate 1 is enforced for the tests CI runs, once the pull request is merged. This is not a claim that the phone checklist ran on this head: it did not. Last recorded phone runs: `swiss_ephemeris_accuracy_test` and `swiss_mean_node_test`, ZOD-TST-001 at `6b7d3e5`; `backup_suite_test` (with `astronomy_accuracy_test`), ZOD-EPH-006 at `e5dff46`; `astrolog_cross_check_test`, ZOD-TST-006 at `a910a5e`; `retrograde_marking_test`, ZOD-EPH-005 + ZOD-TST-003 (2026-11-30); `crossing_solver_test`, ZOD-CRS-002 at `e1cfd88`; `crossing_completeness_test`, ZOD-TST-007 (2026-11-29).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Testing & QA" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
