# ZOD-SQR-013 Cell Details (Date Block) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (sequential, in this session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** In the date modes, the cell details show the selected cell's full weekday date (with the time in date-and-time mode) and its distance from the anchor.

**Architecture:** New strings and a `longDate` extension in `shared_ui` (beside the entity names). A pure function in `feature_square` turns mode, anchor, cell and zone into the two lines, using `gann_core`'s cell mapping. A new public part, `SquareCellDate`, sits between `SquareCellHead` and `SquareCellRows`. No new state, provider or dependency.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `flutter_riverpod`, `gann_core`, `shared_ui` (`intl` 0.20.3, ARB localization).

**Spec:** `assets/zodiann-specification.md` SQ-18; L-10, L-13. Task: `docs/development/gann-square/ZOD-SQR-013-build-cell-details-date-mode-fields.md`. Design: `design-reference/zodiann/MASTER.md` §8.3; `_source/kit.js` `cellDetails`, `fmtLong`; `_source/square.html` `.det-date`; `screens/02-square-of-nine_dates_desktop_{en,he}_dark.png`, `..._datetime_desktop_he_dark.png`.

## Global Constraints

- Branch `task/ZOD-SQR-013-cell-details-date-block`; never commit to `main`.
- Cell dates and moments come only from `cellDate`, `cellMoment` and `localWallClock`; distances only from `daysAfterAnchor` and `hoursAfterAnchor`; the step is `squareStepHours`. No `n - 1` or hour arithmetic in `feature_square`.
- Time is `formatCellTime` (24-hour `HH:MM`, L-13), never an `intl` time format.
- Every translatable string and date pattern is an ARB key in `app_en.arb` (with `@` description) and `app_he.arb`. Countable phrases are ICU plurals (L-10). Western digits.
- `feature_square` keeps exactly one screen-state provider (ARCH-3) and gains no pubspec dependency.
- Spacing, colour and text styles come from tokens; a dimension with no token is a named `const` with its kit source.
- SDK: `"$HOME/fvm/versions/3.50.0/bin/{flutter,dart}"` by path (the FVM launcher can swallow exit codes). Run one package's tests at a time.

## Scope

- **In:** the date block, its strings, its place in `SquareCellDetails`.
- **Out:** placing the panel on a screen and the tablet and phone layouts (ZOD-SQR-020); the English date-order setting (ZOD-L10-010); the app-wide month/weekday audit (ZOD-L10-011).
- **Already done:** the task's Hebrew adjective compass phrases are `squareCompassTowards` (ZOD-SQR-012), tested by "is Hebrew in Hebrew" in `square_cell_details_test.dart`. No new keys for it, as the task's Notes say.

## Decisions

