# ZOD-DAT-009 Persist Anchor Dates with a Time-Zone Offset Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Status:** Implemented and verified on the host (2026-12-23). **Goal:** Prove DATA-4 end to end: a square saved with its anchor reopens with the same anchor instant and offset after a daylight-saving (DST) change and in a different device time zone, through the real storage and the real screen. Change production code only if a test finds a defect.

**Architecture:** The offset is already carried: `SquareConfig.anchor` is an `OffsetDateTime` (UTC instant + offset minutes, ISO-8601 with offset in JSON, ZOD-FND-012); `squareConfigFromState` saves it; `squareStateFromConfig` restores it without touching the device zone (ZOD-DAT-002, ZOD-DAT-005); the cells and the anchor field read the device zone at display time (ZOD-GAN-003, ZOD-SQR-002). This task adds tests across those layers and records the result. No new dependency.

**Tech Stack:** Dart, Flutter widget tests, drift/SQLite (`openSquareStore` on a temporary file), Riverpod 3.

**Task:** `docs/development/settings-persistence/ZOD-DAT-009-persist-anchor-dates-with-time-zone-offset.md`. **Spec:** DATA-4, NFR-A3. **Design:** none (data-integrity requirement).

## Scope

In: tests (storage, state mapping, app flow, backup), the mutation check, the records, the task file's result note and ticks.

Out: any behaviour change not forced by a failing test; the spiral and highlight restore (ZOD-DAT-005 D2); changing the time-zone rule (ZOD-GAN-003 decision of 2026-11-12); a phone run (open item O1).

## What the existing tests already cover, and what they miss

Covered: the offset survives JSON and the real SQLite store (+120 and −300, `drift_square_store_test.dart`); a file backup keeps it (`backup_file_test.dart`, +120); the mapper keeps +330 both ways; `open_saved_square_test.dart` opens a pre-built config after a fixed zone change and after a one-shift zone and checks `state.anchor`; `integration_test/storage_persistence_test.dart` survives a restart (+120, phone). `square_resume_zone_test.dart` covers the field and cells following a zone change while the app runs, with one moving zone.

Gaps, which are this task's scope:

1. **No save, then DST, then reopen.** `open_saved_square_test.dart` fixes `_now`, pre-builds the config, and its anchor (14 April) is after the shift. Nothing saves before a transition and reopens after it (criterion 1).
2. **The app-level DATA-4 tests never touch real storage.** They use `FakeSquareStore`, which holds `SquareConfig` objects and does not serialise. The offset's persisted form is never checked at the app level.
3. **Date-and-time mode after a zone change checks only `state.anchor`,** not what the field and the cells show.
4. **No ambiguous-hour anchor.** In the repeated autumn hour the same wall clock exists twice at two offsets; the anchor field's parser takes the first occurrence. If anything re-derived the anchor from its displayed text on load, the instant would silently move an hour. Nothing tests that it does not.
5. **No persisted-form check:** that a stored anchor is the text with an explicit offset, and that a stored anchor without one is refused, never read as device-local.

## Global Constraints

- Tests only, unless one fails for a real defect; then fix it test-first and record it as a finding.
- No literal copy or colour added to production code. Test files may use literals.
- Low-memory machine: run one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, from the package directory; the FVM launcher swallows exit codes, so read the output), and after an interruption run only what has not run.
- Do not stage the two untracked files `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart`.
- Public repo: no device ids in any record.

## Decisions

- **D1. What "the same anchor" means (settled; GAN-003 note of 2026-11-12, restated in the task file).** The saved instant **and** offset never change. What the screen shows depends on the mode:
  - **Dates mode:** the anchor's own calendar date (its wall clock at the saved offset), in every zone and after any DST change. Cells are the same dates.
  - **Date-and-time mode, DST passed in the same zone:** the field and the cells read the offset in force *at the anchor instant*, which a later "now" does not move, so the text and labels are identical to those at save time. Criterion 1 holds literally.
  - **Date-and-time mode, different zone:** the field shows `localWallClock(anchor.instant, newZone)` and the cells show the same instants in the new zone. Criterion 2 is read as "the original instant, shown correctly in the new zone". The old wall-clock text is **not** asserted there.
