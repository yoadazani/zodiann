# ZOD-SET-004 Square Defaults Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Fill the "Square defaults" panel of the Settings screen with three rows (default mode, default size, step in date-and-time mode), save them, and make a fresh Square screen open with them. The step becomes real Square state (`stepHours`), replacing the fixed constant 4.

**Architecture:** `feature_square` owns the contract: an immutable `SquareDefaults` value, a `squareDefaultsProvider` that holds the factory values by default, and a `stepHours` field on `SquareState`. `SquareController.build()` reads the provider once, so a state that exists is never reset. The app layer owns persistence: a `SquareDefaultsController` (Notifier) loads from and writes to `settingsStoreProvider` (the ZOD-SET-003 pattern), is bound in `bootstrapOverrides`, and overrides `squareDefaultsProvider`. The panel is a small `SquareDefaultsPanel` in `apps/astro_mobile/lib/src/settings/`, built from `SettingsRow`, `ZodiannSegmentedControl` and `ZodiannOrbStepper`.

**Tech Stack:** Flutter / Dart, Riverpod `Notifier`, `shared_storage` (`SettingsStore`, `SettingsKey<T>`), `shared_ui` (segmented control, orb stepper, ARB localization), `feature_square`, `gann_core`.

**Task:** `docs/development/settings-persistence/ZOD-SET-004-build-the-square-defaults-panel.md`. **Spec:** SQ-1, SQ-4, SQ-10, EX-12 (`assets/zodiann-specification.md`); `design-reference/zodiann/MASTER.md` §9. **Design:** `screens/04-settings_desktop_en_dark.png` (and the `he` variants); strings from `_source/kit.js` (`sqDefaults`, `defMode`, `defSize`, `stepHours`, `stepHoursV`, `numbers`, `dates`, `datetime`) and `_source/settings.html:57-60`.

## Global Constraints

