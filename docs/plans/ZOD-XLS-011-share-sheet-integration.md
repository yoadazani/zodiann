# ZOD-XLS-011 Share-Sheet Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native). Steps use checkbox syntax.

**Goal:** Replace the placeholder `PendingExportDelivery` with a real `ExportDelivery`: write the built `.xlsx` to the app's temporary storage and hand it to the system share sheet; a dismissed sheet is a normal outcome, not an error (EX-7).

**Architecture:** `FileExportDelivery` implements the ZOD-XLS-010 seam (`ExportDelivery`). `save` writes the file into `<temp>/zodiann-export/` and returns `saved` (the app's own scratch file; there is no save dialog, so `canceled` is never returned). `share` makes sure the file still exists, opens the share sheet through a gateway (`shareExportFileProvider`, the only place that talks to `share_plus` for exports) and maps the plugin's result to `shared` / `dismissed`. It lives outside `lib/src/export/` (the export UI folder is guarded against file and share imports). It is bound in `appOverrides`; the default placeholder stays for tests. Cleanup (the next export, "Delete all data") removes the export folder and the Android `cache/share_plus` copy.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned, called by path), Riverpod 3.5.0, `share_plus` 13.3.1 and `path_provider` 2.1.6 (both already dependencies).

**Spec:** EX-7 (`assets/zodiann-specification.md` line 213), EX-6, T-UI-5; task `docs/development/excel-export/ZOD-XLS-011-implement-share-sheet-integration-temp-storage-system-share.md`; seam `apps/astro_mobile/lib/src/export/export_delivery.dart`; pattern `apps/astro_mobile/lib/src/backup/` (ZOD-DAT-008).

## Global Constraints

- Export UI folder `lib/src/export/` stays free of `dart:io`, `share_plus`, `path_provider` (guard test); the new code goes in `lib/src/export_files/`.
- No new dependency. No new user-visible strings (the toasts exist from ZOD-XLS-010).
- Pinned SDK called by path (`$HOME/fvm/versions/3.50.0/bin`), never `fvm.bat`; low memory: run test packages one at a time.
- Public repo: no device ids in docs, commits or PR. Device app id `com.zodiann.app.devicetest` only, installed with `adb install -r`; never touch `com.zodiann.app`; no emulator; do not stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.
- Independent work: none. The tasks are sequential and share files (no subagents).

## Decisions

