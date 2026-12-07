# ZOD-WHL-020 Degree-Crossings Filter Row Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, in the current session). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Body, From, To, Sign and Degree filters of the degree-crossings panel, holding an always-valid filter that ZOD-WHL-021 turns into a `CrossingQuery`.

**Architecture:** A new `ZodiannSelectField` in `shared_ui` (a closed field plus a themed Flutter menu). In `feature_wheel`, pure date rules (`crossing_filter.dart`), one new `WheelState.crossingFilter` field (ARCH-3: no new provider) and a `WheelCrossingFilters` widget. Nothing runs a query and nothing mounts the row on a screen (ZOD-WHL-021, ZOD-WHL-025).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `material_ui` (`MenuAnchor`, `showDatePicker`), Riverpod, gen-l10n. No new dependency.

**Spec:** `assets/zodiann-specification.md` WH-16, WH-20, NFR-R2; `docs/development/zodiac-wheel/ZOD-WHL-020-build-the-degree-crossings-filter-row.md`; `design-reference/zodiann/MASTER.md` §7.3, `_source/wheel.html` (`.filters`), `_source/kit.css` (`.field`, `.input.select`).

## Global Constraints

- Defaults: body "All except the Moon", From today, To one year ahead, sign "Any sign", degree 0°.
- Degree is 0 to 29, with **no** "any degree" option.
- Range cap: `CrossingQuery.maxSpan` (3,660 days). Range limits: `SupportedDateRange`. Read both from `astro_core`; never restate them.
- Filter state holds `Body?` / `ZodiacSign?` values, never display names (ZOD-L10-007).
- Every visible string comes from `ZodiannLocalizations`; dates and degrees are left to right in Hebrew (L-7).
- Sizes come from tokens (`no_magic_dimensions_test.dart`); sentence case; icons only through `ZodiannIcon`.
- `feature_wheel` keeps one screen-state provider (`wheel_single_provider_test.dart`).
- Never read the machine's time zone in a test: use `FixedOffsetTimeZone` or `RuleZone`.
- Run the SDK as `"$HOME/fvm/versions/3.50.0/bin/flutter"` / `dart`, not through `fvm.bat` (it can report exit 0 for a failure). Run suites one at a time.

## Decisions

Owner decisions (this task):

- **O1:** Body, Sign and Degree open Flutter's standard menu under the field, in app colours. No design shows the open state.
- **O2:** a range that is too long, reversed or outside the supported range is **rejected with a message**; the typed text stays and the last valid filter keeps applying. Nothing is auto-corrected.

Owner decisions O3 (P1) and O4 (P9), and plan decisions:

- **P1, the range includes both days.** From is the first instant of its local day, To the last instant of its local day. The longest accepted To is From + 3,659 calendar days (3,660 days counted inclusively). This is how the task file's Note "3,660 calendar days apart can be an hour over" is read; Task 5 adds that reading to the task file.
- **P2, instants are trimmed, never dates.** `end = min(end of To, start + maxSpan, SupportedDateRange.end)` and `start = max(start of From, SupportedDateRange.start)`. A clock change makes at most the last hour of the longest range drop off.
- **P3, which dates exist:** From and To must lie between the local dates of `SupportedDateRange.start` and `.end` (as the ZOD-WHL-014 picker).
- **P4, "today"** is the local date of `wheelClockProvider` in `wheelTimeZoneProvider`, read once when the state is built; it does not follow `WheelState.moment` or midnight. "One year ahead" is the same date next year (29 February gives 28 February). From is today clamped into P3. To is the same date one year after that clamped From, then clamped into P3.
- **P5, where errors show:** a bad date text or a date outside P3 under its own field; a reversed or too long range under To.
- **P6, the row owns its own padding and bottom rule** (`.filters`: 16/20, phone 12/16, `line-soft`). The panel and its head are ZOD-WHL-025's and ZOD-WHL-021's.
- **P7, breakpoints** as the positions table: two columns at width ≤ 1100, phone padding below 700. Body spans both columns (`.f-body`).
- **P8, menu look** (design gap): `surface-2`, 1 px `line` outline, no shadow, 44 px items, at most 320 high and scrolling, as wide as the field; the selected item has the `accent-soft` fill **and** the 3 px `accent` start bar (not colour alone).
- **P9, new copy** not in `kit.js` (an exception to the kit-only copy rule, as ZOD-FND-011 Q5), in the register of the existing Hebrew errors:

