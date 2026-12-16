import 'dart:ui' show Canvas, Size;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart'
    show CustomPainter, SemanticsBuilderCallback;
import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannSurfaces;

import 'square_cell_semantics.dart';
import 'square_grid_geometry.dart';
import 'square_label_cache.dart';
import 'square_view.dart';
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
    this.selectedCell,
    this.todayCell,
    this.focusedCell,
    this.semantics,
    this.view,
  }) : super(repaint: view);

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

  /// The selected cell's number, if any.
  final int? selectedCell;

  /// Today's cell number, if any; it may lie outside the square.
  final int? todayCell;

  /// The cell with the keyboard focus, if any.
  final int? focusedCell;

  /// The cells' semantics, or null for no nodes.
  final SquareCellSemantics? semantics;

  /// What is in view; null paints the whole grid. The painter paints the
  /// cells in view and [squareViewMargin] cells around them, and repaints when
  /// the view asks it to.
  final SquareViewState? view;

  // Flutter calls it only while semantics are on.
  @override
  SemanticsBuilderCallback? get semanticsBuilder {
    final cells = semantics;
    if (cells == null) return null;
    return (_) =>
        cells.nodes(geometry, selectedCell: selectedCell, todayCell: todayCell);
  }

  @override
  bool shouldRebuildSemantics(SquarePainter oldDelegate) {
    final before = oldDelegate.semantics;
    final now = semantics;
    if (before == null || now == null) return before != now;
    return !identical(before.labels, now.labels) ||
        oldDelegate.geometry != geometry ||
        oldDelegate.selectedCell != selectedCell ||
        oldDelegate.todayCell != todayCell ||
        before.todayLabel != now.todayLabel ||
        before.notSelectedLabel != now.notSelectedLabel ||
        before.textDirection != now.textDirection;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final seen = view?.view;
    final range = seen == null
        ? null
        : geometry.rangeOf(seen, squareViewMargin);
    if (range != null) view!.painted = range.pixels(geometry);
    final drawing = SquareDrawing(
      canvas: canvas,
      geometry: geometry,
      colors: colors,
      surfaces: surfaces,
      labels: labels,
      selectedCell: selectedCell,
      todayCell: todayCell,
      focusedCell: focusedCell,
      range: range,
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
      oldDelegate.selectedCell != selectedCell ||
      oldDelegate.todayCell != todayCell ||
      oldDelegate.focusedCell != focusedCell ||
      !identical(oldDelegate.view, view) ||
      !listEquals(oldDelegate.layers, layers);
}
