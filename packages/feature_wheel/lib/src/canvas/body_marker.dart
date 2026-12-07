import 'package:astro_core/astro_core.dart'
    show Body, BodyMotion, normalizeDegrees;
import 'package:flutter/foundation.dart';

/// One body to mark on the wheel: where it really is and where its disc is
/// drawn.
@immutable
final class BodyMarker {
  /// A marker for [body] at [longitude]. [displayLongitude] is where the disc,
  /// glyph and label go; it defaults to [longitude]. ZOD-WHL-005 sets it to
  /// push close bodies apart (WH-4). [motion] is what `motionOf` gives for
  /// the body; only [BodyMotion.retrograde] is marked on the wheel (WH-5).
  ///
  /// Both longitudes are normalised into `[0, 360)`. Throws [ArgumentError] if
  /// either is NaN or infinite, or if a body with a constant mean retrograde
  /// motion (the node) is given [BodyMotion.retrograde].
  factory BodyMarker(
    Body body,
    double longitude, {
    double? displayLongitude,
    BodyMotion motion = BodyMotion.direct,
  }) {
    if (body.hasConstantMeanRetrograde && motion == BodyMotion.retrograde) {
      throw ArgumentError.value(motion, 'motion', '${body.name} is never ℞');
    }
    return BodyMarker._(
      body,
      normalizeDegrees(longitude),
      normalizeDegrees(displayLongitude ?? longitude),
      motion,
    );
  }

  const BodyMarker._(
    this.body,
    this.longitude,
    this.displayLongitude,
    this.motion,
  );

  /// Which body.
  final Body body;

  /// Its true ecliptic longitude: the connector's start, the dot and the
  /// degree label.
  final double longitude;

  /// Where its disc, glyph, label and connector end are drawn.
  final double displayLongitude;

  /// How it is moving.
  final BodyMotion motion;

  @override
  bool operator ==(Object other) =>
      other is BodyMarker &&
      other.body == body &&
      other.longitude == longitude &&
      other.displayLongitude == displayLongitude &&
      other.motion == motion;

  @override
  int get hashCode => Object.hash(body, longitude, displayLongitude, motion);

  @override
  String toString() =>
      'BodyMarker(${body.name} $longitude, shown at $displayLongitude, '
      '${motion.name})';
}
