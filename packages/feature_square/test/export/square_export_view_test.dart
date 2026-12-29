import 'dart:io';

import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show CompassDirection, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _he = Locale('he');

Future<void> _pump(
  WidgetTester tester, {
  SquareMode mode = SquareMode.numbers,
  int size = 17,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.dark,
}) async {
  final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
  await pumpSquare(
    tester,
    const SquareExportView(),
    size: const Size(4000, 4000),
    locale: locale,
    themeMode: themeMode,
    overrides: [
      ...squareOverrides(clock),
      squareDefaultsProvider.overrideWithValue(
        SquareDefaults(mode: mode, size: 9, stepHours: 4),
      ),
    ],
  );
  if (size != 9) {
    ProviderScope.containerOf(tester.element(find.byType(SquareExportView)))
        .read(squareStateProvider.notifier)
        .setSize(size);
  }
  await tester.pumpAndSettle();
}

double _gridSize(SquareMode mode, int size) => SquareGridGeometry(
  side: size,
  cellSize: squareExportCellSize(mode),
).gridSize;

void main() {
  setUpAll(loadCellFonts);

  test('the export cell size is the live tablet size of each mode', () {
    expect(squareExportCellSize(SquareMode.numbers), 52);
    expect(squareExportCellSize(SquareMode.dates), 52);
    expect(squareExportCellSize(SquareMode.datetime), 58);
  });

  test('the export size is pinned from the grid geometry', () {
    for (final mode in SquareMode.values) {
      for (final side in [3, 17, 61]) {
        final grid = _gridSize(mode, side);
        final width = grid + 2 * 24 + 2 * ZodiannSize.squareAxisBand;
        final size = squareExportSize(mode, side);
        expect(size.width, width < 720 ? 720 : width, reason: '$mode $side');
        expect(
          size.height,
          grid +
              2 * ZodiannSize.squareAxisBand +
              2 * 24 +
              squareExportLegendHeight,
          reason: '$mode $side',
        );
      }
    }
  });

  testWidgets('has nothing interactive', (tester) async {
    await _pump(tester);
    final view = find.byType(SquareExportView);
    for (final type in [RawGestureDetector, GestureDetector, Focus, Listener]) {
      expect(
        find.descendant(of: view, matching: find.byType(type)),
        findsNothing,
        reason: '$type',
      );
    }
    expect(
      find.descendant(of: view, matching: find.byType(Scrollable)),
      findsNothing,
    );
    final canvas = tester.widget<SquareCanvas>(find.byType(SquareCanvas));
    expect(canvas.semantics, isNull);
    expect(canvas.onCellTap, isNull);
    expect(canvas.focusedCell, isNull);
  });

  testWidgets('a default SquareBoard is still interactive', (tester) async {
    await pumpSquare(
      tester,
      const SquareTodayHost(child: SquareBoard(cellSize: 40)),
    );
    expect(find.byKey(const Key('square-focus')), findsOneWidget);
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).onCellTap,
      isNotNull,
    );
  });

  testWidgets('draws the whole 61 x 61 grid inside the axis frame', (
    tester,
  ) async {
    await _pump(tester, size: 61);
    final board = tester.getSize(find.byType(SquareBoard));
    expect(board, Size.square(_gridSize(SquareMode.numbers, 61)));
    expect(find.byType(SquareAxisFrame), findsOneWidget);
    expect(
      tester.getSize(find.byType(SquareExportView)),
      squareExportSize(SquareMode.numbers, 61),
    );
  });

  testWidgets('a 3 x 3 square is centred in the minimum width', (tester) async {
    await _pump(tester, size: 3);
    expect(tester.getSize(find.byType(SquareExportView)).width, 720);
    expect(tester.getCenter(find.byType(SquareBoard)).dx, 360);
  });

  testWidgets('the sizes of the three modes are the ones announced', (
    tester,
  ) async {
    for (final mode in SquareMode.values) {
      await _pump(tester, mode: mode, size: 9);
      expect(
        tester.getSize(find.byType(SquareExportView)),
        squareExportSize(mode, 9),
        reason: '$mode',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('keeps the selected cell and draws no focus ring', (
    tester,
  ) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SquareExportView)),
    );
    container.read(squareStateProvider.notifier).select(5);
    await tester.pump();
    final canvas = tester.widget<SquareCanvas>(find.byType(SquareCanvas));
    expect(canvas.selectedCell, 5);
    expect(canvas.focusedCell, isNull);
  });

  testWidgets('follows the theme it is given', (tester) async {
    await _pump(tester);
    var box = tester.widget<ColoredBox>(
      find.byKey(const Key('square-export-surface')),
    );
    expect(
      box.color,
      ZodiannTheme.graphite.extension<ZodiannSurfaces>()!.surface,
    );
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, themeMode: ThemeMode.light);
    box = tester.widget<ColoredBox>(
      find.byKey(const Key('square-export-surface')),
    );
    expect(
      box.color,
      ZodiannTheme.porcelain.extension<ZodiannSurfaces>()!.surface,
    );
  });

  for (final locale in [const Locale('en'), _he]) {
    testWidgets('the legend fits its slot in ${locale.languageCode}', (
      tester,
    ) async {
      await _pump(tester, size: 3, mode: SquareMode.datetime, locale: locale);
      final legend = tester.getSize(find.byType(SquareLegend));
      expect(legend.height, lessThanOrEqualTo(squareExportLegendHeight));
    });
  }

  testWidgets('Hebrew: the legend reads right to left, the grid does not', (
    tester,
  ) async {
    await _pump(tester, size: 3, locale: _he);
    final first = tester.getTopLeft(
      find.byKey(const ValueKey('square-legend-axis')),
    );
    final second = tester.getTopLeft(
      find.byKey(const ValueKey('square-legend-diagonal')),
    );
    expect(first.dx, greaterThan(second.dx));
    // The compass labels stay west on the left and east on the right (L-6).
    final west = tester.getCenter(
      find.byKey(const ValueKey(CompassDirection.west)),
    );
    final east = tester.getCenter(
      find.byKey(const ValueKey(CompassDirection.east)),
    );
    expect(west.dx, lessThan(east.dx));
  });

  test('the export view names no colour of its own', () {
    final source = File('lib/src/export/square_export_view.dart')
        .readAsStringSync();
    expect(source, isNot(contains('Color(0x')));
    expect(source, isNot(contains('Colors.')));
  });
}
