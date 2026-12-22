import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

/// What a thumbnail cell shows (kit `.mini i`).
enum ThumbnailCell {
  /// No highlight.
  plain,

  /// A blue axis cell.
  axis,

  /// A yellow diagonal cell.
  diagonal,

  /// A gray eighth cell.
  eighth,

  /// The amber center.
  center,
}

/// The most cells per side a thumbnail draws, as the design's `miniSquare`
/// does: a larger square's pattern is the same rays at 1 px a cell.
const int thumbnailMaxSide = 13;

/// The thumbnail's cells, row-major (x right, y down), for a square of [size]
/// with [highlights] (ZOD-DAT-001).
///
/// `min(size, 13)` per side. A cell is coloured by `classifyHighlight` only
/// when [highlights] has the category's rule, as on the Square canvas.
List<ThumbnailCell> thumbnailCells(int size, List<HighlightRule> highlights) {
  final side = math.min(size, thumbnailMaxSide);
  final half = (side - 1) ~/ 2;
  return List.unmodifiable([
    for (var row = 0; row < side; row++)
      for (var col = 0; col < side; col++)
        _cellAt(col - half, row - half, highlights),
  ]);
}

ThumbnailCell _cellAt(int x, int y, List<HighlightRule> highlights) {
  final cell = spiralCell(spiralNumberAt(x, y));
  if (cell.isCenter) return ThumbnailCell.center;
  final category = classifyHighlight(cell);
  if (category == null || highlightRuleFor(category, highlights) == null) {
    return ThumbnailCell.plain;
  }
  return switch (category) {
    HighlightCategory.axis => ThumbnailCell.axis,
    HighlightCategory.diagonal => ThumbnailCell.diagonal,
    HighlightCategory.eighth => ThumbnailCell.eighth,
  };
}

/// A saved square's mini thumbnail: its real highlight pattern (ZOD-DAT-001).
///
/// Always left to right, whatever the text direction (SQ-8), and decorative:
/// it adds nothing to the semantics tree.
class SavedSquareThumbnail extends StatelessWidget {
  /// A thumbnail of a square of [size] with [highlights].
  const SavedSquareThumbnail({
    super.key,
    required this.size,
    required this.highlights,
    this.extent = defaultExtent,
  });

  /// The row's thumbnail edge (kit `miniSquare(…, 52)`).
  static const double defaultExtent = 52;

  /// The square's side length in cells (3 to 61).
  final int size;

  /// The square's highlight rules.
  final List<HighlightRule> highlights;

  /// The thumbnail's edge in logical pixels.
  final double extent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<SquareColors>()!;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: extent,
        child: CustomPaint(
          painter: ThumbnailPainter(
            cells: thumbnailCells(size, highlights),
            colors: colors,
          ),
        ),
      ),
    );
  }
}

/// Paints the thumbnail's cells: a hairline-bordered, rounded grid with a 1 px
/// gap (kit `.mini`).
class ThumbnailPainter extends CustomPainter {
  /// A painter for [cells] (row-major, a square count) in [colors].
  const ThumbnailPainter({required this.cells, required this.colors});

  /// The cells, row-major.
  final List<ThumbnailCell> cells;

  /// The theme's square colours.
  final SquareColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const border = ZodiannSize.hairline;
    const gap = ZodiannSize.hairline;
    final side = math.sqrt(cells.length).round();
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(ZodiannRadius.xs),
    );
    canvas.save();
    canvas.clipRRect(frame);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.cellLine);
    final inner = size.width - 2 * border;
    final cell = (inner - (side - 1) * gap) / side;
    for (var row = 0; row < side; row++) {
      for (var col = 0; col < side; col++) {
        final rect = Rect.fromLTWH(
          border + col * (cell + gap),
          border + row * (cell + gap),
          cell,
          cell,
        );
        canvas.drawRect(rect, Paint()..color = _fill(cells[row * side + col]));
      }
    }
    canvas.restore();
    canvas.drawRRect(
      frame.deflate(border / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = border
        ..color = colors.cellLine,
    );
  }

  Color _fill(ThumbnailCell cell) => switch (cell) {
    ThumbnailCell.plain => colors.cellFill,
    ThumbnailCell.axis => colors.axis,
    ThumbnailCell.diagonal => colors.diag,
    ThumbnailCell.eighth => colors.eighthFill,
    ThumbnailCell.center => colors.center,
  };

  @override
  bool shouldRepaint(ThumbnailPainter old) =>
      old.colors != colors || !listEquals(old.cells, cells);
}
