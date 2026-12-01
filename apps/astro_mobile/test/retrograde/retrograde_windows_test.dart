// ZOD-TST-003 (T-EPH-3): the judgement of retrograde marking against the
// published table, run here against a stand-in port whose speed turns negative
// between two station instants. The comparison with the Swiss Ephemeris runs in
// CI over the host-built library
// (packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart) and,
// for the Android library, on a phone
// (integration_test/retrograde_marking_test.dart).
import 'package:astro_core/astro_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/retrograde_windows.dart';

/// Answers for [body] only: retrograde from [retroFrom] until [directFrom],
/// direct otherwise.
final class _StationPort implements EphemerisPort {
  _StationPort(
    this.body, {
    required this.retroFrom,
    required this.directFrom,
    this.fails = false,
  });

  final Body body;
  final DateTime retroFrom;
  final DateTime directFrom;
  final bool fails;

  @override
  final UtcRange coveredRange = UtcRange(
    DateTime.utc(1900),
    DateTime.utc(2101),
  );

  @override
  EphemerisResult position(Body body, DateTime utc) {
    if (fails || body != this.body) {
      return OutOfCoveredRange(requested: utc, covered: coveredRange);
    }
    final retrograde = !utc.isBefore(retroFrom) && utc.isBefore(directFrom);
    return EphemerisSuccess(
      EclipticPosition(longitude: 0, speed: retrograde ? -0.5 : 1),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

DateTime _at(DateTime day, int hour, [int minute = 0]) =>
    day.add(Duration(hours: hour, minutes: minute));

/// A port for [window] with its stations at noon of the published days, unless
/// given.
_StationPort _port(
  RetrogradeWindow window, {
  DateTime? retroFrom,
  DateTime? directFrom,
  bool fails = false,
}) => _StationPort(
  window.body,
  retroFrom: retroFrom ?? _at(window.retrogradeDay, 12),
  directFrom: directFrom ?? _at(window.directDay, 12),
  fails: fails,
);

/// Samples and retrograde samples of each published window.
const _counts = [(102, 42), (83, 23), (82, 22)];

const _day = Duration(days: 1);

void main() {
  test('the table holds the three published windows', () {
    expect(
      [
        for (final w in publishedRetrogradeWindows)
          (w.body, w.retrogradeDay, w.directDay),
      ],
      [
        (Body.venus, DateTime.utc(2023, 7, 23), DateTime.utc(2023, 9, 4)),
        (Body.mercury, DateTime.utc(2023, 4, 21), DateTime.utc(2023, 5, 15)),
        (Body.mercury, DateTime.utc(2023, 8, 23), DateTime.utc(2023, 9, 15)),
      ],
    );
  });

  test('stations anywhere inside the published days match', () {
    const times = [(0, 0), (12, 0), (23, 59)];
    for (final (i, window) in publishedRetrogradeWindows.indexed) {
      for (final (retroHour, retroMinute) in times) {
        for (final (directHour, directMinute) in times) {
          final judgement = judgeRetrogradeWindow(
            _port(
              window,
              retroFrom: _at(window.retrogradeDay, retroHour, retroMinute),
              directFrom: _at(window.directDay, directHour, directMinute),
            ),
            window,
          );
          final reason = 'window $i, $retroHour:$retroMinute';

          expect(judgement.mismatches, isEmpty, reason: reason);
          expect(
            (judgement.asserted, judgement.retrograde),
            _counts[i],
            reason: reason,
          );
        }
      }
    }
  });

  test('a station one day early or late is reported', () {
    for (final window in publishedRetrogradeWindows) {
      final retro = window.retrogradeDay;
      final direct = window.directDay;
      // The port, and the day whose noon sample it gets wrong.
      final cases = [
        (
          _port(window, retroFrom: _at(retro.subtract(_day), 6)),
          retro.subtract(_day),
        ),
        (_port(window, retroFrom: _at(retro.add(_day), 18)), retro.add(_day)),
        (
          _port(window, directFrom: _at(direct.subtract(_day), 6)),
          direct.subtract(_day),
        ),
        (
          _port(window, directFrom: _at(direct.add(_day), 18)),
          direct.add(_day),
        ),
      ];

      for (final (port, wrong) in cases) {
        final mismatches = judgeRetrogradeWindow(port, window).mismatches;
        final sample = _at(wrong, 12).toIso8601String();

        expect(mismatches, hasLength(1), reason: sample);
        expect(mismatches.single, contains(sample));
      }
    }
  });

  test('a port that only ever answers direct fails', () {
    final venus = publishedRetrogradeWindows.first;
    final never = _at(venus.retrogradeDay, 12);

    final judgement = judgeRetrogradeWindow(
      _port(venus, retroFrom: never, directFrom: never),
      venus,
    );

    expect(judgement.mismatches, hasLength(42));
    expect(
      judgement.mismatches.first,
      'venus 2023-07-24T12:00:00.000Z: expected retrograde, got direct',
    );
  });

  test('a port failure is a mismatch', () {
    final venus = publishedRetrogradeWindows.first;

    final judgement = judgeRetrogradeWindow(_port(venus, fails: true), venus);

    expect(judgement.mismatches, hasLength(102));
    expect(
      judgement.mismatches.first,
      startsWith('venus 2023-06-23T12:00:00.000Z: OutOfCoveredRange('),
    );
  });
}
