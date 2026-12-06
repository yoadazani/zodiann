import 'dart:math' as math;

import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

// The spread of close bodies (ZOD-WHL-005, WH-4). The oracle below is a copy
// of `kit.js` `spreadDisplay` (282-294): it proves the port was typed the same
// way; the Chrome renders in body_markers_fidelity_test.dart are the
// independent check of where the discs land.

// kit.js BODIES (169-181), in Body order.
const _kit = [
  227.05, 228.69, 216.20, 202.80, 138.45, 143.60, //
  3.74, 61.97, 359.69, 302.87, 326.32,
];

Map<Body, double> _kitMap([List<double> longitudes = _kit]) => {
  for (var i = 0; i < longitudes.length; i++) Body.values[i]: longitudes[i],
};

Map<Body, double> _oracle(Map<Body, double> input, double separation) {
  final items = [
    for (final e in input.entries) [e.key.index.toDouble(), e.value],
  ];
  for (var pass = 0; pass < 400; pass++) {
    items.sort((p, q) {
      final c = p[1].compareTo(q[1]);
      return c != 0 ? c : p[0].compareTo(q[0]);
    });
    var moved = false;
    for (var i = 0; i < items.length; i++) {
      final p = items[i], q = items[(i + 1) % items.length];
      final gap = (q[1] - p[1] + 360) % 360;
      if (gap < separation) {
        final push = (separation - gap) / 2 + .01;
        p[1] = (p[1] - push + 360) % 360;
        q[1] = (q[1] + push) % 360;
        moved = true;
      }
    }
    if (!moved) break;
  }
  return {for (final item in items) Body.values[item[0].toInt()]: item[1]};
}

/// The smallest gap between neighbouring values around the circle.
double _smallestGap(Iterable<double> values) {
  final sorted = [...values]..sort();
  var smallest = double.infinity;
  for (var i = 0; i < sorted.length; i++) {
    final next = sorted[(i + 1) % sorted.length];
    smallest = math.min(smallest, (next - sorted[i] + 360) % 360);
  }
  return smallest;
}

