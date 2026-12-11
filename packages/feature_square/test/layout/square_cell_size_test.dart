import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_ui/shared_ui.dart' show ZodiannBreakpoint;

SquareCellSizing _size(
  SquareMode mode,
  int side,
  double width, [
  ZodiannBreakpoint breakpoint = ZodiannBreakpoint.desktop,
]) => squareCellSizing(
  mode: mode,
  side: side,
  breakpoint: breakpoint,
  availableWidth: width,
);

void main() {
  const table = {
    SquareMode.numbers: (desktop: 50.0, tablet: 52.0, phone: 38.0, min: 30.0),
    SquareMode.dates: (desktop: 52.0, tablet: 52.0, phone: 44.0, min: 40.0),
    SquareMode.datetime: (desktop: 58.0, tablet: 58.0, phone: 50.0, min: 46.0),
  };

  test('with room to spare each mode and breakpoint gets its table size', () {
    for (final MapEntry(key: mode, value: row) in table.entries) {
      for (final (breakpoint, expected) in [
        (ZodiannBreakpoint.desktop, row.desktop),
        (ZodiannBreakpoint.tablet, row.tablet),
        (ZodiannBreakpoint.phone, row.phone),
      ]) {
        final sizing = _size(mode, 9, 5000, breakpoint);
        expect(sizing.cellSize, expected, reason: '$mode $breakpoint');
        expect(sizing.scrolls, isFalse);
      }
    }
  });

  test('shrinks to fit, and not before it has to', () {
    // 13 across: 13 * 50 + 14 = 664.
    expect(_size(SquareMode.numbers, 13, 664).cellSize, 50);
    expect(_size(SquareMode.numbers, 13, 663).cellSize, 49);
    expect(_size(SquareMode.numbers, 13, 663.9).cellSize, 49);
    expect(_size(SquareMode.numbers, 13, 663).scrolls, isFalse);
  });

  test(
    'at the minimum it still fits; one pixel less scrolls at table size',
    () {
      // 13 across at 30: 13 * 30 + 14 = 404.
      expect(
        _size(SquareMode.numbers, 13, 404),
        const SquareCellSizing(cellSize: 30, scrolls: false),
      );
      expect(
        _size(SquareMode.numbers, 13, 403),
        const SquareCellSizing(cellSize: 50, scrolls: true),
      );
      expect(_size(SquareMode.numbers, 13, 0).scrolls, isTrue);
    },
  );

  test('the design layouts', () {
    // Widths left for the grid at 1440 (desktop), 834 (tablet) and 390
    // (phone); sides are the kit's samples.
    // 1440: -48 gutters, -360 details, -20 gap, -40 panel padding,
    // -2 border, -48 axes = 922. 834: -48, -40, -2, -48 = 696.
    // 390: -32 gutters, -2 border, -24 scroll padding, -48 axes = 284.
    void expectAt(
      ZodiannBreakpoint breakpoint,
      double width,
      List<(SquareMode, int, double, bool)> rows,
    ) {
      for (final (mode, side, cell, scrolls) in rows) {
        final sizing = _size(mode, side, width, breakpoint);
        expect(
          (sizing.cellSize, sizing.scrolls),
          (cell, scrolls),
          reason: '$mode $side at $width',
        );
      }
    }

    expectAt(ZodiannBreakpoint.desktop, 922, [
      (SquareMode.numbers, 13, 50, false),
      (SquareMode.dates, 17, 52, false),
      (SquareMode.datetime, 9, 58, false),
    ]);
    expectAt(ZodiannBreakpoint.tablet, 696, [
      (SquareMode.numbers, 13, 52, false),
      (SquareMode.dates, 17, 52, true),
      (SquareMode.datetime, 9, 58, false),
    ]);
    expectAt(ZodiannBreakpoint.phone, 284, [
      (SquareMode.numbers, 13, 38, true),
      (SquareMode.dates, 17, 44, true),
      (SquareMode.datetime, 9, 50, true),
    ]);
  });

  test('tablet and phone shrink too', () {
    expect(
      _size(SquareMode.numbers, 13, 680, ZodiannBreakpoint.tablet),
      const SquareCellSizing(cellSize: 51, scrolls: false),
    );
    expect(
      _size(SquareMode.numbers, 9, 300, ZodiannBreakpoint.phone),
      const SquareCellSizing(cellSize: 32, scrolls: false, labelFontSize: 12),
    );
  });

  test('NFR-P4: 61 x 61 does not scroll when it can fit', () {
    for (final (mode, width) in [
      (SquareMode.numbers, 1892.0), // 61 * 30 + 62
      (SquareMode.dates, 2502.0), // 61 * 40 + 62
      (SquareMode.datetime, 2868.0), // 61 * 46 + 62
    ]) {
      expect(_size(mode, 61, width).scrolls, isFalse, reason: '$mode');
      expect(_size(mode, 61, width - 1).scrolls, isTrue, reason: '$mode');
    }
  });

  test('every size is whole, and a grid that does not scroll fits', () {
    for (final mode in SquareMode.values) {
      for (var side = 3; side <= 61; side += 2) {
        for (var width = 100.5; width < 3500; width += 37.3) {
          final sizing = _size(mode, side, width);
          expect(sizing.cellSize, sizing.cellSize.floorToDouble());
          expect(sizing.cellSize, greaterThanOrEqualTo(table[mode]!.min));
          expect(sizing.cellSize, lessThanOrEqualTo(table[mode]!.desktop));
          final grid = SquareGridGeometry(
            side: side,
            cellSize: sizing.cellSize,
          ).gridSize;
          expect(sizing.scrolls, grid > width, reason: '$mode $side $width');
        }
      }
    }
  });

  test('phones use the kit label sizes, wider screens the theme style', () {
    double? font(SquareMode mode, ZodiannBreakpoint b) =>
        _size(mode, 9, 5000, b).labelFontSize;

    expect(font(SquareMode.numbers, ZodiannBreakpoint.phone), 12);
    expect(font(SquareMode.dates, ZodiannBreakpoint.phone), 11);
    expect(font(SquareMode.datetime, ZodiannBreakpoint.phone), 11);
    for (final mode in SquareMode.values) {
      expect(font(mode, ZodiannBreakpoint.tablet), isNull);
      expect(font(mode, ZodiannBreakpoint.desktop), isNull);
    }
  });
}
