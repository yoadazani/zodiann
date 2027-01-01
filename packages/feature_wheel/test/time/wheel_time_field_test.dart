import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/fake_zone.dart';
import '../support/test_moment.dart';
import '../support/time_harness.dart';

const _formatEn =
    'Enter the date and time like 09/11/2026 12:00, in 24-hour time.';

void main() {
  group('layout at large text', () {
    Future<void> pumpScaled(WidgetTester tester, double scale, double width) =>
        pumpTimePanel(
          tester,
          size: Size(width + 48, 800),
          width: width,
          wrap: (panel) => Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: panel,
            ),
          ),
        );

    testWidgets(
      '320 dp at text scale 2: Now goes under the field, whole width',
      (tester) async {
        // Side by side the field kept about 120 dp and showed "10.12." (a phone).
        await pumpScaled(tester, 2, 260);
        final field = tester.getRect(find.byType(ZodiannTextField));
        final now = tester.getRect(find.byType(ZodiannButton));
        expect(now.top, greaterThanOrEqualTo(field.bottom));
        expect(field.width, 260);
      },
    );

    testWidgets('the field keeps its focus and text when the layout switches', (
      tester,
    ) async {
      final scale = ValueNotifier<double>(1.1);
      addTearDown(scale.dispose);
      await pumpTimePanel(
        tester,
        size: const Size(374, 800),
        width: 326,
        wrap: (panel) => ValueListenableBuilder<double>(
          valueListenable: scale,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(value)),
            child: panel,
          ),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '10.12.2026 0');
      await tester.pump();
      EditableText editable() =>
          tester.widget<EditableText>(find.byType(EditableText));
      expect(editable().focusNode.hasFocus, isTrue);
      final beside = tester.getRect(find.byType(ZodiannButton));
      final stateBefore = tester.state(find.byType(EditableText));

      scale.value = 2;
      await tester.pump();
      // Now moved under the field (the layout did switch), the field is the
      // same widget: still focused, with what was typed.
      expect(tester.getRect(find.byType(ZodiannButton)).top, isNot(beside.top));
      expect(
        identical(tester.state(find.byType(EditableText)), stateBefore),
        isTrue,
        reason: 'the text field was not remounted',
      );
      expect(editable().focusNode.hasFocus, isTrue);
      expect(editable().controller.text, '10.12.2026 0');
    });

    testWidgets('390 dp at text scale 1.1: Now stays beside the field', (
      tester,
    ) async {
      await pumpScaled(tester, 1.1, 326);
      final field = tester.getRect(find.byType(ZodiannTextField));
      final now = tester.getRect(find.byType(ZodiannButton));
      expect(now.bottom, greaterThan(field.top));
      expect(now.top, lessThan(field.bottom));
    });
  });

  group('what the field shows', () {
    testWidgets('the state moment in the zone, in English', (tester) async {
      await pumpTimePanel(tester);
      expect(inputText(tester), '09/11/2026 12:00');
      expect(find.text('Date and time'), findsOneWidget);
    });

    testWidgets('and in Hebrew', (tester) async {
      await pumpTimePanel(tester, locale: const Locale('he'));
      expect(inputText(tester), '9.11.2026 12:00');
      expect(find.text('תאריך ושעה'), findsOneWidget);
    });

    testWidgets('a change from elsewhere updates the text', (tester) async {
      await pumpTimePanel(tester);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .setMoment(DateTime.utc(2027, 3, 4, 5, 6));
      await tester.pump();
      expect(inputText(tester), '04/03/2027 07:06');
    });

    testWidgets('a change from elsewhere does not overwrite a mid-edit', (
      tester,
    ) async {
      await pumpTimePanel(tester);
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '10/1');
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .setMoment(DateTime.utc(2027, 3, 4, 5, 6));
      await tester.pump();
      expect(inputText(tester), '10/1');
    });
  });

  group('typing a time', () {
    testWidgets('a valid value on submit updates the moment and reformats', (
      tester,
    ) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '10/11/2026 14:30');
      expect(shownMoment(tester), DateTime.utc(2026, 11, 10, 12, 30));
      expect(inputText(tester), '10/11/2026 14:30');
      expect(find.textContaining('Enter the date'), findsNothing);
    });

    testWidgets('losing focus applies it too', (tester) async {
      await pumpTimePanel(tester);
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '1/2/2027 3:04');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(shownMoment(tester), DateTime.utc(2027, 2, 1, 1, 4));
      expect(inputText(tester), '01/02/2027 03:04');
    });

    testWidgets('Hebrew reads its own format', (tester) async {
      await pumpTimePanel(tester, locale: const Locale('he'));
      await submitTime(tester, '10.11.2026 14:30');
      expect(shownMoment(tester), DateTime.utc(2026, 11, 10, 12, 30));
      expect(inputText(tester), '10.11.2026 14:30');
    });

    testWidgets('nothing is applied while typing', (tester) async {
      await pumpTimePanel(tester);
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '10/11/2026 14:30');
      await tester.pump();
      expect(shownMoment(tester), testMoment);
    });
  });

  group('invalid input (NFR-R2)', () {
    testWidgets('a malformed value shows how to fix it, keeps the last valid '
        'moment and the typed text', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '31/02/2026 12:00');
      expect(find.text(_formatEn), findsOneWidget);
      expect(shownMoment(tester), testMoment);
      expect(inputText(tester), '31/02/2026 12:00');
    });

    testWidgets('the next valid value clears the message', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, 'abc');
      expect(find.text(_formatEn), findsOneWidget);
      await submitTime(tester, '10/11/2026 14:30');
      expect(find.text(_formatEn), findsNothing);
      expect(shownMoment(tester), DateTime.utc(2026, 11, 10, 12, 30));
    });

    testWidgets('a skipped clock-change hour says so', (tester) async {
      await pumpTimePanel(tester, zone: RuleZone.israel2026());
      await submitTime(tester, '27/03/2026 02:30');
      expect(
        find.textContaining('does not exist in your time zone'),
        findsOneWidget,
      );
      expect(shownMoment(tester), testMoment);
    });

    testWidgets('a repeated hour takes the first occurrence', (tester) async {
      await pumpTimePanel(tester, zone: RuleZone.israel2026());
      await submitTime(tester, '25/10/2026 01:30');
      expect(shownMoment(tester), DateTime.utc(2026, 10, 24, 22, 30));
    });

    testWidgets('outside 1900 to 2100 is rejected on the UTC instant', (
      tester,
    ) async {
      // 01/01/1900 00:00 at +14 is 1899-12-31 10:00Z.
      await pumpTimePanel(tester, zone: FixedOffsetTimeZone(14 * 60));
      await submitTime(tester, '01/01/1900 00:00');
      expect(
        find.text(
          'This date is outside the supported range (01/01/1900 14:00 to '
          '01/01/2101 13:59). Choose a date within it.',
        ),
        findsOneWidget,
      );
      expect(shownMoment(tester), testMoment);
    });

    testWidgets('the messages are Hebrew in a Hebrew locale', (tester) async {
      await pumpTimePanel(tester, locale: const Locale('he'));
      await submitTime(tester, 'abc');
      expect(
        // The example is one isolate, its spaces no-break (ZOD-L10-006).
        find.text(
          'הזינו תאריך ושעה כמו \u20669.11.2026\u00A012:00\u2069, בשעון 24 שעות.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Now stays level with the input box with and without an error', () {
    Rect box(WidgetTester t) =>
        t.getRect(find.byKey(ZodiannTextField.inputBoxKey));
    Rect now(WidgetTester t) => t.getRect(find.byType(ZodiannButton));

    Future<void> pumpAt(WidgetTester tester, Size size, double width) =>
        pumpTimePanel(tester, size: size, width: width);

    for (final (name, size, width) in [
      ('desktop', const Size(1200, 800), 560.0),
      ('phone', const Size(374, 800), 326.0),
    ]) {
      testWidgets('$name: the box and Now keep their centres when an error '
          'appears', (tester) async {
        await pumpAt(tester, size, width);
        final boxBefore = box(tester);
        final nowBefore = now(tester);
        expect((boxBefore.center.dy - nowBefore.center.dy).abs(), lessThan(1));

        await submitTime(tester, 'abc');
        expect(find.text(_formatEn), findsOneWidget);
        expect(box(tester).top, boxBefore.top, reason: 'the box did not move');
        expect(now(tester).top, nowBefore.top, reason: 'Now did not move');
        expect(
          (box(tester).center.dy - now(tester).center.dy).abs(),
          lessThan(1),
        );
      });

      testWidgets('$name: the error sits under the row, clear of Now', (
        tester,
      ) async {
        await pumpAt(tester, size, width);
        await submitTime(tester, 'abc');
        final error = tester.getRect(find.text(_formatEn));
        expect(error.top, greaterThanOrEqualTo(box(tester).bottom));
        expect(error.top, greaterThanOrEqualTo(now(tester).bottom - 0.5));
        expect(error.overlaps(now(tester)), isFalse);
        expect(error.overlaps(box(tester)), isFalse);
        expect(
          error.right,
          lessThanOrEqualTo(box(tester).right + 0.5),
          reason: 'the error is under the input only, not under Now',
        );
        expect(error.left, greaterThanOrEqualTo(box(tester).left - 0.5));
      });
    }

    testWidgets('the valid state still has the 12 px gap', (tester) async {
      await pumpTimePanel(tester);
      expect(now(tester).left - box(tester).right, closeTo(12, 0.5));
      await submitTime(tester, 'abc');
      expect(now(tester).left - box(tester).right, closeTo(12, 0.5));
    });
  });

  group('Now', () {
    testWidgets('shows the current moment and clears an error', (tester) async {
      final clock = await pumpTimePanel(tester);
      await submitTime(tester, 'abc');
      clock.now = DateTime.utc(2031, 5, 6, 7, 8);
      await tester.tap(find.text('Now'));
      await tester.pump();
      expect(shownMoment(tester), DateTime.utc(2031, 5, 6, 7, 8));
      expect(inputText(tester), '06/05/2031 09:08');
      expect(find.text(_formatEn), findsNothing);
    });

    testWidgets('tapped while the field is focused and dirty, it applies once '
        'and the stale text is not re-validated', (tester) async {
      final clock = await pumpTimePanel(tester);
      final moments = <DateTime>[];
      containerOf(tester).listen(
        wheelStateProvider.select((s) => s.moment),
        (_, next) => moments.add(next),
      );
      await tester.tap(timeInput);
      await tester.enterText(timeInput, 'abc');
      clock.now = DateTime.utc(2031, 5, 6, 7, 8);
      await tester.tap(find.text('Now'));
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(moments, [DateTime.utc(2031, 5, 6, 7, 8)]);
      expect(find.text(_formatEn), findsNothing);
      expect(inputText(tester), '06/05/2031 09:08');
    });

    testWidgets('is an accent-outline button', (tester) async {
      await pumpTimePanel(tester);
      final button = tester.widget<ZodiannButton>(find.byType(ZodiannButton));
      expect(button.variant, ZodiannButtonVariant.accentOutline);
    });
  });

  group('the range edges in the zone (review, Important 1)', () {
    testWidgets('+2: 01/01/2101 00:30 is inside, and the picker still opens '
        'on it', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '01/01/2101 00:30');
      expect(shownMoment(tester), DateTime.utc(2100, 12, 31, 22, 30));
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.lastDate, DateTime(2101, 1, 1));
      expect(dialog.initialDate, DateTime(2101, 1, 1));
    });

    testWidgets('-5: the picker reaches 31/12/1899, the local date of the '
        'first supported instant', (tester) async {
      await pumpTimePanel(
        tester,
        zone: FixedOffsetTimeZone(-300),
        initial: DateTime.utc(1900, 1, 1, 6),
      );
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.firstDate, DateTime(1899, 12, 31));
      expect(dialog.initialDate, DateTime(1900, 1, 1));
    });

    testWidgets('+2: 01/01/1900 00:00 is rejected and the message names the '
        'local start, so it does not contradict the input', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '01/01/1900 00:00');
      expect(
        find.text(
          'This date is outside the supported range (01/01/1900 02:00 to '
          '01/01/2101 01:59). Choose a date within it.',
        ),
        findsOneWidget,
      );
    });
  });

  group('touch focus loss (review, Important 2)', () {
    testWidgets('a touch tap outside the field applies the typed value, as '
        'on a phone', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpTimePanel(tester);
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '10/11/2026 14:30');
      await tester.pump();
      await tester.tapAt(const Offset(1000, 700));
      await tester.pump();
      expect(shownMoment(tester), DateTime.utc(2026, 11, 10, 12, 30));
      expect(inputText(tester), '10/11/2026 14:30');
    });

    testWidgets('a tap on Now is not outside: Now applies once', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final clock = await pumpTimePanel(tester);
      final moments = <DateTime>[];
      containerOf(tester).listen(
        wheelStateProvider.select((s) => s.moment),
        (_, next) => moments.add(next),
      );
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '10/11/2026 14:30');
      clock.now = DateTime.utc(2031, 5, 6, 7, 8);
      await tester.tap(find.text('Now'));
      await tester.pump();
      expect(moments, [DateTime.utc(2031, 5, 6, 7, 8)]);
    });
  });

  group('the picker', () {
    testWidgets('opens from the calendar icon, bounded to the supported '
        'range', (tester) async {
      await pumpTimePanel(tester);
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.firstDate, DateTime(1900));
      expect(
        dialog.lastDate,
        DateTime(2101, 1, 1),
        reason: 'the last supported instant is 01:59 on 1 January 2101 at +2',
      );
      expect(dialog.initialDate, DateTime(2026, 11, 9));
    });

    testWidgets('a chosen day and the kept time update the state', (
      tester,
    ) async {
      await pumpTimePanel(tester);
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      expect(find.text('AM'), findsNothing, reason: '24-hour time');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(shownMoment(tester), DateTime.utc(2026, 11, 15, 10));
      expect(inputText(tester), '15/11/2026 12:00');
    });

    testWidgets('cancelling the date changes nothing and shows no time '
        'picker', (tester) async {
      await pumpTimePanel(tester);
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(shownMoment(tester), testMoment);
    });

    testWidgets('cancelling the time changes nothing', (tester) async {
      await pumpTimePanel(tester);
      await tester.tap(find.byType(ZodiannIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(shownMoment(tester), testMoment);
      expect(inputText(tester), '09/11/2026 12:00');
    });
  });

  group('accessibility', () {
    testWidgets('the calendar is an action on the field, and Now is a '
        'button', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpTimePanel(tester);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Date and time'))
          .getSemanticsData();
      expect(
        [
          for (final id in data.customSemanticsActionIds!)
            CustomSemanticsAction.getAction(id)!.label,
        ],
        ['Open the calendar'],
      );
      expect(
        tester.getSemantics(find.text('Now')),
        matchesSemantics(
          label: 'Now',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('a chosen moment replaces the draft (ZOD-WHL-022)', () {
    // 05:36Z, shown 07:36 in UTC+2.
    final target = DateTime.utc(2026, 11, 22, 5, 36);
    const shown = '22/11/2026 07:36';

    Future<void> goTo(WidgetTester tester, DateTime utc) async {
      containerOf(tester).read(wheelStateProvider.notifier).goToMoment(utc);
      await tester.pump();
    }

    testWidgets('rejected text and its error go', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '31/02/2026 12:00');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await goTo(tester, target);

      expect(shownMoment(tester), target);
      expect(inputText(tester), shown);
      expect(find.text(_formatEn), findsNothing);
    });

    testWidgets('uncommitted text goes and is not applied later', (
      tester,
    ) async {
      await pumpTimePanel(tester);
      await tester.tap(timeInput);
      await tester.enterText(timeInput, '10/11/2026 14:30');

      await goTo(tester, target);
      expect(inputText(tester), shown);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      expect(shownMoment(tester), target);
      expect(inputText(tester), shown);
    });

    testWidgets('rejected text goes even when the moment is unchanged', (
      tester,
    ) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '31/02/2026 12:00');

      await goTo(tester, testMoment);

      expect(inputText(tester), '09/11/2026 12:00');
      expect(find.text(_formatEn), findsNothing);
    });

    testWidgets('a local time is refused and nothing changes', (tester) async {
      await pumpTimePanel(tester);
      final controller = containerOf(tester).read(wheelStateProvider.notifier);
      final before = containerOf(tester).read(wheelStateProvider);

      expect(
        () => controller.goToMoment(DateTime(2026, 11, 22)),
        throwsArgumentError,
      );
      expect(containerOf(tester).read(wheelStateProvider), before);
    });

    testWidgets('setMoment still keeps rejected text', (tester) async {
      await pumpTimePanel(tester);
      await submitTime(tester, '31/02/2026 12:00');

      containerOf(tester).read(wheelStateProvider.notifier).setMoment(target);
      await tester.pump();

      expect(inputText(tester), '31/02/2026 12:00');
      expect(find.text(_formatEn), findsOneWidget);
    });
  });
}
