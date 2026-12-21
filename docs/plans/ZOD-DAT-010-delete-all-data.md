# ZOD-DAT-010 Delete All Data Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Make the confirmed "Delete all data" action real: clear every saved setting and every saved square, then return the running app to first-launch defaults (language re-detected per L-2, theme system, square defaults factory) without a restart.

**Architecture:** `deleteAllDataProvider` (today a no-op, `apps/astro_mobile/lib/src/settings/delete_all_data.dart`) gets the wipe as its default. The wipe settles pending settings writes, attempts both `SettingsStore.clear()` and, when one is bound, `SquareStore.deleteAll()`, and, whenever the settings clear succeeded (whatever the squares result), resets the language, theme and square defaults in place and invalidates the retained Square and Wheel states. Saved squares are reached through a new `squareStoreProvider` seam (`null` by default, like `settingsStoreProvider`); nothing binds it until ZOD-DAT-002.

**Tech Stack:** Flutter / Dart, Riverpod 3 (`flutter_riverpod ^3.5.0`), `shared_storage` (`SettingsStore`, `SquareStore`, `StorageFailureReporter`), `shared_ui` (dialog already wired by ZOD-SET-005).

**Task:** `docs/development/settings-persistence/ZOD-DAT-010-implement-delete-all-data-with-confirmation.md`. **Spec:** DATA-10, L-2 (`assets/zodiann-specification.md`). **Design:** `design-reference/zodiann/screens/04-settings_delete-dialog_desktop_en_dark.png` (the dialog already exists; this task adds no UI).

## What is and is not verifiable

| Half | State after this task | How it is verified |
|---|---|---|
| **Settings reset** (language, theme, square defaults, the settings file) | **Fully implemented.** | Unit and widget tests, **and a physical-phone check** (Task 6). |
| **Saved-squares deletion** | **Implemented behind the `squareStoreProvider` seam and covered by tests** (a real `DriftSquareStore` on a temporary file). **Cannot be verified end to end in the app**, because nothing opens the database or binds the store until ZOD-DAT-002. | Tests only. DAT-002 must add the in-app check (Task 6 records the hand-off). |

Consequence for the task record: acceptance criterion 1 ("clears all settings and saved squares; behaves as a fresh install") is **not ticked** by this task; ZOD-DAT-010 stays **In Progress** until ZOD-DAT-002 closes its squares half (the same pattern ZOD-CRS-004 used). Criterion 2 (cancel leaves data untouched) is ticked, backed by an integration test.

## Global Constraints

- No text literal, colour or dimension literal in widgets; every string is an ARB key in both `app_en.arb` and `app_he.arb`. **This task adds no string**: the dialog copy exists (ZOD-SET-005, count-free by owner decision).
- Feature packages never import the app layer and never touch `shared_preferences` (DATA-1). All new code is in `apps/astro_mobile/lib/src/`.
- No roadmap change, no database startup (owner, 2026-12-21). `main()` and `bootstrapOverrides` open no database.
- Tests run on a low-memory machine: one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from `apps/astro_mobile`), only the unrun tests after an interruption. The FVM launcher swallows exit codes, so check the printed result, not the exit code of the launcher.
- Device work: a physical phone only, never an emulator; never overwrite or remove the installed `com.zodiann.app`; use the separate `com.zodiann.app.devicetest` build as ZOD-NAV-005 did; write `-d <device id>` in any document and never a real device id (public repo).
- No approval history in this plan's later records (project rule); decisions are recorded as decisions.

## Facts established while planning (2026-12-21)

- Dependencies ZOD-SET-005, ZOD-UI-013, ZOD-FND-006 are Done and on `main` (`f70d04f`).
- `deleteAllDataProvider` is `Provider<Future<void> Function()>`; `YourDataPanel._confirmDelete` reads it before the first `await`, calls it only after an explicit `true`, reports any thrown error with `FlutterError.reportError`, and keeps the Delete button disabled while pending (no re-entry). Cancel/Escape/scrim already run nothing (tested in `test/settings/your_data_panel_test.dart`).
- `PrefsSettingsStore.clear()` calls `SharedPreferencesAsync.clear()` and reports a failure on its `StorageFailureReporter` before rethrowing a `StorageException`. `DriftSquareStore.deleteAll()` does the same when constructed with a reporter (`openSquareStore(file, reporter:)`).
- The three live in-memory pieces: `appLocaleProvider` (a plain `Provider<Locale?>` overridden with a value at bootstrap, so it cannot change), `themeModeProvider` (`ThemeModeController`, `set` also saves), `squareDefaultsSettingProvider` (`SquareDefaultsController`, setters also save). Both controllers serialize writes on a private `_pending` future.
- **The Square and Wheel states are retained.** `squareStateProvider` (`feature_square`, `NotifierProvider<SquareController, SquareState>`) and `wheelStateProvider` (`feature_wheel`) are root-scoped and not auto-disposed; they keep their values across navigation (`apps/astro_mobile/test/navigation/square_route_test.dart`, "leaving and returning keeps the screen state") and read `squareDefaultsProvider` only when first built (`SquareController.build`). So a user who has opened Square (size, mode, anchor, picked cell) and then wipes still has that state, and the app would not behave as a fresh install. The wipe therefore **invalidates both providers** on success; with no listener while Settings is open they rebuild lazily, from the reset defaults and a fresh "now", on the next visit. Both are exported by their barrels, and `apps/astro_mobile/lib` already imports both packages. (Last-screen resume, ZOD-DAT-007, is not built; its note is added in Task 6.)
- `loadOrDetectLanguage({store, deviceLocales})` returns the saved language, or detects from the device locales (English fallback, L-2) **and saves it**, which is what a first launch does. `resolveDeviceLanguage(deviceLocales, supported)` is the no-write variant.
- `bannerKindFor(StorageFailureKind.corrupt)` is `null`: a `corrupt` failure shows no banner (existing owner decision, NFR-014). A failed clear classifies as `unavailable` or `full` in practice; the corrupt case is accepted as is.

