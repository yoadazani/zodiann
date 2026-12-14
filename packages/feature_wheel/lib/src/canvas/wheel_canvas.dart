import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        AspectColors,
        BodyColors,
        ZodiacColors,
        ZodiannSurfaces,
        ZodiannTextStyles;

import '../geometry/wheel_proportions.dart';
import '../state/wheel_state.dart';
import 'degree_scale_layer.dart';
import 'inner_disc_layer.dart';
import 'pointer_layer.dart';
import 'sign_ring_layer.dart';
import 'wheel_layer.dart';
import 'wheel_painter.dart';
import 'wheel_text_cache.dart';

/// The wheel's single canvas (ARCH-5, L-6): one [RepaintBoundary] around one
/// [CustomPaint], in a fixed LTR island so the drawing never mirrors.
///
/// It fills the space it is given, the drawing fitted and centred in it. With
/// one unbounded side it takes that side from the other and the drawing's
/// aspect ratio; with both unbounded it is empty.
class WheelCanvas extends StatefulWidget {
  /// A canvas drawing [state] with the [proportions] table.
  const WheelCanvas({
    super.key,
    required this.proportions,
    required this.state,
    this.layers = const [
      SignRingLayer(),
      DegreeScaleLayer(),
      InnerDiscLayer(),
      PointerLayer(),
    ],
  });

  /// The desktop or compact table.
  final WheelProportions proportions;

  /// The screen state.
  final WheelState state;

  /// The paint steps, bottom first.
  final List<WheelLayer> layers;

  @override
  State<WheelCanvas> createState() => _WheelCanvasState();
}

class _WheelCanvasState extends State<WheelCanvas> {
  final _text = WheelTextCache();

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_text.clear);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_text.clear);
    _text.dispose();
    super.dispose();
  }

  Size _sizeFor(BoxConstraints c) {
    final aspect = widget.proportions.aspectRatio;
    if (c.hasBoundedWidth && c.hasBoundedHeight) return c.biggest;
    if (c.hasBoundedWidth) return Size(c.maxWidth, c.maxWidth / aspect);
    if (c.hasBoundedHeight) return Size(c.maxHeight * aspect, c.maxHeight);
    return Size.zero;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => RepaintBoundary(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) => CustomPaint(
            size: _sizeFor(constraints),
            painter: WheelPainter(
              proportions: widget.proportions,
              state: widget.state,
              surfaces: Theme.of(context).extension<ZodiannSurfaces>()!,
              zodiac: Theme.of(context).extension<ZodiacColors>()!,
              bodyColors: Theme.of(context).extension<BodyColors>()!,
              aspectColors: Theme.of(context).extension<AspectColors>()!,
              glyphStyle: Theme.of(context)
                  .extension<ZodiannTextStyles>()!
                  .glyph,
              labelStyle: Theme.of(context)
                  .extension<ZodiannTextStyles>()!
                  .micro,
              textDirection: Directionality.of(context),
              layers: widget.layers,
              text: _text,
            ),
          ),
        ),
      ),
    ),
  );
}
