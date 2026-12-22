# ZOD-DAT-008 Backup Export / Import (single JSON file) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** The Your data panel's Export and Import buttons work. Export writes one versioned JSON file (settings snapshot + every saved square) and opens the OS share sheet. Import reads such a file, replaces the settings, and adds the file's squares without ever exceeding 100.

**Architecture:** A pure backup codec (`BackupFile`, versioned, strict validation) in the app layer. `shared_storage` gains two small additions the flow needs: `SettingsStore.readAll()/replaceAll()` and the atomic `SquareStore.addAll()` (one transaction, cap-checked). Two thin gateways (share, pick-a-file) wrap `share_plus` and `file_picker` so tests never touch a platform channel. The export and import flows are Riverpod providers modelled on `deleteAllDataProvider` (hold the settings write queue, apply the result to the in-memory theme, language and square-defaults state, report storage failures to the banner).

**Tech Stack:** Dart, Flutter, Riverpod 3, drift (transaction), `shared_preferences` (async), new: `share_plus`, `file_picker`; existing `path_provider`.

**Task:** `docs/development/settings-persistence/ZOD-DAT-008-implement-backup-export-import-single-json-file.md`. **Spec:** DATA-3, DATA-9 (DATA-9 is a proposal awaiting approval; the owner approved building it by selecting this task). **Design:** `design-reference/zodiann/screens/04-settings_desktop_en_dark.png` (the Export / Import buttons already exist, disabled, from ZOD-SET-005; no visual change).

## Scope

In: the backup format and codec; `SettingsStore.readAll/replaceAll`; `SquareStore.addAll`; share and file-pick gateways and the two dependencies; export flow; import flow (validate, confirm, apply, refresh live state); enabling the two buttons; result and error messages in English and Hebrew; tests; ticking ZOD-DAT-006 criterion 2 (cap message on import); records.

Out: `UserSettings` (ZOD-SET-007: the backup holds a key-value snapshot so it needs no change when SET-002/006 add settings); the Excel export and its share pattern (ZOD-XLS-011 reuses the share gateway added here); cloud sync (DATA-9 forbids it); automatic or scheduled backups; encrypting the file.

## Decisions

Owner decisions (2026-12-22, this session):

- **O1. Settings are a key-value snapshot.** Every key in the settings store is exported as a typed name/value pair; `SettingsStore` gains `readAll`.
- **O2. Add `share_plus` and `file_picker` in this task.** ZOD-XLS-011 later reuses the share gateway.
- **O3. Import adds squares, all-or-nothing, and never overwrites.** If saved + file squares would pass 100, nothing is imported and the user sees a clear message.

Proposed (the owner can change these at approval):

