import 'dart:ui' show Color;

import 'package:shared_ui/shared_ui.dart' show SquareColors;

/// The width of one band of a cell's border (MASTER §8.2).
const double squareBorderWidth = 2;

/// The bands of a cell's inset border, outermost first, each
/// [squareBorderWidth] wide; null is a gap, where the cell's own fill shows.
/// Empty for a plain cell.
///
/// The order from the outside in is selected, today, center (D12). A center
/// cell that is also today is a double today border (SQ-7), and selection
/// keeps that double border inside its own line.
List<Color?> squareCellBorder({
  required bool selected,
  required bool today,
  required bool center,
  required SquareColors colors,
}) {
  final inner = <Color?>[
    if (today && center) ...[
      colors.today,
      null,
      colors.today,
    ] else if (today)
      colors.today
    else if (center)
      colors.center,
  ];
  if (!selected) return inner;
  return [colors.selOuter, if (inner.isEmpty) colors.selInner else ...inner];
}