- Feature code depends on `SettingsStore`, never on `shared_preferences` (DATA-1); `feature_square` must not import the app layer or `shared_storage` (it gets values through a provider).
- ARCH-3: the Square screen's state stays in exactly one provider (`squareStateProvider`); `squareDefaultsProvider` is a read-only input, not screen state (the guard `square_single_provider_test.dart` is extended in Task 1 to say so).
- No text literal in widgets and no colour or dimension literal (guards `no_text_literals_test.dart`, `color_literals_test.dart`, `dimension_literals_test.dart`); every string is an ARB key in both `app_en.arb` and `app_he.arb` (key-parity guard).
- Controls keep the 44 px touch target; directional widgets only (Hebrew mirrors by itself; numbers like `9×9` stay left to right).
- Storage failures never stop the app: the store reports them to the banner (ZOD-NFR-014); callers show no second error.
- Tests: low-memory machine, run one package at a time; call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`); never overwrite or remove an installed app on a device (memory notes).
- No public-repo device identifiers in any doc or commit (memory note).

## Facts established while planning (2026-12-21)

- **Dependencies are Done:** ZOD-SET-001 (panel, row, screen), ZOD-UI-006 and ZOD-UI-016 (segmented control), ZOD-SQR-001 (mode switcher). ZOD-SET-003 is merged (PR #154): `settingsStoreProvider`, `SettingsValue`, `AppearancePanel` are on `main`. Base: `main` at `3527243`.
- `SquareState` (`feature_square/lib/src/state/square_state.dart`) holds `mode`, `size`, `customSize`, `anchor`, `pickedCell`. Fresh values come from the constants `defaultSquareMode = SquareMode.dates` and `defaultSquareSize = 17`; the file's own comment says "ZOD-SET-004 later seeds a fresh screen from the saved defaults".
- **The step is not state anywhere.** `squareStepHours = 4` (`square_derived.dart:96`, comment: "a later task that makes the step a state field replaces this constant") is read by: `SquareBoard` (`square_board.dart:259`, to `SquareCanvas.stepHours`), `squareCellDateLines` (`square_cell_details_text.dart`, two uses; callers `square_cell_labels.dart:53` and `square_cell_details_parts.dart:202`), `squareTodayCell` (`square_today.dart:31`; callers `square_show_today.dart:63` and `square_today_host.dart:116`) and the doc of `squareShowTodayPlan`. Tests that name it: `square_board_test`, `square_cell_semantics_test`, `square_cell_date_lines_test`, `square_show_today_test`, `square_today_summary_test`.
- `SquareCanvas` and the label cache already take `stepHours` as an input and key on it, so a changed step reaches the labels with no canvas change (ZOD-SQR-020 note from ZOD-SQR-005).
- `SquareConfig.stepHours` (gann_core, default 4, must be at least 1) already exists; a saved square carries its own. There is no saved-squares feature yet, so "not existing saved ones" holds by construction; a test pins that applying defaults only happens in `SquareController.build()`.
- The segmented-control labels exist: `squareModeNumbers`, `squareModeDates`, `squareModeDateTime` (mode), and the size field builds `'${side}×${side}'` from numbers (no ARB key). Per ZOD-SET-003 D-note, strings are per row, so this panel adds its own keys even where the English text equals a Square-screen key.
- `ZodiannOrbStepper({value: double, min, max, step, onChanged, valueLabel, decrementLabel, incrementLabel, semanticLabel})` is documented as knowing nothing about orbs; bounds, step and the formatted label come from the caller.
- Design: the mock shows the step row as a read-only "4 hours" (`.ro`); the owner chose an editable row (below). Mode and size rows are segmented controls with no icon. Hebrew: ברירות מחדל לריבוע / מצב ברירת מחדל / גודל ברירת מחדל / צעד במצב תאריך ושעה / 4 שעות.
- A first launch saves nothing. Spec SQ-1/SQ-4 name no starting mode or size.

## Decisions

Owner decisions (2026-12-21, asked before this plan):

- **O1. The step row is editable**, not the mock's read-only value. Control: `ZodiannOrbStepper` (− value +), whole hours **1 to 24**, step 1, default 4. There is no mock of this control; the owner will judge it (open item, see below).
- **O2. The step is real state.** `SquareState.stepHours` is seeded from the saved default and replaces `squareStepHours` in the board, details, labels and today/"show up to now" planning, so a fresh Square screen uses the saved step.
- **O3. Factory defaults when nothing is saved:** Dates, 17×17, 4 hours (today's behaviour, not the mock's highlighted 9×9).

Plan defaults (the owner may change them):

- **D1. Defaults seed a Square state when it is created, and never reset one.** `SquareController.build()` calls `ref.read(squareDefaultsProvider)` (not `watch`). The state provider is root-scoped and lives for the session, so a Square screen the user has already opened keeps its mode, size and step; a change in Settings applies to the Square screen the next time its state is created (first open of the session, or next app start). No "reset the square" side effect. Criterion 1 ("opening the Square screen fresh") is read this way. If the owner wants a visited screen to follow the new default at once, that is a separate behaviour (it would discard the user's work) and needs approval.
- **D2. Defaults contract lives in `feature_square`**: `SquareDefaults({mode, size, stepHours})`, a `squareDefaultsProvider` (`Provider<SquareDefaults>`, default `squareFactoryDefaults`), constants `minSquareStepHours = 1`, `maxSquareStepHours = 24`, `defaultSquareStepHours = 4`. The constructor asserts a valid triple (size one of the four presets; step in range). The app overrides the provider; nothing else writes it.
- **D3. Size default is a preset only** (9, 13, 17, 21): the row is the four-segment control of the mock, with no Custom segment. A saved size that is not a preset reads as the factory 17.
- **D4. Persistence in this task, under three keys:** `squareDefaultMode` (`SettingsKey<String>`, the `SquareMode` names `numbers`, `dates`, `datetime`), `squareDefaultSize` (`SettingsKey<int>`), `squareDefaultStepHours` (`SettingsKey<int>`). Acceptance and ZOD-SET-007 timing are as for the theme (D2 of ZOD-SET-003): ZOD-SET-007 folds them into `UserSettings` (note added to its task file in Task 7). A missing, wrong-typed, unknown or out-of-range value falls back **field by field** to the factory value and writes nothing; a `StorageException` for one key falls back for that key. One owner for the format: `squareDefaultsFromParts` / the key constants.
- **D5. Write only the changed key; chain writes** (as `ThemeModeController`): state first, then an ordered write; `StorageException` caught (already reported to the banner), any other error rethrown into the zone. Choosing the current value does nothing.
- **D6. Step display and copy.** Value label: "4 hours" / "4 שעות", one hour "1 hour" / "שעה אחת", two hours in Hebrew "שעתיים", via an ICU plural in both ARB files (the `squareHoursAfter` precedent); the singular and the dual are not in `kit.js`, so **they are an approved-copy exception needing owner approval** (open item O2). The stepper buttons need two screen-reader labels: "Decrease step hours" / "Increase step hours" (Hebrew in Task 5) (open item O2).
- **D7. Mode and size rows reuse the same value types as the Square screen** (`SquareMode`, an int side) so no mapping layer is needed; the labels are this panel's own keys.
- **D8. No change to the Square screen's controls.** The Square screen still has no step control; it shows what the state holds. Editing the step per square is a later task (saved squares / export).

## Execution mode

Sequential, native (`executing-plans`). No subagents: Tasks 1 to 3 change the same package and each depends on the last; Tasks 4 to 6 share the app files. Review gates (plan review, whole-branch code review) apply in full.

## File Structure

| File | Change |
|---|---|
| `packages/feature_square/lib/src/state/square_defaults.dart` | **new**: `SquareDefaults`, `squareFactoryDefaults`, bounds, `squareDefaultsProvider` |
| `packages/feature_square/lib/src/state/square_state.dart` | `stepHours` field (ctor, `copyWith`, `==`, `hashCode`, `toString`); `build()` seeds from the defaults; constants `defaultSquareMode`/`defaultSquareSize` move to `square_defaults.dart` (re-exported) |
| `packages/feature_square/lib/src/state/square_derived.dart` | remove `squareStepHours` |
| `.../state/square_today.dart`, `square_show_today.dart` | take `stepHours` |
| `.../details/square_cell_details_text.dart`, `square_cell_details_parts.dart`, `board/square_cell_labels.dart` | take / read `stepHours` |
| `.../board/square_board.dart`, `today/square_today_host.dart` | read `state.stepHours` |
| `packages/feature_square/lib/feature_square.dart` | export `square_defaults.dart` |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated) | new `settingsSquare*` keys (Task 5) |
| `apps/astro_mobile/lib/src/settings/square_defaults_store.dart` | **new**: keys, `loadSquareDefaults`, `SquareDefaultsController`, `savedSquareDefaultsProvider`, `initialSquareDefaultsProvider` |
| `apps/astro_mobile/lib/src/settings/square_defaults_panel.dart` | **new**: the panel |
| `apps/astro_mobile/lib/src/settings/settings_screen.dart` | use the panel |
| `apps/astro_mobile/lib/src/bootstrap.dart` | load, bind, override `squareDefaultsProvider` |
| tests | see tasks |
| `docs/development/settings-persistence/ZOD-SET-007-*.md`, `ZOD-SET-004-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | Task 7 |

