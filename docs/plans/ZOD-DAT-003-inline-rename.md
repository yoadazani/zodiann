# ZOD-DAT-003 Inline Rename Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Tapping the pencil on a Saved squares row turns the name into a focused text field with a primary Save button in place of Open; saving stores the new name (and a new `updatedAt`) in the square's `SquareConfig` and leaves edit mode. The same edit works on the phone layout.

**Architecture:** (1) `gann_core` gets `SquareConfig.renamed(name, updatedAt)`, so no caller copies every field by hand. (2) `shared_ui`'s `ZodiannTextField` gets an `inline` option (label hidden but still announced, 36 px box) to match the design's rename input. (3) The app layer gets a rename flow provider (`renameSavedSquareProvider`: trim, skip when unchanged, `store.save`, refresh the list), a `SavedSquareNameEditor` widget, edit-mode props on `SavedSquareRow`, and one `_editingId` in `SavedSquaresScreen`. `SavedSquaresRoute` wires the flow, as it does for Save and Open.

**Tech Stack:** Flutter / Dart, Riverpod 3, `gann_core`, `shared_storage` (`SquareStore`), `shared_ui` (`ZodiannTextField`, `ZodiannButton`).

**Task:** `docs/development/settings-persistence/ZOD-DAT-003-implement-inline-rename.md`. **Spec:** UC10, MASTER §9, DATA-1. **Design:** `design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` (third row) and `_source/saved.html` (`.item .input.focus`: height 36, margin-bottom 4, max-width 380; the row's button becomes `btn sm primary` with the `check` icon and "Save"; the pencil and trash stay).

## Scope

In: the three pieces above, wide and phone layouts, tests, the visual check against the reference, the device check.

Out: delete (DAT-004), the storage-layer cap (DAT-006), a name length limit (the Save dialog has none either), the Hebrew polish of strings beyond reuse, an "unsaved edit" prompt.

## Global Constraints

- No literal text, colour or size in widgets. **No new ARB key:** the editor reuses `savedSaveConfirm` ("Save" / "שמירה"), `savedSaveCancel`, `savedSaveNameLabel` ("Name"; with the square's name appended it is the field's screen-reader label, distinct from the pencil's "Rename <name>") and `savedSaveNameRequired` (the blank-name error). Update those four keys' `@description`s in `packages/shared_ui/lib/l10n/app_en.arb` to say they are shared with rename, regenerate the committed `zodiann_localizations*.dart` (`cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter gen-l10n`), check that only dartdoc lines changed, and run `test/l10n/` (Task 4).
- Feature packages never import the app layer; the flow and widgets live in `apps/astro_mobile/lib/src/saved/`.
- Every interactive element works in English LTR and Hebrew RTL, dark and light, at text scale 1 and 2.
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory), run only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, `-d <device id>`.

## Decisions

Product decisions:

- **D1. Saving sets `updatedAt` to now.** The renamed row therefore moves to the top of the list after the refresh. The value is clamped so it never precedes the square's current `updatedAt` (`SquareConfig` rejects `updatedAt < createdAt`; a backwards clock must not throw).
- **D2. `ZodiannTextField` gets `inline`** (a backward-compatible option on the ZOD-UI-005 component), not a private one-off input.
- **D3. Phone uses the same inline edit.** While editing, the ⋮ menu is replaced by a full-width row under the meta line: Cancel (quiet) and Save (primary).

Design decisions:

- **D4. Editing state is the screen's.** `SavedSquaresScreen` becomes a `ConsumerStatefulWidget` holding `String? _editingId`; at most one row edits at a time. Pressing another row's pencil moves the edit there (the first draft is discarded). The row is `editing` when `square.id == _editingId`; every row is keyed `ValueKey(square.id)` so edit state follows the square when a refresh reorders the list; `editing` is computed as `_editingId == square.id`, and a stale id (not in the list) is cleared by a post-frame callback, never by `setState` in `build`.
- **D5. Starting and leaving.** Wide: the pencil starts the edit; while editing it cancels (toggle). The pencil and trash stay while editing, as in the reference (`saved.html:53-55`); the task text's "in place of the row's usual Open/rename/delete icons" is read as Open being replaced, as the reference shows (D10). Escape cancels in both layouts, wherever focus is inside the editing row (field, Save, Cancel); Enter in the field saves. Cancel restores the stored name (no write). Focus is requested on entering edit mode and the whole name is selected.
- **D6. Validation.** The trimmed name is saved. Blank (empty or spaces) keeps the editor open with `savedSaveNameRequired` under the field; typing clears the error. A trimmed name equal to the stored one leaves edit mode with **no write** and no `updatedAt` change.
- **D7. Failure.** A `StorageException` leaves edit mode open with the typed text (the store has already reported to the storage banner and changed nothing). Any other error is reported like the save flow's (`FlutterError.reportError`) and also leaves the editor open.
- **D8. One save at a time.** While a rename write is in flight the Save button is disabled and a second Enter does nothing (per-flow guard like `saveInFlightProvider`).
- **D9. The pencil and ⋮'s Rename are disabled when no store is bound** (the route passes `onRename: null`), as Save already is.
- **D10. Pencil and trash stay while editing, as in the reference.** On the wide layout the pencil cancels the edit and Escape cancels from anywhere in the row; the trash stays visible.
- **D11. Edit-state rules found in review.** A finished save closes only its own edit (the user may have moved the edit to another row meanwhile); cancel (pencil, Escape) is refused while the name is being written; a list in error state does not clear an edit (only a loaded list that lacks the id does); the flow waits for the reloaded list before the editor closes, so the old name is never shown after it.

## Task 1: `SquareConfig.renamed` (TDD)

**Files:** Modify `packages/gann_core/lib/src/model/square_config.dart`; Test `packages/gann_core/test/model/square_config_test.dart` (use the existing file for the model; add a group).

**Interfaces:** Produces `SquareConfig renamed(String name, DateTime updatedAt)`: a new config equal to this one in every field except `name` and `updatedAt`; validates through the constructor (so a blank name or non-UTC time throws `ArgumentError`, as today).

- [ ] Tests (red first): `renamed('New', t)` keeps `id`, `mode`, `anchor` (instant and offset), `stepHours`, `size`, `spiralStart`, `spiralRotation`, `highlights` (equal list), `createdAt`; changes `name` and `updatedAt`; the original is untouched; `renamed('', t)` throws `ArgumentError`; a non-UTC `updatedAt` throws; `renamed('   ', t)` is accepted by the model (it rejects only an empty name), which is why the flow validates; a Numbers square (no anchor) and a Dates square both work. Run `cd packages/gann_core && ../../.fvm/flutter_sdk/bin/dart test test/model/square_config_test.dart`: FAIL (no method).
- [ ] Implement by calling the constructor with the current fields. Run again: PASS.
- [ ] Commit `feat(ZOD-DAT-003): add SquareConfig.renamed`.

## Task 2: `ZodiannTextField.inline` (TDD)

**Files:** Modify `packages/shared_ui/lib/src/widgets/zodiann_text_field.dart`, `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (new `ZodiannSize.inlineField = 36.0`, doc: the in-row rename input, `saved.html` `.item .input.focus`); Test `packages/shared_ui/test/widgets/text_field_test.dart` and the token table in `packages/shared_ui/test/theme/dimensions_test.dart` (add `inlineField` = 36). The label of an inline field is the caller's to make specific (callers pass a label that names the subject).

**Interfaces:** Produces the named parameter `bool inline = false` (docs on the field). When `true`: the visible label and the gap under it are not built; the box's minimum height is `ZodiannSize.inlineField`; the semantics node still carries `label`; a tap on nothing else changes. Focus, error, halo, RTL and the surrogate sanitizer are unchanged. The error row, when present, still shows under the box.

- [ ] Tests (red first): with `inline: true` no `Text(label)` is in the tree but `tester.getSemantics(find.byType(ZodiannTextField))` has the label; the box height is 36 (`inputBoxKey`) versus 40 by default; focus still shows the accent border and halo; an `errorText` still shows its row and the danger border; Hebrew RTL keeps start alignment. Run `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter test test/widgets/text_field_test.dart`: FAIL.
- [ ] Implement. Run that file and `text_field_sheet_test.dart`: PASS (no change to the default look).
- [ ] Commit `feat(ZOD-DAT-003): add the inline option to ZodiannTextField`.

## Task 3: The rename flow (TDD)

**Files:** Create `apps/astro_mobile/lib/src/saved/rename_saved_square.dart`; Test `apps/astro_mobile/test/saved/rename_saved_square_test.dart`; Modify `test/saved/fake_square_store.dart`: add `Object? saveError` (any object thrown by `save()`) and `Completer<void>? saveGate` (awaited inside `save()` before it writes). The fake already upserts by id and inserts at index 0; keep that, and make `list()` sort `updatedAt` descending then `id` ascending like the real store (`drift_square_store.dart:28`).

**Interfaces:** Consumes `squareStoreProvider`, `squareClockProvider` (`feature_square`), `savedSquaresProvider`, `SquareConfig.renamed`. Produces `final Provider<Future<bool> Function(SquareConfig square, String name)> renameSavedSquareProvider` and `final NotifierProvider<RenameInFlight, bool> renameInFlightProvider`. The function returns `true` when the edit should close (saved, or unchanged) and `false` when it should stay open (blank name, no store, a write already in flight, a failure).

- [ ] Tests (red first), with `FakeSquareStore` and a fixed clock: (1) a new name saves `square.renamed(trimmed, now)` once and invalidates the list (a second `list()` call is seen); returns `true`; (2) `"  Spring  "` saves `Spring`; (3) a trimmed name equal to `square.name` returns `true` and saves nothing; (4) `''` and `'   '` return `false`, save nothing; (5) `StorageException` from `save` returns `false` and does not rethrow; (6) a non-storage error is reported through `FlutterError.onError` and returns `false`; (7) no store bound returns `false`; (8) a clock before `square.updatedAt` saves with `updatedAt == square.updatedAt`; (9) while one rename is awaiting, a second call returns `false` and saves nothing, and the in-flight flag is `false` again afterwards in every outcome. Run `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter test test/saved/rename_saved_square_test.dart`: FAIL.
- [ ] Implement, following `save_current_square.dart`'s structure (guard, `try`/`on StorageException`/`on Object`, `finally`). Run: PASS.
- [ ] Commit `feat(ZOD-DAT-003): add the rename flow`.

## Task 4: The editor and the row's edit mode (TDD)

**Files:** Create `apps/astro_mobile/lib/src/saved/saved_square_name_editor.dart`; Modify `saved_square_row.dart`; Test `test/saved/saved_square_name_editor_test.dart`, extend `test/saved/saved_square_row_test.dart`; run `packages/shared_ui/test/l10n/` for the ARB description change.

**Interfaces (the row owns the edit state, because its Save buttons sit outside the name column):** `SavedSquareRow` becomes a `ConsumerStatefulWidget`. When `editing` turns true its state creates a `TextEditingController` (text = the name, fully selected), a `FocusNode` and a blank-error flag, and disposes them when `editing` turns false or the row is disposed; a cancelled draft is therefore never kept. One method `_submit()` does everything: it reads the text, shows `savedSaveNameRequired` and returns when blank, otherwise awaits `onRenameSubmit(text)`. Enter in the field, the wide Save button and the phone Save button all call it. New props: `bool editing = false`, `bool saving = false`, `Future<bool> Function(String name)? onRenameSubmit`, `VoidCallback? onRenameCancel`; `onRename` keeps its meaning (start, and toggle-cancel on the wide pencil while editing). `SavedSquareNameEditor({Key? key, required TextEditingController controller, required FocusNode focusNode, required String label, String? errorText, ValueChanged<String>? onChanged, required VoidCallback onSubmit})` is a stateless view: an `inline` `ZodiannTextField` (`label` is `savedSaveNameLabel` plus the square's name, for the screen reader, `autofocus`, `textInputAction.done`), width limited to 380 (`saved.html`). The editing part of the row (field, Save, Cancel) sits in one `CallbackShortcuts` for Escape (`onRenameCancel`), so Escape works wherever focus is in it.

Row behaviour: **wide, editing:** the name text is the editor; the Open button is replaced by the primary small `ZodiannButton` (`ZodiannIcons.check`, `savedSaveConfirm`, disabled while `saving`); pencil and trash stay; Updated is unchanged. **Phone, editing:** the ⋮ button is not shown; under the meta a full-width row holds Cancel (quiet, `savedSaveCancel`) and Save (primary). Not editing: unchanged.

- [ ] Tests (red first): (1) wide editing shows the editor with the stored name selected and focused, a Save button (check icon) and no Open button, pencil and trash still present; (2) typing then Save calls `onRenameSubmit` with the typed text; (3) a blank value shows `Enter a name.` and does not call `onRenameSubmit`; typing clears it; (4) Enter submits; Escape calls `onRenameCancel` with focus in the field **and with focus on the Save button** (and, on the phone, on Cancel); (5) while `saving` Save is disabled (`onPressed == null`); (6) the wide pencil, while editing, calls `onRename`; (7) phone editing shows Cancel and Save under the meta and no ⋮; Cancel calls `onRenameCancel`; (8) Hebrew: the editor text aligns to the start, the Save button is on the mirrored side, no overflow; (9) layout: no overflow, and the Save, Cancel and pencil hit targets are at least `ZodiannSize.minTouchTarget` (44) at widths 360 and 1200, English and Hebrew, text scale 1 and 2, with a 60-character name; the drawn input is 36 and the drawn small Save 32 high (the design's `btn sm`); (10) leaving and re-entering edit mode starts from the stored name again; (11) the field's semantics label is "Name <square name>", not the pencil's label; (12) Escape does nothing while `saving`. Run the two files: FAIL.
- [ ] Implement. Run the two files: PASS; then `test/saved/` and `packages/shared_ui/test/l10n/`: PASS.
- [ ] Commit `feat(ZOD-DAT-003): inline name editor on the saved square row`.

## Task 5: Screen state and route wiring (TDD)

**Files:** Modify `saved_squares_screen.dart`, `saved_squares_route.dart`; Test extend `saved_squares_screen_test.dart`; Create `test/saved/rename_saved_square_flow_test.dart` (through the app, like `open_saved_square_test.dart`).

**Interfaces:** `SavedSquaresScreen` gains `Future<bool> Function(SquareConfig square, String name)? onRename` (null disables every pencil and the phone's Rename item, D9) and `bool renaming = false` (passed to the editing row as `saving`), and keeps `_editingId` (D4). Every row is keyed `ValueKey(square.id)`. For the editing row it passes `editing: true`, `saving: renaming`, `onRename: () => setState(() => _editingId = null)`, `onRenameCancel` the same, and `onRenameSubmit: (name) async { final ok = await onRename!(square, name); if (ok && mounted) setState(() => _editingId = null); return ok; }`. Other rows' `onRename` sets `_editingId` to their id. `SavedSquaresRoute` passes `onRename: hasStore ? ref.read(renameSavedSquareProvider) : null` and `renaming: ref.watch(renameInFlightProvider)`.

- [ ] Tests (red first): (1) pencil on a row shows the editor on that row only; pencil on a second row moves the editor and drops the first draft; (2) Save with a new name calls `onRename` with that row's `SquareConfig` and the name, closes the editor on `true`, keeps it open on `false`; (3) Escape closes it; (4) a list refresh without the editing id clears the state with no `setState`-in-build error; after the renamed row moves to the top the editor is closed and no other row shows one (keys); (5) `onRename: null`: pencils and the phone's Rename item are disabled. **Through the app** with `FakeSquareStore`: rename "Teaching example", then the list shows the new name at the top (the fake clock is later than every fixture's `updatedAt`, asserted) with "Updated" = the fake clock's date, the store holds the new name and an unchanged `createdAt`, `mode`, `anchor`, `size`, `highlights`; then Open on that row loads the Square screen with the same mode, size and anchor as before the rename; Hebrew run: same flow, no overflow. Run the two files: FAIL.
- [ ] Implement. Run the two files, then all of `test/saved/` and `test/settings/`: PASS.
- [ ] Commit `feat(ZOD-DAT-003): rename a saved square inline`.

## Task 6: Visual and device checks

- [ ] Render the editing row with the preview tool pattern (`apps/astro_mobile/tool/ui0NN_preview.dart` with a number not already used; never stage it, and leave the untracked `ui016` and `ui017` files alone) at 1440 px, English dark, and compare with the third row of `03-saved-squares_desktop_en_dark.png`: input 36 px, max 380, white (accent) border with halo, Save with check, pencil and trash after it, Updated unchanged. Also Hebrew dark, English light, and the phone layout. Record the differences.
- [x] On the physical phone (installed app untouched; run with `-d <device id>`; never uninstall): save a square, rename it from ⋮, confirm the row moves to the top with the new name, relaunch the app and confirm the name persisted, rename again to a blank name and see the error, then cancel. Record the result.

## Task 7: Verification and documentation

- [ ] One package at a time: `gann_core`, `shared_ui`, `feature_square` (untouched, run only if a test file changed), `astro_mobile`: tests; `dart analyze`/`flutter analyze` per package; `dart format --set-exit-code`. Record commands, exit codes and counts.
- [ ] Update the task file (status, both criteria ticked with evidence), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, Completed Tasks, Verification, Git State, Technical Decisions D1 to D9).
- [ ] Independent whole-branch review (fresh reviewer); fix Critical and Important findings test-first.
- [ ] Commit, push, PR; record the PR link in a follow-up docs commit.

## Execution mode

Sequential, native (`executing-plans`). Task 4 depends on Task 2's `inline` and Task 5 on Tasks 3 and 4; Tasks 1 and 2 touch different packages but are small, so parallelism buys nothing.

## Risks

- `inline` is a change to a shared component (UI-005): its default rendering must not change (the existing field and sheet tests guard it).
- The drawn input (36) and small Save (32) are below 44 high, as in the design; every `ZodiannPressable` has a 44 px hit slot, so touch targets still meet the minimum (tested in Task 4). The phone's full-width Cancel and Save are for layout, not touch size.
- Renaming moves the row to the top (D1): a user editing the third row sees it jump after Save. This is by design.
- `save()` is an upsert: a rename of a square deleted in the meantime would recreate it. Not reachable today (one UI, the list is reloaded per visit); DAT-004 must keep it that way or add a `get` check.

## Open items

- None. The task text says Save replaces "the row's usual Open/rename/delete icons"; the reference replaces only Open and keeps the pencil and trash; the design is followed (D10).

## Plan review

### Round 1

Verdict: one item for the product owner (N1, settled as D10). No Critical findings.

| ID | Severity | Finding | Done |
|----|----------|---------|------|
| I1 | Important | Save buttons could not read the editor's text or show the blank error | Applied: the row owns controller, focus and error; the editor is a stateless view; one `_submit()` |
| I2 | Important | The 36 px touch-target claim was wrong (hit slots are 44; drawn Save is 32) | Applied: test (9) asserts 44; Risks rewritten |
| I3 | Important | `FakeSquareStore` could not throw other errors or hold a save open | Applied: `saveError`, `saveGate`, real-store ordering |
| I4 | Important | The in-flight flag never reached the row; submit closure unfinished | Applied: `renaming` prop and the full closure |
| I5 | Important | Rows unkeyed; stale-id clearing unspecified | Applied: `ValueKey(square.id)`, post-frame clearing, test (4) |
| I6 | Important | Wrong ARB path; generated files not regenerated | Applied: full path, `gen-l10n`, l10n tests |
| I7 | Important | Escape only caught inside the field | Applied: one `CallbackShortcuts` over the editing row, test with focus on Save |
| M1 to M6 | Minor | Dimensions test table; task-file Notes; `renamed('   ')` test; preview file naming; per-row label; commands fine | Applied (M5: label names the square; M6: no change) |
| N1 | Needs user decision | Pencil as cancel versus the task text | Settled as D10 |

Round 2 was not needed: N1 changed no scope.

## Implementation record

- Commits: `SquareConfig.renamed`; the `inline` option of `ZodiannTextField` (token `ZodiannSize.inlineField`); the rename flow (`renameSavedSquareProvider`, `renameInFlightProvider`); the editor and the row's edit mode; the screen and route wiring; a row-height fix (the editing row is 97 px high like the reference, so the gap below the input is its own 4 px margin only); review fixes (D11, the field's own label, the flow awaiting the reload).
- The editor is a stateless view; the row owns the draft (a controller, a focus node and the blank flag), as the plan's review required.
- Visual check against `03-saved-squares_desktop_en_dark.png`: input 36 px high and no wider than 380, primary Save with the check icon in place of Open (79 px wide, "Updated" shifts left as in the reference), pencil and trash kept, editing row 97 px. English dark, Hebrew dark, English light and the phone layout were rendered and compared. The trash looks dimmed in a render because delete is not wired until ZOD-DAT-004.
- Phone check (2026-12-22; Samsung Galaxy A51 SM-A515F, Android 13, API 33, arm64, `-d <device id>`; side-by-side `com.zodiann.app.devicetest` debug build, production app not on the phone and untouched; rotation restored afterwards): passed for the phone layout in Hebrew: edit opens focused with the name selected; Cancel restores; empty and whitespace-only names show the error and write nothing; an unchanged name closes without a write; a changed name is stored with a later `updated_at`, moves to the top and survives a relaunch; in landscape the wide row shows Save, pencil and trash and the pencil cancels. Escape could not be checked: injected Escape events did not reach Flutter on that phone (the drawer's own Escape did not react either), so it rests on the host widget tests.
- Independent whole-branch review (fresh reviewer): no Critical findings; one Important (a finished save could close another row's editor) and four Minor, all applied; the docs finding is this record.
- Verification results are in `docs/PROGRESS.md` (Verification, ZOD-DAT-003).
