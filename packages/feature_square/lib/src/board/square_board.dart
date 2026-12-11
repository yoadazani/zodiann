import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../canvas/square_canvas.dart';
import '../state/square_clock.dart';
import '../state/square_derived.dart';
import '../state/square_show_today.dart';
import '../state/square_state.dart';
import '../today/square_today_host.dart';

/// The square on screen: the canvas drawn from the screen's state and today's
/// cell, where a tap selects the cell (ZOD-SQR-010, SQ-16).
///
/// It needs a `SquareTodayHost` above it. The caller chooses [cellSize]
/// (SQ-20) and provides the scrolling.
class SquareBoard extends ConsumerWidget {
  /// A board with cells of [cellSize] logical pixels.
  const SquareBoard({super.key, required this.cellSize});

  /// The side of one cell's own area.
  final double cellSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A state field that changes a label must be listed here too.
    final (mode, size, anchor, selectedCell) = ref.watch(
      squareStateProvider.select(
        (s) => (s.mode, s.size, s.anchor, s.selectedCell),
      ),
    );
    final zone = ref.watch(squareTimeZoneProvider);

    void select(int cell) {
      // The square may have shrunk since the tapped frame was drawn.
      final current = ref.read(squareStateProvider).size;
      if (!squareSelectionIsValid(size: current, selectedCell: cell)) return;
      ref.read(squareStateProvider.notifier).select(cell);
    }

    return ValueListenableBuilder<int?>(
      valueListenable: SquareTodayHost.of(context),
      builder: (context, todayCell, _) => SquareCanvas(
        mode: mode,
        side: size,
        anchor: anchor,
        stepHours: squareStepHours,
        zone: zone,
        cellSize: cellSize,
        selectedCell: selectedCell,
        todayCell: todayCell,
        onCellTap: select,
      ),
    );
  }
}