- **D1. Ids are kept unless they collide.** O3 said "fresh ids"; keeping the file's id when it is free makes the round-trip acceptance criterion ("identical settings and squares on a different device") literally true, while a collision with a saved square (or a repeat inside the file) gets a fresh id from `squareIdGeneratorProvider`, so nothing is overwritten. Highlight-rule ids are inside the square and never change. `createdAt`/`updatedAt` are kept.
- **D2. Import asks for confirmation, after the file is validated.** Replacing settings is destructive, so a dialog states "Add N squares and replace your settings?" before anything is written. A rejected file never reaches the dialog; it gets the error message instead. New copy (below) needs the owner's approval of the exact English and Hebrew text.
- **D3. Squares first, then settings.** `addAll` is atomic; the settings replace is not (`shared_preferences` has no transaction). `replaceAll` therefore never calls `clear()`: it validates every value, reads the previous snapshot, writes the new values, removes only the old keys absent from the new map, and on a storage failure makes a best-effort restore of the previous snapshot before throwing. If the replace still fails after the squares were added, the user is told the squares were added but the settings could not be replaced (honest partial result), the failure goes to the storage banner, and the in-memory theme, language and defaults are re-read from the disk with the existing loaders (never assumed unchanged).
- **D4. Format.** `{"format":"zodiann-backup","version":1,"exportedAt":"<UTC ISO-8601>","settings":{<key>:<bool|int|double|String|[String]>...},"squares":[<SquareConfig.toJson>...]}`. Import rejects: not JSON, not an object, wrong or missing `format`, missing or non-integer `version`, `version` greater than the supported one (message: made by a newer app) or less than 1, a malformed setting value, a malformed square (the whole file is refused; no partial import). `exportedAt` is informational and optional on import.
- **D5. Size limit.** A file over 5 MiB (`maxBytes`, a byte count: the picker gateway checks `File.length()` first and never reads a larger file; `decode` checks the UTF-8 byte length) is refused (`tooLarge`). The file is read as UTF-8 (a leading BOM is accepted; invalid UTF-8 is `notJson`). More than 100 squares in the file is refused for the cap reason, even into an empty store.
- **D6. Unknown keys pass, owned keys are type-checked.** An unknown key is kept (a newer app's key is harmless: the loaders ignore it). A key with an empty name or an unsupported value type refuses the file. The keys this app owns (`theme`, `language`: String; the three square-default keys: their declared types) must have their declared type, otherwise the file is refused as `invalid`: a wrong-typed value would otherwise make `PrefsSettingsStore.read` report a `corrupt` failure to the storage banner on the next read.
- **D7. Export file.** Written as `zodiann-backup-YYYY-MM-DD.json` (UTC date, no locale) in a dedicated `zodiann-backup` subdirectory of the temp directory and handed to the share sheet. It is **not** deleted right after the share call (a target app such as Drive or Gmail can read the content URI after the share future completes, and deleting early can send an empty attachment); it is deleted immediately only if the gateway throws, and any leftover from earlier exports is removed at the start of the next export. Nothing is written anywhere else.
- **D8. In-memory state follows the disk.** After a successful settings replace the theme, the language and the square defaults are re-read from the store and applied (no restart), exactly as `deleteAllDataProvider` resets them; the Square and Wheel screens' retained state is invalidated so their next visit starts from the new defaults. The write queue is held for the whole import (like the wipe), and the hold is released in a `finally` with `discard: true` only after a successful replace; in every other outcome (`failed`, `full`, `squaresAddedSettingsFailed`) it is released with `discard: false`, so a setting the user changed meanwhile still lands. If `hold()` itself threw, `release` is not called.
- **D9. One data operation at a time.** The panel keeps one shared busy flag covering export, import (pick, dialog and apply) and delete; while it is set all three buttons are disabled. At the provider level the import and the wipe are also mutually exclusive: both take `queue.hold()`, which throws `StateError('already held')`, so the import maps that to `ImportResult.failed` without writing anything (and a second import call joins the running one). Export waits for `queue.idle()` (which ignores held writes); only the panel flag guards export against a running import, which is acceptable because the export button is the only caller.
- **D12. The wipe also removes the export leftover.** Since the export file stays in the temp subdirectory until the next export (D7), `deleteAllDataProvider` also deletes the `zodiann-backup` temp directory, best-effort, never failing the wipe (same overridable temp-directory provider as Task 4; a test in `delete_all_data_test.dart`). This touches a delivered task (ZOD-DAT-010) by one small addition; proposed for owner approval, otherwise it is recorded as a risk.
- **D10. Cap race.** `pick` pre-checks the count, but the confirmation dialog can stay open while another square is saved. `apply` therefore re-resolves id collisions and relies on `addAll`'s own atomic cap check; if it throws `SavedSquaresFullException` the result is `ImportResult.full` (the cap message, nothing imported, settings untouched).
- **D11. Damaged rows.** `list()` skips an unreadable row but its id is still stored. `addAll` queries existing ids over all rows inside its transaction and throws a typed `DuplicateSquareIdException(ids)` for a clash; the import then assigns fresh ids to exactly those squares (rebuilding the `SquareConfig` from all fields, highlight rules unchanged) and retries once. The retry runs once: if it throws `SavedSquaresFullException` the result is `full`; if it throws `DuplicateSquareIdException` again or a `StorageException` the result is `failed` and nothing is written. Inside `addAll`'s transaction the cap check runs first, then the id check. `DriftSquareStore._guard` rethrows `DuplicateSquareIdException` unchanged (not classified, not reported), and `addAll` uses an explicit existence query over all rows and a plain insert (never `insertOnConflictUpdate`), returning its refusal from the transaction and throwing it outside, as `save` does. Export lists readable squares only; when `count()` is larger than the list the export still succeeds and the result is `sharedWithSkipped(n)` so the user is told n unreadable squares were not included.

## Global Constraints

- No literal text, colour or size in widgets; strings go in the shared_ui ARB files (English and Hebrew), tokens for everything visual.
- `shared_storage` stays free of Flutter UI and of the app; feature code depends on the `SquareStore` / `SettingsStore` interfaces only.
- Nothing leaves the device except through the share sheet the user opens (DATA-5, no network). The new packages must not add network or analytics code paths (ZOD-DAT-011 verifies).
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, from the package directory; the FVM launcher swallows exit codes, so read the output), run only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, and never lose the owner's data (see Task 7).
- Public repo: no device ids in any committed file.