- **D2. Real storage in the app tests.** The new app-level tests use `openSquareStore(File(tmp))` (the pattern in `delete_all_data_test.dart`), not `FakeSquareStore`. "Reopen" is a second store opened on the same file and a fresh `ProviderScope`, which simulates a restart. A reopened file is read through `SquareConfig.fromJson`, the same path the app uses.
- **D3. One test zone with both clock changes.** The app tests need a zone with a spring gap and an autumn repeated hour. `DstTestZone` exists only in `feature_square/test/support/`, which another package's tests cannot import. The plan adds a small `apps/astro_mobile/test/saved/support/dst_zone.dart` with the same numbers (+120 until 2026-03-26T22:00Z, +180 until 2026-10-24T21:00Z, then +120) rather than exporting test code from a package.
- **D4. No fake red step.** The tests are expected to pass on the first run because the behaviour exists. In place of Red, each new test must **fail under at least one deliberate mutation** of production code (Task 5), and the mutation and the failing tests are recorded. A test that survives every mutation is rewritten or removed.
- **D5. A phone check is not part of the gate** (O1). The zone logic is pure Dart, the SQLite build is proven on the phone, and the real-zone adapter `DeviceTimeZone` was verified under ZOD-GAN-003.

## Files

- Create: `apps/astro_mobile/test/saved/support/dst_zone.dart` (D3).
- Create: `apps/astro_mobile/test/saved/anchor_persistence_test.dart` (the app-level scenarios, real store).
- Modify: `packages/shared_storage/test/drift_square_store_test.dart` (persisted form; ambiguous pair; missing offset).
- Modify: `apps/astro_mobile/test/backup/backup_file_test.dart` (the ambiguous pair and a half-hour offset through export and import).
- Modify: the DAT-009 task file (status, ticks, result note), `docs/development/TASKS.md`, `docs/PROGRESS.md`.
- No production file is expected to change.

## Tasks

### Task 1: Storage layer (`packages/shared_storage`)
- [ ] In `drift_square_store_test.dart` (real SQLite), add:
  - The stored JSON text for the anchor carries an explicit offset: save an anchor at +05:30 and read the row's `configJson` back; `anchor` is `"…+05:30"`, and at offset 0 it ends with `Z`.
  - An **ambiguous pair** round-trips as two different anchors: `2026-10-24T23:30` at +180 (first occurrence, instant 20:30Z) and at +120 (second, instant 21:30Z). Read both back: instants differ by one hour and offsets are kept.
  - Extreme offsets round-trip: `-1080` and `1080`, and a 45-minute offset (+05:45).
  - A row whose stored anchor has no offset (`"2026-04-15T03:30:00"`) is refused: `get` throws `StorageException` of kind `StorageFailureKind.corrupt`; `list` omits the row and `reported.single.kind == corrupt`. Insert the row through `db.into(db.savedSquares)` as the `insertBad` helper in the 'corrupt rows' group does, with `configJson` built from a valid `toJson()` map whose `anchor` is replaced by that string. The anchor is never read as device-local time.
- [ ] Run from `packages/shared_storage`: `.fvm/flutter_sdk/bin/flutter test test/drift_square_store_test.dart`. Expected: all pass (D4).

### Task 2: Backup (`apps/astro_mobile`)
- [ ] In `backup_file_test.dart`, build a file with the ambiguous pair and a +05:45 anchor, encode and decode, and assert instant and offset equality for each. Add a case where the file's anchor has no offset and expect the file's existing "invalid file" result, not a guessed zone.
- [ ] Run `.fvm/flutter_sdk/bin/flutter test test/backup/backup_file_test.dart` from `apps/astro_mobile`. Expected: pass.

