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
- **D3. Squares first, then settings.** `addAll` is atomic; the settings replace is not (`shared_preferences` has no transaction). If the settings replace fails after the squares were added, the user is told the squares were added but the settings could not be replaced (honest partial result), and the failure goes to the storage banner.
- **D4. Format.** `{"format":"zodiann-backup","version":1,"exportedAt":"<UTC ISO-8601>","settings":{<key>:<bool|int|double|String|[String]>...},"squares":[<SquareConfig.toJson>...]}`. Import rejects: not JSON, not an object, wrong or missing `format`, missing or non-integer `version`, `version` greater than the supported one (message: made by a newer app) or less than 1, a malformed setting value, a malformed square (the whole file is refused; no partial import). `exportedAt` is informational and optional on import.
- **D5. Size limit.** A file over 5 MiB is refused unread (a legitimate backup is far smaller: 100 squares plus a handful of keys). More than 100 squares in the file is refused for the same cap reason, even into an empty store.
- **D6. Settings keys are not allow-listed.** The loaders already treat an unknown, invalid or wrong-typed value as "unset" (language, theme, defaults), so a stale or foreign key is harmless. A key with an empty name or an unsupported value type refuses the file.
- **D7. Export file.** Written to the temp directory as `zodiann-backup-YYYY-MM-DD.json` (UTC date, no locale), handed to the share sheet, deleted afterwards in a `finally`. Nothing is written anywhere else.
- **D8. In-memory state follows the disk.** After a successful settings replace the theme, the language and the square defaults are re-read from the store and applied (no restart), exactly as `deleteAllDataProvider` resets them; the Square and Wheel screens' retained state is invalidated so their next visit starts from the new defaults. The write queue is held for the whole import (like the wipe), and the held writes are discarded when the replace succeeded.
- **D9. One import or export at a time.** A second tap while one runs joins it (same guard as the wipe); the buttons are disabled while one is pending.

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
- Produces: `Future<Map<String, Object>> SettingsStore.readAll()` (every stored key; values are `bool|int|double|String|List<String>`); `Future<void> SettingsStore.replaceAll(Map<String, Object> values)` (clear, then write each; throws `ArgumentError` before touching anything if a value type is unsupported or a key is empty); `Future<void> SquareStore.addAll(List<SquareConfig> configs)` (one transaction; ids must be new; throws `SavedSquaresFullException` and changes nothing if stored + `configs.length` would pass `maxSavedSquares`; a duplicate or existing id is an `ArgumentError` and changes nothing).

- [ ] **Step 1: Failing tests** (`packages/shared_storage/test`): `readAll` returns what was written (all five types) and `{}` when empty; `replaceAll` removes keys not in the map and keeps types; `replaceAll` with an unsupported value leaves the old values; `addAll` of 3 into 97 stored throws `SavedSquaresFullException` and the count stays 97; `addAll` of 2 into 97 stores both (count 99); `addAll` with an id that already exists, or twice in the list, throws `ArgumentError` and stores none; a failing write inside the transaction stores none and throws `StorageException` reported once.
- [ ] **Step 2:** Run the new tests; expect FAIL (methods missing).
- [ ] **Step 3:** Implement. `PrefsSettingsStore.readAll` uses `getAll()`; map errors through `classifyStorageError` like the other methods. `DriftSquareStore.addAll` mirrors `save` (D5 of ZOD-DAT-006: decide inside the transaction, throw outside it). Update every fake `SettingsStore` / `SquareStore` implementer in the repo's tests (grep `implements SettingsStore`, `implements SquareStore`).
- [ ] **Step 4:** Run the whole `shared_storage` package tests; expect all PASS. Run `dart analyze` for the package.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): atomic addAll and settings readAll/replaceAll`.

### Task 2: The backup codec

**Interfaces:**
- Produces: `final class BackupFile { const BackupFile({required this.exportedAt, required this.settings, required this.squares}); final DateTime exportedAt; final Map<String, Object> settings; final List<SquareConfig> squares; String encode(); static BackupFile decode(String text); static const int currentVersion = 1; static const int maxBytes = 5 * 1024 * 1024; }` and `enum BackupProblem { notJson, notABackup, noVersion, newerVersion, invalid, tooLarge, tooManySquares }`, `final class BackupFormatException implements Exception { BackupProblem problem; String detail; }`. `decode` checks `text.length` against `maxBytes` first.

- [ ] **Step 1: Failing tests** (`apps/astro_mobile/test/backup/backup_file_test.dart`): round-trip of a backup with every setting type, a Hebrew-named square with a +02:00 anchor and one highlight rule, and an empty backup, compared with `==`; one test per `BackupProblem` with its input (`'nope'`, `'[]'`, `{"format":"other","version":1}`, missing version, `"version":"1"`, `"version":2` → `newerVersion`, `"version":0` → `invalid`, a square missing `size`, a setting whose value is `null` or a list of ints, 101 squares, a 5 MiB + 1 string); `exportedAt` absent is accepted; encoding is stable (the same object encodes to the same text).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement with `dart:convert` and `SquareConfig.fromJson` (its `FormatException` becomes `invalid`). Settings values are checked against the five `SettingsStore` types; a JSON number that is whole and was written as `1.0` stays a `double`.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): versioned backup file codec`.

