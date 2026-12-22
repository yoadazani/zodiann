# ZOD-DAT-006 The 100-Squares Cap in Storage and a True Counter Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** (1) `SquareStore.save` refuses to add a 101st square, atomically, so no code path (the save flow now, the import of ZOD-DAT-008 later) can exceed 100. (2) The "N of 100 saved" counter shows the true number of stored rows, read from storage, and follows every save, delete and delete-all.

**Architecture:** (1) `shared_storage` gains the cap constant `maxSavedSquares` (100), a typed `SavedSquaresFullException`, and `SquareStore.count()`. `DriftSquareStore.save` runs "exists? count? insert" in one drift transaction. Replacing an existing id is always allowed. (2) The app's `savedSquaresCap` becomes a re-export of the storage constant (one source of truth). (3) The save flow reads `store.count()` before the dialog (so the user is not asked for a name and then refused) and treats `SavedSquaresFullException` from `save` as the authoritative "full" answer, replacing its second `list()` check. (4) A `savedSquaresCountProvider` reads `count()`, watching `savedSquaresProvider` so every existing invalidation (save, delete, rename, delete all) refreshes it with no new wiring; the screen's counter reads it.

**Tech Stack:** Dart, drift (transaction, `selectOnly` count), Riverpod 3, Flutter.

**Task:** `docs/development/settings-persistence/ZOD-DAT-006-implement-the-100-saved-squares-cap-and-live-counter.md`. **Spec:** DATA-2. **Design:** `design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` (the "7 of 100 saved" counter; unchanged visually).

## Scope

In: the storage-layer cap and `count()`, the typed exception, the save flow moved onto them, the counter's true count, tests at the store, flow and screen levels, a note for ZOD-DAT-008, records.

Out: the import itself and any batch/atomic `saveAll` (ZOD-DAT-008 decides; see D6); any visual change (the counter widget and its strings are unchanged); new user-facing copy (the existing `savedSaveCapTitle/Message/Ok` strings are reused); showing unreadable rows in the list (reported to the banner already, ZOD-NFR-014); a schema change (no migration: the cap is code, not a constraint).

## Global Constraints

- No literal text, colour or size in widgets; no new copy.
- `shared_storage` must not depend on the app or on Flutter UI; the app depends on the interface only.
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory; the FVM launcher swallows exit codes, so read the output), run only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, `-d <device id>`.

## Decisions

Product decisions (proposed; the owner can change them at approval):

- **D1. The cap counts every stored row,** readable or not. A damaged row still occupies one of the 100 slots, so "100 of 100" can appear above a list of 99 visible rows. The row is already reported to the storage banner (NFR-R1/NFR-014); this task adds no new explanation of it and does not delete it. Alternative (count only readable rows) was rejected: it is exactly the low-reading the task note says to fix.
- **D2. At 100 a new square is refused, a replace is not.** `save` of an id that already exists (rename, any future update) succeeds at 100; only a new id is refused. Nothing is ever evicted (DAT-002: no silent eviction).
- **D3. The message is the existing cap dialog** ("Saved squares are full", with the cap), shown by the save flow. No new copy.

Design decisions:

- **D4. A cap hit is not a storage failure.** `SavedSquaresFullException` is its own type, not a `StorageException`: it must not reach the storage banner (`_guard` reports every error it classifies) and callers must tell "full" from "broken" without inspecting kinds. `_guard` rethrows it untouched and unreported.
- **D5. Atomic check-and-insert.** `save` runs in `_db.transaction`: look up the id; if absent, `count(*)`; if `>= maxSavedSquares` return "refused", else insert. The transaction returns a result and the exception is thrown *outside* it (a throw inside could be wrapped by drift). drift serialises transactions on one database, so two concurrent saves at 99 yield exactly one success; a test proves it.
- **D6. Import (DAT-008) needs no new API from this task.** Every write goes through `save`, so the cap cannot be bypassed. DAT-008 chooses its own all-or-nothing behaviour (pre-check with `count()`, then `save` per square, or a batch method it adds with its own atomicity); a note is added to that task file.
- **D7. One constant.** `maxSavedSquares` lives in `shared_storage` and is exported; the app's `savedSquaresCap` becomes `const int savedSquaresCap = maxSavedSquares;` so existing call sites and tests are untouched.
- **D8. `count()` follows the interface contract of `list()`:** throws `StorageException` on failure, reported once by the store. The counter hides itself on a count error, like on a list error ("0 of 100" would read as "nothing saved").
- **D9. The counter provider derives from the list provider** (`ref.watch(savedSquaresProvider.future)` before `count()`), so any invalidation of the list refreshes the count. The two reads are not one snapshot; a change between them is corrected by the next invalidation, and both come from the same store on one isolate queue.

## Files

