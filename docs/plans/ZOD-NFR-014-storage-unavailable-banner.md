# ZOD-NFR-014: Storage-Unavailable Failure Banner (NFR-R1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When local storage is blocked or full, show the red danger banner on every screen and keep the app fully working in memory, instead of crashing or silently losing the user's change. This includes a failure that happens during startup, before the app exists.

**Architecture:** `shared_storage` already reports every failure on `StorageFailureReporter.failures` (a broadcast stream) and then throws. The app layer gets one Riverpod provider that turns that stream into "which banner, if any". `bootstrapOverrides` subscribes to the reporter *before* it awaits the first storage read, and seeds the provider with whatever it heard, so a bootstrap failure is replayed rather than lost (the open question in the task Notes). `AppShell` shows a `ZodiannBanner(variant: danger)` under the top bar when the provider has a failure. No change to `shared_storage` or `shared_ui` components.

**Tech Stack:** Flutter 3.50.0 (FVM), Riverpod, `flutter_test`.

**Spec:** `docs/development/performance-accessibility-reliability/ZOD-NFR-014-build-the-storage-unavailable-failure-banner.md`; `assets/zodiann-specification.md` NFR-R1 (line 639); `design-reference/zodiann/MASTER.md` §10 "Feedback" (red banner, line 319).

## Global Constraints

