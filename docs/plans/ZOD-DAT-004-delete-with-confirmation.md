# ZOD-DAT-004 Delete With Confirmation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** The trash icon on a Saved squares row (and the phone overflow's Delete item) opens a confirmation dialog. Only an explicit confirm removes the square from storage and from the list; Cancel, Escape, a scrim tap and the back button leave it untouched.

**Architecture:** (1) A delete flow in the app layer, `saved/delete_saved_square.dart`, beside the rename flow: a provider returning `Future<bool> Function(SquareConfig)` that calls `SquareStore.delete(id)`, refreshes `savedSquaresProvider` and waits for it, with an in-flight flag. (2) `SavedSquaresScreen` gets an `onDelete` callback and owns the confirmation (it has the `BuildContext`, the row, and the re-entry guard), like `YourDataPanel` does for Delete all data. (3) `SavedSquaresRoute` wires the provider. (4) Four ARB keys (English and Hebrew) for the dialog copy.

**Tech Stack:** Flutter / Dart, Riverpod 3, `shared_storage` (`SquareStore.delete`), `shared_ui` (`showZodiannDialog`, `ZodiannDialog`, `ZodiannButton`).

**Task:** `docs/development/settings-persistence/ZOD-DAT-004-implement-delete-with-confirmation.md`. **Spec:** UC10, DATA-1. **Design:** `design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` (trash in each row) and `04-settings_delete-dialog_desktop_en_dark.png` (dialog pattern: title, message, Cancel, red solid confirm).

## Scope

In: the delete flow, the confirmation, the screen and route wiring, the copy in English and Hebrew, tests, the host visual check, the phone check.

Out: undo, bulk delete, the storage-layer cap (DAT-006), export (DAT-008), any change to `SavedSquareRow` (its `onDelete`, trash button and overflow item already exist), any change to the shared dialog.

## Global Constraints

- No literal text, colour or size in widgets. New copy goes in the ARB files (EN and HE) and is read through `ZodiannLocalizations`.
- Feature packages never import the app layer; everything lives in `apps/astro_mobile/lib/src/saved/`.
- Works in English LTR and Hebrew RTL, dark and light, text scale 1 and 2, wide and phone layouts.
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory), run only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app (a saved square made for the check is deleted by the check itself), `-d <device id>`.

## Decisions

Product decisions (proposed; the owner can change them at approval):

