import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Brightness, ThemeData;

import 'package:shared_ui/shared_ui.dart';

import '../support/wheel_harness.dart';

// MASTER §7.2's printed inner-disc fractions, not read from the table object.
const _printed = {'desktop': 0.453, 'compact': 0.373};
const _tables = {
  'desktop': WheelProportions.desktop,
  'compact': WheelProportions.compact,
};

// (box, R, centre): the kit viewBox at 1:1 and at half size.
const _boxes = [
  (Size(644, 656), 300.0, Offset(322, 334)),
  (Size(322, 328), 150.0, Offset(161, 167)),
];

bool Function(Symbol, List<dynamic>) _circle({
  required Offset center,
  required double radius,
  required double tolerance,
  required PaintingStyle style,
  required Color color,
  double? width,
}) => (method, args) {
  if (method != #drawCircle) return false;
  final c = args[0] as Offset;
  final r = args[1] as double;
  final paint = args[2] as Paint;
  return (c.dx - center.dx).abs() < 1e-6 &&
      (c.dy - center.dy).abs() < 1e-6 &&
      (r - radius).abs() <= tolerance &&
      paint.style == style &&
      paint.color.toARGB32() == color.toARGB32() &&
      (width == null || (paint.strokeWidth - width).abs() < 1e-6);
};

void main() {
  for (final name in _tables.keys) {
    for (final (box, r, center) in _boxes) {
      for (final (brightness, ThemeData theme) in [
        (Brightness.dark, ZodiannTheme.graphite),
        (Brightness.light, ZodiannTheme.porcelain),
      ]) {
        testWidgets('$name ${brightness.name} at ${box.width.toInt()}: the '
            'disc is filled, then outlined', (tester) async {
          await pumpWheelCanvas(
            tester,
            size: box,
            proportions: _tables[name]!,
            brightness: brightness,
            layers: const [InnerDiscLayer()],
          );
          final s = theme.extension<ZodiannSurfaces>()!;
          expect(
            wheelRenderObject(tester),
            paints
              ..something(
                _circle(
                  center: center,
                  radius: _printed[name]! * r,
                  tolerance: 0.0005 * r,
                  style: PaintingStyle.fill,
                  color: s.bgRaised,
                ),
              )
              ..something(
                _circle(
                  center: center,
                  radius: _printed[name]! * r,
                  tolerance: 0.0005 * r,
                  style: PaintingStyle.stroke,
                  color: s.line,
                  width: r / 300,
                ),
              ),
          );
          expect(
            wheelRenderObject(tester),
            paintsExactlyCountTimes(#drawCircle, 2),
          );
        });
      }
    }
  }
}