- **D1. Explicit patterns in ARB.** `intl`'s default `en` long date is month-first ("Monday, August 31, 2026"), so the pattern is a key: `EEEE, d MMMM y` (en), `EEEE, d בMMMM y` (he). Month and weekday names still come from `intl`. ZOD-L10-010 decides whether English month-first order applies to this long form.
- **D2. Date symbols need no new initialization.** The app and the test harness mount `GlobalMaterialLocalizations.delegates` (material_ui), whose load calls `loadDateIntlDataIfNotLoaded`. Task 1 formats both languages through those delegates, so a change there fails a test.
- **D3. Time joins the date through a key**, `{date}, {time}`, as the screenshots show ("יום שני, 9 בנובמבר 2026, 12:00").
- **D4. Plurals:** `=1`, Hebrew `=2`, and `other` for days and hours (the singular and dual forms are not in the kit). The centre cell reads "0 days after the anchor", as the kit does.
- **D5. The block decides for itself.** `SquareCellDate` renders nothing in numbers mode, so ZOD-SQR-020 can place it without repeating the rule.
- **D6. Dates mode ignores the zone** (the anchor's own calendar date, ZOD-GAN-003); date-and-time mode shows the instant in `squareTimeZoneProvider`'s zone, as the cell labels do.

## Review Focus

1. Numbers mode shows no block, and switching back brings it on the same cell (Task 2).
2. Across a clock change the shown time jumps by 5 hours between neighbouring cells while the distance grows by exactly 4 (Task 2).
3. An anchor in year 9999 gives a five-digit year, not a crash (Task 2).
4. Hebrew: the time sits at the line's visual end (Task 2).
5. A narrow panel at 2× text size: the date wraps, nothing overflows (Task 2, existing test).

## Files

| File | Responsibility |
| --- | --- |
| Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated files | Four strings |
| Create `packages/shared_ui/lib/src/l10n/long_date.dart` | `longDate` extension |
| Modify `packages/shared_ui/lib/shared_ui.dart` | Export it |
| Create `packages/shared_ui/test/l10n/square_cell_date_copy_test.dart` | Strings and date format |
| Modify `packages/feature_square/lib/src/details/square_cell_details_text.dart` | `squareCellDateLines` |
| Modify `.../details/square_cell_details_parts.dart` | `SquareCellDate` |
| Modify `.../details/square_cell_details.dart` | Read mode, anchor, zone; place the block |
| Create `packages/feature_square/test/details/square_cell_date_lines_test.dart`; modify `square_cell_details_test.dart` | Tests |

---

### Task 1: Strings and the long date (`shared_ui`)

**Interfaces (produces):**

```dart
// generated getters and methods on ZodiannLocalizations
String get longDatePattern;
String squareDetailsDateTime(String date, String time);
String squareDaysAfter(int count);
String squareHoursAfter(int count);

extension ZodiannDates on ZodiannLocalizations {
  /// The full date of [wall], a UTC-flagged carrier of calendar fields.
  String longDate(DateTime wall);
}
```

- [ ] **Step 1: Write the failing tests** in `square_cell_date_copy_test.dart` (follow the file layout of `square_cell_details_copy_test.dart`):

```dart
Future<ZodiannLocalizations> load(WidgetTester tester, String language) async {
  late ZodiannLocalizations l;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: const [
        ZodiannLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ZodiannLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          l = ZodiannLocalizations.of(context);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return l;
}

testWidgets('the long date in both languages', (tester) async {
  final day = DateTime.utc(2026, 8, 31);
  expect((await load(tester, 'en')).longDate(day), 'Monday, 31 August 2026');
  expect((await load(tester, 'he')).longDate(day), 'יום שני, 31 באוגוסט 2026');
});

testWidgets('the English distance phrases', (tester) async {
  final l = await load(tester, 'en');
  expect([for (final n in [0, 1, 2, 138, 3720]) l.squareDaysAfter(n)], [
    '0 days after the anchor',
    '1 day after the anchor',
    '2 days after the anchor',
    '138 days after the anchor',
    '3,720 days after the anchor',
  ]);
  expect([for (final n in [0, 1, 4, 14880]) l.squareHoursAfter(n)], [
    '0 hours after the anchor',
    '1 hour after the anchor',
    '4 hours after the anchor',
    '14,880 hours after the anchor',
  ]);
  expect(l.squareDetailsDateTime('D', '12:00'), 'D, 12:00');
});

testWidgets('the Hebrew distance phrases', (tester) async {
  final l = await load(tester, 'he');
  expect([for (final n in [0, 1, 2, 138, 3720]) l.squareDaysAfter(n)], [
    '0 ימים אחרי העוגן',
    'יום אחד אחרי העוגן',
    'יומיים אחרי העוגן',
    '138 ימים אחרי העוגן',
    '3,720 ימים אחרי העוגן',
  ]);
  expect([for (final n in [1, 2, 204]) l.squareHoursAfter(n)], [
    'שעה אחת אחרי העוגן',
    'שעתיים אחרי העוגן',
    '204 שעות אחרי העוגן',
  ]);
});
```

- [ ] **Step 2: Run, expect failure** (undefined members)

`cd packages/shared_ui && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/l10n/square_cell_date_copy_test.dart`

- [ ] **Step 3: Add the keys.** `app_en.arb`:

```json
"longDatePattern": "EEEE, d MMMM y",
"@longDatePattern": {
  "description": "intl date pattern of a full date with the weekday, 'Monday, 31 August 2026' (kit.js fmtLong; ZOD-SQR-013, SQ-18). A pattern, not shown text."
},
"squareDetailsDateTime": "{date}, {time}",
"@squareDetailsDateTime": {
  "description": "A full date followed by the 24-hour time, in date-and-time mode (kit.js fmtLong; ZOD-SQR-013).",
  "placeholders": {"date": {"type": "String"}, "time": {"type": "String"}}
},
"squareDaysAfter": "{count, plural, =1{1 day after the anchor} other{{count} days after the anchor}}",
"@squareDaysAfter": {
  "description": "Cell details, dates mode: the distance from the anchor (kit.js daysAfter; ZOD-SQR-013, SQ-18). The singular is not in the kit.",
  "placeholders": {"count": {"type": "int", "format": "decimalPattern", "example": "138"}}
},
"squareHoursAfter": "{count, plural, =1{1 hour after the anchor} other{{count} hours after the anchor}}",
"@squareHoursAfter": {
  "description": "Cell details, date-and-time mode: the distance from the anchor (kit.js hoursAfter; ZOD-SQR-013, SQ-18). The singular is not in the kit.",
  "placeholders": {"count": {"type": "int", "format": "decimalPattern", "example": "204"}}
}
```

`app_he.arb`:

```json
"longDatePattern": "EEEE, d בMMMM y",
"squareDetailsDateTime": "{date}, {time}",
"squareDaysAfter": "{count, plural, =1{יום אחד אחרי העוגן} =2{יומיים אחרי העוגן} other{{count} ימים אחרי העוגן}}",
"squareHoursAfter": "{count, plural, =1{שעה אחת אחרי העוגן} =2{שעתיים אחרי העוגן} other{{count} שעות אחרי העוגן}}"
```

Regenerate: `cd packages/shared_ui && "$HOME/fvm/versions/3.50.0/bin/flutter" gen-l10n`

- [ ] **Step 4: Add `long_date.dart`** and export it from `shared_ui.dart`:

```dart
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/zodiann_localizations.dart';

/// Full dates in the interface language (L-13). The pattern is a translation
/// key; month and weekday names come from `intl`, whose date symbols the
/// Material localization delegates load.
///
/// INTERIM: ZOD-L10-010 centralises date formatting and the English date-order
/// setting.
extension ZodiannDates on ZodiannLocalizations {
  /// The full date of [wall], a UTC-flagged carrier of calendar fields:
  /// "Monday, 31 August 2026".
  String longDate(DateTime wall) =>
      DateFormat(longDatePattern, localeName).format(wall);
}
```

- [ ] **Step 5: Run the new test, expect pass; then the whole `shared_ui` suite** (`flutter test`), which includes the copy and sentence-case checks.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-013): add the date block's strings and the long date`

