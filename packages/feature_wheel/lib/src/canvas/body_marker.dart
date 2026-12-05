import 'package:astro_core/astro_core.dart' show Body, normalizeDegrees;
import 'package:flutter/foundation.dart';

/// One body to mark on the wheel: where it really is and where its disc is
/// drawn.
@immutable
final class BodyMarker {
  /// A marker for [body] at [longitude]. [displayLongitude] is where the disc,
  /// glyph and label go; it defaults to [longitude]. ZOD-WHL-005 sets it to
  /// push close bodies apart (WH-4).
  ///
  /// Both are normalised into `[0, 360)`. Throws [ArgumentError] if either is
  /// NaN or infinite.
  factory BodyMarker(Body body, double longitude, {double? displayLongitude}) =>
      BodyMarker._(
        body,
        normalizeDegrees(longitude),
        normalizeDegrees(displayLongitude ?? longitude),
      );

  const BodyMarker._(this.body, this.longitude, this.displayLongitude);

  /// Which body.
  final Body body;

  /// Its true ecliptic longitude: the connector's start, the dot and the
  /// degree label.
  final double longitude;

  /// Where its disc, glyph, label and connector end are drawn.
  final double displayLongitude;

  @override
  bool operator ==(Object other) =>
      other is BodyMarker &&
      other.body == body &&
      other.longitude == longitude &&
      other.displayLongitude == displayLongitude;

  @override
  int get hashCode => Object.hash(body, longitude, displayLongitude);

  @override
  String toString() =>
      'BodyMarker(${body.name} $longitude, shown at $displayLongitude)';
}
