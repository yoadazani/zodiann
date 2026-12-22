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
- **D7. Delete and rename never overlap** (the hazard noted in DAT-003: `SquareStore.save` is an upsert, so a rename that lands after a delete would recreate the square). The dialog is modal, so a rename cannot *start* while it is open; the remaining windows are closed in the flows: delete is refused while `renameInFlightProvider` is set, and the rename flow is refused while the delete flag is set (one added condition at the top of `_run` in `rename_saved_square.dart`). The route also passes `onDelete: null` while a rename is being written (the same `renaming` flag it already reads). A rename Save refused because a delete is in flight returns `false`, so the edit stays open (the existing contract).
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
- [ ] Write the four keys in `app_en.arb` and `app_he.arb`, each English key with its `@key` description (`required-resource-attributes: true`; `savedDeleteDialogTitle` has the `name` placeholder). Extend `packages/shared_ui/test/l10n/saved_squares_test.dart` first (English and Hebrew strings; the Hebrew title asserts the name sits inside the quotes after placeholder substitution).
- [ ] From `packages/shared_ui`: `.fvm/flutter_sdk/bin/flutter test test/l10n/saved_squares_test.dart`. Expected before generation: compile failure, the getters are undefined.
- [ ] `.fvm/flutter_sdk/bin/flutter gen-l10n` (generated `zodiann_localizations*.dart` are tracked), then `fvm dart run melos run l10n:check`. Expected: exit 0; the test now passes. (The FVM launcher swallows exit codes, so check the output, not only `$?`.) Hebrew copy follows the existing Hebrew style (plural-addressed verbs, as `savedSaveCapMessage`); the translation decision of ZOD-L10-013 is respected (no square name translated).

### Task 2: The delete flow (TDD)
- [ ] Fake store: implement `delete` (remove by id, record in `deleted`, honour `deleteGate`, `deleteError`, `deleteFailure`).
- [ ] Red tests in `delete_saved_square_test.dart`: deletes the id and reloads the list (list read again, row gone); returns `true`; no store bound returns `false`; refused (`false`, no write) while a rename is in flight; refused while another delete is in flight; a `StorageException` returns `false`, the list still holds the square, flag cleared; a non-storage error is reported through `FlutterError.onError` and returns `false`; the flag is cleared after every outcome; deleting an unknown id succeeds (D9); a rename started while a delete is in flight is refused and writes nothing (D7).
- [ ] Implement `delete_saved_square.dart` following `rename_saved_square.dart` (same shape and error handling); add the delete-in-flight check to the rename flow.

### Task 3: The screen's confirmation (TDD)
- [ ] Red tests in `saved_squares_screen_delete_test.dart`: tapping a trash opens the dialog with the square's name in the title and Cancel focused; Cancel, Escape, a scrim tap and the back button call nothing and the row stays; confirm calls `onDelete` with that square once; both the wide trash and the phone overflow Delete work; trashes and the overflow Delete are disabled while the dialog is open and while the delete is pending (no second dialog); `onDelete == null` shows them disabled; a delete whose callback throws re-enables the trash; deleting the row being edited ends the edit; English LTR, Hebrew RTL, text scale 2.
- [ ] More red tests: a square named with about 80 characters and no spaces, in English and Hebrew, at text scale 2 on a phone-width surface: `tester.takeException()` is null, the title wraps, Cancel and Delete are reachable. If the shared dialog overflows, stop and ask the owner (changing the dialog is out of this plan's scope). The screen leaves the tree (a different widget is pumped) while the dialog is open and then the dialog is confirmed: no exception. The screen leaves the tree while `deleteGate` is pending: no `setState`-after-dispose error.
- [ ] Implement in `saved_squares_screen.dart`: `onDelete`, `_confirming`, `_confirmDelete(square)` (reads nothing from `ref` after an await; checks `mounted`), `_row` passes `onDelete` (`null` while `_confirming`).

### Task 4: Route wiring and store-to-list test (TDD)
- [ ] Red test in `delete_saved_square_flow_test.dart` with a real route and the fake store: confirm removes the row and updates the counter ("2 of 100 saved"), the store no longer holds it; cancel leaves both; deleting the last square shows the empty state; a storage failure keeps the row; trash is disabled while a rename is being written (D7).
- [ ] Wire `onDelete` in `SavedSquaresRoute`.

### Task 5: Verification
- [ ] Per package, one at a time, from the package directory with `.fvm/flutter_sdk/bin/flutter` (expected: exit 0 and no failures): in `apps/astro_mobile`: `flutter analyze`; `dart format --set-exit-if-changed lib test`; the three new test files plus `rename_saved_square_test.dart`, `rename_saved_square_flow_test.dart`, `saved_squares_screen_test.dart`; then `flutter test test/saved test/settings`. In `packages/shared_ui`: analyze, format, `flutter test test/l10n`. Then `fvm dart run melos run lint` (exit 0). Golden tests are run if the screen has goldens (the rows carry no new text, so none should change).
- [ ] Visual check on the host: the dialog over the Saved squares screen, dark and light, EN and HE, phone width, compared with `04-settings_delete-dialog_desktop_en_dark.png`.
- [ ] Phone (Galaxy A51, `-d <device id>`, physical device only): save a square, delete it from the trash (wide, landscape) and from the overflow (portrait); cancel leaves it; relaunch shows it gone; TalkBack reads the dialog and where focus lands after the row disappears.

### Task 6: Documentation
- [ ] Stage by explicit path only (the untracked `tool/ui016_preview.dart` and `tool/ui017_preview.dart` are not part of this task). The task file (status, ticked criteria, completion notes), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, Verification, Git State, Technical Decisions D1 to D10), a note in ZOD-DAT-006 if its text refers to delete.