- Modify: `packages/shared_storage/lib/src/square_store.dart` (`maxSavedSquares`, `count()`, doc comment: the cap now lives here; `save` throws `SavedSquaresFullException`).
- Create: `packages/shared_storage/lib/src/saved_squares_full_exception.dart`.
- Modify: `packages/shared_storage/lib/src/drift_square_store.dart` (`count()`, transactional `save`, `_guard` passes the exception through).
- Modify: `packages/shared_storage/lib/shared_storage.dart` (exports).
- Modify: `apps/astro_mobile/lib/src/saved/saved_squares_provider.dart` (`savedSquaresCap` alias, `savedSquaresCountProvider`).
- Modify: `apps/astro_mobile/lib/src/saved/save_current_square.dart` (count-based pre-check; catch the exception from `save`; drop the second `list()` check; fix the doc comment about ZOD-DAT-006).
- Modify: `apps/astro_mobile/lib/src/saved/saved_squares_screen.dart` (counter from the count provider).
- Modify: both test `FakeSquareStore`s (`test/saved/fake_square_store.dart` enforces the cap and has `count()`, with a settable `unreadable` number to model hidden rows; `test/settings/support/fake_square_store.dart` gets `count()`).
- Tests: extend `packages/shared_storage/test/drift_square_store_test.dart`; extend `test/saved/save_current_square_test.dart`, `test/saved/saved_squares_screen_test.dart`, `test/saved/saved_squares_provider_test.dart`.
- Docs: DAT-006 task file (status, result), DAT-002 and DAT-008 task notes, `TASKS.md`, `PROGRESS.md`.

## Tasks

### Task 1: Storage layer (TDD, `packages/shared_storage`)
- [ ] Tests first in `drift_square_store_test.dart` (real SQLite): `count()` is 0 on empty, follows save/delete/deleteAll, and **includes a corrupt row that `list()` skips**; saving 100 new squares succeeds; the 101st new id throws `SavedSquaresFullException`, leaves exactly 100 rows, is **not** reported to the `reporter` and is not a `StorageException`; at 100, saving an existing id (replace) succeeds and the count stays 100; a corrupt row's id can be replaced at 100; with 99 stored, `Future.wait` of two saves yields one success, one `SavedSquaresFullException`, count 100; a failing write still throws `StorageException` and is reported (existing tests stay green).
- [ ] Run from `packages/shared_storage`: `.fvm/flutter_sdk/bin/flutter test test/drift_square_store_test.dart`. Expected: compile failure (`count`, the exception and the constant are undefined).
- [ ] Implement the constant, the exception (message includes the cap), `count()` (`selectOnly` with `countAll()`), the transactional `save`, the `_guard` pass-through, the exports. Re-run: all pass.
- [ ] `dart analyze` and `dart format` on the package.

### Task 2: Save flow and counter (TDD, `apps/astro_mobile`)
- [ ] Update the two fakes first (cap in the saved-squares fake, `count()` in both) so existing tests keep compiling.
- [ ] Tests first: (a) `save_current_square_test.dart`: with the store at 100 (also with 99 listed + 1 unreadable) pressing Save shows the cap message and no name dialog; with the store at 99 but `save` refusing (a concurrent writer) the name dialog opens, then the cap message shows, nothing is saved and no banner report; the pre-check reads `count()`, not `list()`; 99 still saves. (b) `saved_squares_provider_test.dart`: the count provider returns the store's count, not `list().length` (list 99 + 1 unreadable → 100), refreshes when `savedSquaresProvider` is invalidated, and is an error when `count()` throws. (c) `saved_squares_screen_test.dart`: the counter reads the true count ("100 of 100 saved" over 99 rows), hides on a count error, and a delete or a save through the existing flows changes it (route-level, real fake store).
- [ ] Run each file with `.fvm/flutter_sdk/bin/flutter test <file>` from `apps/astro_mobile`; expected failures: compile errors then the counter assertions.
- [ ] Implement the alias, the provider, the flow change and the screen change. Re-run; then the whole `test/saved` and `test/settings` directories one at a time.
- [ ] `flutter analyze` and `dart format` for both packages; `fvm dart run melos run l10n:check` is not needed (no ARB change).

### Task 3: Records and verification
- [ ] Notes: DAT-006 (result, decisions D1 to D9, what DAT-008 must do), DAT-008 ("the store refuses a 101st square with `SavedSquaresFullException`; pre-check with `count()` for a clear all-or-nothing message"), DAT-002 (the note is done). Tick both DAT-006 criteria only with evidence: criterion 1 by the count tests and the screen test; criterion 2 by the storage-level tests (the import itself is DAT-008, whose own criterion stays open).
- [ ] Host visual check of the Saved squares screen is not required (no visual change); run the full `apps/astro_mobile` and `shared_storage` suites for regressions, one package at a time.
- [ ] Phone check: the storage change runs on the same drift/SQLite build already verified on the phone. Proposed: add a cap case to `integration_test/storage_persistence_test.dart` and run it on the phone **only if the owner approves how it is installed** (the device rules forbid overwriting the app); otherwise record "host only" like other storage-only tasks. See Open items.
- [ ] PROGRESS (Current Task, Technical Decisions, Verification with commands and the commit, Git State), `TASKS.md` status; commit, push, PR.

## Risks

- `_db.transaction` with `createInBackground`: confirmed by the concurrency test; if drift wraps or reorders, the test fails first.
- A test double that does not enforce the cap would hide a flow bug: the saved-squares fake enforces it and a storage test pins the real behaviour.
- The count and the list can differ by design (D1); a reader of the screen may wonder why "100 of 100" shows 99 rows. Accepted, documented, owner can ask for an explanation line later.

## Execution mode

Sequential, native (`executing-plans`). No independent work: Task 2 depends on Task 1's interface.

## Open items for the owner

1. D1: unreadable rows count toward the 100 (recommended). 
2. Phone check: run the integration test on the phone (needs your approval of the install method) or record host only (recommended for a Low, storage-only task whose SQLite build is already proven on the phone).