| Key | English | Hebrew |
|---|---|---|
| `crossingsErrorDateFormat(example)` | Enter a date like {example}. | הזינו תאריך כמו {example}. |
| `crossingsErrorEndBeforeStart(from)` | To is before From. Choose {from} or later. | תאריך הסיום קודם לתאריך ההתחלה. בחרו {from} או מאוחר יותר. |
| `crossingsErrorTooLong(days, latest)` | The range can be at most {days} days. Choose {latest} or earlier. | הטווח יכול להיות עד {days} ימים. בחרו {latest} או מוקדם יותר. |

## Review Focus

1. Moving both dates forward: From past the old To shows an error, then fixing To applies **both** (Task 4).
2. A zone that skips local midnight: the day starts at its first existing instant, no crash (Task 2).
3. Going back to "All except the Moon" / "Any sign" (a `null` value) after picking one (Tasks 1 and 4).
4. Hebrew: dates and "0°" read left to right, `d.M.yyyy` parses (Tasks 1 and 4).
5. A 320 px phone with text scale 2.0: no overflow, the menu still opens and scrolls (Tasks 1 and 4).

---

### Task 1: `ZodiannSelectField` (shared_ui)

**Files:**
- Create: `packages/shared_ui/lib/src/widgets/zodiann_select_field.dart`
- Modify: `packages/shared_ui/lib/shared_ui.dart`, `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart`
- Test: `packages/shared_ui/test/widgets/select_field_test.dart`, `select_field_sheet_test.dart`, `test/support/field_features.dart` (modify)

**Interfaces:**
- Produces:

```dart
final class ZodiannSelectOption<T> {
  const ZodiannSelectOption({required T value, required String label});
}

class ZodiannSelectField<T> extends StatelessWidget /* or Stateful */ {
  ZodiannSelectField({
    Key? key,
    required String label,
    required List<ZodiannSelectOption<T>> options, // non-empty, unique values
    required T value,                              // one of the options; T may be nullable
    required ValueChanged<T>? onChanged,           // null disables
    bool ltr = false,                              // value and items laid out left to right
  });
  static const Key boxKey;                         // the drawn 40 px box
}
```

- Tokens: `ZodiannSize.selectMenuMaxHeight = 320.0`.

**Behaviour:** closed, it draws kit `.field` + `.input.select` exactly as `ZodiannTextField` draws its box (label 12/500 `text-2`, `fieldGap`, 40 px, `bg-raised`, `line`, radius 8, padding 12), the value on one line with an ellipsis and `ZodiannIcons.chevD` (16, `text-3`) at the end, never mirrored. Keyboard focus shows the field's `accent` border and 3 px `accent-soft` halo. The menu is `MenuAnchor` + `MenuItemButton` (P8) with `childFocusNode`, so Enter / Space open it, arrows move, Escape closes and focus returns. The selected item has focus when the menu opens and is scrolled into view. Choosing the current value does not call `onChanged`. The label, the gap and the box are one hit target (at least 44 high) that opens the menu; the drawn box stays 40. Semantics: the closed field is one button with the label and the current value; the selected item carries `selected`.

- [ ] **Step 1: Write the failing tests** in `select_field_test.dart` (options `<String?>`: `null: 'Any'`, `'a': 'Alpha'`, 28 more):
  - `closed field shows label and current value, 40 px box, chevron at the end`
  - `tap opens the menu; choosing calls onChanged and closes`
  - `a tap on the label opens the menu; the hit target is at least 44 high`
  - `choosing the null option calls onChanged(null)`
  - `choosing the current value does not call onChanged`
  - `Enter opens, arrow and Enter choose, Escape closes and focus returns`
  - `null onChanged: disabled opacity 0.45, no menu, semantics disabled`
  - `menu is at most 320 high, as wide as the field, and shows a selected item far down the list`
  - `selected item has accent-soft fill and the 3 px start bar`
  - `Hebrew: chevron at the left, ltr value starts at the physical left`
  - `semantics: one button with label and value`
  - `320 wide, text scale 2.0: no overflow closed or open`
