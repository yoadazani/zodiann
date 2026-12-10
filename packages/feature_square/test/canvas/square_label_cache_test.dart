import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feature_square/src/canvas/square_highlight_style.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        HighlightCategory,
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannTheme;

final OffsetDateTime _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final LocalTimeZone _zone = FixedOffsetTimeZone(0);
const TextStyle _style = TextStyle(fontSize: 11.5, color: Color(0xFF888888));
final ThemeData _graphite = ZodiannTheme.graphite;
final SquareColors _graphiteColors = _graphite.extension<SquareColors>()!;
final SquareColors _porcelainColors = ZodiannTheme.porcelain
    .extension<SquareColors>()!;
const Color _centerInk = Color(0xFFABCDEF);

/// The first cell with no highlight; squares of side 3 and 5 have none.
const int _plainIndex = 25;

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
  int side = 3,
  double cellSize = 52,
  TextStyle style = _style,
  SquareColors? colors,
  OffsetDateTime? anchor,
  int stepHours = 4,
  LocalTimeZone? zone,
}) => SquareLabelCache(
  geometry: SquareGridGeometry(side: side, cellSize: cellSize),
  mode: mode,
  anchor: anchor ?? _anchor,
  stepHours: stepHours,
  zone: zone ?? _zone,
  style: style,
  colors: colors ?? _graphiteColors,
  centerInk: _centerInk,
  painterFactory: counting.call,
);

void main() {
  _highlightTests();
  _markTests();
  _centerTests();
  test('nothing is laid out until the labels are first read', () {
    final counting = _Counting();
    final cache = _cache(counting);
    expect(counting.made, 0);
    expect(cache.entries, hasLength(9));
    expect(counting.made, 9);
    expect(cache.entries, hasLength(9));
    expect(counting.made, 9, reason: 'a second read reuses the layouts');
    cache.dispose();
  });

  test('date and time cells hold two laid-out lines', () {
    final counting = _Counting();
    final cache = _cache(counting, mode: SquareMode.datetime);
    expect(cache.entries.first.secondary, isNotNull);
    expect(counting.made, 18);
    expect(cache.entries.first.label.secondary, '00:00');
    cache.dispose();
  });

  test('entry n-1 is cell n', () {
    final cache = _cache(_Counting(), mode: SquareMode.numbers);
    expect(
      [for (final e in cache.entries) e.label.primary],
      [
        '1', '2', '3', '4', '5', '6', '7', '8', '9', //
      ],
    );
    cache.dispose();
  });

  test('the key names every input that changes a label or its layout', () {
    final base = _cache(_Counting()).key;
    expect(_cache(_Counting()).key, base);
    expect(_cache(_Counting(), mode: SquareMode.numbers).key, isNot(base));
    expect(_cache(_Counting(), side: 5).key, isNot(base));
    expect(_cache(_Counting(), cellSize: 44).key, isNot(base));
    expect(
      _cache(_Counting(), style: _style.copyWith(fontSize: 14)).key,
      isNot(base),
    );
    expect(_cache(_Counting(), stepHours: 6).key, isNot(base));
    expect(
      _cache(
        _Counting(),
        anchor: OffsetDateTime(DateTime.utc(2022, 1, 5), 0),
      ).key,
      isNot(base),
    );
    expect(
      _cache(
        _Counting(),
        anchor: OffsetDateTime(DateTime.utc(2022, 1, 4), 120),
      ).key,
      isNot(base),
    );
    expect(_cache(_Counting(), zone: FixedOffsetTimeZone(60)).key, isNot(base));
    expect(
      _cache(_Counting(), zone: FixedOffsetTimeZone(0)).key,
      base,
      reason: 'a zone of the same offset is the same key',
    );
  });

  test(
    'the text colour is not part of the key (a theme change is not a relayout)',
    () {
      final base = _cache(_Counting()).key;
      expect(
        _cache(
          _Counting(),
          style: _style.copyWith(color: const Color(0xFF000000)),
        ).key,
        base,
      );
    },
  );

  test('recolor paints the same laid-out painters in the new colour', () {
    final counting = _Counting();
    final cache = _cache(counting, side: 7, mode: SquareMode.datetime);
    final first = cache.entries[_plainIndex];
    final made = counting.made;
    cache.recolor(
      _style.copyWith(color: const Color(0xFF102030)),
      _graphiteColors,
      _centerInk,
    );
    expect(counting.made, made, reason: 'no new layout');
    expect(identical(cache.entries[_plainIndex], first), isTrue);
    expect(first.primary.text!.style!.color, const Color(0xFF102030));
    expect(
      first.secondary!.text!.style!.color!.a,
      closeTo(squareTimeLineOpacity, 1e-3),
    );
    expect(
      first.secondary!.text!.style!.color!.toARGB32() & 0xFFFFFF,
      0x102030,
    );
    cache.dispose();
  });

  test(
    'recolor before the first read is applied when the labels are built',
    () {
      final cache = _cache(_Counting(), side: 7);
      cache.recolor(
        _style.copyWith(color: const Color(0xFF102030)),
        _graphiteColors,
        _centerInk,
      );
      expect(
        cache.entries[_plainIndex].primary.text!.style!.color,
        const Color(0xFF102030),
      );
      cache.dispose();
    },
  );

  test(
    'dispose disposes every painter, and the cache cannot be read after',
    () {
      final counting = _Counting();
      final cache = _cache(counting);
      cache.entries;
      cache.dispose();
      for (final p in counting.painters) {
        expect(p.debugDisposed, isTrue);
      }
      expect(() => cache.entries, throwsStateError);
    },
  );

  test('disposing a cache that was never read is harmless', () {
    final cache = _cache(_Counting());
    cache.dispose();
    expect(() => cache.entries, throwsStateError);
  });
}

