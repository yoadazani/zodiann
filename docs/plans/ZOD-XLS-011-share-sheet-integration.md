# ZOD-XLS-011 Share-Sheet Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native). Steps use checkbox syntax.

**Goal:** Replace the placeholder `PendingExportDelivery` with a real `ExportDelivery`: write the built `.xlsx` to the app's temporary storage and hand it to the system share sheet; a dismissed sheet is a normal outcome, not an error (EX-7).

**Architecture:** `FileExportDelivery` implements the ZOD-XLS-010 seam (`ExportDelivery`). `save` writes the file into `<temp>/zodiann-export/<id>/` (D2, D10) and returns `saved` (the app's own scratch file; there is no save dialog, so `canceled` is never returned). `share` makes sure the file still exists, opens the share sheet through a gateway (`shareExportFileProvider`, the only place that talks to `share_plus` for exports) and maps the plugin's result to `shared` / `dismissed`. It lives outside `lib/src/export/` (the export UI folder is guarded against file and share imports). It is bound in `appOverrides`; the default placeholder stays for tests. Cleanup removes only export folders and Android `cache/share_plus` copies that are older than the grace period and not in use; "Delete all data" removes all of them once no share is in flight (D10).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned, called by path), Riverpod 3.5.0, `share_plus` 13.3.1 and `path_provider` 2.1.6 (both already dependencies).

**Spec:** EX-7 (`assets/zodiann-specification.md` line 213), EX-6, T-UI-5; task `docs/development/excel-export/ZOD-XLS-011-implement-share-sheet-integration-temp-storage-system-share.md`; seam `apps/astro_mobile/lib/src/export/export_delivery.dart`; pattern `apps/astro_mobile/lib/src/backup/` (ZOD-DAT-008).

## Global Constraints

- Export UI folder `lib/src/export/` stays free of `dart:io`, `share_plus`, `path_provider` (guard test); the new code goes in `lib/src/export_files/`.
- No new dependency. No new user-visible strings (the toasts exist from ZOD-XLS-010).
- Pinned SDK called by path (`$HOME/fvm/versions/3.50.0/bin`), never `fvm.bat`; low memory: run test packages one at a time.
- Public repo: no device ids in docs, commits or PR. Device app id `com.zodiann.app.devicetest` only, installed with `adb install -r`; never touch `com.zodiann.app`; no emulator; do not stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.
- Independent work: none. The tasks are sequential and share files (no subagents).

## Decisions

