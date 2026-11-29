// ZOD-CRS-002: the bracketed search for one degree between two points.
// Expected instants come from the analytic motions themselves.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:astro_core/src/crossings/solve_bracket.dart';
import 'package:astro_core/src/crossings/turn_position.dart';
import 'package:test/test.dart';

import 'function_port.dart';

const _tolerance = 0.01 / 3600;
const _second = Duration(seconds: 1);
const _halfSecond = Duration(milliseconds: 500);

/// One search for 40 degrees over a motion given as functions of days.
final class _Search {
  _Search(this.longitude, this.speed, {DateTime? from, DateTime? to})
    : from = from ?? day(0),
      to = to ?? day(1);

  final double Function(double d) longitude;
  final double Function(double d) speed;
  final DateTime from;
  final DateTime to;

  /// The points the search asked for, in order.
  final evaluations = <LongitudeSample>[];

  LongitudeSample at(DateTime utc) => LongitudeSample(
    timeUtc: utc,
    longitude: normalizeDegrees(longitude(daysOf(utc))),
    speed: speed(daysOf(utc)),
  );

  late final BracketOutcome outcome = solveBracket(
    (utc) {
      final sample = at(utc);
      evaluations.add(sample);
      return sample;
    },
    lower: at(from),
    lowerPosition: TurnPosition(0, at(from).longitude),
    upper: at(to),
    degree: 40,
  );

  /// Requires a crossing within a second of [atDay], on the degree, found in at
  /// most 45 evaluations.
  LongitudeSample expectFound(double atDay) {
    expect(outcome, isA<BracketFound>());
    final found = (outcome as BracketFound).at;
    expect(
      found.timeUtc.difference(day(atDay)).abs(),
      lessThanOrEqualTo(_second),
      reason: 'found ${found.timeUtc}',
    );
    expect(
      signedDegreesBetween(40, found.longitude).abs(),
      lessThanOrEqualTo(_tolerance),
    );
    expect(evaluations.length, lessThanOrEqualTo(45));
    return found;
  }

  /// Replays the evaluations: each lies strictly inside the bracket left by
  /// the ones before it. Calls [check] with that bracket.
  void expectInsideBracket([
    void Function(int index, DateTime lower, DateTime upper)? check,
  ]) {
    outcome;
    final ascending = at(from).longitude < 40;
    var lower = from;
    var upper = to;
    for (var i = 0; i < evaluations.length; i++) {
      final x = evaluations[i];
      expect(x.timeUtc.isAfter(lower), isTrue, reason: 'evaluation $i');
      expect(x.timeUtc.isBefore(upper), isTrue, reason: 'evaluation $i');
      check?.call(i, lower, upper);
      if ((x.longitude < 40) == ascending) {
        lower = x.timeUtc;
      } else {
        upper = x.timeUtc;
      }
    }
  }
}

void main() {
  test('T-CRS-1: a straight motion converges to the root', () {
    _Search((t) => 39.25 + t, (_) => 1).expectFound(0.75);
    _Search((t) => 40.75 - t, (_) => -1).expectFound(0.75);
  });

  test('a longitude exactly on the degree ends the search', () {
    final search = _Search((t) => 39.5 + t, (_) => 1);

    final found = search.expectFound(0.5);

    expect(found.longitude, 40.0);
    expect(search.evaluations, hasLength(1));
  });

  test('a flat stretch needs the one second bracket too', () {
    // Every point of the day is within the tolerance.
    _Search((t) => 40 + 1e-7 * (t - 0.3), (_) => 1e-7).expectFound(0.3);
  });

  test('every evaluation lies strictly inside the bracket', () {
    final search = _Search(
      (t) => 40 + 10 * pow(t - 0.3, 3).toDouble(),
      (t) => 30 * pow(t - 0.3, 2).toDouble(),
    );

    search
      ..expectFound(0.3)
      ..expectInsideBracket();
  });

  test('a smooth motion needs few evaluations', () {
    // The speed is one percent off, so the corrections do not land exactly.
    final search = _Search(
      (t) => 39.3 + t + 0.01 * t * t,
      (t) => (1 + 0.02 * t) * 1.01,
    );

    search.expectFound((-1 + sqrt(1 + 0.04 * 0.7)) / 0.02);

    expect(search.evaluations.length, lessThanOrEqualTo(5));
  });

  test('a correction that does not halve the deviation stops corrections', () {
    final search = _Search((t) => 39.25 + t * t, (t) => 200 * t);

    search.expectFound(sqrt(0.75));

    search.expectInsideBracket((index, lower, upper) {
      if (index != 2) return;
      expect(
        search.evaluations[2].timeUtc,
        lower.add(upper.difference(lower) ~/ 2),
      );
    });
  });

  for (final (name, speed) in <(String, double Function(double))>[
    ('zero', (_) => 0),
    ('against the motion', (_) => -1),
    ('almost zero', (_) => 1e-300),
    ('far too large', (t) => 200 * t),
  ]) {
    test('an unusable speed falls back to halving: $name', () {
      final search = _Search((t) => 39.25 + t * t, speed);

      search
        ..expectFound(sqrt(0.75))
        ..expectInsideBracket();
    });
  }

  test('with no speed, only halving and the probes follow the estimate', () {
    final search = _Search((t) => 39.25 + t * t, (_) => 0);

    search.expectInsideBracket((index, lower, upper) {
      if (index == 0) return;
      final x = search.evaluations[index].timeUtc;
      expect(
        x == lower.add(upper.difference(lower) ~/ 2) ||
            x == lower.add(_halfSecond) ||
            x == upper.subtract(_halfSecond),
        isTrue,
        reason: 'evaluation $index at $x in $lower to $upper',
      );
    });
  });

  test('a jump leaves the search unresolved', () {
    final search = _Search((t) => t < 0.4 ? 39.9 : 40.1, (_) => 1);

    final outcome = search.outcome as BracketUnresolved;

    expect(
      outcome.upper.timeUtc.difference(outcome.lower.timeUtc),
      lessThanOrEqualTo(const Duration(microseconds: 1)),
    );
    expect(outcome.lower.timeUtc.isBefore(day(0.4)), isTrue);
    expect(outcome.upper.timeUtc.isBefore(day(0.4)), isFalse);
    expect(search.evaluations.length, lessThanOrEqualTo(45));
  });

  test('the upper end is never returned', () {
    // Only the upper end is within the tolerance.
    final end = day(0).add(_halfSecond);
    final search = _Search(
      (t) => t >= daysOf(end) ? 40 + 1e-9 : 39.9,
      (_) => 1,
      to: end,
    );

    expect(search.outcome, isA<BracketUnresolved>());
  });

  test('a port failure passes through', () {
    final lower = LongitudeSample(timeUtc: day(0), longitude: 39, speed: 1);

    expect(
      () => solveBracket(
        (_) => throw StateError('no data'),
        lower: lower,
        lowerPosition: const TurnPosition(0, 39),
        upper: LongitudeSample(timeUtc: day(1), longitude: 40.5, speed: 1),
        degree: 40,
      ),
      throwsStateError,
    );
  });
}