## Tasks

### Task 1: the defaults contract and `SquareState.stepHours` (TDD)

- [ ] Failing tests (`feature_square/test/state/square_defaults_test.dart`, `square_state_test.dart`):
  - `squareFactoryDefaults` is Dates, 17, 4; `SquareDefaults` asserts (debug) a non-preset size, a step outside 1..24;
  - `SquareController.build()` with `squareDefaultsProvider` overridden to `(numbers, 9, 6)` gives a state with those values (anchor still today); with no override it equals today's fresh state plus `stepHours == 4`;
  - the controller **reads**, not watches: overriding then changing the provider's value (via a container with a mutable source) leaves an existing state untouched;
  - `SquareState` equality, `hashCode`, `copyWith(stepHours:)` include the step; `stepHours < 1` asserts.
- [ ] Run, confirm they fail for the right reason (no such symbols).
- [ ] Implement `square_defaults.dart` and the `SquareState`/`build()` changes; export it. Extend `test/architecture/square_single_provider_test.dart` so `squareDefaultsProvider` is the one allowed second provider, and say why in a comment (input, not screen state).
- [ ] Run the package's tests for `state/`; commit `feat(ZOD-SET-004): square defaults contract and stepHours state`.

### Task 2: replace the `squareStepHours` constant (TDD)