- [ ] **Step 2: Run** `flutter test test/widgets/select_field_test.dart` in `packages/shared_ui`. Expected: fails to compile (`ZodiannSelectField` undefined).
- [ ] **Step 3: Implement** the widget, export it, add the token.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Add `select_field_sheet_test.dart`:** render the component sheet's "Body" select (`_source/components.html`, "Inputs and selectors"; copy its strings) in both themes and compare with `components_dark.png` / `_light.png` through `test/support/field_features.dart` (`measureField` reads only a leading icon: pass its existing `valueRight` and `hasIcon: false`, and add a trailing-icon box; record the sheet's top rows for this field in the test; `text_field_sheet_test.dart` stays green), with the tolerances `text_field_sheet_test.dart` uses (justify any other in the test). Run it. Expected: PASS.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-020): add the Zodiann select field`.

### Task 2: filter value and date rules (feature_wheel)

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_filter.dart`
- Modify: `packages/feature_wheel/lib/src/time/wheel_time_format.dart`, `packages/feature_wheel/lib/feature_wheel.dart`
- Test: `packages/feature_wheel/test/crossings/crossing_filter_test.dart`, `test/time/wheel_time_format_test.dart`

**Interfaces:**
- Consumes: `CrossingQuery`, `CrossingBodies`, `CrossingQueryRejectionReason`, `SupportedDateRange` (`astro_core`); `LocalTimeZone`, `localWallClock` (`gann_core`); `utcFromLocalWallClock`.
- Produces (calendar dates are UTC-flagged midnight `DateTime` carriers):

```dart
@immutable
final class CrossingFilter {
  CrossingFilter({Body? body, required DateTime from, required DateTime to,
      ZodiacSign? sign, int degree = 0}); // body null = all except the Moon
  // ArgumentError: from/to not UTC midnight, degree outside 0..29.
  CrossingFilter withBody(Body? body);
  CrossingFilter withSign(ZodiacSign? sign);
  CrossingFilter copyWith({DateTime? from, DateTime? to, int? degree});
  // == and hashCode over all five fields
}

/// `0°`: a whole degree within a sign, for this row and the results table.
String wholeDegree(int degree);
/// The local dates of the supported range's two ends (P3).
({DateTime first, DateTime last}) crossingDateBounds(LocalTimeZone zone);
/// The latest To that [from] accepts: from + 3,659 days (P1).
DateTime latestCrossingTo(DateTime from);
CrossingFilter defaultCrossingFilter(DateTime nowUtc, LocalTimeZone zone);
/// Null when valid. Order: outside (either date outside crossingDateBounds),
/// reversed, too long. This differs from the core on purpose, so that an
/// unsupported date is reported under its own field (P5).
CrossingQueryRejectionReason? checkCrossingDates(DateTime from, DateTime to, LocalTimeZone zone);
/// The query for [filter] (P1, P2). Never throws for dates that are invalid in
/// [zone] (the zone can change after the filter was set): the instants are
/// built and clamped as for valid dates, so a date just past an end is trimmed
/// to the supported range, and a range left empty or outside it is answered by
/// queryCrossings with CrossingQueryRejected.
CrossingQuery crossingQueryFor(CrossingFilter filter, LocalTimeZone zone, {bool allRows = false});

// wheel_time_format.dart
/// The date typed in the locale's format (the formats of formatWallDate), or null.
DateTime? parseWallDate(String text, {required bool hebrew});
```

**The one non-obvious rule, the start of a local day:** `utcFromLocalWallClock(y, m, d, 0, 0, zone)`; if null (midnight skipped), try each following 15 minutes of wall clock, up to 48 hours (Samoa skipped a whole day in 2011), and take the first that exists. The end of To is one microsecond before the start of the next day.

- [ ] **Step 1: Write the failing tests.** With `utc = FixedOffsetTimeZone(0)`:

