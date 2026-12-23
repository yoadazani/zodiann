# ZOD-ABT-001 - Build the About screen hero

## Metadata

- **ID:** ZOD-ABT-001
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the top hero block: logo, wordmark, version/build, and one-sentence purpose statement.

## Implementation Details

- App logo at 132px (uses [ZOD-FND-008](../foundations-architecture/ZOD-FND-008-package-and-integrate-the-app-icon-logo-asset-set.md)'s asset), "Zodiann" wordmark at 56/300 (phone 40, per [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md)'s Hero wordmark role), version + build string, one-sentence purpose copy.

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` hero block (exact copy: "A precise instrument for time cycles: real planet positions on a zodiac wheel, and the Gann Square of Nine where every cell is a number, a day, or a 4-hour block.").

## Acceptance Criteria

- [ ] Hero matches the reference screenshot in both themes/languages.
- [ ] Version/build string reflects the actual app build, not a hard-coded placeholder.

## Dependencies

- [ZOD-FND-008](../foundations-architecture/ZOD-FND-008-package-and-integrate-the-app-icon-logo-asset-set.md) — Package and integrate the app icon / logo asset set
- [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md) — Implement the typography scale
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- MASTER.md §9

## Notes

- **Done (2026-12-23; plan `docs/plans/ZOD-ABT-001-about-screen-hero.md`).** The hero is `lib/src/about/about_hero.dart`, shown by `AboutScreen` on the `/about` route. Layout (a row from 700, a column on a phone, logo 132, wordmark 56/300 or 40, purpose 16/1.6 within `62ch`) is proved by geometry tests against the kit's values, in English and Hebrew, dark and light; the on-device check ran on the owner's phone with the device-test build (Hebrew, dark).
- **Version/build (criterion 2).** The version is `version: 1.0.0+1` in `apps/astro_mobile/pubspec.yaml`: `1.0.0` is shown, `1` is a plain sequential build number kept only for Android `versionCode`, incremented by hand per release and never shown. `lib/src/app_version.dart` is generated from it by `tool/sync_app_version.dart`, and `melos run version:check` (in `lint`) fails on drift. The screen shows "Build YYYY.MM.DD", the UTC build date (it honours `SOURCE_DATE_EPOCH`), compiled in through `--dart-define=ZODIANN_BUILD_DATE`. Release builds must use `dart run apps/astro_mobile/tool/build_release.dart apk|appbundle --release`; the Android Gradle release guard fails an assemble or bundle without a valid date. With no date (debug, profile, `flutter run`, tests) the hero shows "Version 1.0.0" alone.
- **Known limits.** There is no iOS guard (no macOS access; recorded for ZOD-REL-002). The build number is incremented manually.
- **Copy.** The English sentence follows the design screenshot and kit (no serial comma); the task text's comma was not copied.
- **From ZOD-FND-008:** the hero logo is `ZodiannLogo(size: ZodiannSize.logoAbout)` (132; token only). Add a hero test showing the variant switches with the app theme (not the OS). Give the logo a semantics label only if the design asks for one (a localized ARB string); otherwise it stays decorative.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