## Decisions

Owner decisions:

- **D1. Squares through a seam.** `squareStoreProvider` (`Provider<SquareStore?>`, `null` by default). No database startup, no roadmap change. The wipe calls `deleteAll()` when a store is bound and skips it when not.
- **D2. Reset in place.** Language, theme and square defaults are reset in place; the app scope is not rebuilt and the user stays on Settings.
- **D3. Attempt both; each in-memory state follows its own operation's actual result; never claim success on a failure.** Both wipes are always attempted. Every `StorageException` goes to the storage banner and nothing ever reports success. In-memory state is consistent with what was actually cleared: if the settings clear succeeded, the language, theme, square defaults and the settings-seeded Square and Wheel states are reset even when the saved-squares delete failed (the saved squares stay, and the banner reports the failure); if the settings clear failed, those states are left as they are because the settings are still saved.

Plan decisions (the owner may change them):

- **P1. The wipe reports failures itself.** It reports every caught `StorageException` on `storageFailureReporterProvider` even though the stores usually report too; the banner merge is idempotent (`StorageBannerNotifier._merge`), and this guarantees a banner for a `SquareStore` that DAT-002 forgot to build with a reporter.
- **P2. Memory follows the settings result.** Resolved by D3's revision: a succeeded settings clear always resets the settings-derived memory, so the disk and the screen never disagree about settings. (The earlier "leave memory unchanged on any failure" plan and its open item O1 are withdrawn.)
- **P3. Language is re-detected through `loadOrDetectLanguage`** (not just the device language), so the detected language is saved exactly as on a first launch.
- **P4. Non-storage errors propagate** to `YourDataPanel`'s existing `FlutterError.reportError`; the wipe does not swallow bugs.
- **P5. (superseded by the settings write queue, below.)** The controllers no longer expose `settled()`; the wipe holds the shared `SettingsWriteQueue` instead.
- **P7. Square and Wheel working state is reset (review C1).** On success the wipe invalidates `squareStateProvider` and `wheelStateProvider`. They follow the settings clear: untouched when it failed, reset when it succeeded, whatever the squares result (D3).
- **P8. No success message.** The panel shows nothing on success today and adding one is out of scope; D3 holds because the wipe never reports success, it only returns. A failed language write after a successful clear is reported by the store to the banner and accepted (the next launch detects again).
- **P6. The reset does not write what a fresh install does not have:** theme and defaults are set in memory only (their keys stay absent); only the language is written (by P3), as on a first launch.

## Review Focus

1. **Device language unsupported (L-2):** after a wipe on a device whose languages the app does not support, the language is English, saved as `en`. (Task 4 test.)
2. **A write in flight when the wipe starts:** a theme or default changed an instant before the confirm must not reappear after the wipe. (Task 2 `settled()` test; Task 4 ordering test.)
3. **One wipe fails:** settings clear throws, squares still deleted, settings-derived memory left as it is; squares delete throws, settings still cleared **and the settings-derived memory reset**, saved squares kept; both throw, nothing reset. All attempted, banner reported, no exception to the panel. (Task 4 tests.)
4. **Nothing bound:** `settingsStoreProvider` null and/or `squareStoreProvider` null (every widget test, and the real app today for squares): the wipe still resets the in-memory state and does not throw. (Task 4 tests.)
5. **Wipe on an already-fresh install, and twice in a row:** no error, same end state. (Task 4 test.)

## Execution mode

Sequential, native (`executing-plans`). Tasks 1 to 3 touch different files but feed Task 4; there is no independent work worth a subagent. The whole-branch review by a fresh reviewer is a separate gate after implementation.

## File Structure

