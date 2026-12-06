import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:astro_core/astro_core.dart' show normalizeDegrees;
import 'package:flutter/foundation.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSize;

import 'wheel_geometry.dart';

/// The angle of [point] about [center], in degrees, counter-clockwise from
/// the +x axis, in `[0, 360)` (screen y grows downwards). Undefined at the centre itself:
/// test [inDeadZone] first.
double touchAngle(Offset point, Offset center) {
  final d = point - center;
  return normalizeDegrees(math.atan2(-d.dy, d.dx) * 180 / math.pi);
}

/// Whether a drag may start at [point] (ZOD-WHL-010, D4): within the outer
/// sign ring plus `ZodiannSize.wheelDragSlop`. False for a zero-radius
/// geometry.
bool wheelDragStartsAt(Offset point, WheelGeometry g) {
  if (g.radius <= 0) return false;
  final limit =
      g.ringRadius(g.proportions.signBandOuter) + ZodiannSize.wheelDragSlop;
  return (point - g.center).distance <= limit;
}

/// Whether [point] is too close to the centre for a stable angle (D5).
bool inDeadZone(Offset point, WheelGeometry g) =>
    (point - g.center).distance <= ZodiannSize.wheelDragDeadZone;

/// A drag's grab point (D2): the touch angle and the pointer longitude when
/// the drag took hold. The longitude that was under the finger stays under it.
@immutable
final class WheelDragAnchor {
  /// An anchor at [touchAngle] degrees with [pointerLongitude] under the
  /// pointer.
  const WheelDragAnchor({
    required this.touchAngle,
    required this.pointerLongitude,
  });

  /// The touch angle at the grab, in degrees.
  final double touchAngle;

  /// The pointer longitude at the grab, in `[0, 360)`.
  final double pointerLongitude;

  /// The pointer longitude for a finger now at [angle] degrees, in
  /// `[0, 360)`: `P0 + a0 − a`.
  double longitudeFor(double angle) =>
      normalizeDegrees(pointerLongitude + touchAngle - angle);
}
