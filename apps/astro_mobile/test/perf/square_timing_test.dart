// ZOD-NFR-003: which frame shows a change, and what its latency is made of.
import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/square_timing.dart';

/// A frame from [vsync], with the given thread durations in microseconds.
FrameTiming _frame({
  required int vsync,
  int buildAfter = 1000,
  int build = 8000,
  int gap = 500,
  int raster = 6000,
}) {
  final buildStart = vsync + buildAfter;
  final buildFinish = buildStart + build;
  final rasterStart = buildFinish + gap;
  return FrameTiming(
    vsyncStart: vsync,
    buildStart: buildStart,
    buildFinish: buildFinish,
    rasterStart: rasterStart,
    rasterFinish: rasterStart + raster,
    rasterFinishWallTime: rasterStart + raster,
  );
}

void main() {
  group('changeFrame', () {
    test('is the first frame whose build starts after the event', () {
      final early = _frame(vsync: 0); // build starts at 1,000
      final first = _frame(vsync: 16000); // build starts at 17,000
      final later = _frame(vsync: 33000);
      expect(changeFrame([early, first, later], 10000), same(first));
    });

    test('skips an earlier frame that only finished after the event', () {
      // Built before the event at 10,000, rastered after it.
      final early = _frame(vsync: 0, build: 5000, raster: 20000);
      final next = _frame(vsync: 16000);
      expect(changeFrame([early, next], 10000), same(next));
    });

    test('is null when no frame qualifies', () {
      expect(changeFrame([_frame(vsync: 0)], 10000), isNull);
      expect(changeFrame(const [], 10000), isNull);
    });

    test('does not need the frames in order', () {
      final first = _frame(vsync: 16000);
      final later = _frame(vsync: 33000);
      expect(changeFrame([later, first], 10000), same(first));
    });
  });

  group('latencyOf', () {
    test('splits the latency into its parts, in milliseconds', () {
      final frame = _frame(vsync: 16000); // build 17,000 to 25,000
      final parts = latencyOf(frame, 10000);
      expect(parts.wait, 6); // vsync 16,000 - 10,000
      expect(parts.build, 8);
      expect(parts.gap, 0.5);
      expect(parts.raster, 6);
      // Raster finishes at 25,000 + 500 + 6,000 = 31,500.
      expect(parts.total, 21.5);
    });

    test('marks a frame placed more than 40 ms after the event as late', () {
      expect(latencyOf(_frame(vsync: 40000), 0).latePlaced, isFalse);
      expect(latencyOf(_frame(vsync: 40001), 0).latePlaced, isTrue);
    });
  });

  group('latencyJson', () {
    test('holds exactly the whitelisted keys', () {
      final json = latencyJson(latencyOf(_frame(vsync: 16000), 10000));
      expect(json.keys, [
        'wait_ms',
        'build_ms',
        'gap_ms',
        'raster_ms',
        'total_ms',
        'late_placed',
      ]);
      expect(json['total_ms'], 21.5);
      expect(json['late_placed'], false);
    });
  });
}
