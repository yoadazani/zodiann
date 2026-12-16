// ZOD-NFR-003 and ZOD-NFR-005: the harness opens the square the way the phone
// tests need it, and every timed event changes what it is meant to change.
import 'package:astro_mobile/src/app.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:shared_ui/shared_ui.dart' show ZodiannTopBar;

// Without the real faces every glyph is one em wide, and the controls' labels
// overflow a phone.
import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';
import '../../integration_test/support/square_load.dart';

/// A phone's view, a fixed clock and zone.
Future<void> _start(
  WidgetTester tester, {
  SquareMode? mode,
  int? side,
  Key? key,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: key,
      overrides: squareOverrides(
        base: [
          squareClockProvider.overrideWithValue(
            () => DateTime.utc(2026, 11, 9, 12),
          ),
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        ],
        mode: mode,
        side: side,
      ),
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('opens the square, not the wheel', (tester) async {
    await _start(tester);
    expect(find.byType(SquareScreen), findsOneWidget);
    expect(find.byType(WheelScreen), findsNothing);
  });

  for (final mode in SquareMode.values) {
    testWidgets('starts at 61 x 61 in ${mode.name}', (tester) async {
      await _start(tester, mode: mode, side: 61);
      final inputs = readSquareInputs(tester);
      expect(inputs.side, 61);
      expect(inputs.mode, mode);
    });
  }

  testWidgets('a second start after unmounting is a fresh canvas', (
    tester,
  ) async {
    await _start(tester, mode: SquareMode.dates, side: 61, key: UniqueKey());
    final first = tester.state(find.byType(SquareCanvas));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _start(tester, mode: SquareMode.dates, side: 61, key: UniqueKey());
    expect(tester.state(find.byType(SquareCanvas)), isNot(same(first)));
  });

  group('every timed event changes what it is meant to change', () {
    testWidgets('a mode tap changes only the mode', (tester) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      final before = readSquareInputs(tester);
      final point = await bringIntoView(
        tester,
        modeSegment(tester, SquareMode.datetime),
      );
      await tester.tapAt(point);
      await tester.pump();
      final after = readSquareInputs(tester);
      expect(after.mode, SquareMode.datetime);
      expect(after.side, before.side);
      expect(after.anchor, before.anchor);
    });

    testWidgets('a preset tap changes the side', (tester) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      final point = await bringIntoView(tester, sizePreset(21));
      await tester.tapAt(point);
      await tester.pump();
      expect(readSquareInputs(tester).side, 21);
    });

    testWidgets('a cell tap changes only the selected cell', (tester) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      final before = readSquareInputs(tester);
      await tester.tapAt(await cellPoint(tester, 2));
      await tester.pump();
      final after = readSquareInputs(tester);
      expect(after.selectedCell, 2);
      expect(after.selectedCell, isNot(before.selectedCell));
      expect(after.mode, before.mode);
      expect(after.side, before.side);
      expect(after.anchor, before.anchor);
      expect(after.cellSize, before.cellSize);
    });

    testWidgets('the anchor shortcut changes the anchor after setup', (
      tester,
    ) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      final today = readSquareInputs(tester).anchor;
      await setUpSquare(tester, anchorDaysBack: 1);
      final moved = readSquareInputs(tester).anchor;
      expect(moved, isNot(today));
      final point = await bringIntoView(tester, anchorShortcut(tester));
      await tester.tapAt(point);
      await tester.pump();
      expect(readSquareInputs(tester).anchor, today);
    });

    testWidgets('"Show up to today" takes a far anchor to 61 x 61', (
      tester,
    ) async {
      await _start(tester, mode: SquareMode.dates, side: 17);
      await setUpSquare(tester, anchorDaysBack: 4000);
      expect(readSquareInputs(tester).side, 17);
      final point = await bringIntoView(tester, showTodayButton(tester));
      await tester.tapAt(point);
      await tester.pump();
      expect(readSquareInputs(tester).side, 61);
    });

    testWidgets('numbers: a typed count commits when the field is left', (
      tester,
    ) async {
      await _start(tester, mode: SquareMode.numbers, side: 17);
      await setUpSquare(tester, customSize: true);
      await tester.tapAt(await bringIntoView(tester, cellsField()));
      await tester.pump(const Duration(milliseconds: 300));
      typeInto(tester, cellsField(), '3721');
      final point = await bringIntoView(
        tester,
        find.byType(SquareCellsSummary),
      );
      await tester.tapAt(point);
      await tester.pump();
      expect(readSquareInputs(tester).side, 61);
    });
  });

  group('the points the events tap are on screen', () {
    testWidgets('a cell is below the top bar and inside the view', (
      tester,
    ) async {
      await _start(tester, mode: SquareMode.datetime, side: 61);
      final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;
      for (final cell in [2, 3, 100, 3000]) {
        final point = await cellPoint(tester, cell);
        expect(point.dy, greaterThan(bar), reason: 'cell $cell');
        expect(point.dy, lessThan(view.height), reason: 'cell $cell');
        expect(point.dx, inInclusiveRange(0, view.width), reason: 'cell $cell');
      }
    });

    testWidgets('a control is below the top bar after the page has scrolled', (
      tester,
    ) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      await cellPoint(tester, 3000); // scrolls the page far down
      final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
      final point = await bringIntoView(tester, sizePreset(21));
      expect(point.dy, greaterThan(bar));
    });
  });

  group('the layout checks agree with the sizer at every width', () {
    for (final mode in SquareMode.values) {
      testWidgets('61 x 61 always scrolls in ${mode.name}', (tester) async {
        await _start(tester, mode: mode, side: 61);
        for (var w = 320.0; w <= 1400; w += 40) {
          tester.view.physicalSize = Size(w, 844);
          await tester.pump();
          expectScrollsAsSized(tester, viewWidth: w);
          expect(horizontalScroll(tester).maxScrollExtent, greaterThan(0));
        }
      });

      testWidgets('17 x 17 scrolls exactly when sized to in ${mode.name}', (
        tester,
      ) async {
        await _start(tester, mode: mode, side: 17);
        final scrolled = <bool>{};
        for (var w = 320.0; w <= 1400; w += 40) {
          tester.view.physicalSize = Size(w, 844);
          await tester.pump();
          expectScrollsAsSized(tester, viewWidth: w);
          scrolled.add(horizontalScroll(tester).maxScrollExtent > 0);
        }
        // The check means something only if both cases were seen.
        expect(scrolled, {true, false});
      });
    }

    testWidgets('a drag outside the square moves nothing', (tester) async {
      await _start(tester, mode: SquareMode.dates, side: 61);
      await dragOutsideSquare(tester);
    });
  });
}
