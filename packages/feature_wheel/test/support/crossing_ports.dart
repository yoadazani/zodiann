import 'package:astro_core/astro_core.dart';

/// An [EphemerisPort] for crossing queries: every body follows [longitude] and
/// [speed] of the days since 2026-01-01, and the bodies asked are recorded.
///
/// Queries need a continuous motion; `FakePort` steps by the hour.
final class FunctionPort implements EphemerisPort {
  /// A port over the two functions.
  FunctionPort({required this.longitude, required this.speed});

  /// Degrees at a time in days; it may leave [0, 360).
  final double Function(double days) longitude;

  /// Degrees a day at a time in days.
  final double Function(double days) speed;

  /// The bodies asked since the last clear.
  final asked = <Body>{};

  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) {
    asked.add(body);
    final days =
        utc.difference(DateTime.utc(2026)).inMicroseconds /
        Duration.microsecondsPerDay;
    return EphemerisSuccess(
      EclipticPosition(
        longitude: normalizeDegrees(longitude(days)),
        speed: speed(days),
      ),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnsupportedError('not used');
}
