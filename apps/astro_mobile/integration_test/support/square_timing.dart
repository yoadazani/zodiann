// ZOD-NFR-003: which frame shows a change, and what its latency is made of.
// Pure functions over `FrameTiming`, so the host can test them.
import 'dart:ui' show FramePhase, FrameTiming;

/// A frame placed more than this long after the event (microseconds) is
/// reported as late placed: it may not be the frame the event caused.
const int latePlacedMicros = 40000;

/// What the time from an event to its frame's end is made of, in milliseconds.
final class LatencyParts {
  /// The parts of one event's latency.
  const LatencyParts({
    required this.wait,
    required this.build,
    required this.gap,
    required this.raster,
    required this.total,
    required this.latePlaced,
  });

  /// From the event to the frame's vsync.
  final double wait;

  /// The Dart side of the frame: build, layout and paint.
  final double build;

  /// From the end of the build to the start of the raster work.
  final double gap;

  /// The raster thread's work.
  final double raster;

  /// From the event to the end of the raster work.
  final double total;

  /// Whether the frame's vsync came more than [latePlacedMicros] after the
  /// event.
  final bool latePlaced;
}

int _at(FrameTiming frame, FramePhase phase) =>
    frame.timestampInMicroseconds(phase);

/// The frame that shows an event at [t0Micros]: the first whose build started
/// after it. A frame already being built when the event arrived cannot show it.
/// Null when no frame qualifies.
FrameTiming? changeFrame(List<FrameTiming> timings, int t0Micros) {
  FrameTiming? first;
  for (final timing in timings) {
    final start = _at(timing, FramePhase.buildStart);
    if (start <= t0Micros) continue;
    if (first == null || start < _at(first, FramePhase.buildStart)) {
      first = timing;
    }
  }
  return first;
}

/// The parts of [frame]'s latency for an event at [t0Micros].
LatencyParts latencyOf(FrameTiming frame, int t0Micros) {
  double ms(int from, int to) => (to - from) / 1000;
  final vsync = _at(frame, FramePhase.vsyncStart);
  final buildStart = _at(frame, FramePhase.buildStart);
  final buildFinish = _at(frame, FramePhase.buildFinish);
  final rasterStart = _at(frame, FramePhase.rasterStart);
  final rasterFinish = _at(frame, FramePhase.rasterFinish);
  return LatencyParts(
    wait: ms(t0Micros, vsync),
    build: ms(buildStart, buildFinish),
    gap: ms(buildFinish, rasterStart),
    raster: ms(rasterStart, rasterFinish),
    total: ms(t0Micros, rasterFinish),
    latePlaced: vsync - t0Micros > latePlacedMicros,
  );
}

/// [parts] as the short, fixed set of keys one logcat line can hold.
Map<String, Object?> latencyJson(LatencyParts parts) => {
  'wait_ms': parts.wait,
  'build_ms': parts.build,
  'gap_ms': parts.gap,
  'raster_ms': parts.raster,
  'total_ms': parts.total,
  'late_placed': parts.latePlaced,
};