- [ ] Failing tests first: change the five existing tests that name `squareStepHours` to pass an explicit step, and add a case at step 6 for each: `squareTodayCell` (datetime, 6 h blocks), `squareShowTodayPlan` (side for a 6 h block), `squareCellDateLines` (date, time and "N hours after" at 6), the board's canvas label for cell 2 at 6 h, `SquareController.showUpToToday` with `stepHours: 6` (T-EX-3's UI counterpart).
- [ ] Run, confirm failures (compile errors on the new parameters count as the expected reason; confirm each new behavioural test fails on the old constant, by running it against a stash of the implementation, or note that it cannot compile and was observed after adding only the signature).
- [ ] Implement: add `required int stepHours` to `squareTodayCell`, `squareShowTodayPlan`, `squareCellDateLines`; callers pass `state.stepHours` (board, today host, `showUpToToday`, labels and details parts). Delete `squareStepHours` and fix the doc comments that name it.
- [ ] Add an architecture guard (`test/architecture/square_step_hours_state_test.dart`): no identifier `squareStepHours` in `feature_square/lib` and no integer literal `4` passed as `stepHours:`.
- [ ] Run `feature_square` tests in full (one package at a time), `flutter analyze` for it; commit `refactor(ZOD-SET-004): the step hours come from the square state`.

### Task 3: persistence of the defaults in the app (TDD)

- [ ] Failing tests (`apps/astro_mobile/test/settings/square_defaults_store_test.dart`, with the in-memory store the ZOD-SET-003 tests use):
  - `loadSquareDefaults` of an empty store is the factory defaults and writes nothing;
  - saved `(numbers, 9, 6)` loads exactly; unknown mode string, non-preset size, step 0 or 25, wrong-typed value each fall back **for that field only**; a store whose read throws `StorageException` for one key falls back for that key and still reads the others;
  - `SquareDefaultsController.setMode/setSize/setStepHours` update state, write only that key, write nothing when the value is unchanged, and keep the new value when the write throws `StorageException`; consecutive writes land in order;
  - an invalid argument (size 10, step 0, step 25) throws `ArgumentError` and changes nothing.
- [ ] Confirm failures; implement `square_defaults_store.dart` (D4, D5).
- [ ] Bootstrap: load before the first frame and override `initialSquareDefaultsProvider` and, in `bootstrapOverrides`, `squareDefaultsProvider.overrideWith((ref) => ref.watch(squareDefaultsSettingProvider))`. Test in `test/storage/bootstrap_square_defaults_test.dart`: a saved `(numbers, 13, 8)` in the store makes the **real** `squareStateProvider` of a container built from `bootstrapOverrides` start as `numbers`, 13, step 8 (this pins the wiring, so a forgotten override cannot go unnoticed), and a defaults change after the state exists does not change it (D1).
- [ ] Run the app's settings and storage tests; commit `feat(ZOD-SET-004): save and load the square defaults`.

### Task 4: the strings (both languages)

- [ ] Add to `app_en.arb` and `app_he.arb`: `settingsSquareModeLabel` ("Default mode" / "מצב ברירת מחדל"), `settingsSquareModeNumbers`, `settingsSquareModeDates`, `settingsSquareModeDateTime` (kit `numbers`, `dates`, `datetime`), `settingsSquareSizeLabel` ("Default size" / "גודל ברירת מחדל"), `settingsSquareStepLabel` ("Step in date and time mode" / "צעד במצב תאריך ושעה"), `settingsSquareStepValue` (ICU plural `hours`: en `=1{1 hour} other{{hours} hours}`, he `=1{שעה אחת} =2{שעתיים} other{{hours} שעות}`), `settingsSquareStepDecrease`, `settingsSquareStepIncrease` (screen-reader labels). Each with a `description` naming the kit key, and the "not in the kit" note for the singular, dual and the two button labels.
- [ ] Regenerate localizations; run the ARB parity and the text-literal guards. Test (`shared_ui/test/l10n/settings_square_defaults_test.dart`) pins the kit strings in both languages (4 → "4 hours" / "4 שעות"; 1, 2 and 24) so the copy cannot drift.
- [ ] Commit `feat(ZOD-SET-004): strings for the square defaults panel`. **Copy gate:** the non-kit strings (D6) are listed for the owner in the plan presentation; do not merge them without approval.

### Task 5: the panel (TDD, widget tests)

- [ ] Failing tests (`apps/astro_mobile/test/settings/square_defaults_panel_test.dart`, using `settings_harness.dart`):
  - rows in order: mode, size, step; the panel title still reads "Square defaults";
  - the controls show the saved/loaded values (Dates, 17×17, 4 hours by default; mode and size segments marked selected through semantics);
  - tapping a mode segment, a size segment, and the stepper's + and − update the provider and write the right key; the stepper's − is inert at 1 and + at 24 (bounds);
  - a defaults change does not alter an existing `squareStateProvider` value, and a fresh container sees the new defaults (criteria 1 and 2 through the real providers);
  - Hebrew: the labels, the mirrored segmented order, the stepper's minus button on the right, and `4 שעות`, `שעתיים` as the label at 2; phone and desktop widths and text scale 2.0 have no overflow (the row's `endBelowOnPhone` placement for the two segmented controls; the stepper is a small control that stays at the end);
  - golden specs for the panel in the four dark/light × EN/HE combinations, per the `shared_ui` golden harness rule **only if** the harness covers app-level widgets (check `test/golden` first; otherwise widget-level geometry assertions only and record it).