- **D1 Save semantics.** EX-7 says the file is written to temporary storage and opened in the share sheet; there is no separate save dialog. `save` therefore writes the temp file and returns `saved` (the toast's "Saved" means "the file is ready"). `canceled` stays in the seam and the toast, but has **no production path**: this delivery never returns it. The owner chose to keep it seam-only; Task 6 records this in the ZOD-XLS-010 task file and PROGRESS (the ZOD-XLS-010 Note that XLS-011 "makes it real" is corrected).
- **D2 Location.** `<temporary directory>/zodiann-export/<unique id>/<export file name>` (D10) (the name is `exportFileName`, so a target app shows the real name). Separate from `zodiann-backup` so the two features never delete each other's files. The export folder must never be placed under `share_plus` (the plugin refuses a file inside its cache and clears that folder before every share).
- **D3 Share outcome mapping.** `ShareResultStatus.success` -> `shared`; `dismissed` -> `dismissed`; `unavailable` (the platform cannot report the result) -> `dismissed`, so the Share action is armed again and the app never claims a share that may not have happened. None of these is an error (EX-7). A thrown plugin error propagates (the controller re-arms the action and reports it). The doc comment of `ExportShareOutcome.dismissed` says it can also mean "result unknown".
- **D4 Share after cleanup.** `share` checks the file exists and rewrites it from `ExportFile.bytes` if it is gone ("Delete all data", or a cleanup after the grace period, removed it while the toast was still on screen). The file is kept after a share (a target app can read it after the call returns, as for the backup); it is removed by a later export's `save` once older than the grace period and not in use, or by "Delete all data" (D10).
- **D5 Disk full.** A `FileSystemException` whose `osError.errorCode` is the out-of-space code (28 ENOSPC on Android and iOS, 112 ERROR_DISK_FULL on Windows) becomes `ExportDeliveryException(ExportFailure.storageFull)`; anything else passes through (the unexpected error, also reported). A partially written file is deleted. Directory creation is inside the same guarded step as the write; a null `osError` passes through unchanged.
- **D6 Cleanup.** New `deleteExportLeftovers(Directory, {required Duration olderThan, ExportShareTracker? tracker})` (D10 sets the age and the tracker rules): deletes the export folder and, in the sibling `share_plus` folder, only files named like an export (`gann-square-of-nine_*.xlsx`); never touches the backup copies. Best effort, never throws. Called by `save` before writing and by "Delete all data" next to `deleteBackupLeftovers`, in the same shape as `_removeExportLeftover` (`unawaited`, wrapped in `try`/`on Object`, so tests that do not override the directory and the wipe's timing are unaffected).
- **D7 Anchor.** The share-sheet anchor (iPad popover) reuses the window-centre helper. In `backup_gateways.dart`, `_windowCentre` is split into a pure `Rect? windowCentreOf(Size? logicalSize)` (`null` -> `null`, else `Rect.fromLTWH(w/2, h/2, 1, 1)`) and a public `shareSheetAnchor()` that reads the first view and calls it; both gateways use it (no behavior change for backups). The pure function is what the test covers (`PlatformDispatcher.instance` cannot be controlled in `flutter_test`).
- **D8 Wiring and status.** Bound in `appOverrides` (`exportDeliveryProvider.overrideWith(...)`), which removes the release blocker recorded by ZOD-XLS-010 D8. The "must not ship" comments on `PendingExportDelivery` and `exportDeliveryProvider` are reworded (it remains the default for tests). ZOD-XLS-010 criterion 1 stays open for the Excel check (D9).
- **D9 Third-party open.** ZOD-XLS-011 criterion 1 ("a third-party app") is ticked only when a third-party app is seen to open the shared file on the physical phone; delivery of the file to an app is recorded, but is not opening. ZOD-XLS-010 criterion 1 (T-UI-5, "opens in Excel") stays **open** until the Microsoft Excel check, recorded as ZOD-XLS-004 to 007 did; it does not block the merge.

- **D10 Cleanup never takes a file that is in use.**
  - (a) *Layout.* Each export lives in its own folder, `<temp>/zodiann-export/<id>/<export file name>`; `<id>` is the clock's microseconds since epoch (injectable), created non-recursively and retried with the next number if the folder exists (two saves in one microsecond or with a fixed test clock). The file keeps its real name. A new export never overwrites or deletes what an earlier share or receiving app still reads.
  - (b) *Tracker.* `ExportShareTracker` (provider; injectable clock) counts the shares in flight per folder (`begin(folderPath)` returns an idempotent `end`), exposes `isIdle`, `isActive(path)`, and records when each folder's last share ended (`lastEnded(path)`) and when any share last ended. `FileExportDelivery.share` calls `begin` before the sheet and `end` in a `finally`.
  - (c) *Age.* The age of an export folder is counted from the **later of** its id time and the end of the last share that used it; the age of a `share_plus` export copy from the later of its modification time and the end of the last share of any export. So a file is never deleted within the grace period (1 hour, injectable) of the moment a share ended, which is when the receiving app starts to read. `save`'s cleanup deletes only folders older than the grace period that are not active, and the `share_plus` copies older than the grace period only while no share is in flight. It never deletes the folder it is about to write.
  - (d) *The wipe.* "Delete all data" applies the protection of each export on its own and does not wait: `unawaited`, guarded, as D6, it protects an export whose share is in flight and one whose share ended less than the grace period ago (until that period has passed), and deletes everything else at once: an export never shared, one whose share ended the grace period ago or more, and anything else in the export folder. A `share_plus` copy stays only when its file name is that of a protected export; the other export copies go. A backup copy is never touched. Nothing schedules the deletion of a protected export once its period ends: it goes with the next export's cleanup or the next wipe. **Limitation (explicit):** the app cannot know when a receiving application has finished reading a shared file, so the grace period (1 hour) is a conservative protection window, not a guarantee; after it, and after the sheet closes, a receiving app may still lose the file, and `share_plus` clears its own Android cache folder at the next share (not preventable).
  - (e) *Residual limits, stated in code comments.* The tracker is released when the user picks a target, so protection of the receiving app comes only from the grace period. `share_plus` itself clears `cache/share_plus` when the next share starts and overwrites a same-named copy (`copyTo(..., true)`), so two shares of the same mode and size replace the copy a receiving app may still read; the app cannot prevent that.
  - (f) *Finding the folder.* `ExportDelivery.share` receives only the `ExportFile`, so `FileExportDelivery` keeps an `Expando<File>` from the `ExportFile` instance to the file `save` wrote (its parent is the folder). `share` uses it (rewriting the file from the bytes if it is gone); for an `ExportFile` that was never saved it creates a new folder as in (a). Two toasts therefore share their own export's bytes.
  - D2, D4 and D6 read with D10: the unique folder replaces the single path, and `save` no longer clears the whole folder.

## Review Focus

- A dismissed or `unavailable` share: no error toast, action re-armed (controller already does this on `dismissed`).
- Second export while the first toast is up: first Share still works (D4).
- Disk-full and other write failures: the right toast, no stray partial file.
- A cleanup (next export or wipe) never removes the folder of a share in flight or one younger than the grace period; the wipe also keeps, individually, an export whose share is in flight or ended within the grace period, and deletes every other export at once.
- Cleanup removes the `share_plus` copy of the export but not of a backup, and the reverse.
- The export UI guard still holds; nothing imports `share_plus` from `lib/src/export/`.

## File Structure

- Create `apps/astro_mobile/lib/src/export_files/export_directory.dart`: `exportDirectoryProvider`, `deleteExportLeftovers`, `ExportShareTracker`, `exportShareTrackerProvider`.
- Create `apps/astro_mobile/lib/src/export_files/export_gateways.dart`: `shareExportFileProvider`, `shareOutcomeOf`.
- Create `apps/astro_mobile/lib/src/export_files/file_export_delivery.dart`: `FileExportDelivery`, `fileExportDeliveryProvider`.
- Modify `apps/astro_mobile/lib/src/backup/backup_gateways.dart` (public `shareSheetAnchor`), `lib/src/settings/delete_all_data.dart`, `lib/src/di/app_overrides.dart`, `lib/src/export/export_delivery.dart` (comments only).
- Tests: `apps/astro_mobile/test/export_files/*`, `test/settings/delete_all_data_backup_file_test.dart` (existing file: add cases), `test/di/astronomy_swap_test.dart` (modified), `test/export_files/export_delivery_integration_test.dart` (new), `test/di/` (wiring), `test/architecture` guard at the repo root; `apps/astro_mobile/integration_test/export_share_test.dart`.

### Task 1: Export directory and cleanup

**Files:** create `export_directory.dart`; test `test/export_files/export_directory_test.dart`.

**Interfaces:** Produces `exportDirectoryProvider`, `Future<void> deleteExportLeftovers(Directory directory, {required Duration olderThan, ExportShareTracker? tracker, DateTime Function()? now})` (D6, D10) and `ExportShareTracker` with `exportShareTrackerProvider` (`begin`, `isIdle`, `isActive`, `lastEnded`; D10b).

- [ ] **Step 1: Failing tests** (real temp dirs; D10): `wipeExportFiles` deletes at once every export, the unshared ones and a stray file, keeps an export whose share is in flight and one whose share ended within the grace period (with its `share_plus` copy) in the same run, deletes the one whose grace period has passed, never touches a backup copy, and does not wait; with `olderThan` keeps a younger export folder and deletes an older one (file times set with `setLastModified`); a folder whose id is 2 hours old but whose share ended just now is kept (D10c); `ExportShareTracker` counts nested shares, exposes `isIdle`; deletes `share_plus/gann-square-of-nine_*.xlsx`; leaves `share_plus/zodiann-backup-*.json` and unrelated files; missing folders and a missing `share_plus` folder (export folder nested in a temp directory with no `share_plus` sibling) do not throw; an unreadable path does not throw.
- [ ] **Step 2:** from `apps/astro_mobile`: `$HOME/fvm/versions/3.50.0/bin/flutter test test/export_files/export_directory_test.dart`; expect FAIL: unresolved import of `export_directory.dart`.
- [ ] **Step 3:** implement, modelled on `backup_directory.dart` (`deleteBackupLeftovers`), plus `ExportShareTracker` and its provider in the same folder.
- [ ] **Step 4:** run, expect PASS; `dart format`, analyze; commit `feat(ZOD-XLS-011): export temp directory and cleanup`.

### Task 2: Share gateway and outcome mapping

**Files:** create `export_gateways.dart`; modify `backup_gateways.dart` (D7); tests `test/export_files/export_gateways_test.dart`, `test/backup/backup_gateways_test.dart` stays green.

**Interfaces:** Produces `ExportShareOutcome shareOutcomeOf(ShareResultStatus)` (D3) and `Provider<Future<ExportShareOutcome> Function(File file)> shareExportFileProvider` calling `SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: xlsxMime)], sharePositionOrigin: shareSheetAnchor()))`, with `xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'`.

- [ ] **Step 1: Failing tests:** `shareOutcomeOf` for all three statuses; the provider resolves without touching a platform channel; `windowCentreOf(null) == null` and `windowCentreOf(Size(400, 800)) == Rect.fromLTWH(200, 400, 1, 1)` (D7; no anchor test exists today).
- [ ] **Step 2:** `flutter test test/export_files/export_gateways_test.dart`; expect FAIL: `shareOutcomeOf` and `windowCentreOf` undefined. **Step 3:** implement; split and reuse the anchor helper (D7). **Step 4:** PASS, including the backup tests; commit `feat(ZOD-XLS-011): share gateway for the export file`.

### Task 3: FileExportDelivery

**Files:** create `file_export_delivery.dart`; test `test/export_files/file_export_delivery_test.dart`.

**Interfaces:** Consumes `exportDirectoryProvider`, `shareExportFileProvider`, `ExportFile`, `ExportDeliveryException`. Produces `final class FileExportDelivery implements ExportDelivery` (constructor: directory resolver, share function, tracker, clock, grace duration) and `fileExportDeliveryProvider`.

- [ ] **Step 1: Failing tests** (real temp dir, fake share): `save` writes exactly the bytes under the file name in a fresh unique folder and returns `saved`; a second `save` does not delete the first export's file (younger than the grace period) but removes one older than it; `save` never removes a folder registered by a share in flight, nor one whose share ended within the grace period; two saves with a fixed clock get different folders; two saves then `share` of the first file uses the first folder and its bytes; `share` of a never-saved `ExportFile` writes a new folder; the tracker is released when the gateway throws; `share` passes the written file to the gateway and returns its outcome (`shared`, `dismissed`); `share` rewrites a file that was deleted after `save` (D4); a gateway throw propagates, the file stays and the tracker is released; a `FileSystemException` with ENOSPC (and with the Windows code) becomes `ExportDeliveryException(storageFull)` and leaves no partial file, another error and a null `osError` pass through unchanged, and an ENOSPC while creating the directory maps the same way (D5); `save` never returns `canceled`.
- [ ] **Step 2:** `flutter test test/export_files/file_export_delivery_test.dart`; expect FAIL: unresolved import of `file_export_delivery.dart` (the disk-full cases fail for the missing mapping once it compiles). **Step 3:** implement (flush the write; the create-and-write step is injectable so the disk-full cases are testable without filling a disk). **Step 4:** PASS; commit `feat(ZOD-XLS-011): file-backed export delivery`.

### Task 4: Wire it, clean up on "Delete all data", fix the guard

**Files:** modify `app_overrides.dart`, `delete_all_data.dart`, `export_delivery.dart` (comments), `test/architecture/export_guards_test.dart`, `test/di/astronomy_swap_test.dart`; tests `test/di/app_overrides_test.dart` (create if missing), `test/settings/delete_all_data_backup_file_test.dart` (existing), a new `test/export_files/export_delivery_integration_test.dart`.

- [ ] **Step 1: Failing tests:** `appOverrides` makes `exportDeliveryProvider` resolve to a `FileExportDelivery` (and the default container still yields `PendingExportDelivery`); "Delete all data" removes the export folder and the `share_plus` export copy (an idle tracker deletes on the first turn; a pending share delays it until it completes; a share that begins during the wait delays it again; a share that never completes is cut off by the cap) and keeps the failure-tolerant behavior (a failing directory lookup does not fail the wipe); `astronomy_swap_test.dart:123-127` is updated to expect two overrides (wheel toast controller and export delivery) with its reason text fixed, and a check that `ProviderContainer.test(overrides: appOverrides)` still leaves `ephemerisPortProvider` unbound (`ephemeris_providers_test.dart:58` relies on it); a cache holding both a backup copy and an export copy: each cleanup removes only its own (the existing `zodiann-export.xlsx` case does not match `gann-square-of-nine_*` and stays valid); `ExportController` over a `FileExportDelivery` with a fake share returning `dismissed` re-arms the toast action with no error toast and no `FlutterError` reported, and with a throwing share re-arms and reports; the guard test asserts the new folder is the only app code outside backup that imports `share_plus` for exports, while `lib/src/export/` stays clean (update the comment header from "ZOD-XLS-011's delivery").
- [ ] **Step 2:** `flutter test test/di test/settings/delete_all_data_backup_file_test.dart test/export_files/export_delivery_integration_test.dart` from `apps/astro_mobile`, and `dart test test/architecture` from the repo root; expect FAIL: no override bound, export copy left behind, guard comment/assertion not yet updated. **Step 3:** implement (the new wipe call is `unawaited` and guarded, D6); reword the placeholder comments (D8). **Step 4:** PASS; commit `feat(ZOD-XLS-011): use the file delivery in the app`.

### Task 5: On-device check (physical phone only, operator-driven)

**Files:** create `integration_test/export_share_test.dart`, built like `export_status_test.dart` (application entry, read from logcat; debug build, which `run-as` needs).

The test cannot run `adb` or press Back, and the share future does not finish until the sheet closes, so the operator drives the phases and the test prints `XLS011 <phase>` markers.

- [ ] **Step 1:** the test uses the real delivery and `buildExportBytes`, runs an export, asserts the file exists in the temp folder, starts with `PK` and has the byte length of the bytes, prints `XLS011 saved`, taps Share, prints `XLS011 share sheet requested`, waits for the future, then asserts the toast's Share action is armed and no error toast showed and prints `XLS011 dismissed ok`.
- [ ] **Step 2:** build and install: `$HOME/fvm/versions/3.50.0/bin/flutter build apk --debug -PzodiannDeviceTest=true -t integration_test/export_share_test.dart`, `aapt dump badging` to confirm the dev-test id, `adb -d <device id> install -r`; start it. When logcat shows `share sheet requested`: `adb -d <device id> shell dumpsys window | grep -i chooser` (the sheet is up), then `adb -d <device id> shell input keyevent KEYCODE_BACK`; expect `dismissed ok`. Only `com.zodiann.app.devicetest` is touched.
- [ ] **Step 3:** run it again and this time choose a spreadsheet app in the sheet (`adb shell pm list packages`, read-only, shows what exists); confirm the file opens there with the three sheets (D9); then run the export again and confirm the first copy still exists in `cache/zodiann-export` and `cache/share_plus` (`run-as ... ls`; D10). Record model, Android version, API level, ABI (no serial); scan logcat for crash, ANR, overflow.
- [ ] **Step 4:** with the dev-test debug build, `adb shell run-as com.zodiann.app.devicetest ls cache/share_plus cache/zodiann-export`, run "Delete all data", and confirm both are empty of exports.

### Task 6: Documentation, verification, review, PR

- [ ] Task file (criteria ticked with evidence, status), `TASKS.md`, ZOD-XLS-010 task file (criterion 1 stays open for the Excel check, D9; its Note corrected: `canceled` has no production path, D1), `PROGRESS.md` (current task, plan path, D1-D10, release blocker removed, verification with commands, results and code head, pending Excel owner step, git state).
- [ ] Full verification, one package at a time: `dart format --set-exit-if-changed`, `fvm dart run melos run lint` (or the pinned SDK by path, as the earlier tasks did), `dart test test/architecture`, `flutter test` for `apps/astro_mobile` (and `shared_ui` only if touched); scan `git log -p origin/main..HEAD` for device ids (`grep -cF`, never `-i`).
- [ ] Record in the PROGRESS entry: the share is user-initiated and `share_plus` makes no network call (the network capture of PROGRESS line 524 needs no repeat); the iOS share path is not exercised (Windows and Android only) and ENOSPC on iOS is assumed to be 28.
- [ ] Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; push; `gh pr create` into `main` (no merge); record the PR link in a follow-up commit.

## Plan review

**Round 1 (comprehensive):** verdict "Needs user decision" (no Critical).

- I1 `astronomy_swap_test` expects one override: applied (Task 4, plus the unbound-ephemeris check).
- I2 anchor test not writable: applied (D7, pure `windowCentreOf`, Task 2).
- I3 Task 5 not executable: applied (operator-driven markers, commands, debug build).
- I4 no commands or failure reasons: applied (Tasks 1 to 4, Task 6 melos prefix).
- I5 no end-to-end wiring test: applied (Task 4 `export_delivery_integration_test`, nested-folder cleanup case).
- I6 delete-all-data shape and tests: applied (D6, Task 4).
- M1 to M5: applied (D2, D5, D3 comment, Task 6 notes for network and iOS).
- U1 `canceled` has no production path: settled as seam-only, recorded (D1).
- U2 closing ZOD-XLS-010 criterion 1: settled as open for the Excel check (D9).

**Round 2 (focused, commits 8abb8f38..367a3f49):** verdict Approve after corrections; no Critical or Important findings; all round-1 findings and both decisions (D1, D9) confirmed resolved. M1 (File Structure named the wrong delete-all-data test file): applied. No open items.

**Revision review of D10 (round 3, focused):** verdict Needs user decision; no Critical. I1 (age counted from the later of the id time and the share end): applied (D10c). I2 (how `share` finds the folder): applied (D10f). I3 (wipe race and unbounded wait): applied (D10d; the wipe no longer waits). I4 (stale wording, id collision, D1-D10, this record): applied. M1 (device check of D10): applied (Task 5 Step 3). M2 (tracker covers only the sheet; same-name overwrite): applied (D10e). The wipe versus a receiving app is settled in D10d: per-export protection, no wait.

**Code review (whole branch, one fresh reviewer):** no Critical findings. Important: the on-device test was untracked (added) and the Task 6 documents were not yet written (done). Minor findings applied: wipe doc comment, a share beginning while the folder is looked up, clock-skewed folder names, folder creation maps out-of-space and takes the next number, Android-only note on the `share_plus` sibling, test names and comment widths. Left as documented: a Share tap after "Delete all data" on a toast still on screen writes the file again (D4); Windows code 39 and Linux EDQUOT are not mapped (mobile targets).
