import 'body.dart';
import 'ecliptic_position.dart';

/// How a body is moving, for marking it (spec "Retrograde", WH-5, WH-15).
enum BodyMotion {
  /// The longitude is not decreasing.
  direct,

  /// The longitude is decreasing. The wheel's ℞ mark is for this value only.
  retrograde,

  /// The fixed "℞ Mean" state of the mean lunar node: listed in the positions
  /// table, never marked on the wheel.
  meanRetrograde,
}

/// The motion of [body] at [position].
///
/// A body with `Body.hasConstantMeanRetrograde` is always
/// [BodyMotion.meanRetrograde]. Otherwise a negative
/// [EclipticPosition.speed], as the ephemeris returned it, is
/// [BodyMotion.retrograde], and zero is [BodyMotion.direct]. The direction is
/// never worked out from two positions.
BodyMotion motionOf(Body body, EclipticPosition position) {
  if (body.hasConstantMeanRetrograde) return BodyMotion.meanRetrograde;
  return position.speed < 0 ? BodyMotion.retrograde : BodyMotion.direct;
}
