# ZOD-DAT-002 Save Current Square Flow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Make the Saved squares screen's "Save current square" button work: it opens the naming dialog, then saves the Square screen's current mode, anchor, size, step and highlight rules as a new named `SquareConfig`, refuses a 101st square with a clear message, and makes the saved-squares list show real rows by binding `squareStoreProvider`.

**Architecture:** Three small pieces. (1) `feature_square` gets a pure mapper `squareConfigFromState` (state to config); the reverse belongs to ZOD-DAT-005. (2) The app layer opens the drift store at startup, as it does the settings store, and binds `squareStoreProvider`. (3) A `saveCurrentSquare` flow in `apps/astro_mobile/lib/src/saved/` checks the cap, opens `showZodiannDialog` with a `ZodiannTextField`, trims and rejects a blank name, saves through `SquareStore.save` and invalidates `savedSquaresProvider`. A new `SavedSquaresRoute` (`ConsumerWidget`) wraps `SavedSquaresScreen` and wires `onSave`; `appScreenFor` returns it.

**Tech Stack:** Flutter / Dart, Riverpod 3, `gann_core` (`SquareConfig`, `defaultHighlightRules`), `feature_square` (`squareStateProvider`), `shared_storage` (`SquareStore`, `openSquareStore`, `StorageFailureReporter`), `shared_ui` (`ZodiannDialog`, `ZodiannTextField`), `path_provider` (already a dependency of the app).

**Task:** `docs/development/settings-persistence/ZOD-DAT-002-implement-save-current-square-flow.md`. **Spec:** DATA-2, UC10. **Design:** `design-reference/zodiann/components/components_dark.png`, "Save square" dialog (title, message "Saves the mode, anchor, size and highlights.", labelled Name field, Cancel and Save); `screens/03-saved-squares_*`.

## Scope

In: the mapper, the store binding, the save flow (dialog, default name, blank-name rejection, cap message), the button wiring, the strings (EN and HE), tests, the in-app check that closes ZOD-DAT-010 criterion 1.

Out: rename (DAT-003), delete (DAT-004), open / load into the Square screen (DAT-005), the cap enforced inside the storage layer and the true-count counter (DAT-006), the time-zone offset rules for anchors (DAT-009; `OffsetDateTime` already carries the offset), user-defined highlights (EXT-008), the iOS backup exclusion (ZOD-IOS-003, must land before an iOS production build wires this store).

## Global Constraints

- No literal text, colour or size in widgets; every string is an ARB key in both `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb` (existing `saved*` keys live there; regenerate with the project's l10n step).
- Feature packages never import the app layer. The mapper is in `feature_square`; everything touching the store, dialog flow is in `apps/astro_mobile/lib/src/`.
- `SquareStore.save` is an upsert by id. The id is new for every save, so a save can never overwrite another square.
- The store is opened with `reporter:` the app's `StorageFailureReporter` so its failures reach the banner (ZOD-NFR-014).
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory), only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, `-d <device id>`.
- No approval history in this plan's later records.

## Decisions (proposed, to confirm at approval)

