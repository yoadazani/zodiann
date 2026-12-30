# ZOD-L10-003 - Implement the in-app language override

## Metadata

- **ID:** ZOD-L10-003
- **Category:** [Localization](../README.md#localization) (`localization/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Let Settings override the device language, applied immediately with no restart, persisted in `UserSettings`.

## Implementation Details

- Wires into [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md)'s language segmented control.
- Changing it must re-render every currently visible screen immediately — verify this holds even mid-interaction (e.g., while the wheel is mid-drag, though an edge case, should not crash).

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Language" control.

## Acceptance Criteria

- [x] Switching language updates the entire visible UI with no restart.
- [x] Choice persists across app restarts.

## Dependencies

- ZOD-L10-002
- [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md) — Build the Language and region panel, delivered together with this task: the two list each other as dependencies, a cycle the owner resolved on 2026-12-30 by planning and implementing them as one group (plan `docs/plans/ZOD-SET-002-language-and-region-panel.md`). The panel is ZOD-SET-002's scope; the setter and its persistence are this task's.
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1

## Specification References

- L-3

## Notes

- **From ZOD-L10-001 (2026-11-14):** strings come from `ZodiannLocalizations.of(context)` (`package:shared_ui`), so setting `MaterialApp.locale` re-resolves every visible string with no restart. `withZodiannScript` already re-resolves the typography per locale.
- **From ZOD-L10-002 (2026-11-23):** the app starts in `appLocaleProvider` (`apps/astro_mobile/lib/src/localization/app_locale_provider.dart`), a plain `Provider<Locale?>` that `main()` overrides through `bootstrapOverrides`; `ZodiannApp` passes it as `MaterialApp.locale`. This task turns it into a notifier with a setter and saves the choice under the existing `languageKey` (`SettingsKey<String>('language')`, values `he` and `en`, same `SharedPreferencesAsync` backend: on Android a DataStore file, so do not use the legacy `SharedPreferences` API). The store `main()` builds is thrown away after the bootstrap, so this task needs a `SettingsStore` provider (bind it in `bootstrapOverrides` or `appOverrides`). What the control's "System" segment stores or means is decided here with ZOD-SET-002: first-launch detection saved a concrete language, and after it a device-language change never takes effect by itself. ZOD-SET-007's `UserSettings` must include or migrate the `language` key.

- **From ZOD-DAT-010 (2026-12-21):** persist the language through `settingsWriteQueueProvider` (`apps/astro_mobile/lib/src/storage/settings_write_queue.dart`), never by calling `SettingsStore.write` directly, so "Delete all data" can hold the write and no write lands after its clear; and set the live language with `appLocaleProvider.notifier.set` (the wipe resets it the same way).

- **Completion notes (2026-12-30; delivered together with [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md)):** plan [`docs/plans/ZOD-SET-002-language-and-region-panel.md`](../../plans/ZOD-SET-002-language-and-region-panel.md). `LanguageChoice { system, hebrew, english }` is saved under `language` as `system`, `he` or `en`; `languageChoiceProvider` (`apps/astro_mobile/lib/src/localization/language_choice_provider.dart`) is the one way to change the language: `choose` (saves through `settingsWriteQueueProvider`), `replaceWith` (backup import) and `reset` ("Delete all data") each set the choice **and** `appLocaleProvider` in one synchronous step, so no caller sets the locale itself. `ZodiannApp` already passes `appLocaleProvider` as `MaterialApp.locale`, so the whole app, including the top bar and text direction, changes at once.
- **What "System" means (owner decision, 2026-12-30):** it saves `system` and follows the device: the device language is resolved (Hebrew or English, English when it asks for nothing supported) at each launch and when System is chosen (the phone's languages are read again then); a device-language change while the app runs applies at the next launch. First launch still saves a concrete `he` or `en` (ZOD-L10-002), so the mock's selected "English" stays right. `loadLanguageStart` replaces `loadOrDetectLanguage` as the loader (the old function stays as a wrapper returning the locale); a saved `system` writes nothing. An unknown or wrong-typed saved value is still a first launch.
- **For ZOD-SET-007 (`UserSettings`):** reuse `languageChoiceName`, `languageChoiceFromName` and `loadLanguageStart` for `language`, and stop `LanguageChoiceController` writing the key itself in the same change.
- **Verified:** host, and a physical Android phone: tapping English re-rendered the open Settings screen at once (top bar, layout direction and every panel); the choice survived a full app restart; System followed the phone's language (Hebrew); both were checked at text scale 2.0. A switch while the wheel is held mid-drag does not throw (a widget test); not tried by hand on the phone. Not verified: iOS; a device-language change while System is chosen.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Localization" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