## Acceptance mapping

- Criterion 1 (confirmation; cancel leaves the square): Task 3 tests (every dismissal path) and Task 4 cancel test.
- Criterion 2 (removed from list and storage): Task 2 (store and list) and Task 4 (screen shows it gone, store empty) against the fake store; the real `DriftSquareStore.delete` is covered by `packages/shared_storage/test/drift_square_store_test.dart`; the phone relaunch is the end-to-end proof.

## Execution mode

Sequential, in this session (`executing-plans`). No subagent split: every task edits the same few files and Task 3 depends on Task 2's callback shape.

## Risks

- **Focus after the row disappears** (screen reader and keyboard): the dialog returns focus to the trash that is now gone. Checked on the phone with TalkBack; if focus is lost the fix is in the screen only (move focus to the page heading) and is a plan revision.
- **Hebrew copy** is new text; the owner reviews it at approval (D1).
- **Race with rename** is covered by D7 and tested.

## Open items for the owner

- Approve or change the dialog copy (D1) and the "no toast" choice (D3).

## Plan review

**Round 1 (verdict: approve after corrections; no Critical).**
- I1 (Important): concrete l10n and verification commands. Applied (Task 1, Task 5).
- I2 (Important): long unbroken name in the dialog title. Applied as a Task 3 test; a dialog overflow would go to the owner, not be fixed here.
- I3 (Important): screen disposed during the dialog or a pending delete; refused rename returns `false`. Applied (Task 3, D7).
- M1 (D1 to D10), M2 (real-store test named), M3 (Hebrew quotes assertion; owner reviews visual order), M4 (explicit staging). Applied.
- Needs user decision: none beyond D1 and D3.

**Round 2 (focused on `c1ea884..4e9ae84`; verdict: approve).** No Critical, Important or Minor findings; I1 to I3 and M1 to M4 confirmed resolved. Open items: the owner's decision on D1 (dialog copy, Hebrew) and D3 (no toast).

## Implementation record

Changes from the approved plan, all decided with the owner on 2026-12-22:

- **Long names (plan risk I2 happened).** An 80-character unbroken name made the dialog about 1,295 px tall in a 900 px window (text scale 2, 360 px wide), with Cancel and Delete out of reach. The owner chose to shorten the name in the dialog title only: at most 28 code points and an ellipsis (32 and 40 still overflowed with the widest letters). The shared dialog is unchanged; the row shows the full name.
- **Bidi isolates in the screen, not the ARB.** The name is wrapped in U+2068 and U+2069 by the screen (written as escapes). Putting them in the ARB made the generator write raw control characters into the generated Dart, which the analyzer flags. The ARB keeps a plain `{name}`; the Hebrew title was checked on the phone.
- **Test counts:** the long-name group asserts the shortened title and that both buttons are inside the window in English and Hebrew; a 28-character name is shown whole and a 29-character one is cut.
- The delete and rename flows import each other's in-flight provider (a Dart import cycle between two files in the same folder; it compiles and analyzes clean).

Independent review: no Critical, no Important, five Minor; the reflow of the route's doc comment was applied, the rest accepted (see `docs/PROGRESS.md` Verification).
