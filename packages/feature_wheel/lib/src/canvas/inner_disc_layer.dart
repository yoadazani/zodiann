import 'dart:ui' show Paint, PaintingStyle;

import '../geometry/wheel_proportions.dart';
import 'wheel_layer.dart';

/// The inner disc (the kit's `.inner`): `bg-raised`, outlined in `line`.
///
/// It is a layer of its own because the kit draws the disc, then the aspect
/// chords, then the bodies: ZOD-WHL-007 paints between this layer and the
/// body markers.
final class InnerDiscLayer implements WheelLayer {
  /// The inner disc layer.
  const InnerDiscLayer();

  @override
  void paint(WheelPaintContext context) {
    final g = context.geometry;
    final radius = g.ringRadius(g.proportions.innerDiscRadius);
    // One kit unit, so the stroke scales with R like everything else.
    final unit = g.radius / WheelProportions.referenceRadius;
    // One Paint per circle: a recording canvas keeps the object it was given.
    context.canvas
      ..drawCircle(
        g.center,
        radius,
        Paint()
          ..style = PaintingStyle.fill
          ..color = context.surfaces.bgRaised,
      )
      ..drawCircle(
        g.center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit
          ..color = context.surfaces.line,
      );
  }
}
