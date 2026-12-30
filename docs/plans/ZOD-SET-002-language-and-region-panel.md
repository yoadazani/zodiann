# ZOD-SET-002 + ZOD-L10-003: Language and region panel, in-app language override

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential, native) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Fill the Settings "Language and region" panel (language control, English date order, read-only time format, read-only time zone) and make the language choice apply at once, survive a restart, and be backed up.

**Architecture:** App-layer state, as ZOD-SET-003/004 did: a `LanguageChoice` notifier (System / עברית / English) that sets the existing `appLocaleProvider` and saves `language` through `settingsWriteQueueProvider`; a `DateOrder` setting saved under `dateOrder`; both loaded in `bootstrapOverrides` before the first frame, reset by "Delete all data" and replaced by a backup import. The time-zone row reuses the wheel's device-zone providers.

**Tech Stack:** Flutter, Riverpod, `shared_storage` (`SettingsStore`), `shared_ui` (ARB, `ZodiannSegmentedControl`).

**Spec:** `assets/zodiann-specification.md` L-2, L-3, L-12, L-13, NFR-A3; tasks `docs/development/settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md` and `docs/development/localization/ZOD-L10-003-implement-the-in-app-language-override.md`; design `design-reference/zodiann/screens/04-settings_desktop_en_dark.png` (+ `_he_*`), `MASTER.md` §9, `_source/kit.js` (`langRegion` keys).

## Global Constraints