---

### Task 2: The date block (`feature_square`)

**Interfaces (consumes):** Task 1; `cellDate`, `cellMoment`, `localWallClock`, `formatCellTime`, `daysAfterAnchor`, `hoursAfterAnchor` (`gann_core`); `squareStepHours`, `squareTimeZoneProvider`.

**Interfaces (produces):**

```dart
/// The date block's two lines, or null in numbers mode.
({String date, String distance})? squareCellDateLines(
  ZodiannLocalizations l, {
  required SquareMode mode,
  required OffsetDateTime anchor,
  required int n,
  required LocalTimeZone zone,
});

class SquareCellDate extends StatelessWidget {
  const SquareCellDate({
    super.key,
    required SquareCellFacts facts,
    required SquareMode mode,
    required OffsetDateTime anchor,
    required LocalTimeZone zone,
  });
}
```

- [ ] **Step 1: Write the failing lines tests** in a new `test/details/square_cell_date_lines_test.dart`. The existing text test uses `lookupZodiannLocalizations`, which loads no date symbols (and `intl` is not a `feature_square` dependency), so every case here is a `testWidgets` that starts with `final l = await english(tester);`:

```dart
Future<ZodiannLocalizations> english(WidgetTester tester) async {
  await pumpSquare(tester, const SizedBox.shrink(key: Key('probe')));
  await tester.pumpAndSettle();
  return ZodiannLocalizations.of(tester.element(find.byKey(const Key('probe'))));
}
```

