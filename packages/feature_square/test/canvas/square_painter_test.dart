import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_highlight_style.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final OffsetDateTime _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final LocalTimeZone _zone = FixedOffsetTimeZone(0);
final ThemeData _theme = ZodiannTheme.graphite;
final SquareColors _colors = _theme.extension<SquareColors>()!;
final ZodiannSurfaces _surfaces = _theme.extension<ZodiannSurfaces>()!;
final TextStyle _cellStyle = _theme
    .extension<ZodiannTextStyles>()!
    .cell
    .copyWith(color: _colors.cellInk);

final class _Recording extends TestRecordingCanvas {
  Iterable<RecordedInvocation> named(Symbol name) =>
      invocations.where((r) => r.invocation.memberName == name);
}

SquareLabelCache _cache({
  SquareMode mode = SquareMode.dates,
  int side = 3,
  double cellSize = 52,
}) => SquareLabelCache(
  geometry: SquareGridGeometry(side: side, cellSize: cellSize),
  mode: mode,
  anchor: _anchor,
  stepHours: 4,
  zone: _zone,
  style: _cellStyle,
  colors: _colors,
  centerInk: _surfaces.text,
);

SquarePainter _painter(
  SquareLabelCache cache, {
  List<SquareLayer> layers = const [SquareGridLayer(), SquareLabelsLayer()],
  SquareColors? colors,
  int? selectedCell,
  int? todayCell,
}) => SquarePainter(
  colors: colors ?? _colors,
  surfaces: _surfaces,
  labels: cache,
  layers: layers,
  selectedCell: selectedCell,
  todayCell: todayCell,
);

_Recording _paint(SquarePainter painter) {
  final canvas = _Recording();
  painter.paint(canvas, Size.square(painter.geometry.gridSize));
  return canvas;
}

