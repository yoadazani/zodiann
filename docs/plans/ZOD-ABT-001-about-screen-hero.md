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
  - The breakpoint is `ZodiannBreakpoint` (`ZodiannBreakpoints.tablet` = 700, the kit's 700 px rule; verified in plan review). Phone is below 700; tablet (700 to 1099) and desktop use the wide row.
- **Text styles (no new token; `shared_ui` stays untouched).** `ZodiannTextStyles` has no 16 px / 1.6 regular role, so the purpose is a documented local derivation of the kit rule: wide `textStyles.body.copyWith(fontSize: 16, height: 1.6)`, phone `textStyles.body.copyWith(height: 1.6)` (14 px). The version line is `body` (14) with `text-2` for the version and `text-3` for the build, read through the same colour extension `SettingsScreen`'s rows use. Task 4 first checks that the guards under `test/` do not forbid a literal `fontSize` in `copyWith`; if one does, ask for a new token instead of working around it.
- **Max width of the purpose.** CSS `62ch` is 62 times the advance of "0" in the purpose style: `maxWidth = 62 * TextPainter("0", purposeStyle).width`, about 595 px at 16 px (the screenshot wraps near 580 px).
- **Version line** is a `Wrap` (spacing 12 at the start side, run spacing 4), not a `Row`, so it can wrap at large text scales.
- **D4: logo is decorative** (`ZodiannLogo` with no `semanticLabel`): the wordmark beside it names the app.
- **D5: copy.** **Product-owner decision (2026-12-23):** English is the screenshot and kit text, without a serial comma: "A precise instrument for time cycles: real planet positions on a zodiac wheel, and the Gann Square of Nine where every cell is a number, a day or a 4-hour block." (`design-reference/zodiann/_source/kit.js:75`). The task file quotes "a day, or a" (a transcription slip; acceptance criterion 1 says "matches the reference screenshot"); the task file is not edited, the decision is recorded in PROGRESS. Hebrew is the sentence in the Hebrew screenshots. New keys in `packages/shared_ui/lib/l10n/app_{en,he}.arb`: `aboutVersion` ("Version {version}" / "גרסה {version}"), `aboutBuild` ("Build {build}" / "בנייה {build}"; its ARB description states the build is a `yyyy.MM.dd` String in Western digits), `aboutPurpose`. `aboutVersion` is separate from `drawerVersion` on purpose (different surfaces, they may diverge). Wordmark "Zodiann" is the brand name, not localized. The build date is formatted `yyyy.MM.dd` in both languages with Western digits, as in the screenshots.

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
| `apps/astro_mobile/tool/sync_app_version.dart` | new: imports only `dart:io`; resolves the pubspec and `lib/src/app_version.dart` relative to `Platform.script`, never the cwd (so it and its test work from the root or the app); validates the version; writes `lib/src/app_version.dart` with `\n` endings; `--check` exits 1 with a regenerate hint when the file is stale or missing |
| `apps/astro_mobile/lib/src/app_version.dart` | becomes generated: `appVersion`, `appBuildNumber` (strings) |
| `apps/astro_mobile/lib/src/about/build_date.dart` | new: `formatBuildDate('20261223') -> '2026.12.23'` |
| `apps/astro_mobile/lib/src/about/about_hero.dart` | new: the hero widget |
| `apps/astro_mobile/lib/src/about/about_screen.dart` | new: page frame + hero |
| `apps/astro_mobile/lib/src/navigation/app_router.dart` | `AppRoute.about => const AboutScreen()`; update the stub comment |
| `packages/shared_ui/lib/l10n/app_{en,he}.arb` + generated localizations | the three keys |
| root `pubspec.yaml` (melos) | `version:check` script (`run: dart run apps/astro_mobile/tool/sync_app_version.dart --check`; a root-level script like `l10n:check`, no `packageFilters`), added to `lint` |
| `apps/astro_mobile/test/about/*`, `test/version/*` | tests below |
| `docs/development/about/ZOD-ABT-001-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and results, after verification |

## Tasks

### Task 1: One version source (TDD)

- [ ] Test `test/version/app_version_sync_test.dart` (imports the tool's parse/render functions, which the tool exports; resolves paths script-relative like the tool). RED expectation: it fails to compile (no tool). Cases:
  - accepted: `1.0.0+20261223` (version `1.0.0`, build `20261223`); `20280229` (leap day);
  - rejected: no `+`; `20261340`; `20260229` (not a leap year); month `00`; day `00`; a 7- or 9-digit build; a pre-release suffix (`1.0.0-beta+20261223`); a leading-zero version (`01.0.0`); a non-semver version;
  - the generator output is stable (twice gives the same bytes, `\n` endings);
  - `--check` exits 1 and prints a regenerate hint for a stale or missing file (run against a temp copy), exit 0 for a fresh one;
  - **drift guard:** the committed `app_version.dart` equals what the tool generates from the committed pubspec.
- [ ] Add `version: 1.0.0+20261223` to the app pubspec; write the tool; generate `app_version.dart` (header "GENERATED by tool/sync_app_version.dart; do not edit"). Run: passes.
- [ ] Add the melos script `version:check` (see Files) and add it to `lint` next to `l10n:check`; run it, and run it once against a deliberately edited constant to see it exit 1 (then restore).
- [ ] Replace the hard-coded "Version 1.0.0" assertions in `drawer_shell_test.dart` (lines 161 and 289) with `drawerVersion(appVersion)` (line 289 is the Hebrew literal: use the Hebrew localizations' `drawerVersion(appVersion)`, obtained the way that file already does), so a later version bump does not break them.
- [ ] `build.gradle.kts:29-30` already uses `flutter.versionCode`/`flutter.versionName` (verified in plan review); the evidence that the pubspec reaches the installed app is the Task 6 `aapt dump badging` check.

### Task 2: Build date formatting (TDD)

- [ ] Test `test/about/build_date_test.dart`: `20261223 -> 2026.12.23`; `20260109 -> 2026.01.09` (zero padding kept); a malformed string (length, non-digit) throws `FormatException` (the generated constant can never be malformed because Task 1 validates it, so a throw is a bug signal, not a UI state). Run: fails.
- [ ] Implement `formatBuildDate`. Run: passes.

### Task 3: Localized copy (l10n)

- [ ] Add `aboutVersion`, `aboutBuild`, `aboutPurpose` with `@` descriptions and placeholders to both ARBs; regenerate; `melos run l10n:check` green.
- [ ] Extend the l10n test pattern (`test/l10n_test.dart` style, as the existing keys are covered) so both languages resolve the keys, `aboutPurpose` equals the screenshot sentence in English (no serial comma, D5), and Hebrew placeholders substitute.

### Task 4: `AboutHero` widget (TDD)

Tests first in `test/about/about_hero_test.dart`. First move `pumpAt` from `test/settings/settings_harness.dart` to `test/support` (a mechanical rename; the Settings importers are updated) so About does not import another feature's test helper. Then:

- [ ] Wide, en, dark: logo at 132 square; "Zodiann" shown with the `heroWordmark` style (size 56, weight 300); the version and build texts are built from `appVersion` and `formatBuildDate(appBuildNumber)` (no literals; literals live only in the parse and format unit tests), in that order, build in the faint colour; the purpose matches the exact string and wraps to two lines at 1440, as in the screenshot; row layout (logo left of text, gap 32).
- [ ] Phone (390 wide): column layout, logo above text, wordmark size 40 (`heroWordmarkPhone`), purpose 14.
- [ ] Hebrew (rtl): logo at the right (start) of the text, strings localized, build date unchanged in format.
- [ ] Light theme: pumps with no overflow, the `Image.asset` name is the on-light path (dark theme: the on-dark path), so the test fails if the wrong asset is chosen.
- [ ] Text scale 2.0 at 390 and 1440: no overflow, nothing clipped (the purpose wraps; the version `Wrap` breaks onto a second line).
- [ ] Criterion 2 evidence: the screen reads the generated constants (this test is only a wiring check, tautological alone); the real evidence is the Task 1 drift guard (constant equals pubspec) plus the Task 6 `aapt dump badging` check (pubspec equals the installed app).
- [ ] The purpose's rendered width at 1440 is at most `62 * width of "0"` in its style (D3).
- [ ] Run: fail. Implement `AboutHero` from D3 with tokens only. Run: pass.

### Task 5: `AboutScreen` and the route

- [ ] Tests (`test/about/about_screen_test.dart`, `about_route_test.dart`): content is capped at 1180 and centred at 1440; side/bottom insets kept clear and the top inset (the top bar) inside the box, mirroring `settings_screen_test.dart`; the router shows `AboutScreen` at `/about` and the `zodiann://about` deep link lands on it (follow `settings_route_test.dart`); the screen scrolls; the top bar still shows "About and sources" / "Version, sources and method".
- [ ] Implement `AboutScreen` (page frame + `AboutHero`); wire `AppRoute.about`. Run: pass.
- [ ] Test impact (checked in plan review): `app_router_test.dart:176-178` uses the default `buildAppRouter` (still stubs) and is unaffected; `screen_switch_test.dart` pumps About through the real `appRouterProvider` and will now build `AboutScreen`, so run it green (including its `wheelStateProvider.exists` and scroll-offset tests on About).

### Task 6: Visual and device verification

- [ ] Add a throwaway preview under `tool/` only if needed (the existing `tool/*_preview.dart` pattern); do not commit it.
- [ ] Compare the host render with the design for desktop en dark, he dark, he light and phone en light, he dark: positions of logo, wordmark, version line and purpose (rectangles, not pixels).
- [ ] On the physical Android phone (no emulator; install nothing over the user's installed app without approval: use the `com.zodiann.app.devicetest` build as the DAT tasks did): open About; confirm the version line, the hero on the phone, the logo crispness and Hebrew. Build the devicetest APK with the project's existing device-test build command (`-PzodiannDeviceTest`) and run `aapt dump badging` from the Android SDK `build-tools` folder (not on PATH): it must show versionName `1.0.0` and versionCode `20261223`.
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
- **`versionCode` goes from 1 to 20261223 and can never be lowered** for a later install-over upgrade; recorded in the PROGRESS known-limit note with the one-build-per-day limit.
- **`version:` also changes the Android build** (`versionName/versionCode` no longer default to `1.0.0+1`). Checked on the built APK in Task 6. iOS reads the same pubspec value through Flutter's generated build settings; not verifiable without a Mac, recorded as outstanding as in the other iOS items.
- Later About tasks own their blocks; this task must not pre-build them.

## Plan review

### Round 1 (2026-12-23): needs user decision, corrections applied

- **Needs user decision (resolved by the product owner):** the English purpose sentence, serial comma or not. Decision: the screenshot and kit text, no comma (D5).
- **I1 applied:** `version:check` is a root-level melos script running the tool by its repo path; the tool and its test resolve paths from `Platform.script`; RED expectation and a deliberate-drift run added (Files, Task 1).
- **I2 applied:** purpose and version-line styles named as local derivations of the kit rule from the `body` token; guard check added (D3, Task 4).
- **I3 applied:** the 62ch max width is defined as 62 times the width of "0" in the style, with a wrap-to-two-lines test (D3, Task 4).
- **I4 applied:** drawer test literals replaced with `appVersion`; hero tests built from the constants; the drift guard plus the `aapt` check named as the criterion 2 evidence (Tasks 1, 4).
- **I5 applied:** validation cases extended (leap years, zero month/day, digit counts, pre-release, leading zero), stable output and `--check` exit tests added (Task 1).
- **I6 applied:** the garbled step rewritten; `aapt` location and the devicetest build command named; the `versionCode` 1 to 20261223 irreversibility recorded (Tasks 1, 6, Risks).
- **M1 to M6 applied:** About test impact stated; the version line is a `Wrap`; the breakpoint is verified (700); the ARB build format is documented; `pumpAt` moves to `test/support`; the logo variant is asserted by asset name.
- Open items: none.

### Round 2 (2026-12-23): approve

- No Critical or Important findings; I1 to I6 and M1 to M6 verified resolved; no stale or contradictory wording; the melos script, `Platform.script` resolution and the 700 px breakpoint checked against the repository.
- **M7 applied:** the Hebrew drawer assertion at line 289 uses the Hebrew localizations' `drawerVersion(appVersion)` (Task 1).
- Open items: none.
