import 'package:feature_square/feature_square.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show DatePickerDialog;
import 'package:shared_ui/shared_ui.dart';

import 'support/dst_zone.dart';
import 'support/square_harness.dart';

/// 2026-11-01T10:20:30Z; with the default +02:00 zone, today is 1 Nov 2026.
DateTime _t0() => DateTime.utc(2026, 11, 1, 10, 20, 30);

late FakeClock _clock;

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  SquareMode mode = SquareMode.dates,
  LocalTimeZone? zone,
  Locale locale = const Locale('en'),
  Size size = const Size(1280, 800),
  Widget Function(Widget field)? wrap,
  List<ProviderObserver> observers = const [],
}) async {
  _clock = FakeClock(_t0());
  const field = SquareAnchorField();
  await pumpSquare(
    tester,
    wrap == null ? field : wrap(field),
    overrides: squareOverrides(_clock, zone: zone),
    observers: observers,
    locale: locale,
    size: size,
  );
  final c = ProviderScope.containerOf(
    tester.element(find.byType(SquareAnchorField)),
  );
  if (mode != SquareMode.dates) {
    c.read(squareStateProvider.notifier).setMode(mode);
    await tester.pump();
  }
  return c;
}

SquareController _ctl(ProviderContainer c) =>
    c.read(squareStateProvider.notifier);

OffsetDateTime _anchor(ProviderContainer c) =>
    c.read(squareStateProvider).anchor;

