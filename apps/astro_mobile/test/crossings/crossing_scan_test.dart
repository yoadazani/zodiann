// ZOD-TST-007: the dense-scan oracle of T-CRS-2, on synthetic motion with known
// answers.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/crossing_scan.dart';
import 'synthetic_port.dart';

const _day = Duration(days: 1);

List<ScannedCrossing> _scan(
  double Function(double d) longitude, {
  double from = 0,
  required double to,
  Duration step = _day,
}) => scanCrossings(
  SyntheticPort(longitude: longitude),
  Body.mercury,
  from: day(from),
  to: day(to),
  step: step,
).toList();

List<int> _degrees(List<ScannedCrossing> found) => [
  for (final crossing in found) crossing.degree,
];

List<bool> _marks(List<ScannedCrossing> found) => [
  for (final crossing in found) crossing.retrograde,
];

final Matcher _stops = throwsA(isA<ScanStopped>());

/// A retrograde loop across 0 degrees, stations at days 3 and 7.
double _loop(double d) =>
    0.35 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5)).toDouble();

void main() {
  test('finds each degree of a retrograde loop across 0, in order, with its '
      'mark', () {
    const step = Duration(minutes: 10);

    final found = scanCrossings(
      // The speed is wrong on purpose: the scan must not read it.
      SyntheticPort(longitude: _loop, speed: (_) => -1000),
      Body.mercury,
      from: day(0),
      to: day(10),
      step: step,
    ).toList();

    expect(_degrees(found), [359, 0, 0, 0, 1, 2]);
    expect(_marks(found), [false, false, true, false, false, false]);
    double daysOf(DateTime t) =>
        t.difference(epoch).inMicroseconds / Duration.microsecondsPerDay;
    for (var i = 0; i < found.length; i++) {
      final crossing = found[i];
      expect(crossing.until.difference(crossing.after), step);
      final before = _loop(daysOf(crossing.after));
      final after = _loop(daysOf(crossing.until));
      // The degree on the unwrapped longitude: -1 for 359.
      final unwrapped = crossing.degree == 359 ? -1 : crossing.degree;
      expect(
        (before - unwrapped) * (after - unwrapped),
        lessThan(0),
        reason: '$crossing',
      );
      if (i > 0) {
        expect(crossing.after.isAfter(found[i - 1].after), isTrue);
      }
    }
  });

  test('samples the last instant when the step does not divide the range', () {
    final found = _scan((d) => 10.3 + 0.3 * d, to: 2.5);

    expect(_degrees(found), [11]);
    expect(found.single.after, day(2));
    expect(found.single.until, day(2.5));
  });

  test('passes several degrees in one step, both ways across 0', () {
    final forward = _scan((d) => 358.5 + 3 * d, to: 1);
    final backward = _scan((d) => 1.5 - 3 * d, to: 1);

    expect(_degrees(forward), [359, 0, 1]);
    expect(_marks(forward), [false, false, false]);
    expect(_degrees(backward), [1, 0, 359]);
    expect(_marks(backward), [true, true, true]);
  });

  test('stops on a sample exactly on a whole degree', () {
    expect(() => _scan((d) => 9.5 + 0.5 * d, to: 2), _stops);
  });

  group('stops at a turn just short of the next degree', () {
    test('a highest point', () {
      expect(
        () => _scan(
          (d) => 20 - 0.04 / 3600 - 0.3 * pow(d - 5, 2),
          from: 3,
          to: 7,
        ),
        _stops,
      );
    });

    test('a lowest point', () {
      expect(
        () => _scan(
          (d) => 20 + 0.04 / 3600 + 0.3 * pow(d - 5, 2),
          from: 3,
          to: 7,
        ),
        _stops,
      );
    });

    test('a highest point just short of 0', () {
      expect(
        () => _scan((d) => 360 - 0.04 / 3600 - pow(d - 5, 2), from: 3, to: 7),
        _stops,
      );
    });

    test('two equal samples at the turn', () {
      expect(
        () => _scan(
          (d) => 20 - 0.04 / 3600 + 0.25 - pow(d - 5.5, 2),
          from: 3,
          to: 8,
        ),
        _stops,
      );
    });
  });

  test('goes on at a turn farther than the margin', () {
    final found = _scan(
      (d) => 20 - 0.06 / 3600 - pow(d - 5, 2),
      from: 3,
      to: 7,
    );

    expect(_degrees(found), [16, 17, 18, 19, 19, 18, 17, 16]);
  });

  test('counts both crossings of a turn just past a degree', () {
    final found = _scan(
      (d) => 20 + 0.01 / 3600 - pow(d - 5, 2),
      from: 3,
      to: 7,
    );

    expect(
      [
        for (final crossing in found)
          if (crossing.degree == 20) crossing.retrograde,
      ],
      [false, true],
    );
  });

  test('stops when the port fails', () {
    expect(
      () => scanCrossings(
        SyntheticPort(
          longitude: (d) => 10.25 + d,
          failWhen: (utc) => utc.isAfter(day(1)),
        ),
        Body.mercury,
        from: day(0),
        to: day(3),
        step: _day,
      ).toList(),
      _stops,
    );
  });
}