## Review Focus

- A file that is valid JSON but not a backup (a `[]`, `"text"`, `{}`, an Excel export renamed): a clear "not a Zodiann backup" message, no crash, nothing changed.
- A file from a newer app (`version` 2) or with no version: refused with its own message, nothing changed.
- An import that would pass 100 (saved 99 + file 2; file 101 into empty): refused whole, message says how many fit, store unchanged, settings unchanged.
- The same file imported twice: squares are added twice as copies (ids differ, count rises), never overwritten, and the second import is refused if it would pass 100.
- A cancelled file picker or share sheet: nothing happens, no error shown, buttons re-enabled.
- A square with Hebrew text, an anchor with a non-UTC offset, and a highlight rule round-trip identically.
- Settings replace fails midway (storage error): the user is told, the banner shows it, and the in-memory state is not changed to values that are not on disk.

## File Structure

- Modify `packages/shared_storage/lib/src/settings_store.dart`, `prefs_settings_store.dart`: `readAll`, `replaceAll`.
- Modify `packages/shared_storage/lib/src/square_store.dart`, `drift_square_store.dart`: `addAll`.
- Create `apps/astro_mobile/lib/src/backup/backup_file.dart`: `BackupFile`, `BackupFormatException`, codec.
- Create `apps/astro_mobile/lib/src/backup/backup_gateways.dart`: `shareBackupProvider`, `pickBackupProvider`.
- Create `apps/astro_mobile/lib/src/backup/export_backup.dart`, `import_backup.dart`: the two flows.
- Modify `apps/astro_mobile/lib/src/settings/your_data_panel.dart`: enable the buttons, dialogs. Modify the three notifiers (`ThemeModeController`, `SquareDefaultsController`, `AppLocaleController`) with a non-writing `replaceWith`.
- Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ regenerated localizations), `apps/astro_mobile/pubspec.yaml`.
- Tests mirror each file under `packages/shared_storage/test`, `apps/astro_mobile/test/backup`, `apps/astro_mobile/test/settings`.

## Tasks

### Task 1: Storage additions

**Interfaces:**
- Produces: `Future<Map<String, Object>> SettingsStore.readAll()` (every stored key; values are `bool|int|double|String|List<String>`); `Future<void> SettingsStore.replaceAll(Map<String, Object> values)` (per D3: no `clear()`; throws `ArgumentError` before touching anything if a value type is unsupported or a key is empty; best-effort restore of the previous snapshot on a storage failure); `Future<void> SquareStore.addAll(List<SquareConfig> configs)` (one transaction; throws `SavedSquaresFullException` and changes nothing if stored + `configs.length` would pass `maxSavedSquares`; throws `DuplicateSquareIdException(Set<String> ids)` (exported from `shared_storage`, not a `StorageException`) and changes nothing if any id already exists in any stored row, readable or not, or repeats in the list).