- **D1 Save semantics.** EX-7 says the file is written to temporary storage and opened in the share sheet; there is no separate save dialog. `save` therefore writes the temp file and returns `saved` (the toast's "Saved" means "the file is ready"); `canceled` stays in the seam for the toast state but this delivery never returns it.
- **D2 Location.** `<temporary directory>/zodiann-export/<export file name>` (the name is `exportFileName`, so a target app shows the real name). Separate from `zodiann-backup` so the two features never delete each other's files.
- **D3 Share outcome mapping.** `ShareResultStatus.success` -> `shared`; `dismissed` -> `dismissed`; `unavailable` (the platform cannot report the result) -> `dismissed`, so the Share action is armed again and the app never claims a share that may not have happened. None of these is an error (EX-7). A thrown plugin error propagates (the controller re-arms the action and reports it).
- **D4 Share after cleanup.** `share` checks the file exists and rewrites it from `ExportFile.bytes` if it is gone (a later export, or "Delete all data", removed it while the toast was still on screen). The file is kept after a share (a target app can read it after the call returns, as for the backup); it is removed by the next export's `save` or by "Delete all data".
- **D5 Disk full.** A `FileSystemException` whose `osError.errorCode` is the out-of-space code (28 ENOSPC on Android and iOS, 112 ERROR_DISK_FULL on Windows) becomes `ExportDeliveryException(ExportFailure.storageFull)`; anything else passes through (the unexpected error, also reported). A partially written file is deleted.
- **D6 Cleanup.** New `deleteExportLeftovers(Directory)`: deletes the export folder and, in the sibling `share_plus` folder, only files named like an export (`gann-square-of-nine_*.xlsx`); never touches the backup copies. Best effort, never throws. Called by `save` before writing and by "Delete all data" next to `deleteBackupLeftovers`.
- **D7 Anchor.** The share-sheet anchor (iPad popover) reuses the window-centre helper; `_windowCentre` in `backup_gateways.dart` becomes the public `shareSheetAnchor()` and both gateways use it (no behavior change for backups).
- **D8 Wiring and status.** Bound in `appOverrides` (`exportDeliveryProvider.overrideWith(...)`), which removes the release blocker recorded by ZOD-XLS-010 D8. The "must not ship" comments on `PendingExportDelivery` and `exportDeliveryProvider` are reworded (it remains the default for tests). ZOD-XLS-010 criterion 1 (T-UI-5) closes with this task's verification.
- **D9 Third-party open (acceptance criterion 1).** Opening the file in a third-party app is verified on the physical phone with whatever spreadsheet app it has; the Microsoft Excel check (T-UI-5, T-EX-5) remains an owner step if Excel is not on the phone, recorded as a pending owner item exactly as ZOD-XLS-004 to 007 did, and does not block the merge.

## Review Focus

- A dismissed or `unavailable` share: no error toast, action re-armed (controller already does this on `dismissed`).
- Second export while the first toast is up: first Share still works (D4).
- Disk-full and other write failures: the right toast, no stray partial file.
- Cleanup removes the `share_plus` copy of the export but not of a backup, and the reverse.
- The export UI guard still holds; nothing imports `share_plus` from `lib/src/export/`.

## File Structure

- Create `apps/astro_mobile/lib/src/export_files/export_directory.dart`: `exportDirectoryProvider`, `deleteExportLeftovers`.
- Create `apps/astro_mobile/lib/src/export_files/export_gateways.dart`: `shareExportFileProvider`, `shareOutcomeOf`.
- Create `apps/astro_mobile/lib/src/export_files/file_export_delivery.dart`: `FileExportDelivery`, `fileExportDeliveryProvider`.
- Modify `apps/astro_mobile/lib/src/backup/backup_gateways.dart` (public `shareSheetAnchor`), `lib/src/settings/delete_all_data.dart`, `lib/src/di/app_overrides.dart`, `lib/src/export/export_delivery.dart` (comments only).
- Tests: `apps/astro_mobile/test/export_files/*`, `test/settings/delete_all_data_test.dart` (existing file: add a case), `test/di/` (wiring), `test/architecture` guard at the repo root; `apps/astro_mobile/integration_test/export_share_test.dart`.

### Task 1: Export directory and cleanup

**Files:** create `export_directory.dart`; test `test/export_files/export_directory_test.dart`.

**Interfaces:** Produces `Provider<Future<Directory> Function()> exportDirectoryProvider` and `Future<void> deleteExportLeftovers(Directory directory)` (D6).

- [ ] **Step 1: Failing tests** (real temp dirs): deletes the folder and its files; deletes `share_plus/gann-square-of-nine_*.xlsx`; leaves `share_plus/zodiann-backup-*.json` and unrelated files; missing folders and a missing `share_plus` folder do not throw; an unreadable path does not throw.
- [ ] **Step 2:** run, expect FAIL (file missing).
- [ ] **Step 3:** implement, modelled on `backup_directory.dart` (`deleteBackupLeftovers`).
- [ ] **Step 4:** run, expect PASS; `dart format`, analyze; commit `feat(ZOD-XLS-011): export temp directory and cleanup`.

### Task 2: Share gateway and outcome mapping

**Files:** create `export_gateways.dart`; modify `backup_gateways.dart` (D7); tests `test/export_files/export_gateways_test.dart`, `test/backup/backup_gateways_test.dart` stays green.

**Interfaces:** Produces `ExportShareOutcome shareOutcomeOf(ShareResultStatus)` (D3) and `Provider<Future<ExportShareOutcome> Function(File file)> shareExportFileProvider` calling `SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: xlsxMime)], sharePositionOrigin: shareSheetAnchor()))`, with `xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'`.

- [ ] **Step 1: Failing tests:** `shareOutcomeOf` for all three statuses; the provider resolves without touching a platform channel; `shareSheetAnchor()` is `null` with no view and the window centre otherwise (move the anchor assertions that exist for backups, if any).
- [ ] **Step 2:** run, expect FAIL. **Step 3:** implement; rename and reuse the anchor helper. **Step 4:** PASS, including the backup tests; commit `feat(ZOD-XLS-011): share gateway for the export file`.

### Task 3: FileExportDelivery

**Files:** create `file_export_delivery.dart`; test `test/export_files/file_export_delivery_test.dart`.

**Interfaces:** Consumes `exportDirectoryProvider`, `shareExportFileProvider`, `ExportFile`, `ExportDeliveryException`. Produces `final class FileExportDelivery implements ExportDelivery` (constructor: directory resolver, share function) and `fileExportDeliveryProvider`.

- [ ] **Step 1: Failing tests** (real temp dir, fake share): `save` writes exactly the bytes under the file name and returns `saved`; `save` clears an earlier export's file first; `share` passes the written file to the gateway and returns its outcome (`shared`, `dismissed`); `share` rewrites a file that was deleted after `save` (D4); a gateway throw propagates and the file stays; a `FileSystemException` with ENOSPC (and with the Windows code) becomes `ExportDeliveryException(storageFull)` and leaves no partial file, another error passes through unchanged (D5); `save` never returns `canceled`.
- [ ] **Step 2:** run, expect FAIL. **Step 3:** implement (flush the write; the write step is injectable so the disk-full cases are testable without filling a disk). **Step 4:** PASS; commit `feat(ZOD-XLS-011): file-backed export delivery`.

### Task 4: Wire it, clean up on "Delete all data", fix the guard

**Files:** modify `app_overrides.dart`, `delete_all_data.dart`, `export_delivery.dart` (comments), `test/architecture/export_guards_test.dart`; tests `test/di/app_overrides_test.dart` (create if missing), the existing delete-all-data test.

- [ ] **Step 1: Failing tests:** `appOverrides` makes `exportDeliveryProvider` resolve to a `FileExportDelivery` (and the default container still yields `PendingExportDelivery`); "Delete all data" removes the export folder and the `share_plus` export copy and keeps the failure-tolerant behavior (a failing directory lookup does not fail the wipe); the guard test asserts the new folder is the only app code outside backup that imports `share_plus` for exports, while `lib/src/export/` stays clean (update the comment header from "ZOD-XLS-011's delivery").
- [ ] **Step 2:** run, expect FAIL. **Step 3:** implement; reword the placeholder comments (D8). **Step 4:** PASS; commit `feat(ZOD-XLS-011): use the file delivery in the app`.

### Task 5: On-device check (physical phone only)

**Files:** create `integration_test/export_share_test.dart` (the application-entry mechanism of `export_status_test.dart`, read from logcat).

- [ ] **Step 1:** with the real delivery and `buildExportBytes`, run an export, assert the file exists in the temp folder with the `.xlsx` size and starts with `PK`, tap Share, assert the share sheet is up (`adb shell dumpsys window`), press Back, and assert the toast's Share action is armed again with no error toast.
- [ ] **Step 2:** `adb shell pm list packages` (read-only) to see which spreadsheet apps exist; share to one and confirm it opens the file with three sheets (D9); record model, Android version, API level, ABI (no serial). `adb install -r` the dev-test app only; scan logcat for crash, ANR, overflow.
- [ ] **Step 3:** confirm the `cache/share_plus` copy is gone after "Delete all data" (`adb shell run-as` on the dev-test app).

### Task 6: Documentation, verification, review, PR

- [ ] Task file (criteria ticked with evidence, status), `TASKS.md`, ZOD-XLS-010 task file (criterion 1 closed, status), `PROGRESS.md` (current task, plan path, D1-D9, release blocker removed, verification with commands, results and code head, pending Excel owner step, git state).
- [ ] Full verification, one package at a time: `dart format --set-exit-if-changed`, `melos run lint`, `dart test test/architecture`, `flutter test` for `apps/astro_mobile` (and `shared_ui` only if touched); scan `git log -p origin/main..HEAD` for device ids (`grep -cF`, never `-i`).
- [ ] Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; push; `gh pr create` into `main` (no merge); record the PR link in a follow-up commit.