### Task 3: Dependencies and gateways

**Interfaces:**
- Produces: `final shareBackupProvider = Provider<Future<void> Function(File file)>` (opens the share sheet for the file; completes when the sheet is dismissed) and `final pickBackupProvider = Provider<Future<String?> Function()>` (opens the picker for one `.json` file, returns its text, `null` when cancelled; reads at most `BackupFile.maxBytes + 1` characters' worth so an oversized file is detected, not loaded whole).

- [ ] **Step 1:** Add `share_plus` and `file_picker` to `apps/astro_mobile/pubspec.yaml` at the latest versions that resolve in the workspace; run `pub get` for the workspace and confirm it resolves. Read each package's Android and iOS setup notes and apply what they need to `AndroidManifest.xml` / `Info.plist` (expected: nothing for the picker on Android, a `FileProvider` that `share_plus` declares itself). Record the versions chosen.
- [ ] **Step 2: Failing test** that a `ProviderContainer` with no overrides resolves both providers without touching a platform channel (they are closures), and that the picker closure returns `null` when the plugin returns no file (use the plugin's mock platform implementation).
- [ ] **Step 3:** Implement the two providers in `backup_gateways.dart`. All app code reaches the plugins only through them.
- [ ] **Step 4:** Run the test and `flutter analyze` in `apps/astro_mobile`; expect PASS.
- [ ] **Step 5:** Commit `build(ZOD-DAT-008): add share_plus and file_picker behind two gateways`.

### Task 4: Export flow

**Interfaces:**
- Consumes: `settingsStoreProvider`, `squareStoreProvider`, `settingsWriteQueueProvider`, `shareBackupProvider`, `storageFailureReporterProvider`, `BackupFile`.
- Produces: `final exportBackupProvider = Provider<Future<ExportResult> Function()>` with `enum ExportResult { shared, failed }`. It waits for `queue.idle()`, reads settings and squares, builds the `BackupFile`, writes `zodiann-backup-YYYY-MM-DD.json` to the temp directory, calls the share gateway, and deletes the file in a `finally`. A `StorageException` goes to the reporter and returns `failed`; any other error is rethrown for the panel to report.

- [ ] **Step 1: Failing tests** (`test/backup/export_backup_test.dart`, in-memory fakes): the shared file's content decodes to the store's settings and squares, in list order; the file name has the UTC date; the file is deleted after the share, also when the gateway throws; a settings write queued before the export is in the file; an unreadable squares store returns `failed` and reports once; with no stores bound the export still yields an empty valid backup.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement. The temp directory comes from `path_provider` through a provider overridden in tests.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): export backup flow`.

### Task 5: Import flow

**Interfaces:**
- Consumes: the above plus `pickBackupProvider`, `squareIdGeneratorProvider`, the three notifiers.
- Produces: `final importBackupProvider = Provider<ImportSession Function()>`; `ImportSession.pick() → Future<ImportPreview?>` (`null` if cancelled; throws `BackupFormatException`; computes `ImportPreview{ int squaresToAdd, int stored, int settingCount }` and throws `BackupTooManySquaresException{ int stored, int inFile }` when `stored + inFile > maxSavedSquares`, using `SquareStore.count()` so damaged rows count); `ImportSession.apply() → Future<ImportResult>` with `enum ImportResult { done, squaresAddedSettingsFailed, failed }`. Each notifier gains `replaceWith(value)`: sets state, writes nothing.

- [ ] **Step 1: Failing tests** (`test/backup/import_backup_test.dart`): round trip: export from store A, import into an empty store B gives equal settings and equal squares (ids kept); import into a store that already holds the same squares adds copies with new ids and keeps the old rows byte-equal; collision inside the file gets one fresh id; 99 stored + 2 in file throws `BackupTooManySquaresException(99, 2)` from `pick` and changes nothing (squares, settings, in-memory theme, language, defaults); 0 stored + 101 refused as `tooManySquares`; settings replace removes keys absent from the file and applies the new theme, language and defaults to the notifiers without writing; the write queue is held during the apply and a write attempted during it is discarded; `replaceAll` failing after `addAll` gives `squaresAddedSettingsFailed`, reports to the banner, and leaves the notifiers unchanged; `addAll` failing gives `failed` and leaves everything unchanged; a second `apply` while one runs joins it; `pick` cancelled returns `null` and touches nothing.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement per D1, D3, D8, D9. After the replace, re-read through the existing loaders (`loadThemeMode`, `loadSquareDefaults`, `loadOrDetectLanguage` with the current device locales) and apply with `replaceWith`; then `ref.invalidate(squareStateProvider)` and `ref.invalidate(wheelStateProvider)`; invalidate the saved-squares list and count providers.
- [ ] **Step 4:** Run; expect PASS. Run the existing delete-all tests (they share the notifiers) to confirm no regression.
- [ ] **Step 5:** Commit `feat(ZOD-DAT-008): import backup flow`.

### Task 6: Panel wiring and copy

**Interfaces:**
- Consumes: both flows. New strings (English and Hebrew, the owner approves the exact text at plan approval): export failed; import title/confirm message with the square and setting counts; confirm and cancel labels; success ("N squares added, settings replaced"); one message per `BackupProblem`; the cap message ("Your backup has X squares and you have Y saved; the limit is 100. Nothing was imported."); the partial-result message; the generic failure.

- [ ] **Step 1: Failing widget tests** (`test/settings/your_data_panel_backup_test.dart`, English and Hebrew, left-to-right and right-to-left): both buttons are enabled; tapping Export calls the flow once and shows a failure message only on `failed`; tapping Import runs `pick`, shows the confirmation with the counts, Cancel and Escape change nothing, Confirm runs `apply` and shows the success text; each `BackupProblem` and the cap case show their message and never the confirmation; a cancelled picker shows nothing; buttons are disabled while an operation is pending and re-enabled afterwards, also after an unexpected error (reported through `FlutterError.reportError` like the delete flow).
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

- Spec coverage: DATA-3 (single JSON file with version: Tasks 2, 4, 5), DATA-9 (manual file, share sheet, no cloud: Tasks 3, 4, 5). Acceptance criteria: 1 (Tasks 4, 5), 2 (Task 6, both languages), 3 (Task 5 round-trip), 4 (Tasks 1, 5, 6: `addAll` is atomic and `pick` pre-checks), 5 (Tasks 2, 6).
- Known risks: plugin setup per platform (Task 3 step 1); the non-atomic settings replace (D3); iOS is unverified on this machine like the rest of the app; DATA-9 wording ("proposal awaiting approval") is treated as approved by selecting the task.

## Plan review

(pending: filled in after the plan-reviewer rounds)
