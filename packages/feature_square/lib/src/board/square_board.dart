import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;

import '../canvas/square_canvas.dart';
import '../state/square_clock.dart';
import '../state/square_derived.dart';
import '../state/square_state.dart';
import '../today/square_today_host.dart';

/// The square on screen: the canvas drawn from the screen's state and today's
/// cell, where a tap selects the cell (ZOD-SQR-010, SQ-16).
///
/// It needs a `SquareTodayHost` above it. The caller gets [cellSize] and
/// [labelFontSize] from `SquareCellSizer` (SQ-20) and provides the scrolling.
class SquareBoard extends ConsumerWidget {
  /// A board with cells of [cellSize] logical pixels.
  const SquareBoard({super.key, required this.cellSize, this.labelFontSize});

  /// The side of one cell's own area.
  final double cellSize;

  /// The size of the cells' text, or null for the theme's cell style.
  final double? labelFontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A state field that changes a label must be listed here too.
    final (mode, size, anchor, pickedCell) = ref.watch(
      squareStateProvider.select(
        (s) => (s.mode, s.size, s.anchor, s.pickedCell),
      ),
    );
    final zone = ref.watch(squareTimeZoneProvider);

    void select(int cell) {
      // The square may have shrunk since the tapped frame was drawn.
      final current = ref.read(squareStateProvider).size;
      if (!squareSelectionIsValid(size: current, selectedCell: cell)) return;
      ref.read(squareStateProvider.notifier).select(cell);
    }

    final resumes = SquareTodayHost.resumesOf(context);
    return ValueListenableBuilder<int?>(
      valueListenable: SquareTodayHost.of(context),
      builder: (context, todayCell, _) => ValueListenableBuilder<int>(
        valueListenable: resumes,
        builder: (context, returns, _) => SquareCanvas(
          mode: mode,
          side: size,
          anchor: anchor,
          stepHours: squareStepHours,
          zone: zone,
          // Only date-and-time labels read the zone.
          zoneRevision: mode == SquareMode.datetime ? returns : 0,
          cellSize: cellSize,
          labelFontSize: labelFontSize,
          selectedCell: squareShownCell(
            picked: pickedCell,
            today: todayCell,
            size: size,
          ),
          todayCell: todayCell,
          onCellTap: select,
        ),
      ),
    );
  }
}
