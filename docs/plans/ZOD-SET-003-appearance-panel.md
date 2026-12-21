# ZOD-SET-003 Appearance Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Fill the Appearance panel of the Settings screen: a System / Dark / Light theme control that re-themes the running app at once and survives a restart, and a read-only "Reduced motion: Follows the system setting" row.

**Architecture:** The theme choice stays in the app layer's `themeModeProvider` (no feature package needs it; the Settings screen lives in the app). The provider gains a startup value (read from storage in `bootstrapOverrides`, as the language is) and writes every change through a new app-level `settingsStoreProvider`. The panel is a small `AppearancePanel` widget in `apps/astro_mobile/lib/src/settings/`, built from `SettingsRow` (ZOD-SET-001) and `ZodiannSegmentedControl` (ZOD-UI-006 / UI-016).

**Tech Stack:** Flutter / Dart, Riverpod `Notifier`, `shared_storage` (`SettingsStore`, `SettingsKey<T>`), `shared_ui` (segmented control, `ZodiannIcons`, ARB localization).

**Task:** `docs/development/settings-persistence/ZOD-SET-003-build-the-appearance-panel.md`. **Spec:** NFR-X6 (`assets/zodiann-specification.md`); `design-reference/zodiann/MASTER.md` §9. **Design:** `screens/04-settings_desktop_en_dark.png`, `04-settings_desktop_he_dark.png`, `04-settings_desktop_he_light.png`; strings from `_source/kit.js` (`appearance`, `theme`, `dark`, `light`, `motionPref`, `motionPrefV`) and `_source/settings.html:56`.

## Global Constraints

- Feature code depends on `SettingsStore`, never on `shared_preferences` (DATA-1). The app layer owns app-wide state (ARCH-3); feature packages never import it.
- No text literal in widgets and no colour or dimension literal (architecture guards `no_text_literals_test.dart`, `color_literals_test.dart`, `dimension_literals_test.dart`); every string is an ARB key in both `app_en.arb` and `app_he.arb` (key-parity guard).
- Controls keep the 44 px touch target; layout uses directional widgets only (Hebrew mirrors by itself).
- Storage failures never stop the app: the store reports them to the banner (ZOD-NFR-014); callers do not show a second error.
- Tests: low memory machine, run one package at a time; call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, see memory notes), and never overwrite or remove an installed app on a device.

## Facts established while planning (2026-12-21)