void _highlightTests() {
  group('highlights', () {
    int count(SquareLabelCache c, HighlightCategory? h) =>
        c.entries.where((e) => e.highlight == h).length;

    test('3 x 3: 4 axis, 4 diagonal, 0 eighth, the centre none', () {
      final cache = _cache(_Counting());
      expect(count(cache, HighlightCategory.axis), 4);
      expect(count(cache, HighlightCategory.diagonal), 4);
      expect(count(cache, HighlightCategory.eighth), 0);
      expect(cache.entries.first.highlight, isNull);
      cache.dispose();
    });

    test('9 x 9: 16 blue, 16 yellow, 16 gray', () {
      final cache = _cache(_Counting(), side: 9);
      expect(count(cache, HighlightCategory.axis), 16);
      expect(count(cache, HighlightCategory.diagonal), 16);
      expect(count(cache, HighlightCategory.eighth), 16);
      expect(count(cache, null), 81 - 48);
      cache.dispose();
    });

    for (final side in [5, 61]) {
      test('$side x $side: every entry is classifyHighlight of its cell', () {
        final cache = _cache(_Counting(), side: side, cellSize: 30);
        for (var n = 1; n <= side * side; n++) {
          expect(
            cache.entries[n - 1].highlight,
            classifyHighlight(spiralCell(n)),
            reason: 'cell $n',
          );
        }
        cache.dispose();
      });
    }

    test('the pattern is the same in every mode and for every anchor', () {
      List<HighlightCategory?> of(SquareMode m, OffsetDateTime a) {
        final c = _cache(_Counting(), side: 9, mode: m, anchor: a);
        final r = [for (final e in c.entries) e.highlight];
        c.dispose();
        return r;
      }

      final base = of(SquareMode.numbers, _anchor);
      expect(of(SquareMode.dates, _anchor), base);
      expect(of(SquareMode.datetime, _anchor), base);
      expect(
        of(SquareMode.dates, OffsetDateTime(DateTime.utc(2030, 5, 6), 0)),
        base,
      );
    });

    test('highlighted text is in its own ink at weight 500, others plain', () {
      final cache = _cache(_Counting(), side: 9);
      final centre = cache.entries.first.primary.text!.style!;
      expect(centre.color, _centerInk);
      expect(centre.fontWeight, FontWeight.w600);
      for (final e in cache.entries.skip(1)) {
        final style = e.primary.text!.style!;
        final h = e.highlight;
        if (h == null) {
          expect(style.color, _style.color);
          expect(style.fontWeight, _style.fontWeight);
        } else {
          expect(style.color, squareHighlightInk(h, _graphiteColors));
          expect(style.fontWeight, squareHighlightWeight);
        }
      }
      cache.dispose();
    });

    test('the time line stays weight 400, in the cell ink at 0.78 opacity', () {
      final cache = _cache(_Counting(), mode: SquareMode.datetime);
      final e = cache.entries.firstWhere((e) => e.highlight != null);
      final style = e.secondary!.text!.style!;
      expect(style.fontWeight, _style.fontWeight);
      final ink = squareHighlightInk(e.highlight!, _graphiteColors);
      expect(style.color!.toARGB32() & 0xFFFFFF, ink.toARGB32() & 0xFFFFFF);
      expect(style.color!.a, closeTo(ink.a * squareTimeLineOpacity, 1e-3));
      cache.dispose();
    });

    test('recolor re-inks every entry from its category, no new layout', () {
      final counting = _Counting();
      final cache = _cache(counting, side: 9, mode: SquareMode.datetime);
      final first = cache.entries.first;
      final made = counting.made;
      final porcelainStyle = _style.copyWith(color: _porcelainColors.cellInk);
      cache.recolor(porcelainStyle, _porcelainColors, _centerInk);
      expect(counting.made, made);
      expect(identical(cache.entries.first, first), isTrue);
      for (final (i, e) in cache.entries.indexed) {
        final h = e.highlight;
        final ink = i == 0
            ? _centerInk
            : h == null
            ? porcelainStyle.color!
            : squareHighlightInk(h, _porcelainColors);
        expect(e.primary.text!.style!.color, ink);
        expect(
          e.secondary!.text!.style!.color!.toARGB32() & 0xFFFFFF,
          ink.toARGB32() & 0xFFFFFF,
        );
      }
      cache.dispose();
    });

    test('recolor with the same style but other colours still re-inks', () {
      final cache = _cache(_Counting(), side: 9);
      cache.entries;
      cache.recolor(_style, _porcelainColors, _centerInk);
      final e = cache.entries.firstWhere(
        (e) => e.highlight == HighlightCategory.axis,
      );
      expect(e.primary.text!.style!.color, _porcelainColors.axisInk);
      cache.dispose();
    });
  });
}

