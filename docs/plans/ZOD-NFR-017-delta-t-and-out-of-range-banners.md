# ZOD-NFR-017 ΔT-forecast and Out-of-range Banners Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native). Steps use checkbox (`- [ ]`) syntax.

**Goal:** On the Wheel screen, show a neutral banner when the moment's ΔT is a forecast, and a banner instead of a silent wrong position when a body's position is outside the supported range or its data is unavailable (R-2).

**Architecture:** A pure function in `feature_wheel` turns the position results and the moment into at most one of three notices. `WheelScreen` renders the notice with the existing `ZodiannBanner` in one slot above the wheel panel. The ΔT classification comes from the app layer through a new injected provider, because a feature package cannot import `apps/astro_mobile`.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0 (pinned), `flutter_riverpod`, `ZodiannLocalizations` (ARB), `flutter_test`.

**Spec:** `assets/zodiann-specification.md` ("Time" row, line 367; R-2); task file `docs/development/performance-accessibility-reliability/ZOD-NFR-017-implement-the-t-forecast-and-out-of-range-warning-banners.md`; `docs/decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md` sections 4, 10, 11; `docs/decisions/ZOD-EPH-002-time-scale.md` section 2.

## Global Constraints

- Acceptance criteria: (1) a date outside the packaged range shows the out-of-range banner instead of a silently wrong position; (2) a far-future date shows the ΔT-forecast banner.
- Reuse `ZodiannBanner` (ZOD-UI-012), variant `neutral`, icon `alert`. No new visual pattern (MASTER.md section 10).
- Strings: `rangeOutsideSupported` and `rangeDataUnavailable` already exist (FND-011 section 10, approved text). The ΔT string is new: English copied from `design-reference/zodiann/_source/components.html:187`; the Hebrew is a draft for owner approval (D4).
- No new threshold: the banner uses `DeltaTStatus.forecast` (owner, 2026-12-16). Observed through 2023, estimated 2024 to 2028, forecast from 2029 for the bundled data.
- The existing inline errors (`WheelTimeField`, crossings panel) stay unchanged.
- Wheel screen only. The Square uses no ephemeris.
- Never change the position results or the time conversion; the banner only reports.
- Every position source is bound wrapped in `SupportedRangeEphemeris(` (DI guard); this task adds a provider, not a source.
- Run SDK commands by path (`$HOME/fvm/versions/3.50.0/bin`), one package at a time (low memory); `fvm` swallows exit codes. Below, `SDK=$HOME/fvm/versions/3.50.0/bin`; Flutter tests run as `cd <package> && $SDK/flutter test <file>`, repo-root architecture tests from the repo root.
- Public repository: no device identifiers or personal paths in committed files.

## Decisions

- **D1, threshold (owner, 2026-12-16):** the ΔT banner shows when `deltaTStatusAt(moment) == forecast`, any date from 2029 on with the bundled data. It follows the data, so newer ΔT data moves it without code.
- **D2, scope (owner, 2026-12-16):** the Wheel screen, one banner slot above the wheel panel on every breakpoint. Inline field errors stay.
- **D3, the ΔT notice covers both sources.** `EphemerisStatus.dataStatusAt` is null for the backup, because it describes the Swiss table. From 1972 the backup converts time exactly as the primary does (ZOD-EPH-006), so the same Earth-rotation forecast applies and the backup user needs the same warning. A new `EphemerisStatus.deltaTForecastAt(utc)` is true when `source != none` and the bundled classification is `forecast`. `dataStatusAt` is unchanged.
- **D4, copy.** English (kit): "Dates this far ahead use a forecast of ΔT, so the Moon's position is less accurate." The Hebrew is drafted here and needs the owner's approval before merge: "תאריכים רחוקים כאלה מבוססים על תחזית של ΔT, ולכן מיקום הירח פחות מדויק." The kit has no Hebrew for it.
- **D5, precedence.** Out-of-range wins: if any body result is `OutsideSupportedRange`, only that banner shows. Otherwise `OutOfCoveredRange` shows the data-unavailable banner. The ΔT banner shows only when neither failure is present, so at most one banner is shown.
- **D6, why a banner can occur at all.** The wheel clamps its moment to the supported range, so `OutsideSupportedRange` is reachable only if a path bypasses the clamp (device clock, a future route) and `OutOfCoveredRange` only for missing data or the backup after 2100-01-01T12:00Z. The criterion is met by judging the position results, not the moment, so no path can show a silently wrong position.
- **D7, bounds in the message** are the supported range's ends as the zone's wall clock, formatted like `WheelTimeField._errorText` (same helper, language and date order), so both messages agree.
- **D9, dates are UTC.** The boundary is 2029-01-01T00:00Z (`DeltaTDataset.bundled.estimatedBefore`), so a user west of UTC sees the banner on the evening of 2028-12-31 local time. The doc comment says so.
- **D10, one range-message helper.** The text now built privately in `WheelTimeField._errorText` moves to a shared function in `wheel_time_format.dart` (`wheelRangeMessage(l10n, zone, hebrew)`), used by the field and the banner, so both agree and the field's tests stay green. The banner derives `hebrew` exactly as the field's `_hebrew` does.
- **D8, injection.** `wheelDeltaTForecastProvider` (`Provider<WheelDeltaTForecast>`, with `typedef WheelDeltaTForecast = bool Function(DateTime);` so the ARCH-3 scanner, which forbids parentheses inside type arguments, sees the declaration) is declared in `feature_wheel`, unbound it throws like `wheelEphemerisProvider`, and the app binds it in `ephemeris_wiring.dart` from `EphemerisStatus.deltaTForecastAt`.