| File | Change |
|---|---|
| `apps/astro_mobile/lib/src/localization/app_locale_provider.dart` | `initialAppLocaleProvider`; `appLocaleProvider` becomes a `NotifierProvider` (`AppLocaleController`). |
| `apps/astro_mobile/lib/src/localization/device_locales_provider.dart` | **New.** `deviceLocalesProvider`. |
| `apps/astro_mobile/lib/src/theme/theme_mode_provider.dart` | `ThemeModeController.settled()`, `.reset()`. |
| `apps/astro_mobile/lib/src/settings/square_defaults_store.dart` | `SquareDefaultsController.settled()`, `.reset()`. |
| `apps/astro_mobile/lib/src/storage/square_store_provider.dart` | **New.** `squareStoreProvider`. |
| `apps/astro_mobile/lib/src/storage/settings_write_queue.dart` | **New.** `SettingsWriteQueue` and `settingsWriteQueueProvider` (see the last section). |
| `apps/astro_mobile/lib/src/settings/delete_all_data.dart` | The wipe; `deleteAllDataProvider` default. |
| `apps/astro_mobile/lib/src/bootstrap.dart` | `appLocaleProvider.overrideWithValue` becomes `initialAppLocaleProvider.overrideWithValue`. |
| `apps/astro_mobile/test/localization/support/memory_settings_store.dart` | Add `int clears`, `Object? clearError`, `Completer<void>? writeGate` (awaited inside `write` before storing); existing tests unaffected. |
| `apps/astro_mobile/test/settings/controllers_reset_test.dart` | **New.** Task 2 tests. |
| `apps/astro_mobile/test/settings/delete_all_data_test.dart` | **New.** Wipe unit tests. |
| `apps/astro_mobile/test/settings/delete_all_data_panel_test.dart` | **New.** Panel-to-wipe integration (own harness, see Task 5). |
| existing tests | Adjusted only where the locale provider change requires it (Task 1). |
| `docs/development/settings-persistence/` ZOD-DAT-010, -002, -007 task files; `docs/development/TASKS.md`; `docs/PROGRESS.md` | Notes and status (Task 6). |

---

### Task 1: The language becomes resettable

**Files:**
- Modify: `apps/astro_mobile/lib/src/localization/app_locale_provider.dart`, `apps/astro_mobile/lib/src/bootstrap.dart:63`
- Create: `apps/astro_mobile/lib/src/localization/device_locales_provider.dart`
- Test: `apps/astro_mobile/test/localization/app_locale_controller_test.dart` (new); keep `test/di/ephemeris_wiring_test.dart:214` and `test/localization/first_launch_test.dart` green.

**Interfaces:**
- Consumes: `bootstrapOverrides` currently passes `appLocaleProvider.overrideWithValue(locale)`.
- Produces: `final Provider<Locale?> initialAppLocaleProvider` (default `null`); `final class AppLocaleController extends Notifier<Locale?>` with `Locale? build() => ref.read(initialAppLocaleProvider)` and `void set(Locale? locale)` (no storage write: persistence of the language belongs to `loadOrDetectLanguage` and ZOD-L10-003); `final NotifierProvider<AppLocaleController, Locale?> appLocaleProvider`; `final Provider<List<Locale>> deviceLocalesProvider` whose default reads `WidgetsBinding.instance.platformDispatcher.locales` at read time.

- [ ] **Step 1: Write the failing test** `app_locale_controller_test.dart`: (a) `ProviderContainer(overrides: [initialAppLocaleProvider.overrideWithValue(const Locale('he'))])` reads `appLocaleProvider` as `he`; (b) after `container.read(appLocaleProvider.notifier).set(const Locale('en'))` it reads `en`; (c) with no override it reads `null`; (d) `deviceLocalesProvider` read inside a `TestWidgetsFlutterBinding` returns the binding's `platformDispatcher.locales`.
- [ ] **Step 2: Run it; expect FAIL** (`initialAppLocaleProvider` undefined): `.fvm/flutter_sdk/bin/flutter test test/localization/app_locale_controller_test.dart`.
- [ ] **Step 3: Implement** the signatures above in the two files; change `bootstrap.dart` to `initialAppLocaleProvider.overrideWithValue(locale)`. Keep the doc comments' meaning (null follows the device, English fallback).
- [ ] **Step 4: Run the new test, then** `test/localization/first_launch_test.dart`, `test/di/ephemeris_wiring_test.dart`, `test/storage/bootstrap_theme_test.dart`, one file per command; expect PASS. If a test overrode `appLocaleProvider` with a value, switch it to `initialAppLocaleProvider` (same semantics).
- [ ] **Step 5: Commit** `feat(ZOD-DAT-010): make the app language resettable in place`.

### Task 2: Theme and square defaults can reset and settle

> **Superseded in part:** the `settled()` methods and their tests below were replaced by the shared `SettingsWriteQueue` (see "Settings write queue" at the end). `reset()` is unchanged.

**Files:**
- Modify: `apps/astro_mobile/lib/src/theme/theme_mode_provider.dart`, `apps/astro_mobile/lib/src/settings/square_defaults_store.dart`
- Test: new `apps/astro_mobile/test/settings/controllers_reset_test.dart`.

**Interfaces:**
- Produces on both `ThemeModeController` and `SquareDefaultsController`: `Future<void> settled()` (completes when every write queued so far has finished; never throws, the writes already swallow `StorageException` and route bugs to the zone) and `void reset()` (sets state to `ThemeMode.system` / `squareFactoryDefaults`, writes **nothing**, queues nothing).

