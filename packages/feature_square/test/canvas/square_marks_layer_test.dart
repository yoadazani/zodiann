import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_marks_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        HighlightCategory,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final ThemeData _theme = ZodiannTheme.graphite;
final SquareColors _colors = _theme.extension<SquareColors>()!;
final ZodiannSurfaces _surfaces = _theme.extension<ZodiannSurfaces>()!;

/// One painted line: what it says, where its top-left went, and how wide it is.
typedef _Painted = ({String text, Offset offset, double width});

/// A painter that notes every time it is painted.
final class _Spy extends TextPainter {
  _Spy(String text, TextStyle style, this.log)
    : super(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      ) {
    layout();
  }

  final List<_Painted> log;

  @override
  void paint(Canvas canvas, Offset offset) {
    log.add((text: text!.toPlainText(), offset: offset, width: width));
    super.paint(canvas, offset);
  }
}

SquareLabelCache _cache(int side, {double cellSize = 52, List<_Painted>? log}) {
  final geometry = SquareGridGeometry(side: side, cellSize: cellSize);
  final style = _theme.extension<ZodiannTextStyles>()!.cell.copyWith(
    color: _colors.cellInk,
  );
  final anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
  final zone = FixedOffsetTimeZone(0);
  return log == null
      ? SquareLabelCache(
          geometry: geometry,
          mode: SquareMode.numbers,
          anchor: anchor,
          stepHours: 4,
          zone: zone,
          style: style,
          colors: _colors,
          centerInk: ZodiannTheme.graphite.extension<ZodiannSurfaces>()!.text,
        )
      : SquareLabelCache(
          geometry: geometry,
          mode: SquareMode.numbers,
          anchor: anchor,
          stepHours: 4,
          zone: zone,
          style: style,
          colors: _colors,
          centerInk: ZodiannTheme.graphite.extension<ZodiannSurfaces>()!.text,
          painterFactory: (text, style) => _Spy(text, style, log),
        );
}

/// What the marks layer alone paints on a [side] square.
List<_Painted> _marksOf(SquareLabelCache cache, List<_Painted> log) {
  const SquareMarksLayer().paint(
    SquareDrawing(
      canvas: TestRecordingCanvas(),
      geometry: cache.geometry,
      colors: _colors,
      surfaces: _surfaces,
      labels: cache,
    ),
  );
  return log;
}

String? _expected(int n) => switch (classifyHighlight(spiralCell(n))) {
  HighlightCategory.axis => '+',
  HighlightCategory.diagonal => '×',
  HighlightCategory.eighth || null => null,
};

/// Checks that [painted] is exactly one mark per axis and diagonal cell, in
/// cell order, 3 px in from the cell's right and 1 px down from its top.
void _expectMarks(List<_Painted> painted, SquareLabelCache cache) {
  final side = cache.geometry.side;
  var at = 0;
  for (var n = 1; n <= side * side; n++) {
    final text = _expected(n);
    if (text == null) continue;
    final mark = painted[at++];
    final rect = cache.geometry.cellRectFor(n);
    expect(mark.text, text, reason: 'cell $n');
    expect(
      mark.offset.dx + mark.width,
      closeTo(rect.right - 3, 0.01),
      reason: 'cell $n right edge',
    );
    expect(mark.offset.dy, closeTo(rect.top + 1, 0.01), reason: 'cell $n top');
  }
  expect(painted, hasLength(at), reason: 'no mark anywhere else');
}

void main() {
  setUpAll(loadCellFonts);

  for (final (side, axis, diagonal) in [(3, 4, 4), (9, 16, 16)]) {
    test('$side x $side: $axis plus marks and $diagonal crosses', () {
      final log = <_Painted>[];
      final cache = _cache(side, log: log);
      addTearDown(cache.dispose);
      final painted = _marksOf(cache, log);
      expect(painted.where((m) => m.text == '+'), hasLength(axis));
      expect(painted.where((m) => m.text == '×'), hasLength(diagonal));
      _expectMarks(painted, cache);
    });
  }

  for (final cellSize in [30.0, 64.0]) {
    test('61 x 61 at $cellSize px: every mark in its corner', () {
      final log = <_Painted>[];
      final cache = _cache(61, cellSize: cellSize, log: log);
      addTearDown(cache.dispose);
      _expectMarks(_marksOf(cache, log), cache);
    });
  }

  test('the marks are painted over the text', () {
    final cache = _cache(9);
    addTearDown(cache.dispose);
    final canvas = TestRecordingCanvas();
    SquarePainter(
      colors: _colors,
      surfaces: _surfaces,
      labels: cache,
      layers: const [SquareLabelsLayer(), SquareMarksLayer()],
    ).paint(canvas, Size.square(cache.geometry.gridSize));
    final offsets = [
      for (final r in canvas.invocations)
        if (r.invocation.memberName == #drawParagraph)
          r.invocation.positionalArguments[1] as Offset,
    ];
    expect(offsets, hasLength(81 + 32));
    var at = 81;
    for (var n = 1; n <= 81; n++) {
      final category = classifyHighlight(spiralCell(n));
      if (category == null || category == HighlightCategory.eighth) continue;
      final rect = cache.geometry.cellRectFor(n);
      final offset = offsets[at++];
      expect(
        offset.dx,
        closeTo(rect.right - 3 - cache.markFor(category)!.width, 0.01),
        reason: 'cell $n',
      );
      expect(offset.dy, closeTo(rect.top + 1, 0.01), reason: 'cell $n');
    }
    expect(at, offsets.length);
  });
}
