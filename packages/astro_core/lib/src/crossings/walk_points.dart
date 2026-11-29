/// The points the crossing search walks, and what happens across a time step
/// (ZOD-CRS-002, design sections 4 and 6).
library;

import 'dart:math';

import '../ephemeris/angles.dart';
import '../time/leap_second_table.dart';
import 'motion_segment.dart';
import 'solve_bracket.dart';

const _microsecond = Duration(microseconds: 1);

/// The most a time step may move the longitude, in seconds of motion.
const _largestStepSeconds = 1.5;

/// How far past a range end the search looks: 2 seconds, then doubling, up to a
/// day. The first is longer than any repeat of time: 46 ms in 1972, 1 s for a
/// negative leap second.
final List<Duration> probeOffsets = List.unmodifiable([
  for (var s = 2; s < Duration.secondsPerDay; s *= 2) Duration(seconds: s),
  const Duration(days: 1),
]);

/// What the pair of points around a table entry does.
enum StepKind {
  /// Time goes back: a stretch of the longitude is passed twice, and the pair
  /// itself crosses nothing.
  repeat,

  /// A leap second: time jumps forward, and a degree can fall inside it.
  leap,
}

/// The samples of [split], a shared one once, and for every entry of [table] its
/// instant and the one 1 microsecond before it, where inside the range. In time
/// order, each instant once.
List<LongitudeSample> walkPoints(
  SegmentSplitSuccess split,
  LeapSecondTable table,
  Sampler sampleAt,
) {
  final points = [
    for (var i = 0; i < split.segments.length; i++)
      ...split.segments[i].samples.skip(i == 0 ? 0 : 1),
  ];
  final start = points.first.timeUtc;
  final end = points.last.timeUtc;
  final instants = {for (final point in points) point.timeUtc};
  final added = [
    for (final step in table.steps)
      for (final utc in [step.from.subtract(_microsecond), step.from])
        if (!utc.isBefore(start) && !utc.isAfter(end) && instants.add(utc))
          sampleAt(utc),
  ];
  if (added.isEmpty) return points;
  return [...points, ...added]..sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
}

/// What the pair [before], [after] does, or null for an ordinary pair, one that
/// is not a table entry's two instants included.
///
/// A pair whose longitude moves against the speed at [before] repeats time. One
/// that moves with it is a leap second at an entry that raises TAI − UTC.
StepKind? stepKind(
  LongitudeSample before,
  LongitudeSample after,
  LeapSecondTable table,
) {
  if (after.timeUtc.difference(before.timeUtc) != _microsecond) return null;
  final steps = table.steps;
  final index = steps.indexWhere((step) => step.from == after.timeUtc);
  if (index < 0) return null;
  final motion =
      signedDegreesBetween(before.longitude, after.longitude) * before.speed;
  if (motion < 0) return StepKind.repeat;
  final raises =
      index > 0 &&
      steps[index].taiMinusUtcSeconds > steps[index - 1].taiMinusUtcSeconds;
  return raises && motion > 0 ? StepKind.leap : null;
}

/// Whether the pair differs by more than 1.5 times the motion of one second, at
/// the larger of its two speeds: more than a time step explains.
bool stepTooLarge(LongitudeSample before, LongitudeSample after) {
  final speed = max(before.speed.abs(), after.speed.abs());
  return signedDegreesBetween(before.longitude, after.longitude).abs() >
      _largestStepSeconds * speed / Duration.secondsPerDay;
}
