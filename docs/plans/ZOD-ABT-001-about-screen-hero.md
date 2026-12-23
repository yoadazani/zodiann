# ZOD-ABT-001 Build the About screen hero: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work here, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the blank About stub with `AboutScreen`, whose first block is the hero: the 132 px logo, the "Zodiann" wordmark (56/300, phone 40), a "Version X · Build YYYY.MM.DD" line (the real version and the date the app was built, D6), and the one-sentence purpose, in both themes and both languages. The later About tasks (ABT-002 to 007) add their blocks below it.

**Architecture:** App layer only (`apps/astro_mobile`); `shared_ui` is untouched (it already owns `ZodiannLogo`, `ZodiannSize.logoAbout`, `ZodiannTextStyles.heroWordmark/heroWordmarkPhone`, and the localizations). The version has one source, the app's `pubspec.yaml` `version:` line; a small tool writes `lib/src/app_version.dart` from it and a check fails on drift. The build date shown to users has a different source, the build itself: a release build wrapper passes it as a compile-time `--dart-define` (D6). The sequential build number is internal to Android versioning and is never shown.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_riverpod`, `go_router`, `flutter_test`, melos.

**Spec / sources:** MASTER §9 (About hero), §11 (logo, 132 px, never below 40), §3 (Hero wordmark role); `design-reference/zodiann/screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`, `responsive/mobile/about-sources_mobile_{en_light,he_dark}.png`, `_source/about.html` and `kit.css` (`.hero` rules). Task file: `docs/development/about/ZOD-ABT-001-build-the-about-screen-hero.md`.

## Decisions

