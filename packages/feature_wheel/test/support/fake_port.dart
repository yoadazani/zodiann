import 'package:astro_core/astro_core.dart';

/// An [EphemerisPort] for tests: each body sits at `base + index·10 + day`
/// degrees (so the position depends on the moment), and every call is counted.
/// Bodies in [failing] return [OutsideSupportedRange].
final class FakePort implements EphemerisPort {
  /// A port that fails for [failing].
  FakePort({this.failing = const {}});

  /// The bodies that fail.
  final Set<Body> failing;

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
    final day = utc.difference(DateTime.utc(2026)).inHours / 24;
    return EphemerisSuccess(
      EclipticPosition(
        longitude: normalizeDegrees(body.index * 10 + day),
        speed: 1,
      ),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}
