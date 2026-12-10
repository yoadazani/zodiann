import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;

final OffsetDateTime _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final LocalTimeZone _zone = FixedOffsetTimeZone(0);
const TextStyle _style = TextStyle(fontSize: 11.5, color: Color(0xFF888888));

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
}) => SquareLabelCache(
  geometry: SquareGridGeometry(side: side, cellSize: cellSize),
  mode: mode,
  anchor: _anchor,
  stepHours: 4,
  zone: _zone,
  style: style,
  painterFactory: counting.call,
);

void main() {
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
      _cache(
        _Counting(),
        style: _style.copyWith(color: const Color(0xFF000000)),
      ).key,
      isNot(base),
    );
  });

  test(
    'dispose disposes every painter, and the cache cannot be read after',
    () {
      final counting = _Counting();
      final cache = _cache(counting);
      cache.entries;
      cache.dispose();
      for (final p in counting.painters) {
        expect(() => p.layout(), throwsA(anything), reason: 'p is disposed');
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
