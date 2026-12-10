# ZOD-SQR-002: Anchor Field and "Anchor to today / now" Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The Square screen's state gets the anchor, and `feature_square` gets the Anchor field: a mode-dependent date or date-and-time input with an "Anchor to today" / "Anchor to now" button, hidden entirely in numbers mode. The default anchor is today at 00:00. A mode switch keeps the anchor.

**Architecture:** The anchor joins `SquareState` (ARCH-3, one provider) as an `OffsetDateTime`, always present (numbers mode keeps it, so switching back restores it). Pure helpers build anchors from a clock and a zone; two injected providers (clock, zone) mirror the wheel's. `SquareAnchorField` is a `ConsumerStatefulWidget` patterned on `WheelTimeField`: typed text checked on Enter or blur, optional picker from the leading icon, an inline error, and a button beside the field.

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `flutter_riverpod`, `gann_core` (`OffsetDateTime`, `LocalTimeZone`, `DeviceTimeZone`, `localWallClock`), `shared_ui` (`ZodiannTextField`, `ZodiannButton`, `ZodiannIcons`, `ZodiannLocalizations`).

**Spec:** `docs/development/gann-square/ZOD-SQR-002-build-the-anchor-field-and-anchor-to-today-now-shortcut.md` (incl. its Notes); `assets/zodiann-specification.md` SQ-5, SQ-3, SQ-4, DATA-4, NFR-A3; `design-reference/zodiann/DESIGN_DECISIONS.md` D15; `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (+ `_he_`, `_datetime_`); `design-reference/zodiann/_source/square.html` lines 7-8, 37, 49, 105-107 and `kit.js` lines 38, 105; `docs/decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md` section 8 and 11 (Square anchors are not limited to 1900-2100); `docs/plans/ZOD-SQR-001-mode-switcher.md` (the state this extends).

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`. `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart`. One package at a time, foreground, `--concurrency=2`. After a cut-off run, run only what is left. Root architecture tests run with plain `D test` (never `flutter test`).
- **No numeric literals in `feature_square/lib` layout code** (`test/architecture/no_magic_dimensions_test.dart`): use tokens (`ZodiannSpace.s2`, `ZodiannSize.*`); a new width becomes a token or a named, justified constant only if the scanner allows it (read `test/architecture/dimension_literals.dart` first; the wheel's `_fieldDigits` constants are the precedent).
- **ARCH-3:** `squareStateProvider` stays the only *screen-state* provider. The two injection providers (D3) are an explicit allowlist in the guard, never state. Derived values are pure functions; the new pure files import neither riverpod nor widgets. No nested `ProviderScope`.
- **No `astro_core` import** in `feature_square` (FND-011 section 8: the Square has no ephemeris dependency, and its anchor is not limited to 1900-2100).
- **Pre-commit gates (each task's last step):** `D test test/architecture` (root), `D run melos run lint` (analyze, format, `l10n:check`), then the package tests.
- **Strings:** new ARB keys in `shared_ui` (EN and HE) with descriptions, `gen-l10n` output committed, key parity green. Labels come from `kit.js` (`anchor`, `anchorToday`, `anchorNow`); error and screen-reader strings are not in the kit and use the wheel's wording (D9).
- Not touched: `design-reference/`, the task's acceptance criteria, `apps/astro_mobile`, `feature_wheel`, `gann_core`.

## Decisions

- **D1. Anchor type and state.** `SquareState.anchor` is a required, non-null `OffsetDateTime` (the type `SquareConfig` saves, DATA-4). Non-null in every mode so a numbers-mode round trip restores it; ZOD-DAT-005 maps it to `SquareConfig` (null in numbers mode) later. `SquareState`'s constructor makes `anchor` required (no implicit "now" inside a const-like default); `SquareController.build()` supplies the default. The existing 11 `SquareState(` test call sites pass an anchor.
- **D2. Default anchor = today 00:00 in the device zone** (SQ-5), computed in `build()` from the injected clock and zone: `todayAnchor(nowUtc, zone)`. If local midnight is skipped by a clock change, the anchor falls back to the first valid wall-clock instant of that day (D6).
- **D3. Two injection providers** `squareClockProvider` (`DateTime Function()`, UTC) and `squareTimeZoneProvider` (`LocalTimeZone`, default `DeviceTimeZone()`), as `wheelClockProvider` / `wheelTimeZoneProvider` do. Defaults need no app binding. They hold no state; they go on a named allowlist in the root ARCH-3 guard. The wheel has the same allowlist.
- **D4. Shortcut semantics.** `SquareController.anchorToCurrent()`: dates mode sets today 00:00 (field precision is the day); date-and-time mode sets now truncated to the minute (field precision is the minute); numbers mode is a no-op (the button is hidden). `setAnchor(OffsetDateTime)` is the setter the field uses; it accepts any anchor in any mode.
- **D5. What the field shows and reads** (task Notes, owner decision 2026-11-12).
  - *Dates mode:* shows `anchor.wallClock`'s calendar date (unaffected by travel). A typed date becomes **that date at 00:00** (D6), so editing a date drops any time of day the anchor had.
  - *Date-and-time mode:* shows the anchor **instant in the device zone** (`localWallClock(anchor.instant, zone)`), so it matches the centre cell after travel. A typed value is read as device wall clock; a skipped time is an error; a repeated time takes the first occurrence (the wheel's rule). Text equal to what is shown is not a change, so the saved offset survives a mere blur after travel.
  - The stored offset of a new anchor is `zone.offsetMinutesAt(instant)`.
- **D6. Local midnight.** `anchorAtLocalMidnight(y, m, d, zone)` returns the exact local 00:00 instant. When `zone` skips that midnight (a clock change at 00:00), there is no 00:00: it returns the instant of the clock change, the first valid time of that day, with the offset in effect then (`zone.offsetMinutesAt(instant)`, as every anchor stores), so the anchor reads that date in both modes (dates mode shows the date, date-and-time mode shows the first valid time, for example 01:00).
- **D7. Text formats.** English `dd/MM/yyyy` and `dd/MM/yyyy HH:mm`; Hebrew `d.M.yyyy` and `d.M.yyyy HH:mm`; Western digits, 24-hour (L-7, L-12), matching the wheel's interim formatters and the kit's values (`15/04/2026`, `15.4.2026`). A feature-local interim copy lives in `square_anchor_text.dart`; ZOD-L10-010 later centralises it (its task file already names the Square's anchor).
- **D8. Year range.** 4-digit years 0001 to 9999; nothing else restricts the anchor (FND-011 Q3). Cells that pass year 9999 are the canvas's concern (ZOD-SQR-005).
- **D9. Picker and strings.** The leading icon opens `showDatePicker` (dates) or date then time pickers (date and time), as the wheel's does, with 24-hour time. The picker is not named in SQ-5 or the task; it is included for touch entry, and dropping it removes one icon tap handler and one string . New strings: `squareAnchorLabel` "Anchor" / "עוגן", `squareAnchorToday` "Anchor to today" / "עיגון להיום", `squareAnchorNow` "Anchor to now" / "עיגון לעכשיו" (kit); `squareAnchorErrorDate({example})` "Enter the date like {example}.", `squareAnchorErrorDateTime({example})` "Enter the date and time like {example}, in 24-hour time.", `squareAnchorErrorSkipped` (the wheel's skipped-time wording; shown in date-and-time mode only, since dates mode never yields a skipped time, D6), `squareAnchorOpenPicker` "Open the calendar" (not in the kit; Hebrew to be supplied or approved).
- **D10. Layout** (kit `.controls .anchor-group`): label "Anchor" above a row of the input and the button, bottom-aligned, `ZodiannSpace.s2` between. Input width 210 on desktop, 190 on tablet, flexible on phone (the kit's media queries). The class comes from `ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width)` (`ZodiannLayout` has only `phone` and `regular` and no width field). 210 and 190 are `static const double` names in the field's file, the wheel's precedent (`_fieldDigits`); read `test/architecture/dimension_literals.dart` first, and if the scanner rejects them, add two `ZodiannSize` tokens in `shared_ui` instead (and list that file). Task 4 Step 4 runs `D test test/architecture/no_magic_dimensions_test.dart`. Icon: `calendar` in dates mode, `clock` in date-and-time mode; button variant `accentOutline` with the `anchor` icon (the variant's doc names "Anchor to ..."). At large text the button drops under the field, as `WheelTimeField` does.
- **D11. Verification scope.** Host only: nothing mounts the field until ZOD-SQR-020. Fidelity by structure plus a by-eye render against the three screenshots.
- **D12. Subagents.** Sequential, native (`executing-plans`): the tasks share one state class and each builds on the previous.

## Files

| File | Change |
|---|---|
| `packages/feature_square/lib/src/state/square_anchor.dart` | new, **pure**: `todayAnchor`, `nowAnchor`, `anchorAtLocalMidnight`, `anchorShownWallClock` |
| `packages/feature_square/lib/src/state/square_anchor_text.dart` | new, **pure**: format and parse of the field text, `utcFromLocalWallClock` (interim copy) |
| `packages/feature_square/lib/src/state/square_clock.dart` | new: `squareClockProvider`, `squareTimeZoneProvider` |
| `packages/feature_square/lib/src/state/square_state.dart` | add `anchor`; controller `build`, `setAnchor`, `anchorToCurrent` |
| `packages/feature_square/lib/src/controls/square_anchor_field.dart` | new: `SquareAnchorField` |
| `packages/feature_square/lib/feature_square.dart` | export the above |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` + generated | the keys of D9 |
| `test/architecture/square_single_provider_test.dart` | allowlist the two injection providers; keep purity scan, extend it to the two new pure files |
| `packages/feature_square/test/...` | `state/square_anchor_test.dart`, `state/square_anchor_text_test.dart`, `state/square_state_test.dart` (extended; its 11 `SquareState(` call sites updated), `square_arch3_test.dart` (existing; expected providers become the set of three), `square_anchor_field_test.dart`, `support/square_harness.dart` (`pumpSquare` gains `overrides`, plus a `FakeClock`) |
| `packages/shared_ui/lib/src/theme/tokens/...` | only if the dimension scanner rejects the two width constants (D10) |
| `docs/development/gann-square/ZOD-SQR-002-...md`, `ZOD-SQR-003`/`004` Notes if needed, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and records, after verification only |

## Review Focus

1. A mode switch (any of the six pairs) keeps the anchor exactly, including its offset; numbers then back restores it.
2. Date-and-time anchor after travel: shown in the new zone, and a blur without edits does not rewrite the stored offset.
3. DST: typing a skipped wall-clock time shows the error and keeps the last anchor; typing a repeated time takes the first occurrence; "today 00:00" when local midnight is skipped still reads that date.
4. Invalid text (empty, `31/02/2026`, `24:00`, letters, wrong separator for the language) never throws, shows the fix, and leaves the state unchanged.
5. Rapid use: typing then tapping the shortcut replaces the typed text and clears the error. Hostile paste (Arabic-Indic digits, bidi marks, newlines, seconds, very long text) is rejected as malformed with the error shown, never throws.

## Task 1: Pure anchor helpers and text (TDD)

**Files:** `lib/src/state/square_anchor.dart`, `lib/src/state/square_anchor_text.dart`; tests `test/state/square_anchor_test.dart`, `test/state/square_anchor_text_test.dart`.

**Interfaces:**
- Produces (`square_anchor.dart`): `OffsetDateTime anchorAtLocalMidnight(int year, int month, int day, LocalTimeZone zone)`; `OffsetDateTime todayAnchor(DateTime nowUtc, LocalTimeZone zone)`; `OffsetDateTime nowAnchor(DateTime nowUtc, LocalTimeZone zone)` (floors to the minute; offset from the zone); `OffsetDateTime anchorAtInstant(DateTime utc, LocalTimeZone zone)`; `DateTime anchorShownWallClock(OffsetDateTime a, SquareMode mode, LocalTimeZone zone)` (dates: `a.wallClock`; date-and-time: `localWallClock(a.instant, zone)`).
- Produces (`square_anchor_text.dart`): `String formatAnchorDate(DateTime wall, {required bool hebrew})`; `String formatAnchorDateTime(DateTime wall, {required bool hebrew})`; sealed `ParsedAnchor` = `AnchorParsed(OffsetDateTime anchor)` | `AnchorMalformed` | `AnchorTimeSkipped`; `ParsedAnchor parseAnchorDate(String text, LocalTimeZone zone, {required bool hebrew})`; `ParsedAnchor parseAnchorDateTime(String text, LocalTimeZone zone, {required bool hebrew})`; `DateTime? utcFromLocalWallClock(int y, int mo, int d, int h, int mi, LocalTimeZone zone)`.

- [ ] **Step 1: RED tests** with a test `LocalTimeZone` that has a spring-forward (skips 02:00-03:00 local on a fixed date) and a fall-back (repeats 01:00-02:00), plus `FixedOffsetTimeZone`. Assertions:
  - `anchorAtLocalMidnight(2026, 11, 1, FixedOffsetTimeZone(120))` has `instant == 2026-10-31T22:00Z`, `offsetMinutes == 120`, `wallClock == 2026-11-01 00:00`.
  - Skipped midnight (zone that jumps 00:00 to 01:00): result's `wallClock` is that date at 00:00 and does not throw.
  - `todayAnchor` near a UTC day boundary uses the zone's date (now `2026-11-01T22:30Z` at +2 gives 2 Nov 00:00 local).
  - `nowAnchor` drops seconds and milliseconds (`...T10:15:59.999Z` gives `10:15`).
  - `anchorShownWallClock` date-and-time after travel: anchor `1.11.2026 00:00 (+02:00)` in a +0 zone shows `31.10.2026 22:00`; dates mode shows `1.11.2026` whatever the zone (task Notes example).
  - Format: `formatAnchorDate` EN `15/04/2026`, HE `15.4.2026`; datetime EN `01/11/2026 00:00`, HE `1.11.2026 00:00`.
  - Parse accepts the same strings back (round trip) and a trimmed value. Digit rules (the wheel's): day and month `\d{1,2}`, year exactly 4 digits, hour `\d{1,2}`, minute exactly 2 digits; so `1/1/2026` (EN), `01.11.2026` (HE) and `1/1/2026 9:05` are accepted. Rejects, as `AnchorMalformed` and never throwing: `''`, `'31/02/2026'`, `'29/02/2027'`, `'01/13/2026'`, `'1/1/26'`, `'01/11/2026 24:00'`, `'01/11/2026 12:60'`, `'01/11/2026 12:5'`, `'01/11/2026 12:30:45'`, `'01.11.2026'` in English, `'01/11/2026'` in Hebrew, `'abc'`, Arabic-Indic digits `'٠١/١١/٢٠٢٦'`, text with U+200E, U+200F or U+202A to U+202E around a valid date, an embedded newline, a 10,000-character string; `'29/02/2028'` is accepted; year `0000` is malformed and `0001` and `9999` are accepted (D8).
  - Extremes through the zone logic: `anchorAtLocalMidnight(1, 1, 1, FixedOffsetTimeZone(120))` does not throw (instant in year 0, wall clock 0001-01-01); `parseAnchorDateTime('31/12/9999 23:59', FixedOffsetTimeZone(-300))` does not throw (instant in year 10000). Saving such an instant is ZOD-DAT-005's concern.
  - `anchorAtInstant(utc, zone)` stores `zone.offsetMinutesAt(utc)` and keeps the instant (non-minute-aligned instants are kept as given; only `nowAnchor` floors).
  - `parseAnchorDateTime` in the DST test zone: a skipped wall time gives `AnchorTimeSkipped`; a repeated one gives the earlier instant. `parseAnchorDate` never gives `AnchorTimeSkipped`.
  - Parsed anchors store `zone.offsetMinutesAt(instant)`.
  Run from `packages/feature_square`: `F test --concurrency=2 test/state/square_anchor_test.dart test/state/square_anchor_text_test.dart`. Expected: compile errors (undefined functions), not assertion failures.
- [ ] **Step 2: implement (GREEN).** Both files import only `dart:core`, `gann_core` and `foundation`-free code (no riverpod, no widgets). `utcFromLocalWallClock` follows the wheel's approach (candidates from the offsets a day either side, kept when they round trip, earliest wins). Re-run the Step 1 command. Expected: `All tests passed`.
- [ ] **Step 3: gates:** `F analyze` and `D format --set-exit-if-changed` on the package. Expected: exit 0.
- [ ] **Step 4: commit** `feat(ZOD-SQR-002): add the anchor helpers and field text rules`.

## Task 2: State, controller and injected clock (TDD)

**Files:** `lib/src/state/square_clock.dart`, `lib/src/state/square_state.dart`, `lib/feature_square.dart`; tests `test/state/square_state_test.dart`, `test/support/square_harness.dart`; root guard `test/architecture/square_single_provider_test.dart`.

**Interfaces:**
- Consumes: Task 1's `todayAnchor`, `nowAnchor`.
- Produces: `typedef SquareClock = DateTime Function()`; `Provider<SquareClock> squareClockProvider`; `Provider<LocalTimeZone> squareTimeZoneProvider`; `SquareState({mode, size, selectedCell, required OffsetDateTime anchor})` with `anchor` in `copyWith` (the anchor cannot be cleared), `==`, `hashCode`, `toString`; `SquareController.setAnchor(OffsetDateTime)`, `SquareController.anchorToCurrent()`.

- [ ] **Step 1: update the existing tests.** Pass an anchor at the 11 `SquareState(` call sites (all in `test/state/square_state_test.dart`). Harness: `pumpSquare` gains `List<Override> overrides = const []` passed to its `ProviderScope`; add `class FakeClock { DateTime now; DateTime call() => now; }` (a mutable holder; tests set `now` to advance time) and `squareOverrides(FakeClock clock, {LocalTimeZone? zone})` returning the two provider overrides. Widget tests reach the state through `ProviderScope.containerOf(tester.element(find.byType(<the field>)))`. Update `test/square_arch3_test.dart`: the observer's added providers are compared **as a set** to `{squareStateProvider, squareClockProvider, squareTimeZoneProvider}`, still with exactly one `ProviderScope`. Add RED tests (a `ProviderContainer` with a fixed clock `2026-11-01T10:20:30Z` and `FixedOffsetTimeZone(120)`):
  - Initial anchor equals `todayAnchor` of that clock (1 Nov 2026 00:00, +02:00); initial state is otherwise the SQR-001 default.
  - `setMode` through all six ordered pairs keeps `anchor` identical (`==`, same offset); numbers then dates restores the typed anchor.
  - `setAnchor` replaces the anchor and keeps mode, size and selected cell; works in numbers mode.
  - `anchorToCurrent` in dates mode gives today 00:00; in date-and-time mode gives `10:20` local (seconds dropped); in numbers mode leaves the state unchanged (no notification).
  - After advancing the fake clock, `anchorToCurrent` uses the new time (the clock is read per call, not captured).
  - `SquareState` equality and `hashCode` include the anchor; `copyWith` keeps it.
  Run: `F test --concurrency=2 test/state/square_state_test.dart`. Expected: compile errors (`anchor` and `anchorToCurrent` undefined).
- [ ] **Step 2: update the root guard first (RED).** In `test/architecture/square_single_provider_test.dart` add `squareInjectionProviders` = `{'squareClockProvider': 'the current instant, so tests fix the time (D3)', 'squareTimeZoneProvider': 'the device zone rule, so tests inject a fake zone (D3)'}`; the wheel's `injectionProviders` map is wheel-specific, so the Square declares its own, reusing the scanner functions of `wheel_single_provider.dart`. Rewrite both existing tests: "exactly one provider" asserts the declared names minus the allowlist equal `['squareStateProvider']` and every allowlist entry is declared; "no code-generated provider" asserts `count - allowlisted == 1`. Add scanner controls as the wheel's test group has (lines ~90-145): an allowlisted name is not counted as state, and a non-allowlisted extra `Provider` still fails; extend the purity scan to `square_anchor.dart` and `square_anchor_text.dart` (no riverpod). Run `D test test/architecture/square_single_provider_test.dart`. Expected before Step 3: fails (the injection providers are not declared yet).
- [ ] **Step 3: implement (GREEN).** `square_clock.dart` declares the two providers with the same shapes as the wheel's (`DateTime.now().toUtc()`; `DeviceTimeZone()`). `SquareController.build()` returns `SquareState(anchor: todayAnchor(clock(), zone))`; `anchorToCurrent` switches on `state.mode`. Export from `feature_square.dart`. Re-run the Step 1 and Step 2 commands. Expected: green.
- [ ] **Step 4: gates:** package tests, `F analyze`, format, `D test test/architecture`, `D run melos run lint`. Expected: exit 0 each; record counts.
- [ ] **Step 5: commit** `feat(ZOD-SQR-002): add the anchor to the square state`.

## Task 3: Strings (EN and HE)

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated files.

- [ ] **Step 1: RED.** Add the D9 keys to `app_en.arb` only; run `D test test/architecture/l10n_key_parity_test.dart` from the root. Expected: fails naming the Hebrew keys missing.
- [ ] **Step 2: add keys** with descriptions citing `kit.js` (`anchor`, `anchorToday`, `anchorNow`) or "not in the kit" and ZOD-SQR-002; the error strings take `{example}` as the wheel's does. Hebrew (the kit's for the first three, the wheel's wording for the rest): `squareAnchorLabel` "עוגן", `squareAnchorToday` "עיגון להיום", `squareAnchorNow` "עיגון לעכשיו", `squareAnchorOpenPicker` "פתיחת לוח השנה", `squareAnchorErrorDate` "הזינו תאריך כמו {example}.", `squareAnchorErrorDateTime` "הזינו תאריך ושעה כמו {example}, בשעון 24 שעות.", `squareAnchorErrorSkipped` "השעה הזאת לא קיימת באזור הזמן שלכם, כי השעון משתנה אז. בחרו שעה אחרת."
- [ ] **Step 3: regenerate and check (GREEN).** From `packages/shared_ui`: `F gen-l10n`; root: `D run tool/check_l10n.dart`, `D test test/architecture`, `D run melos run lint`; `shared_ui`: `F test --concurrency=2 test/l10n`. Expected: exit 0 each.
- [ ] **Step 4: commit** `feat(ZOD-SQR-002): add the anchor field strings`.

## Task 4: `SquareAnchorField` (TDD)

**Files:** `lib/src/controls/square_anchor_field.dart`, `lib/feature_square.dart`; test `test/square_anchor_field_test.dart`.

**Interfaces:** Consumes `squareStateProvider` (`mode`, `anchor`), `SquareController.setAnchor` / `anchorToCurrent`, `squareTimeZoneProvider`, Task 1's format and parse functions, Task 3's strings. Produces `class SquareAnchorField extends ConsumerStatefulWidget` (`const SquareAnchorField({super.key})`).

- [ ] **Step 1: RED widget tests** (`pumpSquare` with the harness overrides: clock `2026-11-01T10:20:30Z`, zone +2, EN unless stated):
  - **Numbers mode:** `find.byType(ZodiannTextField)` and `find.byType(ZodiannButton)` find nothing, and the widget's render size is zero. Switching to dates shows both; back to numbers hides them (criterion 1).
  - **Default (criterion 2):** dates mode shows `01/11/2026`; date-and-time shows `01/11/2026 00:00`; HE shows `1.11.2026` / `1.11.2026 00:00`, laid out LTR.
  - **Labels:** "Anchor" label; the button reads "Anchor to today" in dates mode and "Anchor to now" in date-and-time mode, HE the kit's strings; the leading icon is `calendar` in dates and `clock` in date-and-time.
  - **Shortcut (criterion 3):** change the anchor to `05/05/2020`, advance the fake clock, tap the button in dates mode: the state's anchor is the new today 00:00 and the text updates; in date-and-time mode the anchor is now to the minute and the text shows it.
  - **Typed edit:** enter `15/04/2026` and submit: state anchor is `15/04/2026 00:00` at +02:00 and the text is normalised; blur without Enter also commits; an unchanged value does not call `setAnchor` (spy via a `ProviderObserver`).
  - **Invalid:** `31/02/2026` shows the format error with the example and keeps the typed text and the old anchor; correcting it clears the error; the shortcut clears the error and replaces the text.
  - **Skipped time:** with the DST test zone, a skipped date-and-time value shows the skipped-time message and changes nothing.
  - **Travel:** anchor `01/11/2026 00:00 (+02:00)` under a +0 zone shows `31/10/2026 22:00` in date-and-time mode and `01/11/2026` in dates mode; blurring without editing leaves the anchor `==` to before (offset kept).
  - **External change:** another `setAnchor` or a language change updates the text unless the user is mid-edit (the wheel field's rule).
  - **Mode switch (Review Focus 1):** dates to date-and-time keeps the anchor and re-formats the text; type an anchor, hide the field in numbers mode, show it again: the same anchor is shown.
  - **Picker:** tapping the leading icon opens the date picker; choosing a date commits it (dates); in date-and-time mode a date pick then a time pick commits both.
  - **Layout:** at 1280 and 390 wide the button sits beside the field with the end of the row bottom-aligned; with a large text scale (2.0) at 390 the button moves under the field and the field stays focused if it had focus; no overflow in either.
  - **Semantics:** the field has its visible label as its semantic label; the button is a focusable stop with its label; the picker icon has `squareAnchorOpenPicker`.
  - **Rebuilds:** changing size or selection does not rebuild the field (build counter), as the mode field's test does.
  - **ARCH-3:** the pumped tree has one `ProviderScope`, and the observer's added providers, as a set, are exactly the three declared (same assertion as the updated `square_arch3_test.dart`).
  Run: `F test --concurrency=2 test/square_anchor_field_test.dart`. Expected: compile error (`SquareAnchorField` undefined).
- [ ] **Step 2: implement (GREEN).** Follow `WheelTimeField`: a controller, a focus node, `_canonical` text, a `TapRegion` that unfocuses on an outside tap, and `LayoutBuilder` deciding beside or under (precedent: its `_fieldChrome` and `_nowLabel` constants, kept as the wheel keeps them). Watch only `mode` and `anchor` (`select`). Return `SizedBox.shrink()` in numbers mode. `_commit` parses by mode (D5), calls `setAnchor`, and re-formats. Input width by breakpoint (D10). The button calls `anchorToCurrent`, then re-syncs the text and clears the error. Pickers per D9 with `firstDate` 0001-01-01 and `lastDate` 9999-12-31.
- [ ] **Step 3: by-eye check.** Render the field in dates (EN dark, HE dark) and date-and-time (HE dark) at the screenshots' scale next to the crops of `02-square-of-nine_dates_desktop_en_dark.png`, `..._dates_desktop_he_dark.png`, `..._datetime_desktop_he_dark.png`. Record what was compared, not a pixel claim.
- [ ] **Step 4: gates.** `F test --concurrency=2` in `feature_square`, then `shared_ui`; `F analyze` and `D format --set-exit-if-changed` for both; root `D test test/architecture` (includes `no_magic_dimensions_test.dart`) and `D run melos run lint`. Expected: exit 0; record counts.
- [ ] **Step 5: commit** `feat(ZOD-SQR-002): add the anchor field`.

## Plan review

**Round 1 (verdict: approve after corrections; no Critical).**
- I1 (`square_arch3_test.dart` would fail once the controller reads the two injection providers): applied. Task 2 Step 1 updates it to a set of three; Task 4's ARCH-3 test uses the same set.
- I2 (the root guard's one-provider and count tests would fail): applied. Task 2 Step 2 rewrites both to subtract the allowlist, declares the Square's own map, and adds the wheel-style scanner controls.
- I3 (`ZodiannLayout` has no width or tablet class): applied. D10 uses `ZodiannBreakpoint.forWidth`, named width constants with a token fallback, and runs the dimension scanner.
- I4 (harness lacked `overrides`, a mutable clock and container access): applied. Task 2 Step 1 defines `overrides`, `FakeClock` and `ProviderScope.containerOf`.
- M1 (digit rules), M2 (hostile paste), M3 (year extremes), M4 (`anchorAtInstant` test), M5 (call-site file), M6 (skipped message only in date-and-time mode): applied.
- Needs user decision: O1 to O4, as listed below.

**Round 2 (focused on the revision; verdict: approve; no Critical or Important).** I1 to I4 and M1 to M6 confirmed resolved against the guard, scanner, harness and layout contracts.
- M1 (this section recorded approval wording): applied, the wording is removed.
- M2 (Task 3 Step 2 leaves the Hebrew for the non-kit strings to the executor): applied. The exact Hebrew is written into Task 3 Step 2.
- Two rounds are used; nothing is left unresolved except O1 to O4.

## Acceptance mapping

| Criterion | Proved by |
|---|---|
| Anchor field and shortcut hidden entirely in numbers mode | Task 4 numbers-mode test (nothing in the tree, zero size) |
| Default anchor on first open is today at 00:00 | Task 2 initial-anchor test; Task 4 default-text tests (both modes, both languages) |
| Shortcut sets today or now by mode | Task 2 `anchorToCurrent` tests; Task 4 shortcut tests |
| Task Notes: anchor kept across a mode switch; date-and-time shows the device zone | Task 2 six-pair test; Task 4 travel and mode-switch tests |

## Documentation after verification

Task file status and a Notes line (decisions D4 to D8: the anchor is always present; dates edits reset the time to 00:00; the clock and zone providers); `TASKS.md` row; `PROGRESS.md` (Completed Tasks row, Current Task, Next Recommended Task, Technical Decisions for D1, D3 and D5, Git State, Verification with commands, counts and head commit). A hand-off line in ZOD-SQR-004 Notes: it reads the anchor from `SquareState` and the clock and zone from the new providers. No approval history in either document.

## Risks

- **Duplicated DST helper.** `utcFromLocalWallClock` exists in `feature_wheel`; the copy is deliberate (features must not depend on each other) and tested with the same skip and repeat cases. ZOD-L10-010 or a later move into `gann_core` removes the duplicate.
- **`SquareState` signature change** touches every existing construction site; the six-pair and size tests guard against regressions.
- **`feature_square` pubspec** needs no new dependency; if the pickers need `material_ui` symbols already used by the mode field, nothing changes.
- **Hebrew copy** for the non-kit strings is the wheel's wording; only the ARB changes if other wording is wanted.


## Final review

One independent review of the whole branch (`2e33303..55c9d49`). No Critical finding. One Important finding, fixed test-first: a zone that skips local midnight produced an anchor whose offset did not match its instant, so date-and-time mode read the previous day at 23:00 (D6 now says the anchor is the instant of the clock change; test `a skipped midnight gives the instant the clock changes` RED then GREEN). Minors fixed: the picker's start date is clamped to the pickable years (test RED then GREEN); the circular import between the two pure files (the zone helper moved into `square_anchor.dart`) and the `foundation` import are gone; stale comments; missing tests (language change, focus kept, hostile text leaves the state unchanged, the three providers seen by the field). Deferred minors: the button lines up with the bottom of an error message rather than the input (the wheel's time field does the same); no widget test for a repeated hour (the unit test covers it). `app_he.arb` shows line-ending churn because the repository normalises line endings on commit.