- **D1. What is captured.** `mode`, `anchor` (null in numbers mode, as `SquareConfig` requires), `size`, `stepHours`, and the highlight rules. The Square screen has no highlight state yet (rules are fixed), so `highlights` is `defaultHighlightRules`, and spiral start / rotation are the `SquareConfig` defaults (SQ-8). `pickedCell` and `customSize` are screen-only and not saved. When EXT-008 adds editable highlights, the mapper takes them from state.
- **D2. Store binding at startup (owner accepted).** `startZodiann` gains an **optional** named parameter `openSquareStore` (`Future<SquareStore?> Function(StorageFailureReporter)`) that defaults to the production opener `openProductionSquareStore`; `main()` keeps the exact text `startZodiann(ephemeris: productionEphemerisDependencies())` (`first_launch_test.dart:139` pins it). Production opens `<application support>/zodiann.db` after the reporter exists, and the result goes to `bootstrapOverrides(squareStore:)`, which overrides `squareStoreProvider`. The whole open (directory lookup included) is wrapped in `try/catch (Object)`: any failure gives `null`, the app still starts and the Save button is disabled (NFR-R1); a `StorageException` is already reported to the banner by `openSquareStore`. The three existing tests that run the real `startZodiann` (`test/app_shell_test.dart`, `test/localization/first_launch_test.dart`, `test/storage/storage_failure_nfr_r1_test.dart`) must keep passing; they are not edited: under `flutter test` the default opener's `getApplicationSupportDirectory()` throws `MissingPluginException`, `openAppSquareStore` catches it and returns `null`, so they run with no store. A test that injects its own opener must not create a real `zodiann.db`. The store lives for the process (no `close`). Gate: an iOS production build waits for ZOD-IOS-003 (owner decision). This supersedes the DAT-010 plan's "no database startup", which applied to that task only.
- **D3. Cap check.** Pressing Save first reads `SquareStore.list()`; with 100 or more it shows a clear modal message ("You've saved the most squares allowed (100). Delete one to save another.") with one OK button and does not open the naming dialog. The count is re-read after the name is confirmed, immediately before the write. The count is `list().length` (the same source as the screen's counter). `list()` skips unreadable rows, so with an unreadable row among 100 the count reads 99 and a save is allowed; the `saveCurrentSquare` doc comment says so and the task does not claim the cap is airtight (DAT-006 owns the true count and the storage-layer cap). A `StorageException` from the pre-check `list()` ends the flow with no dialog and no second message (the banner shows it).
- **D4. Default name.** Pre-filled and fully selected so typing replaces it: numbers mode `"Numbers 9×9"`; dates `"Dates 15/04/2026"`; date and time `"Date and time 15/04/2026 00:00"`. Built from the ARB mode labels (`squareModeNumbers`, `squareModeDates`, `squareModeDateTime`) and, for date modes, `formatAnchorDate` / `formatAnchorDateTime` (exported by `feature_square`; `square_anchor_field.dart` uses them) applied to the state's `anchor.wallClock` with the language's `hebrew` flag; the size uses `savedSizeMeta`. The `savedDefaultName*` keys carry `@` placeholder metadata. Duplicate names are allowed (ids are unique); `Spring equinox 2026` in the mock is an example of a typed name.
- **D5. Name rules.** The name is trimmed; an empty result keeps the dialog open with an error under the field ("Enter a name."), does not save. No length limit is invented; the row already truncates long names (verified in Task 5).
- **D6. After a save (owner decided: no toast).** The dialog closes and `savedSquaresProvider` is invalidated; the new row and the counter are the confirmation (the shared `saved` toast needs a Share action that no task owns). The user stays on the Saved squares screen. After the awaited `save` the flow checks `context.mounted` / `ref.mounted` before invalidating. A `StorageException` is already reported to the banner by the store; the flow shows no second message and keeps nothing half-done (the store changes nothing on a failed write).
- **D7. Id and times.** `id` is 128 random bits from `Random.secure()` in hex (no new dependency); `createdAt = updatedAt = ` the current UTC time from an injectable clock provider (tests override it).

## Task 1: Mapper `squareConfigFromState` (TDD)

**Files:** create `packages/feature_square/lib/src/state/square_config_from_state.dart`, export it in `feature_square.dart`; test `packages/feature_square/test/state/square_config_from_state_test.dart`.

- [ ] Failing tests, built from a real `SquareController` state: a dates state with a **non-zero-offset anchor** (`OffsetDateTime(..., 330)`) and `stepHours` 6 maps to a config with the same mode, anchor and offset, size, `stepHours`, default highlights and default spiral, and `customSize` / `pickedCell` do not leak; a numbers-mode state (which still holds an anchor) gives `anchor == null`; the given name, id and time are used (`createdAt == updatedAt`); a non-UTC `nowUtc` throws `ArgumentError`; the config survives `toJson`/`fromJson` unchanged.
- [ ] Run `cd packages/feature_square; ../../.fvm/flutter_sdk/bin/flutter test test/state/square_config_from_state_test.dart`; expected RED: undefined name `squareConfigFromState`. Implement `SquareConfig squareConfigFromState(SquareState state, {required String id, required String name, required DateTime nowUtc})`. Run again.
- [ ] Run the whole `feature_square` suite (regression).

## Task 2: Open the store at startup and bind it (TDD)

**Files:** modify `apps/astro_mobile/lib/main.dart`, `apps/astro_mobile/lib/src/bootstrap.dart`; create `apps/astro_mobile/lib/src/storage/open_app_square_store.dart`; update the doc comment of `square_store_provider.dart`; tests in `apps/astro_mobile/test/storage/`.

- [ ] Failing tests in `test/storage/open_app_square_store_test.dart`: `bootstrapOverrides(squareStore: fake)` makes `squareStoreProvider` return it; with no store it stays `null`; `openAppSquareStore` returns `null` and reports on the reporter when the file cannot be opened (a directory path), returns a working store on a temp file, and returns `null` (the app still starts) when the directory provider throws (`MissingPluginException`, `FileSystemException`).
- [ ] Implement `openAppSquareStore({required Future<File> Function() file, required StorageFailureReporter reporter})` returning `Future<SquareStore?>`, catching `Object`. `startZodiann` takes the injectable opener (D2); production passes `getApplicationSupportDirectory()` + `zodiann.db`.
- [ ] Add tests (in `test/storage/start_zodiann_store_test.dart`): `startZodiann(ephemeris: fake, openSquareStore: (_) async => fakeStore)` leaves `squareStoreProvider` bound to `fakeStore` in the running `ProviderScope`; the opener receives the same `StorageFailureReporter` as `storageFailureReporterProvider` (so store failures reach the banner); the default opener under test gives `null` and the app still starts.
- [ ] Run `cd apps/astro_mobile; ../../.fvm/flutter_sdk/bin/flutter test test/storage test/settings test/app_shell_test.dart test/localization/first_launch_test.dart`; the three existing `startZodiann` tests pass.
- [ ] Update the stale doc comments in `square_store_provider.dart`, `saved_squares_provider.dart` and `savedSquaresCap`.

## Task 3: Strings

**Files:** `app_en.arb`, `app_he.arb` (shared_ui), regenerate with `../../.fvm/flutter_sdk/bin/flutter gen-l10n` from `packages/shared_ui`.

- [ ] Add keys with descriptions, EN and HE: `savedSaveDialogTitle` ("Save square"), `savedSaveDialogMessage` ("Saves the mode, anchor, size and highlights."), `savedSaveNameLabel` ("Name"), `savedSaveCancel`, `savedSaveConfirm` ("Save"), `savedSaveNameRequired` ("Enter a name."), `savedSaveCapTitle`, `savedSaveCapMessage`, `savedSaveCapOk`, `savedDefaultNameNumbers` / `savedDefaultNameDates` / `savedDefaultNameDatetime` (with placeholders). The existing l10n test (`apps/astro_mobile/test/l10n_test.dart`) must still pass, which checks both languages carry every key.

## Task 4: The save flow (TDD)

**Files:** create `apps/astro_mobile/lib/src/saved/save_current_square.dart` (flow + `saveCurrentSquareProvider`, `squareIdGeneratorProvider`, `savedClockProvider`, `saveInFlightProvider` (a `Notifier<bool>`, the re-entry guard)), `save_square_dialog.dart` (the dialog body, stateful, owns the controller and error text) and `saved_squares_route.dart` (`SavedSquaresRoute`, a `ConsumerWidget` passing `onSave: store == null || busy ? null : () => ref.read(saveCurrentSquareProvider)(context)`); modify `app_router.dart` so `appScreenFor` returns `const SavedSquaresRoute()`. `SavedSquaresScreen` is unchanged (its tests still hold). Tests: `test/saved/save_current_square_test.dart`, `test/saved/save_square_dialog_test.dart`, `test/saved/saved_squares_route_test.dart`. Extend only `test/saved/fake_square_store.dart`: `save` appends or replaces in `squares` and records the config; a separate `saveFailure` field (the existing `failure` makes `list()` throw).

- [ ] Failing widget tests with `FakeSquareStore` (extend it: `save` appends or replaces and records; `saveFailure` makes `save` throw; the existing `failure` still makes `list()` throw), pumped under the app shell with overrides:
  1. Save opens the dialog with the default name (D4) selected; Cancel, Escape and a scrim tap save nothing.
  2. Confirm saves one `SquareConfig` equal to the Square screen's state, with a non-zero-offset anchor (offset kept), `stepHours` 6, and a numbers-mode case with `anchor == null`; then the list shows the row and the counter reads "1 of 100 saved". An untouched default name saves as that name (Enter and the Save button both).
  3. A whitespace-only name shows the error and saves nothing; `"  Spring  "` saves `Spring`.
  4. With 100 squares in the store the cap message appears, no naming dialog opens, nothing is saved (the criterion for a 101st square); 101 stored is blocked too; with 99 the save succeeds, reaching 100.
  5. The cap is re-checked after the dialog: the test adds squares to the fake until it holds 100 before tapping Confirm, so the save is refused with the same message.
  6. A `StorageException` from `save` (and, separately, from the pre-check `list()`) ends the flow, leaves the list unchanged and shows nothing extra; the Save button is enabled again (the in-flight flag is cleared).
  7. No store bound: the Save button is disabled.
  8. Re-entry: a second tap while the flow runs does not open a second dialog.
  9. Hebrew: the dialog and message are localized and right-to-left, and the default name is the Hebrew one (HE mode label, `hebrew` date format).
- [ ] Run `cd apps/astro_mobile; ../../.fvm/flutter_sdk/bin/flutter test test/saved`; expected RED first (missing flow), GREEN after. Implement until green. Strings through `ZodiannLocalizations`; actions are `ZodiannButton`s; Cancel has no autofocus (the field has it); `Enter` in the field confirms.

## Task 5: Visual and layout checks

- [ ] Compare the dialog with the design's "Save square" in dark and light, EN and HE, phone and desktop widths, with the keyboard open on the phone (the dialog rises above it, ZOD-UI-013). Use the existing preview-tool pattern (`apps/astro_mobile/tool/`) only as a local aid; do not commit previews unless the earlier tasks did.
- [ ] A 200-character name: the saved row truncates without overflow (add a test if it does not).

## Task 6: In-app and device checks

- [ ] Physical phone, the separate `com.zodiann.app.devicetest` build (never touching the installed app): change the Square screen, open Saved squares, Save, confirm the row, and the counter; kill and reopen the app (the row persists); Hebrew. Then Settings, Delete all data, confirm, and the saved list is empty (ZOD-DAT-010 criterion 1: tick it and set ZOD-DAT-010 Done in its task file, TASKS.md and PROGRESS). Then Save again after the wipe (the bound store still works). Device commands keep `-d <device id>` literal (public-repo rule).
- [ ] Record what could not be run on the device.

## Task 7: Verification and documentation

- [ ] `flutter analyze` and `dart format --set-exit-if-changed` for `feature_square` and `astro_mobile`; the full `feature_square` suite; the `astro_mobile` suites for `saved`, `storage`, `settings`, `navigation`, `l10n_test.dart`, `test/app_shell_test.dart`, `test/localization/first_launch_test.dart`, one package at a time; report exit codes and counts only.
- [ ] Criterion 2 (101st square blocked) is ticked when proved. **Criterion 1 stays open** (owner decision): this task proves the mapper and the store round trip; DAT-005 ticks it once a saved square is reopened in the app. The task Notes say so.
- [ ] Update the task file status and Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` (current task, plan path, decisions D1 to D7, verification with commands, results and head commit, git state, next task). Add one-line Notes to ZOD-DAT-005 (use `squareConfigFromState`'s counterpart) and ZOD-DAT-006 (the cap check lives in the flow today; move it into the store).

## Execution mode

Sequential, native (`executing-plans`). No independent parallel work: Tasks 2 to 4 share the store seam and the test fake.

## Risks

- Opening a database before the first frame adds start-up time; measure on the phone (Task 6) and report it. A corrupt or newer database leaves the app running with Save disabled and the banner shown.
- `list().length` skips unreadable rows, so the count can read low; DAT-006 owns a true count.
- iOS: the database file is not yet excluded from iCloud backup (ZOD-IOS-003); not verifiable here.

## Open items

- D4 (default name format) is a design choice not fixed by the mock; the owner may change it.

## Plan review

### Round 1

Verdict: needs user decision. Findings and what was done:

- **C1 (Critical), startup change would break the three tests that run the real `startZodiann`:** applied (D2 and Task 2: injectable opener, catch `Object`, optional opener parameter defaulting to production, `main()` call text unchanged, the three tests not edited).
- **I1 (Important), the shared `saved` toast needs a Share action:** resolved by the owner: no toast (D6).
- **I2, router wiring undefined:** applied (`SavedSquaresRoute`, `saveInFlightProvider`, Task 4).
- **I3, no commands or file names:** applied (commands and test files in Tasks 1 to 4).
- **I4, two `FakeSquareStore` copies:** applied (extend `test/saved/` only, `saveFailure` field).
- **I5, weak round-trip test:** applied (non-zero offset, `stepHours` 6, numbers mode with an anchor in state).
- **I6, cap gaps:** applied (101 stored; `list()` failure; unreadable-row limit stated, not claimed airtight).
- **I7, default-name helpers:** applied (D4 names the real helpers; Hebrew test).
- **I8, store lifecycle and delete-all interaction:** applied (lives for the process; Save after a wipe in Task 6).
- **Minor M1 to M4:** applied (non-UTC test, mounted guards, literal `-d <device id>`, stale doc comments).
- **U1 toast:** owner chose no toast. **U2 criterion 1:** owner chose to leave it open until DAT-005. **U3 startup database:** owner accepted it; an iOS production build waits for ZOD-IOS-003.

Open items: none.

### Round 2

Verdict: approve after corrections (all applied).

- **C1 (Critical), `main()` text pinned by `first_launch_test.dart`:** applied (D2: optional parameter, `main()` call text unchanged).
- **I1 (Important), D2 mechanism not executable:** applied (default opener fails safe to `null` under test; new `startZodiann` store-binding tests in Task 2).
- **I2 (Important), fake store failure fields contradicted:** applied (Task 4).
- **M1:** applied (Task 7 re-runs the two startup test files). **M2:** applied (round 1 record names the final mechanism).

Open items: none.

## Implementation record

Rulings taken while implementing (each satisfies the plan's intent with the smaller change):

- The save flow reads the time from the existing `squareClockProvider` (feature_square) instead of a new `savedClockProvider`; tests already override it.
- The default name is built in Dart from the existing mode labels, `savedSizeMeta` and `formatAnchorDate` / `formatAnchorDateTime` with the active language's `hebrew` flag (owner: date formatting follows the active locale), so no `savedDefaultName*` ARB keys were added.
- The route behaviour (Save disabled with no store, or while a save runs) is covered in `save_current_square_test.dart`; there is no separate `saved_squares_route_test.dart`.
- `bootstrapOverrides` adds the `squareStoreProvider` override only when a store is given, so the override count the shell test pins is unchanged.
- `openAppSquareStore` reports a missing storage directory to the banner as `unavailable` (review finding), except a missing platform plugin, which is a test run.

Whole-branch review (fresh reviewer): no Critical. Important: the missing-directory case was not reported (fixed, test first); the cap counts readable rows only (documented, ZOD-DAT-006); the startup open has no timeout (ruled out: SQLite `busy_timeout` is 5 s, and the open is one `SELECT 1`). Deferred minors: the dialog message says "highlights" though only the default rules exist yet (it matches the components sheet); no test for a `StorageException` from the re-check after the dialog, for a non-storage error, or a Hebrew confirm; no name length limit (the spec sets none).
