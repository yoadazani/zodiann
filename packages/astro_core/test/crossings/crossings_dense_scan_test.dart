// ZOD-CRS-003: the crossing rows compared with a small-step scan over retrograde
// motion. The scan is an oracle that uses only the analytic motion.
//
// It is not the specification's T-CRS-2 run against real output
// (ZOD-TST-007): the motion here is synthetic.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

/// A retrograde loop across 0 degrees, stations at days 3 and 7. No scanned
/// instant is on a whole degree.
double _longitude(double d) =>
    0.35 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5)).toDouble();

double _speed(double d) => 0.1 * (pow(d - 5, 2).toDouble() - 4);

/// One minute, in days.
const _step = 1 / 1440;

typedef _Passed = ({int degree, DateTime by, bool retrograde});

/// Every whole degree between neighbouring instants of the scan, in time order,
/// with the later instant.
List<_Passed> _scan(double from, double to) {
  final found = <_Passed>[];
  var previous = _longitude(from);
  final count = ((to - from) / _step).round();
  for (var i = 1; i <= count; i++) {
    final d = from + i * _step;
    final next = _longitude(d);
    expect(next, isNot(next.roundToDouble()), reason: 'precondition, day $d');
    final down = next < previous;
    final low = down ? next : previous;
    final high = down ? previous : next;
    final degrees = [for (var k = low.floor() + 1; k <= high.floor(); k++) k];
    for (final k in down ? degrees.reversed : degrees) {
      found.add((degree: k % 360, by: day(d), retrograde: down));
    }
    previous = next;
  }
  return found;
}

void main() {
  test('the rows match a one-minute scan across a retrograde loop', () {
    final expected = _scan(0, 10);
    expect(
      [for (final passed in expected) passed.degree],
      [359, 0, 0, 0, 1, 2],
      reason: 'precondition',
    );
    expect(
      [for (final passed in expected) passed.retrograde],
      [false, false, true, false, false, false],
      reason: 'precondition',
    );

    final port = FunctionPort(longitude: _longitude, speed: _speed);
    final result = findDegreeCrossings(
      port,
      splitDays(port, Body.mercury, 0, 10),
    );
    expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
    final rows = crossingsFrom(result as CrossingSearchSuccess);

    expect(rows, hasLength(expected.length));
    const slack = Duration(seconds: 1);
    const step = Duration(minutes: 1);
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final passed = expected[i];
      final reason = '$row, scanned by ${passed.by}';
      expect(row.degree, passed.degree, reason: reason);
      expect(row.retrograde, passed.retrograde, reason: reason);
      expect(
        row.timeUtc.isAfter(passed.by.add(slack)),
        isFalse,
        reason: reason,
      );
      expect(
        row.timeUtc.isAfter(passed.by.subtract(step + slack)),
        isTrue,
        reason: reason,
      );
    }
  });
}
