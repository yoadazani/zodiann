import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart'
    show Body, BodyMotion, ZodiacPosition;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/test_moment.dart';
import '../support/wheel_harness.dart';

const _span = TextSpan(text: '10', style: TextStyle(fontSize: 12));

WheelTextCache _cache() {
  final cache = WheelTextCache();
  addTearDown(cache.dispose);
  return cache;
}

TextPainter _painterFor(
  WheelTextCache cache, {
  TextSpan span = _span,
  TextDirection direction = TextDirection.ltr,
  StrutStyle? strut,
}) => cache.painterFor(span, textDirection: direction, strutStyle: strut);

/// The paragraphs one frame of the whole wheel draws.
final class _Paragraphs extends TestRecordingCanvas {
  final drawn = <ui.Paragraph>[];

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    drawn.add(paragraph);
    super.drawParagraph(paragraph, offset);
  }
}

/// Eleven bodies from [from], 29° apart; every other planet is retrograde.
List<BodyMarker> _markers(double from) => [
  for (var i = 0; i < Body.values.length; i++)
    BodyMarker(
      Body.values[i],
      from + i * 29,
      motion: Body.values[i].hasConstantMeanRetrograde || i.isOdd
          ? BodyMotion.direct
          : BodyMotion.retrograde,
    ),
];

/// One paint of the whole wheel through the painter, as the canvas does it.
List<ui.Paragraph> _frame(
  WheelTextCache cache, {
  double pointer = 0,
  double bodiesFrom = 3,
}) {
  final theme = ZodiannTheme.graphite;
  final canvas = _Paragraphs();
  WheelPainter(
    proportions: WheelProportions.desktop,
    state: WheelState(moment: testMoment, pointerLongitude: pointer),
    surfaces: theme.extension<ZodiannSurfaces>()!,
    zodiac: theme.extension<ZodiacColors>()!,
    bodyColors: theme.extension<BodyColors>()!,
    aspectColors: theme.extension<AspectColors>()!,
    glyphStyle: theme.extension<ZodiannTextStyles>()!.glyph,
    labelStyle: theme.extension<ZodiannTextStyles>()!.micro,
    textDirection: TextDirection.ltr,
    text: cache,
    layers: [
      const SignRingLayer(),
      const DegreeScaleLayer(),
      const InnerDiscLayer(),
      BodyMarkersLayer(_markers(bodiesFrom)),
      const PointerLayer(),
    ],
  ).paint(canvas, const Size(644, 656));
  return canvas.drawn;
}

/// 12 sign glyphs, the degree numbers "10" and "20", 11 body glyphs, and one
/// entry for each different body degree label.
int _labelsOfOneFrame(double bodiesFrom) =>
    12 +
    2 +
    11 +
    {
      for (final m in _markers(bodiesFrom))
        (ZodiacPosition.fromLongitude(m.longitude).degree, m.motion),
    }.length;

Future<void> _changeFonts(WidgetTester tester) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/system',
      const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
      (_) {},
    );

WheelTextCache _cacheOfCanvas(WidgetTester tester) =>
    (tester.widget<CustomPaint>(wheelPaint()).painter! as WheelPainter).text;

/// A span that counts how often it is hashed: a key is hashed deeply (style,
/// font fallbacks), and the wheel asks for about sixty a frame.
final class _CountingSpan extends TextSpan {
  const _CountingSpan(String text, this.hashed)
    : super(text: text, style: const TextStyle(fontSize: 12));

  final List<int> hashed;

  // The comparison is TextSpan's own; only the hashing is counted.
  @override
  // ignore: hash_and_equals
  int get hashCode {
    hashed.add(1);
    return super.hashCode;
  }
}

