import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

// Acceptance criteria 1 and 2 of ZOD-WHL-005 in pixels, not degrees: the
// discs of the kit's four-body cluster (and every other body) do not overlap,
// and the true position of each body is unchanged.

// kit.js BODIES (169-181), in Body order.
const _kit = [
  227.05, 228.69, 216.20, 202.80, 138.45, 143.60, //
  3.74, 61.97, 359.69, 302.87, 326.32,
];

/// The centres of the discs at R = 300 for [proportions], spread by
/// [separation]. [longitudes] are in [Body] order.
List<Offset> _discCentres(
  WheelProportions proportions,
  double separation, [
  List<double> longitudes = _kit,
]) {
  final geometry = WheelGeometry(
    proportions: proportions,
    radius: WheelProportions.referenceRadius,
    center: Offset.zero,
  );
  final shown = spreadBodyLongitudes({
    for (final body in Body.values) body: longitudes[body.index],
  }, separation: separation);
  return [
    for (final body in Body.values)
      geometry.offsetOf(shown[body]!, proportions.bodyDiscRadiusAt),
  ];
}

/// The smallest distance between two disc centres.
double _closestPair(List<Offset> centres) {
  var closest = double.infinity;
  for (var i = 0; i < centres.length; i++) {
    for (var j = i + 1; j < centres.length; j++) {
      closest = closest < (centres[i] - centres[j]).distance
          ? closest
          : (centres[i] - centres[j]).distance;
    }
  }
  return closest;
}

void main() {
  for (final (name, proportions, separation) in [
    ('desktop', WheelProportions.desktop, BodySpread.desktopSeparation),
    ('compact', WheelProportions.compact, BodySpread.compactSeparation),
  ]) {
    test('$name discs do not overlap at $separation degrees', () {
      final diameter =
          2 * proportions.bodyDiscRadius * WheelProportions.referenceRadius;
      expect(
        _closestPair(_discCentres(proportions, separation)),
        greaterThanOrEqualTo(diameter),
      );
    });
  }

  test('the check can fail: at 5 degrees the desktop discs overlap', () {
    const proportions = WheelProportions.desktop;
    final diameter =
        2 * proportions.bodyDiscRadius * WheelProportions.referenceRadius;
    expect(_closestPair(_discCentres(proportions, 5)), lessThan(diameter));
  });

  // The worst cases: every body at one point, and a tight cluster across 0°.
  final clusters = {
    'on one longitude': List.filled(Body.values.length, 100.0),
    'across 0 degrees': [
      for (var i = 0; i < Body.values.length; i++) (358 + 0.4 * i) % 360,
    ],
  };
  for (final (name, proportions, separation) in [
    ('desktop', WheelProportions.desktop, BodySpread.desktopSeparation),
    ('compact', WheelProportions.compact, BodySpread.compactSeparation),
  ]) {
    for (final MapEntry(key: where, value: longitudes) in clusters.entries) {
      test('$name discs do not overlap with all bodies $where', () {
        final diameter =
            2 * proportions.bodyDiscRadius * WheelProportions.referenceRadius;
        expect(
          _closestPair(_discCentres(proportions, separation, longitudes)),
          greaterThanOrEqualTo(diameter),
        );
      });
    }
  }

  test('the compact discs would overlap at the desktop separation', () {
    const proportions = WheelProportions.compact;
    final diameter =
        2 * proportions.bodyDiscRadius * WheelProportions.referenceRadius;
    expect(
      _closestPair(
        _discCentres(
          proportions,
          BodySpread.desktopSeparation,
          clusters['on one longitude']!,
        ),
      ),
      lessThan(diameter),
    );
  });

  test('the true position is not changed by the spread', () {
    final longitudes = {for (final body in Body.values) body: _kit[body.index]};
    final results = computeWheelPositions(
      FakePort(longitudes: longitudes),
      DateTime.utc(2026),
    );
    for (final marker in wheelMarkers(results, separation: 11)) {
      expect(marker.longitude, longitudes[marker.body]);
    }
  });
}