- Branch `task/ZOD-SET-002-build-the-language-and-region-panel`; never commit to `main`; no force-push, no `--no-verify`.
- A group of two tasks (owner decision 2026-12-30): both task files and `TASKS.md` are updated; the dependency cycle between them is recorded.
- No public-repo device identifiers in any doc or commit (memory note); use `-d <device id>`.
- Feature packages never import the app layer (ARCH-3): the new providers live in `apps/astro_mobile`; only the pure `DateOrder` enum goes in `shared_ui`.
- Every settings write goes through `settingsWriteQueueProvider`, never straight to `SettingsStore.write` (ZOD-DAT-010).
- Strings come from ARB files (`packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`), both languages, one key per row (ZOD-SET-003 note); `flutter gen-l10n` output is committed.
- Western digits; times 24-hour in both languages (L-13); Latin runs inside Hebrew text isolated left to right (L-7).
- Large text to 2.0 at 320 dp width: labels never clip or break mid-word (the segmented control's adaptive modes, ZOD-UI-016).
- Device checks on the physical phone only, side by side, never touching the installed app (memory notes).
- After an interrupted test run, run only what is left, one package at a time (low memory); call the pinned SDK by path (`../../.fvm/flutter_sdk/bin/flutter`), since the FVM launcher swallows exit codes.

## Facts established while planning (2026-12-30)

- Base: `main` at `9463ea49`. Dependencies ZOD-SET-001, ZOD-UI-006, ZOD-UI-016, ZOD-L10-002 are Done. **ZOD-L10-003 (Not Started) depends on ZOD-SET-002 and the reverse**; `TASKS.md` line 449 claims no cycles. Resolved by doing both in one plan.
- `SettingsScreen` (`lib/src/settings/settings_screen.dart`) builds the Language panel as an empty `SettingsPanel(title: l.settingsPanelLanguageRegion, children: const [])`; the ARB key `settingsPanelLanguageRegion` exists. `AppearancePanel` is the pattern (`SettingsRow`, `SettingsControlPlacement.endBelowOnPhone`, `ZodiannSegmentedControl`, `SettingsValue`).
- `appLocaleProvider` is a `NotifierProvider<AppLocaleController, Locale?>` with `set(Locale?)` (no write); `ZodiannApp` passes it as `MaterialApp.locale`. `languageKey` = `SettingsKey<String>('language')` holds `he` or `en` (after this task also `system`); `loadOrDetectLanguage` (`lib/src/localization/language.dart`) treats any other saved value as a first launch (it would **overwrite `system`**, so it must change). `resolveDeviceLanguage(deviceLocales, supported)` already maps the device to he/en with an English fallback; `deviceLocalesProvider` gives the device languages.
- Three places apply a language without writing: `import_backup.dart` `_showSettings` (calls `loadOrDetectLanguage` then `appLocaleProvider.notifier.set`; both replaced by one `replaceWith` or `reset` call, see Design), `delete_all_data.dart` (re-detects, `set`), and `bootstrap.dart`. `BackupFile` type-checks the keys the app owns (`backup_file.dart:166`): a new key must be added there and applied in `_showSettings`.
- The wheel already shows the device zone: `deviceZoneNameProvider` (name or null), `wheelTimeZoneProvider` (`LocalTimeZone.offsetMinutesAt(moment)`), `wheelClockProvider`, `formatUtcOffset(int minutes)` ("UTC+2"), all exported from `feature_wheel`; `WheelTimeZoneLabel` shows "Device time, Asia/Jerusalem (UTC+2)" and isolates and unbreaks the Latin runs.
- Mock copy (`kit.js`, English / Hebrew): Language / שפה; System / מערכת; "עברית" and "English" in both; Date order in English / סדר התאריך באנגלית; Day/month/year / יום/חודש/שנה; Month/day/year / חודש/יום/שנה; Time format / תבנית שעה; 24-hour, in both languages / 24 שעות, בשתי השפות; Time zone / אזור זמן; Device, Asia/Jerusalem (UTC+2) / המכשיר, Asia/Jerusalem (UTC+2). The two hints are in the English mock only ("Hebrew always uses day.month.year", "4-hour steps are measured in absolute time"); the Hebrew hints are **not** in the kit.
- No code formats a date by the date-order setting yet (`shared_ui` `long_date.dart` is marked INTERIM for ZOD-L10-010). So the effect of the toggle on displayed dates is ZOD-L10-010's job; this plan stores and exposes the setting.

## Decisions

Owner decisions (2026-12-30): **O1** one plan for SET-002 and L10-003. **O2** "System" stores `system` and follows the device: at each launch the device language is resolved (he/en, English fallback); a device-language change while the app runs applies on the next launch.

Defaults (the owner may change them):

- **D1. Language values:** `LanguageChoice { system, hebrew, english }`, saved as `system`, `he`, `en`. First launch still saves a concrete `he`/`en` (ZOD-L10-002), so the mock's selected "English" stays right; System is chosen explicitly.
- **D2. Unknown saved value** (hand-edited, newer app) is a first launch, as today; `system` is now valid.
- **D3. Date order:** `enum DateOrder { dayMonthYear, monthDayYear }` in `shared_ui` (pure, no state), saved under `dateOrder` as `dmy` / `mdy`; default `dmy` (the mock selects it); unknown value gives `dmy` and writes nothing. The control stays enabled in a Hebrew UI (it only stores the English preference; the hint says Hebrew is fixed).
- **D4. Where consumers read it:** `dateOrderProvider` lives in the app layer for now. ZOD-L10-010 (every date through one utility, used by feature packages) chooses how the feature packages receive it; the enum in `shared_ui` is what it will consume. Recorded in L10-010's notes.
- **D5. Time zone row:** the value is "Device, {zone} ({offset})", or "Device ({offset})" when the name is unknown; the offset is the one in force now (follows daylight saving, NFR-A3). The hint is the mock's "4-hour steps are measured in absolute time".
- **D6. Strings:** per row; the Hebrew of the two hints and of the no-name zone value is the owner's (O3, approved 2026-12-30, exact text in the task 4 tests).
- **D7. Criterion 2 of SET-002** ("date order only affects English; Hebrew stays day.month.year") moves to ZOD-L10-010 (owner decision O4, option (c), 2026-12-30); SET-002's criterion now reads "stores and exposes the date-order setting, and the panel states that Hebrew is fixed". Both task files, `TASKS.md` and the dependency references are updated.

## Design

- `lib/src/localization/language_choice.dart`: `enum LanguageChoice`; `LanguageChoice? languageChoiceFromName(String?)`, `String languageChoiceName(LanguageChoice)`; `Locale localeFor(LanguageChoice, List<Locale> deviceLocales, List<Locale> supported)`; `LanguageChoiceController extends Notifier<LanguageChoice>` with `choose(LanguageChoice)` (writes the name through the queue, no-op when unchanged, keeps the value when the write throws `StorageException`; for `system` it **invalidates `deviceLocalesProvider` and then reads it**, so an explicit choice uses the phone's language now), `replaceWith(LanguageChoice, Locale)` (no write) and `reset(LanguageChoice, Locale)`; `initialLanguageChoiceProvider`, `languageChoiceProvider`.
- **One source of truth (I2):** `choose`, `replaceWith` and `reset` each change the choice **and** `appLocaleProvider` in one synchronous step; import and wipe make that single call and no longer call `appLocaleProvider.notifier.set` themselves. `initialAppLocaleProvider` stays and is still fed by `loadLanguageStart().locale`.
- `language.dart`: `loadLanguageStart({store, deviceLocales, supported}) -> Future<({LanguageChoice choice, Locale locale})>`; `loadOrDetectLanguage` becomes a thin wrapper returning `.locale`, so existing callers and tests keep working. `system` saved: resolve from the device, write nothing. The choice is always concrete: an unreadable store, an unknown saved value, or a first launch gives the detected language as `hebrew`/`english`. The wipe's `settingsStore == null` path and its `languageBug` fallback derive the choice from `resolveDeviceLanguage` and set both choice and locale.
- `lib/src/settings/date_order_store.dart`: `dateOrderKey`, `dateOrderFromName`, `dateOrderName`, `loadDateOrder(SettingsStore)`, `DateOrderController` (`set`, `replaceWith`, `reset`), `initialDateOrderProvider`, `dateOrderProvider`.
- `lib/src/settings/language_region_panel.dart`: `LanguageRegionPanel` (a `ConsumerWidget`), four `SettingsRow`s in the mock's order; replaces the empty panel in `settings_screen.dart`.
- Wiring: `bootstrap.dart` loads both and overrides `initialLanguageChoiceProvider`, `initialDateOrderProvider`; `import_backup.dart` `_showSettings` and `delete_all_data.dart` replace/reset both; `backup_file.dart` adds `dateOrderKey.name: String`.

## Steps

### Task 1: language choice and its persistence (L10-003, TDD)

**Files:** create `lib/src/localization/language_choice.dart`; modify `language.dart`; tests `test/localization/language_choice_test.dart`, extend `test/localization/` language tests (find with `grep -rln loadOrDetectLanguage test`).
**Interfaces:** produces `LanguageChoice`, `languageChoiceProvider`, `LanguageChoiceController.choose/replaceWith/reset` (the latter two take a `Locale`), `loadLanguageStart`.

- [ ] Failing tests: `loadLanguageStart` with saved `system` gives `(system, resolved device locale)` and writes nothing; saved `he` gives `(hebrew, he)`; unset detects, saves the concrete code, and gives that choice; saved `fr` or a wrong type is a first launch (saves concrete); unreadable store resolves from the device and writes nothing. `choose(english)` sets `appLocaleProvider` to `en` and writes `en`; `choose(system)` with device `[he]` sets `he` and writes `system`; choosing the current value writes nothing; a write that throws `StorageException` keeps the new language for the session; three quick `choose` calls end with the last value shown and stored, in order. `choose(system)` after the device list changed from `[en]` to `[he]` while the app ran sets `he` (I1). `replaceWith` and `reset` set choice and locale together and write nothing. An unreadable store, an unknown value and a first launch each give a concrete choice. Also note, in the file's doc comment, that ZOD-SET-007 (`UserSettings`) must use these functions for `language`, as `theme_mode_provider.dart` does for its key.
- [ ] Run `cd apps/astro_mobile; ../../.fvm/flutter_sdk/bin/flutter test test/localization/language_choice_test.dart`. Expected: FAIL (missing library).
- [ ] Implement per Design. `choose` uses `ref.read(deviceLocalesProvider)` and `ZodiannLocalizations.supportedLocales`.
- [ ] Re-run the new file and the existing language tests. Expected: PASS. Commit `feat(ZOD-L10-003): the language choice and its persistence`.

### Task 2: date order setting (TDD)

**Files:** create `packages/shared_ui/lib/src/l10n/date_order.dart` (export from `shared_ui.dart`), `lib/src/settings/date_order_store.dart`; test `test/settings/date_order_store_test.dart`.

- [ ] Failing tests (in-memory store as in `square_defaults_store_test.dart`): empty store gives `dayMonthYear` and writes nothing; saved `mdy` loads; unknown or wrong-typed value gives `dayMonthYear`; a read that throws `StorageException` gives `dayMonthYear`; `set(monthDayYear)` writes `mdy` only, writes nothing when unchanged, keeps the value when the write throws, consecutive writes land in order; `replaceWith` and `reset` write nothing.
- [ ] Run the file. Expected: FAIL. Implement. Re-run: PASS. Commit `feat(ZOD-SET-002): the English date-order setting`.

### Task 3: bootstrap, backup, import and delete-all (TDD)

**Files:** modify `bootstrap.dart`, `backup_file.dart`, `import_backup.dart`, `delete_all_data.dart`; tests `test/storage/bootstrap_language_test.dart`, extend the backup, import and delete-all tests found by `grep -rln "squareDefaultModeKey\|themeKey" test`.

- [ ] Failing tests: a store holding `system` makes a container built from `bootstrapOverrides` start with `languageChoiceProvider == system` and `appLocaleProvider` = the device locale; `dateOrder=mdy` starts as `monthDayYear`; `BackupFile` accepts `language: system` and `dateOrder: mdy` and rejects `dateOrder: 3`; an import of a backup with `language: system, dateOrder: mdy` shows both at once (choice, locale, order) with no restart; "Delete all data" returns the choice to the detected concrete language and the order to `dmy`, and a write queued meanwhile is discarded (existing wipe test pattern); an import without `dateOrder` while the current order is `mdy` ends at `dmy` (`_showSettings` calls `replaceWith(await loadDateOrder(store))`, not only the keys present); an import with `dateOrder: "zzz"` ends at `dmy`; an import with no `language` key applies the concrete device language; an export after `set(monthDayYear)` carries `dateOrder: "mdy"` (confirm the snapshot has no key allow-list); a wipe with a null settings store, and a wipe whose language load throws a bug, each set both choice and locale; `controllers_reset_test.dart` covers `reset` of both new controllers. The overrides-count assertions change at two sites: `test/app_shell_test.dart:171` (`+17` becomes `+19`) and `:215` (`+16` becomes `+18`), because `bootstrapOverrides` gains `initialLanguageChoiceProvider` and `initialDateOrderProvider`. `test/di/astronomy_swap_test.dart:124` counts `appOverrides` (3) and does not change. Confirm by running.
- [ ] Run these files. Expected: FAIL. Implement the wiring (loaders in `bootstrapOverrides`; `replaceWith` in `_showSettings`; `reset` in the wipe). Re-run: PASS. Commit `feat(ZOD-SET-002): load, back up and reset the language and date order`.

### Task 4: the panel (TDD, with copy)

**Files:** create `lib/src/settings/language_region_panel.dart`; modify `settings_screen.dart`, both ARB files, regenerated l10n; tests `test/settings/language_region_panel_test.dart`, `packages/shared_ui/test/l10n/settings_language_region_test.dart`; update `settings_screen_test.dart` (the panel no longer empty).
**New keys** (each with an `@` description naming the kit key): `settingsLanguageLabel`, `settingsLanguageSystem`, `settingsLanguageHebrew` ("עברית" both languages), `settingsLanguageEnglish` ("English" both), `settingsDateOrderLabel`, `settingsDateOrderHint`, `settingsDateOrderDmy`, `settingsDateOrderMdy`, `settingsTimeFormatLabel`, `settingsTimeFormatValue`, `settingsTimeZoneLabel`, `settingsTimeZoneHint`, `settingsTimeZoneValue({zone, offset})`, `settingsTimeZoneValueNoName({offset})`.

- [ ] Failing tests: four rows in order with the English and Hebrew copy above; tapping עברית re-renders the open Settings screen in Hebrew at once (right-to-left, the panel title now "שפה ואזור"), no restart, and writes `he`; tapping System selects System; the selected segment follows the saved choice; the date-order control stores `mdy`, and in a Hebrew UI the row is still shown with the hint and storing works; the time-format row is read-only text; the zone row shows "Device, Asia/Jerusalem (UTC+2)" for a fake zone and, for a DST zone, the offset at the clock's "now" (UTC+3 in summer, UTC+2 in winter); no name gives "Device (UTC+2)"; at 320 dp and text scale 2.0, in Hebrew and English, the language control and date-order control do not overflow and no label ellipsizes (same harness as `appearance_panel_test`).
- [ ] Run the files. Expected: FAIL. Implement the panel (control placement `endBelowOnPhone` for both segmented rows; Latin runs isolated as in `WheelTimeZoneLabel`) and the keys; regenerate with `cd packages/shared_ui; ../../.fvm/flutter_sdk/bin/flutter gen-l10n`, then run `l10n:check` from the repository root (`dart run melos run l10n:check`, defined in the root `pubspec.yaml`). The language segments have **no icons** (the mock shows text only; `ZodiannSegment.icon` is optional). The zone value reads the offset at `wheelClockProvider()` ("now"), **not** at the wheel's chosen moment as `WheelTimeZoneLabel` does, and is read at build time (it does not refresh at a daylight-saving boundary while the screen stays open). Re-run: PASS. Commit `feat(ZOD-SET-002): the Language and region panel`.

### Task 5: relaunch, whole-app check and documentation

- [ ] Test `test/settings/language_restart_test.dart` (pattern of `theme_restart_test.dart`): choose Hebrew, rebuild from the same store through `bootstrapOverrides`, the app starts in Hebrew; choose System with device `[en]`, relaunch with device `[he]`, the app starts in Hebrew (O2).
- [ ] Mid-interaction switch: pump the wheel screen, switch language through the controller while a drag is held: `tester.startGesture` on the wheel canvas, `moveBy`, switch language, `pump`, expect `tester.takeException() == null` and the wheel strings in the new language, then release (L10-003 detail). Add the `dateOrder` owner note for ZOD-SET-007 in `date_order_store.dart`, as `square_defaults_store.dart` does for its keys.
- [ ] Full runs, one package at a time: `apps/astro_mobile` `flutter test --concurrency=2`; `packages/shared_ui` `flutter test`; root `.fvm/flutter_sdk/bin/dart test test/architecture`; `dart run melos run lint`. Record exit codes and counts.
- [ ] Phone check (physical device, side by side package `com.zodiann.app.devicetest`, `-d <device id>`): Settings, switch System, עברית, English; relaunch keeps the choice; the Square and Wheel screens follow at once; date order toggle; Hebrew and large text.
- [ ] Documentation: both task files (status, completion notes, the dependency cycle note, L10-010 and ZOD-DAT-008 notes), `TASKS.md` rows and the cycle claim at line 449, `PROGRESS.md` (Current Task, Technical Decisions, Verification, Git State). Then the independent whole-branch review, commit and push per the lifecycle.

## Test requirements

Every task above starts from a failing test and states the expected failure. Regression: the existing language, import, delete-all, backup and settings-screen tests must pass unchanged except the ones named.

## Review Focus

- A saved `system` must survive launch and a wipe-free relaunch; the old loader would have overwritten it (Task 1).
- A language change while a screen is mid-gesture must not throw (Task 5).
- An import carrying `language: system` or a `dateOrder` must show at once and not wait for a restart (Task 3, the ZOD-DAT-008 note).
- Delete-all must reset the choice and the order, and discard a write queued during the wipe (Task 3).
- The zone row must follow daylight saving and show the offset alone when the name is unknown (Task 4).
- Hebrew at 2.0 text scale and 320 dp must not clip the three language segments (Task 4).

## Acceptance mapping

- SET-002 criterion 1 / L10-003 criterion 1 (immediate, no restart): Task 4 re-render test, Task 5 mid-interaction test and the phone check.
- L10-003 criterion 2 (persists): Task 1 persistence tests, Task 5 relaunch test.
- SET-002 criterion 2 (reworded, option (c)): Tasks 2 and 4 store and expose the setting and state that Hebrew is fixed; the displayed-date half is ZOD-L10-010's criterion.

## Execution mode

Sequential, native (`executing-plans`). No independent work: Tasks 1 to 4 share `language.dart`, `bootstrap.dart`, the ARB files and the panel.

## Risks

- Changing `loadOrDetectLanguage`'s contract touches `main()`, import and wipe; mitigated by the wrapper and the Task 3 tests.
- The Hebrew hints are not in the kit; the owner approved them on 2026-12-30 (O3).
- iOS not verified (no Mac).

## Open decisions

- **O3 (resolved 2026-12-30).** The owner approved the Hebrew copy: date-order hint, time-zone hint and the unknown-zone value, as pinned in `settings_language_region_test.dart`.
- **O4 (resolved 2026-12-30).** Option (c): the displayed-date criterion moves to ZOD-L10-010; SET-002 stores and exposes the setting.

## Plan review

### Round 1 (2026-12-30): needs user decision

Verdict: no Critical findings; corrections applied; two product-owner items open.

- **I1** (Important, `choose(system)` could read a stale cached device-language list): applied (invalidate then read, plus a test).
- **I2** (Important, two sources of truth for the language): applied (choice and locale change in one step; callers make one call; concrete-choice, null-store and `languageBug` paths specified and tested).
- **I3** (Important, overrides-count assertions under-specified): applied (sites named, expected `+19` and `+18`); round 2 corrected the sites to two (see I5).
- **I4** (Important, import and wipe tests missed an absent or unknown key): applied (four tests added).
- **M1** to **M4** (Minor: regenerate command, no icons, "now" versus the wheel's moment, held-drag method, SET-007 note, reset test): applied.
- **UD1** (needs user decision, same as O4: SET-002 criterion 2 is closable only by ZOD-L10-010, which depends on SET-002, a second cycle): open. Options (a) Done with the criterion split in the notes, (b) In Progress until L10-010, (c) move the displayed-date half into L10-010's criteria and reword SET-002's to "the toggle stores and exposes the order" (the reviewer's recommendation; a criterion change that needs approval). The `TASKS.md:449` text will name both cycles.
- **UD2** (needs user decision, same as O3): the Hebrew copy is open.

### Round 2 (2026-12-30, focused on `2a689ddf..c9c3238f`): approve after corrections

I1 to I4 and M1 to M4 confirmed resolved against the code. New findings, all applied:

- **I5** (Important): `test/di/astronomy_swap_test.dart:124` counts `appOverrides` (3), not `bootstrapOverrides`, and does not change; only `app_shell_test.dart:171` and `:215` change (`+19`, `+18`). Applied in Task 3.
- **M5** (Minor): Task 1 Interfaces now lists `choose/replaceWith/reset`. Applied.
- **M6** (Minor): stale wording about `language` values and the import and wipe calls updated. Applied.

Open items for the user: UD1 (= O4, when SET-002 counts as Done) and UD2 (= O3, the Hebrew copy). The cycle's two rounds are used.