- **D1. Dialog copy.** Title `Delete “{name}”?` ("מחיקת ״{name}״?" in Hebrew); message "This saved square will be removed from this device. This cannot be undone."; Cancel; a danger-solid "Delete" confirm. Same structure and button styling as the Delete all data dialog. The square's name appears in the title so the user knows which row they are confirming.
- **D2. Cancel has the initial focus** (`autofocus: true`), as the dialog task requires for destructive confirms. Only an explicit `true` from the confirm button is consent.
- **D3. After a confirmed delete the list is read again** (`ref.invalidate(savedSquaresProvider)`, awaited), so the row and the counter update together. No toast (DAT-002's owner decision was no toast after a save; the row disappearing is the feedback).
- **D4. Failure.** A `StorageException` leaves the list and the square as they are (the store has reported it to the storage banner, nothing changed). Any other error is reported with `FlutterError.reportError`, like the save and rename flows.

Design decisions:

- **D5. The screen owns the confirmation** (it has the context, the square and the guard); the provider owns the write. The screen's `onDelete` is `Future<void> Function(SquareConfig)?`; `null` (no store bound) shows every trash and the overflow Delete disabled, as today.
- **D6. One delete at a time, no stacked dialogs.** The screen keeps `_confirming` (set before the dialog opens, cleared when the dialog and the write finish); while it is set every row's `onDelete` is `null`. The provider also refuses a second call while one is in flight.
- **D7. Delete and rename never overlap** (the hazard noted in DAT-003: `SquareStore.save` is an upsert, so a rename that lands after a delete would recreate the square). The dialog is modal, so a rename cannot *start* while it is open; the remaining windows are closed in the flows: delete is refused while `renameInFlightProvider` is set, and the rename flow is refused while the delete flag is set (one added condition at the top of `_run` in `rename_saved_square.dart`). The route also passes `onDelete: null` while a rename is being written (the same `renaming` flag it already reads).
- **D8. Deleting the row being edited** is allowed; once the list reloads without it the screen's existing rule ends the edit (`saved_squares_screen.dart`, the post-frame clear), so no extra code. The draft is lost, which the confirmation covers.
- **D9. Deleting a square that is already gone** (the store's `delete` does nothing for an unknown id) is treated as success: the list is read again and the row disappears.
- **D10. Opened squares are unaffected.** `load` copies the saved square into the Square screen's state, so deleting the saved copy does not change what is on the Square screen.

## Files

- Create: `apps/astro_mobile/lib/src/saved/delete_saved_square.dart` (`deleteInFlightProvider`, `DeleteInFlight`, `deleteSavedSquareProvider`).
- Modify: `apps/astro_mobile/lib/src/saved/saved_squares_screen.dart` (`onDelete`, `_confirming`, the confirmation, `_row` passes `onDelete`).
- Modify: `apps/astro_mobile/lib/src/saved/saved_squares_route.dart` (wire the provider, disable while renaming).
- Modify: `apps/astro_mobile/lib/src/saved/rename_saved_square.dart` (refuse while a delete is in flight).
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated localizations, committed as the repo does): `savedDeleteDialogTitle`(name), `savedDeleteDialogMessage`, `savedDeleteCancel`, `savedDeleteConfirm`.
- Modify: `apps/astro_mobile/test/saved/fake_square_store.dart` (a real `delete`, a `deleteFailure`, a `deleteError`, a `deleteGate`, a `deleted` list).
- Tests: create `test/saved/delete_saved_square_test.dart` (flow), `test/saved/saved_squares_screen_delete_test.dart` (screen and dialog), `test/saved/delete_saved_square_flow_test.dart` (route: store to list); extend `packages/shared_ui/test/l10n/saved_squares_test.dart` for the new keys.

## Tasks

### Task 1: Copy (ARB, EN and HE)
- [ ] Add the four keys with descriptions and the `name` placeholder; run the l10n generation the repo uses; extend the l10n test (English and Hebrew strings, placeholder). Hebrew copy follows the existing Hebrew style (plural-addressed verbs, as `savedSaveCapMessage`); the translation decision of ZOD-L10-013 is respected (no square name translated).

### Task 2: The delete flow (TDD)
- [ ] Fake store: implement `delete` (remove by id, record in `deleted`, honour `deleteGate`, `deleteError`, `deleteFailure`).
- [ ] Red tests in `delete_saved_square_test.dart`: deletes the id and reloads the list (list read again, row gone); returns `true`; no store bound returns `false`; refused (`false`, no write) while a rename is in flight; refused while another delete is in flight; a `StorageException` returns `false`, the list still holds the square, flag cleared; a non-storage error is reported through `FlutterError.onError` and returns `false`; the flag is cleared after every outcome; deleting an unknown id succeeds (D9); a rename started while a delete is in flight is refused and writes nothing (D7).
- [ ] Implement `delete_saved_square.dart` following `rename_saved_square.dart` (same shape and error handling); add the delete-in-flight check to the rename flow.

### Task 3: The screen's confirmation (TDD)
- [ ] Red tests in `saved_squares_screen_delete_test.dart`: tapping a trash opens the dialog with the square's name in the title and Cancel focused; Cancel, Escape, a scrim tap and the back button call nothing and the row stays; confirm calls `onDelete` with that square once; both the wide trash and the phone overflow Delete work; trashes and the overflow Delete are disabled while the dialog is open and while the delete is pending (no second dialog); `onDelete == null` shows them disabled; a delete whose callback throws re-enables the trash; deleting the row being edited ends the edit; English LTR, Hebrew RTL, text scale 2.
- [ ] Implement in `saved_squares_screen.dart`: `onDelete`, `_confirming`, `_confirmDelete(square)` (reads nothing from `ref` after an await; checks `mounted`), `_row` passes `onDelete` (`null` while `_confirming`).

### Task 4: Route wiring and store-to-list test (TDD)
- [ ] Red test in `delete_saved_square_flow_test.dart` with a real route and the fake store: confirm removes the row and updates the counter ("2 of 100 saved"), the store no longer holds it; cancel leaves both; deleting the last square shows the empty state; a storage failure keeps the row; trash is disabled while a rename is being written (D7).
- [ ] Wire `onDelete` in `SavedSquaresRoute`.

### Task 5: Verification
- [ ] Per package, one at a time: `flutter analyze`, `dart format --set-exit-if-changed`, the new and touched tests, then the existing `saved/` and `settings/` tests and the `shared_ui` l10n tests, the golden tests if the screen's goldens exist (they are text-free rows, so none should change).
- [ ] Visual check on the host: the dialog over the Saved squares screen, dark and light, EN and HE, phone width, compared with `04-settings_delete-dialog_desktop_en_dark.png`.
- [ ] Phone (Galaxy A51, `-d <device id>`, physical device only): save a square, delete it from the trash (wide, landscape) and from the overflow (portrait); cancel leaves it; relaunch shows it gone; TalkBack reads the dialog and where focus lands after the row disappears.

### Task 6: Documentation
- [ ] The task file (status, ticked criteria, completion notes), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, Verification, Git State, Technical Decisions D1 to D9), a note in ZOD-DAT-006 if its text refers to delete.

## Acceptance mapping

- Criterion 1 (confirmation; cancel leaves the square): Task 3 tests (every dismissal path) and Task 4 cancel test.
- Criterion 2 (removed from list and storage): Task 2 (store and list) and Task 4 (screen shows it gone, store empty), phone relaunch check.

## Execution mode

Sequential, in this session (`executing-plans`). No subagent split: every task edits the same few files and Task 3 depends on Task 2's callback shape.

## Risks

- **Focus after the row disappears** (screen reader and keyboard): the dialog returns focus to the trash that is now gone. Checked on the phone with TalkBack; if focus is lost the fix is in the screen only (move focus to the page heading) and is a plan revision.
- **Hebrew copy** is new text; the owner reviews it at approval (D1).
- **Race with rename** is covered by D7 and tested.

## Open items for the owner

- Approve or change the dialog copy (D1) and the "no toast" choice (D3).
