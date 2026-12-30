// ZOD-SQR-013: the strings of the cell details' date block, and the long date.
// The plural wording is kit.js (`daysAfter`, `hoursAfter`); the singular and
// dual forms are not in the kit.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The strings as the app loads them: the Material delegates also load the date
/// symbols a long date needs.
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

void main() {
  testWidgets('the long date in both languages', (tester) async {
    final day = DateTime.utc(2026, 8, 31);
    expect(
      const DateFormatRule(hebrew: false)
          .longDate(await load(tester, 'en'), day),
      'Monday, 31 August 2026',
    );
    expect(
      const DateFormatRule(hebrew: true)
          .longDate(await load(tester, 'he'), day),
      'יום שני, 31 באוגוסט 2026',
    );
  });

  testWidgets('the English distance phrases', (tester) async {
    final l = await load(tester, 'en');
    expect(
      [
        for (final n in [0, 1, 2, 138, 3720]) l.squareDaysAfter(n),
      ],
      [
        '0 days after the anchor',
        '1 day after the anchor',
        '2 days after the anchor',
        '138 days after the anchor',
        '3,720 days after the anchor',
      ],
    );
    expect(
      [
        for (final n in [0, 1, 4, 14880]) l.squareHoursAfter(n),
      ],
      [
        '0 hours after the anchor',
        '1 hour after the anchor',
        '4 hours after the anchor',
        '14,880 hours after the anchor',
      ],
    );
    expect(l.squareDetailsDateTime('D', '12:00'), 'D, 12:00');
  });

  testWidgets('the Hebrew distance phrases', (tester) async {
    final l = await load(tester, 'he');
    expect(
      [
        for (final n in [0, 1, 2, 138, 3720]) l.squareDaysAfter(n),
      ],
      [
        '0 ימים אחרי העוגן',
        'יום אחד אחרי העוגן',
        'יומיים אחרי העוגן',
        '138 ימים אחרי העוגן',
        '3,720 ימים אחרי העוגן',
      ],
    );
    expect(
      [
        for (final n in [1, 2, 204]) l.squareHoursAfter(n),
      ],
      ['שעה אחת אחרי העוגן', 'שעתיים אחרי העוגן', '204 שעות אחרי העוגן'],
    );
  });
}
