// ZOD-TST-007: the dense-scan oracle of T-CRS-2 and ACC-4
// (docs/superpowers/specs/2026-11-29-zod-tst-007-crossing-completeness-oracle-design.md).
//
// Test code only. It is **never** the production method: a fixed time step can
// miss a double crossing (R-1), which is why this scan stops instead of
// answering where its step could hide one. It shares no crossing logic with the
// code it checks: the ±360 wrap below is written by hand on purpose, the one
// exception to the `signedDegreesBetween` convention.
//
// The margin: a turn overshoots its samples by at most a·h²/8, which is 0.02″
// at 10 minutes and the largest acceleration measured, 0.9 degrees a day
// squared (docs/spikes/ZOD-CRS-001-station-scan.md, section 1). The closest
// measured station is 1.18″ from a whole degree (section 8).
import 'package:astro_core/astro_core.dart'
    show Body, EphemerisPort, EphemerisSuccess;

/// A whole degree reached between the neighbouring samples [after] and [until].
typedef ScannedCrossing = ({
  int degree,
  bool retrograde,
  DateTime after,
  DateTime until,
});

/// The scan cannot answer.
final class ScanStopped implements Exception {
  ScanStopped(this.message);

  final String message;

  @override
  String toString() => 'ScanStopped: $message';
}

/// 0.05 arcseconds, in degrees: how near a turn may come to the next whole
/// degree before the scan stops.
const turnMarginDegrees = 0.05 / 3600;

/// Every whole degree [body] reaches between neighbouring samples taken every
/// [step] from [from], [to] always sampled, in time order. Lazy.
///
/// Throws [ScanStopped] when the port does not answer, when a sample is exactly
/// on a whole degree (it could be a touch), or when the longitude turns within
/// [turnMarginDegrees] short of a whole degree. The speed is never read.
Iterable<ScannedCrossing> scanCrossings(
  EphemerisPort port,
  Body body, {
  required DateTime from,
  required DateTime to,
  required Duration step,
}) sync* {
  double longitudeAt(DateTime utc) {
    final longitude = switch (port.position(body, utc)) {
      EphemerisSuccess(:final position) => position.longitude,
      final failure => throw ScanStopped('${body.name} at $utc: $failure'),
    };
    if (longitude == longitude.floorToDouble()) {
      throw ScanStopped(
        '${body.name} at $utc: the sample $longitude is on a whole degree',
      );
    }
    return longitude;
  }

  var after = from;
  var previous = longitudeAt(from);
  // The direction of the last step that moved: null before the first.
  bool? fell;
  while (after.isBefore(to)) {
    var until = after.add(step);
    if (until.isAfter(to)) until = to;
    final next = longitudeAt(until);
    var moved = next - previous;
    if (moved > 180) moved -= 360;
    if (moved < -180) moved += 360;
    if (moved != 0) {
      final falls = moved < 0;
      if (fell != null && falls != fell) {
        // [previous] is the extreme sample of the turn.
        final short = fell
            ? previous - previous.floor()
            : previous.floor() + 1 - previous;
        if (short < turnMarginDegrees) {
          throw ScanStopped(
            '${body.name} at $after: turns at $previous, within the margin of '
            'a whole degree',
          );
        }
      }
      fell = falls;
      // From the whole parts only: a difference of longitudes can round a
      // whole degree away.
      final first = previous.floor();
      final last = next.floor();
      final passed = falls ? (first - last) % 360 : (last - first) % 360;
      for (var j = 0; j < passed; j++) {
        yield (
          degree: (falls ? first - j : first + j + 1) % 360,
          retrograde: falls,
          after: after,
          until: until,
        );
      }
    }
    after = until;
    previous = next;
  }
}
