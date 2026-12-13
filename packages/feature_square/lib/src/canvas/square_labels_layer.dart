import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'square_border_layer.dart';
import 'square_layer.dart';

/// Each cell's text, centred in the cell: the number or the date, and in date
/// and time mode the time under the date as one centred block.
///
/// A block wider or taller than the space inside its cell's border bands is
/// scaled down to fit, never clipped, so a ring never crosses the text. The
/// design kit's CSS has no such fit logic.
final class SquareLabelsLayer implements SquareLayer {
  /// The labels layer.
  const SquareLabelsLayer();

  @override
  void paint(SquareDrawing drawing) {
    final canvas = drawing.canvas;
    final entries = drawing.labels.entries;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final rect = _textRect(drawing, i + 1);
      final first = entry.primary;
      final second = entry.secondary;
      final width = math.max(first.width, second?.width ?? 0);
      final height = first.height + (second?.height ?? 0);
      final scale = math.min(
        1.0,
        math.min(rect.width / width, rect.height / height),
      );
      final fits = scale >= 1;
      if (!fits) {
        canvas
          ..save()
          ..translate(rect.center.dx, rect.center.dy)
          ..scale(scale);
      }
      // The block's top-left, in the cell's own coordinates when it fits and
      // relative to the cell's centre when it is scaled.
      final origin = fits
          ? rect.center - Offset(width / 2, height / 2)
          : Offset(-width / 2, -height / 2);
      first.paint(canvas, origin + Offset((width - first.width) / 2, 0));
      if (second != null) {
        second.paint(
          canvas,
          origin + Offset((width - second.width) / 2, first.height),
        );
      }
      if (!fits) canvas.restore();
    }
  }

  /// Cell [n] less the bands its border takes.
  Rect _textRect(SquareDrawing drawing, int n) {
    final rect = drawing.geometry.cellRectFor(n);
    final selected = n == drawing.selectedCell;
    final today = n == drawing.todayCell;
    // Only these cells have a border, so the rest skip the list.
    if (n != 1 && !selected && !today) return rect;
    final bands = squareCellBorder(
      selected: selected,
      today: today,
      center: n == 1,
      colors: drawing.colors,
    ).length;
    return rect.deflate(bands * squareBorderWidth);
  }
}