The snippet below shortens `testWidgets('…', (tester) async {` to `test(` and omits the `english` call; the file writes both out.

```dart
// zone: FixedOffsetTimeZone(120)
test('dates mode: the reference cell', () {
  final lines = squareCellDateLines(l,
      mode: SquareMode.dates,
      anchor: anchorAtLocalMidnight(2026, 4, 15, zone),
      n: 139,
      zone: zone)!;
  expect(lines.date, 'Monday, 31 August 2026');
  expect(lines.distance, '138 days after the anchor');
});

test('date and time mode adds the time', () {
  final lines = squareCellDateLines(l,
      mode: SquareMode.datetime,
      anchor: anchorAtLocalMidnight(2026, 11, 1, zone),
      n: 52,
      zone: zone)!;
  expect(lines.date, 'Monday, 9 November 2026, 12:00');
  expect(lines.distance, '204 hours after the anchor');
});

test('numbers mode has no lines', () { /* isNull */ });

test('dates mode does not move with the zone', () {
  // Same anchor, zone: FixedOffsetTimeZone(-720): same date as above.
});

test('across a clock change the time jumps, the distance does not', () {
  const dst = DstTestZone();
  final anchor = anchorAtInstant(DateTime.utc(2026, 3, 26, 18), dst);
  // n = 1: 'Thursday, 26 March 2026, 20:00', '0 hours after the anchor'
  // n = 2: 'Friday, 27 March 2026, 01:00', '4 hours after the anchor'
});

test('every distance is the engine\'s', () {
  for (var n = 1; n <= 3721; n++) {
    // dates: l.squareDaysAfter(daysAfterAnchor(n))
    // datetime: l.squareHoursAfter(hoursAfterAnchor(n, stepHours: squareStepHours))
  }
});

test('a year past 9999 formats', () {
  // anchor 9999-12-31 at local midnight, n = 3721.
  // dates: date == 'Monday, 8 March 10010'.
  // datetime (3720 × 4 h = 620 days):
  //   date == 'Tuesday, 11 September 10001, 00:00'.
});
```

The commented cases are written out in full in the test file, with these exact inputs and expected strings.

- [ ] **Step 2: Write the failing widget tests** (add to `square_cell_details_test.dart`, with `import 'dart:math' as math;`; `_pump` anchors on 15 Apr 2026 in dates mode):