- Branch `task/ZOD-NFR-014-storage-unavailable-banner`, from `main` @ `828c987`. Never commit to `main`.
- Sequential, in this session. No subagent implementation: the changes share `bootstrap.dart`, `main.dart` and one provider.
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter` (the launcher swallows exit codes), in `apps/astro_mobile` and `packages/shared_ui`. After an interrupted run, rerun only what is left.
- Acceptance criteria are not changed. Public repo: no device ids in anything committed.
- Physical phone only for any device run (no emulator); never overwrite or remove the installed app without approval. See Task 6.

## What exists today (verified)

- `StorageException(kind, message)`, kinds `unavailable | full | corrupt | unsupportedVersion`; `PrefsSettingsStore` and `DriftSquareStore` take an optional `reporter` and call `reporter?.report(failure)` then throw.
- `main.dart` builds `PrefsSettingsStore(SharedPreferencesAsync())` **without** a reporter. `bootstrapOverrides` awaits `loadOrDetectLanguage`, which already survives a failed read or write (returns the detected language, writes nothing).
- The only app write today is that first-launch language save. No settings provider or square store is wired into the app yet, so "read-only against last-known state" is a contract for the later write paths (SET-*, DAT-*, saved squares), not code to write now. This task builds the surface they report to and fixes the contract in Architecture Conventions.
- `ZodiannBanner(variant: danger, icon, message)` exists (ZOD-UI-012): one live-region semantics node, icon plus words (NFR-X4). `AppShell` is the single scaffold; its body sits behind the top bar, and `MediaQuery` top padding inside the body already includes the bar.
- No localized strings for this banner exist yet.

## Decisions (proposed defaults; owner confirms, see Open items)

- **D1 (which failures show a banner):** `unavailable`, `full` and `unsupportedVersion` (storage cannot be written or opened) show it. `corrupt` does not: a bad value is read as "not set" and the next write repairs it, so a red "cannot save" banner would be wrong. The callers already handle `corrupt`.
- **D2 (two messages):** `full` gets its own message; `unavailable` and `unsupportedVersion` share the other. A later `full` replaces an earlier `unavailable` (the more actionable one wins); nothing replaces `full`.
- **D3 (lifetime):** the banner is sticky for the session and not dismissible. There is no "storage recovered" signal (the reporter only announces failures), and a banner that disappears while writes may still fail is worse than one that stays.
- **D4 (placement):** the banner is the first element of the shell body, directly under the top bar, full width, above every screen's own content (including the wheel's neutral notice slot). While it shows, the screen's content starts below it. The body no longer scrolls behind the bar's blur in that state.
- **D5 (copy):** English below; Hebrew is a draft the owner must approve (the project's rule for non-kit copy, as for `deltaTForecastBanner`).
  - `storageUnavailableBanner`: "Storage isn't available on this device, so changes can't be saved. Zodiann keeps working, but your changes will be lost when you close it."
  - `storageFullBanner`: "This device is out of storage space, so changes can't be saved. Zodiann keeps working, but your changes will be lost when you close it."
  - Hebrew drafts: "האחסון אינו זמין במכשיר, ולכן לא ניתן לשמור שינויים. Zodiann ממשיכה לעבוד, אך השינויים יאבדו עם סגירת האפליקציה." / "אין מקום פנוי באחסון המכשיר, ולכן לא ניתן לשמור שינויים. Zodiann ממשיכה לעבוד, אך השינויים יאבדו עם סגירת האפליקציה."
  - Icon: `ZodiannIcons.alert`.

## Review Focus

- The replay: a failure reported while `main()` awaits the first storage read must reach the banner once the app is up, and must not be missed or doubled.
- The shell layout: with the banner, screens that read `MediaQuery` top padding must not apply the bar inset twice or sit under the banner.
- A failure after startup (a later write) appears without a restart; `dispose` of the provider cancels the subscription.
- NFR-R1 end to end through the real `PrefsSettingsStore`, not only a fake that throws.

---

### Task 1: Failure state provider

**Files:**
- Create: `apps/astro_mobile/lib/src/storage/storage_failure.dart`
- Create: `apps/astro_mobile/test/storage/storage_failure_test.dart`

**Interfaces:**
- Consumes: `StorageFailureReporter`, `StorageException`, `StorageFailureKind` from `shared_storage`.
- Produces: `enum StorageBannerKind { unavailable, full }`; `StorageBannerKind? bannerKindFor(StorageFailureKind)` (D1, D2); `storageFailureReporterProvider` (`Provider<StorageFailureReporter>`, throws `UnimplementedError` unless overridden, as `deviceZoneNameProvider` does); `earlyStorageFailuresProvider` (`Provider<List<StorageException>>`, default empty const list); `storageBannerProvider` (`NotifierProvider<StorageBannerNotifier, StorageBannerKind?>`).

- [ ] **Step 1: Write failing tests.** `bannerKindFor`: unavailable to `unavailable`, full to `full`, unsupportedVersion to `unavailable`, corrupt to `null`. Notifier: starts `null`; a reported `unavailable` sets `unavailable`; a later `full` sets `full`; a later `unavailable` after `full` leaves `full`; a `corrupt` leaves it unchanged; seeded early failures (`[corrupt, unavailable]`) give `unavailable` at first read with no event; a failure reported after container disposal does not throw; disposing the container cancels the subscription (`reporter` has no listener afterwards: check with `reporter.failures.isBroadcast` plus a listener-count probe, or report after dispose and expect no error and no state).
- [ ] **Step 2: Run, confirm they fail** (missing library). `flutter test test/storage/storage_failure_test.dart` in `apps/astro_mobile`.
- [ ] **Step 3: Implement** the minimum: the notifier's `build` folds `earlyStorageFailuresProvider` into the initial state, then `ref.listen`-style subscribes to `storageFailureReporterProvider.failures` with `ref.onDispose(sub.cancel)`; merging follows D2.
- [ ] **Step 4: Run, confirm they pass.** Commit `feat(ZOD-NFR-014): add the storage failure state provider`.

### Task 2: Bootstrap replays an early failure

**Files:**
- Modify: `apps/astro_mobile/lib/src/bootstrap.dart` (`bootstrapOverrides` takes `StorageFailureReporter reporter`)
- Modify: `apps/astro_mobile/lib/main.dart` (build one reporter, pass it to `PrefsSettingsStore(…, reporter: reporter)` and to `bootstrapOverrides`)
- Modify: `apps/astro_mobile/lib/src/localization/language.dart` (replace the "announced nowhere yet" doc paragraph)
- Test: `apps/astro_mobile/test/localization/load_or_detect_test.dart` or a new `apps/astro_mobile/test/storage/bootstrap_failure_test.dart`; update every existing caller of `bootstrapOverrides` (`rg -n "bootstrapOverrides"`).

**Interfaces:**
- `bootstrapOverrides` subscribes to `reporter.failures` into a list **before** `loadOrDetectLanguage`, cancels the subscription once the overrides are built, and returns, besides the existing overrides, `storageFailureReporterProvider.overrideWithValue(reporter)` and `earlyStorageFailuresProvider.overrideWithValue(List.unmodifiable(heard))`. A failure after that point reaches the notifier through the live subscription (Task 1), so no event falls between the two.

- [ ] **Step 1: Failing tests.** A store that throws `unavailable` on read and write, built with the reporter: `bootstrapOverrides` completes, the language is the detected one, and a `ProviderContainer` with the returned overrides reads `storageBannerProvider == unavailable`. A store that succeeds gives `null`. A failure reported *after* bootstrap returns shows up in the container. A bootstrap read that reports `corrupt` then writes successfully gives `null`.
- [ ] **Step 2: Run, confirm failure** (signature). **Step 3: implement.** **Step 4: run** the new tests plus `test/localization/` and `test/app_shell_test.dart` (callers). Commit `feat(ZOD-NFR-014): replay a startup storage failure to the banner`.

### Task 3: The banner strings

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (keys `storageUnavailableBanner`, `storageFullBanner`, each with an `@` description saying "NFR-R1; ZOD-NFR-014; Hebrew approved by the owner, <date>"); regenerate the localizations as the repo does (`rg -n "gen-l10n|flutter gen-l10n" docs .github melos.yaml pubspec.yaml 2>/dev/null` to find the command; the generated files are committed).
- Test: `packages/shared_ui` l10n key-parity test (`l10n_key_parity_test`) must still pass.

- [ ] **Step 1:** the parity test is the failing test: add the English keys only, run it, see it fail; add the Hebrew keys (owner-approved text, D5), regenerate, run, see it pass. Commit `feat(ZOD-NFR-014): add the storage banner strings`.

### Task 4: Show the banner in the shell

**Files:**
- Modify: `apps/astro_mobile/lib/src/navigation/app_shell.dart` (body)
- Create: `apps/astro_mobile/lib/src/storage/storage_failure_banner.dart` (the widget: watches `storageBannerProvider`, renders `ZodiannBanner(variant: danger, icon: ZodiannIcons.alert, message: …)`)
- Test: `apps/astro_mobile/test/storage/storage_banner_shell_test.dart`

**Layout (D4):** when the banner kind is non-null, the body is a `Column`: the banner with top padding `MediaQuery.paddingOf(context).top` and the standard horizontal page padding from the shell's existing spacing token, then `Expanded` wrapping the screen in `MediaQuery.removePadding(removeTop: true)`. When null, the body is exactly today's `widget.child` (no extra widgets, so existing tests and the scroll-behind-bar behaviour are untouched).

- [ ] **Step 1: Failing tests** (pump `ZodiannApp` with `stubRouter`, as `app_shell_test.dart` does; seed the provider with overrides): no failure means no `ZodiannBanner` and `find.byType(ScreenStub)` laid out as before; `unavailable` shows the unavailable message, `full` shows the full message, in English and in Hebrew (RTL); the banner is the `danger` variant; its top edge is at or below the bar's bottom edge and the screen's top edge is at or below the banner's bottom edge; the screen stays tappable (open the drawer and navigate) with the banner showing; a failure reported after the first frame makes the banner appear after one pump, and it stays after navigating to another route; light and dark theme both build.
- [ ] **Step 2: Run, confirm failure. Step 3: implement. Step 4: run** `test/storage/`, `test/app_shell_test.dart`, `test/navigation/` (one directory at a time). Commit `feat(ZOD-NFR-014): show the storage failure banner under the top bar`.

### Task 5: NFR-R1 end-to-end test

**Files:**
- Create: `apps/astro_mobile/test/storage/storage_failure_nfr_r1_test.dart`
- Possibly create: `apps/astro_mobile/test/storage/support/failing_prefs_platform.dart` (a `SharedPreferencesAsyncPlatform` whose operations throw a configurable error; the in-memory platform in `shared_preferences_platform_interface` is the base to wrap).

- [ ] **Step 1: Write the tests** through the real `startZodiann`-equivalent path (the same overrides `main()` builds, with the fake ephemeris from `test/di/support/fake_ephemeris_dependencies.dart`): (a) every platform call throws a "blocked" error: the app starts, the banner shows the unavailable message, the wheel route opens, the drawer navigates to every route, no exception reaches `tester.takeException()`; (b) every write throws a disk-full `PlatformException`-style error mapped to `full` (use `classifyStorageError`'s inputs for `full`: a `SqliteException` code 13 cause is not reachable through prefs, so assert on the kind the real prefs path produces for the thrown error and choose the thrown error accordingly; if prefs can only yield `unavailable`, the `full` path is covered by Task 4's seeded test and the test says so); (c) a failure reported by a store after startup (a later `write`) shows the banner without a restart; (d) a healthy store shows no banner.
- [ ] **Step 2: Run, confirm they fail for the right reason** before Task 2 and 4 code is complete (write this task's tests first if executing out of order; in this order they should pass once written, so prove them with a mutation: remove the `reporter:` argument in `main.dart`'s equivalent and see (a) fail). Record the mutation in the task notes.
- [ ] **Step 3: Commit** `test(ZOD-NFR-014): prove NFR-R1 end to end`.

### Task 6: Contract, docs and verification

- [ ] Architecture Conventions (PROGRESS): add the write-path contract for later tasks: a feature updates its in-memory state first, then persists through a store built with the shared reporter, catches `StorageException` and does not rethrow to the UI; the banner is the only user-facing signal. Note that `openSquareStore` must be given the reporter when it is wired.
- [ ] Update the task file Status and Notes, `TASKS.md` row, `PROGRESS.md` (Current Task, Completed, Git State, Next Recommended, Verification with commands, results and the head commit), and remove the "announced nowhere" caveats (PROGRESS lines 319 and 680 area, ZOD-L10-002 note) by editing them to the new state.
- [ ] Verification, one package at a time with the pinned SDK: `flutter analyze` and `dart format --set-exit-if-changed` in `apps/astro_mobile`, `packages/shared_ui`; `flutter test` in `apps/astro_mobile` (by directory if memory is tight), `packages/shared_ui`, `packages/shared_storage`; the l10n parity test.
- [ ] Device check (optional, owner's choice): run the debug build on the connected physical phone with `-d <device id>`, without removing the installed app, in English and Hebrew, to see the banner. A real full or blocked disk cannot be forced safely, so a debug-only seed is **not** added; the host tests are the NFR-R1 evidence, and the task notes say the on-device appearance is unchecked if skipped.
- [ ] Independent whole-branch code review, then commit and push, PR into `main` (Section 8), record the PR link.

## Risks

- **Layout (D4):** the first body that changes structure when a state flips; mitigated by leaving the null path identical and by the tests in Task 4, plus the optional phone check.
- **Hebrew copy** is a draft until the owner approves it.
- **Nothing exercises a late write failure in the real app yet** (no write paths exist beyond the language save); late-failure behaviour is proven with a store the test writes through.
- Prefs may not be able to produce `full` on the platform interface; see Task 5(b).

## Open items for the owner

1. D1: is hiding the banner for `corrupt` right, and showing it for `unsupportedVersion`?
2. D3: sticky and non-dismissible for the session.
3. D4: banner at the top under the bar rather than a bottom overlay.
4. D5: English wording, and approval of the Hebrew drafts.
5. Is the optional phone check wanted?