```dart
expect(wholeDegree(0), '0°');
// defaults
expect(defaultCrossingFilter(DateTime.utc(2026, 11, 9, 10), FixedOffsetTimeZone(120)),
    CrossingFilter(from: DateTime.utc(2026, 11, 9), to: DateTime.utc(2027, 11, 9)));
// local today, not UTC today
expect(defaultCrossingFilter(DateTime.utc(2026, 11, 9, 23), FixedOffsetTimeZone(120)).from,
    DateTime.utc(2026, 11, 10));
// leap day
expect(defaultCrossingFilter(DateTime.utc(2028, 2, 29, 12), utc).to, DateTime.utc(2029, 2, 28));
// near and past the ends
//   2100-06-01 -> (2100-06-01, 2100-12-31)
//   2100-12-31 -> (2100-12-31, 2100-12-31)
//   2150-01-01 -> (2100-12-31, 2100-12-31)
//   1850-01-01 -> (1900-01-01, 1901-01-01)

// cap: from 2026-01-01
expect(latestCrossingTo(from), from.add(const Duration(days: 3659)));
expect(checkCrossingDates(from, latestCrossingTo(from), utc), isNull);
expect(checkCrossingDates(from, latestCrossingTo(from).add(const Duration(days: 1)), utc),
    CrossingQueryRejectionReason.rangeTooLong);
expect(checkCrossingDates(from, from, utc), isNull); // one day
expect(checkCrossingDates(from, from.subtract(const Duration(days: 1)), utc),
    CrossingQueryRejectionReason.endBeforeStart);
// unsupported before reversed
expect(checkCrossingDates(DateTime.utc(2200, 1, 1), DateTime.utc(2027, 1, 1), utc),
    CrossingQueryRejectionReason.outsideSupportedRange);
// zone changed after the filter was set: from = to = 2101-01-01 (valid in
//   UTC+2) built in FixedOffsetTimeZone(-300) does not throw, and
//   queryCrossings(port, ...) is rejected with reason endBeforeStart
// P3: with FixedOffsetTimeZone(120) the last date is 2101-01-01; 2101-01-02 is
// outsideSupportedRange. With FixedOffsetTimeZone(-300) the first is 1899-12-31.

// instants, FixedOffsetTimeZone(120), 2026-11-09..2026-11-09
//   start 2026-11-08T22:00Z, end 2026-11-09T21:59:59.999999Z
// longest range over a clock change: RuleZone.israel2026(), from 2026-06-01,
//   to latestCrossingTo(from): end - start == CrossingQuery.maxSpan
// range ends: start clamped to SupportedDateRange.start for from 1899-12-31 in
//   UTC-5; end clamped to SupportedDateRange.end for to 2101-01-01 in UTC+2
// skipped midnight: RuleZone(standardOffsetMinutes: -180, dstOffsetMinutes: -120,
//   dstStartUtc: 2026-09-06T03:00Z, dstEndUtc: 2027-01-01T00:00Z),
//   from 2026-09-06: start == 2026-09-06T03:00Z

// query fields: body null -> isA<AllExceptMoon>(); Body.moon -> SingleBody(moon);
//   sign and degree pass through as sign / degreeInSign; allRows passes through
```

  Add the agreement test: a port whose every member throws `_Reached` (`noSuchMethod`). For each valid filter above, `queryCrossings(port, crossingQueryFor(f, zone))` throws `_Reached` (the core accepted the range). `parseWallDate`: `09/11/2026` (en) and `9.11.2026` (he) give 2026-11-09; `31/02/2026`, `09/11/26`, `''`, the other locale's format give null.