void _markTests() {
  group('marks', () {
    void expectMarkStyle(TextPainter painter, Color ink) {
      final style = painter.text!.style!;
      expect(style.fontSize, 9);
      expect(style.height, 1.0);
      expect(style.fontWeight, FontWeight.w500);
      expect(style.color!.toARGB32() & 0xFFFFFF, ink.toARGB32() & 0xFFFFFF);
      expect(style.color!.a, closeTo(ink.a * 0.7, 1e-3));
    }

    test('+ for an axis, × for a diagonal, none for an eighth', () {
      final cache = _cache(_Counting());
      final axis = cache.markFor(HighlightCategory.axis)!;
      final diagonal = cache.markFor(HighlightCategory.diagonal)!;
      expect(axis.text!.toPlainText(), '+');
      expect(diagonal.text!.toPlainText(), '×');
      expect(cache.markFor(HighlightCategory.eighth), isNull);
      cache.dispose();
    });

    test('9 px, weight 500, in the category ink at 0.7 opacity', () {
      final cache = _cache(_Counting());
      expectMarkStyle(
        cache.markFor(HighlightCategory.axis)!,
        _graphiteColors.axisInk,
      );
      expectMarkStyle(
        cache.markFor(HighlightCategory.diagonal)!,
        _graphiteColors.diagInk,
      );
      cache.dispose();
    });

    test('each mark is laid out once, and only when asked for', () {
      final counting = _Counting();
      final cache = _cache(counting, side: 9);
      cache.entries;
      expect(counting.made, 81, reason: 'the labels build no mark');
      final axis = cache.markFor(HighlightCategory.axis);
      expect(cache.markFor(HighlightCategory.axis), same(axis));
      cache.markFor(HighlightCategory.diagonal);
      cache.markFor(HighlightCategory.diagonal);
      cache.markFor(HighlightCategory.eighth);
      expect(counting.made, 83);
      cache.dispose();
    });

    test('recolor re-inks a built mark without a new layout', () {
      final counting = _Counting();
      final cache = _cache(counting);
      final axis = cache.markFor(HighlightCategory.axis)!;
      final width = axis.width;
      cache.recolor(
        _style.copyWith(color: _porcelainColors.cellInk),
        _porcelainColors,
        _centerInk,
      );
      expect(counting.made, 1);
      expect(cache.markFor(HighlightCategory.axis), same(axis));
      expectMarkStyle(axis, _porcelainColors.axisInk);
      expect(axis.width, width);
      cache.dispose();
    });

    test('a mark first asked for after recolor has the new colour', () {
      final cache = _cache(_Counting());
      cache.recolor(_style, _porcelainColors, _centerInk);
      expectMarkStyle(
        cache.markFor(HighlightCategory.diagonal)!,
        _porcelainColors.diagInk,
      );
      cache.dispose();
    });

    test('dispose disposes the marks, and none can be asked for after', () {
      final counting = _Counting();
      final cache = _cache(counting);
      cache.markFor(HighlightCategory.axis);
      cache.markFor(HighlightCategory.diagonal);
      cache.dispose();
      expect(counting.painters, hasLength(2));
      for (final p in counting.painters) {
        expect(p.debugDisposed, isTrue);
      }
      expect(() => cache.markFor(HighlightCategory.axis), throwsStateError);
    });
  });
}

