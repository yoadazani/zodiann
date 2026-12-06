import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSize;

void main() {
  const center = Offset(200, 200);
  const geometry = WheelGeometry(
    proportions: WheelProportions.desktop,
    radius: 150,
    center: center,
  );

  Offset at(double degrees, double r) {
    final a = degrees * math.pi / 180;
    return center + Offset(r * math.cos(a), -r * math.sin(a));
  }

  group('touchAngle', () {
    test('reads 3, 12, 9 and 6 o\'clock as 0, 90, 180 and 270 degrees', () {
      expect(
        touchAngle(center + const Offset(10, 0), center),
        closeTo(0, 1e-9),
      );
      expect(
        touchAngle(center + const Offset(0, -10), center),
        closeTo(90, 1e-9),
      );
      expect(
        touchAngle(center + const Offset(-10, 0), center),
        closeTo(180, 1e-9),
      );
      expect(
        touchAngle(center + const Offset(0, 10), center),
        closeTo(270, 1e-9),
      );
    });
  });

  group('WheelDragAnchor', () {
    test('returns the start longitude at the start angle', () {
      final anchor = WheelDragAnchor(touchAngle: 40, pointerLongitude: 100);
      expect(anchor.longitudeFor(40), 100);
    });

    test('a counter-clockwise move lowers the longitude', () {
      final anchor = WheelDragAnchor(touchAngle: 40, pointerLongitude: 100);
      expect(anchor.longitudeFor(70), closeTo(70, 1e-9));
    });

    test('a clockwise move raises the longitude', () {
      final anchor = WheelDragAnchor(touchAngle: 40, pointerLongitude: 100);
      expect(anchor.longitudeFor(10), closeTo(130, 1e-9));
    });

    test('crossing 0 degrees wraps without a jump', () {
      final anchor = WheelDragAnchor(touchAngle: 0, pointerLongitude: 10);
      expect(anchor.longitudeFor(30), closeTo(340, 1e-9));
    });

    test('a full turn returns the start longitude', () {
      final anchor = WheelDragAnchor(touchAngle: 17, pointerLongitude: 123);
      expect(anchor.longitudeFor(17 + 360), closeTo(123, 1e-9));
    });

    test('the result is always in [0, 360)', () {
      final anchor = WheelDragAnchor(touchAngle: 0, pointerLongitude: 5);
      for (var a = -720.0; a <= 720; a += 7.3) {
        final l = anchor.longitudeFor(a);
        expect(l, greaterThanOrEqualTo(0));
        expect(l, lessThan(360));
      }
    });
  });

  group('wheelDragStartsAt', () {
    final limit =
        WheelProportions.desktop.signBandOuter * 150 +
        ZodiannSize.wheelDragSlop;

    test('is true just inside the outer ring plus the slop', () {
      expect(wheelDragStartsAt(at(30, limit - 0.5), geometry), isTrue);
    });

    test('is false just beyond it', () {
      expect(wheelDragStartsAt(at(30, limit + 0.5), geometry), isFalse);
    });

    test('is false for a zero-radius geometry', () {
      final empty = WheelGeometry(
        proportions: WheelProportions.desktop,
        radius: 0,
        center: Offset.zero,
      );
      expect(wheelDragStartsAt(Offset.zero, empty), isFalse);
    });
  });

  group('inDeadZone', () {
    test('is true at 7 px and false at 9 px', () {
      expect(inDeadZone(at(10, 7), geometry), isTrue);
      expect(inDeadZone(at(10, 9), geometry), isFalse);
    });

    test('is true at the centre itself', () {
      expect(inDeadZone(center, geometry), isTrue);
    });
  });
}