- **Dependencies are Done:** ZOD-SET-001 (panel, row, screen), ZOD-UI-006 and ZOD-UI-016 (segmented control), ZOD-FND-006 (storage). Base: `main` at `74d73c4`.
- `themeModeProvider` (`lib/src/theme/theme_mode_provider.dart`) is a `Notifier<ThemeMode>` with `set(mode)`, default `ThemeMode.system`, watched by `app.dart:29`. Nothing persists it. `test/theme_switch_test.dart` covers the live switch.
- **Persistence precedent:** the language is a `SettingsKey<String>('language')` (`localization/language.dart`), read in `bootstrapOverrides` and handed over as `appLocaleProvider.overrideWithValue(...)`. `bootstrapOverrides` receives the `SettingsStore` but no provider exposes it, so nothing in the widget tree can write a setting yet.
- ZOD-SET-007 (`UserSettings` wiring, not started) must include or migrate such keys (its 2026-11-23 note about the language key); the theme key follows the same rule.
- `SettingsScreen` builds `appearance` as `SettingsPanel(title: l.settingsPanelAppearance, children: const [])` (`settings_screen.dart:34`). `SettingsRow(label, hint, control, placement)` exists; `SettingsControlPlacement.endBelowOnPhone` is the segmented-control placement.
- `ZodiannSegmentedControl<T>({segments, value, onChanged, semanticLabel, ...})`, `ZodiannSegment<T>({value, label, icon})`; `ZodiannIcons.globe`, `.moon`, `.sun` exist.
- **Design:** Theme row: segmented control System (globe), Dark (moon), Light (sun), in that order. Reduced motion row: label, hint, and the read-only value at the end in `text-2` (the kit's `.ro`). Hebrew: ערכת נושא / מערכת, כהה, בהירה; תנועה מופחתת / לפי הגדרת המערכת / ניגון וסיבוב אוטומטי קופצים ללא אנימציה.
- **NFR-X6 in code:** the wheel's table and crossings panel, the square's board and scroller, the drawer route and the body chip read `MediaQuery.disableAnimationsOf(context)`. The row states the task's text; it adds no setting and overrides nothing. Verifying NFR-X6 across all motion belongs to the NFR tasks, not here.
- No ARB key for System / Dark / Light exists, and the Language row (ZOD-SET-002) needs its own "System": keys are per row, not shared, so each panel's strings can change alone.

## Decisions (defaults; the owner may change them)

- **D1. Provider contract stays app-level.** Only the app layer reads the theme, and the Settings screen is in the app, so no feature-accessible contract is needed. The doc comment on `themeModeProvider` is updated to say so (the placeholder wording is removed).
- **D2. Persist in this task, under its own key.** Acceptance requires restart persistence, and SET-007 comes later, so the choice is saved now as `themeKey = SettingsKey<String>('theme')` with the value `system`, `dark` or `light` (the `ThemeMode` names, never display text). SET-007 folds the key into `UserSettings` as it does the language.
- **D3. A store provider.** `settingsStoreProvider = Provider<SettingsStore?>((ref) => null)`, bound by `bootstrapOverrides` to the real store. `null` means "nothing is saved", which is what tests that pump `ZodiannApp` without overrides see (the `appLocaleProvider` pattern). A bootstrap test pins that the real startup binds it, so a forgotten binding cannot go unnoticed. SET-002 and later panels reuse it.
- **D4. Load before the first frame.** `initialThemeModeProvider` (a `Provider<ThemeMode>`, default `ThemeMode.system`) is overridden by `bootstrapOverrides` with the saved mode, so the app never flashes the wrong theme. A missing, unreadable or invalid saved value gives `system` and writes nothing (unlike the language, there is nothing to detect).
- **D5. Write on change, keep the change on failure.** `ThemeModeController.set(mode)` returns at once when `mode == state` (no rewrite); otherwise it updates state first, then writes. Writes are chained (each waits for the previous) so the last choice is the last stored, even on a real platform channel. Only `StorageException` is caught (the store already reported it to the banner); any other error is a bug and propagates. The UI never awaits the write.

## Design

Files:

```dart
// lib/src/theme/theme_mode_provider.dart (modified)
const SettingsKey<String> themeKey = SettingsKey<String>('theme');
ThemeMode themeModeFromName(String? name);      // 'dark'/'light'/'system'; null or anything else -> system
String themeModeName(ThemeMode mode);           // mode.name
Future<ThemeMode> loadThemeMode(SettingsStore store); // read themeKey; StorageException or invalid -> system; never throws StorageException
final Provider<ThemeMode> initialThemeModeProvider;    // default ThemeMode.system
// ThemeModeController.build() => ref.read(initialThemeModeProvider)
// ThemeModeController.set(ThemeMode) => no-op if equal; else state = mode; chained, unawaited write through settingsStoreProvider

// lib/src/storage/settings_store_provider.dart (new)
final Provider<SettingsStore?> settingsStoreProvider;

// lib/src/settings/settings_value.dart (new): the kit's read-only `.ro` value (small text, `text-2`, aligned to the end, wraps)
class SettingsValue extends StatelessWidget { const SettingsValue(this.text); final String text; }

// lib/src/settings/appearance_panel.dart (new)
class AppearancePanel extends ConsumerWidget { const AppearancePanel({super.key}); }
```

- `AppearancePanel` returns `SettingsPanel(title: settingsPanelAppearance, children: [themeRow, reducedMotionRow])`. `SettingsScreen` replaces its `appearance` panel with `const AppearancePanel()`; `SettingsScreen` becomes a `StatelessWidget` still (the panel is the consumer).
- Theme row: `SettingsRow(label: settingsThemeLabel, placement: endBelowOnPhone, control: ZodiannSegmentedControl<ThemeMode>(semanticLabel: settingsThemeLabel, value: ref.watch(themeModeProvider), onChanged: ref.read(themeModeProvider.notifier).set, segments: [system+globe, dark+moon, light+sun]))`.
- Reduced motion row: `SettingsRow(label: settingsReducedMotionLabel, hint: settingsReducedMotionHint, control: SettingsValue(settingsReducedMotionValue))`, placement `end`. The value is plain text, not focusable, not a control.
- New ARB keys (EN / HE), each with an `@key` description: `settingsThemeLabel` Theme / ערכת נושא; `settingsThemeSystem` System / מערכת; `settingsThemeDark` Dark / כהה; `settingsThemeLight` Light / בהירה; `settingsReducedMotionLabel` Reduced motion / תנועה מופחתת; `settingsReducedMotionHint` Playback and automatic rotation jump without animation / ניגון וסיבוב אוטומטי קופצים ללא אנימציה; `settingsReducedMotionValue` Follows the system setting / לפי הגדרת המערכת.

## Steps

- [ ] **1. Persistence core (TDD).** In `test/theme/theme_mode_persistence_test.dart`: `themeModeFromName` maps each name and falls back to `system` for null, `''`, `'DARK'`, `'sepia'`; `loadThemeMode` returns the saved mode, `system` for an unset key, `system` when the store throws `StorageException` of each kind (`unavailable`, `full`, `corrupt`, `unsupportedVersion`), and never writes. A controller test with an in-memory `SettingsStore`: `set(dark)` updates state and stores `'dark'`; a store that throws on write leaves the state at the new mode and throws nothing; with `settingsStoreProvider` null `set` still switches and writes nothing; `initialThemeModeProvider` overridden with `light` starts the controller on `light`; `set(current)` does not write; `set(dark)` then `set(light)` then `set(system)` leaves `'system'` stored, and a store whose first write completes last still ends on `'system'` (build the fake with a `Completer` held on the first write, not a fixed delay; the test fails against an unchained implementation). Tests flush the chained write (`await Future<void>.delayed(Duration.zero)` or a `Completer`-based fake) before asserting. RED, then implement the additions above in `theme_mode_provider.dart` and `settings_store_provider.dart`. Update the provider's doc comment (D1). GREEN; `test/theme_switch_test.dart` still passes.
- [ ] **2. Bootstrap wiring (TDD).** In `apps/astro_mobile/test/storage/bootstrap_theme_test.dart` (modelled on `bootstrap_failure_test.dart`, with `FakeEphemerisDependencies().dependencies`): `bootstrapOverrides` with a store holding `'light'` yields a container whose `themeModeProvider` is `ThemeMode.light` and whose `settingsStoreProvider` is that store; with an empty store, `system`; with a reporting store subclass that throws `unavailable` for `themeKey` only (the language read succeeds), `system` and `earlyStorageFailuresProvider` holds exactly that one failure; with a wrong-typed theme value (an int; the store throws `corrupt`), `system` and no banner (`bannerKindFor(corrupt)` is null). RED, then add `initialThemeModeProvider` and `settingsStoreProvider` overrides in `bootstrap.dart` (read the theme after the language, under the same reporter listener). GREEN.
- [ ] **3. Strings.** Add the seven ARB keys to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`; regenerate exactly as `fvm dart run melos run l10n:check` instructs (as ZOD-SET-001 did) and rerun it; the key-parity and no-literal guards pass (`.fvm/flutter_sdk/bin/dart test test/architecture`, from the repo root). Commit ARB and generated files together.
- [ ] **4. The panel (TDD).** `test/settings/appearance_panel_test.dart` (using `pumpAt` from `settings_harness.dart` with a `ProviderScope`): (a) EN shows Theme with System, Dark, Light and Reduced motion with its hint and "Follows the system setting"; HE shows the Hebrew strings and the panel mirrors (the control's `getTopLeft().dx` is less than the label's in HE, greater in EN, as in the screenshots); (b) the segment for the current mode is selected; tapping Light sets `themeModeProvider` to `light` and the app re-themes in the same pump sequence, no restart (use `ZodiannApp` with the real settings route and a recording store, as `theme_switch_test.dart` does with `stubRouter`; `pumpAt` fixes its `themeMode` and cannot show a re-theme, so it serves only (d)); assert `Theme.of(context).brightness`; tapping Dark while Dark is selected leaves the store's write count unchanged; (c) the reduced-motion value is not focusable and exposes no tap action (semantics); (d) at 1100, 834, 390 and 320 px, in EN and HE, and at text scale 2.0 (including the long Hebrew value and hint under the `end` placement's capped width) there is no overflow exception and every control is at least 44 × 44; on a phone the theme control sits below its label at full width. RED, then implement `SettingsValue`, `AppearancePanel`, and the `SettingsScreen` change. GREEN; the existing `settings_screen_test.dart` is updated where it asserted the Appearance panel was head-only.
- [ ] **5. Restart proof.** `test/settings/theme_restart_test.dart`: with one in-memory store across two `bootstrapOverrides` + `ProviderScope` runs, choose Dark on the Settings screen in the first; the second starts on Dark with the segmented control showing Dark. Also run the app route test (`settings_route_test.dart`) unchanged.
- [ ] **6. Visual check.** Check whether the existing golden harness (ZOD-UI-015) covers the Settings screen; if not, a throwaway `apps/astro_mobile/tool/set003_preview.dart` (not committed) renders the panel, and the evidence is recorded as compared by eye against the three reference screenshots (EN dark, HE dark, HE light) at desktop width, not as a fidelity measurement. No device install in this task (memory: never overwrite the installed app); a device check, if wanted, is the owner's call.
- [ ] **7. Verification and docs.** `fvm dart run melos run lint` (l10n check, analyze with fatal infos, format); `apps/astro_mobile` tests, `shared_ui` tests (one package at a time, only what was not already run); root `dart test test/architecture`. Then update the task file status and its Notes line (the choice is persisted here), append a dated note to `docs/development/settings-persistence/ZOD-SET-007-*.md` (like the 2026-11-23 language note: `SettingsKey<String>('theme')`, values `system`, `dark`, `light`, is already saved by ZOD-SET-003; `UserSettings` must include or migrate it), and update `docs/development/TASKS.md` and `docs/PROGRESS.md` (plan path, decisions D1 to D5, evidence naming commands and the code head); commit, push, open the PR per the workflow.

## Test requirements

New: `theme_mode_persistence_test.dart`, `bootstrap_theme_test.dart`, `appearance_panel_test.dart`, `theme_restart_test.dart`. Regression: `theme_switch_test.dart`, `test/settings/*`, `test/localization/*`, architecture guards, `shared_ui` ARB tests.

## Review Focus

- A saved theme value that is unknown or of the wrong type (a hand-edited or newer-app value) must give System, not a crash or a stuck theme (step 1).
- Storage that fails on write must leave the chosen theme applied for the session (D5, step 1).
- A tap on the already-selected segment must not rewrite storage needlessly (the control reports only a newly chosen segment, so assert no write on re-tap, step 4).
- Rapid switching (Dark, Light, System) must end with the last choice both shown and stored (step 1: sequential `set` calls, last stored value wins).
- Hebrew at 2.0 text scale and 320 px must not clip the three segment labels (the control's adaptive modes, UI-016; step 4).

## Acceptance mapping

- "Switching theme updates the whole app immediately, no restart": step 4 (b), plus `theme_switch_test.dart`.
- "Theme choice persists across app restarts (ZOD-FND-006)": steps 1, 2 and 5.
- Task detail "Reduced motion read-only row": step 4 (a), (c); the NFR-X6 fact above.

## Execution mode

Sequential, native (`executing-plans`). The steps share the provider's interface and the same files; there is no genuinely independent work, so no subagents beyond the mandatory reviews.

## Risks

- **The row claims the app follows the system preference.** True where the app animates today (the places listed under Facts); a later animated component that ignores `disableAnimations` would make the row false. Out of this task, but the NFR-X6 owners should keep it so.
- **Second source of truth later.** If SET-007 introduces `UserSettings.theme` without folding in `themeKey`, the theme would be stored twice. Mitigated by the SET-007 note added in step 7 and by D2's value format (the `ThemeMode` names).
- **`settingsStoreProvider` null default** can hide a missing binding in production; the bootstrap test (step 2) pins it.
- The untracked `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart` belong to earlier tasks and are never staged here.

## Open decisions

D1 to D5 above, defaults in effect unless changed. D2 moves persistence of the theme from the task Note's "SET-007 / FND-006" into this task (acceptance criterion 2 requires it); step 7 updates both task files to match. No product question is open: the task, the spec and the design fix the behaviour.

## Plan review

### Round 1 (2026-12-21): approve after corrections

No Critical findings; all applied.

- **I1 (Important): no-write on re-tap not in a step.** Applied: D5 makes `set(current)` a no-op; step 1 and step 4 (b) test it.
- **I2 (Important): bootstrap failure test unrunnable.** Applied: file fixed at `test/storage/bootstrap_theme_test.dart`, key-scoped reporting store, exactly-one-failure assertion, wrong-type case.
- **I3 (Important): undefined `F analyze`.** Applied: replaced by `fvm dart run melos run lint`.
- **I4 (Important): SET-007 note not a step.** Applied: step 7 appends the SET-007 note and updates the SET-003 Notes line; D2 stays a confirmable default.
- **M1 to M7 (Minor).** Applied: flush technique and typed catch (M1); chained writes (M2); `ZodiannApp` harness and mirror measure (M3); l10n command and repo-root architecture run (M4); throwaway `set003_preview.dart`, by-eye evidence (M5); `SettingsValue` alignment and long-Hebrew test (M6); softened NFR-X6 wording (M7).

Open items: none. Needs user decision: none (D1 to D5 are defaults for confirmation).

### Round 2 (2026-12-21, focused on the revision 3639512..4297260): approve after corrections

No Critical or Important findings; I1 to I4 and M1 to M7 confirmed resolved, with D5 consistent across Design, Steps, Review Focus and Risks.

- **M8 (Minor): Review Focus claims 320 px, step 4 (d) did not test it.** Applied: 320 px added to step 4 (d).
- **M9 (Minor): the out-of-order write test must fail against an unchained implementation.** Applied: step 1 says to hold the first write on a `Completer`.

Open items: none. Needs user decision: none.