- [ ] **Step 2: Run** `flutter test test/crossings/crossing_filter_test.dart test/time/wheel_time_format_test.dart` in `packages/feature_wheel`. Expected: compile failure.
- [ ] **Step 3: Implement** and export. Keep `crossing_filter.dart` free of Flutter widgets and Riverpod.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-020): add the crossing filter and its date rules`.

### Task 3: filter state in `WheelState`

**Files:**
- Modify: `packages/feature_wheel/lib/src/state/wheel_state.dart`
- Test: `packages/feature_wheel/test/state/wheel_crossing_filter_test.dart`; modify `packages/feature_wheel/test/wheel_screen_test.dart` and the tests listed below

**Existing tests affected** (`build` now reads `wheelTimeZoneProvider`): in `wheel_screen_test.dart`, `pumpWheelScreen` overrides it with `FixedOffsetTimeZone(0)` and the ARCH-3 observer test also excludes it (one state provider, plus the injected clock, zone and port). Every other test that builds the wheel state overrides it with a fixed zone too: `state/wheel_playback_test.dart`, `state/wheel_snap_test.dart`, `state/wheel_state_test.dart`, `support/{drag,readout,step,table}_harness.dart`, and `wheel_drag_mode_bar_test.dart` and `time/wheel_positions_test.dart` where they build it, and `apps/astro_mobile/test/navigation/screen_switch_test.dart`. The `wheel_state_test.dart` case asserting that the zone provider defaults to the device zone keeps a container with no override (it never builds the state).

**Interfaces:**
- Produces: `WheelState.crossingFilter` (non-null); `WheelState({..., CrossingFilter? crossingFilter})`, defaulting to `defaultCrossingFilter(moment, FixedOffsetTimeZone(0))` so existing test constructions stand; `copyWith(crossingFilter:)`, `==`, `hashCode`; `WheelController.setCrossingFilter(CrossingFilter filter)`, which throws `ArgumentError` (state unchanged) when `from` or `to` differs from the state's and `checkCrossingDates` fails in `wheelTimeZoneProvider` (unchanged dates are not re-checked, so a menu choice cannot throw after a zone change).
- `WheelController.build` reads the clock **once** and passes `defaultCrossingFilter(now, ref.read(wheelTimeZoneProvider))`.

- [ ] **Step 1: Write the failing tests:** `the initial filter uses the zone's local today` (clock 2026-11-09T23:00Z, UTC+2 gives from 2026-11-10); `setMoment, stepBy and setPointerLongitude leave the filter` (set a non-default filter first, then move the moment to another date); `setCrossingFilter changes only the filter`; `setCrossingFilter rejects a reversed, too long and out-of-range filter`; `a body change with unchanged dates is accepted after the zone moves them out of bounds`; `states differing only in the filter are unequal`.
- [ ] **Step 2: Run** `flutter test test/state/wheel_crossing_filter_test.dart`. Expected: compile failure.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` (all of `feature_wheel`), `flutter test test/navigation/screen_switch_test.dart` in `apps/astro_mobile` and, from the repo root, `dart test test/architecture/wheel_single_provider_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-020): hold the crossing filter in the wheel state`.

### Task 4: the filter row

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_date_field.dart`, `wheel_crossing_filters.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart` (export `wheel_crossing_filters.dart` only), `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated `zodiann_localizations*.dart`, `zodiann_dimensions.dart`
- Test: `packages/feature_wheel/test/crossings/wheel_crossing_filters_test.dart`, `test/support/crossings_harness.dart`

**Interfaces:**
- Consumes: Tasks 1 to 3; `l10n.bodyName`, `l10n.signName`; `ZodiannTextField` with `onLeadingIconTap`.
- Produces: `class WheelCrossingFilters extends ConsumerStatefulWidget` (no parameters; needs a bounded width).
- Tokens: `ZodiannSize.crossingFiltersBodyFlex = 13`, `crossingFiltersFlex = 10`, `crossingFiltersDegreeFlex = 7` (`int`).
- Strings (each with an `@` description): from `kit.js` — `crossingsFilterFrom` (From / מתאריך), `crossingsFilterTo` (To / עד תאריך), `crossingsFilterDegree` (Degree / מעלה), `crossingsFilterAllButMoon` (All except the Moon / כולם חוץ מהירח), `crossingsFilterAnySign` (Any sign / כל המזלות); the three of P9 (`days` is an `int` with `"format": "decimalPattern"`). Reuse `tableColumnBody`, `tableColumnSign`, `wheelTimeOpenPicker`, `rangeOutsideSupported` (given the two bound dates of `crossingDateBounds`, formatted with `formatWallDate`). Preserve `app_he.arb`'s line endings.

**Behaviour:**
- Order Body, From, To, Sign, Degree. Body items: "All except the Moon", then `Body.values`. Sign items: "Any sign", then `ZodiacSign.values`. Degree items: `wholeDegree(0)` to `wholeDegree(29)`, `ltr: true`. A menu choice applies at once over the **state's** (valid) filter.
- `CrossingDateField(label, value, errorText, onCommitted(DateTime?))`: a `ZodiannTextField` (`ltr`, `datetime` keyboard, calendar icon) that commits on Enter, on losing focus and from the picker, always calling `onCommitted` with `parseWallDate` of its text; it rewrites its text only when `value` or the locale changes, so bad text stays. Wrapped in a `TapRegion` that unfocuses, as `WheelTimeField`. The picker is `showDatePicker` bounded by `crossingDateBounds`, its initial date clamped into them.
- The row watches `wheelStateProvider.select((s) => s.crossingFilter)` only (playback changes the state every 110 ms).
- The row keeps pending dates (`DateTime? _from, _to`) and two "bad text" flags. `onCommitted(null)` only sets that field's flag; `_from` / `_to` stay, so the field is not rewritten. A parsed date clears the flag and sets the pending value. On a locale change both flags are cleared, because both texts are rewritten, and the commit check runs again in a post-frame callback (a provider cannot be changed from `didChangeDependencies`): a valid pending pair is applied, an invalid one shows its P5 message.
- A field with bad text shows only `crossingsErrorDateFormat`; the reversed and too-long messages are hidden while either text is bad.
- Each pending date is checked against `crossingDateBounds` and `rangeOutsideSupported` shows under each field that is outside; the reversed and too-long messages show only when both dates are inside.
- After a commit, if neither text is bad and `checkCrossingDates(pendingOrState from, to)` is null, it calls `setCrossingFilter` and clears the pending dates; otherwise it shows the P5 message and leaves the state. The fields show the pending value, else the state's.
- Layout (P6, P7): desktop is one row of `Expanded` with the flex tokens; ≤ 1100 is Body, then From | To, then Sign | Degree. Gaps `s3`, fields top-aligned, bottom rule 1 px `line-soft`. The width in P7 is `MediaQuery.sizeOf(context).width`. The row keeps one `GlobalKey` per field (all five), so typed text and focus survive the switch between the two layouts.

- [ ] **Step 1: Write the harness** (like `time_harness.dart`: one `ProviderScope`, clock `testMoment`, zone `FixedOffsetTimeZone(120)`, parameters `locale`, `window`, `width`, `zone`, `brightness`) and the failing tests:
  - `default state: All except the Moon, 09/11/2026, 09/11/2027, Any sign, 0°`
  - `desktop geometry`: window 1440, width 1390 gives box lefts/widths Body 20/338.5, From 370.5/260.4, To 642.9/260.4, Sign 915.4/260.4, Degree 1187.8/182.3 (±1), one row, boxes 40 high (matches `01-zodiac-wheel_desktop_en_dark.png`)
  - `tablet geometry`: window 834, width 380: Body 340 wide; From and To 164 each on one line; Sign and Degree below
  - `phone geometry`: window 390, width 356: padding 16, Body 324, pairs 156
  - `1100 is two columns, 1101 is one row`
  - `choosing body, sign and degree updates the state`; `returning to All except the Moon and Any sign stores null`; `Body offers all except the Moon and all eleven bodies`
  - `a typed valid date applies on Enter and on a tap outside`
  - `too long`: To = From + 3,660 days shows "The range can be at most 3,660 days. Choose … or earlier." under To, keeps the typed text, state unchanged; one day earlier applies
  - `To before From` shows the message under To, state unchanged
  - `From past the old To, then a new To, applies both`
  - `bad text` under its own field, state unchanged; retyping the original clears the error
  - `a date outside the supported range` shows `rangeOutsideSupported` under that field
  - `the picker applies the chosen date` and `opens on a clamped date`
  - `a menu choice while a date is in error keeps the valid dates and the typed text`
  - `From past the supported range and after To` shows `rangeOutsideSupported` under From and nothing under To
  - `bad text typed over a rejected (pending) date stays as typed` and shows the format message only
  - `a language change after bad text leaves no stale error`
  - `bad From, then a valid new To, then a language change: the new To is applied`
  - `bad text in From and its error survive a window change 1440 to 834 and back`
  - `Hebrew`: labels from the right (Body rightmost), `9.11.2026` parses, dates and `0°` are LTR, no `°0`
  - `window 320, text scale 2.0: no overflow with all three errors' longest message, and the Degree menu opens and scrolls`