void _centerTests() {
  group('the centre cell (kit .cell.center)', () {
    for (final mode in SquareMode.values) {
      test('is in its own ink at weight 600 in $mode mode', () {
        final cache = _cache(_Counting(), mode: mode);
        final style = cache.entries.first.primary.text!.style!;
        expect(style.color, _centerInk);
        expect(style.fontWeight, FontWeight.w600);
        cache.dispose();
      });
    }

    test('its time line keeps the base weight, in its ink at 0.78', () {
      final cache = _cache(_Counting(), mode: SquareMode.datetime);
      final style = cache.entries.first.secondary!.text!.style!;
      expect(style.fontWeight, _style.fontWeight);
      expect(style.color!.toARGB32() & 0xFFFFFF, 0xABCDEF);
      expect(style.color!.a, closeTo(0.78, 1e-3));
      cache.dispose();
    });

    test('a new centre ink alone re-inks it, with no new layout', () {
      final counting = _Counting();
      final cache = _cache(counting, mode: SquareMode.datetime);
      final other = cache.entries[1].primary.text!.style!.color;
      final made = counting.made;
      const next = Color(0xFF123456);
      cache.recolor(_style, _graphiteColors, next);
      expect(counting.made, made);
      expect(cache.centerInk, next);
      final centre = cache.entries.first;
      expect(centre.primary.text!.style!.color, next);
      expect(centre.primary.text!.style!.fontWeight, FontWeight.w600);
      expect(
        centre.secondary!.text!.style!.color!.toARGB32() & 0xFFFFFF,
        0x123456,
      );
      expect(cache.entries[1].primary.text!.style!.color, other);
      cache.dispose();
    });

    test('a recolor before the first read is applied to it', () {
      final cache = _cache(_Counting());
      const next = Color(0xFF123456);
      cache.recolor(_style, _graphiteColors, next);
      expect(cache.entries.first.primary.text!.style!.color, next);
      cache.dispose();
    });
  });
}