- **D1 (product owner, 2026-12-23; revised the same day): version source.** `version: 1.0.0+1` in `apps/astro_mobile/pubspec.yaml` is the single source: `1.0.0` is the user-facing version and `1` is the build number, a plain sequential integer (`1`, `2`, `3`, ...) that the owner increments for each release. It encodes no date and is never derived from one. Flutter feeds the line to Android `versionName`/`versionCode` (`flutter.versionName/versionCode` in `build.gradle.kts`), so the installed app and the About screen cannot disagree on the version. A tool generates the Dart version constant; a check fails on drift. No new dependency (no `package_info_plus`), fully offline.
  - Initial value `1.0.0+1`. `versionCode` 1 equals what Flutter's Gradle plugin falls back to today (`FlutterPlugin.kt`: code `1`, name `1.0`, because the pubspec has no `version:` line), so the upgrade path is unaffected; only `versionName` changes, from the fallback `1.0` to `1.0.0`.
  - The check validates the shape: `MAJOR.MINOR.PATCH+BUILD`, where `BUILD` is a positive decimal integer without leading zeros (so `0`, `-1`, `01` and `1.5` are rejected) and at most 2100000000 (below the Android `versionCode` limit of 2147483647, leaving room for the ABI-split offset `abi * 1000` that Flutter's plugin adds). Android requires `versionCode` to increase with every release; the check cannot see the previous release, so the increment is the owner's release step (stated here and recorded in PROGRESS Technical Decisions).
  - **The About screen never shows the sequential build number** (owner decision, 2026-12-23). The number stays internal to the pubspec and Android's `versionCode`; the tool validates it but does not emit it into Dart (no unused constant).
  - `lib/src/app_version.dart` keeps its path and the `appVersion` name, so the drawer footer (`app_shell.dart:210`) now shows the real version with no change there. Its "temporary constant" doc is replaced.
- **D2: this task creates `AboutScreen` and wires the route.** `AppRoute.about` moves from `ScreenStub` to `AboutScreen` in `app_router.dart`. The screen is the page frame (scroll, 1180 max width, gutters, top inset) plus the hero. It exposes no placeholder for later blocks; ABT-002 to 007 append children to its column. The page frame copies `SettingsScreen`'s (same 1180 cap, same insets: kit `.content`).
- **D3: layout from `kit.css`/`about.html`.**
  - Wide (not phone): a row, logo then text, gap 32 (`s8`), centred vertically, padding 32 / 16 / 32. The text block is wordmark (56/300, −0.035 em, height 1.0), then the version line (`text-2`, margin 8 above and 16 below), then the purpose (16 px, `text`, line height 1.6, max width 62 characters).
  - Phone: a column, logo above the text, gap 16, padding 20 / 4; wordmark 40, purpose 14.
  - The version line: "Version 1.0.0", then "Build 2026.12.23" (the build date, D6) in the faint colour (`text-3`) with 12 px between them at the start side. The date uses the numeric (tabular) style the app already uses for numbers. When the build carries no date (D6), the line is "Version 1.0.0" alone: no placeholder text, no dash.
  - In Hebrew the whole hero mirrors by direction alone (logo at the start side, as in the Hebrew screenshots); no per-locale code.
  - The breakpoint is `ZodiannBreakpoint` (`ZodiannBreakpoints.tablet` = 700, the kit's 700 px rule; verified in plan review). Phone is below 700; tablet (700 to 1099) and desktop use the wide row.
- **Text styles (no new token; `shared_ui` stays untouched).** `ZodiannTextStyles` has no 16 px / 1.6 regular role, so the purpose is a documented local derivation of the kit rule: wide `textStyles.body.copyWith(fontSize: 16, height: 1.6)`, phone `textStyles.body.copyWith(height: 1.6)` (14 px). The version line is `body` (14) with `text-2` for the version and `text-3` for the build, read through the same colour extension `SettingsScreen`'s rows use. Task 4 first checks that the guards under `test/` do not forbid a literal `fontSize` in `copyWith`; if one does, ask for a new token instead of working around it.
- **Max width of the purpose.** CSS `62ch` is 62 times the advance of "0" in the purpose style: `maxWidth = 62 * TextPainter("0", purposeStyle).width`, about 595 px at 16 px (the screenshot wraps near 580 px).
- **Version line** is a `Wrap` (spacing 12 at the start side, run spacing 4), not a `Row`, so it can wrap at large text scales.
- **D4: logo is decorative** (`ZodiannLogo` with no `semanticLabel`): the wordmark beside it names the app.
- **D5: copy.** **Product-owner decision (2026-12-23):** English is the screenshot and kit text, without a serial comma: "A precise instrument for time cycles: real planet positions on a zodiac wheel, and the Gann Square of Nine where every cell is a number, a day or a 4-hour block." (`design-reference/zodiann/_source/kit.js:75`). The task file quotes "a day, or a" (a transcription slip; acceptance criterion 1 says "matches the reference screenshot"); the task file is not edited, the decision is recorded in PROGRESS. Hebrew is the sentence in the Hebrew screenshots. New keys in `packages/shared_ui/lib/l10n/app_{en,he}.arb`: `aboutVersion` ("Version {version}" / "גרסה {version}"), `aboutBuildDate` ("Build {date}" / "בנייה {date}"; the `date` placeholder is a String already formatted `YYYY.MM.DD` in Western digits, which the ARB description states), `aboutPurpose`. `aboutVersion` is separate from `drawerVersion` on purpose (different surfaces, they may diverge). Wordmark "Zodiann" is the brand name, not localized. The build date is shown as `YYYY.MM.DD` in Western digits in both languages, as in the screenshots.
- **D6 (product owner, 2026-12-23): the build date.** The About screen shows the date the app was built, "Build YYYY.MM.DD" (for example "Build 2026.12.23"), not the build number.
  - **Source:** a compile-time `--dart-define=ZODIANN_BUILD_DATE=YYYY-MM-DD` (ISO, validated), read in Dart with `String.fromEnvironment`. It is fixed into the binary when it is built, so a user who installs the app months later still sees the build date. It is never derived from the build number and never from the runtime clock (a test guards the `about` sources; the define test in Task 2 is the real evidence).
  - **Who sets it:** a release build wrapper, `apps/astro_mobile/tool/build_release.dart` (not `build.dart`, which would be confused with a native-assets hook), run as `dart run apps/astro_mobile/tool/build_release.dart <flutter build arguments>`. It computes the date, appends the define and runs `flutter build ...` from `apps/astro_mobile`.
    - **Date: UTC (owner decision, 2026-12-23).** The UTC calendar date of the build, taken from `SOURCE_DATE_EPOCH` when that is set (reproducible builds) and otherwise from the build machine's clock at build start. A build between 00:00 and about 03:00 in Israel therefore shows the previous day; accepted.
    - **SDK (owner decision, 2026-12-23): the pinned SDK only, no fallback.** It runs `<repo>/.fvm/flutter_sdk/bin/flutter` (`flutter.bat` on Windows) directly (not through the FVM launcher, which swallows exit codes), with inherited stdio, and returns the child's exit code. When that SDK is absent it exits non-zero with a clear message; it never falls back to `flutter` on PATH or `FLUTTER_ROOT`.
    - **Refused arguments:** `--dart-define=ZODIANN_BUILD_DATE=...` and `--dart-define ZODIANN_BUILD_DATE=...` (two values would be ambiguous), `--dart-define-from-file` (its content cannot be inspected cheaply), and `--build-name` / `--build-number` (they override the pubspec version at build time and would break D1's single source).
  - **Release guard (owner decision, 2026-12-23: in this task).** Android release builds made without the date fail. A Gradle check in `android/app/build.gradle.kts`.
    - **Trigger:** registered with `gradle.taskGraph.whenReady`, never at configuration time (a configuration-time check would also fire on `./gradlew :app:dependencies`, IDE sync and profile builds). It fires when any task in the graph has a name matching `^(assemble|bundle)(.*)Release$` (a path ending `:assembleRelease`, `:bundleRelease`, or a flavored form). Flutter runs a bare `assembleRelease`/`bundleRelease`, which matches in every subproject, so the app's task and the plugins' tasks all match; the check runs once.
    - **Parsing:** it reads `project.findProperty("dart-defines")` (Flutter emits it as `-Pdart-defines`, the per-entry base64 of each `KEY=value` joined by commas, and its own plugin reads the same property), splits on `,`, decodes each entry with `java.util.Base64`, takes the last entry whose key is `ZODIANN_BUILD_DATE` (last wins, as in `String.fromEnvironment`) and validates the value with `java.time.LocalDate.parse` (strict ISO, so `2026-02-29` fails). An absent property, undecodable base64, a missing key or an invalid date each throw `GradleException` with a message that names `tool/build_release.dart`.
    - **Scope:** profile and debug builds (the device-test builds) are not checked.
    - **Existing source tests:** `device_test_build_test.dart` counts `applicationIdSuffix` and `applicationId.set(` in the file, comments included, and `platform_versions_test.dart` matches `minSdk`; the guard's code and comments use none of these strings.
    - **Consequences:** a plain `flutter build apk --release` or `flutter build appbundle` now fails and must go through the wrapper (including local release builds for measurement); `flutter run --release` fails; Android Studio's "Generate Signed Bundle/APK" and a direct `./gradlew assembleRelease` fail the guard by design. iOS has no equivalent check (no Mac; recorded as outstanding); the wrapper works for `flutter build ios`.
    - **Existing consumers:** `docs/privacy/dependency-audit.md` records `flutter build apk --release` as the reproduction command for the audited APK; Task 2 updates it to the wrapper form (CI has no release build, so it is unaffected). The unstarted ZOD-REL-002 and any release verification must use the wrapper; Task 7 adds this to the REL-002 task file's Notes.
  - **When it is absent** (`flutter run`, `flutter test`, a debug or profile build): the hero shows "Version 1.0.0" without the build segment; it does not invent a date. An invalid value (not an ISO calendar date) is treated as absent; the wrapper validates before building, so this is only a guard.
  - **Alternatives considered:** (a) stamping the date into the generated constant when the owner runs the generator: deterministic and impossible to forget, but it is the date the version was prepared, not the date the app was built, so a later build would show a stale date; rejected because the requirement is the build date. (b) Reading it from Gradle or the platform at runtime: a native build-config field plus a channel or a new plugin; more moving parts and no iOS parity; rejected (the Gradle check above only guards the build, it does not supply the value). (c) Git commit date: not available to a build outside a clone; rejected.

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
| `apps/astro_mobile/pubspec.yaml` | add `version: 1.0.0+1` |
| `apps/astro_mobile/tool/sync_app_version.dart` | new: imports only `dart:io`; `main()` resolves the pubspec and `lib/src/app_version.dart` relative to `Platform.script`, never the cwd (so it works from the root or the app); the logic is exported as pure functions that take explicit strings or directories (parse, render, check against a given directory), which the test calls; writes `lib/src/app_version.dart` with `\n` endings; `--check` exits 1 with a regenerate hint when the file is stale or missing |
| `apps/astro_mobile/lib/src/app_version.dart` | becomes generated: `appVersion` (string) only; the build number is not emitted |
| `apps/astro_mobile/tool/build_release.dart` | new: the release build wrapper (D6); imports only `dart:io`; `main()` resolves the repo root from `Platform.script`; prints `ZODIANN_BUILD_DATE=<date>` before starting the build (so the owner sees the UTC date and Task 6 has a value to compare); exports `const buildDateDefineName = 'ZODIANN_BUILD_DATE'`, `buildDateFor`, the epoch parsing, `buildArguments` (which refuses the arguments listed in D6) and `Future<int> runBuild(List<String> args, {DateTime Function() now, Map<String, String> env, Future<int> Function(String exe, List<String> args, String cwd) start})`; the real `start` is `Process.start(..., mode: ProcessStartMode.inheritStdio)` on `<repo>/.fvm/flutter_sdk/bin/flutter(.bat)` (chosen by `Platform.isWindows`), cwd `apps/astro_mobile`, and a missing SDK exits non-zero with a message |
| `apps/astro_mobile/lib/src/about/build_date.dart` | new: `parseBuildDate(String iso) -> String?` (`2026-12-23` to `2026.12.23`, null when empty or not a real calendar date) and `final String? appBuildDate` from `String.fromEnvironment('ZODIANN_BUILD_DATE')`; never reads the clock; no comment in it contains the words the clock guard matches |
| `apps/astro_mobile/android/app/build.gradle.kts` | the release guard (D6): a `gradle.taskGraph.whenReady` hook that fails a task graph containing `^(assemble|bundle)(.*)Release$` unless `dart-defines` holds a valid `ZODIANN_BUILD_DATE` (parsing and trigger as specified in D6); leaves every other build alone; its code and comments avoid the strings the existing source tests count |
| `docs/privacy/dependency-audit.md` | the reproduction command at the release-APK step becomes the wrapper form (`dart run apps/astro_mobile/tool/build_release.dart apk --release`); `dependency_audit_test.dart` must still pass |
| `apps/astro_mobile/test/build/release_guard_test.dart` | new: source-level test of the guard, in the style of `test/device_test_build_test.dart` |
| `apps/astro_mobile/lib/src/about/about_hero.dart` | new: the hero widget; takes `buildDate` (String?, default `appBuildDate`) so tests can inject it |
| `apps/astro_mobile/lib/src/about/about_screen.dart` | new: page frame + hero |
| `apps/astro_mobile/lib/src/navigation/app_router.dart` | `AppRoute.about => const AboutScreen()`; update the stub comment |
| `packages/shared_ui/lib/l10n/app_{en,he}.arb` + generated localizations | the three keys |
| root `pubspec.yaml` (melos) | `version:check` script (`run: dart run apps/astro_mobile/tool/sync_app_version.dart --check`; a root-level script like `l10n:check`, no `packageFilters`), added to `lint` |
| `apps/astro_mobile/test/about/*`, `test/version/*`, `test/build/*` | tests below |
| `docs/development/about/ZOD-ABT-001-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and results, after verification |

## Tasks

### Task 1: One version source (TDD)

- [ ] Test `test/version/app_version_sync_test.dart` (imports the tool's exported pure functions; reads the committed files by package-root-relative paths such as `pubspec.yaml` and `lib/src/app_version.dart`, as the existing tests do, because `Platform.script` is not the test file under `flutter test`; the `--check` case passes a temp directory to the exported function). RED expectation: it fails to compile (no tool). Cases:
  - accepted: `1.0.0+1` (version `1.0.0`, build `1`); `1.2.3+27` (build `27`); `1.0.0+2100000000` (the upper bound);
  - rejected: no `+`; build `0`; build `-1`; build `01` (leading zero); build `1.5`; build `abc`; an empty build; build `2100000001` (above the bound); a pre-release suffix (`1.0.0-beta+1`); a leading-zero version (`01.0.0`); a non-semver version;
  - the generator output is stable (twice gives the same bytes, `\n` endings);
  - `--check` exits 1 and prints a regenerate hint for a stale or missing file (run against a temp copy), exit 0 for a fresh one;
  - the generated file contains `appVersion` and no build number;
  - **drift guard:** the committed `app_version.dart` equals what the tool generates from the committed pubspec.
- [ ] Add `version: 1.0.0+1` to the app pubspec; write the tool; generate `app_version.dart` (header "GENERATED by tool/sync_app_version.dart; do not edit"). Run: passes.
- [ ] Add the melos script `version:check` (see Files) and add it to `lint` next to `l10n:check`; run it, and run it once against a deliberately edited constant to see it exit 1 (then restore).
- [ ] Replace the hard-coded "Version 1.0.0" assertions in `drawer_shell_test.dart` (lines 161 and 289) with `drawerVersion(appVersion)` (line 289 is the Hebrew literal: use the Hebrew localizations' `drawerVersion(appVersion)`, obtained the way that file already does), so a later version bump does not break them.
- [ ] `build.gradle.kts:29-30` already uses `flutter.versionCode`/`flutter.versionName` (verified in plan review); the evidence that the pubspec reaches the installed app is the Task 6 `aapt dump badging` check.

### Task 2: The build date source and the release guard (TDD)

- [ ] Tests `test/about/build_date_test.dart`, `test/about/build_date_define_test.dart`, `test/build/build_wrapper_test.dart` and `test/build/release_guard_test.dart` (package-root-relative paths, no `Platform.script`). RED expectation: they fail to compile or fail (no code). Cases:
  - `parseBuildDate`: `2026-12-23` gives `2026.12.23`; `2028-02-29` (leap day) is valid; `2026-02-29`, `2026-13-01`, `2026-00-10`, `2026-12-00`, `2026-1-5`, `20261223`, `2026.12.23`, ` 2026-12-23` and the empty string give null;
  - `buildDateFor`: the UTC calendar date (`2026-12-23T23:59:59Z` gives `2026-12-23`; `2026-12-24T00:00:00Z` gives `2026-12-24`; a non-UTC `DateTime` is converted to UTC first, so `2026-12-24T01:00:00+02:00` gives `2026-12-23`);
  - `SOURCE_DATE_EPOCH` wins over the clock when it is a valid integer (for example `1798070400` gives `2026-12-24`); a non-integer or negative value is an error with a clear message, not a silent fallback;
  - `buildArguments(['apk', '--release', '--split-per-abi'], date)` returns the arguments with `--dart-define=ZODIANN_BUILD_DATE=<date>` appended after the user's own arguments; it refuses (with an error naming the argument) each of: `--dart-define=ZODIANN_BUILD_DATE=x`, `--dart-define ZODIANN_BUILD_DATE=x`, `--dart-define-from-file=f`, `--dart-define-from-file f`, `--build-name=2.0.0`, `--build-name 2.0.0`, `--build-number=5`, `--build-number 5`; other `--dart-define` values (for example `NFR001_LOCALE=en`) are passed through;
  - `runBuild` with a fake `start` (no process is spawned): it passes the arguments with the define and the cwd `apps/astro_mobile` to `start`, and returns the fake's exit code for both `0` and `7`; with `now` fixed to `2026-12-23T23:59:59Z` the define is `2026-12-23`; a missing SDK (an injected existence check) returns non-zero without calling `start`, and the message names `.fvm/flutter_sdk` and the lack of a fallback;
  - **define key, end to end:** `buildDateDefineName` equals `'ZODIANN_BUILD_DATE'`; `lib/src/about/build_date.dart` contains `String.fromEnvironment('ZODIANN_BUILD_DATE')` (the key in the app equals the tool's constant); `build_date_define_test.dart` reads `appBuildDate` and branches on `const bool.hasEnvironment('ZODIANN_BUILD_DATE')`: with the define it expects `2026.12.23`, without it expects null. Task 7 runs it both ways;
  - **clock tripwire (lint-level, not the evidence):** no file under `lib/src/about/` matches `DateTime\.(now|timestamp)|\bclock\b|Stopwatch|fromMillisecondsSinceEpoch|fromMicrosecondsSinceEpoch` after `//` comments are stripped (scoped to `about/`: `lib/src/backup/backup_directory.dart` legitimately uses `DateTime.now`);
  - **release guard (source level; a tripwire, the real proof is the Gradle runs below):** `build.gradle.kts` contains `taskGraph.whenReady`, the `Release` task-name match, the `dart-defines` property with the `ZODIANN_BUILD_DATE` key, `LocalDate.parse`, and the wrapper's name in its message, and contains no match on debug or profile task names (same style as `device_test_build_test.dart`); the existing `device_test_build_test.dart` and `platform_versions_test.dart` still pass.
- [ ] Implement `build_date.dart`, `tool/build_release.dart` and the Gradle guard (D6). Run: pass. Then prove the guard:
  - **Real builds** (each from `apps/astro_mobile`, the pinned SDK by path): a plain `flutter build apk --release` must fail fast with the guard's message; the wrapper's `apk --release --target-platform android-arm64` must pass the guard and build; a profile device-test build without the wrapper must still build (not guarded). Run the wrapper both ways, by the pinned SDK's `dart` by path from the repo root (`dart run apps/astro_mobile/tool/build_release.dart ...`) and as `dart run tool/build_release.dart ...` from `apps/astro_mobile`; if the root form fails, the documented command changes to the form that works.
  - **Fast matrix** (`--dry-run` builds the task graph, so the hook fires without a full build): from `apps/astro_mobile/android` with the project's Gradle wrapper, `gradlew.bat --dry-run :app:assembleRelease -Pdart-defines=<b64>` for: no property (fails); base64 of `NFR001_LOCALE=en` only (fails); base64 of `ZODIANN_BUILD_DATE=2026-13-01` (fails); `ZODIANN_BUILD_DATE=2026-02-29` (fails); undecodable text (fails); `ZODIANN_BUILD_DATE=2026-12-23` (passes); that plus another define (passes); a valid date followed by an invalid duplicate (fails, last wins); and `--dry-run :app:assembleProfile` and `:app:assembleDebug` with no property (pass). Record every outcome in Task 7.
- [ ] Update the reproduction command in `docs/privacy/dependency-audit.md` to the wrapper form and run `dependency_audit_test.dart` (the repository checks) green.
- [ ] Document the one release command (`dart run apps/astro_mobile/tool/build_release.dart <flutter build args>`) and the UTC date rule in PROGRESS Technical Decisions and in the Task 7 results (there is no release script or CI build step today; any future CI release job must call the wrapper).

### Task 3: Localized copy (l10n)

- [ ] Add `aboutVersion`, `aboutBuildDate`, `aboutPurpose` with `@` descriptions and placeholders to both ARBs (the `version` and `date` placeholders are `"type": "String"`; the `@aboutBuildDate` description says the date arrives already formatted `YYYY.MM.DD` in Western digits); regenerate; `melos run l10n:check` green.
- [ ] Extend the l10n test pattern (`test/l10n_test.dart` style, as the existing keys are covered) so both languages resolve the keys, `aboutPurpose` equals the screenshot sentence in English (no serial comma, D5), and Hebrew placeholders substitute.

### Task 4: `AboutHero` widget (TDD)

Tests first in `test/about/about_hero_test.dart`. First move `pumpAt` from `test/settings/settings_harness.dart` to `test/support` (a mechanical rename; the Settings importers are updated) so About does not import another feature's test helper. Then:

- [ ] Wide, en, dark: logo at 132 square; "Zodiann" shown with the `heroWordmark` style (size 56, weight 300); the version text is built from `appVersion` through `aboutVersion`, and with an injected `buildDate` of `2026.12.23` the second text is the localized `aboutBuildDate` ("Build 2026.12.23"), in that order, the date in the faint colour (literals live only in the parse unit tests); with no `buildDate` the version stands alone and no "Build" text, dash or placeholder is present; the purpose matches the exact string and wraps to two lines at 1440, as in the screenshot; row layout (logo left of text, gap 32).
- [ ] Phone (390 wide): column layout, logo above text, wordmark size 40 (`heroWordmarkPhone`), purpose 14.
- [ ] Hebrew (rtl): logo at the right (start) of the text, strings localized (`גרסה` and `בנייה`), the version and the date in Western digits, the date `2026.12.23` unchanged in format.
- [ ] Light theme: pumps with no overflow, the `Image.asset` name is the on-light path (dark theme: the on-dark path), so the test fails if the wrong asset is chosen.
- [ ] Text scale 2.0 at 390 and 1440: no overflow, nothing clipped (the purpose wraps; the version `Wrap` breaks onto a second line).
- [ ] Criterion 2 evidence: the screen reads the generated version constant and the compile-time build date (this test is only a wiring check, tautological alone); the real evidence is the Task 1 drift guard (version constant equals pubspec), the Task 2 define test (the app's `String.fromEnvironment` key equals the wrapper's, and a defined value reaches `appBuildDate`; run both ways in Task 7), plus the Task 6 `aapt dump badging` check (pubspec equals the installed app) and the on-device date check.
- [ ] The purpose's rendered width at 1440 is at most `62 * width of "0"` in its style (D3).
- [ ] Run: fail. Implement `AboutHero` from D3 with tokens only. Run: pass.

### Task 5: `AboutScreen` and the route

- [ ] Tests (`test/about/about_screen_test.dart`, `about_route_test.dart`): content is capped at 1180 and centred at 1440; side/bottom insets kept clear and the top inset (the top bar) inside the box, mirroring `settings_screen_test.dart`; the router shows `AboutScreen` at `/about` and the `zodiann://about` deep link lands on it (follow `settings_route_test.dart`); the screen scrolls; the top bar still shows "About and sources" / "Version, sources and method".
- [ ] Implement `AboutScreen` (page frame + `AboutHero`); wire `AppRoute.about`. Run: pass.
- [ ] Test impact (checked in plan review): `app_router_test.dart:176-178` uses the default `buildAppRouter` (still stubs) and is unaffected; `screen_switch_test.dart` pumps About through the real `appRouterProvider` and will now build `AboutScreen`, so run it green (including its `wheelStateProvider.exists` and scroll-offset tests on About).

### Task 6: Visual and device verification

- [ ] Add a throwaway preview under `tool/` only if needed (the existing `tool/*_preview.dart` pattern); do not commit it.
- [ ] Compare the host render with the design for desktop en dark, he dark, he light and phone en light, he dark: positions of logo, wordmark, version line and purpose (rectangles, not pixels).
- [ ] On the physical Android phone (no emulator; install nothing over the user's installed app without approval: use the `com.zodiann.app.devicetest` build as the DAT tasks did): open About; confirm the version line, the hero on the phone, the logo crispness and Hebrew. Build the devicetest APK through the wrapper (`dart run apps/astro_mobile/tool/build_release.dart apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true`) so it carries the build date; the About screen must show "Build" followed by the date the wrapper printed (`ZODIANN_BUILD_DATE=...`); the date is compiled in, so no phone-clock change is needed or made. Run `aapt dump badging` from the Android SDK `build-tools` folder (not on PATH): it must show versionName `1.0.0` and versionCode `1` (the pubspec build number).
- [ ] Record the commands and results; if the device is unavailable, record the criterion as host-verified and say so.

### Task 7: Verification and documentation

- [ ] `dart analyze --fatal-warnings --fatal-infos`, `dart format` check, `melos run lint` (includes `l10n:check`, `version:check`), then the app package tests one package at a time, then `shared_ui` tests (the ARBs changed), recording exit codes and counts. Run the define test twice from `apps/astro_mobile` and record both: `flutter test test/about/build_date_define_test.dart` (expects no date) and `flutter test --dart-define=ZODIANN_BUILD_DATE=2026-12-23 test/about/build_date_define_test.dart` (expects `2026.12.23`). Record the real guard builds and the whole `--dry-run` matrix from Task 2. Add a Note to the ZOD-REL-002 task file (`docs/development/`, find it by ID) that release builds must use `tool/build_release.dart` (a Notes line only; its requirements and acceptance criteria are not edited).
- [ ] Update the task file's status and result, `TASKS.md` (Done), `PROGRESS.md` (Current Task, Next Recommended Task, Technical Decisions D1 and D6 with the wrapper release command and the UTC rule, Verification with commands and the head commit, Git State). Do not edit the acceptance criteria.
- [ ] Independent whole-branch code review by a fresh reviewer; fix important findings test-first; commit; push; open the PR.

## Execution

Sequential, native (`executing-plans`). No subagent-driven work: the tasks share `about_hero.dart`, the ARBs and the tests, and each depends on the one before it.

## Risks and open items

- **Build number is a manual release step.** The owner increments `+N` in the app pubspec for every release and then runs the generator (`version:check` fails until they do); Android requires `versionCode` to rise with each release. The check validates the shape and the bound, not monotonicity (it cannot see the previous release). Recorded in PROGRESS Technical Decisions.
- **Hebrew purpose sentence** is taken from the screenshots; the l10n test pins it. If the translation is to be reviewed by a native speaker, that is a product follow-up, not blocking.
- **Debug and profile builds, `flutter run` and `flutter test` have no build date** and show "Version 1.0.0" only (by design). Android release builds cannot lack it: the Gradle guard fails them (D6). Consequence for everyone who builds: every Android release build, including local ones for measurement, goes through `build_release.dart`; `flutter run --release` and a plain `flutter build apk --release` fail with a message naming the wrapper. This touches platform files (`build.gradle.kts`), and the guard's behaviour is proven by running real builds (Task 2).
- **The guard depends on Flutter's `dart-defines` Gradle property** (base64-encoded, comma-separated; `FlutterCompileOptions.kt`). If a Flutter upgrade renames it, the guard would reject every release build, loudly and at once; the source test and the real builds and `--dry-run` matrix (Task 2) show it at once; the matrix is the way to recheck after an SDK bump. iOS has no guard (no Mac); outstanding.
- **The build date is the UTC date and the build machine's clock** (or `SOURCE_DATE_EPOCH`). A wrong machine clock gives a wrong date; a build between 00:00 and about 03:00 in Israel shows the previous day. Owner decision (D6).
- **The date is not tied to the commit.** The same commit built on two days shows two dates; that is what "build date" means. Reproducible builds set `SOURCE_DATE_EPOCH`.
- **The reference screenshot** shows "Build 2026.11.09" (a mock date); the real hero shows the real build date in the same format, so criterion 1 is met with a different value. A build without the date shows the version alone, which the screenshots do not cover (a deliberate, documented state, tested).
- **Adding `version:` to the pubspec** keeps `versionCode` at the default `1` and changes `versionName` from the Flutter default `1.0` to `1.0.0`; both are checked in Task 6 `aapt dump badging`. iOS reads the same pubspec value through Flutter's generated build settings; not verifiable without a Mac, recorded as outstanding as in the other iOS items.
- Later About tasks own their blocks; this task must not pre-build them.

## Plan review

### Revision 2 (2026-12-23, product owner): show the build date, not the build number

The owner does not want users to see "Build 1", "Build 2". The sequential build number stays internal (pubspec and Android `versionCode`); the About screen shows "Build YYYY.MM.DD", the date the app was built, from a reliable build-time source, never derived from the build number and never from the runtime clock. Changes: D1 (the build number is never shown, not emitted into Dart), D3 and D5 (the line is "Build 2026.12.23"; `aboutBuildDate` replaces `aboutBuild`), new D6 (the source: a `--dart-define` set by a release build wrapper; alternatives considered; absence behaviour), the Files table (`build_release.dart`, `build_date.dart`, the Gradle guard), a new Task 2 for the date source and the release guard (the tasks are renumbered 1 to 7), Task 4 and Task 6 expectations, and the Risks. Revision 1 below is historical where it describes the number being shown; its task numbers and the earlier rounds' are superseded.

**Review of Revision 2, round 1: approve after corrections.** The `--dart-define` approach is sound (the reviewer ran `flutter test --dart-define` and confirmed `String.fromEnvironment` receives it). Findings and what was done:
- **I1 applied:** under `flutter test`, `Platform.script` is not the test file, so tests read package-root-relative paths and call exported pure functions; only the tools' `main()` uses `Platform.script` (Files, Tasks 1 and 2).
- **I2 applied:** the end-to-end define test is added (key equality, `hasEnvironment` branch, run with and without the define in Task 7); the Task 4 evidence bullet names it.
- **I3 applied:** the SDK rule (pinned `.fvm/flutter_sdk` by path, inherited stdio, no fallback), an injected `start` instead of a stub executable, the refused arguments (both `--dart-define` forms, `--dart-define-from-file`, `--build-name`, `--build-number`).
- **I4 applied:** the clock tripwire regex is widened and comment-stripped, and described as lint-level; the define test is the real evidence.
- **M1 to M4 applied:** the PROGRESS and Task 7 notes cover D6 and the release command; the wrapper is `build_release.dart` (not confused with a native-assets hook); the ARB placeholders are `String`; the overstated "nothing in Flutter can refuse that" is replaced by the Gradle guard.
- **Needs user decision, resolved by the product owner (2026-12-23):** (1) UTC date, not local; (2) the Gradle release guard is in this task (not deferred); (3) the wrapper fails when the pinned SDK is missing, no PATH or `FLUTTER_ROOT` fallback.
- Open items: none.

**Review of Revision 2, round 2: approve after corrections** (no owner decision needed; the cycle's two rounds are used, so these corrections are not re-reviewed and are listed for the owner's reading). The reviewer confirmed round 1 resolved and the owner decisions reflected consistently, the guard implementable, the epoch example correct (`1798070400` is `2026-12-24T00:00:00Z`), and CI unaffected (no release build in `ci.yml`).
- **I1 applied:** the guard's trigger (`taskGraph.whenReady`, name match `^(assemble|bundle)(.*)Release$`), parsing (last `ZODIANN_BUILD_DATE` wins, `LocalDate.parse`) and the strings the existing source tests count are pinned (D6, Files).
- **I2 applied:** a recorded `--dry-run` matrix (nine cases) and the source test reframed as a tripwire (Task 2, Task 7).
- **I3 applied:** the existing release-build consumer `docs/privacy/dependency-audit.md` is updated; REL-002 gets a Notes line; Android Studio and direct Gradle release builds are listed as failing by design (D6, Files, Tasks 2 and 7).
- **M1 to M4 applied:** the PROGRESS status line is corrected; the wrapper is also run from the repo root; the Task 6 date check compares with the wrapper's printed date; the wrapper prints the date it appends.

### Revision 1 (2026-12-23, product owner): sequential build number

The owner replaced the date-shaped build number with a plain sequential integer: `version: 1.0.0+1` in the app pubspec, the generated constant and the drift check kept. Changes: D1 (format, validation, no date, owner increments), D3 and D5 (the line reads "Build 1"; no `yyyy.MM.dd`), the Files table (the `build_date.dart` file is removed), Task 1 (validation cases are about the integer), the date-formatting task removed (the later tasks renumbered 2 to 6), Task 3 and Task 5 expectations (`versionCode` is `1`), and the Risks (the date and `versionCode` limits removed; the manual increment added). The rounds below were written against the earlier date-based plan: their task numbers and date wording (for example "leap years", "Tasks 1, 4") are historical and superseded by this revision. 

**Review of Revision 1, round 1: approve after corrections.** No leftover date logic, numbering and cross-references consistent, validation rules fit Android and Flutter's version parsing (checked against the SDK sources). **I1 applied:** the claim "no installed value changes" was wrong, because with no `version:` line Flutter's plugin falls back to name `1.0` and code `1`; D1 and Risks now say `versionCode` stays 1 and `versionName` changes from `1.0` to `1.0.0`. **M1 applied:** the upper-bound rationale names the ABI-split offset. Open items: none.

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