void main() {
  test('a lookup hashes its span once, however it finds the painter', () {
    final hashed = <int>[];
    final cache = _cache();
    final span = _CountingSpan('10', hashed);

    _painterFor(cache, span: span);
    expect(hashed, hasLength(1), reason: 'a new painter');

    cache.endPaint();
    hashed.clear();
    _painterFor(cache, span: span);
    expect(hashed, hasLength(1), reason: 'a painter kept from the last paint');

    hashed.clear();
    _painterFor(cache, span: span);
    expect(hashed, hasLength(1), reason: 'a painter already in this paint');
  });

  group('the cache', () {
    test('equal arguments give the same laid-out painter', () {
      final cache = _cache();
      final first = _painterFor(cache);
      final second = _painterFor(
        cache,
        span: const TextSpan(text: '10', style: TextStyle(fontSize: 12)),
      );
      expect(second, same(first));
      expect(first.width, greaterThan(0));
      expect(cache.length, 1);
    });

    test('text, colour, size, direction and strut each make an entry', () {
      final cache = _cache();
      final painters = {
        _painterFor(cache),
        _painterFor(
          cache,
          span: const TextSpan(text: '20', style: TextStyle(fontSize: 12)),
        ),
        _painterFor(
          cache,
          span: const TextSpan(
            text: '10',
            style: TextStyle(fontSize: 12, color: Color(0xFF00FF00)),
          ),
        ),
        _painterFor(
          cache,
          span: const TextSpan(text: '10', style: TextStyle(fontSize: 13)),
        ),
        _painterFor(cache, direction: TextDirection.rtl),
        _painterFor(cache, strut: const StrutStyle(fontSize: 20)),
      };
      expect(painters, hasLength(6));
      expect(cache.length, 6);
    });

    test('endPaint disposes what was not asked for since the last one', () {
      final cache = _cache();
      final kept = _painterFor(cache);
      final dropped = _painterFor(
        cache,
        span: const TextSpan(text: '20', style: TextStyle(fontSize: 12)),
      );
      cache.endPaint();
      expect(cache.length, 2);

      expect(_painterFor(cache), same(kept));
      cache.endPaint();
      expect(cache.length, 1);
      expect(dropped.debugDisposed, isTrue);
      expect(kept.debugDisposed, isFalse);
    });

    test('clear disposes everything and the cache stays usable', () {
      final cache = _cache();
      final old = _painterFor(cache);
      cache.clear();
      expect(cache.length, 0);
      expect(old.debugDisposed, isTrue);
      expect(_painterFor(cache), isNot(same(old)));
    });

    test('after dispose, painterFor throws', () {
      final cache = WheelTextCache();
      final painter = _painterFor(cache);
      cache.dispose();
      expect(painter.debugDisposed, isTrue);
      expect(cache.length, 0);
      expect(() => _painterFor(cache), throwsStateError);
    });
  });

  group('the layers draw through the cache', () {
    test('a second frame draws the paragraphs of the first', () {
      final cache = _cache();
      final first = _frame(cache);
      final second = _frame(cache, pointer: 71.3);
      expect(first, hasLength(58));
      expect(second, hasLength(58));
      final known = Set<ui.Paragraph>.identity()..addAll(first);
      expect(second.where((p) => !known.contains(p)), isEmpty);
      expect(cache.length, _labelsOfOneFrame(3));
    });

    test('the cache holds one frame, however often the labels change', () {
      final cache = _cache();
      for (var i = 0; i < 40; i++) {
        _frame(cache, bodiesFrom: i * 7.3);
      }
      _frame(cache, bodiesFrom: 3);
      expect(cache.length, _labelsOfOneFrame(3));
    });
  });

  group('the canvas owns the cache', () {
    testWidgets('a system font change empties it', (tester) async {
      await pumpWheelCanvas(tester);
      final cache = _cacheOfCanvas(tester);
      expect(cache.length, 14);
      await _changeFonts(tester);
      expect(cache.length, 0);
    });

    testWidgets('a repaint keeps the same cache', (tester) async {
      await pumpWheelCanvas(tester);
      final cache = _cacheOfCanvas(tester);
      await pumpWheelCanvas(
        tester,
        state: WheelState(moment: testMoment, pointerLongitude: 40),
      );
      expect(_cacheOfCanvas(tester), same(cache));
    });

    testWidgets('leaving the tree disposes it', (tester) async {
      await pumpWheelCanvas(tester);
      final cache = _cacheOfCanvas(tester);
      final painter = _painterFor(cache);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(painter.debugDisposed, isTrue);
      expect(cache.length, 0);
      await _changeFonts(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