- [ ] **Step 1: Write failing tests** with a recording fake `SettingsStore` whose `write` is held by a `Completer`: (a) `set(ThemeMode.dark)` then `settled()` does not complete until the write completer completes; (b) after `reset()` the state is `ThemeMode.system` and the store saw no write; (c) the same two for `SquareDefaultsController` (`setSize`, then `reset()` gives `squareFactoryDefaults`, no write); (d) `reset()` on an already-default state is a no-op.
- [ ] **Step 2: Run; expect FAIL** (no such methods).
- [ ] **Step 3: Implement** `settled() => _pending` and `reset()` in each controller.
- [ ] **Step 4: Run; expect PASS**, plus `test/settings/appearance_panel_test.dart` and `test/settings/square_defaults_store_test.dart` unchanged and green.
- [ ] **Step 5: Commit** `feat(ZOD-DAT-010): let theme and square defaults reset and settle`.

### Task 3: The square store seam

**Files:**
- Create: `apps/astro_mobile/lib/src/storage/square_store_provider.dart`
- Test: covered by Task 4 (a one-line provider has no behaviour of its own); an architecture guard is not added.

**Interfaces:**
- Produces: `final Provider<SquareStore?> squareStoreProvider = Provider<SquareStore?>((ref) => null);` with a doc comment mirroring `settingsStoreProvider`: app-level, not a feature contract; **ZOD-DAT-002 binds it** (`openSquareStore(file, reporter: <the app's reporter>)`); the reporter is required so the store's own failures reach the banner.

- [ ] **Step 1: Create the file** with the provider and that comment; export nothing else.
- [ ] **Step 2: Run** `.fvm/flutter_sdk/bin/dart analyze lib/src/storage/square_store_provider.dart` (from `apps/astro_mobile`); expect no issues.
- [ ] **Step 3: Commit** `feat(ZOD-DAT-010): add the squareStoreProvider seam`.

### Task 4: The wipe

> **Superseded in part:** algorithm steps 1 and 4 (`settled()`, "storage not guaranteed") were replaced by holding the `SettingsWriteQueue` around the clears and releasing it with discard when the settings clear succeeded, run when it failed; a language-step bug now resets with the device language before it is rethrown; a second wipe joins the running one; two bugs are both reported (see "Settings write queue" at the end).

**Files:**
- Modify: `apps/astro_mobile/lib/src/settings/delete_all_data.dart`
- Test: `apps/astro_mobile/test/settings/delete_all_data_test.dart` (new)