void main() {
  setUpAll(loadCellFonts);

  group('grid layer', () {
    test('fills the grid with the gap colour, each cell, then the border', () {
      final cache = _cache();
      addTearDown(cache.dispose);
      final canvas = _Recording();
      const SquareGridLayer().paint(
        SquareDrawing(
          canvas: canvas,
          geometry: cache.geometry,
          colors: _colors,
          surfaces: _surfaces,
          labels: cache,
        ),
      );
      final rects = canvas.named(#drawRect).toList();
      expect(rects, hasLength(1 + 9 + 1));
      Paint paintOf(RecordedInvocation r) =>
          r.invocation.positionalArguments[1] as Paint;
      Rect rectOf(RecordedInvocation r) =>
          r.invocation.positionalArguments[0] as Rect;
      expect(rectOf(rects.first), Offset.zero & const Size.square(160));
      expect(
        paintOf(rects.first).color.toARGB32(),
        _colors.cellLine.toARGB32(),
      );
      for (final r in rects.sublist(1, 10)) {
        expect(paintOf(r).color.toARGB32(), _colors.cellFill.toARGB32());
        expect(paintOf(r).style, PaintingStyle.fill);
      }
      final border = rects.last;
      expect(paintOf(border).color.toARGB32(), _surfaces.line.toARGB32());
      expect(paintOf(border).style, PaintingStyle.stroke);
      expect(paintOf(border).strokeWidth, 1);
      expect(rectOf(border), const Rect.fromLTWH(0.5, 0.5, 159, 159));
    });
  });

  group('labels layer', () {
    List<({ui.Paragraph paragraph, Offset offset})> paragraphs(
      _Recording canvas,
    ) => [
      for (final r in canvas.named(#drawParagraph))
        (
          paragraph: r.invocation.positionalArguments[0] as ui.Paragraph,
          offset: r.invocation.positionalArguments[1] as Offset,
        ),
    ];

    test('draws one centred paragraph per cell', () {
      final cache = _cache();
      addTearDown(cache.dispose);
      final canvas = _paint(
        _painter(cache, layers: const [SquareLabelsLayer()]),
      );
      final drawn = paragraphs(canvas);
      expect(drawn, hasLength(9));
      for (var n = 1; n <= 9; n++) {
        final rect = cache.geometry.cellRectFor(n);
        final p = drawn[n - 1];
        final centre =
            p.offset + Offset(p.paragraph.width, p.paragraph.height) / 2;
        expect(centre.dx, closeTo(rect.center.dx, 0.5), reason: 'cell $n');
        expect(centre.dy, closeTo(rect.center.dy, 0.5), reason: 'cell $n');
      }
    });

    test('date and time cells stack the time under the date as one block', () {
      final cache = _cache(mode: SquareMode.datetime);
      addTearDown(cache.dispose);
      final canvas = _paint(
        _painter(cache, layers: const [SquareLabelsLayer()]),
      );
      final drawn = paragraphs(canvas);
      expect(drawn, hasLength(18));
      final date = drawn[0];
      final time = drawn[1];
      final rect = cache.geometry.cellRectFor(1);
      expect(
        time.offset.dy,
        greaterThanOrEqualTo(date.offset.dy + date.paragraph.height - 0.5),
      );
      final top = date.offset.dy;
      final bottom = time.offset.dy + time.paragraph.height;
      expect((top + bottom) / 2, closeTo(rect.center.dy, 0.5));
      final entry = cache.entries.first;
      expect(
        entry.secondary!.text!.style!.fontSize,
        closeTo(
          entry.primary.text!.style!.fontSize! * squareTimeLineScale,
          1e-9,
        ),
      );
      expect(
        entry.secondary!.text!.style!.color!.a,
        closeTo(
          entry.primary.text!.style!.color!.a * squareTimeLineOpacity,
          1e-3,
        ),
      );
    });

    test('a label wider than its cell is scaled down, never clipped', () {
      final cache = _cache(cellSize: 12);
      addTearDown(cache.dispose);
      final canvas = _paint(
        _painter(cache, layers: const [SquareLabelsLayer()]),
      );
      expect(canvas.named(#scale), isNotEmpty);
      expect(canvas.named(#clipRect), isEmpty);
      for (final r in canvas.named(#scale)) {
        final factor = r.invocation.positionalArguments[0] as double;
        expect(factor, lessThan(1));
        expect(factor, greaterThan(0));
      }
    });

    test('a label that fits is drawn unscaled', () {
      final cache = _cache(cellSize: 80);
      addTearDown(cache.dispose);
      final canvas = _paint(
        _painter(cache, layers: const [SquareLabelsLayer()]),
      );
      expect(canvas.named(#scale), isEmpty);
    });
  });

  group('the SQ-20 minimum cell sizes (recorded, not asserted to fit)', () {
    for (final (mode, size, widest) in [
      (SquareMode.numbers, 30.0, '3,721'),
      (SquareMode.dates, 40.0, '28.12.99'),
      (SquareMode.datetime, 46.0, '28.12.99'),
    ]) {
      test('$mode at $size px', () {
        final p = TextPainter(
          text: TextSpan(text: widest, style: _cellStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        addTearDown(p.dispose);
        // ignore: avoid_print
        print(
          'SQ-20 fit: $mode "$widest" is ${p.width.toStringAsFixed(1)} px '
          'wide in a $size px cell',
        );
        expect(p.width, greaterThan(0));
        final bold = TextPainter(
          text: TextSpan(
            text: widest,
            style: _cellStyle.copyWith(fontWeight: squareHighlightWeight),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        addTearDown(bold.dispose);
        // ignore: avoid_print
        print(
          'SQ-20 fit, highlighted (500): $mode "$widest" is '
          '${bold.width.toStringAsFixed(1)} px wide in a $size px cell',
        );
        expect(bold.width, greaterThan(p.width), reason: 'the Medium face');
      });
    }
  });

  group('shouldRepaint', () {
    test('is false for equal inputs', () {
      final cache = _cache();
      addTearDown(cache.dispose);
      expect(_painter(cache).shouldRepaint(_painter(cache)), isFalse);
    });

    test('follows the selected cell and today', () {
      final cache = _cache();
      addTearDown(cache.dispose);
      final base = _painter(cache, selectedCell: 5, todayCell: 7);
      expect(
        _painter(cache, selectedCell: 5, todayCell: 7).shouldRepaint(base),
        isFalse,
      );
      expect(
        _painter(cache, selectedCell: 6, todayCell: 7).shouldRepaint(base),
        isTrue,
      );
      expect(
        _painter(cache, selectedCell: 5, todayCell: 8).shouldRepaint(base),
        isTrue,
      );
    });

    test('is true when the label cache, colours or layers change', () {
      final a = _cache();
      final b = _cache(mode: SquareMode.numbers);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final base = _painter(a);
      expect(_painter(b).shouldRepaint(base), isTrue);
      expect(
        _painter(
          a,
          colors: _colors.copyWith(cellFill: const Color(0xFF123456)),
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        _painter(a, layers: const [SquareGridLayer()]).shouldRepaint(base),
        isTrue,
      );
    });
  });

  test('the painter runs its layers in order', () {
    final cache = _cache();
    addTearDown(cache.dispose);
    final order = <String>[];
    _paint(_painter(cache, layers: [_Mark('a', order), _Mark('b', order)]));
    expect(order, ['a', 'b']);
  });
}

final class _Mark implements SquareLayer {
  const _Mark(this.name, this.order);
  final String name;
  final List<String> order;
  @override
  void paint(SquareDrawing drawing) => order.add(name);
}