- [ ] **Step 1: Failing tests** (`packages/shared_storage/test`): `readAll` returns what was written (all five types) and `{}` when empty; `replaceAll` removes keys not in the map and keeps types; `replaceAll` with an unsupported value leaves the old values; `replaceAll` with an injected failure on the Nth write restores the old snapshot; `addAll` of 3 into 97 stored throws `SavedSquaresFullException` and the count stays 97; `addAll` of 2 into 97 stores both (count 99); `addAll` with an id that already exists (including a stored row that cannot be decoded), or twice in the list, throws `DuplicateSquareIdException` naming the ids and stores none; a duplicate id reports nothing to the reporter (call count 0) while a storage failure reports once; with both a full cap and a clash the full exception wins; the `replaceAll` restore test injects a failing `SharedPreferences` on the Nth `set`, plus a case where the restore also fails and throws a `StorageException`; a failing insert inside the transaction (a SQLite trigger on the test database that raises `RAISE(ABORT)` on the Nth insert) stores none and throws `StorageException` reported once.
- [ ] **Step 2:** Run the new tests; expect FAIL (methods missing).
- [ ] **Step 3:** Implement. `PrefsSettingsStore.readAll` uses `getAll()`; map errors through `classifyStorageError` like the other methods. `DriftSquareStore.addAll` mirrors `save` (D5 of ZOD-DAT-006: decide inside the transaction, throw outside it). Update every fake `SettingsStore` / `SquareStore` implementer in the repo's tests (grep `implements SettingsStore`, `implements SquareStore`).
- [ ] **Step 4:** Run the whole `shared_storage` package tests; expect all PASS. Run `dart analyze` for the package.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): atomic addAll and settings readAll/replaceAll`.

### Task 2: The backup codec

**Interfaces:**
- Produces: `final class BackupFile { const BackupFile({required this.exportedAt, required this.settings, required this.squares}); final DateTime exportedAt; final Map<String, Object> settings; final List<SquareConfig> squares; String encode(); static BackupFile decode(String text); static const int currentVersion = 1; static const int maxBytes = 5 * 1024 * 1024; }` and `enum BackupProblem { notJson, notABackup, noVersion, newerVersion, invalid, tooLarge, tooManySquares }`, `final class BackupFormatException implements Exception { BackupProblem problem; String detail; }`. `decode` checks the UTF-8 byte length against `maxBytes` first. `encode` throws `ArgumentError` for a NaN or infinite double setting. Owned-key type checks per D6 live in `decode`.

- [ ] **Step 1: Failing tests** (`apps/astro_mobile/test/backup/backup_file_test.dart`): round-trip of a backup with every setting type (a double `1.0` stays a double), a Hebrew-named square with a +02:00 anchor and one highlight rule, and an empty backup, compared with `==`; one test per `BackupProblem` with its input: `'nope'` → `notJson`; `'[]'` and `{"format":"other","version":1}` and a missing `format` → `notABackup`; a missing version, `"version":"1"` and `"version":1.5` → `noVersion`; `"version":2` → `newerVersion`; `"version":0` → `invalid`; a square missing `size`, `settings` or `squares` of the wrong JSON type, an empty-string key, a setting whose value is `null` or a list of ints, and `"theme": 5` → `invalid`; 101 squares → `tooManySquares`; over `maxBytes` → `tooLarge`; a leading U+FEFF is stripped by `decode(String)` itself and accepted (tested at that level and through the gateway); `exportedAt` absent is accepted; encoding is stable (the same object encodes to the same text).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement with `dart:convert` and `SquareConfig.fromJson` (its `FormatException` becomes `invalid`). Settings values are checked against the five `SettingsStore` types; a JSON number that is whole and was written as `1.0` stays a `double`.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): versioned backup file codec`.

