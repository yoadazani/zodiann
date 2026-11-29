// ZOD-CRS-004 test support: a port with one synthetic motion per body.
import 'package:astro_core/astro_core.dart';

import 'function_port.dart';

/// A port with one synthetic motion per body that records what it is asked.
/// A body without a motion is a test error: [position] throws [StateError].
final class BodiesPort implements EphemerisPort {
  BodiesPort(this.motions, {UtcRange? covered})
    : coveredRange =
          covered ?? UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  final Map<Body, FunctionPort> motions;

  /// Every [position] call, in order.
  final asked = <(Body, DateTime)>[];

  @override
  final UtcRange coveredRange;

  @override
  EphemerisResult position(Body body, DateTime utc) {
    asked.add((body, utc));
    final motion =
        motions[body] ?? (throw StateError('no motion for ${body.name}'));
    return motion.position(body, utc);
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnsupportedError('not used');
}

/// Motion at [speed] degrees a day from [start] degrees at day 0.
FunctionPort linear(
  double start,
  double speed, {
  bool Function(DateTime utc)? failWhen,
}) => FunctionPort(
  longitude: (d) => start + speed * d,
  speed: (_) => speed,
  failWhen: failWhen,
);

/// Ten distinct motions, one for each body except the Moon: body number `i` of
/// `AllExceptMoon().included` starts at `10.25 + 3 * i` degrees and moves
/// `0.3 + 0.07 * i` degrees a day; the node moves `-0.05`.
BodiesPort tenBodies() {
  final bodies = const AllExceptMoon().included;
  return BodiesPort({
    for (var i = 0; i < bodies.length; i++)
      bodies[i]: linear(
        10.25 + 3 * i,
        bodies[i] == Body.node ? -0.05 : 0.3 + 0.07 * i,
      ),
  });
}
