# ZOD-DAT-010 - Implement "Delete all data" with confirmation

## Metadata

- **ID:** ZOD-DAT-010
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** In Progress
- **Scope:** MVP

## Description

Implement the destructive action that clears every setting and saved square from the device, gated by the shared confirmation dialog.

## Implementation Details

- Confirmed action clears `shared_preferences` and the drift database entirely, then resets the app to first-launch defaults (language detection re-runs, per L-2).

## Design Reference

`design-reference/zodiann/screens/04-settings_delete-dialog_desktop_en_dark.png` (the exact dialog to use).

## Acceptance Criteria

- [ ] Confirmed deletion clears all settings and saved squares; the app behaves as a fresh install afterward.
- [x] Canceling the dialog leaves all data untouched.

## Dependencies

- [ZOD-SET-005](../settings-persistence/ZOD-SET-005-build-the-your-data-panel-export-import-backup-delete-all-data.md) — Build the "Your data" panel (export/import backup, delete all data)
- [ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md) — Implement the dialog component
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1

## Specification References

- DATA-10

## Notes

- **From ZOD-UI-013 (2026-11-23):** open it with `showZodiannDialog<T>(context, builder: ...)` returning a `ZodiannDialog(title:, message:, actions:)`; the caller localizes every string and builds the `ZodiannButton`s. Escape, a scrim tap and the back button complete the future with `null` and run no callback, so treat only an explicit value (the confirm button pops `true`) as consent. Put `autofocus: true` on Cancel for a destructive confirmation. There is **no re-entry guard**: disable the trigger while the future is pending, or a second tap stacks a second dialog.
- 2026-11-22 (ZOD-FND-006): the wipe primitives are `SettingsStore.clear()` and `SquareStore.deleteAll()`; the wipe itself is this task's. **From ZOD-SET-005:** the dialog, its trigger and the re-entry guard already exist (`YourDataPanel`), and cancelling leaving data untouched is already tested there (this task needs only an integration check). This task replaces the default of `deleteAllDataProvider` (`apps/astro_mobile/lib/src/settings/delete_all_data.dart`, a no-op today) with the wipe and the first-launch reset. The dialog text is count-free (no "7 saved squares") unless this task connects a count.

- **ZOD-DAT-010 (2026-12-21), what shipped and what is left (branch `task/ZOD-DAT-010-delete-all-data`; plan `docs/plans/ZOD-DAT-010-delete-all-data.md`):** the confirmed action now wipes. `deleteAllDataProvider` (`apps/astro_mobile/lib/src/settings/delete_all_data.dart`) clears `SettingsStore`, deletes the saved squares through the new `squareStoreProvider` (`null` until ZOD-DAT-002 binds it), and resets the language (re-detected, saved as on a first launch), theme, square defaults and the retained Square and Wheel states in place. Both operations are always attempted and **each in-memory state follows its own operation's result**: a succeeded settings clear resets the settings-derived state even if the squares delete failed; a failed one leaves it; every failure goes to the storage banner and nothing reports success. Verified on the host (unit tests, the dialog path with a real drift store on a temporary file, and mutation checks) and on a physical phone for the settings half (theme, square defaults, screen state, Cancel; a picked Square cell and the saved squares were not checked there). **Criterion 2 is ticked. Criterion 1 is left unticked and the task stays In Progress:** the saved-squares half is covered by tests only, because nothing opens the database until ZOD-DAT-002. **ZOD-DAT-002 closes it:** bind `squareStoreProvider` with the real store (see its note), run "Delete all data" in the app with a saved square, and then tick criterion 1 and set this task Done.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
