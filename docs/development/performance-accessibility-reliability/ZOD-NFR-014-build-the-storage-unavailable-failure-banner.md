# ZOD-NFR-014 - Build the storage-unavailable failure banner

## Metadata

- **ID:** ZOD-NFR-014
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Wire the red "storage unavailable" banner ([ZOD-UI-012](../shared-ui-design-system/ZOD-UI-012-implement-the-banner-component-neutral-danger.md)) to the real failure path from [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md), so a blocked/full disk degrades gracefully with a visible message instead of silently losing writes.

## Implementation Details

- When any write to `shared_preferences`/drift fails, show the banner and keep the app otherwise fully functional (read-only against last-known state) rather than crashing or silently discarding the user's change.

## Design Reference

`design-reference/zodiann/MASTER.md` §10 "Feedback" (red banner for unavailable storage).

## Acceptance Criteria

- [x] NFR-R1 passes: simulating a storage failure shows the banner and the app continues functioning without saving.
- [x] No crash occurs on a simulated full/blocked disk.

## Dependencies

- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1
- [ZOD-UI-012](../shared-ui-design-system/ZOD-UI-012-implement-the-banner-component-neutral-danger.md) — Implement the banner component (neutral + danger)

## Specification References

- NFR-R1

## Notes

- 2026-11-22 (ZOD-FND-006): the real failure path is `StorageFailureReporter.failures` (a broadcast stream of `StorageException` with `kind` unavailable, full, corrupt or unsupportedVersion); every store reports a failure and then throws it. The read-only degraded mode against last-known state is this task's.
- **From ZOD-L10-002 (2026-11-23):** `main()` builds `PrefsSettingsStore` **without** a `StorageFailureReporter` and awaits the first storage read (the saved language) before `runApp`, so a failure at that moment is reported nowhere, and `failures` is a broadcast stream that does not exist before the app starts. This task decides whether the bootstrap keeps its failure and replays it to the banner once it subscribes.
- **Outcome (2026-12-17):** the banner is `StorageFailureBanner` in `apps/astro_mobile/lib/src/storage/`, shown by `AppShell` directly under the top bar on every screen. `bootstrapOverrides` listens to the `StorageFailureReporter` before the first storage read and never cancels, and the banner replays what it heard, so a startup failure (the ZOD-L10-002 note) is shown. `unavailable`, `full` and `unsupportedVersion` show it; `corrupt` does not (a corrupt value is read as unset and the next write repairs it). It stays for the session and cannot be dismissed, because nothing announces that storage has recovered. Plan: `docs/plans/ZOD-NFR-014-storage-unavailable-banner.md`.
- **Limitation (owner decision, 2026-12-17):** this task does **not** implement read-only behaviour against last-known state. No write path exists yet beyond the first-launch language save, which already survives a failure. The write-path contract for the later tasks (SET-*, DAT-*, saved squares) is in `docs/PROGRESS.md`, Architecture Conventions; the in-memory-first behaviour is built by those tasks.
- **Evidence:** NFR-R1 is proved on the host by `apps/astro_mobile/test/storage/` (a real `PrefsSettingsStore` over a platform that throws; the app starts, the banner shows, every route opens, no exception; a failure after startup shows the banner). `full` cannot come from the preferences path: it is proved by `bannerKindFor`, the shell tests and `shared_storage`'s `drift_square_store_test.dart`. On a physical phone, a side-by-side debug test app over a store that fails by simulation (`apps/astro_mobile/tool/storage_banner_preview.dart`) was checked for unavailable, full, unsupported version (both languages), corrupt (no banner), a mid-session failure, a banner that stays and cannot be dismissed, and a 2.0 text scale in portrait and landscape (all Pass; details in `docs/PROGRESS.md`, Verification): no real storage failure, no disk fill, no production data touched.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
