import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:astro_core/astro_core.dart'
    show SupportedDateRange, normalizeDegrees, signedDegreesBetween;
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

/// The moment a change-date drag shows for the finger's angle (ZOD-WHL-011,
/// WH-9): one day per degree swept counter-clockwise, in absolute time.
///
/// It sums the signed shortest arc between consecutive angles, so full turns
/// count (360 degrees is 360 days), and clamps that sum so the moment stays
/// inside [SupportedDateRange]; reversing the finger leaves a limit at once.
/// A jump of exactly half a turn in one event counts as the negative way
/// (`signedDegreesBetween` returns `[-180, 180)`), as a dead-zone exit on the
/// far side of the centre can produce.
final class WheelDateDrag {
  /// A drag that took hold at [touchAngle] degrees (counter-clockwise from
  /// +x, in `[0, 360)`) while [moment] was shown.
  ///
  /// Throws [ArgumentError] if [moment] is not UTC.
  WheelDateDrag({required double touchAngle, required DateTime moment})
    : _moment = _requireUtc(moment),
      _previous = touchAngle {
    _lower =
        (SupportedDateRange.start.difference(_moment)).inMicroseconds /
        _microsPerDay;
    _upper =
        (SupportedDateRange.end.difference(_moment)).inMicroseconds /
        _microsPerDay;
  }

  static const double _microsPerDay = 86400000000;

  static DateTime _requireUtc(DateTime moment) {
    if (!moment.isUtc) {
      throw ArgumentError.value(moment, 'moment', 'must be UTC');
    }
    return moment;
  }

  final DateTime _moment;
  double _previous;
  double _sweep = 0;
  late final double _lower;
  late final double _upper;

  /// The moment for a finger now at [angle] degrees: the grab's moment plus
  /// one day per degree swept counter-clockwise, within the supported range.
  DateTime momentFor(double angle) {
    _sweep = (_sweep + signedDegreesBetween(_previous, angle)).clamp(
      _lower,
      _upper,
    );
    _previous = angle;
    if (_sweep <= _lower) return SupportedDateRange.start;
    if (_sweep >= _upper) return SupportedDateRange.end;
    return _moment.add(
      Duration(microseconds: (_sweep * _microsPerDay).round()),
    );
  }
}
