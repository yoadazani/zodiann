import 'dart:ui' show Size;

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

// ZOD-WHL-024 criterion 2: the body glyphs stay legible on a phone (design
// decision D6 rejects the desktop table's size of about 9 px).

/// The body glyph size on a phone [viewWidth] wide. The kit's phone drawing is
/// the view less the 16 px gutters and the panel's 1 px borders.
double _glyphSize(double viewWidth, WheelProportions proportions) =>
    proportions.bodyGlyphSize *
    WheelGeometry.fit(Size(viewWidth - 34, 2000), proportions).radius;

void main() {
  test('the compact glyph is about 15 px on a 390 px phone', () {
    expect(_glyphSize(390, WheelProportions.compact), closeTo(14.9, 0.1));
  });

  test('the compact glyph is 12 px on a 320 px phone', () {
    expect(_glyphSize(320, WheelProportions.compact), closeTo(12.0, 0.1));
  });

  test('the desktop table would give about 9 px on a 390 px phone', () {
    expect(_glyphSize(390, WheelProportions.desktop), closeTo(9.4, 0.1));
  });
}
