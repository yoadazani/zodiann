# ZOD-XLS-011 - Implement share-sheet integration (temp storage + system share)

## Metadata

- **ID:** ZOD-XLS-011
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done, closed by owner decision 2026-12-30 with a known limitation: implemented, verified on the host and on a physical Android phone; criterion 2 ticked. Criterion 1 not ticked: the share sheet lists the file and WPS Office was chosen from it without an error, but the delivered file was not seen open in it, and Google Sheets is not a share target
- **Scope:** MVP

## Description

Write the generated file to app temporary storage and hand it to the OS share sheet, treating a dismissed sheet as a normal (non-error) outcome.

## Implementation Details

- Use the platform share intent (save, Excel, mail, etc.) with the temp file.
- Closing the share sheet without choosing an action must **not** surface as an error state (EX-7's explicit carve-out).

## Design Reference

No direct design reference applies — this is OS-level integration; the triggering UI is [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md).

## Acceptance Criteria

- [ ] Exported file opens correctly in a third-party app chosen from the share sheet. **Open.** On the phone (Samsung Galaxy A51, Android 13, API 33, arm64-v8a) the share sheet lists the file by its name with a spreadsheet icon; Gmail's compose window took it as an attachment of that name (nothing was sent and no draft was left); Quick Share started with it; the Microsoft 365 hub recognised it as an Excel file and offered only to install Excel. No installed app rendered it, and uploading to a cloud account just to see it was not done. The delivered file itself is a valid package with Square, Cell list and Details visible and Helper hidden (`unzip`, workbook.xml). To close: open it in an app that renders spreadsheets (the Microsoft Excel check of ZOD-XLS-010 criterion 1 closes this too).
- [x] Dismissing the share sheet without choosing returns the UI to its idle (not error) state. (On the phone, code head `08256c0c`: `integration_test/export_share_test.dart` taps Share, the Android chooser opens, Back closes it, and the test reads "dismissed ok, Share armed again" with no error toast and no crash. Unit and controller tests cover `dismissed`, a platform that cannot report the result, and a throwing share.)

## Dependencies

- [ZOD-XLS-010](../excel-export/ZOD-XLS-010-build-the-export-status-ui-disabled-button-toast-states.md) — Build the export status UI (disabled button + toast states)

## Specification References

- EX-7

## Notes

- **From ZOD-DAT-008 (2026-12-22):** `share_plus` 13.3.1 is already a dependency, behind `shareBackupProvider` (`apps/astro_mobile/lib/src/backup/backup_gateways.dart`; `SharePlus.instance.share` with an `XFile`, MIME type, and a share-sheet anchor from the window centre). Reuse the pattern. On Android the plugin copies the shared file into `cache/share_plus`, so the temporary-storage cleanup must remove that copy too (`deleteBackupLeftovers` in `backup_directory.dart` does it for backups; delete-all-data calls it).

- **From ZOD-XLS-010 (2026-12-28):** the seam is `ExportDelivery` in `apps/astro_mobile/lib/src/export/export_delivery.dart` (provider `exportDeliveryProvider`, default `PendingExportDelivery`). `save(ExportFile)` writes the temp file and returns `saved`, or `canceled` when the user closes a save step; a failure it can name (no space left) throws `ExportDeliveryException(ExportFailure.storageFull)`, anything else it lets through (shown as the unexpected error). `share(ExportFile)` opens the share sheet and returns `shared`, or `dismissed` when the sheet is closed without a choice: `dismissed` is **not** an error and re-arms the toast's Share action (the toast stays until dismissed). Replace the default in the app's provider overrides. **`PendingExportDelivery` makes the "Saved" toast claim a file that does not exist and Share does nothing, so ZOD-XLS-010's work must not ship in a release before this task replaces it.** ZOD-XLS-010's criterion 1 (T-UI-5: the saved file opens in Excel with the three sheets) closes with this task's own verification. Delete the `cache/share_plus` copy with the temp file (see the ZOD-DAT-008 note above).
- **ZOD-XLS-011 (2026-12-28), plan `docs/plans/ZOD-XLS-011-share-sheet-integration.md`:** `FileExportDelivery` (`apps/astro_mobile/lib/src/export_files/`) writes each export to `<temp>/zodiann-export/<id>/<name>` and opens the share sheet through `share_plus`; it is bound in `appOverrides`, so the placeholder no longer ships. There is no save dialog, so the canceled toast state has **no production path** (the seam and the toast keep it). A dismissed sheet, or a platform that cannot report the result, is not an error and arms Share again. Cleanup keeps a folder a share is using and for an hour after its share ended; "Delete all data" does not wait: it keeps, export by export, one whose share is in flight or ended less than an hour ago until that hour has passed, and deletes every other export at once. The app cannot know when a receiving app has finished reading a file, so the hour is a conservative window, not a guarantee,  and `share_plus` clears its own Android cache folder at the next share; the iOS path is not exercised and out-of-space code 28 on iOS is assumed.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
