import 'dart:math' as math;

import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/test_moment.dart';

const _box = Size(644, 656);
const _centre = Offset(322, 334);

/// The kit's point: angle = 90 + lon - pointer, (r cos, -r sin), R = 300.
Offset _kitPoint(double longitude, double units, [double pointer = 0]) {
  final a = (90 + longitude - pointer) * math.pi / 180;
  return _centre + Offset(math.cos(a), -math.sin(a)) * units;
}

AspectChord _chord(
  Body first,
  Body second,
  AspectKind kind,
  double a,
  double b,
) => AspectChord(
  aspect: Aspect(first: first, second: second, kind: kind),
  firstLongitude: a,
  secondLongitude: b,
);

final class _Recording extends TestRecordingCanvas {
  List<({Offset from, Offset to, Paint paint})> get lines => [
    for (final r in invocations)
      if (r.invocation.memberName == #drawLine)
        (
          from: r.invocation.positionalArguments[0] as Offset,
          to: r.invocation.positionalArguments[1] as Offset,
          paint: r.invocation.positionalArguments[2] as Paint,
        ),
  ];
}

_Recording _paint(
  Iterable<AspectChord> chords, {
  WheelProportions proportions = WheelProportions.desktop,
  ThemeData? theme,
  Size box = _box,
  double pointer = 0,
}) {
  final t = theme ?? ZodiannTheme.graphite;
  final canvas = _Recording();
  AspectChordsLayer(chords).paint(
    WheelPaintContext(
      canvas: canvas,
      geometry: WheelGeometry.fit(box, proportions),
      state: WheelState(moment: testMoment, pointerLongitude: pointer),
      surfaces: t.extension<ZodiannSurfaces>()!,
      zodiac: t.extension<ZodiacColors>()!,
      bodyColors: t.extension<BodyColors>()!,
      aspectColors: t.extension<AspectColors>()!,
      glyphStyle: t.extension<ZodiannTextStyles>()!.glyph,
      labelStyle: t.extension<ZodiannTextStyles>()!.micro,
      textDirection: TextDirection.ltr,
      text: WheelTextCache(),
    ),
  );
  return canvas;
}

void main() {
  final sunMars = _chord(Body.sun, Body.mars, AspectKind.conjunction, 10, 14);
  final sunMoon = _chord(Body.sun, Body.moon, AspectKind.trine, 10, 130);

  test('one line per chord, in order, and nothing else', () {
    final canvas = _paint([sunMars, sunMoon]);
    expect(canvas.invocations.length, 2);
    expect(canvas.lines.length, 2);
    expect(canvas.lines[0].to, isNot(canvas.lines[1].to));
  });

  for (final (name, proportions, rInner) in [
    ('desktop', WheelProportions.desktop, 136.0),
    ('compact', WheelProportions.compact, 112.0),
  ]) {
    for (final pointer in [0.0, 123.4]) {
      test('$name, pointer $pointer: both ends on the rim at the true '
          'longitudes', () {
        final line = _paint(
          [sunMoon],
          proportions: proportions,
          pointer: pointer,
        ).lines.single;
        expect(
          (line.from - _kitPoint(10, rInner, pointer)).distance,
          lessThan(1e-6),
        );
        expect(
          (line.to - _kitPoint(130, rInner, pointer)).distance,
          lessThan(1e-6),
        );
      });
    }
  }

  test('the stroke scales with the wheel: half the size, half the width', () {
    final paint = _paint([
      sunMars,
    ], box: const Size(322, 328)).lines.single.paint;
    expect(paint.strokeWidth, closeTo(0.65, 1e-6));
  });
  test('the stroke is 1.3 kit units, butt capped', () {
    final paint = _paint([sunMars]).lines.single.paint;
    expect(paint.style, PaintingStyle.stroke);
    expect(paint.strokeCap, StrokeCap.butt);
    expect(paint.strokeWidth, closeTo(1.3, 1e-6));
  });

  for (final (name, theme) in [
    ('graphite', ZodiannTheme.graphite),
    ('porcelain', ZodiannTheme.porcelain),
  ]) {
    test('$name: each kind in its token colour at 90 % opacity', () {
      final colors = theme.extension<AspectColors>()!;
      final kinds = {
        AspectKind.conjunction: colors.conj,
        AspectKind.sextile: colors.soft,
        AspectKind.trine: colors.soft,
        AspectKind.square: colors.hard,
        AspectKind.opposition: colors.hard,
      };
      final lines = _paint([
        for (final MapEntry(:key) in kinds.entries)
          _chord(Body.sun, Body.moon, key, 0, 90),
      ], theme: theme).lines;
      for (final (i, MapEntry(:key, :value)) in kinds.entries.indexed) {
        final c = lines[i].paint.color;
        expect(c.r, closeTo(value.r, 1e-6), reason: key.name);
        expect(c.g, closeTo(value.g, 1e-6), reason: key.name);
        expect(c.b, closeTo(value.b, 1e-6), reason: key.name);
        expect(c.a, closeTo(value.a * 0.9, 1e-6), reason: key.name);
      }
    });
  }

  test(
    'a close pair the spread moves apart is chorded at the true longitudes',
    () {
      final results = {
        Body.sun: EphemerisSuccess(
          EclipticPosition(longitude: 227.05, speed: 1),
        ),
        Body.moon: EphemerisSuccess(
          EclipticPosition(longitude: 228.69, speed: 1),
        ),
      };
      final markers = wheelMarkers(results, separation: 11);
      expect(
        markers.every((m) => m.displayLongitude != m.longitude),
        isTrue,
        reason: 'the spread moved both discs',
      );
      final line = _paint(wheelAspectChords(results)).lines.single;
      expect((line.from - _kitPoint(227.05, 136)).distance, lessThan(1e-6));
      expect((line.to - _kitPoint(228.69, 136)).distance, lessThan(1e-6));
      for (final m in markers) {
        expect(
          (line.from - _kitPoint(m.displayLongitude, 136)).distance,
          greaterThan(1),
          reason: 'not the displayed position of ${m.body.name}',
        );
      }
    },
  );

  test('no chords paint nothing and do not throw', () {
    expect(_paint(const []).invocations, isEmpty);
  });

  test('layers over equal chord lists are equal; a different chord is not', () {
    expect(AspectChordsLayer([sunMars]), AspectChordsLayer([sunMars]));
    expect(
      AspectChordsLayer([sunMars]).hashCode,
      AspectChordsLayer([sunMars]).hashCode,
    );
    expect(AspectChordsLayer([sunMars]), isNot(AspectChordsLayer([sunMoon])));
    expect(AspectChordsLayer([sunMars]), isNot(AspectChordsLayer([])));
  });

  test('the chords go below the markers when the layers run in order', () {
    final canvas = _Recording();
    final t = ZodiannTheme.graphite;
    final context = WheelPaintContext(
      canvas: canvas,
      geometry: WheelGeometry.fit(_box, WheelProportions.desktop),
      state: WheelState(moment: testMoment),
      surfaces: t.extension<ZodiannSurfaces>()!,
      zodiac: t.extension<ZodiacColors>()!,
      bodyColors: t.extension<BodyColors>()!,
      aspectColors: t.extension<AspectColors>()!,
      glyphStyle: t.extension<ZodiannTextStyles>()!.glyph,
      labelStyle: t.extension<ZodiannTextStyles>()!.micro,
      textDirection: TextDirection.ltr,
      text: WheelTextCache(),
    );
    const InnerDiscLayer().paint(context);
    AspectChordsLayer([sunMars]).paint(context);
    final afterChords = canvas.invocations.length;
    BodyMarkersLayer([BodyMarker(Body.sun, 10)]).paint(context);
    final names = [
      for (final r in canvas.invocations.take(afterChords))
        r.invocation.memberName,
    ];
    expect(names.last, #drawLine);
    expect(
      canvas.invocations.length,
      greaterThan(afterChords),
      reason: 'the markers draw after the chords',
    );
  });
}