**Interfaces:**
- Consumes: `settingsStoreProvider` (`SettingsStore?`), `squareStoreProvider` (`SquareStore?`), `storageFailureReporterProvider`, `deviceLocalesProvider`, `appLocaleProvider.notifier`, `themeModeProvider.notifier`, `squareDefaultsSettingProvider.notifier`, `squareStateProvider` and `wheelStateProvider` (to invalidate), `loadOrDetectLanguage`, `resolveDeviceLanguage`, `ZodiannLocalizations.supportedLocales`.
- Produces: `final Provider<Future<void> Function()> deleteAllDataProvider` (type unchanged, so `your_data_panel_test.dart`'s override still works) whose default closure runs the algorithm below. The closure uses the provider's own `ref` (`ref.read`, `ref.invalidate`), which stays valid while the provider lives; the root container outlives the panel, so the panel leaving the tree is not a constraint on the wipe.

Algorithm (the decision this task makes; the implementer writes the body):
1. `await` `themeModeProvider.notifier.settled()` and `squareDefaultsSettingProvider.notifier.settled()`.
2. Track each operation's own result: `settingsCleared` and `squaresDeleted`. Attempt `settingsStore?.clear()` (a null store counts as cleared: there is nothing to clear); on `StorageException e`: `reporter.report(e)`, `settingsCleared = false`. Then attempt `squareStore?.deleteAll()` the same way (`squaresDeleted`; a null store counts as deleted). Both are always attempted; any other exception type propagates (P4) after both were attempted (use a try/finally structure so the squares wipe still runs if the settings clear throws a non-storage error, then rethrow). `settingsCleared` becomes true only when `clear()` returned (or the store is null), so a non-storage error from `clear()` leaves it false. If both throw non-storage errors, the settings error is the one rethrown (hold it, then rethrow it).
3. **In-memory state follows each operation's actual result (D3).** If `settingsCleared` is false, nothing in memory is reset (the saved settings are still on disk and the screen still matches them). If `settingsCleared` is true, do step 4 whether or not `squaresDeleted` is true. The squares result changes nothing in memory (no saved-squares state is held in memory today; when one exists, it follows `squaresDeleted` the same way). **A non-storage error from the squares delete is held: steps 3 and 4 still run according to `settingsCleared`, and the error is rethrown after step 4** (settings cleared on disk must never stay represented by stale memory). A non-storage error from `clear()` is rethrown with no reset, because the settings state is then unknown.
4. `await` both `settled()` again (a theme or default change made while the clears ran is written before the reset, so memory ends reset; a change made during the wipe is not otherwise guaranteed, say so in the doc comment). Then **compute the language first**: `settingsStore == null ? resolveDeviceLanguage(deviceLocales, ZodiannLocalizations.supportedLocales) : await loadOrDetectLanguage(store: settingsStore, deviceLocales: deviceLocales)`. Only then, with no `await` between them, apply: `theme.reset()`; `defaults.reset()`; `appLocale.set(language)`; `ref.invalidate(squareStateProvider)`; `ref.invalidate(wheelStateProvider)` (both are seeded from the settings, so they follow `settingsCleared`). A non-storage error from the language step therefore leaves nothing half-reset.
5. The wipe returns normally in every case that does not throw; it never reports success. A partial failure is visible only through the storage banner (D3, P8).

- [ ] **Step 0: Probe real SQLite under `flutter test` in `apps/astro_mobile`** (nothing in this package has opened a drift file before; the `shared_storage` tests use `NativeDatabase.memory`). One throwaway test: `openSquareStore(File('<temp dir>/probe.db'))`, `save` one config, `list` it, `await store.close()`, delete the directory with `recursive: true`. If the sqlite3 native library is not available there, stop and tell the owner before building tests on it. Keep the probe as the first case of `delete_all_data_test.dart` only if it is cheap; otherwise delete it.
- [ ] **Step 1: Write failing tests** in `delete_all_data_test.dart`, a `ProviderContainer` with fakes: the shared `MemorySettingsStore` (extended per the File Structure table: `clears`, `clearError`, `writeGate`); a `SquareStore` fake with `deleteAllCalls` and `deleteAllError`; a real `DriftSquareStore` via `openSquareStore(File(<temp dir>/squares.db))` for the squares tests (the `_config` helper of `packages/shared_storage/test/drift_square_store_test.dart` is private, so copy it into this test; `gann_core` is already an app dependency; always `await store.close()` in `addTearDown` before the temp directory is deleted, a Windows file lock otherwise fails the teardown); a `StorageFailureReporter` whose `failures` the test collects. Tests that use the real store run their drift calls inside plain `test` (real async), never under fake async. Each asserts the cases below. **Precondition shared by the two partial-failure tests (review M1):** start with a non-default theme, non-factory defaults, language `he`, a non-factory Square state, a Wheel that is playing and one saved square, so reset and not-reset are distinguishable; the settings-fails test asserts all of it unchanged and the squares empty, the squares-fails test asserts it all reset and the saved square still there.
  - **happy path:** theme `dark`, defaults non-factory, language `he`, one saved square, device locales `[en]` → after `await container.read(deleteAllDataProvider)()`: `store` holds only `language: 'en'`, `squareStore.list()` is empty, theme `system`, defaults `squareFactoryDefaults`, `appLocaleProvider` is `en`, no failure reported. (This is Review Focus 1 with a device that asks for `fr`: device locales `[fr]` → `en`, saved `en`.)
  - **ordering / in flight:** `themeModeProvider.notifier.set(ThemeMode.dark)` with a held write; start the wipe; release the write; after the wipe the store has no `theme` key (Review Focus 2).
  - **settings clear throws `StorageException(unavailable)`:** squares still emptied; failure reported; theme/defaults/language **unchanged**; the call completes without throwing (Review Focus 3).
  - **squares delete throws** (a `SquareStore` fake whose `deleteAll()` throws `StorageException(unavailable)` and which keeps its list; a real drift failure cannot be built from the app package, and its mapping to `StorageException` is owned by `shared_storage`'s `drift_square_store_test.dart`): the settings are cleared; the failure is reported; the saved square is still there; theme, defaults, language and the Square and Wheel states **are reset** (D3).
  - **both throw:** both attempted (call counters), two failures reported, nothing reset, settings still saved.
  - **store throws and is not given a reporter:** the wipe's own report still reaches `storageFailureReporterProvider` (P1).
  - **non-storage error from `clear()`** (`StateError`): the squares delete was still attempted and the `StateError` propagates (P4), and theme, defaults, language and the Square and Wheel states are unchanged (no reset when the settings state is unknown).
  - **non-storage error from the squares delete** (`StateError`, settings cleared): the settings-derived state is reset, then the `StateError` propagates (review I1). Run it once with `MemorySettingsStore` bound and once with a null settings store (a null store counts as cleared, so the reset still runs).
  - **Square and Wheel state (review C1):** set `squareStateProvider` to a non-factory size and a picked cell; after a successful wipe `container.read(squareStateProvider)` has the factory size and mode and no picked cell; build `wheelStateProvider` once (with whatever overrides it needs, as the existing wheel provider tests do; if it needs a position source, assert instead that the provider was invalidated by reading a fresh build) and build it with a fixed `wheelClockProvider`, a fake `EphemerisPort` bound to `wheelEphemerisProvider` and a fixed `wheelTimeZoneProvider` (the app test defines its own: `feature_wheel`'s test support is not importable), call `play()` and `setStep` to a non-default value; after a successful wipe assert `playing` is false, the step is the default and `moment` equals the new clock reading; after a wipe whose settings clear failed assert `playing` is still true, then pause before teardown; after a wipe whose squares delete failed (settings cleared) assert it was reset. (This also exercises the `ref.onDispose` that cancels the playback timer.)  After a wipe whose settings clear failed, the Square state keeps its non-factory size and picked cell and the Wheel keeps `playing`, step and `moment`.
  - **change during the wipe (M1):** a theme change made while `clear()` is held open ends reset in memory (the second `settled()` orders the reset after the write). The write may still land in storage after the clear; that is accepted (see the Rulings below), so the test asserts memory only.
  - **language step throws a non-storage error (M2):** theme, defaults, locale and both retained states are unchanged.
  - **nothing bound:** `settingsStoreProvider` and `squareStoreProvider` null: no throw; theme/defaults reset; language re-detected without a write (Review Focus 4).
  - **fresh install, twice:** run the wipe twice on default state: no error, same end state (Review Focus 5).
- [ ] **Step 2: Run; expect FAIL** (the default is a no-op, so the state assertions fail): `.fvm/flutter_sdk/bin/flutter test test/settings/delete_all_data_test.dart`.
- [ ] **Step 3: Implement** the provider and the algorithm in `delete_all_data.dart`; replace the "no-op until DAT-010" comment with a description of the wipe and of D3's per-operation rule; say that a bug in the language step leaves memory unreset (the bug is reported) and keeps the no-half-reset property (review M3).
- [ ] **Step 4: Run; expect all PASS.**
- [ ] **Step 5: Commit** `feat(ZOD-DAT-010): wipe settings and saved squares and reset to first launch`.

### Task 5: Panel integration (criterion 2 and the real wipe through the dialog)

**Files:**
- Test: `apps/astro_mobile/test/settings/delete_all_data_panel_test.dart` (new); `test/settings/your_data_panel_test.dart` stays unchanged and green.

**Interfaces:**
- Consumes: `YourDataPanel`, the real `deleteAllDataProvider`, `MemorySettingsStore`, a temporary-file `DriftSquareStore` with one saved square. **Own harness** (not `pumpAt`, which hard-codes `themeMode`): a `Consumer` building `MaterialApp(themeMode: ref.watch(themeModeProvider), locale: ref.watch(appLocaleProvider), ...)` with the Zodiann localizations and themes around `YourDataPanel`. Opening the store, saving, the confirm tap and the awaited wipe run inside `await tester.runAsync(...)` (real drift isolate), followed by `pumpAndSettle`, as `square_defaults_restart_test.dart` does for `bootstrapOverrides`; the store is closed in `addTearDown`.
- [ ] **Step 1: Write the tests:** (a) open Delete, tap Cancel → store and squares untouched, theme/defaults/language unchanged (criterion 2); (b) Escape, then scrim tap → the same; (c) open Delete, tap the danger confirm button → store holds only the re-detected language, the square is gone, theme is `system`, the Delete button is enabled again, and the harness's `MaterialApp.themeMode` is `system` and its `locale` changed in place (start with theme `dark` and locale `he`, device locale `en`, end `system` and `en`); (d) confirm with a failing settings clear → the storage banner provider reports `unavailable`, no exception reaches the test zone, the Delete button is enabled again. (e) confirm with a `SquareStore` fake whose `deleteAll()` throws `StorageException(unavailable)` (the settings clear succeeds): the banner provider reports `unavailable`, the harness `themeMode` and `locale` are reset in place (start `dark`/`he`, end `system`/`en`), the saved square is still there, and the Delete button is enabled again (review M2).
- [ ] **Step 2: Run; expect PASS** for (a), (b) (behaviour from SET-005) and, with Task 4 done, (c), (d), (e). Any FAIL is a real defect: fix test-first.
- [ ] **Step 3: Commit** `test(ZOD-DAT-010): cover Delete all data through the confirmation dialog`.

### Task 6: Verification, device check, documentation

- [x] **Step 1: Full host verification,** one package at a time: `apps/astro_mobile` `flutter test` (record count); `flutter analyze` (clean); `dart format --set-exit-if-changed` on the changed files; `melos run lint` (exit 0, checked from the printed result); `dart test test/architecture` from the repo root. Record commands, results and the code head commit in PROGRESS.
- [x] **Step 2: Physical phone check** of the settings half only, on the separate `com.zodiann.app.devicetest` build, installed with `flutter run -d <device id>` style commands and never over `com.zodiann.app`: change the theme to Light and the square default size, open Settings, Delete all data, Cancel (nothing changes); Open Square, pick a size and a cell, return to Settings; Delete all data, confirm (theme returns to system, the defaults return to 17×17, 4 hours, Dates, the screen stays on Settings, the language is the phone's language); open Square again: it shows 17×17 with no picked cell (review C1). The language *change* cannot be seen on the device (no in-app language switch until ZOD-L10-003); its re-detection is covered by Task 4. Squares cannot be checked on the device (no store bound). Record results with no device identifier.
- [x] **Step 3: Independent whole-branch review** by a fresh reviewer (`requesting-code-review`); resolve Critical and Important findings test-first.
- [x] **Step 4: Documentation after verification:**
  - ZOD-DAT-010 task file: Notes line recording what shipped and the squares hand-off; criterion 2 ticked; criterion 1 **left unticked**; Status **In Progress**; acceptance criteria text unchanged.
  - ZOD-DAT-002 task file: add a note: bind `squareStoreProvider` with `openSquareStore(file, reporter: ...)` using the app's `StorageFailureReporter`; on closing, run the in-app check that Delete all data empties the saved list, then close ZOD-DAT-010 criterion 1 and set it Done.
  - ZOD-DAT-007 task file: add a note: its saved state must be stored through `SettingsStore` (so `clear()` covers it) and its in-memory copy must be reset by the wipe (`delete_all_data.dart`), as the retained `squareStateProvider` and `wheelStateProvider` are (examples of in-memory state the wipe invalidates).
  - `docs/development/TASKS.md` (status In Progress) and `docs/PROGRESS.md` (Current Task, Verification, Technical Decisions D1 to D3 and P1 to P8, Git State).
- [ ] **Step 5: Commit and push** per the project workflow (`docs(ZOD-DAT-010): ...`, then `git push -u origin task/ZOD-DAT-010-delete-all-data`, PR, then the PR-link follow-up commit). No merge without the owner.

## Risks and open items

- **O1:** closed by the owner's revision of D3 (see the Plan review record). No open items for the owner.
- **R1:** `appLocaleProvider` changes from `Provider` to `NotifierProvider`; `app.dart` and two tests only read it, and bootstrap moves to `initialAppLocaleProvider` (Task 1 runs those tests).
- **R2:** until ZOD-DAT-002, the real app has no squares to delete, so the squares half is exercised only by tests (stated above, not hidden).
- **R3:** `corrupt` failures show no banner (existing NFR-014 decision); a corrupt clear is not expected.

## Plan review

**Round 1 (`plan-reviewer`, 2026-12-21, commit `58557d6`): approve after corrections.** One Critical, four Important, five Minor; no item needed a product-owner decision. All applied; the Critical was confirmed against the code first.

| ID | Sev | Finding | Done |
|---|---|---|---|
| C1 | Critical | `squareStateProvider` and `wheelStateProvider` are root-scoped and survive navigation (`square_route_test.dart`), so the wipe would leave the old Square and Wheel state; the plan's "no retained state" fact was false. | Applied: fact replaced; the wipe invalidates both on success (P7); tests, Consumes list, file table, phone check and the DAT-007 note updated. |
| I1 | Important | Real drift in a widget test needs `tester.runAsync` and a store close. | Applied (Task 5 harness paragraph; Task 4 Step 1). |
| I2 | Important | Real SQLite has never run in `apps/astro_mobile` tests; the Windows temp-file lock; `_config` is private. | Applied: Task 4 Step 0 probe, close-before-delete, copy the helper. |
| I3 | Important | Test fakes under-specified; Task 2 file location undecided. | Applied: `MemorySettingsStore` gets `clears`, `clearError`, `writeGate`; Task 2 file fixed; `SquareStore` fake counters named. |
| I4 | Important | Task 5 could not observe `MaterialApp.themeMode`. | Applied: own `Consumer` harness; locale asserted too. |
| M1 | Minor | A change between `settled()` and `reset()` could write after the clear. | Applied: second `settled()` and a test. |
| M2 | Minor | Half-reset if the language step throws. | Applied: compute language first, then apply synchronously; test. |
| M3 | Minor | A failed language write after a good clear. | Applied: recorded in P8. |
| M4 | Minor | Wrong reason given for reading `ref` up front. | Applied: reworded in Task 4. |
| M5 | Minor | The success claim is satisfied only because the panel shows nothing. | Applied: P8. |

**Open items:** none.

**Round 2 (focused, `plan-reviewer`, commit range `58557d6..bc463e4`): approve after corrections.** No Critical or Important finding; round 1's corrections are applied consistently, invalidating `squareStateProvider` and `wheelStateProvider` is safe (the wheel's `ref.onDispose` cancels its timers; `WheelPlaybackGuard` does not recreate the wheel), and no other retained root-scoped user state exists. Four Minor items, all applied: the Architecture paragraph now names the two invalidations; the Task 6 decision range reads P1 to P8; the wheel test now asserts a played wheel returns to `playing` false, the default step and a fresh `moment` (it could not fail before); this record no longer says round 2 was unnecessary.

**D3 as decided:** in-memory state must match each operation's actual result. If the settings clear succeeds and the saved-squares delete fails, the language, theme, square defaults and settings-seeded Square and Wheel states are reset, the saved squares are kept, and the failure is shown through the storage banner (never a success message). If the settings clear fails, those states are left as they are. Applied to D3, P2 (open item O1 withdrawn), P7, the Architecture paragraph, the Task 4 algorithm (steps 2 to 5), the Task 4 tests (squares-delete-fails, both-fail, Wheel/Square after a failed settings clear), Review Focus 3. It was reviewed (next paragraph). The task stays In Progress until ZOD-DAT-002 (unchanged).

**Revision review (`plan-reviewer`, commit `08619ea`, the owner's D3 change): approve after corrections.** Two Important, four Minor; none needed an owner decision. I1 (a non-storage error from the squares delete would skip the reset after a good settings clear) applied to algorithm steps 2 and 3 with a test; I2 (a real failing drift store cannot be built from the app package) applied: the squares-fails tests use a `SquareStore` fake, the real store stays for the happy path and Task 5; M1 (shared non-default precondition), M2 (Task 5 (e), partial failure through the dialog), M3 (language-step bug leaves memory unreset, documented), M4 (doc-comment wording) applied. The earlier line saying this revision needed no review was wrong and is withdrawn; the revision was reviewed.

**Revision review, round 2 (`plan-reviewer`, `08619ea..e9029c2`): approve after corrections.** One Important, five Minor, all mechanical and applied: I3 (Task 5 case (e) was misplaced; it is now part of Step 1 and Step 2 names it), M5 (a dangling sentence in the Square/Wheel test replaced with the failed-settings expectation), M6 (the `clear()` non-storage test also asserts no reset), M7 (both non-storage errors: the settings error is rethrown), M8 (the squares-delete non-storage test runs with a bound and a null settings store), M9 (Step 1 wording). The coherence of algorithm steps 2 to 5 and the test coverage of each branch were confirmed.

## Implementation rulings

- **Ruling 1 (superseded; see "Settings write queue"):** the first implementation accepted that a change made while the clears run could land in storage after the clear. That was rejected and replaced by the write queue below.
- **Ruling 2 (review I1):** `deviceLocalesProvider` is a plain provider, so the wipe invalidates it before reading, giving the language of the phone at the time of each wipe. Test: `the device language is read again at each wipe`.
- **Ruling 3 (superseded; see "Settings write queue"):** a bug in the language re-detection after a successful clear no longer leaves memory unreset: the language falls back to the device language, the reset is applied, and the bug is rethrown afterwards.
- **Ruling 4:** the SQLite probe (Step 0) passed: real drift on a temporary file runs under `flutter test` in `apps/astro_mobile` on the host; no blocker.
- **Ruling 5:** `integration_test/crossing_result_frame_test.dart` overrode `appLocaleProvider` with a value; it now overrides the notifier's build (`overrideWithBuild`), which also avoids a second override of the bootstrap's `initialAppLocaleProvider`.

## Settings write queue (after the implementation review)

**Requirement:** a settings change must not be able to persist after a successful clear and leave deleted settings on disk while the screen shows defaults. This replaces the `settled()` design of Tasks 2 and 4 and Rulings 1 and 3.

**Design.** `SettingsWriteQueue` (`apps/astro_mobile/lib/src/storage/settings_write_queue.dart`, provided by `settingsWriteQueueProvider`) is the one ordered queue for every settings write: `enqueue(write)`, `idle()`, `hold()` (waits for the writes in flight, then holds later ones; one hold at a time), `release({required bool discard})`. A `StorageException` in a write is swallowed (the store already reported it); any other error goes to the zone; neither breaks the chain. `ThemeModeController` and `SquareDefaultsController` write only through it. The wipe: `await queue.hold()`; clear the settings; delete the squares; reset memory when the settings were cleared; `release(discard: settingsCleared)` in a `finally`. So a change made during the wipe is **discarded** when the clear succeeded (memory is reset, disk holds none) and **run** when it failed (the settings are still saved and the screen keeps the user's choice). Every future settings writer (ZOD-L10-003, ZOD-DAT-007) must use the queue; the class comment says so.

**Language-step bug.** If `loadOrDetectLanguage` throws a non-storage error after a successful clear, the language falls back to `resolveDeviceLanguage` (nothing saved), the reset is applied, and the error is rethrown after it, so memory is never left stale after a successful clear.

**Tests (test-first):** `settings_write_queue_test.dart` (order, hold, discard, run, failure handling, double hold); in `delete_all_data_test.dart`: a store whose clear has taken effect but not finished (`_GatedClear`) shows that a change made during the clear never reaches storage, that a change made during a failing clear is saved and kept, and that a language-step bug still resets memory; mutation checks (no hold; always discard) each fail a test.

**Queue review (fresh reviewer, no Critical):** one Important (the rule was not where future writers would read it: now in the PROGRESS conventions, the class comment and the ZOD-L10-003 and ZOD-DAT-007 task notes) and minors, applied test-first: a second concurrent wipe joins the first; the device-locale read is inside the language fallback; when two bugs occur the first is rethrown and the others are reported to the zone; held writes are run when the wipe throws and discarded when the clear worked but the squares delete threw; the queue is always released; the `idle()` comment says held writes do not count.
