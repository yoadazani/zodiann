// ZOD-TST-007: the runs of the crossing comparison, and the check that a run
// compared what it claims
// (docs/superpowers/specs/2026-11-29-zod-tst-007-crossing-completeness-oracle-design.md,
// section 4). Test code only.
import 'package:astro_core/astro_core.dart' show Body, SupportedDateRange;

import 'crossing_comparison.dart';

/// A range scanned at one step. The fine pass comes first: it is short, so a
/// defect shows early.
enum ScanPass {
  /// A year and a half in which every planet turns, one minute at a time.
  fine,

  /// The whole supported range, ten minutes at a time.
  whole;

  DateTime get from => switch (this) {
    fine => DateTime.utc(2022, 7),
    whole => SupportedDateRange.start,
  };

  DateTime get to => switch (this) {
    fine => DateTime.utc(2024),
    whole => SupportedDateRange.end,
  };

  Duration get step => switch (this) {
    fine => const Duration(minutes: 1),
    whole => const Duration(minutes: 10),
  };
}

/// One body in one pass.
typedef ScanRun = ({ScanPass pass, Body body});

/// The runs of [body] and [pass], by name, an empty name selecting all. Passes
/// in [ScanPass] order, bodies in [Body] order.
///
/// Throws [ArgumentError] for a name that matches nothing, so a mistyped
/// selection cannot pass by running nothing.
List<ScanRun> selectRuns({String body = '', String pass = ''}) {
  final bodies = body.isEmpty ? Body.values : [Body.values.byName(body)];
  final passes = pass.isEmpty
      ? ScanPass.values
      : [ScanPass.values.byName(pass)];
  return [
    for (final each in passes)
      for (final one in bodies) (pass: each, body: one),
  ];
}

/// Why [result] cannot be [body]'s real result over a pass, or null. The Sun and
/// the Moon never move backwards, the mean node always does, and every planet
/// does both within either pass.
String? coverageProblem(Body body, Comparison result) {
  final compared = result.compared;
  final retrograde = result.retrograde;
  final counts = '$retrograde retrograde of $compared';
  if (compared == 0) return '${body.name}: nothing was compared';
  switch (body) {
    case Body.sun || Body.moon:
      if (retrograde != 0) return '${body.name}: $counts, expected none';
    case Body.node:
      if (retrograde != compared) return '${body.name}: $counts, expected all';
    case _:
      if (retrograde == 0) return '${body.name}: $counts, expected some';
      if (retrograde == compared) {
        return '${body.name}: $counts, expected some forward';
      }
  }
  return null;
}