void main() {
  test('the two thresholds are named and differ', () {
    expect(BodySpread.desktopSeparation, 11);
    expect(BodySpread.compactSeparation, 16);
    expect(BodySpread.compactSeparation, isNot(BodySpread.desktopSeparation));
  });

  group('the kit data', () {
    test('matches the oracle at 11 and 16', () {
      for (final separation in [11.0, 16.0]) {
        expect(
          spreadBodyLongitudes(_kitMap(), separation: separation),
          _oracle(_kitMap(), separation),
        );
      }
    });

    test('matches the pinned values at 11', () {
      final shown = spreadBodyLongitudes(_kitMap(), separation: 11);
      const expected = [
        224.195, 235.19595703125, 213.175, 202.17404296875, 135.515, //
        146.535, 7.225, 61.97, 356.205, 302.87, 326.32,
      ];
      for (final body in Body.values) {
        expect(
          shown[body],
          closeTo(expected[body.index], 1e-9),
          reason: '$body',
        );
      }
    });

    test('matches the pinned values at 16, where the Sun and Moon swap', () {
      final shown = spreadBodyLongitudes(_kitMap(), separation: 16);
      const expected = [
        242.69915649414065, 226.695, 210.675, 194.67084350585947, 133.015, //
        149.035, 9.725, 61.97, 353.705, 302.87, 326.32,
      ];
      for (final body in Body.values) {
        expect(
          shown[body],
          closeTo(expected[body.index], 1e-9),
          reason: '$body',
        );
      }
      expect(shown[Body.sun]!, greaterThan(shown[Body.moon]!));
      expect(_kit[Body.sun.index], lessThan(_kit[Body.moon.index]));
    });
  });

  test('a cluster of four spreads to at least the separation', () {
    final shown = spreadBodyLongitudes({
      Body.sun: 227.05,
      Body.moon: 228.69,
      Body.mercury: 216.20,
      Body.venus: 202.80,
    }, separation: 11);
    expect(_smallestGap(shown.values), greaterThanOrEqualTo(11));
  });

  test('far bodies are untouched', () {
    final input = {Body.mars: 138.45, Body.pluto: 302.87};
    final shown = spreadBodyLongitudes(input, separation: 11);
    expect(shown[Body.mars], same(input[Body.mars]));
    expect(shown[Body.pluto], same(input[Body.pluto]));
  });

  test('a cluster across 0 degrees spreads over the wrap', () {
    final shown = spreadBodyLongitudes({
      Body.saturn: 3.74,
      Body.neptune: 359.69,
    }, separation: 16);
    for (final v in shown.values) {
      expect(v, inInclusiveRange(0, 360));
      expect(v, lessThan(360));
    }
    expect(_smallestGap(shown.values), greaterThanOrEqualTo(16));
  });

  group('equal longitudes', () {
    for (final bodies in [
      [Body.sun, Body.moon],
      [Body.sun, Body.moon, Body.mercury],
    ]) {
      test('${bodies.length} bodies at one point', () {
        final input = {for (final b in bodies) b: 100.0};
        final shown = spreadBodyLongitudes(input, separation: 11);
        expect(shown.values.toSet().length, bodies.length);
        expect(_smallestGap(shown.values), greaterThanOrEqualTo(11));
        expect(spreadBodyLongitudes(input, separation: 11), shown);
      });
    }
  });

  test('a gap of exactly the separation is unmoved, a hair less is moved', () {
    final unmoved = spreadBodyLongitudes({
      Body.sun: 100,
      Body.moon: 111,
    }, separation: 11);
    expect(unmoved, {Body.sun: 100, Body.moon: 111});
    final moved = spreadBodyLongitudes({
      Body.sun: 100,
      Body.moon: 110.99,
    }, separation: 11);
    expect(moved[Body.sun], isNot(100));
    expect(moved[Body.moon], isNot(110.99));
  });

  test('an empty map and a single body come back unchanged', () {
    expect(spreadBodyLongitudes({}, separation: 11), isEmpty);
    expect(spreadBodyLongitudes({Body.sun: 42.5}, separation: 11), {
      Body.sun: 42.5,
    });
  });

  test(
    'a non-finite longitude terminates, and the marker still rejects it',
    () {
      final shown = spreadBodyLongitudes({
        Body.sun: double.nan,
        Body.moon: 10,
      }, separation: 11);
      expect(shown.keys, {Body.sun, Body.moon});
      expect(
        () => BodyMarker(Body.sun, 10, displayLongitude: double.nan),
        throwsArgumentError,
      );
    },
  );

  test('all eleven bodies within 20 degrees terminate in range', () {
    for (final separation in [11.0, 16.0]) {
      final shown = spreadBodyLongitudes({
        for (final b in Body.values) b: 100 + b.index * 20 / 10,
      }, separation: separation);
      for (final v in shown.values) {
        expect(v.isFinite, isTrue);
        expect(v, inInclusiveRange(0, 360));
        expect(v, lessThan(360));
      }
    }
  });

  test('200 random sets keep every gap at least the separation', () {
    final random = math.Random(5);
    for (var trial = 0; trial < 200; trial++) {
      final crowded = trial.isEven;
      final start = random.nextDouble() * 360;
      final bodies = [...Body.values]..shuffle(random);
      final input = {
        for (final b in bodies.take(1 + random.nextInt(11)))
          b: crowded
              ? (start + random.nextDouble() * 25) % 360
              : random.nextDouble() * 360,
      };
      for (final separation in [11.0, 16.0]) {
        final shown = spreadBodyLongitudes(input, separation: separation);
        expect(shown.keys.toSet(), input.keys.toSet());
        for (final v in shown.values) {
          expect(v.isFinite, isTrue, reason: 'trial $trial');
          expect(v, inInclusiveRange(0, 360));
          expect(v, lessThan(360));
        }
        if (input.length > 1) {
          expect(
            _smallestGap(shown.values),
            greaterThanOrEqualTo(separation),
            reason: 'trial $trial at $separation',
          );
        }
      }
    }
  });
}
