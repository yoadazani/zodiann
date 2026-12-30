import 'package:flutter/foundation.dart';
import 'package:gann_core/gann_core.dart'
    show
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        cellDate,
        cellMoment,
        cellNumber,
        formatCellDate,
        formatCellNumber,
        formatCellTime,
        localWallClock;

/// The text of one cell: one line, or two in date and time mode.
@immutable
final class SquareCellLabel {
  /// A label of [primary] over an optional [secondary] line.
  const SquareCellLabel(this.primary, [this.secondary]);

  /// The number or the date.
  final String primary;

  /// The time (`HH:MM`) in date and time mode; null otherwise.
  final String? secondary;

  @override
  bool operator ==(Object other) =>
      other is SquareCellLabel &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode => Object.hash(primary, secondary);

  @override
  String toString() => 'SquareCellLabel($primary, $secondary)';
}

/// What cell [n] says in [mode] (SQ-2 to SQ-4): the number with a thousands
/// separator (`1,771`), the date `d.m.yy` (`4.1.22`), or the date over
/// `HH:MM` in the device zone [zone].
///
/// The date is `d.m.yy`, or `m.d.yy` with [monthFirst] (English month/day/year,
/// L-12; ZOD-L10-010). Cell numbers outside the range
/// `cellDate` and `cellMoment` accept throw [ArgumentError]; a square never
/// asks for one.
SquareCellLabel squareCellLabel({
  required SquareMode mode,
  required OffsetDateTime anchor,
  required int n,
  required int stepHours,
  required LocalTimeZone zone,
  required bool monthFirst,
}) {
  switch (mode) {
    case SquareMode.numbers:
      return SquareCellLabel(formatCellNumber(cellNumber(n)));
    case SquareMode.dates:
      return SquareCellLabel(
        formatCellDate(cellDate(anchor, n), monthFirst: monthFirst),
      );
    case SquareMode.datetime:
      final wall = localWallClock(
        cellMoment(anchor, n, stepHours: stepHours),
        zone,
      );
      return SquareCellLabel(
        formatCellDate(wall, monthFirst: monthFirst),
        formatCellTime(wall),
      );
  }
}
