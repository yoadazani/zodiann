# ZOD-DAT-002 Save Current Square Flow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Make the Saved squares screen's "Save current square" button work: it opens the naming dialog, then saves the Square screen's current mode, anchor, size, step and highlight rules as a new named `SquareConfig`, refuses a 101st square with a clear message, and makes the saved-squares list show real rows by binding `squareStoreProvider`.

**Architecture:** Three small pieces. (1) `feature_square` gets a pure mapper `squareConfigFromState` (state to config); the reverse belongs to ZOD-DAT-005. (2) The app layer opens the drift store at startup, as it does the settings store, and binds `squareStoreProvider`. (3) A `saveCurrentSquare` flow in `apps/astro_mobile/lib/src/saved/` checks the cap, opens `showZodiannDialog` with a `ZodiannTextField`, trims and rejects a blank name, saves through `SquareStore.save`, invalidates `savedSquaresProvider` and shows a `saved` toast. `SavedSquaresScreen(onSave:)` is wired to it by the router.

**Tech Stack:** Flutter / Dart, Riverpod 3, `gann_core` (`SquareConfig`, `defaultHighlightRules`), `feature_square` (`squareStateProvider`), `shared_storage` (`SquareStore`, `openSquareStore`, `StorageFailureReporter`), `shared_ui` (`ZodiannDialog`, `ZodiannTextField`, toast), `path_provider` (already a dependency of the app).

**Task:** `docs/development/settings-persistence/ZOD-DAT-002-implement-save-current-square-flow.md`. **Spec:** DATA-2, UC10. **Design:** `design-reference/zodiann/components/components_dark.png`, "Save square" dialog (title, message "Saves the mode, anchor, size and highlights.", labelled Name field, Cancel and Save); `screens/03-saved-squares_*`.

## Scope

In: the mapper, the store binding, the save flow (dialog, default name, blank-name rejection, cap message), the button wiring, the strings (EN and HE), tests, the in-app check that closes ZOD-DAT-010 criterion 1.

Out: rename (DAT-003), delete (DAT-004), open / load into the Square screen (DAT-005), the cap enforced inside the storage layer and the true-count counter (DAT-006), the time-zone offset rules for anchors (DAT-009; `OffsetDateTime` already carries the offset), user-defined highlights (EXT-008), the iOS backup exclusion (ZOD-IOS-003, must land before an iOS production build wires this store).

## Global Constraints

- No literal text, colour or size in widgets; every string is an ARB key in both `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb` (existing `saved*` keys live there; regenerate with the project's l10n step).
- Feature packages never import the app layer. The mapper is in `feature_square`; everything touching the store, dialog flow and toast is in `apps/astro_mobile/lib/src/`.
- `SquareStore.save` is an upsert by id. The id is new for every save, so a save can never overwrite another square.
- The store is opened with `reporter:` the app's `StorageFailureReporter` so its failures reach the banner (ZOD-NFR-014).
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory), only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, `-d <device id>`.
- No approval history in this plan's later records.

## Decisions (proposed, to confirm at approval)