### Task 3: Dependencies and gateways

**Interfaces:**
- Produces: `final shareBackupProvider = Provider<Future<void> Function(File file)>` (opens the share sheet for the file; completes when the sheet is dismissed) and `final pickBackupProvider = Provider<Future<String?> Function()>` (opens the picker for one file with `FileType.any`, since `FileType.custom` with `json` often greys out `.json` files on Android; content is validated, not the extension. Returns the file's text, `null` when cancelled. It takes the path, checks `File.length()` against `BackupFile.maxBytes` before reading and throws `BackupFormatException(tooLarge)` without reading an oversized file; otherwise it reads UTF-8 and throws `BackupFormatException(notJson)` on a decoding failure). The share gateway passes a `sharePositionOrigin` derived from the app's window (required on iPad; iOS is not verifiable on this machine).

- [ ] **Step 1:** Add `share_plus` and `file_picker` to `apps/astro_mobile/pubspec.yaml` only, at the latest versions that resolve in the workspace (Flutter and Dart are pinned and `test_api` is held back by the root workspace: if the latest does not resolve, take the newest that does and record why); run `pub get` and check the output for downgrades of existing packages. Read each package's Android and iOS setup notes and apply what they need to `AndroidManifest.xml` / `Info.plist`. Record the versions chosen.
- [ ] **Step 2: Failing tests** that a `ProviderContainer` with no overrides resolves both providers without touching a platform channel (they are closures); that the picker returns `null` when the plugin returns no file (use the plugin's mock platform implementation); that an oversized file is never read; that invalid UTF-8 gives `notJson`; that after reading, the picker's cache copy of the file is deleted (`FilePicker.clearTemporaryFiles` or a direct delete; tested with a temp file).
- [ ] **Step 3:** Implement the two providers in `backup_gateways.dart`. All app code reaches the plugins only through them.
- [ ] **Step 4:** Run the test and `flutter analyze` in `apps/astro_mobile`; expect PASS.
- [ ] **Step 5:** Commit `build(ZOD-DAT-008): add share_plus and file_picker behind two gateways`.

### Task 4: Export flow

**Interfaces:**
- Consumes: `settingsStoreProvider`, `squareStoreProvider`, `settingsWriteQueueProvider`, `shareBackupProvider`, `storageFailureReporterProvider`, `BackupFile`.
- Produces: `final exportBackupProvider = Provider<Future<ExportResult> Function()>` with `sealed class ExportResult` = `shared`, `sharedWithSkipped(int skipped)`, `failed`. It waits for `queue.idle()`, removes leftovers in the `zodiann-backup` temp subdirectory, reads settings and squares (skipped = `count()` − list length when positive), builds the `BackupFile`, writes `zodiann-backup-YYYY-MM-DD.json` there, and calls the share gateway; it deletes the file at once only if the gateway throws (D7). A `StorageException` goes to the reporter and returns `failed`; any other error is rethrown for the panel to report.

- [ ] **Step 1: Failing tests** (`test/backup/export_backup_test.dart`, in-memory fakes): the shared file's content decodes to the store's settings and squares, in list order; the file name has the UTC date; the file still exists after a successful share, is deleted when the gateway throws, and a stale file from an earlier export is removed at the next export; with one unreadable row the result is `sharedWithSkipped(1)`; a settings write queued before the export is in the file; an unreadable squares store returns `failed` and reports once; with no stores bound the export still yields an empty valid backup.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement. The temp directory comes from `path_provider` through a provider overridden in tests.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): export backup flow`.

### Task 5: Import flow

**Interfaces:**
- Consumes: the above plus `pickBackupProvider`, `squareIdGeneratorProvider`, the three notifiers.
- Produces: `final importBackupProvider = Provider<ImportSession Function()>`; `ImportSession.pick() → Future<ImportPreview?>` (`null` if cancelled; throws `BackupFormatException`; computes `ImportPreview{ int squaresToAdd, int stored, int settingCount }` and throws `BackupTooManySquaresException{ int stored, int inFile }` when `stored + inFile > maxSavedSquares`, using `SquareStore.count()` so damaged rows count); `ImportSession.apply() → Future<ImportResult>` with `enum ImportResult { done, squaresAddedSettingsFailed, full, failed }` (D10, D11, D9). `ThemeModeController` and `SquareDefaultsController` gain `replaceWith(value)`: sets state, writes nothing (`AppLocaleController.set` already writes nothing, so it is reused).

- [ ] **Step 1: Failing tests** (`test/backup/import_backup_test.dart`): round trip: export from store A, import into an empty store B gives equal settings and equal squares (ids kept); import into a store that already holds the same squares adds copies with new ids and keeps the old rows byte-equal; collision inside the file gets one fresh id; 99 stored + 2 in file throws `BackupTooManySquaresException(99, 2)` from `pick` and changes nothing (squares, settings, in-memory theme, language, defaults); 0 stored + 101 refused as `tooManySquares`; settings replace removes keys absent from the file and applies the new theme, language and defaults to the notifiers without writing; the write queue is held during the apply and a write attempted during it is discarded; `replaceAll` failing after `addAll` gives `squaresAddedSettingsFailed`, reports to the banner, and the notifiers equal what the disk holds after the failure; `addAll` failing gives `failed` and leaves everything unchanged; a square saved between `pick` and `apply` that fills the cap gives `full` with nothing imported and settings untouched; a stored unreadable row whose id equals a file square's id gives that square a fresh id (rules unchanged) and the import succeeds; an import started while a delete-all holds the queue returns `failed` without writing, and the reverse; a second `apply` while one runs joins it; `pick` cancelled returns `null` and touches nothing; a file with `"theme": 5` is refused at `pick`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement per D1, D3, D8, D9, D10, D11. Tests also cover: the retry returning `full`, the retry clashing again giving `failed` (a generator that returns a clashing id), and each non-success outcome releasing the queue without discarding (a write attempted during a failed import still lands). After the replace, re-read through the existing loaders (`loadThemeMode`, `loadSquareDefaults`, `loadOrDetectLanguage` with the current device locales) and apply with `replaceWith`; then `ref.invalidate(squareStateProvider)` and `ref.invalidate(wheelStateProvider)`; invalidate the saved-squares list and count providers.
- [ ] **Step 4:** Run; expect PASS. Run the existing delete-all tests (they share the notifiers) to confirm no regression.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): import backup flow`.

### Task 6: Panel wiring and copy

**Interfaces:**
- Consumes: both flows. New strings (English and Hebrew, the owner approves the exact text at plan approval): export failed; import title/confirm message with the square and setting counts; confirm and cancel labels; success ("N squares added, settings replaced"); one message per `BackupProblem`; the cap message ("Your backup has X squares and you have Y saved; the limit is 100. Nothing was imported."); the partial-result message; the generic failure.

- [ ] **Step 1: Failing widget tests** (`test/settings/your_data_panel_backup_test.dart`, English and Hebrew, left-to-right and right-to-left): both buttons are enabled; tapping Export calls the flow once and shows a failure message only on `failed`; tapping Import runs `pick`, shows the confirmation with the counts, Cancel and Escape change nothing, Confirm runs `apply` and shows the success text; each `BackupProblem` and the cap case show their message and never the confirmation; a cancelled picker shows nothing; the `full` and `squaresAddedSettingsFailed` results and the export's `sharedWithSkipped` note show their messages; all three buttons (Export, Import, Delete) are disabled while any operation, or the import dialog, is pending, and re-enabled afterwards, also after an unexpected error (reported through `FlutterError.reportError` like the delete flow); while the import dialog is open Delete and Export are disabled, and the reverse.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Add the strings to both ARB files and regenerate localizations; enable the buttons in `YourDataPanel` using `showZodiannDialog` / `ZodiannDialog` as the delete flow does; update the `shared_ui` string test (`settings_your_data_test.dart`) and the panel's existing tests that expect disabled buttons.
- [ ] **Step 4:** Run the app's `settings` tests, `l10n_test.dart` and the shared_ui l10n test; expect PASS. Run `flutter analyze` for both packages and `dart format`.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): enable Export and Import in the Your data panel`.

### Task 7: Verification, device check, records

- [ ] **Step 1:** Run the full test suites one package at a time (`shared_storage`, `shared_ui`, `astro_mobile`); report counts and any failure.
- [ ] **Step 2:** One independent whole-branch code review by a fresh reviewer (Section 5 step 5 of the workflow); fix important findings test-first.
- [ ] **Step 3 (device, physical phone only):** Export, confirm the share sheet shows the file and it opens as JSON. **Import onto the owner's installed app changes their saved data (settings replaced, squares added as copies), so the import check runs only with the owner's go-ahead, or on a phone/profile with disposable data; the installed app is never overwritten or removed.** Record what was and was not checked.
- [ ] **Step 4:** Update the task file status and criteria, tick ZOD-DAT-006 criterion 2 (cap message on import) and its status, `docs/development/TASKS.md`, and `docs/PROGRESS.md` (Current Task, Verification with commands and the code head, Technical Decisions, Git State). Tell ZOD-XLS-011 and ZOD-DAT-011 about the new gateways and dependencies in their task notes.
- [ ] **Step 5:** Commit, push, open the PR into `main`, add the PR link in a follow-up commit.

## Execution mode

Sequential and native in this session. The tasks share interfaces (each builds on the last), so there is no independent work for subagents; the plan review and the whole-branch review are separate mandatory gates.

## Self-review

- Spec coverage: DATA-3 (single JSON file with version: Tasks 2, 4, 5), DATA-9 (manual file, share sheet, no cloud: Tasks 3, 4, 5). Acceptance criteria: 1 (Tasks 4, 5), 2 (Task 6, both languages), 3 (Task 5 round-trip), 4 (Tasks 1, 5, 6: `addAll` is atomic, `pick` pre-checks, and `ImportResult.full` covers the race), 5 (Tasks 2, 6).
- Known risks: plugin setup per platform (Task 3 step 1); the non-atomic settings replace (D3); iOS is unverified on this machine like the rest of the app; DATA-9 wording ("proposal awaiting approval") is treated as approved by selecting the task.

## Plan review

**Round 1 (comprehensive): approve after corrections; no Critical.** I1 import vs delete race on the write queue: applied (D9, Task 5, Task 6). I2 non-atomic `replaceAll`: applied (D3, Task 1, Task 5). I3 deleting the export right after sharing: applied (D7). I4 cap race after the confirmation: applied (D10, `ImportResult.full`). I5 damaged rows hide id clashes: applied (D11, `DuplicateSquareIdException`). I6 picker size and extension: applied (D5, Task 3). I7 owned-key types: applied (D6). M1 to M7: applied (id rebuild, skipped-row note, injected-failure test, decode mapping, iPad origin, versions, wording). D1 confirmed sound by the reviewer; still an owner proposal.

**Round 2 (focused): approve after corrections; no Critical.** I1 `_guard` and `addAll` conflict: applied (D11, Task 1). I2 cap-versus-clash order and retry outcomes: applied (D11). I3 queue release on non-success paths: applied (D8). I4 export leftover survives Delete all data: applied as D12, proposed for the owner (it adds one small change to ZOD-DAT-010's wipe). M1 to M5: applied (stale reference, D9 note, picker cache copy, BOM at `decode`, restore-failure test).

**Open items for the owner:** approve or change D1 (keep ids unless they collide), D2 (confirmation before import), D12 (wipe removes the export leftover), and the exact English and Hebrew copy listed in Task 6 (to be drafted with the plan approval). Real-phone import changes the owner's saved data (Task 7 step 3).
