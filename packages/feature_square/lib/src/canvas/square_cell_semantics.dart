import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show ValueChanged, ValueKey;
import 'package:gann_core/gann_core.dart' show spiralNumberAt;

import '../board/square_cell_labels.dart';
import 'square_grid_geometry.dart';

/// What the canvas needs to give each cell its own semantics node
/// (ZOD-SQR-011, NFR-X2).
///
/// The callbacks are kept with the cached nodes, so they must read their state
/// when called.
final class SquareCellSemantics {
  /// The semantics of one square.
  const SquareCellSemantics({
    required this.labels,
    required this.todayLabel,
    required this.notSelectedLabel,
    required this.textDirection,
    required this.onSelect,
    required this.onFocused,
  });

  /// What each cell says.
  final SquareCellLabels labels;

  /// Added to today's cell.
  final String todayLabel;

  /// Added to every cell that is not selected: the selected flag alone gives a
  /// screen reader on Android nothing to say for those.
  final String notSelectedLabel;

  /// The language's direction, for the labels. The cells are always in
  /// left-to-right order.
  final TextDirection textDirection;

  /// Selects a cell.
  final ValueChanged<int> onSelect;

  /// Called when a cell gains the screen reader's focus.
  final ValueChanged<int> onFocused;

  /// One node per cell, row by row and left to right.
  List<CustomPainterSemantics> nodes(
    SquareGridGeometry geometry, {
    required int? selectedCell,
    required int? todayCell,
  }) => labels.nodes(
    (
      geometry,
      selectedCell,
      todayCell,
      todayLabel,
      notSelectedLabel,
      textDirection,
    ),
    () => _build(geometry, selectedCell, todayCell),
  );

  List<CustomPainterSemantics> _build(
    SquareGridGeometry geometry,
    int? selectedCell,
    int? todayCell,
  ) {
    final side = geometry.side;
    final half = (side - 1) ~/ 2;
    CustomPainterSemantics node(int col, int row) {
      final n = spiralNumberAt(col - half, row - half);
      final selected = n == selectedCell;
      return CustomPainterSemantics(
        key: ValueKey(n),
        rect: geometry.cellRect(col, row),
        properties: SemanticsProperties(
          label: [
            labels[n],
            if (n == todayCell) todayLabel,
            if (!selected) notSelectedLabel,
          ].join(', '),
          textDirection: textDirection,
          sortKey: OrdinalSortKey((row * side + col).toDouble()),
          button: true,
          selected: selected,
          onTap: () => onSelect(n),
          onDidGainAccessibilityFocus: () => onFocused(n),
        ),
      );
    }

    return [
      for (var row = 0; row < side; row++)
        for (var col = 0; col < side; col++) node(col, row),
    ];
  }
}
