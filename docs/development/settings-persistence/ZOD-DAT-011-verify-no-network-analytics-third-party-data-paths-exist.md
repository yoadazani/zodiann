# ZOD-DAT-011 - Verify no network/analytics/third-party data paths exist

## Metadata

- **ID:** ZOD-DAT-011
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Completed (host and Android phone; iOS is audited statically only)
- **Scope:** MVP

## Description

Audit the dependency tree and runtime behavior to confirm the app never sends data off-device, has no analytics/crash reporting, and that every third-party dependency was checked for this before being added.

## Implementation Details

- Review every package dependency (including transitive ones pulled in by Swiss Ephemeris/astronomy-engine FFI wrappers, drift, etc.) for any network call.
- Confirm no crash-reporting or analytics SDK is present anywhere in the dependency graph.
- Document the review as a standing checklist item for any future dependency addition.

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] A network-traffic capture during a full manual walkthrough of the app shows zero outbound requests.
- [x] No analytics/crash-reporting package appears in `pubspec.lock`.

## Dependencies

- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1
- [ZOD-FND-007](../foundations-architecture/ZOD-FND-007-bundle-offline-fonts-and-verify-no-network-dependency.md) — Bundle offline fonts and verify no network dependency

## Specification References

- DATA-5
- DATA-6
- DATA-7
- DATA-8
- NFR-R3

## Notes

- **From ZOD-DAT-008 (2026-12-22):** two packages were added to `apps/astro_mobile`: `share_plus` 13.3.1 and `file_picker` 13.6.3 (136 lines in the root `pubspec.lock`, no downgrades), each behind a thin gateway in `lib/src/backup/backup_gateways.dart`. Include both and their transitive packages in the network, analytics and permission audit; the backup flow itself makes no network call and the picker returns a local copy that the gateway clears afterwards.
- **Result (2026-12-23):** the review is `docs/privacy/dependency-audit.md` (97 runtime-closure packages, `share_plus` and `file_picker` included, the standing checklist, the findings) and the guard `test/architecture/dependency_audit_test.dart`. Criterion 1 was measured on an Android 13 phone with the side-by-side debug build: 0 bytes in either direction for the app's UID, with positive controls; the release APK declares no network permission. The `sqlite3` build-time download is recorded there and handed to ZOD-NFR-016. iOS runtime is not measured.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