- **D1. What is captured.** `mode`, `anchor` (null in numbers mode, as `SquareConfig` requires), `size`, `stepHours`, and the highlight rules. The Square screen has no highlight state yet (rules are fixed), so `highlights` is `defaultHighlightRules`, and spiral start / rotation are the `SquareConfig` defaults (SQ-8). `pickedCell` and `customSize` are screen-only and not saved. When EXT-008 adds editable highlights, the mapper takes them from state.
- **D2. Store binding at startup.** `startZodiann` opens the store at `<application support>/zodiann.db` after the reporter exists and passes it to `bootstrapOverrides(squareStore:)`, which overrides `squareStoreProvider`. A failed open is already reported to the banner by `openSquareStore`; the app then starts with no store (`null`) and the Save button is disabled, so the app keeps working (NFR-R1). Tests that pass no store keep today's behavior. This supersedes the DAT-010 plan's "no database startup", which applied to that task only.
- **D3. Cap check.** Pressing Save first reads `SquareStore.list()`; with 100 or more it shows a clear modal message ("You've saved the most squares allowed (100). Delete one to save another.") with one OK button and does not open the naming dialog. The count is re-read after the name is confirmed, immediately before the write. The count is `list().length` (the same source as the screen's counter); moving the cap into the storage layer is DAT-006.
- **D4. Default name.** Pre-filled and fully selected so typing replaces it: numbers mode `"Numbers 9×9"`; dates `"Dates 15/04/2026"`; date and time `"Date and time 15/04/2026 00:00"` (mode label, then anchor in the screen's own anchor format, then size for numbers). Reuses the existing mode-label and anchor-text helpers. Duplicate names are allowed (ids are unique); `Spring equinox 2026` in the mock is an example of a typed name.
- **D5. Name rules.** The name is trimmed; an empty result keeps the dialog open with an error under the field ("Enter a name."), does not save. No length limit is invented; the row already truncates long names (verified in Task 5).
- **D6. After a save.** The dialog closes, `savedSquaresProvider` is invalidated (list and counter update), and a `saved`-kind toast says `Saved "<name>"`. The user stays on the Saved squares screen. A `StorageException` is already reported to the banner by the store; the flow shows no second message and keeps nothing half-done (the store changes nothing on a failed write).
- **D7. Id and times.** `id` is 128 random bits from `Random.secure()` in hex (no new dependency); `createdAt = updatedAt = ` the current UTC time from an injectable clock provider (tests override it).

## Task 1: Mapper `squareConfigFromState` (TDD)

**Files:** create `packages/feature_square/lib/src/state/square_config_from_state.dart`, export it in `feature_square.dart`; test `packages/feature_square/test/state/square_config_from_state_test.dart`.

- [ ] Failing tests: dates state to a config with the same mode, anchor (including its offset), size, stepHours, default highlights, default spiral; numbers state gives `anchor == null`; the given name, id and time are used (`createdAt == updatedAt`, UTC); a saved config survives `toJson`/`fromJson` unchanged (the same square comes back).
- [ ] Run, see them fail for the right reason (missing function). Implement `SquareConfig squareConfigFromState(SquareState state, {required String id, required String name, required DateTime nowUtc})`. Run again.
- [ ] Run the whole `feature_square` suite (regression).

## Task 2: Open the store at startup and bind it (TDD)

**Files:** modify `apps/astro_mobile/lib/main.dart`, `apps/astro_mobile/lib/src/bootstrap.dart`; create `apps/astro_mobile/lib/src/storage/open_app_square_store.dart`; update the doc comment of `square_store_provider.dart`; tests in `apps/astro_mobile/test/storage/`.

- [ ] Failing tests: `bootstrapOverrides(squareStore: fake)` makes `squareStoreProvider` return it; with no store it stays `null`. `openAppSquareStore` returns `null` and reports the failure on the reporter when the file cannot be opened (a directory path), and a working store on a temp file.
- [ ] Implement `openAppSquareStore({required File file, required StorageFailureReporter reporter})` returning `Future<SquareStore?>` (catches `StorageException` only). In `startZodiann`, build the file from `getApplicationSupportDirectory()` + `zodiann.db` and pass the store to `bootstrapOverrides`.
- [ ] Run the storage tests, then the existing bootstrap and delete-all-data tests.

## Task 3: Strings

**Files:** `app_en.arb`, `app_he.arb` (shared_ui), regenerate localizations.

- [ ] Add keys with descriptions, EN and HE: `savedSaveDialogTitle` ("Save square"), `savedSaveDialogMessage` ("Saves the mode, anchor, size and highlights."), `savedSaveNameLabel` ("Name"), `savedSaveCancel`, `savedSaveConfirm` ("Save"), `savedSaveNameRequired` ("Enter a name."), `savedSaveCapTitle`, `savedSaveCapMessage`, `savedSaveCapOk`, `savedSaveDone` ("Saved \"{name}\""), `savedDefaultNameNumbers` / `savedDefaultNameDates` / `savedDefaultNameDatetime` (with placeholders). The existing l10n test (`apps/astro_mobile/test/l10n_test.dart`) must still pass, which checks both languages carry every key.

## Task 4: The save flow (TDD)

**Files:** create `apps/astro_mobile/lib/src/saved/save_current_square.dart` (flow + `saveCurrentSquareProvider`, `squareIdGeneratorProvider`, `savedClockProvider`), `save_square_dialog.dart` (the dialog body, stateful, owns the controller and error text); modify `saved_squares_screen.dart` only if the screen needs to disable Save while the flow runs; modify `app_router.dart` to pass `onSave`.

- [ ] Failing widget tests with `FakeSquareStore` (extend it: records `save`, optional `failure`), pumped under the app shell with overrides:
  1. Save opens the dialog with the default name (D4) selected; Cancel, Escape and a scrim tap save nothing.
  2. Confirm saves one `SquareConfig` whose mode/anchor/size/step/highlights equal the Square screen's state, then the list shows the row and the counter reads "1 of 100 saved", and the toast appears.
  3. A whitespace-only name shows the error and saves nothing; `"  Spring  "` saves `Spring`.
  4. With 100 squares in the store the cap message appears, no naming dialog opens, nothing is saved (the criterion for a 101st square); with 99 the save succeeds (boundary), reaching 100.
  5. The cap is re-checked after the dialog: the store grows to 100 while the dialog is open, so the save is refused with the same message.
  6. A `StorageException` from `save` leaves the dialog flow finished, the list unchanged, no toast; the Save button is enabled again.
  7. No store bound: the Save button is disabled.
  8. Re-entry: a second tap while the flow runs does not open a second dialog.
  9. Hebrew: the dialog and message are localized and right-to-left.
- [ ] Implement until green. Strings through `ZodiannLocalizations`; actions are `ZodiannButton`s; Cancel has no autofocus (the field has it); `Enter` in the field confirms.

## Task 5: Visual and layout checks

- [ ] Compare the dialog with the design's "Save square" in dark and light, EN and HE, phone and desktop widths, with the keyboard open on the phone (the dialog rises above it, ZOD-UI-013). Use the existing preview-tool pattern (`apps/astro_mobile/tool/`) only as a local aid; do not commit previews unless the earlier tasks did.
- [ ] A 200-character name: the saved row truncates without overflow (add a test if it does not).

## Task 6: In-app and device checks

- [ ] Physical phone, the separate `com.zodiann.app.devicetest` build (never touching the installed app): change the Square screen, open Saved squares, Save, confirm the row, the counter and the toast; kill and reopen the app (the row persists); Hebrew. Then Settings, Delete all data, confirm, and the saved list is empty (ZOD-DAT-010 criterion 1: tick it and set ZOD-DAT-010 Done in its task file, TASKS.md and PROGRESS).
- [ ] Record what could not be run on the device.

## Task 7: Verification and documentation

- [ ] `flutter analyze` and `dart format --set-exit-if-changed` for `feature_square` and `astro_mobile`; the full `feature_square` suite; the `astro_mobile` suites for `saved`, `storage`, `settings`, `navigation`, `l10n_test.dart`, one package at a time; report exit codes and counts only.
- [ ] Tick the two acceptance criteria only when proved: "reopened reproduces the same square" is proved to the extent of the mapper and the store round trip here, and the in-app reopen by DAT-005, which is stated in the task Notes (criterion 1 is ticked with that caveat only if the owner agrees; otherwise left open until DAT-005).
- [ ] Update the task file status and Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` (current task, plan path, decisions D1 to D7, verification with commands, results and head commit, git state, next task). Add one-line Notes to ZOD-DAT-005 (use `squareConfigFromState`'s counterpart) and ZOD-DAT-006 (the cap check lives in the flow today; move it into the store).

## Execution mode

Sequential, native (`executing-plans`). No independent parallel work: Tasks 2 to 4 share the store seam and the test fake.

## Risks

- Opening a database before the first frame adds start-up time; measure on the phone (Task 6) and report it. A corrupt or newer database leaves the app running with Save disabled and the banner shown.
- `list().length` skips unreadable rows, so the count can read low; DAT-006 owns a true count.
- iOS: the database file is not yet excluded from iCloud backup (ZOD-IOS-003); not verifiable here.

## Open items

- D4 (default name format) and D6 (toast, stay on screen) are design choices not fixed by the mock; the owner may change them.
- Whether acceptance criterion 1 is ticked now or after DAT-005 (see Task 7).

## Plan review

### Round 1

Verdict: needs user decision. Findings and what was done:

- **C1 (Critical), startup change would break the three tests that run the real `startZodiann`:** applied (D2 and Task 2: injectable opener, catch `Object`, the three tests kept green).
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
