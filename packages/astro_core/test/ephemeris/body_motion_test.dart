// ZOD-EPH-005: how a body is moving, from the sign of the speed the ephemeris
// returns; the node is always mean retrograde (spec "Retrograde").
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

BodyMotion _motion(Body body, double speed) =>
    motionOf(body, EclipticPosition(longitude: 10, speed: speed));

final _physical = [
  for (final body in Body.values)
    if (body != Body.node) body,
];

void main() {
  test('a negative speed is retrograde for every physical body', () {
    for (final body in _physical) {
      for (final speed in [-1.2, -1e-12]) {
        expect(
          _motion(body, speed),
          BodyMotion.retrograde,
          reason: '${body.name} $speed',
        );
      }
    }
  });

  test('zero, minus zero and a positive speed are direct', () {
    for (final body in _physical) {
      for (final speed in [0.0, -0.0, 1e-12, 0.98]) {
        expect(
          _motion(body, speed),
          BodyMotion.direct,
          reason: '${body.name} $speed',
        );
      }
    }
  });

  test('the node is mean retrograde whatever its speed', () {
    for (final speed in [-0.05, 0.0, 0.05]) {
      expect(
        _motion(Body.node, speed),
        BodyMotion.meanRetrograde,
        reason: '$speed',
      );
    }
  });
}
