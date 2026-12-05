import 'dart:ui' show Paint, PaintingStyle, Path, StrokeCap;

import 'package:flutter/painting.dart' show Offset;

import 'wheel_layer.dart';

/// The fixed pointer at 12 o'clock (ZOD-WHL-009, WH-7) and the centre dot: a
/// line across the sign band, a triangle above the rim, and the kit's `.hub`,
/// all in `accent`.
///
/// It never reads the pointer longitude: the wheel rotates under it. It is
/// the top layer, as in `kit.js` `wheelSVG`.
final class PointerLayer implements WheelLayer {
  /// The pointer layer.
  const PointerLayer();

  @override
  void paint(WheelPaintContext context) {
    final g = context.geometry;
    final p = g.proportions;
    final accent = context.surfaces.accent;

    Offset above(double ring, [double aside = 0]) =>
        g.center + Offset(g.ringRadius(aside), -g.ringRadius(ring));

    final base = p.pointerBaseRadius;
    final left = above(base, -p.pointerHalfWidth);
    final right = above(base, p.pointerHalfWidth);
    final tip = above(p.pointerTipRadius);

    // One Paint per draw: a recording canvas keeps the object it was given.
    context.canvas
      ..drawLine(
        above(p.signBandOuter),
        above(p.signSeparatorInner),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = g.ringRadius(p.pointerLineStroke)
          ..color = accent,
      )
      ..drawPath(
        Path()
          ..moveTo(left.dx, left.dy)
          ..lineTo(right.dx, right.dy)
          ..lineTo(tip.dx, tip.dy)
          ..close(),
        Paint()
          ..style = PaintingStyle.fill
          ..color = accent,
      )
      ..drawCircle(
        g.center,
        g.ringRadius(p.hubRadius),
        Paint()
          ..style = PaintingStyle.fill
          ..color = accent,
      );
  }
}
