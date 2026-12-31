// ZOD-L10-010: the wheel's dates follow the one date-format rule (L-12).
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossings_harness.dart';
import '../support/time_harness.dart';
import '../support/transport_harness.dart';

const _dmy = DateFormatRule(hebrew: false);
const _mdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);
final _zone = FixedOffsetTimeZone(120);

void main() {
  group('parseWheelMoment follows the order', () {
    test('01/04/2024 is 4 January month-first and 1 April day-first', () {
      final mdy = parseWheelMoment('01/04/2024 12:05', _zone, rule: _mdy);
      final dmy = parseWheelMoment('01/04/2024 12:05', _zone, rule: _dmy);
      expect((mdy as ParsedMoment).utc, DateTime.utc(2024, 1, 4, 10, 5));
      expect((dmy as ParsedMoment).utc, DateTime.utc(2024, 4, 1, 10, 5));
    });
    test('13/01/2024 is not a date month-first', () {
      expect(
        parseWheelMoment('13/01/2024 10:00', _zone, rule: _mdy),
        isA<MalformedMoment>(),
      );
    });
    test('Hebrew is day-first whatever the saved order', () {
      const heMdy = DateFormatRule(hebrew: true, order: DateOrder.monthDayYear);
      final r = parseWheelMoment('4.1.2024 12:05', _zone, rule: heMdy);
      expect((r as ParsedMoment).utc, DateTime.utc(2024, 1, 4, 10, 5));
    });
    test('year 0000 keeps being outside the supported range', () {
      expect(
        parseWheelMoment('01/01/0000 00:00', _zone, rule: _dmy),
        isA<MomentOutsideSupportedRange>(),
      );
    });
    test('the range message follows the rule', () {
      // 1 January 1900 and 1 January 2101: month-first only swaps 12/12 pairs
      // when day and month differ, so use the zone shifts' dates: 31/12/1899.
      final zone = FixedOffsetTimeZone(-300);
      final l = lookupZodiannLocalizations(const Locale('en'));
      final dmy = wheelRangeMessage(l, zone, rule: _dmy);
      final mdy = wheelRangeMessage(l, zone, rule: _mdy);
      expect(dmy, contains('31/12/1899'));
      expect(mdy, contains('12/31/1899'));
    });
  });

  group('the time field', () {
    testWidgets('shows the held moment in the order, and follows a flip', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpTimePanel(tester, order: order);
      expect(inputText(tester), '09/11/2026 12:00');
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      expect(inputText(tester), '11/09/2026 12:00');
    });

    testWidgets('the format hint\'s example follows the order', (tester) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      await pumpTimePanel(tester, order: order);
      await submitTime(tester, 'nonsense');
      expect(
        find.text(
          'Enter the date and time like 11/09/2026 12:00, in 24-hour time.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Hebrew stays day.month.year under month/day/year', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      await pumpTimePanel(tester, order: order, locale: const Locale('he'));
      expect(inputText(tester), '9.11.2026 12:00');
    });

    testWidgets('typed text is dropped when the order flips, error cleared', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpTimePanel(tester, order: order);
      await submitTime(tester, '13/01/2024 10:00'); // valid day-first
      expect(shownMoment(tester), DateTime.utc(2024, 1, 13, 8));
      await tester.tap(timeInput);
      await tester.pump();
      await tester.enterText(
        timeInput,
        '31/12/2025 10:00',
      ); // typed, uncommitted
      await tester.pump();
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      expect(inputText(tester), '01/13/2024 10:00');
      // Pressing Enter now commits nothing stale.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(shownMoment(tester), DateTime.utc(2024, 1, 13, 8));
      expect(find.textContaining('Enter the date and time'), findsNothing);
    });

    testWidgets('a malformed entry\'s error is cleared by a flip', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpTimePanel(tester, order: order);
      await submitTime(tester, 'nonsense');
      expect(find.textContaining('Enter the date and time'), findsOneWidget);
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      expect(find.textContaining('Enter the date and time'), findsNothing);
      expect(inputText(tester), '11/09/2026 12:00');
    });

    testWidgets('a text-scale change keeps typed text; a language change '
        'drops it', (tester) async {
      final scale = ValueNotifier<double>(1.1);
      final language = ValueNotifier(const Locale('en'));
      addTearDown(scale.dispose);
      addTearDown(language.dispose);
      await pumpTimePanel(
        tester,
        language: language,
        wrap: (panel) => ValueListenableBuilder<double>(
          valueListenable: scale,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(value)),
            child: panel,
          ),
        ),
      );
      await tester.tap(timeInput);
      await tester.pump();
      await tester.enterText(timeInput, '10/12/2026 0');
      scale.value = 1.3;
      await tester.pump();
      expect(inputText(tester), '10/12/2026 0');
      language.value = const Locale('he');
      await tester.pump();
      await tester.pump();
      expect(inputText(tester), '9.11.2026 12:00');
    });
  });

  group('the crossings fields', () {
    testWidgets('the From and To fields follow a flip', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpFilters(tester, order: order);
      final from = dateText(tester, 0); // 09/11/2026
      expect(from, '09/11/2026');
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      await tester.pump();
      expect(dateText(tester, 0), '11/09/2026');
    });

    testWidgets('a malformed From is cleared by a flip and shows the held '
        'date in the new order', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpFilters(tester, order: order);
      await submitDate(tester, 0, 'nonsense');
      expect(dateError(tester, 0), isNotNull);
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      await tester.pump();
      expect(dateError(tester, 0), isNull);
      expect(dateText(tester, 0), '11/09/2026');
    });

    testWidgets(
      'a committed date held back by a bad From is applied on a flip',
      (tester) async {
        final order = ValueNotifier(DateOrder.dayMonthYear);
        addTearDown(order.dispose);
        await pumpFilters(tester, order: order);
        final before = shownFilter(tester).to;
        await submitDate(tester, 0, 'nonsense');
        await submitDate(tester, 1, '05/01/2027'); // 5 January, held back
        expect(shownFilter(tester).to, before);
        order.value = DateOrder.monthDayYear;
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(dateError(tester, 0), isNull);
        expect(dateError(tester, 1), isNull);
        expect(shownFilter(tester).to, isNot(before));
        expect(shownFilter(tester).to, DateTime.utc(2027, 1, 5));
      },
    );

    testWidgets('typed text that was not committed is dropped by a flip', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpFilters(tester, order: order);
      final held = shownFilter(tester).to;
      await tester.tap(dateInput(1));
      await tester.pump();
      await tester.enterText(dateInput(1), '05/01/2027');
      await tester.pump();
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      await tester.pump();
      expect(shownFilter(tester).to, held);
      expect(dateText(tester, 1), isNotEmpty);
      expect(dateText(tester, 1), isNot('05/01/2027'));
    });

    testWidgets('the format error\'s example follows the order', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      await pumpFilters(tester, order: order);
      await submitDate(tester, 0, 'nonsense');
      expect(dateError(tester, 0), 'Enter a date like 11/09/2026.');
    });
  });

  group('a focused field while playing', () {
    testWidgets('an order flip drops the typed text and shows the held moment '
        'in the new order', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpTransport(tester, order: order);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WheelTransportRow)),
      );
      container.read(wheelStateProvider.notifier).play();
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '15/03/2027 08:00');
      await tester.pump(WheelController.playbackInterval);
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      final text = tester
          .widget<EditableText>(find.byType(EditableText))
          .controller
          .text;
      final moment = container.read(wheelStateProvider).moment;
      expect(
        text,
        startsWith('11/'),
        reason: 'the held moment, month-first: $text',
      );
      expect(moment, isNot(DateTime.utc(2027, 3, 15, 6)));
      // Enter now commits nothing from the old order.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(
        container.read(wheelStateProvider).moment.year,
        2026,
        reason: 'the typed 2027 date was not committed',
      );
      container.read(wheelStateProvider.notifier).pause();
    });
  });
}
