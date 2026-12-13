import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:shared_ui/shared_ui.dart';

import 'support/square_harness.dart';

/// 2026-11-01T10:20:30Z; with the +02:00 zone today is 1 Nov 2026.
DateTime _t0() => DateTime.utc(2026, 11, 1, 10, 20, 30);

final FixedOffsetTimeZone _zone = FixedOffsetTimeZone(120);

late FakeClock _clock;

OffsetDateTime _daysBefore(int days) {
  final d = DateTime.utc(2026, 11, 1).subtract(Duration(days: days));
  return anchorAtLocalMidnight(d.year, d.month, d.day, _zone);
}

const String _anchorAfterEn =
    'The anchor is after today, so there is no today cell to show. '
    'Move the anchor back to see today.';
const String _tooFarEn =
    'Today is more than 3,721 cells from the anchor. '
    'The square stopped at the largest size, 61 × 61.';

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  SquareMode mode = SquareMode.dates,
  OffsetDateTime? anchor,
  Locale locale = const Locale('en'),
  Size size = const Size(1280, 800),
  ValueChanged<int>? onReveal,
  Widget Function(Widget button)? wrap,
}) async {
  _clock = FakeClock(_t0());
  final button = SquareShowTodayButton(onReveal: onReveal);
  await pumpSquare(
    tester,
    wrap == null ? button : wrap(button),
    overrides: squareOverrides(_clock),
    locale: locale,
    size: size,
  );
  final c = ProviderScope.containerOf(
    tester.element(find.byType(SquareShowTodayButton)),
  );
  final n = c.read(squareStateProvider.notifier);
  if (mode != SquareMode.dates) n.setMode(mode);
  if (anchor != null) n.setAnchor(anchor);
  await tester.pump();
  return c;
}

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byType(ZodiannButton));
  await tester.pump();
}

Finder _banner() => find.byType(ZodiannBanner);

