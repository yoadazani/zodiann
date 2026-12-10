import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:shared_ui/shared_ui.dart';

import '../support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

OffsetDateTime _day(int year, int month, int day) =>
    anchorAtLocalMidnight(year, month, day, _zone);

/// The summary under a host on 9 Nov 2026, with the anchor at [anchor].
Future<SquareController> _pump(
  WidgetTester tester, {
  required OffsetDateTime anchor,
  Locale locale = const Locale('en'),
  Widget child = const SquareTodaySummary(),
}) async {
  await pumpSquare(
    tester,
    SquareTodayHost(child: child),
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(SquareTodayHost)),
  ).read(squareStateProvider.notifier);
  controller.setAnchor(anchor);
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('shows the tag and the cell number', (tester) async {
    await _pump(tester, anchor: _day(2026, 4, 15));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Cell 209'), findsOneWidget);
    expect(
      tester.widget<ZodiannTag>(find.byType(ZodiannTag)).variant,
      ZodiannTagVariant.today,
    );
  });

  testWidgets('shows a number beyond the square', (tester) async {
    final controller = await _pump(tester, anchor: _day(2026, 4, 15));
    controller.setSize(9);
    await tester.pump();
    expect(find.text('Cell 209'), findsOneWidget);
  });

  testWidgets('groups a large number', (tester) async {
    await _pump(tester, anchor: _day(2024, 2, 14));
    expect(find.text('Cell 1,000'), findsOneWidget);
  });

  testWidgets('follows the anchor and the mode', (tester) async {
    final controller = await _pump(tester, anchor: _day(2026, 11, 1));
    expect(find.text('Cell 9'), findsOneWidget);
    controller.setMode(SquareMode.numbers);
    await tester.pump();
    expect(find.byType(ZodiannTag), findsNothing);
    expect(tester.getSize(find.byType(SquareTodaySummary)), Size.zero);
    controller.setMode(SquareMode.dates);
    await tester.pump();
    expect(find.text('Cell 9'), findsOneWidget);
  });

  testWidgets('shows nothing before the anchor', (tester) async {
    await _pump(tester, anchor: _day(2026, 12, 1));
    expect(find.byType(ZodiannTag), findsNothing);
    expect(tester.getSize(find.byType(SquareTodaySummary)), Size.zero);
  });

  testWidgets('is Hebrew in Hebrew', (tester) async {
    await _pump(tester, anchor: _day(2026, 4, 15), locale: const Locale('he'));
    expect(find.text('היום'), findsOneWidget);
    expect(find.text('תא 209'), findsOneWidget);
  });

  testWidgets('fits a narrow phone at double text size', (tester) async {
    await _pump(
      tester,
      anchor: _day(2026, 4, 15),
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: const SizedBox(width: 140, child: SquareTodaySummary()),
        ),
      ),
    );
    expect(find.text('Cell 209'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('feeds the canvas one repaint per change', (tester) async {
    final clock = FakeClock(DateTime.utc(2026, 11, 9, 21, 59));
    final anchor = _day(2026, 11, 9);
    var builds = 0;
    await pumpSquare(
      tester,
      SquareTodayHost(
        child: Builder(
          builder: (context) => ValueListenableBuilder<int?>(
            valueListenable: SquareTodayHost.of(context),
            builder: (_, today, _) {
              builds++;
              return SquareCanvas(
                mode: SquareMode.dates,
                side: 9,
                anchor: anchor,
                stepHours: squareStepHours,
                zone: _zone,
                cellSize: 40,
                todayCell: today,
              );
            },
          ),
        ),
      ),
      overrides: squareOverrides(clock, zone: _zone),
    );
    ProviderScope.containerOf(tester.element(find.byType(SquareTodayHost)))
        .read(squareStateProvider.notifier)
        .setAnchor(anchor);
    await tester.pumpAndSettle();

    SquarePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(SquareCanvas),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as SquarePainter;

    final before = painter();
    expect(before.todayCell, 1);
    builds = 0;

    clock.now = clock.now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(painter().todayCell, 2);
    expect(builds, 1);
    expect(identical(painter().labels, before.labels), isTrue);

    clock.now = clock.now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(builds, 1);
  });
}
