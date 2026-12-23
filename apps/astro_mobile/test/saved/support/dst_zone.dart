import 'package:gann_core/gann_core.dart' show LocalTimeZone;

/// A zone with both clock changes the saved-square tests need (the same
/// numbers as the Square package's test zone).
///
/// Offset +120 until 2026-03-26T22:00Z, then +180 (so the local times
/// 27 Mar 00:00 to 00:59 do not exist); +180 until 2026-10-24T21:00Z, then
/// +120 (so 24 Oct 23:00 to 23:59 happens twice).
final class DstTestZone implements LocalTimeZone {
  /// The zone.
  const DstTestZone();

  static final DateTime _spring = DateTime.utc(2026, 3, 26, 22);
  static final DateTime _autumn = DateTime.utc(2026, 10, 24, 21);

  @override
  int offsetMinutesAt(DateTime utc) {
    if (utc.isBefore(_spring)) return 120;
    if (utc.isBefore(_autumn)) return 180;
    return 120;
  }
}