void main() {
  group('label and visibility', () {
    testWidgets('dates mode: "Show up to today"', (tester) async {
      await _pump(tester);
      expect(find.text('Show up to today'), findsOneWidget);
    });

    testWidgets('date and time mode: "Show up to now"', (tester) async {
      await _pump(tester, mode: SquareMode.datetime);
      expect(find.text('Show up to now'), findsOneWidget);
    });

    testWidgets('Hebrew labels', (tester) async {
      final c = await _pump(tester, locale: const Locale('he'));
      expect(find.text('הצגה עד היום'), findsOneWidget);
      c.read(squareStateProvider.notifier).setMode(SquareMode.datetime);
      await tester.pump();
      expect(find.text('הצגה עד עכשיו'), findsOneWidget);
    });

    testWidgets('numbers mode shows nothing', (tester) async {
      await _pump(tester, mode: SquareMode.numbers);
      expect(find.byType(ZodiannButton), findsNothing);
      expect(_banner(), findsNothing);
    });

    testWidgets('the button keeps its content width; the banner takes the '
        'column (600 dp)', (tester) async {
      await _pump(
        tester,
        anchor: _daysBefore(-1),
        wrap: (b) => SizedBox(width: 600, child: b),
      );
      await _tap(tester);
      expect(tester.getSize(find.byType(ZodiannButton)).width, lessThan(600));
      expect(tester.getSize(_banner()).width, 600);
    });
  });

  group('criterion 1: a past anchor', () {
    testWidgets('resizes, selects, and reports the cell after the state '
        'changed; no banner', (tester) async {
      final reveals = <({int cell, int? selected, int size})>[];
      late ProviderContainer c;
      c = await _pump(
        tester,
        anchor: _daysBefore(10),
        onReveal: (cell) {
          final s = c.read(squareStateProvider);
          reveals.add((cell: cell, selected: s.pickedCell, size: s.size));
        },
      );
      await _tap(tester);
      final s = c.read(squareStateProvider);
      expect(s.size, 5);
      expect(s.customSize, isTrue);
      expect(s.pickedCell, isNull);
      expect(reveals, [(cell: 11, selected: null, size: 5)]);
      expect(_banner(), findsNothing);
    });

    testWidgets('cell 3,721 fits the largest square with no banner', (
      tester,
    ) async {
      final c = await _pump(tester, anchor: _daysBefore(3720));
      await _tap(tester);
      expect(c.read(squareStateProvider).size, 61);
      expect(c.read(squareStateProvider).pickedCell, isNull);
      expect(_banner(), findsNothing);
    });

    testWidgets('date and time mode: the block that holds now', (tester) async {
      var revealed = 0;
      final c = await _pump(
        tester,
        mode: SquareMode.datetime,
        anchor: OffsetDateTime(DateTime.utc(2026, 11, 1, 2, 20), 120),
        onReveal: (cell) => revealed = cell,
      );
      await _tap(tester);
      expect(c.read(squareStateProvider).pickedCell, isNull);
      expect(revealed, 3);
    });
  });

  group('criterion 2: a future anchor', () {
    testWidgets('shows the message, changes nothing, does not report', (
      tester,
    ) async {
      var revealed = 0;
      final c = await _pump(
        tester,
        anchor: _daysBefore(-1),
        onReveal: (_) => revealed++,
      );
      final before = c.read(squareStateProvider);
      await _tap(tester);
      expect(find.text(_anchorAfterEn), findsOneWidget);
      expect(c.read(squareStateProvider), before);
      expect(revealed, 0);
    });

    testWidgets('date and time wording', (tester) async {
      await _pump(
        tester,
        mode: SquareMode.datetime,
        anchor: OffsetDateTime(DateTime.utc(2026, 11, 2), 120),
      );
      await _tap(tester);
      expect(
        find.text(
          'The anchor is after now, so there is no current cell to show. '
          'Move the anchor back to see now.',
        ),
        findsOneWidget,
      );
    });
  });

  group('criterion 3: more than 3,721 cells away', () {
    testWidgets('caps at 61 x 61, explains it, does not report', (
      tester,
    ) async {
      var revealed = 0;
      final c = await _pump(
        tester,
        anchor: _daysBefore(5000),
        onReveal: (_) => revealed++,
      );
      await _tap(tester);
      final s = c.read(squareStateProvider);
      expect(s.size, 61);
      expect(s.customSize, isTrue);
      expect(find.text(_tooFarEn), findsOneWidget);
      expect(revealed, 0);
    });

    testWidgets('cell 3,722 shows the message', (tester) async {
      await _pump(tester, anchor: _daysBefore(3721));
      await _tap(tester);
      expect(find.text(_tooFarEn), findsOneWidget);
    });

    testWidgets('date and time wording', (tester) async {
      await _pump(
        tester,
        mode: SquareMode.datetime,
        anchor: OffsetDateTime(DateTime.utc(2020), 120),
      );
      await _tap(tester);
      expect(
        find.text(
          'Now is more than 3,721 cells from the anchor. '
          'The square stopped at the largest size, 61 × 61.',
        ),
        findsOneWidget,
      );
    });
  });

  group('the message goes away with the state it described', () {
    testWidgets('a change of mode, anchor or size hides it', (tester) async {
      final c = await _pump(tester, anchor: _daysBefore(-1));
      final n = c.read(squareStateProvider.notifier);
      for (final change in <void Function()>[
        () => n.setSize(9),
        () => n.setAnchor(_daysBefore(-2)),
        () => n.setMode(SquareMode.datetime),
      ]) {
        n.setMode(SquareMode.dates);
        n.setAnchor(_daysBefore(-1));
        await tester.pump();
        await _tap(tester);
        expect(_banner(), findsOneWidget);
        change();
        await tester.pump();
        expect(_banner(), findsNothing);
      }
    });

    testWidgets('a hidden message does not come back when the state returns '
        'to what it described', (tester) async {
      final c = await _pump(tester, anchor: _daysBefore(-1));
      final n = c.read(squareStateProvider.notifier);
      await _tap(tester);
      expect(_banner(), findsOneWidget);

      n.setSize(21);
      await tester.pump();
      expect(_banner(), findsNothing);
      n.setSize(17);
      await tester.pump();
      expect(_banner(), findsNothing, reason: 'size round trip');

      await _tap(tester);
      expect(_banner(), findsOneWidget);
      n.setMode(SquareMode.datetime);
      await tester.pump();
      n.setMode(SquareMode.dates);
      await tester.pump();
      expect(_banner(), findsNothing, reason: 'mode round trip');

      await _tap(tester);
      expect(_banner(), findsOneWidget);
      n.setAnchor(_daysBefore(-2));
      await tester.pump();
      n.setAnchor(_daysBefore(-1));
      await tester.pump();
      expect(_banner(), findsNothing, reason: 'anchor round trip');
    });

    testWidgets('the cap message does not return when the user picks the '
        'largest size themselves', (tester) async {
      final c = await _pump(tester, anchor: _daysBefore(5000));
      final n = c.read(squareStateProvider.notifier);
      await _tap(tester);
      expect(find.text(_tooFarEn), findsOneWidget);
      n.setSize(17);
      await tester.pump();
      n.setCustomCells(3721);
      await tester.pump();
      expect(c.read(squareStateProvider).size, 61);
      expect(find.text(_tooFarEn), findsNothing);
    });

    testWidgets('a second press after fixing the anchor clears it', (
      tester,
    ) async {
      final c = await _pump(tester, anchor: _daysBefore(-1));
      await _tap(tester);
      expect(_banner(), findsOneWidget);
      c.read(squareStateProvider.notifier).setAnchor(_daysBefore(3));
      await tester.pump();
      await _tap(tester);
      expect(_banner(), findsNothing);
      expect(c.read(squareStateProvider).pickedCell, isNull);
    });

    testWidgets('accepted: the clock passing the anchor leaves the banner '
        'until the next press', (tester) async {
      final c = await _pump(tester, anchor: _daysBefore(-1));
      await _tap(tester);
      _clock.now = DateTime.utc(2026, 11, 2, 12);
      await tester.pump();
      expect(_banner(), findsOneWidget);
      await _tap(tester);
      expect(_banner(), findsNothing);
      expect(c.read(squareStateProvider).pickedCell, isNull);
    });
  });

  group('semantics', () {
    testWidgets('the button is labelled; the banner is a live region', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, anchor: _daysBefore(-1));
      expect(find.bySemanticsLabel('Show up to today'), findsOneWidget);
      await _tap(tester);
      final data = tester.getSemantics(_banner()).getSemanticsData();
      expect(data.label, _anchorAfterEn);
      expect(data.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });
  });

  group('Hebrew', () {
    testWidgets('the messages are in Hebrew and the numerals keep their '
        'order', (tester) async {
      await _pump(
        tester,
        locale: const Locale('he'),
        anchor: _daysBefore(5000),
      );
      await _tap(tester);
      expect(
        find.text(
          'היום נמצא במרחק של יותר מ־3,721 תאים מהעוגן. '
          'הריבוע נעצר בגודל הגדול ביותר, 61 × 61.',
        ),
        findsOneWidget,
      );
    });
  });

  group('narrow and large text', () {
    testWidgets('320 dp at text scale 2.0: no overflow, the banner wraps', (
      tester,
    ) async {
      await _pump(
        tester,
        anchor: _daysBefore(5000),
        size: const Size(320, 800),
        wrap: (b) => Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: SizedBox(width: 320, child: b),
          ),
        ),
      );
      await _tap(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_banner()).width, 320);
      expect(tester.getSize(_banner()).height, greaterThan(100));
    });
  });
}
