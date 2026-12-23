# ZOD-ABT-001 Build the About screen hero: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work here, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the blank About stub with `AboutScreen`, whose first block is the hero: the 132 px logo, the "Zodiann" wordmark (56/300, phone 40), a "Version X · Build Y" line that reflects the real app build, and the one-sentence purpose, in both themes and both languages. The later About tasks (ABT-002 to 007) add their blocks below it.

**Architecture:** App layer only (`apps/astro_mobile`); `shared_ui` is untouched (it already owns `ZodiannLogo`, `ZodiannSize.logoAbout`, `ZodiannTextStyles.heroWordmark/heroWordmarkPhone`, and the localizations). The version has one source, the app's `pubspec.yaml` `version:` line; a small tool writes `lib/src/app_version.dart` from it and a check fails on drift.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_riverpod`, `go_router`, `flutter_test`, melos.

**Spec / sources:** MASTER §9 (About hero), §11 (logo, 132 px, never below 40), §3 (Hero wordmark role); `design-reference/zodiann/screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`, `responsive/mobile/about-sources_mobile_{en_light,he_dark}.png`, `_source/about.html` and `kit.css` (`.hero` rules). Task file: `docs/development/about/ZOD-ABT-001-build-the-about-screen-hero.md`.

## Decisions

- **D1 (product owner, 2026-12-23): version source.** `version: 1.0.0+YYYYMMDD` in `apps/astro_mobile/pubspec.yaml` is the single source. Flutter feeds it to Android `versionName`/`versionCode` (`flutter.versionName/versionCode` in `build.gradle.kts`), so the installed app and the About screen cannot disagree. The build number is a date, so "Build 2026.12.23" is the number formatted, matching the design's dated build. A tool generates the Dart constants; a check fails on drift. No new dependency (no `package_info_plus`), fully offline.
  - Initial value `1.0.0+20261223` (the design's `2026.11.09` is a mock).
  - The check validates the shape: `MAJOR.MINOR.PATCH+YYYYMMDD` with a real calendar date. A second build on the same day is not representable; the owner bumps the date forward or revisits this when it matters (recorded in PROGRESS as a known limit).
  - `lib/src/app_version.dart` keeps its path and the `appVersion` name, so the drawer footer (`app_shell.dart:210`) now shows the real version with no change there. Its "temporary constant" doc is replaced.
- **D2: this task creates `AboutScreen` and wires the route.** `AppRoute.about` moves from `ScreenStub` to `AboutScreen` in `app_router.dart`. The screen is the page frame (scroll, 1180 max width, gutters, top inset) plus the hero. It exposes no placeholder for later blocks; ABT-002 to 007 append children to its column. The page frame copies `SettingsScreen`'s (same 1180 cap, same insets: kit `.content`).
- **D3: layout from `kit.css`/`about.html`.**
  - Wide (not phone): a row, logo then text, gap 32 (`s8`), centred vertically, padding 32 / 16 / 32. The text block is wordmark (56/300, −0.035 em, height 1.0), then the version line (`text-2`, margin 8 above and 16 below), then the purpose (16 px, `text`, line height 1.6, max width 62 characters).
  - Phone: a column, logo above the text, gap 16, padding 20 / 4; wordmark 40, purpose 14.
  - The version line: "Version 1.0.0", then "Build 2026.12.23" in the faint colour (`text-3`) with 12 px between them at the start side. The build number uses the numeric (tabular) style the app already uses for numbers.
  - In Hebrew the whole hero mirrors by direction alone (logo at the start side, as in the Hebrew screenshots); no per-locale code.
  - The breakpoint is the existing phone breakpoint (`ZodiannBreakpoint`), the same one `SettingsScreen` uses; the kit's own 700 px rule lands on that boundary. Verify this in Task 3 and use the kit's 700 if they differ.
- **D4: logo is decorative** (`ZodiannLogo` with no `semanticLabel`): the wordmark beside it names the app.
- **D5: copy.** English is the design's exact sentence (task file). Hebrew is the sentence in the Hebrew screenshots. New keys in `packages/shared_ui/lib/l10n/app_{en,he}.arb`: `aboutVersion` ("Version {version}" / "גרסה {version}"), `aboutBuild` ("Build {build}" / "בנייה {build}"), `aboutPurpose`. `aboutVersion` is separate from `drawerVersion` on purpose (different surfaces, they may diverge). Wordmark "Zodiann" is the brand name, not localized. The build date is formatted `yyyy.MM.dd` in both languages with Western digits, as in the screenshots.

## Global Constraints

- All user-visible copy comes from `ZodiannLocalizations`; l10n output is regenerated and `melos run l10n:check` stays green.
- No new dependency; `test/architecture/no_network_test.dart` stays green.
- Tokens only (`ZodiannSpace`, `ZodiannSize`, `ZodiannTextStyles`, colour roles); no literal colours or font sizes outside the token layer, except none expected here.
- Feature packages never import `AppRoute`; `shared_ui` is not changed.
- Run SDK commands through the pinned SDK by path (see memory: the FVM launcher swallows exit codes). Run tests one package at a time (low memory); after an interruption rerun only what is left.
- Commit format `type(ZOD-ABT-001): ...` with the environment's attribution trailer.

## Files

| File | Change |
|---|---|
| `apps/astro_mobile/pubspec.yaml` | add `version: 1.0.0+20261223` |
| `apps/astro_mobile/tool/sync_app_version.dart` | new: reads the pubspec version, validates it, writes `lib/src/app_version.dart`; `--check` exits 1 when the file differs |
| `apps/astro_mobile/lib/src/app_version.dart` | becomes generated: `appVersion`, `appBuildNumber` (strings) |
| `apps/astro_mobile/lib/src/about/build_date.dart` | new: `formatBuildDate('20261223') -> '2026.12.23'` |
| `apps/astro_mobile/lib/src/about/about_hero.dart` | new: the hero widget |
| `apps/astro_mobile/lib/src/about/about_screen.dart` | new: page frame + hero |
| `apps/astro_mobile/lib/src/navigation/app_router.dart` | `AppRoute.about => const AboutScreen()`; update the stub comment |
| `packages/shared_ui/lib/l10n/app_{en,he}.arb` + generated localizations | the three keys |
| root `pubspec.yaml` (melos) | `version:check` script, added to `lint` |
| `apps/astro_mobile/test/about/*`, `test/version/*` | tests below |
| `docs/development/about/ZOD-ABT-001-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and results, after verification |

## Tasks

### Task 1: One version source (TDD)

- [ ] Test `test/version/app_version_sync_test.dart`: (a) parsing `1.0.0+20261223` yields version `1.0.0`, build `20261223`; (b) rejected: missing `+`, a non-date build (`20261340`), a non-semver version; (c) the committed `app_version.dart` equals what the tool would generate from the committed pubspec (the drift guard). Export the parse/render functions from the tool file so the test imports them. Run: fails (no tool).
- [ ] Add `version: 1.0.0+20261223` to the app pubspec; write the tool; generate `app_version.dart` (header "GENERATED by tool/sync_app_version.dart; do not edit"). Run: passes.
- [ ] Add melos script `version:check` (`dart run tool/sync_app_version.dart --check` in the app) and add it to `lint` next to `l10n:check`.
- [ ] Confirm the drawer footer test still passes (it asserts the drawer shows `appVersion`, not a literal; if a test hard-codes "1.0.0" it stays valid).
- [ ] Confirm the Android build reads the version: inspect `flutter.versionName` resolution (`fvm flutter build apk --debug` is not needed; run `./gradlew` is not needed; the check is that `build.gradle.kts` already uses `flutter.versionName/versionCode` and that a debug build's merged manifest/`aapt dump badging` shows `1.0.0` / `20261223` on the device build in Task 6).

### Task 2: Build date formatting (TDD)

- [ ] Test `test/about/build_date_test.dart`: `20261223 -> 2026.12.23`; `20260109 -> 2026.01.09` (zero padding kept); a malformed string (length, non-digit) throws `FormatException` (the generated constant can never be malformed because Task 1 validates it, so a throw is a bug signal, not a UI state). Run: fails.
- [ ] Implement `formatBuildDate`. Run: passes.

### Task 3: Localized copy (l10n)

- [ ] Add `aboutVersion`, `aboutBuild`, `aboutPurpose` with `@` descriptions and placeholders to both ARBs; regenerate; `melos run l10n:check` green.
- [ ] Extend the l10n test pattern (`test/l10n_test.dart` style, as the existing keys are covered) so both languages resolve the keys, `aboutPurpose` equals the exact design sentence in English, and Hebrew placeholders substitute.

### Task 4: `AboutHero` widget (TDD)

Tests first in `test/about/about_hero_test.dart` using `pumpAt` from `test/settings/settings_harness.dart` (reuse, or move it to `test/support` if a second feature now needs it; moving is a mechanical rename, allowed here only if it avoids a cross-feature test import):

- [ ] Wide, en, dark: logo at 132 square; "Zodiann" shown with the `heroWordmark` style (size 56, weight 300); "Version 1.0.0" and "Build 2026.12.23" visible, in that order, build in the faint colour; the purpose sentence matches the exact string; row layout (logo left of text, gap 32).
- [ ] Phone (390 wide): column layout, logo above text, wordmark size 40 (`heroWordmarkPhone`), purpose 14.
- [ ] Hebrew (rtl): logo at the right (start) of the text, strings localized, build date unchanged in format.
- [ ] Light theme: pumps with no overflow, the logo is the on-light variant (the logo widget decides; assert by theme brightness, not pixels).
- [ ] Text scale 2.0 at 390 and 1440: no overflow, nothing clipped (the purpose wraps).
- [ ] The version shown equals `appVersion` and the build equals `formatBuildDate(appBuildNumber)` (reflects the build, not a literal; this is acceptance criterion 2).
- [ ] The purpose line never exceeds 62 characters wide (max width constraint check by rect at 1440 against the reference rectangle derived from `.hero p`).
- [ ] Run: fail. Implement `AboutHero` from D3 with tokens only. Run: pass.

### Task 5: `AboutScreen` and the route

- [ ] Tests (`test/about/about_screen_test.dart`, `about_route_test.dart`): content is capped at 1180 and centred at 1440; side/bottom insets kept clear and the top inset (the top bar) inside the box, mirroring `settings_screen_test.dart`; the router shows `AboutScreen` at `/about` and the `zodiann://about` deep link lands on it (follow `settings_route_test.dart`); the screen scrolls; the top bar still shows "About and sources" / "Version, sources and method".
- [ ] Implement `AboutScreen` (page frame + `AboutHero`); wire `AppRoute.about`. Run: pass.
- [ ] Check that no other test relied on the About stub being blank (`grep` for `ScreenStub` uses in `test/navigation`); update only those that assert About specifically, keeping the stubs for the screens that still have one.

### Task 6: Visual and device verification

- [ ] Add a throwaway preview under `tool/` only if needed (the existing `tool/*_preview.dart` pattern); do not commit it.
- [ ] Compare the host render with the design for desktop en dark, he dark, he light and phone en light, he dark: positions of logo, wordmark, version line and purpose (rectangles, not pixels).
- [ ] On the physical Android phone (no emulator; install nothing over the user's installed app without approval: use the `com.zodiann.app.devicetest` build as the DAT tasks did): open About; confirm the version line, the hero on the phone, the logo crispness and Hebrew. Confirm `aapt dump badging` of the built APK shows versionName 1.0.0 and versionCode 20261223.
- [ ] Record the commands and results; if the device is unavailable, record the criterion as host-verified and say so.

### Task 7: Verification and documentation

- [ ] `dart analyze --fatal-warnings --fatal-infos`, `dart format` check, `melos run lint` (includes `l10n:check`, `version:check`), then the app package tests one package at a time, then `shared_ui` tests (the ARBs changed), recording exit codes and counts.
- [ ] Update the task file's status and result, `TASKS.md` (Done), `PROGRESS.md` (Current Task, Next Recommended Task, Technical Decisions D1, Verification with commands and the head commit, Git State). Do not edit the acceptance criteria.
- [ ] Independent whole-branch code review by a fresh reviewer; fix important findings test-first; commit; push; open the PR.

## Execution

Sequential, native (`executing-plans`). No subagent-driven work: the tasks share `about_hero.dart`, the ARBs and the tests, and each depends on the one before it.

## Risks and open items

- **Same-day builds.** One date-shaped build number per day. Accepted by the owner with D1; recorded as a known limit.
- **Hebrew purpose sentence** is taken from the screenshots; the l10n test pins it. If the translation is to be reviewed by a native speaker, that is a product follow-up, not blocking.
- **`version:` also changes the Android build** (`versionName/versionCode` no longer default to `1.0.0+1`). Checked on the built APK in Task 6. iOS reads the same pubspec value through Flutter's generated build settings; not verifiable without a Mac, recorded as outstanding as in the other iOS items.
- **Breakpoint** may differ from the kit's 700 px (D3); resolved in Task 4 against the code, not assumed.
- Later About tasks own their blocks; this task must not pre-build them.

## Plan review

(Filled in after the automatic plan review.)