### Task 3: App scenarios on a real store (`apps/astro_mobile`)
- [ ] Add `test/saved/support/dst_zone.dart` (D3) and `test/saved/anchor_persistence_test.dart`. A helper pumps the app on `/saved` with a temp-file store, `squareClockProvider` from a mutable holder, `squareTimeZoneProvider` from a mutable holder, and returns the container; "restart" closes the store, reopens the same file and pumps a fresh `ProviderScope`. Call `loadCellFonts()` in `setUpAll` as `open_saved_square_test.dart` does. Cell checks use a 15×15 square (cells 1, 2 and 225).
- [ ] **Criterion 1, both modes, DST passed in the same zone.** Zone `DstTestZone`. Set the clock to 2026-03-20 and the state to an anchor `2026-03-25 12:00` (date-and-time) or `2026-03-25` (dates), through the same setters the screen uses; save through the Save button; read the field text and the labels of cells 1, 2 and the last, as a record. Move the clock to 2026-04-02 (after the spring change), restart, open the square. Assert `state.anchor` equals the saved one (instant and offset), the field text and the cell labels equal the record. Repeat across the autumn change (save 2026-10-20, reopen 2026-10-28).
- [ ] **Criterion 2, different zone.** Save with `FixedOffsetTimeZone(330)`; restart with `FixedOffsetTimeZone(-300)` and with the DST zone. Besides comparing with the production helpers, assert one hard-coded literal so the test is not circular: the saved anchor `2026-04-14T22:00Z` at +330 (create it in date-and-time mode by typing `15/04/2026 03:30` under `FixedOffsetTimeZone(330)`, or through `setAnchor(OffsetDateTime(DateTime.utc(2026, 4, 14, 22), 330))`; the dates-mode text is a mode switch on the same restored anchor, not a second save) (field `15/04/2026` in dates mode) reads `14/04/2026 17:00` in date-and-time mode at −300 and `15/04/2026 01:00` in the DST zone (+180 in April). `state.anchor` equals the saved one (offset 330 kept). Dates mode: field text and cell labels equal the record. Date-and-time mode: field text is the format of `localWallClock(instant, newZone)`, and every checked cell label equals `squareCellLabel(...)` under the new zone for the same instants; the old text is not asserted (D1). The device zone is read through `squareTimeZoneProvider` only.
- [ ] **Ambiguous hour.** Zone `DstTestZone`, clock inside the second occurrence (2026-10-24T21:30Z, local 23:30 at +120). Press "Anchor to now" in date-and-time mode and save; the saved anchor is `21:30Z` at +120 (not the first occurrence). Restart and open. Assert `state.anchor` equals the saved one after the screen settles, then focus and unfocus the anchor field and assert it again (a commit of unchanged text must not re-parse). Concretely: tap the anchor `EditableText`, pump, unfocus it (`FocusManager.instance.primaryFocus!.unfocus()`), pump, and assert `state.anchor` is unchanged; repeat after submitting with `testTextInput.receiveAction(TextInputAction.done)`. Both paths end in `_commit`. **Spring gap:** in dates mode type `27/03/2026` (local 00:00 does not exist, so the anchor becomes the change instant, `anchorAtLocalMidnight`): `OffsetDateTime(DateTime.utc(2026, 3, 26, 22), 180)`. Save, restart, open, and assert `state.anchor` equals it; switch to date-and-time mode and assert the field reads `27/03/2026 01:00`. Never type 00:00 in date-and-time mode (it is refused as a skipped time).
- [ ] **The stored text.** After the save in the first scenario, read the stored row with a second store and assert the anchor string carries the offset, so the app-level path is proved to persist the offset and not a re-derived value.
- [ ] Run `.fvm/flutter_sdk/bin/flutter test test/saved/anchor_persistence_test.dart`. Expected: pass (D4).

### Task 4: Existing coverage left in place
- [ ] Do not change `open_saved_square_test.dart`; the new file complements it. Re-run `test/saved` one file at a time to confirm no interference (the new support file is local).

### Task 5: Mutation check (D4)
- [ ] For each mutation below, apply it in the working tree, run the named tests, record which fail, and revert it (`git diff` empty afterwards for production files):
  1. `squareStateFromConfig` rebuilds the anchor as `anchorAtInstant(config.anchor!.instant, zone)` (offset recomputed from the device zone at the anchor instant; the function takes no zone, so read `squareTimeZoneProvider` at its call site in `SquareController.load` for the mutation). In the same zone this gives the same offset, so it fails **only** the different-zone tests.
  1b. The same function takes the offset from the zone **at the current clock time** (`zone.offsetMinutesAt(clock())`, the real DST failure mode; read `squareClockProvider` and the zone at the call site). Expect: the criterion 1 tests (spring and autumn) fail. The ambiguous-hour test is caught by mutation 4 only (mutations 1 and 1b give +120 there, the saved offset).
  2. `OffsetDateTime.toIso8601String` always emits the UTC instant with `Z`. Expect: the storage, backup and app persisted-form tests fail.
  3. `parseStrictIso8601` accepts a string without an offset and takes it as UTC. Expect: the missing-offset storage and backup tests fail.
  4. `SquareAnchorField._commit` re-parses even when the text equals the canonical text. Expect: the ambiguous-hour test fails.
- [ ] Every new test must fail under at least one mutation; list the mapping in the task file's result note. A test that fails under none is strengthened or removed.

