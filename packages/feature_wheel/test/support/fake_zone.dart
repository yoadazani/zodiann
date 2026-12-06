import 'package:gann_core/gann_core.dart' show LocalTimeZone;

/// A rule-based zone for tests: one standard offset, and one daylight-saving
/// span `[dstStartUtc, dstEndUtc)` at [dstOffsetMinutes]. It never reads the
/// machine's zone.
final class RuleZone implements LocalTimeZone {
  /// A zone with a single daylight-saving span.
  const RuleZone({
    required this.standardOffsetMinutes,
    required this.dstOffsetMinutes,
    required this.dstStartUtc,
    required this.dstEndUtc,
  });

  /// Israel in 2026: UTC+2, UTC+3 from 27 March 02:00 local (00:00Z) to
  /// 25 October 02:00 local (23:00Z on 24 October).
  factory RuleZone.israel2026() => RuleZone(
    standardOffsetMinutes: 120,
    dstOffsetMinutes: 180,
    dstStartUtc: DateTime.utc(2026, 3, 27, 0),
    dstEndUtc: DateTime.utc(2026, 10, 24, 23),
  );

  /// The offset outside the span, in minutes.
  final int standardOffsetMinutes;

  /// The offset inside the span, in minutes.
  final int dstOffsetMinutes;

  /// The first UTC instant on daylight-saving time.
  final DateTime dstStartUtc;

  /// The first UTC instant back on standard time.
  final DateTime dstEndUtc;

  @override
  int offsetMinutesAt(DateTime utc) {
    if (!utc.isUtc) throw ArgumentError.value(utc, 'utc', 'must be UTC');
    final onDst = !utc.isBefore(dstStartUtc) && utc.isBefore(dstEndUtc);
    return onDst ? dstOffsetMinutes : standardOffsetMinutes;
  }
}