## Review Focus

- D3: a backup user past 2029 gets the banner; a `none` source never does.
- D5: no combination shows two banners; a failed body in a forecast year hides the ΔT banner.
- D6: the banner judges results, not the clamped moment.
- The new provider is unbound in a test that forgets it (throws, never a silent no-banner) and bound in every harness and in production wiring; the ARCH-3 injection guard names it.
- The slot adds no layout shift at any breakpoint when empty (no reserved height).
- A banner that appears while the user drags or plays across 2029-01-01Z inserts height above the wheel panel and could move the wheel under the pointer: Task 4 tests it. If the wheel jumps, the layout (overlay or reserved slot) becomes an owner decision.
- Hebrew text and RTL: the banner row mirrors; the message is announced as a live region (`ZodiannBanner` already does).

---

### Task 1: The status method (app layer, TDD)

**Files:**
- Test (modify): `apps/astro_mobile/test/ephemeris/ephemeris_status_test.dart`
- Modify: `apps/astro_mobile/lib/src/ephemeris/ephemeris_status.dart`

- [ ] **Step 1: Failing tests.** For each source: `primary` and `backup` return false at 2028-12-31T23:59:59Z and true at 2029-01-01T00:00:00Z and 2100-12-31; `none` returns false at 2050; a non-UTC argument throws `ArgumentError`; `dataStatusAt` for `backup` stays null.
- [ ] **Step 2:** `cd apps/astro_mobile && $SDK/flutter test test/ephemeris/ephemeris_status_test.dart`; expect a compile failure: `deltaTForecastAt` isn't defined. Add a test with `DateTime.utc(2029, 1, 1)` (2028-12-31 19:00 in UTC-5): the method takes only UTC, so it is true. State D9 in the doc comment.
- [ ] **Step 3: Implement** `bool deltaTForecastAt(DateTime utc)`: require UTC; `source != none && deltaTStatusAt(utc) == DeltaTStatus.forecast`. Doc comment states D3.
- [ ] **Step 4:** same command; expect pass.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-017): report the ΔT forecast for both position sources`.

### Task 2: The notice function and the provider (feature_wheel, TDD)

**Files:**
- Test (create): `packages/feature_wheel/test/notices/wheel_notice_test.dart`
- Create: `packages/feature_wheel/lib/src/notices/wheel_notice.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export)
- Modify: `test/architecture/wheel_single_provider.dart` (add `'wheelDeltaTForecastProvider': 'the ΔT-forecast check for the moment, bound by the app from EphemerisStatus (ZOD-NFR-017, D8)'` to `injectionProviders`)
- Test (modify): `test/architecture/wheel_single_provider_test.dart` (the scanner's `providerDeclarationNames` returns the name for `final Provider<WheelDeltaTForecast> x = Provider<WheelDeltaTForecast>((r) => throw StateError('x'));`)

**Interfaces:**
- Produces: `sealed class WheelNotice` with `WheelOutsideSupportedNotice`, `WheelDataUnavailableNotice`, `WheelDeltaTForecastNotice`; `WheelNotice? wheelNoticeFor(Map<Body, EphemerisResult> results, {required bool deltaTForecast})`; `typedef WheelDeltaTForecast = bool Function(DateTime)` and `final Provider<WheelDeltaTForecast> wheelDeltaTForecastProvider`.

- [ ] **Step 1: Failing tests (a table).** All success and no forecast: null. All success and forecast: ΔT notice. One `OutsideSupportedRange` among successes: out-of-range notice, with forecast true or false. One `OutOfCoveredRange`: data-unavailable notice. Both failure kinds: out-of-range wins. Empty map: null. The provider unbound throws `StateError` whose message names the binding. The scanner test above, in the guard's test file.
- [ ] **Step 2:** `cd packages/feature_wheel && $SDK/flutter test test/notices/wheel_notice_test.dart`; expect failure: the URI doesn't exist.
- [ ] **Step 3: Implement** per D5. Pure; no widgets.
- [ ] **Step 4:** same command, then the repo-root `test/architecture/wheel_single_provider_test.dart`; expect pass (the declaration is seen exactly once and is allowlisted).
- [ ] **Step 5: Commit** `feat(ZOD-NFR-017): choose the wheel's notice from the position results`.

### Task 3: Strings (shared_ui)

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`; regenerate `zodiann_localizations*.dart` with `cd packages/shared_ui && $SDK/flutter gen-l10n` (`l10n.yaml`), then check with `dart run tool/check_l10n.dart` (the `l10n:check` script).
- Test (modify): `packages/shared_ui/test/l10n/range_copy_test.dart`

- [ ] **Step 1: Failing test:** key `deltaTForecastBanner` exists in both languages with the D4 text and a `@` description naming R-2 and the kit source.
- [ ] **Step 2:** `cd packages/shared_ui && $SDK/flutter test test/l10n/range_copy_test.dart`; expect failure: getter `deltaTForecastBanner` isn't defined. **Step 3:** add the keys; the ARB `@` description says "Hebrew draft: owner approval pending" until approved. **Step 4:** run the file, then the repo-root `test/architecture/arb_keys_test.dart`, `l10n_key_parity_test.dart`, `sentence_case_test.dart` and `no_text_literals_test.dart`; expect pass.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-017): add the ΔT forecast banner text`.

### Task 4: The banner slot on the Wheel screen (TDD)

**Files:**
- Test (create): `packages/feature_wheel/test/notices/wheel_banner_screen_test.dart`
- Create: `packages/feature_wheel/lib/src/notices/wheel_notice_banner.dart`
- Modify: `packages/feature_wheel/lib/src/time/wheel_time_format.dart` and `wheel_time_field.dart` (extract `wheelRangeMessage`, D10; the field's existing tests stay green)
- Modify: `packages/feature_wheel/lib/src/wheel_screen.dart` (one slot above `wheel`/`content` on all three breakpoints)
- Modify: `packages/feature_wheel/test/support/screen_harness.dart` (bind the new provider, default false)

- [ ] **Step 1: Failing widget tests** with the screen harness, one per breakpoint (phone, tablet, desktop widths): forecast moment shows one `ZodiannBanner` with the ΔT text; a port that returns `OutsideSupportedRange` for a body shows the `rangeOutsideSupported` text with the range's ends in the zone's wall clock and no ΔT banner; `OutOfCoveredRange` shows `rangeDataUnavailable`; a normal moment shows no banner and the wheel panel's `tester.getTopLeft` is the same as with a banner absent at the same width (no reserved height); the screen passes the UTC moment to the provider's function; forecast true with one `OutsideSupportedRange` shows exactly one `ZodiannBanner` and no ΔT text (D5); the `none` source (every body `OutOfCoveredRange`) shows `rangeDataUnavailable`; the unbound provider on the real screen throws; a non-UTC zone (`FixedOffsetTimeZone(120)`) still judges D9 on the UTC moment; stepping or dragging across 2029-01-01Z does not move the pointer longitude; under `TextDirection.rtl` the icon sits to the right of the text; the banner is a live region.
- [ ] **Step 2:** `cd packages/feature_wheel && $SDK/flutter test test/notices/wheel_banner_screen_test.dart`; expect failure: the URI doesn't exist. **Step 3: Implement** `WheelNoticeBanner` (maps a notice to message and icon `alert`; the range message through `wheelRangeMessage`) and the slot; the screen watches the provider and calls `wheelNoticeFor`. **Step 4:** run the new file, then `$SDK/flutter test` for the whole package; expect pass.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-017): show the range and ΔT banners on the wheel screen`.

### Task 5: Production wiring and the guard

**Files:**
- Modify: `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart` (override `wheelDeltaTForecastProvider` with `status.deltaTForecastAt`)
- Test (modify): `apps/astro_mobile/test/di/wheel_wiring_test.dart`; the repo-root `test/architecture/wheel_single_provider_test.dart` must still pass (the guard already lists the provider, Task 2)
- Test (modify): `apps/astro_mobile/test/navigation/wheel_route_test.dart` and `screen_switch_test.dart` (bind `wheelDeltaTForecastProvider.overrideWithValue((_) => false)`); `apps/astro_mobile/test/app_shell_test.dart` (the override count `appOverrides.length + 6` becomes `+ 7`, comment updated)
- Check: `grep -rln "WheelScreen\|ZodiannApp()" apps/astro_mobile/test`; every hit reaching the wheel route binds the provider or uses a stub router. Integration tests use `bootstrapOverrides`, so the wiring covers them.

- [ ] **Step 1: Failing tests:** with the primary and with the backup bound, the provider is true for 2029-06-01Z and false for 2025-06-01Z; with `none` it is always false; the guard lists the new provider.
- [ ] **Step 2:** `cd apps/astro_mobile && $SDK/flutter test test/di/wheel_wiring_test.dart`; expect failure: the provider has no override. **Step 3:** wire it and update the guard. **Step 4:** run the files above and the whole `astro_mobile` suite; expect pass.
- [ ] **Step 5: Commit** `feat(ZOD-NFR-017): bind the ΔT forecast check in the app`.

### Task 6: Verification and records

- [ ] `$SDK/dart format --set-exit-if-changed .` and `$SDK/flutter analyze` (or the Melos scripts, `$SDK/dart run melos run <script>`), then the tests of `shared_ui`, `feature_wheel` and `astro_mobile`, one package at a time; record exit codes and counts.
- [ ] Gate: do not open the PR while the ARB description still says the Hebrew is a draft.
- [ ] The architecture guards pass.
- [ ] Phone check (physical device only; nothing installed or removed without approval): the wheel at 2050 shows the ΔT banner in English and Hebrew; at 2026 none. Record the result, or state it was not run.
- [ ] Update `docs/development/TASKS.md`, the task file Status and criteria, and `docs/PROGRESS.md` (plan path, decisions D1 to D10, verification with commands and commit). Do not edit the FND-011 or EPH-002 decision records; record the hand-off in PROGRESS.
- [ ] Independent whole-branch review; fix Important findings test-first; push and open the PR.

## Out of scope

The Square screen; the crossings panel's own messages; replacing the inline errors; a new accuracy threshold or Moon-error estimate; updatable ΔT data (ZOD-EPH-007); iOS-only work.

## Plan review

**Round 1 (plan-reviewer): approve after corrections.** The design is sound; no contradiction with the specification, task file, D1 or D2.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | `Provider<bool Function(DateTime)>` is invisible to the ARCH-3 scanner (no parentheses allowed in type arguments) | Applied: `WheelDeltaTForecast` typedef (D8), scanner test added (Task 2) |
| C2 | Critical | the guard is `test/architecture/wheel_single_provider.dart`, not under an app or package | Applied (Task 5) |
| C3 | Critical | the unbound provider throws in route tests; `app_shell_test` counts overrides (`+ 6`) | Applied: both route tests, `+ 7`, a grep check (Task 5) |
| I1 | Important | no concrete commands or expected failures | Applied: commands and RED reasons per step; l10n generator and ARB tests named |
| I2 | Important | a banner appearing mid-drag may move the wheel | Applied: Review Focus and a Task 4 test; owner decision only if it jumps |
| I3 | Important | the "same helper" for the range message does not exist | Applied: D10, extraction in Task 4 |
| I4 | Important | weak screen tests | Applied: the added tests in Task 4 |
| I5 | Important | UTC boundary versus local time | Applied: D9, a non-UTC test |
| M1 to M3 | Minor | hand-off wording, full Melos commands, Hebrew draft gate | Applied |

**Open:** the Hebrew copy needs the owner's approval before the PR (gate in Task 6).

**Round 2 (plan-reviewer, focused): approve after corrections.** Round 1's corrections are right and executable.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Task 2 ran the ARCH-3 guard before its allowlist entry existed (Task 5) | Applied: the guard edit and the scanner test moved into Task 2 |
| M1 | Minor | a doc comment cannot be tested (Task 1) | Applied: a UTC-5 test of the UTC-only method |
| M2 | Minor | Task 6 said D1 to D8 | Applied: D1 to D10 |
| M3 | Minor | the "no reserved height" check was not an assertion | Applied: `tester.getTopLeft` comparison |

No open items beyond the Hebrew approval. The two-round limit is reached.