- [ ] Confirm failures; implement `SquareDefaultsPanel` and use it in `SettingsScreen` in place of the empty panel; update `settings_screen_test.dart` and `settings_panel_test.dart` expectations that counted empty panels.
- [ ] Run the app's settings tests; commit `feat(ZOD-SET-004): the square defaults panel`.

### Task 6: end-to-end persistence and Square screen check (TDD)

- [ ] Test `square_defaults_restart_test.dart` (the `theme_restart_test.dart` pattern): pump the app with a real in-memory store, change the three defaults in Settings, "restart" (a new container from `bootstrapOverrides` on the same store), open the Square screen and assert the mode control, size field and a date-and-time cell label (step 6) use the saved values. Also: with a square that was already open before the change, nothing moved (D1).
- [ ] Run `apps/astro_mobile` tests; `feature_square` and `shared_ui` tests; `dart test test/architecture`; `flutter analyze` and `dart format --set-exit-if-changed` (`melos run lint`), one package at a time, exit codes recorded.
- [ ] Commit `test(ZOD-SET-004): defaults survive a restart and seed a fresh square`.

### Task 7: independent review, device check, records

- [ ] One independent whole-branch review by a fresh reviewer (`requesting-code-review`); address Critical and Important findings test-first.
- [ ] Device check on the physical phone (no emulator, never overwrite or remove the installed app, `-d <device id>`): change the three defaults in English and Hebrew, restart the app, open the Square screen; look at the stepper in both themes and at the large text scale. Record what was and was not checked.
- [ ] Records: task file (status, criteria with evidence, notes), `docs/development/TASKS.md`, `docs/PROGRESS.md` (Current Task, Completed Tasks with commands, results and commit, Technical Decisions D1/D2/D4, Architecture Conventions: "the defaults provider contract", Git State); a note in `ZOD-SET-007-*.md` that the three keys must be folded into `UserSettings` (through the loader and constants, with the controller stopping its own writes in the same change); a note in `ZOD-SQR-020`/`ZOD-XLS-003` that `SquareState.stepHours` and the saved step are the source of the export's `StepHours` default. No approval history in the docs.
- [ ] Push the branch, open the PR, record the link; do not merge.

## Acceptance mapping

| Criterion | How it is met and tested |
|---|---|
| 1. A fresh Square screen uses these defaults | Task 1 (`build()` seeds mode, size, step), Task 3 (real wiring through `bootstrapOverrides`), Task 6 (restart then open the screen) |
| 2. Changing the step changes the default for new squares, not saved ones | Task 1 and 3 (a created state is never reset; defaults are read once), Task 6; there is no saved-squares feature yet, and a saved `SquareConfig` carries its own `stepHours` (noted in Task 7 records) |
| Design match | Task 5 (rows, order, labels, control types) and Task 7 (device) |

## Risks and open items for the owner

- **O1 (design):** the editable step control has no mock; it is the orb stepper (− 4 hours +) in the row's end slot. Judge it on the device.
- **O2 (copy):** the non-kit strings of D6 (the singular "1 hour" / "שעה אחת", the Hebrew dual "שעתיים", the two stepper button labels) need approval before merge.
- **O3 (behaviour, D1):** a Square screen opened earlier in the same session keeps its values after a change in Settings; the change shows up when the state is next created. Confirm that is acceptable.
- Risk: removing `squareStepHours` touches several files and tests in `feature_square`; Task 2 is mechanical but wide, and the architecture guard prevents a silent fallback to 4.
- Risk: `ZodiannOrbStepper` is built for aspect orbs; if its 36 px box or value width does not fit a row end on a phone at large text, the row uses the `endBelowOnPhone` placement; Task 5 measures this.
- Out of scope: a step control on the Square screen, saved squares, export (`StepHours` cell), the `UserSettings` fold (ZOD-SET-007), the Language row (ZOD-SET-002).