```dart
testWidgets('shows the date block in dates mode', (tester) async {
  final (controller, _) = await _pump(tester);
  await _select(tester, controller, 139);
  expect(find.text('Monday, 31 August 2026'), findsOneWidget);
  expect(find.text('138 days after the anchor'), findsOneWidget);
  final date = tester.getTopLeft(find.byType(SquareCellDate)).dy;
  expect(date, greaterThan(tester.getTopLeft(find.byType(SquareCellHead)).dy));
  expect(date, lessThan(tester.getTopLeft(find.byType(SquareCellRows)).dy));
});

testWidgets('has no date block in numbers mode, and brings it back', (tester) async {
  // select 139; setMode(numbers); pump: no 'Monday…', no 'after the anchor'
  // (find.textContaining), SquareCellDate has height 0; setMode(dates):
  // both lines return.
});

testWidgets('follows the mode and the anchor', (tester) async {
  // setMode(datetime); anchor = anchorAtLocalMidnight(2026, 11, 1, _zone);
  // setSize(13); select 52: 'Monday, 9 November 2026, 12:00' and
  // '204 hours after the anchor'. Then setAnchor one day later: the date
  // reads 'Tuesday, 10 November 2026, 12:00'.
});

testWidgets('the date block is Hebrew, with the time at the end', (tester) async {
  // locale he, datetime, anchor 1 Nov, size 13, select 52.
  const date = 'יום שני, 9 בנובמבר 2026, 12:00';
  expect(find.text(date), findsOneWidget);
  expect(find.text('204 שעות אחרי העוגן'), findsOneWidget);
  _expectOneLine(tester, date);
  // The time is left of everything else, not merely of the first letter.
  final time = _glyphs(tester, date, date.length - 5);
  final rest = _glyphs(tester, date, 0, date.length - 7);
  expect(
    time.map((r) => r.right).reduce(math.max),
    lessThanOrEqualTo(rest.map((r) => r.left).reduce(math.min) + 0.5),
  );
});

testWidgets('shows the time in the screen\'s zone', (tester) async {
  // _pump with a new optional `zone` parameter = FixedOffsetTimeZone(330)
  // (the override only; the anchor is still built in `_zone`). datetime,
  // anchor anchorAtLocalMidnight(2026, 11, 1, _zone), size 13, select 52:
  // 'Monday, 9 November 2026, 15:30'.
});
```

Also in the existing tests:
- 'shows the numbers reference': add `expect(find.textContaining('after the anchor'), findsNothing);`.
- 'fits a narrow panel at double text size': add to the `values` of `expectFits` for cell 10 `'Friday, 24 April 2026'` and `'9 days after the anchor'`; for cell 3721 `'Saturday, 21 June 2036'` and `'3,720 days after the anchor'`.

- [ ] **Step 3: Run, expect failure** (undefined `squareCellDateLines`, `SquareCellDate`)

`cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/details`

- [ ] **Step 4: Implement the lines** in `square_cell_details_text.dart`:

```dart
({String date, String distance})? squareCellDateLines(
  ZodiannLocalizations l, {
  required SquareMode mode,
  required OffsetDateTime anchor,
  required int n,
  required LocalTimeZone zone,
}) {
  switch (mode) {
    case SquareMode.numbers:
      return null;
    case SquareMode.dates:
      return (
        date: l.longDate(cellDate(anchor, n)),
        distance: l.squareDaysAfter(daysAfterAnchor(n)),
      );
    case SquareMode.datetime:
      final wall = localWallClock(
        cellMoment(anchor, n, stepHours: squareStepHours),
        zone,
      );
      return (
        date: l.squareDetailsDateTime(l.longDate(wall), formatCellTime(wall)),
        distance: l.squareHoursAfter(
          hoursAfterAnchor(n, stepHours: squareStepHours),
        ),
      );
  }
}
```

(imports `../state/square_derived.dart` for `squareStepHours`.) In `square_cell_details_parts.dart`, change the library comment's "The three parts" to "The four parts".

- [ ] **Step 5: Implement the block** in `square_cell_details_parts.dart`:

```dart
/// Between the date and the distance (`.det-date-main` bottom margin).
const double _dateGap = 2;

/// The selected cell's full date and its distance from the anchor, on a raised
/// band above a rule (SQ-18). Takes no room in numbers mode.
class SquareCellDate extends StatelessWidget {
  // constructor and fields as in Interfaces

  @override
  Widget build(BuildContext context) {
    final lines = squareCellDateLines(
      ZodiannLocalizations.of(context),
      mode: mode,
      anchor: anchor,
      n: facts.n,
      zone: zone,
    );
    if (lines == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: s.bgRaised,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ZodiannLayout.of(context).panelPadding,
              vertical: ZodiannSpace.s4,
            ),
            child: MergeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    lines.date,
                    style: styles.body.copyWith(
                      fontWeight: FontWeight.w500,
                      color: s.text,
                    ),
                  ),
                  const SizedBox(height: _dateGap),
                  Text(
                    lines.distance,
                    style: styles.label.copyWith(
                      fontWeight: FontWeight.w400,
                      color: s.text2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _rule(s),
      ],
    );
  }
}
```

