import 'package:flutter/foundation.dart' show immutable;
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_ui/shared_ui.dart' show ZodiannBreakpoint;

import '../canvas/square_grid_geometry.dart';

/// The cell sizes of one mode: the normal size at each breakpoint and the
/// smallest a cell may shrink to (SQ-20, MASTER §8.2).
typedef _ModeSizes = ({
  double desktop,
  double tablet,
  double phone,
  double minimum,
});

const _ModeSizes _numbers = (desktop: 50, tablet: 52, phone: 38, minimum: 30);
const _ModeSizes _dates = (desktop: 52, tablet: 52, phone: 44, minimum: 40);
const _ModeSizes _datetime = (desktop: 58, tablet: 58, phone: 50, minimum: 46);

/// The kit's label sizes on a phone (`square.html`, `font`).
const double _phoneNumberFontSize = 12;
const double _phoneDateFontSize = 11;

/// What the square is drawn with at a given width. Compares by value.
@immutable
final class SquareCellSizing {
  /// A sizing.
  const SquareCellSizing({
    required this.cellSize,
    required this.scrolls,
    this.labelFontSize,
  });

  /// The side of one cell's own area, a whole number of logical pixels.
  final double cellSize;

  /// Whether the grid is wider than the width it was sized for.
  final bool scrolls;

  /// The size of the cells' text, or null for the theme's cell style.
  final double? labelFontSize;

  @override
  bool operator ==(Object other) =>
      other is SquareCellSizing &&
      other.cellSize == cellSize &&
      other.scrolls == scrolls &&
      other.labelFontSize == labelFontSize;

  @override
  int get hashCode => Object.hash(cellSize, scrolls, labelFontSize);

  @override
  String toString() =>
      'SquareCellSizing(cellSize: $cellSize, scrolls: $scrolls, '
      'labelFontSize: $labelFontSize)';
}

/// The cell size for a [side] × [side] square in [mode] when the grid has
/// [availableWidth] to fit in (SQ-20).
///
/// Cells have a normal size per [breakpoint] and never grow past it. They
/// shrink, down to the mode's minimum, only to avoid scrolling; when even the
/// minimum does not fit they go back to the normal size and the square
/// scrolls.
SquareCellSizing squareCellSizing({
  required SquareMode mode,
  required int side,
  required ZodiannBreakpoint breakpoint,
  required double availableWidth,
}) {
  final sizes = switch (mode) {
    SquareMode.numbers => _numbers,
    SquareMode.dates => _dates,
    SquareMode.datetime => _datetime,
  };
  final normal = switch (breakpoint) {
    ZodiannBreakpoint.desktop => sizes.desktop,
    ZodiannBreakpoint.tablet => sizes.tablet,
    ZodiannBreakpoint.phone => sizes.phone,
  };
  final labelFontSize = breakpoint != ZodiannBreakpoint.phone
      ? null
      : mode == SquareMode.numbers
      ? _phoneNumberFontSize
      : _phoneDateFontSize;
  SquareCellSizing sizing(double cellSize, {bool scrolls = false}) =>
      SquareCellSizing(
        cellSize: cellSize,
        scrolls: scrolls,
        labelFontSize: labelFontSize,
      );

  final normalGrid = SquareGridGeometry(side: side, cellSize: normal).gridSize;
  if (normalGrid <= availableWidth) return sizing(normal);
  // The grid is the cells plus side + 1 lines: the gaps and the border.
  final fit = ((availableWidth - (side + 1) * squareLineWidth) / side)
      .floorToDouble();
  if (fit >= sizes.minimum) return sizing(fit);
  return sizing(normal, scrolls: true);
}

/// The cell size of the image export (ZOD-XLS-015) for a square in [mode]: the
/// live screen's normal size at tablet width (52, 52 and 58). The export has no
/// window to fit, so it does not use the screen's adaptive size.
double squareExportCellSize(SquareMode mode) => switch (mode) {
  SquareMode.numbers => _numbers.tablet,
  SquareMode.dates => _dates.tablet,
  SquareMode.datetime => _datetime.tablet,
};
