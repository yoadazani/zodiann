// ZOD-WHL-025: what the assembled screen keeps and does across layouts,
// languages, text sizes and gestures.
import 'package:astro_core/astro_core.dart'
    show Body, Crossing, CrossingQuerySuccess;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:feature_wheel/src/readout/pointer_chip.dart' show PointerChip;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/crossing_run_fakes.dart' show searchOf;
import 'support/drag_harness.dart' show dragThrough, drawnGeometry;
import 'support/screen_harness.dart';

Crossing _row(int i) => Crossing(
  timeUtc: DateTime.utc(2026, 1, 1, 5, 36).add(Duration(days: i)),
  body: i.isEven ? Body.sun : Body.mercury,
  degree: i * 3,
  retrograde: false,
);

String _date(int i) {
  final at = _row(i).timeUtc;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(at.day)}/${two(at.month)}/${at.year}';
}

/// A search that answers with 100 rows and counts its questions.
final class _CountingSearch {
  int calls = 0;

  Future<CrossingQuerySuccess> call(Object query) async {
    calls++;
    return CrossingQuerySuccess(
      rows: [for (var i = 0; i < 100; i++) _row(i)],
      total: 100,
    );
  }
}

// The chips drawn, not the invisible one that holds the row's height (it has
// no key; each real chip is keyed by its body).
final Finder _shownChips = find.byWidgetPredicate(
  (widget) => widget is PointerChip && widget.key != null,
);