- [ ] **Step 6: Place it** in `square_cell_details.dart`, and make the class comment read "head, date, rows and the highlight in a sentence (ZOD-SQR-012, SQ-17; ZOD-SQR-013, SQ-18)":

```dart
final (cell, mode, anchor) = ref.watch(
  squareStateProvider.select((s) => (s.selectedCell, s.mode, s.anchor)),
);
final zone = ref.watch(squareTimeZoneProvider);
// ...
SquareCellHead(facts: facts),
SquareCellDate(facts: facts, mode: mode, anchor: anchor, zone: zone),
SquareCellRows(facts: facts),
```

(import `../state/square_clock.dart`.)

- [ ] **Step 7: Run `test/details`, then the whole `feature_square` suite, expect all pass.**
- [ ] **Step 8: Render check.** With a temporary test under `packages/feature_square/test/` that calls `loadCellFonts` (so the glyphs are real) and writes goldens with `--update-goldens`, render the panel for the three screenshot cases (en dates 139, he dates 139, he datetime 52) and compare the block with the screenshots. Delete the temporary test and images; commit neither.
- [ ] **Step 9: Commit** `feat(ZOD-SQR-013): show the date and distance in the cell details`

---

### Task 3: Review, verification and records

- [ ] **Step 1:** Independent review of the whole branch by a fresh reviewer (`superpowers:requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** Verify, from the repository root: `"$HOME/fvm/versions/3.50.0/bin/dart" run melos run lint` (never a bare `melos`); `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture`; then tests one package at a time for `shared_ui`, `feature_square`, `astro_mobile`. Record exit codes and counts.
- [ ] **Step 3:** Records: tick the task's criteria and set its status; `docs/development/TASKS.md`; `docs/PROGRESS.md`; a Notes line in `ZOD-L10-010` (route `longDate` through the central utility and decide whether English month-first order applies to the long form); in `ZOD-L10-008` (`squareDaysAfter` and `squareHoursAfter` already use plurals); and in `ZOD-SQR-020` (also arrange `SquareCellDate(facts:, mode:, anchor:, zone:)` between head and rows in the tablet strip and phone layouts, with the state's mode and anchor and `squareTimeZoneProvider`'s zone; it renders nothing in numbers mode; the kit's phone padding is `s3` / `s4`, while the part uses `s4` vertically).
- [ ] **Step 4:** Commit, push, open the PR, record its link.

## Acceptance criteria to tests

| Criterion | Test |
| --- | --- |
| Date block only in dates and date-and-time modes | 'has no date block in numbers mode, and brings it back'; 'shows the numbers reference' |
| Distance matches ZOD-GAN-003 exactly | 'every distance is the engine\'s'; the clock-change test |

## Risks

- No device check is possible: nothing mounts the panel until ZOD-SQR-020.
- A change of the device's time zone while the app is open shows in date-and-time mode only at the panel's next rebuild, as with the cell labels today.

## Plan review

**Round 1: approve after corrections.** All findings applied.

| ID | Severity | Finding | Done |
| --- | --- | --- | --- |
| C1 | Critical | The year-past-9999 test expected 10010 in both modes; date-and-time gives 10001 | Applied |
| C2 | Critical | Verification used a bare `melos` | Applied |
| I1 | Important | The lines tests could not format dates with plain `test()` | Applied differently: a new test file with `testWidgets`, so the existing text test is untouched |
| I2 | Important | No real double-text-size check for the block | Applied |
| I3 | Important | The Hebrew "time at the end" assertion was too weak | Applied |
| I4 | Important | No hand-off to ZOD-SQR-020 | Applied |
| M1 to M4 | Minor | Zone wiring test; copy wording; "three parts" comment; how to run the render check | Applied |

**Round 2 (focused): approve.** No Critical or Important finding. M1 (punctuation in Task 3), M2 (`dart:math` import) and M3 (class comment wording) applied.

**Open items:** none.
