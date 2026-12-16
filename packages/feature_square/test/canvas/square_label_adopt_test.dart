// ZOD-NFR-005: a cache of another side or cell size takes over the laid-out
// cells, and paints exactly what a fresh cache would.
import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_canvas.dart';
import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:feature_square/src/canvas/square_focus_layer.dart';
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_marks_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:feature_square/src/canvas/square_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart'
    show MaterialApp, Scaffold, ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final _graphite = ZodiannTheme.graphite;
final _porcelain = ZodiannTheme.porcelain;

final class _Painter extends TextPainter {
  _Painter(String text, TextStyle style, this.log)
    : super(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      ) {
    layout();
  }
  final List<_Painter> log;
  int disposed = 0;
  @override
  void dispose() {
    disposed++;
    super.dispose();
  }
}

final class _Made {
  final List<_Painter> all = [];
  TextPainter call(String text, TextStyle style) {
    final p = _Painter(text, style, all);
    all.add(p);
    return p;
  }
}

TextStyle _styleOf(ThemeData theme) {
  final colors = theme.extension<SquareColors>()!;
  return theme.extension<ZodiannTextStyles>()!.cell.copyWith(
    color: colors.cellInk,
  );
}

SquareLabelCache _cache(
  _Made made, {
  SquareMode mode = SquareMode.dates,
  int side = 9,
  double cellSize = 52,
  ThemeData? theme,
}) {
  final t = theme ?? _graphite;
  return SquareLabelCache(
    geometry: SquareGridGeometry(side: side, cellSize: cellSize),
    mode: mode,
    anchor: _anchor,
    stepHours: 4,
    zone: FixedOffsetTimeZone(0),
    style: _styleOf(t),
    colors: t.extension<SquareColors>()!,
    centerInk: t.extension<ZodiannSurfaces>()!.text,
    painterFactory: made.call,
  );
}

const _layers = <SquareLayer>[
  SquareGridLayer(),
  SquareHighlightLayer(),
  SquareFocusLayer(),
  SquareBorderLayer(),
  SquareLabelsLayer(),
  SquareMarksLayer(),
];

String _arg(Object? o) {
  if (o is ui.Paint) {
    return 'paint(${o.color},${o.style},${o.strokeWidth},${o.isAntiAlias})';
  }
  if (o is ui.Paragraph) return 'paragraph';
  return '$o';
}

List<String> _calls(SquareLabelCache cache, ThemeData theme, {Rect? view}) {
  final state = view == null ? null : (SquareViewState()..setSilently(view));
  final painter = SquarePainter(
    colors: theme.extension<SquareColors>()!,
    surfaces: theme.extension<ZodiannSurfaces>()!,
    labels: cache,
    layers: _layers,
    selectedCell: 7,
    todayCell: 3,
    focusedCell: 7,
    view: state,
  );
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, Size.square(painter.geometry.gridSize));
  return [
    for (final r in canvas.invocations)
      '${r.invocation.memberName}(${r.invocation.positionalArguments.map(_arg).join(';')})',
  ];
}

