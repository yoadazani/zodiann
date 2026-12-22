# ZOD-DAT-008 - Implement backup export/import (single JSON file)

## Metadata

- **ID:** ZOD-DAT-008
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Completed (host and Android phone; the iOS share sheet and picker are checked in ZOD-IOS-003)
- **Scope:** MVP

## Description

Implement the manual, user-initiated backup/restore flow as a single versioned JSON file containing all settings and saved squares.

## Implementation Details

- Export: serialize `UserSettings` + all `SquareConfig`s (with their `HighlightRule`s) + a version field, share via the OS share sheet (reuses [ZOD-XLS-011](../excel-export/ZOD-XLS-011-implement-share-sheet-integration-temp-storage-system-share.md)'s share pattern).
- Import: parse the file, validate its version field, **replace** settings and **add** (not overwrite) saved squares from the file — per DATA-9's "manual transfer and backup only" framing, this is explicitly a proposal awaiting approval, not a locked requirement.
- Respect the 100-saved-squares cap ([ZOD-DAT-006](../settings-persistence/ZOD-DAT-006-implement-the-100-saved-squares-cap-and-live-counter.md)) during import; show a clear message if the import would exceed it.

- **From ZOD-SET-005:** the Export and Import rows already exist in `YourDataPanel` (`apps/astro_mobile/lib/src/settings/your_data_panel.dart`) as disabled buttons (`onPressed: null`); this task enables them by passing callbacks there.

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Export"/"Import" buttons in "Your data" panel.

## Acceptance Criteria

- [x] Export produces a single versioned JSON file, and import replaces settings and adds (not replaces) saved squares from the file.
- [x] The disabled Export and Import controls built by [ZOD-SET-005](ZOD-SET-005-build-the-your-data-panel-export-import-backup-delete-all-data.md) are enabled and connected to this flow, and verified in both languages.
- [x] Exported JSON round-trips through import on the same or a different device, reproducing identical settings and squares.
- [x] Import never silently exceeds the 100-square cap.
- [x] Importing a file with an incompatible/missing version field is rejected with a clear message, not a crash.

## Dependencies

- [ZOD-FND-012](../foundations-architecture/ZOD-FND-012-define-usersettings-squareconfig-highlightrule-crossing-dart-data.md) — Define `UserSettings`, `SquareConfig`, `HighlightRule`, `Crossing` Dart data classes
- [ZOD-DAT-006](../settings-persistence/ZOD-DAT-006-implement-the-100-saved-squares-cap-and-live-counter.md) — Implement the 100-saved-squares cap and live counter
- [ZOD-SET-005](../settings-persistence/ZOD-SET-005-build-the-your-data-panel-export-import-backup-delete-all-data.md) — Build the "Your data" panel (export/import backup, delete all data)

## Specification References

- DATA-3
- DATA-9

## Notes

- **From ZOD-DAT-006 (2026-12-22):** `SquareStore.save` refuses a new square at 100 with `SavedSquaresFullException` (not a `StorageException`); `SquareStore.count()` includes damaged rows. Pre-check with `count()` for a clear all-or-nothing message; the import's own message is this task's job, and it closes ZOD-DAT-006 criterion 2 (left open by the owner until then).
- **Done (2026-12-22):** format `{"format":"zodiann-backup","version":1,"exportedAt","settings","squares"}`; settings are the key-value snapshot of the settings store. Import adds squares all-or-nothing (a square keeps its id unless it clashes with a saved one, then it gets a fresh id), replaces the settings, and refuses at the 100-square cap with the counts in the message. Code: `apps/astro_mobile/lib/src/backup/`, `YourDataPanel`, `SquareStore.addAll`, `SettingsStore.readAll/replaceAll`. Plan: `docs/plans/ZOD-DAT-008-backup-export-import.md`.
- **Criterion 3 evidence:** the round trip into an empty app reproduces the settings and squares in host tests (`backup_file_test.dart`, `import_backup_test.dart`); on the phone an export and a re-import of the same file adds copies with fresh ids and keeps the originals. A second physical device was not used.
- **Owned settings keys:** `BackupFile` type-checks `theme`, `language`, `squareDefaultMode`, `squareDefaultSize` and `squareDefaultStepHours`; a task that adds a settings key must add it to that map (see ZOD-SET-002, ZOD-SET-006 and ZOD-SET-007).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
