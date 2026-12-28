# ZOD-XLS-011 - Implement share-sheet integration (temp storage + system share)

## Metadata

- **ID:** ZOD-XLS-011
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Write the generated file to app temporary storage and hand it to the OS share sheet, treating a dismissed sheet as a normal (non-error) outcome.

## Implementation Details

- Use the platform share intent (save, Excel, mail, etc.) with the temp file.
- Closing the share sheet without choosing an action must **not** surface as an error state (EX-7's explicit carve-out).

## Design Reference

No direct design reference applies — this is OS-level integration; the triggering UI is [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md).

## Acceptance Criteria

- [ ] Exported file opens correctly in a third-party app chosen from the share sheet.
- [ ] Dismissing the share sheet without choosing returns the UI to its idle (not error) state.

## Dependencies

- [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md) — Build the export status UI (disabled button + toast states)

## Specification References

- EX-7

## Notes

- **From ZOD-DAT-008 (2026-12-22):** `share_plus` 13.3.1 is already a dependency, behind `shareBackupProvider` (`apps/astro_mobile/lib/src/backup/backup_gateways.dart`; `SharePlus.instance.share` with an `XFile`, MIME type, and a share-sheet anchor from the window centre). Reuse the pattern. On Android the plugin copies the shared file into `cache/share_plus`, so the temporary-storage cleanup must remove that copy too (`deleteBackupLeftovers` in `backup_directory.dart` does it for backups; delete-all-data calls it).

- **From ZOD-XLS-010 (2026-12-28):** the seam is `ExportDelivery` in `apps/astro_mobile/lib/src/export/export_delivery.dart` (provider `exportDeliveryProvider`, default `PendingExportDelivery`). `save(ExportFile)` writes the temp file and returns `saved`, or `canceled` when the user closes a save step; a failure it can name (no space left) throws `ExportDeliveryException(ExportFailure.storageFull)`, anything else it lets through (shown as the unexpected error). `share(ExportFile)` opens the share sheet and returns `shared`, or `dismissed` when the sheet is closed without a choice: `dismissed` is **not** an error and re-arms the toast's Share action (the toast stays until dismissed). Replace the default in the app's provider overrides. **`PendingExportDelivery` makes the "Saved" toast claim a file that does not exist and Share does nothing, so ZOD-XLS-010's work must not ship in a release before this task replaces it.** ZOD-XLS-010's criterion 1 (T-UI-5: the saved file opens in Excel with the three sheets) closes with this task's own verification. Delete the `cache/share_plus` copy with the temp file (see the ZOD-DAT-008 note above).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
