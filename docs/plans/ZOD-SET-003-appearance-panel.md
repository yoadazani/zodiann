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
- **NFR-X6 holds in code:** the wheel's table and crossings panel read `MediaQuery.disableAnimationsOf(context)` (the square's scroller too). The row states a fact; it adds no setting and overrides nothing.
- No ARB key for System / Dark / Light exists, and the Language row (ZOD-SET-002) needs its own "System": keys are per row, not shared, so each panel's strings can change alone.

## Decisions (defaults; the owner may change them)

- **D1. Provider contract stays app-level.** Only the app layer reads the theme, and the Settings screen is in the app, so no feature-accessible contract is needed. The doc comment on `themeModeProvider` is updated to say so (the placeholder wording is removed).
- **D2. Persist in this task, under its own key.** Acceptance requires restart persistence, and SET-007 comes later, so the choice is saved now as `themeKey = SettingsKey<String>('theme')` with the value `system`, `dark` or `light` (the `ThemeMode` names, never display text). SET-007 folds the key into `UserSettings` as it does the language.
- **D3. A store provider.** `settingsStoreProvider = Provider<SettingsStore?>((ref) => null)`, bound by `bootstrapOverrides` to the real store. `null` means "nothing is saved", which is what tests that pump `ZodiannApp` without overrides see (the `appLocaleProvider` pattern). A bootstrap test pins that the real startup binds it, so a forgotten binding cannot go unnoticed. SET-002 and later panels reuse it.
- **D4. Load before the first frame.** `initialThemeModeProvider` (a `Provider<ThemeMode>`, default `ThemeMode.system`) is overridden by `bootstrapOverrides` with the saved mode, so the app never flashes the wrong theme. A missing, unreadable or invalid saved value gives `system` and writes nothing (unlike the language, there is nothing to detect).
- **D5. Write on change, keep the change on failure.** `ThemeModeController.set` updates state first, then writes; a `StorageException` is swallowed (the store already reported it to the banner), so the running app keeps the chosen theme. Writes are not awaited by the UI.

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
// ThemeModeController.set(ThemeMode) => state = mode; unawaited write through settingsStoreProvider

// lib/src/storage/settings_store_provider.dart (new)
final Provider<SettingsStore?> settingsStoreProvider;

// lib/src/settings/settings_value.dart (new): the kit's read-only `.ro` value
class SettingsValue extends StatelessWidget { const SettingsValue(this.text); final String text; }

