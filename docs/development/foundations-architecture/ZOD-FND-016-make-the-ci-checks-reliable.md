# ZOD-FND-016 - Make the CI checks reliable

## Metadata

- **ID:** ZOD-FND-016
- **Category:** [Foundations & Architecture](../README.md#foundations-architecture) (`foundations-architecture/`)
- **Phase:** Phase 1, ongoing
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

The `main` ruleset blocks a merge unless `Core`, `Lint` and `Full suite` pass. Up to 2026-12-01, `Full suite` failed in seven attempts without a failing test, for two reasons: a race in the Dart test tooling (`FileSystemException: File closed … concatenated.dill`) and a failed download of the SQLite library during the build. A second tooling race, seen only on a development computer, can fail the same check. Remove these causes. Record: [`../../decisions/ZOD-FND-016-ci-reliability.md`](../../decisions/ZOD-FND-016-ci-reliability.md).

## Implementation Details

- Compile the Dart test runner once, as the first step of `melos run test`, before any package's tests start.
- Never run `dart test` in the two packages with build hooks (`ephemeris_swiss`, `ephemeris_astronomy`) at the same time.
- Keep the SQLite library that the `sqlite3` build hook downloads between CI runs, with GitHub's cache action pinned to a commit.
- Keep the Gate 1 guard (ZOD-TST-017) in step with the new test script.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] `melos run test` compiles the test runner once before any `dart test` runs, nothing replaces it while the tests run, and the two packages with build hooks never run at the same time.
- [ ] A CI run that restores the cache uses the cached SQLite library without downloading it; a cached file that fails the hash check is not used.
- [ ] A guard fails if the preparation step is removed or moved, if the two packages with build hooks would run together again, or if the cache step is removed or moved after the tests; the new action is pinned to a commit.
- [ ] The cause of each failure, the decisions and the remaining risks are recorded.

## Dependencies

- [ZOD-FND-004](ZOD-FND-004-set-up-the-ci-pipeline.md) — Set up the CI pipeline
- [ZOD-TST-017](../testing-qa/ZOD-TST-017-wire-all-unit-accuracy-spiral-tests-as-release-blocking-in-ci.md) — Wire all unit/accuracy/spiral tests as release-blocking in CI
- [ZOD-FND-006](ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure

## Specification References

- "Automated tests in the pipeline"
- NFR-R3 (pinned libraries)

## Notes

- **Product-owner decisions (2026-12-01):** (1) the SQLite library is cached in CI; the package's source and its hash check are unchanged; (2) the second race, on `.dart_tool/native_assets.yaml`, is removed by running the two packages with build hooks one after the other; (3) nothing is reported to the Dart project; (4) the 240 s `Full suite` budget stays and is not raised, and no test is weakened: a timed step over 230 s (a plan margin of 10 s) in any of this task's `Full suite` runs stops the work and brings the timings and alternatives back; (5) the SQLite hash check stays mandatory, cache hits included. Plan: [`../../plans/ZOD-FND-016-ci-reliability.md`](../../plans/ZOD-FND-016-ci-reliability.md).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Foundations & Architecture" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
