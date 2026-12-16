import 'package:astro_core/astro_core.dart';

/// An [EphemerisPort] for tests: each body sits at `base + index·10 + day`
/// degrees (so the position depends on the moment), and every call is counted.
/// Bodies in [failing] return [OutsideSupportedRange]; bodies in [missing]
/// return [OutOfCoveredRange] (data unavailable).
final class FakePort implements EphemerisPort {
  /// A port that fails for [failing].
  FakePort({
    this.failing = const {},
    this.missing = const {},
    this.longitudes,
    this.speeds,
  });

  /// The bodies that fail.
  final Set<Body> failing;

  /// The bodies whose data is missing.
  final Set<Body> missing;

  /// When set, the speed of each body in it, instead of 1.
  final Map<Body, double>? speeds;

  /// When set, the longitude of each body in it, instead of the default (a body
  /// missing from it keeps the default).
  final Map<Body, double>? longitudes;

  /// How many times `position` was called.
  int calls = 0;

  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) {
    calls++;
    if (failing.contains(body)) {
      return OutsideSupportedRange(
        requested: utc,
        supported: SupportedDateRange.range,
      );
    }
    if (missing.contains(body)) {
      return OutOfCoveredRange(requested: utc, covered: coveredRange);
    }
    final day = utc.difference(DateTime.utc(2026)).inHours / 24;
    return EphemerisSuccess(
      EclipticPosition(
        longitude: longitudes?[body] ?? normalizeDegrees(body.index * 10 + day),
        speed: speeds?[body] ?? 1,
      ),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

/// A port with the Sun at 0°, for tests that build the wheel's state without a
/// position of their own: the state opens on the Sun (ZOD-WHL-023), so the
/// pointer starts at 0 as it did before.
FakePort sunAtZeroPort() => FakePort(longitudes: {Body.sun: 0});