### Task 6: Records and verification
- [ ] Task file: status, tick both criteria with the test names, a result note (D1 reading of the criteria, the mutation mapping, what was not done: no phone run). `TASKS.md` status. `PROGRESS.md`: Current Task, Technical Decisions (D1, D2), Verification (commands, results, commit), Git State, Next Recommended Task.
- [ ] Run: `shared_storage` full suite; `apps/astro_mobile` `test/saved` and `test/backup` directories one file at a time; `flutter analyze` and `dart format` in both packages. The architecture tests are unaffected (no production or dependency change), so run `dart test test/architecture` only if a production file changed.
- [ ] Independent whole-branch review; commit, push, PR.
- [ ] Commit per task as `test(ZOD-DAT-009): …` (records as `docs(ZOD-DAT-009): …`) with the attribution lines; stage only this task's files, never the two untracked `ui016/ui017_preview.dart`.

## Risks

- **A test finds a real defect (the anchor moves on load or on commit).** That is the point of the ambiguous-hour case. Fix it test-first in `feature_square`, record it as a finding, and extend the plan with the fix before implementing.
- **The two criteria read literally can disagree with D1 in a different zone** (the field shows another wall-clock text in date-and-time mode). D1 is the settled owner decision; the result note states it.
- **The temp-file store in widget tests** needs real async: use `tester.runAsync` and close the store in `addTearDown`, as `delete_all_data_test.dart` does.
- **A test zone that mirrors real rules by hand could drift from them.** The zone only has to model a gap and a repeated hour; the real adapter is a separate, already verified unit.

## Execution mode

Sequential, native (`executing-plans`). No independent work worth a subagent: Tasks 1 to 3 are small test additions that share the same zone and fixtures.

## Open items for the owner

1. **O1: phone check.** Recommended: host only, as ZOD-DAT-006 did. If you want a phone run, it needs your approval of the install method (a side-by-side test app, never over `com.zodiann.app`) and a cold start of the app after changing the phone's time zone, because a running Dart VM may not pick up a zone change. A phone check would also change a phone setting you would have to restore.
2. **O2: reading of criterion 2** in date-and-time mode (D1: same instant, shown in the new zone). This is the existing decision of 2026-11-12; tell me if you want a different reading.

## Plan review

**Round 1 (independent, comprehensive): approve after corrections.** No product decision needed. Findings and what was done:
- **C1 (Critical)** the spring-gap scenario named an invalid instant (local 00:00 on 27 March does not exist in `DstTestZone`): applied; the scenario now types the date in dates mode and expects the change instant at +180, with the date-and-time field reading 01:00.
- **I1 (Important)** mutation 1 recomputes the offset at the anchor's own instant, so it cannot fail the same-zone DST tests: applied; mutation 1 is reworded as different-zone only, and mutation 1b (offset from the zone at the current clock time) covers the criterion 1 tests, with where to put the mutation.
- **I2 (Important)** the missing-offset result was imprecise: applied (`get` throws `corrupt`; `list` omits the row and reports `corrupt`; how the row is inserted).
- **I3 (Important)** the focus/commit step was not executable: applied (focus, unfocus, and `TextInputAction.done`).
- **M1 to M4 (Minor)** applied: `loadCellFonts()` and a concrete size; Dart literals for negative numbers; a commit step; one hard-coded literal so the field-text check is not circular.

**Round 2 (focused on `b773820..7f5b501`): approve after corrections.** C1, I2, I3 and M1 to M4 verified resolved; the literals and the spring-gap trace re-derived. New: **I1 (Important)** mutation 1b was said to fail the ambiguous-hour test, but it gives +120 there, the saved offset; only mutation 4 catches it: applied. **M1 (Minor)** how the literal anchor is created (date-and-time mode, not a typed date): applied. No open items beyond the two for the owner above.

## Implementation review

One independent whole-branch review (fresh reviewer): no Critical finding. **Important (fixed):** the date-and-time cell-label loop in the criterion 2 test compared `squareCellLabel` with itself; it now asserts hand-derived labels for cells 1, 2 and 225 in each zone. **Minor:** the teardown no longer lets a failed directory delete hide the test's failure (applied); the test zone maps the instant only, so "after the change" is carried by the anchors and by mutation 1b (recorded in the task file result); `settle()` uses short fixed waits on a real SQLite isolate and `storedText()` reads the database bytes (both accepted). No production defect was found. Mutation results: see the task file result and `docs/PROGRESS.md` Verification.
