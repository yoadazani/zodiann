import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_ui/shared_ui.dart'
    show AspectColors, BodyColors, ZodiacColors, ZodiannSurfaces;

import '../geometry/wheel_geometry.dart';
import '../geometry/wheel_proportions.dart';
import '../state/wheel_state.dart';
import 'wheel_layer.dart';
import 'wheel_text_cache.dart';

/// The one painter of the whole wheel (ARCH-5): it fits the drawing into its
/// box and runs its [layers] in order. It reads no provider; everything it
/// draws is a function of its fields.
class WheelPainter extends CustomPainter {
  /// A painter for [state], drawn with the [proportions] table.
  const WheelPainter({
    required this.proportions,
    required this.state,
    required this.surfaces,
    required this.zodiac,
    required this.bodyColors,
    required this.aspectColors,
    required this.glyphStyle,
    required this.labelStyle,
    required this.textDirection,
    required this.layers,
    required this.text,
  });

  /// The desktop or compact table.
  final WheelProportions proportions;

  /// The screen state.
  final WheelState state;

  /// The theme's surface colours.
  final ZodiannSurfaces surfaces;

  /// The element colours and sign tint (MASTER §2.3), handed to layers.
  final ZodiacColors zodiac;

  /// The body colours, handed to layers.
  final BodyColors bodyColors;

  /// The aspect colours, handed to layers.
  final AspectColors aspectColors;

  /// The glyph text role, handed to layers.
  final TextStyle glyphStyle;

  /// The label text role, handed to layers.
  final TextStyle labelStyle;

  /// The direction handed to layers (LTR, L-6).
  final TextDirection textDirection;

  /// The paint steps, bottom first.
  final List<WheelLayer> layers;

  /// The labels kept between paints. The canvas owns it; it is not part of
  /// what is drawn, so [shouldRepaint] ignores it.
  final WheelTextCache text;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = WheelGeometry.fit(size, proportions);
    if (geometry.radius <= 0) return;
    final context = WheelPaintContext(
      canvas: canvas,
      geometry: geometry,
      state: state,
      surfaces: surfaces,
      zodiac: zodiac,
      bodyColors: bodyColors,
      aspectColors: aspectColors,
      glyphStyle: glyphStyle,
      labelStyle: labelStyle,
      textDirection: textDirection,
      text: text,
    );
    for (final layer in layers) {
      layer.paint(context);
    }
    text.endPaint();
  }

  @override
  bool shouldRepaint(WheelPainter oldDelegate) =>
      oldDelegate.proportions != proportions ||
      oldDelegate.state != state ||
      oldDelegate.surfaces != surfaces ||
      oldDelegate.zodiac != zodiac ||
      oldDelegate.bodyColors != bodyColors ||
      oldDelegate.aspectColors != aspectColors ||
      oldDelegate.glyphStyle != glyphStyle ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textDirection != textDirection ||
      !listEquals(oldDelegate.layers, layers);
}
