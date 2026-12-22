# ZOD-SET-007 - Implement `UserSettings` persistence wiring

## Metadata

- **ID:** ZOD-SET-007
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Critical
- **Status:** Not Started
- **Scope:** MVP

## Description

Connect every control built in [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md) through 006 to the `UserSettings` storage wrapper ([ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md)), so every change survives app restart.

## Implementation Details

- **Define the `UserSettings` data class first** (deferred here from ZOD-FND-012 by product-owner decision, 2026-11-12). It's an immutable class with JSON, holding exactly the spec's fields: theme, time zone, aspect orbs, visible bodies, node type, ephemeris source, zodiac system, square defaults. Use the resolutions of D-1, D-3 and D-5/D19 available at that time, and the conventions set by FND-012 (hand-written JSON, constructor validation, `FormatException` on invalid input). `Body` JSON already exists in `astro_core`.
- Each setting row writes through immediately (no separate "Save" step for settings — matches the mockup's direct-manipulation controls).
- Verify every field in the `UserSettings` entity (theme, time zone, aspect orbs, visible bodies, node type, ephemeris source, zodiac system, square defaults) round-trips through storage.

## Design Reference

No direct design reference applies — this is the persistence wiring behind the already-built [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md)–006 screens.

## Acceptance Criteria

- [ ] Every settings row persists across a full app restart.
- [ ] `UserSettings` JSON round-trip (ZOD-FND-012) covers every field exercised by the Settings screen.

## Dependencies

- [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md) through [ZOD-SET-006](../settings-persistence/ZOD-SET-006-build-the-wheel-and-computation-panel.md)
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1
- [ZOD-FND-012](../foundations-architecture/ZOD-FND-012-define-usersettings-squareconfig-highlightrule-crossing-dart-data.md) — Define `UserSettings`, `SquareConfig`, `HighlightRule`, `Crossing` Dart data classes

## Specification References

- DATA-1
- DATA-2
- "UserSettings" row in the data model table

## Notes

- **From ZOD-DAT-008 (2026-12-22):** a backup carries the settings as a key-value snapshot, and `BackupFile` (`apps/astro_mobile/lib/src/backup/backup_file.dart`) type-checks the keys the app owns (`theme`, `language`, `squareDefaultMode`, `squareDefaultSize`, `squareDefaultStepHours`). A key added here must be added to that map and its restore applied in `importBackupProvider` (`_showSettings`), or an import will not show it until the next launch.
- 2026-11-22 (ZOD-FND-006): build `UserSettings` on the generic `SettingsStore` / `SettingsKey<T>` in `packages/shared_storage` (keys are declared by the feature, none exist yet); a read of a wrong-typed value throws `StorageException(corrupt)`, so default and carry on. Android Auto Backup is on by default and would upload the stored data to the user's Google backup (and iOS Application Support to iCloud), against DATA-5 and DATA-6; **Android is settled by ZOD-L10-002 (2026-11-23): `android:allowBackup="false"`, pinned by `platform_links_test.dart`.** iOS is not: `NSUserDefaults` (what `shared_preferences` writes) is part of iCloud and device backups and cannot be excluded per key, and the SQLite file needs `NSURLIsExcludedFromBackupKey` (ZOD-DAT-002); unverified, no macOS access. See the ZOD-FND-006 Notes.
- **2026-11-23 (ZOD-L10-002):** the language is already saved from the first launch, as `SettingsKey<String>('language')` with the value `he` or `en` (`apps/astro_mobile/lib/src/localization/language.dart`), through `SharedPreferencesAsync` (on Android a DataStore file). `UserSettings` must **include or migrate that key** so it does not become a second source of truth (L-3 says the choice is saved in the user settings), and must use the same async preferences backend: mixing in the legacy `SharedPreferences` API would hide the saved value.
- **2026-12-21 (ZOD-SET-003):** the theme is already saved from the Appearance panel, as `themeKey = SettingsKey<String>('theme')` (`apps/astro_mobile/lib/src/theme/theme_mode_provider.dart`) with the value `system`, `dark` or `light` (the `ThemeMode` names), through the same `SharedPreferencesAsync` store. `UserSettings` must **include or migrate that key**, reading and writing the value through `themeModeFromName` / `themeModeName`, so there is one source of truth and a saved preference is not lost. In the same change, `ThemeModeController` must stop writing the key itself, and `ThemeModeController.build()` should read the theme from `UserSettings` (removing `initialThemeModeProvider`), so the app has one runtime owner. The store is exposed to widgets by `settingsStoreProvider` (app level, bound in `bootstrapOverrides`).
- **2026-12-21 (ZOD-SET-004):** the square defaults are already saved from the Square defaults panel, as three keys: `squareDefaultMode` (`SettingsKey<String>`: `numbers`, `dates`, `datetime`), `squareDefaultSize` (`SettingsKey<int>`: 9, 13, 17 or 21) and `squareDefaultStepHours` (`SettingsKey<int>`: 1 to 24), through the same `SharedPreferencesAsync` store (`apps/astro_mobile/lib/src/settings/square_defaults_store.dart`). `UserSettings` must **include or migrate these keys**, reusing the key constants and `loadSquareDefaults` (which falls back field by field), and `SquareDefaultsController` must stop writing them itself in the same change. The runtime hand-over to the Square screen is `squareDefaultsProvider` (feature_square) overridden in `bootstrapOverrides`; keep it a read-once input of `SquareController.build()`.
- **From ZOD-L10-007 (2026-11-14):** `UserSettings` stores visible bodies as `Body` keys and orbs keyed by `AspectKind.name`, never display names (L-9). Entity-valued fields are typed as their key enum.

- **iOS split (2026-11-24, owner decision):** the iOS side of the backup item above (`NSURLIsExcludedFromBackupKey`, iCloud) is [ZOD-IOS-003](../ios/tasks/ZOD-IOS-003-verify-local-storage-on-ios-and-exclude-it-from-icloud-backup.md). Android Auto Backup is already off (ZOD-L10-002), so this task is not held up by it on Android; the exclusion must be in place before an iOS production build wires the stores.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
