import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode;

import 'square_derived.dart';
import 'square_today.dart';

// What "Show up to today / now" does to the square (ZOD-SQR-004, SQ-6). A pure
// function of the mode, the anchor, the instant and the zone: no riverpod, no
// widgets (ARCH-3).

/// The outcome of "Show up to today" (dates) or "Show up to now" (date and
/// time) before anything is applied.
sealed class SquareShowTodayPlan {
  const SquareShowTodayPlan();
}

/// Numbers mode has no today: the button is not shown.
final class SquareShowTodayNotApplicable extends SquareShowTodayPlan {
  /// Numbers mode.
  const SquareShowTodayNotApplicable();
}

/// The anchor is after today (or after now): there is no cell to show.
final class SquareShowTodayAnchorAfter extends SquareShowTodayPlan {
  /// The anchor is after the current moment.
  const SquareShowTodayAnchorAfter();
}

/// Today's cell is inside the largest square.
final class SquareShowTodayFits extends SquareShowTodayPlan {
  /// The smallest valid [side] that holds [cell].
  const SquareShowTodayFits({required this.side, required this.cell});

  /// The side of the smallest valid square (odd, 3 to 61) that holds [cell].
  final int side;

  /// Today's (or now's) cell number.
  final int cell;
}

/// Today's cell is beyond the largest square (more than 3,721 cells away).
final class SquareShowTodayTooFar extends SquareShowTodayPlan {
  /// Today's cell, [cell] > [maxCustomCells].
  const SquareShowTodayTooFar({required this.cell});

  /// Today's (or now's) cell number, beyond the largest square.
  final int cell;
}

/// Plans "Show up to today / now" for a square at [anchor] in [mode].
///
/// Dates mode reads today's date in [zone]; date-and-time mode reads the
/// block that holds [nowUtc] ([stepHours] hours each). The side is the
/// smallest odd side whose square holds the cell, even when the current square
/// is larger (SQ-6: "a custom size that contains it").
SquareShowTodayPlan squareShowTodayPlan({
  required SquareMode mode,
  required OffsetDateTime anchor,
  required DateTime nowUtc,
  required LocalTimeZone zone,
  required int stepHours,
}) {
  if (mode == SquareMode.numbers) return const SquareShowTodayNotApplicable();
  final cell = squareTodayCell(
    mode: mode,
    anchor: anchor,
    nowUtc: nowUtc,
    zone: zone,
    stepHours: stepHours,
  );
  if (cell == null) return const SquareShowTodayAnchorAfter();
  if (cell > maxCustomCells) return SquareShowTodayTooFar(cell: cell);
  return SquareShowTodayFits(
    side: squareSideForCells(cell < minCustomCells ? minCustomCells : cell),
    cell: cell,
  );
}
