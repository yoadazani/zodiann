/// The result of splitting a date range for one body (ZOD-CRS-001): segments of
/// motion in one direction, and the boundaries between them.
///
/// All of it is derived from the ephemeris and **never persisted** (DATA-2).
/// These types check only what their constructors state: longitudes and speeds
/// come from an already validated `EclipticPosition`.
library;

import '../ephemeris/body.dart';
import '../ephemeris/ephemeris_result.dart';

void _requireUtc(DateTime value, String name) {
  if (!value.isUtc) {
    throw ArgumentError.value(value, name, 'must be a UTC DateTime');
  }
}

/// A body's longitude and speed at one instant.
final class LongitudeSample {
  /// Throws [ArgumentError] if [timeUtc] is not UTC.
  LongitudeSample({
    required this.timeUtc,
    required this.longitude,
    required this.speed,
  }) {
    _requireUtc(timeUtc, 'timeUtc');
  }

  final DateTime timeUtc;

  /// Tropical ecliptic longitude in degrees, in `[0, 360)`.
  final double longitude;

  /// Rate of change of [longitude] in degrees per day, from the ephemeris.
  final double speed;

  /// Direction of motion by the sign of [speed], used for splitting: negative is
  /// backward; zero and -0.0 are forward.
  ///
  /// This is not the app's retrograde flag (ZOD-EPH-005); for the node that flag
  /// comes from `Body.hasConstantMeanRetrograde`.
  bool get isRetrograde => speed < 0;
}

/// Why one segment ends and the next begins. The two segments share the
/// boundary's sample.
sealed class SegmentBoundary {
  /// Throws [ArgumentError] if [timeUtc] is not UTC.
  SegmentBoundary({required this.timeUtc, required this.longitude}) {
    _requireUtc(timeUtc, 'timeUtc');
  }

  final DateTime timeUtc;

  /// The body's longitude at [timeUtc], in degrees.
  final double longitude;
}

/// A significant direction reversal: a stationary point (CRS-A4).
final class StationaryBoundary extends SegmentBoundary {
  StationaryBoundary({
    required super.timeUtc,
    required super.longitude,
    required this.turnsRetrograde,
  });

  /// Whether the body moves backward after this point.
  final bool turnsRetrograde;
}

/// A completed 360° of unwrapped longitude. It is not a stationary point: the
/// direction does not change.
final class FullRevolutionBoundary extends SegmentBoundary {
  FullRevolutionBoundary({required super.timeUtc, required super.longitude});
}

/// A stretch of motion in one direction over less than 360 degrees: for every
/// reversal the sampling detects, it crosses each whole degree at most once
/// (CRS-A2), except within the resolution limits below.
///
/// Every sample but a closing stationary point has a speed sign equal to
/// [retrograde].
///
/// The motion itself has one exception: a reversal in which the body travels less
/// than 0.01 arcseconds, with no whole degree in it, is ignored. Its samples are
/// dropped, so the rule on samples still holds, but the segment around it passes
/// the longitudes inside it more than once.
///
/// ## Ownership
///
/// Neighbouring segments share the boundary sample. A segment owns its instants
/// up to, **not including**, its closing boundary; the last segment also owns
/// the range end. See [owns].
///
/// ## Resolution limits
///
/// Two effects are finer than the split resolves, so inside them the ephemeris
/// can pass a longitude more than once within one segment. Both are measured,
/// not guaranteed by construction:
///
/// * the zero of the speed and the true turning point of the longitude differ by
///   up to 0.0011 arcseconds (the largest of all bodies, on Venus; sampled,
///   host build, 1900 to 2100);
/// * at 1972-01-01 terrestrial time steps back 46 ms (Moon 0.027 arcseconds).
///
/// Derived, never persisted.
final class MotionSegment {
  /// Throws [ArgumentError] if [samples] is empty, or if [closingBoundary] is
  /// not at the last sample's instant. Keeps an unmodifiable copy.
  MotionSegment({
    required this.retrograde,
    required List<LongitudeSample> samples,
    this.closingBoundary,
  }) : samples = List.unmodifiable(samples) {
    if (this.samples.isEmpty) {
      throw ArgumentError.value(samples, 'samples', 'must not be empty');
    }
    final boundary = closingBoundary;
    if (boundary != null && boundary.timeUtc != this.samples.last.timeUtc) {
      throw ArgumentError.value(
        boundary.timeUtc,
        'closingBoundary',
        'must be at the last sample (${this.samples.last.timeUtc})',
      );
    }
  }

  /// Whether the body moves backward in this segment.
  final bool retrograde;

  /// The samples in time order. Unmodifiable.
  final List<LongitudeSample> samples;

  /// The boundary that closes the segment, or null for the last segment, which
  /// the range end closes.
  final SegmentBoundary? closingBoundary;

  LongitudeSample get start => samples.first;

  LongitudeSample get end => samples.last;

  /// Whether a crossing at [utc] belongs to this segment: from [start] up to,
  /// not including, [end] when a boundary closes it, and [end] included
  /// otherwise.
  ///
  /// `findDegreeCrossings` gives each event to the segment that owns its instant
  /// (a jump's earlier instant). It looks between the samples too, so near a
  /// turn, within the 0.0011 arcseconds between the zero of the speed and the
  /// true turning point, one segment can hold two crossings of a degree.
  ///
  /// Throws [ArgumentError] if [utc] is not UTC.
  bool owns(DateTime utc) {
    _requireUtc(utc, 'utc');
    if (utc.isBefore(start.timeUtc)) return false;
    return closingBoundary == null
        ? !utc.isAfter(end.timeUtc)
        : utc.isBefore(end.timeUtc);
  }
}

/// The outcome of splitting a range.
sealed class SegmentSplitResult {
  const SegmentSplitResult();
}

/// The whole range, split.
final class SegmentSplitSuccess extends SegmentSplitResult {
  /// [segments] in time order, copied. Throws [ArgumentError] unless it is not
  /// empty and exactly the last segment has no closing boundary.
  SegmentSplitSuccess({
    required this.body,
    required List<MotionSegment> segments,
  }) : segments = List.unmodifiable(segments) {
    final valid =
        this.segments.isNotEmpty &&
        this.segments.last.closingBoundary == null &&
        this.segments
            .take(this.segments.length - 1)
            .every((segment) => segment.closingBoundary != null);
    if (!valid) {
      throw ArgumentError.value(
        segments,
        'segments',
        'must not be empty, and exactly the last must have no closing boundary',
      );
    }
  }

  final Body body;

  /// The segments in time order. Unmodifiable.
  final List<MotionSegment> segments;

  /// The boundaries between the segments, in time order.
  List<SegmentBoundary> get boundaries => List.unmodifiable([
    for (final segment in segments) ?segment.closingBoundary,
  ]);

  /// The stationary points among [boundaries] (CRS-A4).
  List<StationaryBoundary> get stationaryPoints =>
      List.unmodifiable(boundaries.whereType<StationaryBoundary>());
}

/// The ephemeris could not answer for some instant, so nothing is split.
final class SegmentSplitFailure extends SegmentSplitResult {
  const SegmentSplitFailure(this.failure);

  /// The source's failure, unchanged.
  final EphemerisFailure failure;
}
