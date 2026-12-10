// ZOD-WHL-020: the degree-crossings filter row.
import 'package:astro_core/astro_core.dart' show Body, ZodiacSign;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossings_harness.dart';

DateTime _day(int y, [int m = 1, int d = 1]) => DateTime.utc(y, m, d);

const _tooLong =
    'The range can be at most 3,660 days. Choose 15/11/2036 or earlier.';
const _format = 'Enter a date like 09/11/2026.';
const _unsupported =
    'This date is outside the supported range (01/01/1900 to 01/01/2101). '
    'Choose a date within it.';

final _body = find.byType(ZodiannSelectField<Body?>);
final _sign = find.byType(ZodiannSelectField<ZodiacSign?>);
final _degree = find.byType(ZodiannSelectField<int>);

/// The calendar icon of the From field.
final _fromCalendar = find
    .descendant(
      of: find.byType(ZodiannTextField).first,
      matching: find.byType(ZodiannIcon),
    )
    .first;

/// The five drawn boxes in field order: Body, From, To, Sign, Degree.
List<Rect> _boxes(WidgetTester tester) {
  Rect select(Finder field) => tester.getRect(
    find.descendant(of: field, matching: find.byKey(ZodiannSelectField.boxKey)),
  );
  Rect date(int i) => tester.getRect(
    find.byKey(const ValueKey<String>('zodiann-text-field-box')).at(i),
  );
  return [select(_body), date(0), date(1), select(_sign), select(_degree)];
}