String _text(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

Future<void> _type(WidgetTester tester, String text) async {
  await tester.tap(find.byType(EditableText));
  await tester.pump();
  await tester.enterText(find.byType(EditableText), text);
  await tester.pump();
}

Future<void> _submit(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

Finder get _fieldIcon => find.descendant(
  of: find.byKey(ZodiannTextField.inputBoxKey),
  matching: find.byType(ZodiannIcon),
);

final class _Recorder extends ProviderObserver {
  _Recorder(this.seen);
  final List<Object> seen;

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    seen.add(context.provider);
  }
}

void main() {
  group('numbers mode (criterion 1)', () {
    testWidgets('shows no field and no button, and takes no room', (
      tester,
    ) async {
      final c = await _pump(tester, mode: SquareMode.numbers);
      expect(find.byType(ZodiannTextField), findsNothing);
      expect(find.byType(ZodiannButton), findsNothing);
      expect(tester.getSize(find.byType(SquareAnchorField)), Size.zero);
      _ctl(c).setMode(SquareMode.dates);
      await tester.pump();
      expect(find.byType(ZodiannTextField), findsOneWidget);
      expect(find.byType(ZodiannButton), findsOneWidget);
      _ctl(c).setMode(SquareMode.numbers);
      await tester.pump();
      expect(find.byType(ZodiannTextField), findsNothing);
      expect(find.byType(ZodiannButton), findsNothing);
    });
  });

  group('default anchor (criterion 2)', () {
    testWidgets('dates, English', (tester) async {
      await _pump(tester);
      expect(_text(tester), '01/11/2026');
    });

    testWidgets('date and time, English', (tester) async {
      await _pump(tester, mode: SquareMode.datetime);
      expect(_text(tester), '01/11/2026 00:00');
    });

    testWidgets('Hebrew uses d.M.yyyy, laid out left to right', (tester) async {
      await _pump(tester, locale: const Locale('he'));
      expect(_text(tester), '1.11.2026');
      final c = ProviderScope.containerOf(
        tester.element(find.byType(SquareAnchorField)),
      );
      _ctl(c).setMode(SquareMode.datetime);
      await tester.pump();
      expect(_text(tester), '1.11.2026 00:00');
      expect(
        tester.widget<ZodiannTextField>(find.byType(ZodiannTextField)).ltr,
        isTrue,
      );
    });
  });

  group('labels, button and icon', () {
    testWidgets('dates: calendar icon, "Anchor to today"', (tester) async {
      await _pump(tester);
      expect(find.text('Anchor'), findsOneWidget);
      expect(find.text('Anchor to today'), findsOneWidget);
      expect(
        tester.widget<ZodiannIcon>(_fieldIcon).icon,
        ZodiannIcons.calendar,
      );
      expect(
        tester.widget<ZodiannButton>(find.byType(ZodiannButton)).variant,
        ZodiannButtonVariant.accentOutline,
      );
    });

    testWidgets('date and time: clock icon, "Anchor to now"', (tester) async {
      await _pump(tester, mode: SquareMode.datetime);
      expect(find.text('Anchor to now'), findsOneWidget);
      expect(tester.widget<ZodiannIcon>(_fieldIcon).icon, ZodiannIcons.clock);
    });

    testWidgets('Hebrew labels', (tester) async {
      final c = await _pump(tester, locale: const Locale('he'));
      expect(find.text('עוגן'), findsOneWidget);
      expect(find.text('עיגון להיום'), findsOneWidget);
      _ctl(c).setMode(SquareMode.datetime);
      await tester.pump();
      expect(find.text('עיגון לעכשיו'), findsOneWidget);
    });
  });

  group('the shortcut (criterion 3)', () {
    testWidgets('dates: today at 00:00, replaces typed text and error', (
      tester,
    ) async {
      final c = await _pump(tester);
      _ctl(c).setAnchor(OffsetDateTime(DateTime.utc(2020, 5, 4, 21), 180));
      await tester.pump();
      expect(_text(tester), '05/05/2020');
      await _type(tester, '31/02/2026');
      await _submit(tester);
      expect(find.textContaining('Enter the date like'), findsOneWidget);
      _clock.now = DateTime.utc(2026, 11, 3, 8);
      await tester.tap(find.text('Anchor to today'));
      await tester.pump();
      expect(_anchor(c), OffsetDateTime(DateTime.utc(2026, 11, 2, 22), 120));
      expect(_text(tester), '03/11/2026');
      expect(find.textContaining('Enter the date like'), findsNothing);
    });

    testWidgets('date and time: now to the minute', (tester) async {
      final c = await _pump(tester, mode: SquareMode.datetime);
      _clock.now = DateTime.utc(2026, 11, 1, 11, 45, 59);
      await tester.tap(find.text('Anchor to now'));
      await tester.pump();
      expect(_anchor(c).instant, DateTime.utc(2026, 11, 1, 11, 45));
      expect(_text(tester), '01/11/2026 13:45');
    });
  });

  group('typing', () {
    testWidgets('Enter commits a date at 00:00 and normalises the text', (
      tester,
    ) async {
      final c = await _pump(tester);
      await _type(tester, '5/4/2026');
      await _submit(tester);
      expect(_anchor(c), OffsetDateTime(DateTime.utc(2026, 4, 4, 22), 120));
      expect(_text(tester), '05/04/2026');
    });

    testWidgets('leaving the field commits too', (tester) async {
      final c = await _pump(tester);
      await _type(tester, '15/04/2026');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(_anchor(c).wallClock, DateTime.utc(2026, 4, 15));
    });

    testWidgets('a date edit drops the time of day (dates mode)', (
      tester,
    ) async {
      final c = await _pump(tester);
      _ctl(c).setAnchor(OffsetDateTime(DateTime.utc(2026, 4, 14, 9, 30), 120));
      await tester.pump();
      await _type(tester, '16/04/2026');
      await _submit(tester);
      expect(_anchor(c).wallClock, DateTime.utc(2026, 4, 16));
    });

    testWidgets('date and time is read in the device zone', (tester) async {
      final c = await _pump(tester, mode: SquareMode.datetime);
      await _type(tester, '15/04/2026 09:30');
      await _submit(tester);
      expect(_anchor(c), OffsetDateTime(DateTime.utc(2026, 4, 15, 7, 30), 120));
      expect(_text(tester), '15/04/2026 09:30');
    });

    testWidgets('an unchanged value does not change the state', (tester) async {
      final c = await _pump(tester);
      var changes = 0;
      c.listen(squareStateProvider, (_, _) => changes++);
      await _type(tester, '01/11/2026');
      await _submit(tester);
      expect(changes, 0);
    });

    testWidgets('invalid text shows the fix, keeps the text and the anchor', (
      tester,
    ) async {
      final c = await _pump(tester);
      final before = _anchor(c);
      await _type(tester, '31/02/2026');
      await _submit(tester);
      expect(find.text('Enter the date like 09/11/2026.'), findsOneWidget);
      expect(_text(tester), '31/02/2026');
      expect(_anchor(c), before);
      await _type(tester, '28/02/2026');
      await _submit(tester);
      expect(find.textContaining('Enter the date like'), findsNothing);
      expect(_anchor(c).wallClock, DateTime.utc(2026, 2, 28));
    });

    testWidgets('date and time errors give the 24-hour example', (
      tester,
    ) async {
      await _pump(tester, mode: SquareMode.datetime);
      await _type(tester, '01/11/2026 24:00');
      await _submit(tester);
      expect(
        find.text(
          'Enter the date and time like 09/11/2026 12:00, in 24-hour time.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a skipped time is refused and nothing changes', (
      tester,
    ) async {
      final c = await _pump(
        tester,
        mode: SquareMode.datetime,
        zone: const DstTestZone(),
      );
      final before = _anchor(c);
      await _type(tester, '27/03/2026 00:30');
      await _submit(tester);
      expect(
        find.textContaining('That time does not exist in your time zone'),
        findsOneWidget,
      );
      expect(_anchor(c), before);
    });

    testWidgets('hostile text never throws', (tester) async {
      await _pump(tester);
      for (final t in ['', 'abc', '\n', '9' * 500, '01/11/2026 12:00:00']) {
        await _type(tester, t);
        await _submit(tester);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('travel and external changes', () {
    final saved = OffsetDateTime(DateTime.utc(2026, 10, 31, 22), 120);

    testWidgets('date and time shows the instant in the device zone', (
      tester,
    ) async {
      final c = await _pump(tester, zone: FixedOffsetTimeZone(0));
      _ctl(c).setAnchor(saved);
      _ctl(c).setMode(SquareMode.datetime);
      await tester.pump();
      expect(_text(tester), '31/10/2026 22:00');
      _ctl(c).setMode(SquareMode.dates);
      await tester.pump();
      expect(_text(tester), '01/11/2026');
    });

    testWidgets('leaving the field untouched keeps the saved offset', (
      tester,
    ) async {
      final c = await _pump(tester, zone: FixedOffsetTimeZone(0));
      _ctl(c).setAnchor(saved);
      _ctl(c).setMode(SquareMode.datetime);
      await tester.pump();
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(_anchor(c), saved);
    });

    testWidgets('another change updates the text, unless mid-edit', (
      tester,
    ) async {
      final c = await _pump(tester);
      _ctl(c).setAnchor(OffsetDateTime(DateTime.utc(2026, 4, 14, 22), 120));
      await tester.pump();
      expect(_text(tester), '15/04/2026');
      await _type(tester, '16/0');
      _ctl(c).setAnchor(OffsetDateTime(DateTime.utc(2027, 1, 1), 0));
      await tester.pump();
      expect(_text(tester), '16/0');
    });

    testWidgets('a mode switch keeps the anchor and re-formats it', (
      tester,
    ) async {
      final c = await _pump(tester);
      await _type(tester, '15/04/2026');
      await _submit(tester);
      final typed = _anchor(c);
      _ctl(c).setMode(SquareMode.datetime);
      await tester.pump();
      expect(_text(tester), '15/04/2026 00:00');
      _ctl(c).setMode(SquareMode.numbers);
      await tester.pump();
      _ctl(c).setMode(SquareMode.dates);
      await tester.pump();
      expect(_text(tester), '15/04/2026');
      expect(_anchor(c), typed);
    });
  });

  group('the picker', () {
    testWidgets('dates: a chosen day commits and no time picker follows', (
      tester,
    ) async {
      final c = await _pump(tester);
      await tester.tap(_fieldIcon);
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.firstDate, DateTime(1));
      expect(dialog.lastDate, DateTime(9999, 12, 31));
      expect(dialog.initialDate, DateTime(2026, 11));
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(_anchor(c).wallClock, DateTime.utc(2026, 11, 15));
      expect(_text(tester), '15/11/2026');
    });

    testWidgets('date and time: the day, then the time, in 24-hour', (
      tester,
    ) async {
      final c = await _pump(tester, mode: SquareMode.datetime);
      await tester.tap(_fieldIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('AM'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(_anchor(c).instant, DateTime.utc(2026, 11, 14, 22));
      expect(_text(tester), '15/11/2026 00:00');
    });

    testWidgets('cancelling changes nothing', (tester) async {
      final c = await _pump(tester);
      final before = _anchor(c);
      await tester.tap(_fieldIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_anchor(c), before);
    });
  });

  group('layout', () {
    testWidgets('desktop: 210 wide, the button beside the field, drawn '
        'boxes aligned', (tester) async {
      await _pump(tester);
      expect(
        tester
            .widget<ZodiannTextField>(find.byType(ZodiannTextField))
            .inputWidth,
        210,
      );
      final box = tester.getRect(find.byKey(ZodiannTextField.inputBoxKey));
      final button = tester.getRect(find.byType(ZodiannButton));
      expect(button.left, greaterThanOrEqualTo(box.right));
      expect(button.center.dy, box.center.dy);
    });

    testWidgets('tablet: 190 wide', (tester) async {
      await _pump(tester, size: const Size(900, 800));
      expect(
        tester
            .widget<ZodiannTextField>(find.byType(ZodiannTextField))
            .inputWidth,
        190,
      );
    });

    testWidgets('phone: the input takes the rest of the row', (tester) async {
      await _pump(tester, size: const Size(390, 800));
      expect(
        tester
            .widget<ZodiannTextField>(find.byType(ZodiannTextField))
            .inputWidth,
        isNull,
      );
      final box = tester.getRect(find.byKey(ZodiannTextField.inputBoxKey));
      final button = tester.getRect(find.byType(ZodiannButton));
      expect(button.left, greaterThanOrEqualTo(box.right));
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text on a phone: the button goes under the field, the '
        'focus stays', (tester) async {
      final scale = ValueNotifier<double>(1);
      addTearDown(scale.dispose);
      await _pump(
        tester,
        size: const Size(390, 800),
        wrap: (field) => ValueListenableBuilder<double>(
          valueListenable: scale,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(value)),
            child: field,
          ),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '15/0');
      final before = tester.state(find.byType(EditableText));
      scale.value = 2;
      await tester.pump();
      final field = tester.getRect(find.byType(ZodiannTextField));
      final button = tester.getRect(find.byType(ZodiannButton));
      expect(button.top, greaterThanOrEqualTo(field.bottom));
      expect(
        identical(tester.state(find.byType(EditableText)), before),
        isTrue,
      );
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(_text(tester), '15/0');
      expect(tester.takeException(), isNull);
    });
  });

  group('accessibility', () {
    testWidgets('the calendar is an action on the labelled field, and the '
        'shortcut is a button', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Anchor'))
          .getSemanticsData();
      expect(
        [
          for (final id in data.customSemanticsActionIds!)
            CustomSemanticsAction.getAction(id)!.label,
        ],
        ['Open the calendar'],
      );
      expect(
        tester.getSemantics(find.text('Anchor to today')),
        matchesSemantics(
          label: 'Anchor to today',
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

  group('rebuilds and ARCH-3', () {
    testWidgets('a size or selection change does not rebuild the field', (
      tester,
    ) async {
      final c = await _pump(tester);
      final before = tester.widget<ZodiannTextField>(
        find.byType(ZodiannTextField),
      );
      _ctl(c).setSize(21);
      _ctl(c).select(300);
      await tester.pump();
      expect(
        identical(
          tester.widget<ZodiannTextField>(find.byType(ZodiannTextField)),
          before,
        ),
        isTrue,
      );
    });

    testWidgets('one scope, and only the three declared providers', (
      tester,
    ) async {
      final seen = <Object>[];
      await _pump(tester, observers: [_Recorder(seen)]);
      expect(find.byType(ProviderScope), findsOneWidget);
      expect(seen.toSet(), {
        squareStateProvider,
        squareDefaultsProvider,
        squareRestoreProvider,
        squareClockProvider,
        squareTimeZoneProvider,
      });
    });

    testWidgets('a language change re-formats the text', (tester) async {
      final locale = ValueNotifier<Locale>(const Locale('en'));
      addTearDown(locale.dispose);
      await _pump(
        tester,
        wrap: (field) => ValueListenableBuilder<Locale>(
          valueListenable: locale,
          builder: (context, value, _) => Localizations.override(
            context: context,
            locale: value,
            child: field,
          ),
        ),
      );
      expect(_text(tester), '01/11/2026');
      locale.value = const Locale('he');
      await tester.pump();
      expect(_text(tester), '1.11.2026');
    });

    testWidgets('the picker opens with a date clamped to the pickable years', (
      tester,
    ) async {
      final c = await _pump(
        tester,
        mode: SquareMode.datetime,
        zone: FixedOffsetTimeZone(0),
      );
      _ctl(c).setAnchor(OffsetDateTime(DateTime.utc(10000, 1, 1, 4, 59), 0));
      await tester.pump();
      await tester.tap(_fieldIcon);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DatePickerDialog>(find.byType(DatePickerDialog))
            .initialDate,
        DateTime(9999, 12, 31),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
