# ZOD-DAT-007 Last-Screen-State Persistence Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Relaunching the app returns the user to the last screen and restores that screen's last state: the wheel's moment, drag mode and step; the square's mode, anchor, size, step and Custom flag.

**Architecture:** The app layer saves and restores; feature packages stay storage-free (ARCH-3). Each feature gets one read-once *restore seam* (a provider holding a function that returns its restored state or null), used only inside the screen controller's `build()`. The app layer encodes each screen's state as a versioned JSON string under its own `SettingsKey`, saves it through `settingsWriteQueueProvider` (debounced, flushed when the user leaves the screen or the app is backgrounded), loads all three at startup in `bootstrapOverrides`, and starts the router at the saved screen through the `appRouterProvider` override that ZOD-NAV-003 pinned.

**Tech Stack:** Dart, Flutter, Riverpod 3, go_router, `shared_storage` `SettingsStore`.

**Task:** `docs/development/settings-persistence/ZOD-DAT-007-implement-last-screen-state-persistence-resume-on-relaunch.md`. **Spec:** DATA-2, NAV-5, T-UI-1 (relaunch clause, split out by ZOD-NAV-003 decision P3), WH-14, DATA-3, DATA-10. **Design:** none (behavioural).

## Scope

In: the route, the wheel and square records, startup restore, saving, wipe and backup interaction, tests, records.

Out: the tapped square cell (`pickedCell`), the wheel's pointer longitude (it is derived: the Sun at the restored moment, WH-14), `playing` (never restored), the crossing filter, the playback and snap state, the spiral/highlight state (does not exist yet), saved squares. No `UserSettings` model (ZOD-SET-007's; the new keys are listed in this plan for it to fold in).

## Global Constraints

- Feature packages never import the app layer; feature code never touches `SettingsStore`.
- Every settings write goes through `settingsWriteQueueProvider` (ZOD-DAT-010), never straight to the store.
- No literal user-visible copy added. No new dependency.
- Low-memory machine: one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, from the package directory; the FVM launcher swallows exit codes, so read the output), and after an interruption run only what is left.
- Do not stage the untracked `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart`. Public repo: no device ids in any record.

## Decisions

