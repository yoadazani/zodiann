import 'package:gann_core/gann_core.dart'
    show
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        nowCellInDateTimeMode,
        todayCellInDatesMode;

import 'square_derived.dart';

// Today's cell (ZOD-SQR-009, SQ-7). Pure functions of plain values: no
// riverpod, no widgets (ARCH-3).

/// The cell that holds today (dates mode, read in [zone]) or the current block
/// of `squareStepHours` hours (date and time mode).
///
/// Null in numbers mode, which has no today, and while the anchor is after the
/// current moment. The number is not limited to any square: it may be beyond
/// the largest one.
int? squareTodayCell({
  required SquareMode mode,
  required OffsetDateTime anchor,
  required DateTime nowUtc,
  required LocalTimeZone zone,
}) => switch (mode) {
  SquareMode.numbers => null,
  SquareMode.dates => todayCellInDatesMode(anchor, nowUtc, zone),
  SquareMode.datetime => nowCellInDateTimeMode(
    anchor,
    nowUtc,
    stepHours: squareStepHours,
  ),
};

/// The time from [nowUtc] to the next whole minute, rounded up to a whole
/// millisecond: a `Timer` drops anything smaller and would fire early.
Duration squareDelayToNextMinute(DateTime nowUtc) {
  final left =
      Duration.microsecondsPerMinute -
      nowUtc.microsecondsSinceEpoch % Duration.microsecondsPerMinute;
  const perMs = Duration.microsecondsPerMillisecond;
  return Duration(milliseconds: (left + perMs - 1) ~/ perMs);
}
