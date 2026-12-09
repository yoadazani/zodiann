import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart' show ZodiannStates, ZodiannSurfaces;

import '../geometry/wheel_geometry.dart';
import '../geometry/wheel_proportions.dart';

/// The dashed `focus` ring outside the wheel's rim, drawn while the wheel
/// holds keyboard focus (ZOD-WHL-012, WH-10, MASTER §7.2).
///
/// It fills the box it is given and fits the same geometry the canvas does,
/// so the two cannot disagree. It takes no pointer events.
class WheelFocusRing extends StatelessWidget {
  /// A ring for a canvas drawn with [proportions].
  const WheelFocusRing({super.key, required this.proportions});

  /// The table the canvas is drawn with.
  final WheelProportions proportions;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: WheelFocusRingPainter(
        proportions: proportions,
        color: Theme.of(context).extension<ZodiannSurfaces>()!.focus,
      ),
    ),
  );
}

/// Paints the ring of [WheelFocusRing].
class WheelFocusRingPainter extends CustomPainter {
  /// A painter for a canvas drawn with [proportions], in [color].
  const WheelFocusRingPainter({required this.proportions, required this.color});

  /// The table the canvas is drawn with.
  final WheelProportions proportions;

  /// The `focus` colour.
  final Color color;

  // A design gap: MASTER names only "dashed". 6 px dash, 4 px gap.
  static const double _dash = 6;
  static const double _gap = 4;

  /// One dash and one gap, in pixels along the ring.
  static const double pattern = _dash + _gap;

  /// The ring for [g]: its radius, and each dash as a start angle and sweep
  /// in radians. Empty for a zero-radius geometry.
  static ({double radius, List<({double start, double sweep})> dashes}) ringFor(
    WheelGeometry g,
  ) {
    if (g.radius <= 0) return (radius: 0, dashes: const []);
    final radius =
        g.ringRadius(g.proportions.signBandOuter) +
        ZodiannStates.focusRingGap +
        ZodiannStates.focusRingWidth / 2;
    final count = math.max(1, (2 * math.pi * radius / pattern).round());
    final step = 2 * math.pi / count;
    return (
      radius: radius,
      dashes: [
        for (var i = 0; i < count; i++)
          (start: i * step, sweep: step * _dash / pattern),
      ],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = WheelGeometry.fit(size, proportions);
    final ring = ringFor(g);
    final rect = Rect.fromCircle(center: g.center, radius: ring.radius);
    for (final dash in ring.dashes) {
      // One Paint per draw: a recording canvas keeps the object it was given.
      canvas.drawArc(
        rect,
        dash.start,
        dash.sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ZodiannStates.focusRingWidth
          ..strokeCap = StrokeCap.butt
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(WheelFocusRingPainter old) =>
      old.proportions != proportions || old.color != color;
}