ScrollPosition _page(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

Finder _rowText(int i) => find.descendant(
  of: find.byType(WheelCrossingResults),
  matching: find.textContaining(_date(i), findRichText: true),
);

void main() {
  group('state across a layout change', () {
    testWidgets('keeps the typed date, the results and playback', (
      tester,
    ) async {
      final search = _CountingSearch();
      await pumpWheelScreen(tester, search: searchOf((q) => search.call(q)));
      await tester.pump();
      final field = find.descendant(
        of: find.byType(WheelTimeField),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, '09/11/2026 1');
      screenContainer(tester).read(wheelStateProvider.notifier).play();
      await tester.pump();
      expect(search.calls, 1);
      expect(_rowText(0), findsOneWidget);

      for (final width in [834.0, 1440.0, 390.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pump();
        expect(
          tester.widget<EditableText>(field).controller.text,
          '09/11/2026 1',
          reason: '$width',
        );
        expect(
          screenContainer(tester).read(wheelStateProvider).playing,
          isTrue,
          reason: '$width',
        );
        expect(search.calls, 1, reason: 'no second query at $width');
        expect(_rowText(0), findsOneWidget, reason: '$width');
      }
      screenContainer(tester).read(wheelStateProvider.notifier).pause();
      await tester.pump();
    });
  });

  group('Hebrew', () {
    testWidgets('the wheel panel is at the start (right) and nothing mirrors', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: const Size(1440, 1000),
        locale: const Locale('he'),
      );
      final wheel = tester.getRect(panelAround(find.byType(WheelDragModeBar)));
      final end = tester.getRect(
        find.byKey(const ValueKey('wheel-end-column')),
      );
      expect(wheel.left, greaterThan(end.left));
      expect(wheel.right, 1440 - 24);
      final canvas = find.byType(WheelCanvas);
      final paint = find
          .descendant(of: canvas, matching: find.byType(CustomPaint))
          .first;
      expect(
        Directionality.of(tester.element(paint)),
        TextDirection.ltr,
        reason: 'the drawing never mirrors (L-6)',
      );
    });

    testWidgets('the tablet readout column is at the end (left) side', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: const Size(834, 900),
        locale: const Locale('he'),
      );
      final column = tester.getRect(
        find.byKey(const ValueKey('wheel-readout-column')),
      );
      final canvas = tester.getRect(find.byType(WheelCanvas));
      expect(column.left, lessThan(canvas.left));
      expect(column.width, 250);
    });

    testWidgets('the phone stack has no overflow', (tester) async {
      await pumpWheelScreen(
        tester,
        size: const Size(390, 844),
        locale: const Locale('he'),
      );
      expect(horizontalScrollables(), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('large text', () {
    testWidgets('320 wide at 2.0 scale: no overflow, no sideways scroll', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(320, 800), textScale: 2);
      expect(horizontalScrollables(), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('gestures in the scrolling phone page', () {
    testWidgets('a drag on the disc turns the wheel and does not scroll', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(390, 844));
      final geometry = drawnGeometry(
        tester,
        proportions: WheelProportions.compact,
      );
      final before = screenContainer(tester)
          .read(wheelStateProvider)
          .pointerLongitude;
      await dragThrough(tester, geometry, 0, [20, 40, 60]);
      expect(
        screenContainer(tester).read(wheelStateProvider).pointerLongitude,
        isNot(before),
      );
      expect(_page(tester).pixels, 0);
    });

    testWidgets('a drag from above the disc scrolls the page', (tester) async {
      await pumpWheelScreen(tester, size: const Size(390, 844));
      final canvas = tester.getRect(find.byType(WheelCanvas));
      // The stage's 12 px top padding is outside the drag surface.
      final start = Offset(canvas.center.dx, canvas.top - 6);
      expect(canvas.contains(start), isFalse);
      final before = screenContainer(tester)
          .read(wheelStateProvider)
          .pointerLongitude;
      await tester.dragFrom(start, const Offset(0, -150));
      await tester.pump();
      expect(_page(tester).pixels, greaterThan(0));
      expect(
        screenContainer(tester).read(wheelStateProvider).pointerLongitude,
        before,
      );
    });
  });

  // On the phone the chip row went empty after a drag and the owner asked
  // whether that was a fault. It is WH-7: the row lists the bodies within 3
  // degrees of the fixed pointer, so it is empty where none is, and it keeps
  // one chip's height so nothing below moves.
  group('the bodies under the pointer follow a drag (WH-7)', () {
    testWidgets('the chip goes when no body is near and returns with it', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(390, 844));
      final geometry = drawnGeometry(
        tester,
        proportions: WheelProportions.compact,
      );
      final state = screenContainer(tester);
      final start = state.read(wheelStateProvider).pointerLongitude;
      expect(_shownChips, findsWidgets);
      final heightWith = tester
          .getSize(find.byType(UnderPointerReadout))
          .height;
      final timeTop = tester.getTopLeft(find.byType(WheelTimeField)).dy;

      // Away from every body (the fake port spaces them 10 degrees apart, so 5 is midway).
      await dragThrough(tester, geometry, 0, [2, 5]);
      final away = state.read(wheelStateProvider).pointerLongitude;
      expect(away, isNot(start));
      expect(_shownChips, findsNothing);
      expect(
        tester.getSize(find.byType(UnderPointerReadout)).height,
        heightWith,
        reason: 'the empty row keeps a chip height',
      );
      expect(tester.getTopLeft(find.byType(WheelTimeField)).dy, timeTop);

      // Back to where it began: the chip returns.
      await dragThrough(tester, geometry, 5, [2, 0]);
      expect(state.read(wheelStateProvider).pointerLongitude, start);
      expect(_shownChips, findsWidgets);
    });
  });

  group('tapping a crossing row (ZOD-WHL-022)', () {
    testWidgets('sets the time and scrolls the wheel under the top bar', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: const Size(390, 844),
        search: searchOf(
          (_) async => CrossingQuerySuccess(
            rows: [for (var i = 0; i < 100; i++) _row(i)],
            total: 100,
          ),
        ),
      );
      await tester.pump();
      _page(tester).jumpTo(_page(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      final target = _rowText(3);
      expect(target, findsOneWidget);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(
        screenContainer(tester).read(wheelStateProvider).moment,
        _row(3).timeUtc,
      );
      final wheel = tester.getRect(panelAround(find.byType(WheelDragModeBar)));
      expect(wheel.top, closeTo(shellTopPadding, 1));
    });
  });
}
