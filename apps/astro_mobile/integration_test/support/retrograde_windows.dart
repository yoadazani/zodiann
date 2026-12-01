// T-EPH-3 (ZOD-TST-003): retrograde marking against a published table.
//
// Source: SkyEye by Obliquity, L. M. Stockman and D. Harper, "calculated from
// the JPL DE406 solar system ephemeris", retrieved 2026-11-30:
//   https://obliquity.com/skyeye/archive/2023/venus.html
//     2023-07-23 "stationary in ecliptic longitude: direct → retrograde"
//     2023-09-04 "stationary in ecliptic longitude: retrograde → direct"
//   https://obliquity.com/skyeye/archive/2023/mercury.html
//     2023-04-21 "stationary in ecliptic longitude: direct → retrograde"
//     2023-05-15 "stationary in ecliptic longitude: retrograde → direct"
//     2023-08-23 "stationary in ecliptic longitude: direct → retrograde"
//     2023-09-15 "stationary in ecliptic longitude: retrograde → direct"
//
// The pages give days without a time of day or time zone, so the station days
// themselves are not judged. Their stations in right ascension are separate
// events and are not used.
//
// The judgement is shared by a host test with a stand-in port, the CI test with
// the Swiss Ephemeris compiled on the host
// (packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart) and
// the phone test with the Android library.
import 'package:astro_core/astro_core.dart'
    show Body, BodyMotion, EphemerisPort, EphemerisSuccess, motionOf;

/// One published retrograde period: the published calendar days of its two
/// stations (the source names no time zone), held as UTC midnights.
final class RetrogradeWindow {
  RetrogradeWindow(
    this.body, {
    required this.retrogradeDay,
    required this.directDay,
  });

  final Body body;

  /// The day the body turns retrograde.
  final DateTime retrogradeDay;

  /// The day it turns direct again.
  final DateTime directDay;
}

final List<RetrogradeWindow> publishedRetrogradeWindows = [
  RetrogradeWindow(
    Body.venus,
    retrogradeDay: DateTime.utc(2023, 7, 23),
    directDay: DateTime.utc(2023, 9, 4),
  ),
  RetrogradeWindow(
    Body.mercury,
    retrogradeDay: DateTime.utc(2023, 4, 21),
    directDay: DateTime.utc(2023, 5, 15),
  ),
  RetrogradeWindow(
    Body.mercury,
    retrogradeDay: DateTime.utc(2023, 8, 23),
    directDay: DateTime.utc(2023, 9, 15),
  ),
];

/// How many instants were judged, how many of them the table requires to be
/// retrograde, and a line for each that did not match.
typedef RetrogradeJudgement = ({
  int asserted,
  int retrograde,
  List<String> mismatches,
});

/// Days judged before the retrograde station and after the direct one.
const _margin = 30;

/// Judges [port] against [window] at 12:00 UTC of every day from 30 days before
/// the retrograde station to 30 days after the direct one, leaving out the two
/// station days. The body must be retrograde on the days between them and direct
/// on the others; a port that gives no position is a mismatch.
RetrogradeJudgement judgeRetrogradeWindow(
  EphemerisPort port,
  RetrogradeWindow window,
) {
  var asserted = 0;
  var retrograde = 0;
  final mismatches = <String>[];
  final first = window.retrogradeDay.subtract(const Duration(days: _margin));
  final last = window.directDay.add(const Duration(days: _margin));
  for (
    var day = first;
    !day.isAfter(last);
    day = day.add(const Duration(days: 1))
  ) {
    if (day == window.retrogradeDay || day == window.directDay) continue;
    final required =
        day.isAfter(window.retrogradeDay) && day.isBefore(window.directDay)
        ? BodyMotion.retrograde
        : BodyMotion.direct;
    asserted++;
    if (required == BodyMotion.retrograde) retrograde++;

    final instant = day.add(const Duration(hours: 12));
    final label = '${window.body.name} ${instant.toIso8601String()}';
    final result = port.position(window.body, instant);
    if (result is! EphemerisSuccess) {
      mismatches.add('$label: $result');
      continue;
    }
    final actual = motionOf(window.body, result.position);
    if (actual != required) {
      mismatches.add('$label: expected ${required.name}, got ${actual.name}');
    }
  }
  return (asserted: asserted, retrograde: retrograde, mismatches: mismatches);
}
