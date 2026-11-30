// ZOD-ASP-001: the aspect rule (spec "Aspects", WH-6) on this code's edges.
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

/// The edges a separation can reach: kind, edge, the direction away from the
/// angle.
const _edges = <(AspectKind, double, int)>[
  (AspectKind.conjunction, 8, 1),
  (AspectKind.sextile, 56, -1),
  (AspectKind.sextile, 64, 1),
  (AspectKind.square, 84, -1),
  (AspectKind.square, 96, 1),
  (AspectKind.trine, 114, -1),
  (AspectKind.trine, 126, 1),
  (AspectKind.opposition, 172, -1),
];

/// A step past an edge that survives the subtraction from a longitude near 360.
const _nudge = 1 / (1 << 30);

/// The double [n] steps from the positive [x], by its bits.
double _step(double x, int n) {
  final data = ByteData(8)..setFloat64(0, x);
  data.setInt64(0, data.getInt64(0) + n);
  return data.getFloat64(0);
}

Map<Body, EclipticPosition> _chart(Map<Body, double> longitudes) => {
  for (final MapEntry(:key, :value) in longitudes.entries)
    key: EclipticPosition(longitude: value, speed: 0),
};

Aspect _aspect(Body first, Body second, AspectKind kind) =>
    Aspect(first: first, second: second, kind: kind);

void main() {
  group('aspectBetween', () {
    test('every edge is inside exactly at the orb', () {
      for (final (kind, edge, _) in _edges) {
        for (final (a, b) in [
          (edge, 0.0),
          (0.0, edge),
          (358.0, edge - 2),
          (edge - 2, 358.0),
        ]) {
          expect(aspectBetween(a, b), kind, reason: '$a $b');
        }
      }
    });

    test('every edge is outside one double further', () {
      for (final (_, edge, away) in _edges) {
        final x = _step(edge, away);
        expect(aspectBetween(x, 0), isNull, reason: '$x 0');
        expect(aspectBetween(0, x), isNull, reason: '0 $x');
      }
    });

    test('every edge is outside just past the orb across 0°', () {
      for (final (_, edge, away) in _edges) {
        final second = edge - 2 + away * _nudge;
        expect(aspectBetween(358, second), isNull, reason: '358 $second');
        expect(aspectBetween(second, 358), isNull, reason: '$second 358');
      }
    });

    test('each exact angle is its aspect', () {
      for (final kind in AspectKind.values) {
        expect(aspectBetween(0, kind.angle), kind, reason: kind.name);
      }
    });

    test('a separation between the orbs is no aspect', () {
      for (final apart in <double>[30, 45, 75, 105, 150]) {
        expect(aspectBetween(apart, 0), isNull, reason: '$apart');
      }
    });

    test('the first row that matches decides', () {
      for (final (apart, orbs, kind) in [
        (
          30.0,
          {AspectKind.conjunction: 35.0, AspectKind.sextile: 30.0},
          AspectKind.conjunction,
        ),
        (
          75.0,
          {AspectKind.sextile: 20.0, AspectKind.square: 20.0},
          AspectKind.sextile,
        ),
        (
          105.0,
          {AspectKind.square: 20.0, AspectKind.trine: 20.0},
          AspectKind.square,
        ),
        (
          150.0,
          {AspectKind.trine: 40.0, AspectKind.opposition: 40.0},
          AspectKind.trine,
        ),
      ]) {
        expect(aspectBetween(apart, 0, orbs: orbs), kind, reason: '$apart');
      }
    });

    test('a given orb replaces only its own row', () {
      const orbs = {AspectKind.sextile: 1.0};
      expect(aspectBetween(60.5, 0, orbs: orbs), AspectKind.sextile);
      expect(aspectBetween(62, 0, orbs: orbs), isNull);
      expect(aspectBetween(96, 0, orbs: orbs), AspectKind.square);
    });

    test('an orb of 0 accepts the exact angle only', () {
      const orbs = {AspectKind.square: 0.0};
      expect(aspectBetween(90, 0, orbs: orbs), AspectKind.square);
      expect(aspectBetween(_step(90, 1), 0, orbs: orbs), isNull);
      expect(aspectBetween(_step(90, -1), 0, orbs: orbs), isNull);
    });

    test('a negative or non-finite orb is refused', () {
      for (final bad in [-1.0, double.nan, double.infinity]) {
        final orbs = {AspectKind.opposition: bad};
        expect(() => aspectBetween(0, 0, orbs: orbs), throwsArgumentError);
        expect(() => findAspects({}, orbs: orbs), throwsArgumentError);
      }
    });

    test('a non-finite longitude is refused', () {
      expect(() => aspectBetween(double.nan, 0), throwsArgumentError);
      expect(() => aspectBetween(0, double.infinity), throwsArgumentError);
    });
  });

  group('findAspects', () {
    test('reports each pair once, in Body order', () {
      final chart = _chart({
        Body.sun: 10,
        Body.moon: 130,
        Body.mars: 100,
        Body.jupiter: 190,
        Body.node: 10,
      });

      expect(findAspects(chart), [
        _aspect(Body.sun, Body.moon, AspectKind.trine),
        _aspect(Body.sun, Body.mars, AspectKind.square),
        _aspect(Body.sun, Body.jupiter, AspectKind.opposition),
        _aspect(Body.moon, Body.jupiter, AspectKind.sextile),
        _aspect(Body.mars, Body.jupiter, AspectKind.square),
      ]);
    });

    test('the node never takes part', () {
      final aspects = findAspects(
        _chart({for (final body in Body.values) body: 0}),
      );

      expect(aspects, hasLength(45));
      expect(
        aspects.where((a) => a.first == Body.node || a.second == Body.node),
        isEmpty,
      );
    });

    test('one aspect per pair when every row matches', () {
      final chart = _chart({
        for (final body in Body.values)
          if (body != Body.node) body: body.index * 17,
      });

      final aspects = findAspects(
        chart,
        orbs: {for (final kind in AspectKind.values) kind: 180},
      );

      expect(aspects, hasLength(45));
      expect({for (final a in aspects) (a.first, a.second)}, hasLength(45));
      expect({for (final a in aspects) a.kind}, {AspectKind.conjunction});
    });

    test("does not depend on the map's order", () {
      expect(findAspects(_chart({Body.pluto: 90, Body.sun: 0})), [
        _aspect(Body.sun, Body.pluto, AspectKind.square),
      ]);
    });

    test("takes the caller's orbs", () {
      final chart = _chart({Body.sun: 0, Body.moon: 11});

      expect(findAspects(chart), isEmpty);
      expect(findAspects(chart, orbs: {AspectKind.conjunction: 12}), [
        _aspect(Body.sun, Body.moon, AspectKind.conjunction),
      ]);
    });

    test('reports only the bodies it is given', () {
      expect(findAspects({}), isEmpty);
      expect(findAspects(_chart({Body.sun: 0})), isEmpty);
      expect(findAspects(_chart({Body.sun: 0, Body.moon: 30})), isEmpty);
    });

    test('returns an unmodifiable list', () {
      final aspects = findAspects(_chart({Body.sun: 0, Body.moon: 0}));

      expect(aspects.clear, throwsUnsupportedError);
    });
  });
}