- **D1 (owner, 2026-12-23): the wheel restores its saved moment.** WH-14 ("on open, the time is the current moment, Sun under the pointer") now applies to a first launch, to "Delete all data" and to a saved moment that is invalid. After a restore, the pointer is the Sun at the restored moment (WH-14's second half), computed by the existing `sunLongitudeAt`. The crossing filter is the default one for the restored moment. Record in PROGRESS Technical Decisions.
- **D2 (owner, 2026-12-23): the saved screen state stays out of the DATA-3 backup.** Export omits the three keys; import ignores them if a file carries them and keeps the ones on disk.
- **D3. Storage format.** Three `SettingsKey<String>`: `lastScreen` (an `AppRoute.name`), `lastWheelState` and `lastSquareState` (JSON objects with `"v": 1`). Never a path or a translated title. A record is used whole or not at all: unset, wrong type, unparsable, unknown `v`, or any invalid field makes it null, so the screen starts as on a first launch. An unknown route name is the wheel (NAV-5). Writes never throw to the UI (queue swallows `StorageException`).
  - Wheel record: `moment` (UTC ISO-8601, must be inside `SupportedDateRange`), `dragMode` (enum name), `step` (enum name).
  - Square record: `mode` (enum name), `size` (odd, 3 to 61), `stepHours` (at least 1), `customSize` (bool), `anchor` (ISO-8601 with offset, parsed by `OffsetDateTime.parse`, DATA-4).
- **D4. Read once.** The restore seam is a *function* provider, `X? Function()`. The app binds it to a holder that returns the startup value on the first call and null afterwards. So the invalidations made by "Delete all data" and by an import that replaced the settings rebuild the screen state to defaults, never to the startup record.
- **D5. Saving.** The saver listens to `activeRouteProvider`. The route is saved as soon as it changes (and at startup, from the first value). While the active route is the wheel or the square, it listens to that screen's state and saves it after 500 ms without a change (a trailing debounce: wheel playback changes the moment every 110 ms and must not write each tick). Leaving the screen, and the app going inactive, hidden or paused, flush a pending save immediately. Listening only while on a screen keeps the screen state lazy (it is still created on the first visit, not at startup) and means the wipe and import, which run from Settings, never rebuild a state that the saver then writes.
- **D6. A deep link wins.** A cold-start `defaultRouteName` overrides the restored `initialLocation` (go_router; tested in `t_ui_1_test.dart`). The route shown is then what gets saved.

## Files

- Modify `packages/feature_wheel/lib/src/state/wheel_state.dart` (seam, `WheelRestore`); `feature_wheel.dart` only if the export list needs it (the file is already exported).
- Modify `packages/feature_square/lib/src/state/square_state.dart` (seam).
- Create `apps/astro_mobile/lib/src/restore/last_state_codec.dart` (keys, encode, decode: pure).
- Create `apps/astro_mobile/lib/src/restore/last_state_restore.dart` (`LastStateRestore` holder, `loadLastState`, providers).
- Create `apps/astro_mobile/lib/src/restore/last_state_saver.dart` (`lastStateSaverProvider`).
- Modify `bootstrap.dart` (load, override router and seams), `app.dart` (watch the saver), `settings/delete_all_data.dart` (nothing to reset beyond D4; add the comment and a test), `backup/export_backup.dart`, `backup/import_backup.dart`.
- Tests: `packages/feature_wheel/test/`, `packages/feature_square/test/`, `apps/astro_mobile/test/restore/` (codec, saver, relaunch), `test/navigation/t_ui_1_test.dart`, `test/backup/`, `test/settings/`.
- Records: the task file, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

## Review Focus

1. A corrupt or hand-edited record (bad JSON, wrong type, moment out of range, even size, anchor without an offset) must start the screen as on first launch, never crash or half-restore. Tested in Task 3.
2. Playback running at relaunch time: the saved moment is restored but `playing` is false. Task 1.
3. A burst of changes (playback ticks, drag) writes once, not per change; the final value is the one on disk. Task 4.
4. "Delete all data" and an import must not bring the old state back and must not leave one on disk. Task 5.
5. A backup file that carries the three keys (old or hand-made) must not overwrite the local ones. Task 5.
6. A deep link on cold start wins over the saved screen. Task 3.

## Tasks

### Task 1: Wheel restore seam

**Files:** modify `packages/feature_wheel/lib/src/state/wheel_state.dart`; test `packages/feature_wheel/test/state/wheel_restore_test.dart`.

**Interfaces:**
- Produces: `final class WheelRestore { const WheelRestore({required DateTime moment, required WheelDragMode dragMode, required WheelStep step}); }` (moment must be UTC, asserted) and `final Provider<WheelRestore? Function()> wheelRestoreProvider` (default `() => null`).

- [ ] **Step 1: Tests (fail first).** Reuse the helpers of the neighbouring wheel state tests. `restored record sets moment, drag mode and step`: override the seam with a fixed `WheelRestore`; `wheelStateProvider` has that moment, mode and step, `playing == false`, `pointerLongitude` equal to `normalizeDegrees(sunLongitudeAt(port, moment))` for the test ephemeris, and `crossingFilter` equal to `defaultCrossingFilter(moment, zone)`. `no seam, no restore`: unchanged behaviour (existing tests stay green). `the seam is read on every build`: invalidate the provider and the seam is called again (the app's one-shot holder relies on it).
- [ ] **Step 2: Run, expect FAIL** (`wheelRestoreProvider` undefined). From `packages/feature_wheel`: `.fvm/flutter_sdk/bin/flutter test test/state/wheel_restore_test.dart`.
- [ ] **Step 3: Implement** the class and provider; in `WheelController.build()` read `ref.read(wheelRestoreProvider)()` and use its moment instead of `wheelClockProvider` when non-null, copying `dragMode` and `step` into the `WheelState`. Document that the seam is app-bound and read-only.
- [ ] **Step 4: Run, expect PASS**, then the whole `feature_wheel` suite.
- [ ] **Step 5: Commit** `feat(ZOD-DAT-007): add the wheel restore seam`.

### Task 2: Square restore seam

**Files:** modify `packages/feature_square/lib/src/state/square_state.dart`; test `packages/feature_square/test/state/square_restore_test.dart`.

**Interfaces:**
- Produces: `final Provider<SquareState? Function()> squareRestoreProvider` (default `() => null`). `SquareController.build()` returns the seam's state when non-null (its `pickedCell` is whatever the app passes: null).

- [ ] **Step 1: Tests (fail first).** `restores mode, size, step hours, custom flag and anchor with its offset` (anchor `+05:30`, size 21, `customSize` true); `without the seam the state still comes from the defaults` (existing); `a rebuild asks the seam again`.
- [ ] **Step 2: Run, expect FAIL.** From `packages/feature_square`: `.fvm/flutter_sdk/bin/flutter test test/state/square_restore_test.dart`.
- [ ] **Step 3: Implement** the provider and the `build()` branch.
- [ ] **Step 4: Run, expect PASS**, then the `feature_square` suite.
- [ ] **Step 5: Commit** `feat(ZOD-DAT-007): add the square restore seam`.

### Task 3: Codec, startup load and route restore

**Files:** create `restore/last_state_codec.dart`, `restore/last_state_restore.dart`; modify `bootstrap.dart`; tests `test/restore/last_state_codec_test.dart`, `test/restore/relaunch_test.dart`; modify `test/navigation/t_ui_1_test.dart`.

**Interfaces:**
- Produces (codec, pure): `const SettingsKey<String> lastScreenKey, lastWheelStateKey, lastSquareStateKey` (names `lastScreen`, `lastWheelState`, `lastSquareState`); `const Set<String> lastStateKeyNames` (the three names, for Task 5); `String encodeWheel(WheelState)`, `WheelRestore? decodeWheel(String? text)`, `String encodeSquare(SquareState)`, `SquareState? decodeSquare(String? text)`; `AppRoute? decodeRoute(String? name)` (uses `AppRoute.values`, null if unknown).
- Produces (restore): `final class LastState { final AppRoute? route; final WheelRestore? wheel; final SquareState? square; }`, `Future<LastState> loadLastState(SettingsStore store)` (each read guarded like `loadThemeMode`: a `StorageException` is that part null; other errors propagate), `final class LastStateRestore { LastStateRestore(LastState); WheelRestore? takeWheel(); SquareState? takeSquare(); }`.
- `bootstrapOverrides` adds: `appRouterProvider.overrideWith` building `buildAppRouter(initialLocation: route.path, screenBuilder: appScreenFor)` with `ref.onDispose(router.dispose)` (only when a route was saved), and `wheelRestoreProvider` / `squareRestoreProvider` overridden to `restore.takeWheel` / `restore.takeSquare`.

- [ ] **Step 1: Codec tests (fail first).** Round trip for each record. Decode returns null for: null, empty, `not json`, a JSON array, `{"v":2,...}`, missing field, wrong field type, wheel moment before 1900 or after 2100 limits of `SupportedDateRange` (use its constants), non-UTC moment text without `Z` offset only if it parses to a different instant (accept offsets: the moment is normalised to UTC), square size 4, 2 and 63, `stepHours` 0, an anchor text with no offset (`2026-12-23T00:00`), unknown mode name. `decodeRoute('nope')` and `decodeRoute(null)` are null; every `AppRoute.name` decodes to itself.
- [ ] **Step 2: Run, expect FAIL.** From `apps/astro_mobile`: `.fvm/flutter_sdk/bin/flutter test test/restore/last_state_codec_test.dart`.
- [ ] **Step 3: Implement the codec.** Use `jsonEncode`/`jsonDecode`, `DateTime.parse(...).toUtc()` for the moment, `OffsetDateTime.parse` and `.toIso8601String()` for the anchor, and `SupportedDateRange.classify(moment) == SupportedRangeSide.inside` for the range check. Catch `FormatException`/`ArgumentError` into null.
- [ ] **Step 4: Relaunch tests (fail first)** in `relaunch_test.dart`, using `bootstrapOverrides` with a fake in-memory `SettingsStore` and pumping `ZodiannApp` in a `ProviderScope`:
  - `starts on the saved screen`: store holds `lastScreen = settings`; the location is `/settings`. Repeat for `square`.
  - `no saved screen starts on the wheel`; `an unknown saved screen starts on the wheel`.
  - `restores the wheel moment and drag mode, not the defaults` (criterion 2): a record with a past moment and `changeDate`, `step` week; `wheelStateProvider` has them and the pointer is the Sun at that moment.
  - `restores the square mode, anchor, size and step` (criterion 2), including a `+05:30` anchor.
  - `a corrupt record gives first-launch state` for each screen (Review Focus 1).
  - `a cold-start deep link wins over the saved screen`: saved `settings`, `defaultRouteName = 'zodiann://square'`, location `/square`.
  - `the restore is read once`: after the first build, `ref.invalidate(wheelStateProvider)` gives a moment equal to the clock, not the saved one.
  - Extend `t_ui_1_test.dart`: add a group `reopening the app returns to the last screen` that uses the real startup path (these relaunch tests may live in `relaunch_test.dart` if reusing its helpers; the group in `t_ui_1_test.dart` then holds one case per `AppRoute` and refers to the file), and update that file's header comment (the relaunch clause is no longer split out).
- [ ] **Step 5: Implement** `last_state_restore.dart` and the `bootstrap.dart` changes. Load the three records after the existing loaders, before the first frame.
- [ ] **Step 6: Run** the new tests, then `flutter test test/navigation test/restore`. Expect PASS.
- [ ] **Step 7: Commit** `feat(ZOD-DAT-007): restore the last screen and its state at startup`.

### Task 4: The saver

**Files:** create `restore/last_state_saver.dart`; modify `app.dart` (`ref.watch(lastStateSaverProvider)` next to `warmLinkProvider`); test `test/restore/last_state_saver_test.dart`.

**Interfaces:**
- Consumes: Task 3's codec and keys, `activeRouteProvider`, `wheelStateProvider`, `squareStateProvider`, `settingsStoreProvider` (null: do nothing), `settingsWriteQueueProvider`.
- Produces: `final Provider<void> lastStateSaverProvider`; `const Duration lastStateSaveDelay = Duration(milliseconds: 500)`.

- [ ] **Step 1: Tests (fail first)** with a recording fake `SettingsStore` and `fakeAsync` or `tester.pump(Duration)`:
  - `saves the screen name when the route changes`, and `at startup` (the first value).
  - `a burst of wheel changes writes once, with the last value` (Review Focus 3): 20 `stepBy` calls 110 ms apart then silence: exactly one `lastWheelState` write after the delay, equal to the final state; none of those writes happens before 500 ms of quiet.
  - `leaving the wheel flushes a pending write at once`; `an app lifecycle pause flushes it` (`tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)`).
  - `the square state is saved when it changes on the square screen`, and `not while on another screen` (a change made while on Settings, via the container, writes nothing).
  - `the wheel record never contains playing` (play, then save: decoded restore has no playing, and a decode of the saved text yields `playing == false` after restore).
  - `a failed write does not stop later ones` (store throws `StorageException` once; the next change still writes).
  - `no store bound: nothing is written and nothing throws`.
  - `dispose cancels a pending timer` (no pending timer left at test end).
- [ ] **Step 2: Run, expect FAIL.**
- [ ] **Step 3: Implement.** One provider body: `ref.listen(activeRouteProvider, fireImmediately: true, ...)` saves the route, flushes the leaving screen's pending save, and (re)subscribes to the new screen's state with `ref.listenManual`; a small private helper holds the pending value and `Timer` per screen; `AppLifecycleListener` (`onInactive`, `onHide`, `onPause`) flushes; `ref.onDispose` cancels the timers and subscriptions and disposes the listener. A save does `queue.enqueue(() => store.write(key, text))`.
- [ ] **Step 4: Run, expect PASS**, then the full `apps/astro_mobile` suite is deferred to Task 6.
- [ ] **Step 5: Commit** `feat(ZOD-DAT-007): save the last screen and its state`.

### Task 5: Delete all data and backup

**Files:** modify `backup/export_backup.dart`, `backup/import_backup.dart`, `settings/delete_all_data.dart` (comment only unless a test fails); tests in `test/settings/` (delete all) and `test/backup/`.

- [ ] **Step 1: Tests (fail first).**
  - `delete all data clears the three keys and the screens return to first launch`: a store holding the three records, a restored wheel at a past moment, run the wipe from Settings, then visit the wheel: its moment is the clock's, the store has none of the keys, and no state write follows (Review Focus 4).
  - `export leaves the three keys out` (store holds them plus the theme: the file's `settings` has only the theme).
  - `import keeps the three keys on disk and ignores a file's own` (Review Focus 5): the file carries other values for the three keys and a different theme; after the import the theme is the file's, and the three keys on disk equal what they were before.
  - `import that replaced the settings does not bring the startup record back`: after the import the square state, rebuilt, is the defaults, not the startup record.
- [ ] **Step 2: Run, expect FAIL** for export and import (the wipe test should already pass through the queue and the one-shot holder; if it does not, fix the cause, not the test).
- [ ] **Step 3: Implement.** Export: drop `lastStateKeyNames` from the snapshot. Import: remove those keys from `file.settings`, and add the values read from the store just before `replaceAll` (read inside the held section, so the written map still equals "the file's settings plus the local view state").
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** `feat(ZOD-DAT-007): keep the saved screen state out of backups and wipe it with all data`.

### Task 6: Verify, review and records

- [ ] **Step 1:** Per package, one at a time: `feature_wheel`, `feature_square`, `shared_storage` (unchanged, run for regression), then `apps/astro_mobile`: `flutter test`, `flutter analyze`, `dart format --set-exit-if-changed .` (the pinned SDK, by path). Record counts and exit codes.
- [ ] **Step 2: Mutation check.** Each must make at least one new test fail, then revert: restore the seam's value on every build (not once); skip the debounce; skip the leave-flush; stop filtering the keys in export; stop preserving them in import; ignore the moment range check.
- [ ] **Step 3: Independent whole-branch review** by a fresh reviewer (`requesting-code-review`); fix important findings test-first.
- [ ] **Step 4: Phone check (owner's device, a physical phone only, no data loss; do not replace or remove the installed app, use the existing `.devicetest` build path):** open the square, change mode and size, press Home, kill the app, reopen: it returns to the square with the same mode and size. Repeat on the wheel with a moment changed by a step and drag mode set to change date. A record of the result goes in PROGRESS.
- [ ] **Step 5: Records.** Tick both criteria in the task file with a result note; `TASKS.md` status; `PROGRESS.md` (Current Task, Completed, Technical Decisions D1 to D6, Verification with commands and the head commit, Git State, Next Recommended); note for ZOD-SET-007 listing the three keys as view state that must stay out of `UserSettings`. Then commit, push and open the PR per Section 8.

## Execution mode

Sequential and native (`executing-plans`). Tasks 1 and 2 touch disjoint packages but are tiny and share the seam pattern; no subagents.

## Risks and open items

- **R1.** `activeRouteProvider` is created at app build, so the saver sees a first value before any navigation; verified by a test in Task 4.
- **R2.** The first listener on a screen's state provider creates it. The saver subscribes only while that screen is the active route, so creation happens on the first visit, as today.
- **R3.** A phone check cannot prove an Android process kill restores state if the OS restores nothing; the check uses a force-stop.
