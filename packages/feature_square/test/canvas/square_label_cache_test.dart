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
    final cache = _cache(counting, mode: SquareMode.datetime);
    final first = cache.entries.first;
    final made = counting.made;
    cache.recolor(_style.copyWith(color: const Color(0xFF102030)));
    expect(counting.made, made, reason: 'no new layout');
    expect(identical(cache.entries.first, first), isTrue);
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
      final cache = _cache(_Counting());
      cache.recolor(_style.copyWith(color: const Color(0xFF102030)));
      expect(
        cache.entries.first.primary.text!.style!.color,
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
