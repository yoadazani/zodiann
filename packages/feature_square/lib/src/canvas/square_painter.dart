import 'dart:ui' show Canvas, Size;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show CustomPainter;
import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannSurfaces;

import 'square_grid_geometry.dart';
import 'square_label_cache.dart';
import 'square_layer.dart';

/// The one painter of the whole square (ARCH-5): it runs its [layers] in
/// order over the grid. It reads no provider; everything it draws is a
/// function of its fields.
class SquarePainter extends CustomPainter {
  /// A painter for the square [labels] was built for.
  const SquarePainter({
    required this.colors,
    required this.surfaces,
    required this.labels,
    required this.layers,
  });

  /// Where each cell is: the geometry the labels were built for, so the two
  /// cannot disagree.
  SquareGridGeometry get geometry => labels.geometry;

  /// The cell colours.
  final SquareColors colors;

  /// The theme's surface colours.
  final ZodiannSurfaces surfaces;

  /// The cells' text, laid out. Replacing it (a new mode, anchor, size or
  /// style) is what makes the painter repaint.
  final SquareLabelCache labels;

  /// The paint steps, bottom first.
  final List<SquareLayer> layers;

  @override
  void paint(Canvas canvas, Size size) {
    final drawing = SquareDrawing(
      canvas: canvas,
      geometry: geometry,
      colors: colors,
      surfaces: surfaces,
      labels: labels,
    );
    for (final layer in layers) {
      layer.paint(drawing);
    }
  }

  @override
  bool shouldRepaint(SquarePainter oldDelegate) =>
      !identical(oldDelegate.labels, labels) ||
      oldDelegate.geometry != geometry ||
      oldDelegate.colors != colors ||
      oldDelegate.surfaces != surfaces ||
      !listEquals(oldDelegate.layers, layers);
}
