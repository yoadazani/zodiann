// ZOD-L10-010: the one date-format rule (L-12): Hebrew is always day.month.year,
// English follows the saved order.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

const _he = DateFormatRule(hebrew: true);
const _heMdy = DateFormatRule(hebrew: true, order: DateOrder.monthDayYear);
const _enDmy = DateFormatRule(hebrew: false);
const _enMdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);

final _day = DateTime.utc(2024, 1, 4, 12, 5);

Future<ZodiannLocalizations> _load(WidgetTester tester, String language) async {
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

void main() {
  group('formatting (4 January 2024, 12:05)', () {
    test('field date', () {
      expect(_he.formatDate(_day), '4.1.2024');
      expect(_enDmy.formatDate(_day), '04/01/2024');
      expect(_enMdy.formatDate(_day), '01/04/2024');
    });
    test('field date and time', () {
      expect(_he.formatDateTime(_day), '4.1.2024 12:05');
      expect(_enDmy.formatDateTime(_day), '04/01/2024 12:05');
      expect(_enMdy.formatDateTime(_day), '01/04/2024 12:05');
    });
    test('time and cell date', () {
      expect(_enMdy.formatTime(_day), '12:05');
      expect(_he.formatCellDate(_day), '4.1.24');
      expect(_enDmy.formatCellDate(_day), '4.1.24');
      expect(_enMdy.formatCellDate(_day), '1.4.24');
    });
    test('a short year is padded to four digits', () {
      expect(_enDmy.formatDate(DateTime.utc(5, 3, 9)), '09/03/0005');
    });
    test('Hebrew ignores the saved order everywhere (criterion 3)', () {
      expect(_heMdy.monthFirst, isFalse);
      expect(_heMdy, isNot(_he)); // a different value ...
      expect(_heMdy.formatDate(_day), _he.formatDate(_day));
      expect(_heMdy.formatDateTime(_day), _he.formatDateTime(_day));
      expect(_heMdy.formatCellDate(_day), _he.formatCellDate(_day));
      expect(_heMdy.parseDate('4.1.2024'), _he.parseDate('4.1.2024'));
    });
  });

  group('parsing', () {
    test('round-trips every rule', () {
      for (final rule in [_he, _enDmy, _enMdy]) {
        expect(rule.parseDate(rule.formatDate(_day)), (
          year: 2024,
          month: 1,
          day: 4,
        ));
        expect(rule.parseDateTime(rule.formatDateTime(_day)), (
          year: 2024,
          month: 1,
          day: 4,
          hour: 12,
          minute: 5,
        ));
      }
    });
    test('the order decides which group is the month', () {
      expect(_enMdy.parseDate('12/31/2026'), (year: 2026, month: 12, day: 31));
      expect(_enMdy.parseDate('31/12/2026'), isNull);
      expect(_enDmy.parseDate('31/12/2026'), (year: 2026, month: 12, day: 31));
      expect(_enDmy.parseDate('12/31/2026'), isNull);
    });
    test('real dates only', () {
      expect(_enDmy.parseDate('29/02/2025'), isNull);
      expect(_enDmy.parseDate('29/02/2024'), isNotNull);
      expect(_enDmy.parseDate('0/1/2026'), isNull);
      expect(_enDmy.parseDate('1/0/2026'), isNull);
      expect(_enDmy.parseDate('1/13/2026'), isNull);
    });
    test('the separator and digit counts belong to the language', () {
      expect(_enDmy.parseDate('1.4.2024'), isNull);
      expect(_he.parseDate('1/4/2024'), isNull);
      expect(_he.parseDate('1.4.24'), isNull);
      expect(_enDmy.parseDate('  1/4/2024  '), isNotNull);
    });
    test('year 0 is a real field date (the features judge the range)', () {
      expect(_enDmy.parseDate('01/01/0000'), (year: 0, month: 1, day: 1));
    });
    test('date and time', () {
      expect(_enDmy.parseDateTime('4/1/2024  9:05'), (
        year: 2024,
        month: 1,
        day: 4,
        hour: 9,
        minute: 5,
      ));
      for (final gap in ['\t', '\u00A0', ' \t ']) {
        expect(_enDmy.parseDateTime('4/1/2024${gap}9:05'), isNotNull);
        expect(_he.parseDateTime('4.1.2024${gap}9:05'), isNotNull);
      }
      expect(_enDmy.parseDateTime('4/1/2024\n9:05'), isNull);
      expect(_enDmy.parseDateTime('4/1/2024 24:00'), isNull);
      expect(_enDmy.parseDateTime('4/1/2024 12:60'), isNull);
      expect(_enDmy.parseDateTime('4/1/2024'), isNull);
    });
  });

  group('long date (31 August 2026)', () {
    final day = DateTime.utc(2026, 8, 31);
    testWidgets('English follows the order', (tester) async {
      final l = await _load(tester, 'en');
      expect(_enDmy.longDate(l, day), 'Monday, 31 August 2026');
      expect(_enMdy.longDate(l, day), 'Monday, August 31, 2026');
    });
    testWidgets('Hebrew is the same under both orders', (tester) async {
      final l = await _load(tester, 'he');
      expect(_he.longDate(l, day), 'יום שני, 31 באוגוסט 2026');
      expect(_heMdy.longDate(l, day), 'יום שני, 31 באוגוסט 2026');
    });
  });

  group('DateFormatRule.of', () {
    Widget app(String language, Widget child) => MaterialApp(
      locale: Locale(language),
      localizationsDelegates: const [
        ZodiannLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ZodiannLocalizations.supportedLocales,
      home: child,
    );

    testWidgets('reads the language and the scope', (tester) async {
      DateFormatRule? seen;
      final probe = Builder(
        builder: (context) {
          seen = DateFormatRule.of(context);
          return const SizedBox();
        },
      );
      await tester.pumpWidget(app('en', probe));
      expect(seen, _enDmy); // no scope: day-first
      await tester.pumpWidget(
        app('en', DateOrderScope(order: DateOrder.monthDayYear, child: probe)),
      );
      expect(seen, _enMdy);
      await tester.pumpWidget(
        app('he', DateOrderScope(order: DateOrder.monthDayYear, child: probe)),
      );
      expect(seen, _heMdy);
      expect(seen!.hebrew, isTrue);
    });

    testWidgets('a scope change rebuilds its dependents', (tester) async {
      var builds = 0;
      final probe = Builder(
        builder: (context) {
          builds++;
          DateFormatRule.of(context);
          return const SizedBox();
        },
      );
      Widget scoped(DateOrder order) =>
          app('en', DateOrderScope(order: order, child: probe));
      await tester.pumpWidget(scoped(DateOrder.dayMonthYear));
      final first = builds;
      await tester.pumpWidget(scoped(DateOrder.dayMonthYear));
      expect(builds, first); // same order: no rebuild
      await tester.pumpWidget(scoped(DateOrder.monthDayYear));
      expect(builds, first + 1);
    });
  });

  group('shown in running text (ZOD-L10-006)', () {
    test('Hebrew: a date-time is one left-to-right unit that never wraps', () {
      expect(_he.shown(_he.formatDate(_day)), '\u20664.1.2024\u2069');
      expect(
        _he.shown(_he.formatDateTime(_day)),
        '\u20664.1.2024\u00A012:05\u2069',
      );
    });

    test('English is the text as formatted', () {
      expect(_enDmy.shown(_enDmy.formatDateTime(_day)), '04/01/2024 12:05');
      expect(_enMdy.shown(_enMdy.formatDate(_day)), '01/04/2024');
    });

    test('the copy and the parsing are unchanged', () {
      expect(_he.formatDateTime(_day), '4.1.2024 12:05');
      expect(_he.parseDateTime(_he.formatDateTime(_day)), isNotNull);
    });
  });
}
