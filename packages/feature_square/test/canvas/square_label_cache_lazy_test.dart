// ZOD-NFR-005: the label cache lays a cell out when it is first asked for.
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannTheme;

final _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
const _style = TextStyle(fontSize: 11.5, color: Color(0xFF888888));
final ThemeData _graphite = ZodiannTheme.graphite;

final class _Counting {
  int made = 0;
  final List<TextPainter> painters = [];
  TextPainter call(String text, TextStyle style) {
    made++;
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painters.add(p);
    return p;
  }
}

SquareLabelCache _cache(
  _Counting counting, {
  SquareMode mode = SquareMode.dates,
  int side = 9,
}) => SquareLabelCache(
  geometry: SquareGridGeometry(side: side, cellSize: 52),
  mode: mode,
  anchor: _anchor,
  stepHours: 4,
  zone: FixedOffsetTimeZone(0),
  style: _style,
  colors: _graphite.extension<SquareColors>()!,
  centerInk: const Color(0xFFABCDEF),
  painterFactory: counting.call,
);

void main() {
  test('the highlight of every cell is known without laying anything out', () {
    final counting = _Counting();
    final cache = _cache(counting, side: 21);
    for (var n = 1; n <= 441; n++) {
      expect(cache.highlightOf(n), classifyHighlight(spiralCell(n)));
    }
    expect(counting.made, 0);
    cache.dispose();
  });

  test('entryAt lays out one cell once and returns the same entry', () {
    final counting = _Counting();
    final cache = _cache(counting);
    final first = cache.entryAt(30);
    expect(counting.made, 1);
    expect(identical(cache.entryAt(30), first), isTrue);
    expect(counting.made, 1);
    expect(first.highlight, cache.highlightOf(30));
    cache.entryAt(5);
    expect(counting.made, 2);
    cache.dispose();
  });

  test('an entry has the same text as the one the full list gives', () {
    final counting = _Counting();
    final cache = _cache(counting, mode: SquareMode.datetime);
    final one = cache.entryAt(40);
    expect(identical(cache.entries[39], one), isTrue);
    expect(one.label.secondary, isNotNull);
    expect(one.secondary, isNotNull);
    cache.dispose();
  });

  test('recolor reaches the entries built and those built after', () {
    final counting = _Counting();
    final cache = _cache(counting);
    final plain = [
      for (var n = 2; n <= 81; n++)
        if (cache.highlightOf(n) == null) n,
    ];
    final before = cache.entryAt(plain[0]);
    const next = TextStyle(fontSize: 11.5, color: Color(0xFF123456));
    cache.recolor(
      next,
      ZodiannTheme.porcelain.extension<SquareColors>()!,
      const Color(0xFF654321),
    );
    expect(before.primary.text!.style!.color, const Color(0xFF123456));
    final after = cache.entryAt(plain[1]);
    expect(after.primary.text!.style!.color, const Color(0xFF123456));
    cache.dispose();
  });

  test('dispose disposes only what was built, and the cache is then shut', () {
    final counting = _Counting();
    final cache = _cache(counting);
    cache.entryAt(3);
    cache.dispose();
    expect(counting.painters, hasLength(1));
    expect(() => cache.entryAt(3), throwsStateError);
    expect(() => cache.highlightOf(3), returnsNormally);
  });
}
