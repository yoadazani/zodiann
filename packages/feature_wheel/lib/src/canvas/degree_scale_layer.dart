import 'dart:ui' show Offset, Paint, PaintingStyle, Path, StrokeCap;

import 'package:flutter/painting.dart' show TextSpan, TextStyle;

import 'wheel_layer.dart';

/// The three tick weights of the degree scale (`kit.js` `wheelSVG`: `t10`,
/// `t5`, and the plain tick).
enum TickClass {
  /// Every degree that is not a multiple of 5: the short tick (5 units).
  degree,

  /// Every multiple of 5° that is not a multiple of 10° (9 units).
  five,

  /// Every multiple of 10° that is not a multiple of 30° (14 units).
  ten,
}

/// One tick of the scale: its degree and its weight.
final class DegreeTick {
  /// The tick at [degree] (1…359, never a multiple of 30°) of class
  /// [tickClass].
  const DegreeTick(this.degree, this.tickClass);

  /// The longitude of the tick, in whole degrees.
  final int degree;

  /// Its weight, which gives its length, width and colour.
  final TickClass tickClass;
}

const int _degreesInCircle = 360;
const int _signDegrees = 30;
const int _tenDegrees = 10;
const int _fiveDegrees = 5;

/// The 348 ticks of the scale, ascending: every whole degree except the
/// multiples of 30°, which are the sign separators (`kit.js:318`).
List<DegreeTick> degreeTicks() => [
  for (var d = 0; d < _degreesInCircle; d++)
    if (d % _signDegrees != 0)
      DegreeTick(
        d,
        d % _tenDegrees == 0
            ? TickClass.ten
            : (d % _fiveDegrees == 0 ? TickClass.five : TickClass.degree),
      ),
];

/// The degree scale (ZOD-WHL-003, WH-2): a tick for every degree except the
/// multiples of 30°, running inward from the sign band's inner edge, and a
/// "10" or "20" label at every multiple of 10° inside each sign.
///
/// The ticks are drawn first, one path per weight, then the labels; no label
/// touches a tick, so this looks as the kit's tick-by-tick order does
/// (`kit.js` `wheelSVG`). It follows the kit's colours and widths (decision
/// P1): the 1° and 5° ticks in `text-3`, the 10° ticks in `text-2` and
/// heavier, the labels in `text-3`. The scale never branches on text
/// direction (L-6): the digits are Western and upright, left to right.
final class DegreeScaleLayer implements WheelLayer {
  /// The degree scale layer.
  const DegreeScaleLayer();

  /// Vertical shift of each label, as a fraction of the label size, that makes
  /// a laid-out text box read as the kit's `dominant-baseline: central`. A
  /// fraction (not pixels) so it scales with the wheel. Measured against the
  /// Chrome reference in ZOD-WHL-003 Task 3: 0 is the best single value
  /// (desktop labels sit about 0.5 px high; see
  /// `test/fixtures/degree_scale/README.md`).
  static const double labelCentringFactor = 0;

  /// The style of a degree label for [context]: the label role at the table's
  /// size (never scaled by the text scale) in `text-3`.
  static TextStyle labelStyleOf(WheelPaintContext context) =>
      context.labelStyle.copyWith(
        fontSize:
            context.geometry.proportions.degreeNumberFontSize *
            context.geometry.radius,
        color: context.surfaces.text3,
      );

  @override
  void paint(WheelPaintContext context) {
    final g = context.geometry;
    final p = g.proportions;
    final surfaces = context.surfaces;
    final pointer = context.pointerLongitude;
    final labelStyle = labelStyleOf(context);

    // One path per weight: a draw call for each of the 348 ticks was most of
    // the raster time of a drag (ZOD-NFR-002).
    final paths = [for (final _ in TickClass.values) Path()];
    final labelled = <int>[];
    for (final tick in degreeTicks()) {
      final length = switch (tick.tickClass) {
        TickClass.degree => p.tickLengthDegree,
        TickClass.five => p.tickLengthFive,
        TickClass.ten => p.tickLengthTen,
      };
      final longitude = tick.degree.toDouble();
      final outer = g.offsetOf(
        longitude,
        p.tickInnerEdge,
        pointerLongitude: pointer,
      );
      final inner = g.offsetOf(
        longitude,
        p.tickInnerEdge - length,
        pointerLongitude: pointer,
      );
      paths[tick.tickClass.index]
        ..moveTo(outer.dx, outer.dy)
        ..lineTo(inner.dx, inner.dy);
      if (tick.tickClass == TickClass.ten) labelled.add(tick.degree);
    }

    for (final tickClass in TickClass.values) {
      final (width, color) = switch (tickClass) {
        TickClass.degree => (p.tickStrokeDegree, surfaces.text3),
        TickClass.five => (p.tickStrokeFive, surfaces.text3),
        TickClass.ten => (p.tickStrokeTen, surfaces.text2),
      };
      context.canvas.drawPath(
        paths[tickClass.index],
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = width * g.radius
          ..color = color,
      );
    }

    for (final degree in labelled) {
      final label = context.text.painterFor(
        TextSpan(text: (degree % _signDegrees).toString(), style: labelStyle),
        textDirection: context.textDirection,
      );
      final centre =
          g.offsetOf(
            degree.toDouble(),
            p.degreeNumberRadius,
            pointerLongitude: pointer,
          ) +
          Offset(0, labelCentringFactor * labelStyle.fontSize!);
      label.paint(
        context.canvas,
        centre - Offset(label.width / 2, label.height / 2),
      );
    }
  }
}