- [ ] **Step 2: Run** `flutter test test/crossings/wheel_crossing_filters_test.dart`. Expected: compile failure.
- [ ] **Step 3: Add the strings** and run `flutter gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4: Implement** the tokens, the date field and the row; export.
- [ ] **Step 5: Run** `flutter test` in `packages/feature_wheel`, then `packages/shared_ui`. Expected: PASS.
- [ ] **Step 6: Commit** `feat(ZOD-WHL-020): add the degree-crossings filter row`.

### Task 5: review, verification and records

- [ ] **Step 1:** independent review of the whole branch by a fresh reviewer (`superpowers:requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 2: Verify**, recording commands, counts and the code head: `flutter test` in `feature_wheel`, `shared_ui` and `apps/astro_mobile`, one at a time; `flutter analyze --fatal-infos` and `dart format --output=none --set-exit-if-changed .` for all three; `dart test test/architecture` from the root; the l10n staleness check (`"$HOME/fvm/versions/3.50.0/bin/dart" run melos run l10n:check`).
- [ ] **Step 3: Records:** task file status `Done (host)`, criteria ticked as host-verified only (no device: nothing mounts the row before ZOD-WHL-025); `TASKS.md`; `PROGRESS.md` (Current Task, decisions O1 to O4 and P2 to P8, verification, Git State, next task); a Note in the task file with the P1 reading of the 3,660-day cap.
- [ ] **Step 4: Hand-off notes:**
  - ZOD-WHL-021: watch `wheelStateProvider.select((s) => s.crossingFilter)` (always valid), build with `crossingQueryFor(filter, ref.read(wheelTimeZoneProvider))`, run it in an isolate; a zone change after the filter was set can still make the core reject, so handle `CrossingQueryRejected`; so can From = To on a day the zone skipped entirely (Samoa, 30 December 2011). Both cases are rejected as `endBeforeStart` although the user's dates are not reversed, so do not word the message from that reason alone (`checkCrossingDates` tells an unsupported date apart).
  - ZOD-WHL-025: place `WheelCrossingFilters` directly under the crossings panel head with `bodyPadding: EdgeInsets.zero`, give it a bounded width; device check of the menus, the keyboard, the date picker and both languages.
  - ZOD-WHL-021 also: print the Degree column with `wholeDegree`.
  - ZOD-L10-010: `parseWallDate` goes with `wheel_time_format.dart`.
  - ZOD-UI-005: the select field it left out (O3) now exists as `ZodiannSelectField`.