Future<void> _choose(WidgetTester tester, Finder field, String label) async {
  await tester.tap(field);
  await tester.pumpAndSettle();
  final item = find.widgetWithText(MenuItemButton, label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void _widths(WidgetTester tester, List<double> lefts, List<double> widths) {
  final boxes = _boxes(tester);
  for (var i = 0; i < 5; i++) {
    expect(boxes[i].left, closeTo(lefts[i], 1), reason: 'left $i');
    expect(boxes[i].width, closeTo(widths[i], 1), reason: 'width $i');
    expect(boxes[i].height, 40, reason: 'height $i');
  }
}

void main() {
  testWidgets('default state: all except the Moon, today to next year, any '
      'sign, 0°', (tester) async {
    await pumpFilters(tester);
    expect(find.text('All except the Moon'), findsOneWidget);
    expect(dateText(tester, 0), '09/11/2026');
    expect(dateText(tester, 1), '09/11/2027');
    expect(find.text('Any sign'), findsOneWidget);
    expect(find.text('0°'), findsOneWidget);
    for (final label in ['Body', 'From', 'To', 'Sign', 'Degree']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(
      shownFilter(tester),
      CrossingFilter(from: _day(2026, 11, 9), to: _day(2027, 11, 9)),
    );
  });

  testWidgets('desktop geometry: one row, 1.3 1 1 1 .7', (tester) async {
    await pumpFilters(tester, width: 1390);
    _widths(
      tester,
      [20, 370.5, 642.9, 915.4, 1187.8],
      [338.5, 260.4, 260.4, 260.4, 182.3],
    );
    expect(_boxes(tester).map((r) => r.top.round()).toSet(), hasLength(1));
  });

  testWidgets('tablet geometry: Body across, then two columns', (tester) async {
    await pumpFilters(tester, window: const Size(834, 900), width: 380);
    _widths(tester, [20, 20, 196, 20, 196], [340, 164, 164, 164, 164]);
    final b = _boxes(tester);
    expect(b[1].top, greaterThan(b[0].bottom));
    expect(b[2].top, b[1].top);
    expect(b[3].top, greaterThan(b[1].bottom));
    expect(b[4].top, b[3].top);
  });

  testWidgets('phone geometry: 16 px at the sides', (tester) async {
    await pumpFilters(tester, window: const Size(390, 900), width: 356);
    _widths(tester, [16, 16, 184, 16, 184], [324, 156, 156, 156, 156]);
  });

  testWidgets('a phone with large text stacks the fields: no date is cut', (
    tester,
  ) async {
    // 320 dp wide at the largest text scale (found on a phone, where the dates
    // read "10.1" and no more): two fields across leave about 125 dp each.
    await pumpFilters(
      tester,
      window: const Size(320, 900),
      width: 288,
      textScale: 2,
    );
    final b = _boxes(tester);
    for (var i = 1; i < b.length; i++) {
      expect(b[i].top, greaterThanOrEqualTo(b[i - 1].bottom), reason: '$i');
      expect(b[i].left, b[0].left, reason: '$i');
      expect(b[i].width, b[0].width, reason: '$i');
    }
  });

  testWidgets('a phone at the usual large text keeps two columns', (
    tester,
  ) async {
    await pumpFilters(
      tester,
      window: const Size(390, 900),
      width: 356,
      textScale: 1.1,
    );
    final b = _boxes(tester);
    expect(b[2].top, b[1].top);
    expect(b[4].top, b[3].top);
  });

  testWidgets('1100 is two columns, 1101 is one row', (tester) async {
    await pumpFilters(tester, window: const Size(1100, 900));
    expect(_boxes(tester).map((r) => r.top.round()).toSet(), hasLength(3));
    await pumpFilters(tester, window: const Size(1101, 900));
    expect(_boxes(tester).map((r) => r.top.round()).toSet(), hasLength(1));
  });

  testWidgets('choosing body, sign and degree updates the state, and the '
      'defaults store null again', (tester) async {
    await pumpFilters(tester);
    await _choose(tester, _body, 'Moon');
    await _choose(tester, _sign, 'Leo');
    await _choose(tester, _degree, '29°');
    var filter = shownFilter(tester);
    expect(filter.body, Body.moon);
    expect(filter.sign, ZodiacSign.leo);
    expect(filter.degree, 29);
    await _choose(tester, _body, 'All except the Moon');
    await _choose(tester, _sign, 'Any sign');
    filter = shownFilter(tester);
    expect(filter.body, isNull);
    expect(filter.sign, isNull);
    expect(filter.degree, 29);
  });

  testWidgets('the menus offer every body, sign and degree', (tester) async {
    await pumpFilters(tester);
    List<Object?> values<T>(Finder field) => [
      for (final o in tester.widget<ZodiannSelectField<T>>(field).options)
        o.value,
    ];
    expect(values<Body?>(_body), [null, ...Body.values]);
    expect(values<ZodiacSign?>(_sign), [null, ...ZodiacSign.values]);
    expect(values<int>(_degree), List.generate(30, (i) => i));
  });

  testWidgets('a typed date applies on Enter and on a tap outside', (
    tester,
  ) async {
    await pumpFilters(tester);
    await submitDate(tester, 0, '1/12/2026');
    expect(shownFilter(tester).from, _day(2026, 12));
    expect(dateText(tester, 0), '01/12/2026');

    await tester.tap(dateInput(1));
    await tester.pump();
    await tester.enterText(dateInput(1), '05/01/2027');
    expect(shownFilter(tester).to, _day(2027, 11, 9));
    await tester.tapAt(const Offset(700, 600));
    await tester.pump();
    expect(shownFilter(tester).to, _day(2027, 1, 5));
  });

  testWidgets('a range over the limit is refused under To, and one day less '
      'applies', (tester) async {
    await pumpFilters(tester);
    final before = shownFilter(tester);
    await submitDate(tester, 1, '16/11/2036');
    expect(dateError(tester, 1), _tooLong);
    expect(find.text(_tooLong), findsOneWidget);
    expect(dateError(tester, 0), isNull);
    expect(dateText(tester, 1), '16/11/2036');
    expect(shownFilter(tester), before);
    await submitDate(tester, 1, '15/11/2036');
    expect(dateError(tester, 1), isNull);
    expect(shownFilter(tester).to, _day(2036, 11, 15));
  });

  testWidgets('To before From is refused under To', (tester) async {
    await pumpFilters(tester);
    final before = shownFilter(tester);
    await submitDate(tester, 1, '08/11/2026');
    expect(
      dateError(tester, 1),
      'To is before From. Choose 09/11/2026 or later.',
    );
    expect(shownFilter(tester), before);
  });

  testWidgets('From past the old To, then a new To, applies both', (
    tester,
  ) async {
    await pumpFilters(tester);
    await submitDate(tester, 0, '01/01/2030');
    expect(dateError(tester, 0), isNull);
    expect(dateError(tester, 1), startsWith('To is before From.'));
    expect(shownFilter(tester).from, _day(2026, 11, 9));
    await submitDate(tester, 1, '01/01/2031');
    expect(shownFilter(tester).from, _day(2030));
    expect(shownFilter(tester).to, _day(2031));
    expect(dateError(tester, 1), isNull);
    expect(dateText(tester, 0), '01/01/2030');
  });

  testWidgets('bad text is refused under its own field, and retyping the date '
      'clears it', (tester) async {
    await pumpFilters(tester);
    final before = shownFilter(tester);
    await submitDate(tester, 0, '31/02/2027');
    expect(dateError(tester, 0), _format);
    expect(dateError(tester, 1), isNull);
    expect(dateText(tester, 0), '31/02/2027');
    expect(shownFilter(tester), before);
    await submitDate(tester, 0, '09/11/2026');
    expect(dateError(tester, 0), isNull);
  });

  testWidgets('an unsupported date is refused under its field, also when it '
      'is after To', (tester) async {
    await pumpFilters(tester);
    final before = shownFilter(tester);
    await submitDate(tester, 0, '01/01/2200');
    expect(dateError(tester, 0), _unsupported);
    expect(dateError(tester, 1), isNull);
    expect(shownFilter(tester), before);
  });

  testWidgets('bad text typed over a refused date stays as typed and shows the '
      'format message only', (tester) async {
    await pumpFilters(tester);
    await submitDate(tester, 1, '16/11/2036');
    await submitDate(tester, 1, 'soon');
    expect(dateText(tester, 1), 'soon');
    expect(dateError(tester, 1), _format);
  });

  testWidgets('a menu choice while a date is refused keeps the valid dates and '
      'the typed text', (tester) async {
    await pumpFilters(tester);
    await submitDate(tester, 1, '16/11/2036');
    await _choose(tester, _body, 'Mars');
    expect(shownFilter(tester).body, Body.mars);
    expect(shownFilter(tester).to, _day(2027, 11, 9));
    expect(dateText(tester, 1), '16/11/2036');
    expect(dateError(tester, 1), _tooLong);
  });

  testWidgets('the picker applies the chosen date', (tester) async {
    await pumpFilters(tester);
    await tester.tap(_fromCalendar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(shownFilter(tester).from, _day(2026, 11, 20));
    expect(dateText(tester, 0), '20/11/2026');
  });

  testWidgets('the picker opens on a date inside the supported dates', (
    tester,
  ) async {
    await pumpFilters(tester);
    await submitDate(tester, 0, '01/01/2200');
    await tester.tap(_fromCalendar);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.initialDate, DateTime(2101));
    expect(picker.firstDate, DateTime(1900));
    expect(picker.lastDate, DateTime(2101));
  });

  testWidgets('a language change after bad text leaves no stale error', (
    tester,
  ) async {
    final language = await pumpFilters(tester);
    await submitDate(tester, 0, 'soon');
    language.value = const Locale('he');
    await tester.pumpAndSettle();
    expect(dateError(tester, 0), isNull);
    expect(dateText(tester, 0), '9.11.2026');
  });

  testWidgets('bad From, then a new To, then a language change: the new To is '
      'applied', (tester) async {
    final language = await pumpFilters(tester);
    await submitDate(tester, 0, 'soon');
    await submitDate(tester, 1, '09/12/2027');
    expect(shownFilter(tester).to, _day(2027, 11, 9));
    language.value = const Locale('he');
    await tester.pumpAndSettle();
    expect(shownFilter(tester).to, _day(2027, 12, 9));
    expect(dateText(tester, 1), '9.12.2027');
  });

  testWidgets('typed text and its error survive the switch of layout', (
    tester,
  ) async {
    await pumpFilters(tester);
    await submitDate(tester, 0, 'soon');
    for (final window in [const Size(834, 900), const Size(1440, 900)]) {
      tester.view.physicalSize = window;
      await tester.pumpAndSettle();
      expect(dateText(tester, 0), 'soon', reason: '$window');
      expect(dateError(tester, 0), _format, reason: '$window');
    }
  });

  testWidgets('Hebrew: the row runs from the right, dates parse and numbers '
      'read left to right', (tester) async {
    await pumpFilters(tester, locale: const Locale('he'), width: 1390);
    final b = _boxes(tester);
    for (var i = 1; i < 5; i++) {
      expect(b[i].right, lessThan(b[i - 1].left), reason: 'field $i');
    }
    expect(find.text('כולם חוץ מהירח'), findsOneWidget);
    expect(find.text('כל המזלות'), findsOneWidget);
    expect(dateText(tester, 0), '9.11.2026');
    expect(
      tester.widget<EditableText>(dateInput(0)).textDirection,
      TextDirection.ltr,
    );
    expect(
      tester.widget<Text>(find.text('0°')).textDirection,
      TextDirection.ltr,
    );
    await submitDate(tester, 0, '1.12.2026');
    expect(shownFilter(tester).from, _day(2026, 12));
  });

  testWidgets('320 wide at text scale 2.0: no overflow with the errors shown, '
      'and the degree menu opens', (tester) async {
    await pumpFilters(tester, window: const Size(320, 1600), textScale: 2);
    await submitDate(tester, 0, '01/01/2200');
    await submitDate(tester, 1, 'soon');
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(_degree);
    await tester.pumpAndSettle();
    await _choose(tester, _degree, '29°');
    expect(shownFilter(tester).degree, 29);
    expect(tester.takeException(), isNull);
  });
}