void main() {
  setUpAll(loadCellFonts);

  test('adopting lays nothing out again for the cells already laid out', () {
    final made = _Made();
    final small = _cache(made);
    final one = small.entryAt(30);
    final two = small.entryAt(5);
    final count = made.all.length;
    final big = _cache(made, side: 21, cellSize: 40);
    expect(big.adoptFrom(small), isTrue);
    expect(identical(big.entryAt(30), one), isTrue);
    expect(identical(big.entryAt(5), two), isTrue);
    expect(made.all.length, count);
    big.entryAt(200);
    expect(made.all.length, count + 1);
    big.dispose();
    small.dispose();
  });

  test('the old cache disposes none of what was handed over', () {
    final made = _Made();
    final old = _cache(made);
    old.entryAt(30);
    old.entryAt(31);
    final next = _cache(made, cellSize: 40);
    next.adoptFrom(old);
    old.dispose();
    for (final p in made.all) {
      expect(p.disposed, 0);
    }
    expect(next.entryAt(30).primary.text, isNotNull);
    next.dispose();
    for (final p in made.all) {
      expect(p.disposed, 1, reason: 'disposed exactly once');
    }
  });

  test('a chain of adoptions, and 61 to 21 to 61, keep every entry', () {
    final made = _Made();
    final a = _cache(made, side: 61, cellSize: 40);
    final e = a.entryAt(3000);
    final b = _cache(made, side: 21, cellSize: 52)..adoptFrom(a);
    final c = _cache(made, side: 61, cellSize: 30)..adoptFrom(b);
    expect(identical(c.entryAt(3000), e), isTrue);
    a.dispose();
    b.dispose();
    expect(made.all.single.disposed, 0);
    c.dispose();
    expect(made.all.single.disposed, 1);
  });

  test('a cache of another mode, anchor, step or zone takes nothing', () {
    final made = _Made();
    final dates = _cache(made)..entryAt(30);
    final numbers = _cache(made, mode: SquareMode.numbers);
    expect(numbers.adoptFrom(dates), isFalse);
    final other = SquareLabelCache(
      geometry: SquareGridGeometry(side: 9, cellSize: 52),
      mode: SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2022, 1, 5), 0),
      stepHours: 4,
      zone: FixedOffsetTimeZone(0),
      style: _styleOf(_graphite),
      colors: _graphite.extension<SquareColors>()!,
      centerInk: _graphite.extension<ZodiannSurfaces>()!.text,
      painterFactory: made.call,
    );
    expect(other.adoptFrom(dates), isFalse);
    expect(dates.adoptFrom(dates), isFalse, reason: 'a disposed or same cache');
  });

  for (final mode in SquareMode.values) {
    test('${mode.name}: an adopting cache paints what a fresh one does, '
        'with another cell size, side and theme', () {
      final made = _Made();
      final old = _cache(made, mode: mode, side: 21, cellSize: 52);
      // Lay out a good part of it, in the old colours.
      _calls(old, _graphite);
      final next = _cache(
        made,
        mode: mode,
        side: 13,
        cellSize: 40,
        theme: _porcelain,
      );
      expect(next.adoptFrom(old), isTrue);
      final fresh = _cache(
        _Made(),
        mode: mode,
        side: 13,
        cellSize: 40,
        theme: _porcelain,
      );
      const view = Rect.fromLTWH(60, 80, 300, 260);
      for (final v in [null, view]) {
        final adopted = _calls(next, _porcelain, view: v);
        final clean = _calls(fresh, _porcelain, view: v);
        expect(adopted.length, clean.length);
        for (var i = 0; i < clean.length; i++) {
          expect(adopted[i], clean[i], reason: 'call $i');
        }
      }
      // The text itself carries the new colours: the same as a fresh cache's.
      for (var n = 1; n <= 169; n++) {
        expect(
          next.entryAt(n).primary.text!.toPlainText(),
          fresh.entryAt(n).primary.text!.toPlainText(),
        );
        expect(
          next.entryAt(n).primary.text!.style!.color,
          fresh.entryAt(n).primary.text!.style!.color,
          reason: 'cell $n',
        );
        expect(
          next.entryAt(n).secondary?.text!.style!.color,
          fresh.entryAt(n).secondary?.text!.style!.color,
        );
      }
      next.dispose();
      old.dispose();
      fresh.dispose();
    });
  }

  test('after a shrink the cells outside the square are recoloured and '
      'disposed', () {
    final made = _Made();
    final big = _cache(made, side: 21)..entryAt(400);
    final small = _cache(made, side: 5, theme: _porcelain)..adoptFrom(big);
    final text = small.entryAt(400).primary.text!;
    expect(
      text.style!.color,
      _cache(
        _Made(),
        side: 5,
        theme: _porcelain,
      ).entryAt(400).primary.text!.style!.color,
    );
    small.dispose();
    expect(made.all.where((p) => p.disposed != 1), isEmpty);
    big.dispose();
  });

  testWidgets('a canvas of another cell size or side keeps its laid-out text, '
      'and another mode does not', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final seen = <Object>[];
    final probe = _Probe((drawing) => seen.add(drawing.labels.entryAt(2)));
    Widget canvas({
      required double cellSize,
      int side = 21,
      SquareMode mode = SquareMode.dates,
    }) => MaterialApp(
      theme: _graphite,
      home: Scaffold(
        body: SquareCanvas(
          mode: mode,
          side: side,
          anchor: _anchor,
          stepHours: 4,
          zone: FixedOffsetTimeZone(0),
          cellSize: cellSize,
          layers: [probe],
        ),
      ),
    );
    await tester.pumpWidget(canvas(cellSize: 40));
    await tester.pumpWidget(canvas(cellSize: 30));
    await tester.pumpWidget(canvas(cellSize: 30, side: 9));
    await tester.pumpWidget(
      canvas(cellSize: 30, side: 9, mode: SquareMode.numbers),
    );
    expect(seen, hasLength(4));
    expect(identical(seen[0], seen[1]), isTrue);
    expect(identical(seen[1], seen[2]), isTrue);
    expect(identical(seen[2], seen[3]), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}

final class _Probe implements SquareLayer {
  _Probe(this.onPaint);
  final void Function(SquareDrawing) onPaint;
  @override
  void paint(SquareDrawing drawing) => onPaint(drawing);
}