- [ ] **Step 5:** commit, push and open the PR (workflow Section 8).

## Execution

Sequential, native: each task consumes the one before it, so no subagent-driven work is justified.

## Risks

- `MenuAnchor` is Material's: its focus, scrolling and semantics behaviour may differ from the assumptions in Task 1. If a listed behaviour cannot be had from it, stop and report before replacing it (O1).
- The sheet comparison for the closed select may need its own measurement; do not widen a tolerance to pass.
- Not verified on a device.

## Plan review

### Round 1: needs user decision (2 Critical, 6 Important, 5 Minor, 2 decisions)

| ID | Finding | Outcome |
|---|---|---|
| C1 | `wheel_screen_test.dart` breaks once `build` reads the zone | Applied (Task 3) |
| C2 | An unsupported date could be reported as "To is before From" | Applied (Task 2 order, Task 4) |
| I1 | P4 contradicted the 1850 default case | Applied (P4) |
| I2 | `crossingQueryFor` threw where ZOD-WHL-021 expects a rejection | Applied, worded differently: a date just past an end is trimmed, not rejected, because the clamps accept it |
| I3 | Pending and bad-text state under-specified | Applied (Task 4) |
| I4 | Typed text lost across the 1100 breakpoint | Applied (Task 4) |
| I5 | No 44 px hit target on the select | Applied (Task 1) |
| I6 | `astro_mobile` not verified; bare `melos` | Applied (Task 5) |
| M1 | Sheet extractor needs a trailing icon | Applied (Task 1) |
| M2 | A skipped whole day gives an empty range | Applied (ZOD-WHL-021 hand-off) |
| M3 | Rebuild scope and width source unstated | Applied (Task 4) |
| M4 | A state test could miss a dropped field | Applied (Task 3) |
| M5 | Approval wording in the plan | Applied |
| D1 | Do both days count toward 3,660? | Owner: yes (O3) |
| D2 | New copy and its Hebrew register | Owner: approved, matching the existing errors (O4) |

### Round 2: approve after corrections (0 Critical, 2 Important, 4 Minor)

| ID | Finding | Outcome |
|---|---|---|
| I1 | A language change could leave a date shown but not applied | Applied (Task 4) |
| I2 | Task 3 did not name the tests that now read the zone | Applied (Task 3) |
| M1 | An empty clamped range is rejected as `endBeforeStart` | Applied (Task 2, hand-off) |
| M2 | Message precedence on one field unstated | Applied (Task 4) |
| M3 | A menu choice could throw after a zone change | Applied (Task 3) |
| M4 | Wording did not match the code | Applied |

Open items: none. The round 2 corrections were not re-reviewed (two-round limit).