// lib/src/settings/appearance_panel.dart (new)
class AppearancePanel extends ConsumerWidget { const AppearancePanel({super.key}); }
```

- `AppearancePanel` returns `SettingsPanel(title: settingsPanelAppearance, children: [themeRow, reducedMotionRow])`. `SettingsScreen` replaces its `appearance` panel with `const AppearancePanel()`; `SettingsScreen` becomes a `StatelessWidget` still (the panel is the consumer).
- Theme row: `SettingsRow(label: settingsThemeLabel, placement: endBelowOnPhone, control: ZodiannSegmentedControl<ThemeMode>(semanticLabel: settingsThemeLabel, value: ref.watch(themeModeProvider), onChanged: ref.read(themeModeProvider.notifier).set, segments: [system+globe, dark+moon, light+sun]))`.
- Reduced motion row: `SettingsRow(label: settingsReducedMotionLabel, hint: settingsReducedMotionHint, control: SettingsValue(settingsReducedMotionValue))`, placement `end`. The value is plain text, not focusable, not a control.
- New ARB keys (EN / HE), each with an `@key` description: `settingsThemeLabel` Theme / ערכת נושא; `settingsThemeSystem` System / מערכת; `settingsThemeDark` Dark / כהה; `settingsThemeLight` Light / בהירה; `settingsReducedMotionLabel` Reduced motion / תנועה מופחתת; `settingsReducedMotionHint` Playback and automatic rotation jump without animation / ניגון וסיבוב אוטומטי קופצים ללא אנימציה; `settingsReducedMotionValue` Follows the system setting / לפי הגדרת המערכת.

## Steps

- [ ] **1. Persistence core (TDD).** In `test/theme/theme_mode_persistence_test.dart`: `themeModeFromName` maps each name and falls back to `system` for null, `''`, `'DARK'`, `'sepia'`; `loadThemeMode` returns the saved mode, `system` for an unset key, `system` when the store throws `StorageException` of each kind (`unavailable`, `full`, `corrupt`, `unsupportedVersion`), and never writes. A controller test with an in-memory `SettingsStore`: `set(dark)` updates state and stores `'dark'`; a store that throws on write leaves the state at the new mode and throws nothing; with `settingsStoreProvider` null `set` still switches and writes nothing; `initialThemeModeProvider` overridden with `light` starts the controller on `light`. RED, then implement the additions above in `theme_mode_provider.dart` and `settings_store_provider.dart`. Update the provider's doc comment (D1). GREEN; `test/theme_switch_test.dart` still passes.
- [ ] **2. Bootstrap wiring (TDD).** In `test/di` or `test/localization` style: `bootstrapOverrides` with a store holding `'light'` yields a container whose `themeModeProvider` is `ThemeMode.light` and whose `settingsStoreProvider` is that store; with an empty store, `system`; with a store whose read throws, `system` and the failure still reaches `earlyStorageFailuresProvider` (the reporter path of ZOD-NFR-014, as `load_or_detect_test.dart` does). RED, then add `initialThemeModeProvider` and `settingsStoreProvider` overrides in `bootstrap.dart` (read the theme after the language, under the same reporter listener). GREEN.
- [ ] **3. Strings.** Add the seven ARB keys to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`; regenerate (`gen-l10n` in `packages/shared_ui`, then `fvm dart run melos run l10n:check`); the key-parity and no-literal guards pass (`dart test test/architecture`). Commit ARB and generated files together.
- [ ] **4. The panel (TDD).** `test/settings/appearance_panel_test.dart` (using `pumpAt` from `settings_harness.dart` with a `ProviderScope`): (a) EN shows Theme with System, Dark, Light and Reduced motion with its hint and "Follows the system setting"; HE shows the Hebrew strings and the panel mirrors (theme control at the left in HE, as in the screenshot); (b) the segment for the current mode is selected; tapping Light sets `themeModeProvider` to `light` and the surrounding `MaterialApp` re-themes in the same pump sequence, no restart (use `ZodiannApp` or a `MaterialApp` watching `themeModeProvider`, and assert `Theme.of(context).brightness`); (c) the reduced-motion value is not focusable and exposes no tap action (semantics); (d) at 1100, 834 and 390 px and at text scale 2.0 there is no overflow exception and every control is at least 44 × 44; on a phone the theme control sits below its label at full width. RED, then implement `SettingsValue`, `AppearancePanel`, and the `SettingsScreen` change. GREEN; the existing `settings_screen_test.dart` is updated where it asserted the Appearance panel was head-only.
- [ ] **5. Restart proof.** `test/settings/theme_restart_test.dart`: with one in-memory store across two `bootstrapOverrides` + `ProviderScope` runs, choose Dark on the Settings screen in the first; the second starts on Dark with the segmented control showing Dark. Also run the app route test (`settings_route_test.dart`) unchanged.
- [ ] **6. Visual check.** Add the Appearance panel to a preview in `apps/astro_mobile/tool/` only if the existing golden harness does not already cover the Settings screen (check `test/settings` and the ZOD-UI-015 harness first); compare once against the three reference screenshots (EN dark, HE dark, HE light) at desktop width. No device install in this task (memory: never overwrite the installed app); a device check, if wanted, is the owner's call.
- [ ] **7. Verification and docs.** `F analyze`; `fvm dart run melos run lint`; `apps/astro_mobile` tests, `shared_ui` tests (one package at a time, only what was not already run); root `dart test test/architecture`. Then update the task file status, `docs/development/TASKS.md`, and `docs/PROGRESS.md` (plan path, decisions D1 to D5, evidence naming commands and the code head); commit, push, open the PR per the workflow.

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

- **The row claims the app follows the system preference.** True today for the wheel table, the crossings panel and the square scroller; a later animated component that ignores `disableAnimations` would make the row false. Out of this task, but the NFR-X6 owners should keep it so.
- **Second source of truth later.** If SET-007 introduces `UserSettings.theme` without folding in `themeKey`, the theme would be stored twice. Mitigated by the task note added in step 7 and by D2's value format (the `ThemeMode` names).
- **`settingsStoreProvider` null default** can hide a missing binding in production; the bootstrap test (step 2) pins it.
- The untracked `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart` belong to earlier tasks and are never staged here.

## Open decisions

D1 to D5 above, defaults in effect unless changed. No product question is open: the task, the spec and the design fix the behaviour.

## Plan review

_Pending: the `plan-reviewer` round 1 runs before this plan is presented._
