// ZOD-NFR-005: the 61 x 61 square's first render, its scrolling, a stand-in for
// a window resize, and the layout checks (NFR-P4). It measures and prints; the
// layout checks are assertions. A profile build only: a debug build's frame
// times mean nothing.
// From apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true
//     -t integration_test/square_render_performance_test.dart
// Check that the APK's package is com.zodiann.app.devicetest, then:
//   adb install -r -t build/app/outputs/flutter-apk/app-profile.apk
//   adb logcat -c
//   adb shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
//   adb logcat -d -s flutter   (after 20 to 30 minutes: PERF lines, "All tests
//   passed!")
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming, PointerDeviceKind;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannBreakpoint, ZodiannTopBar;

import 'support/full_load.dart';
import 'support/square_load.dart';
import 'support/square_timing.dart';

/// Frame timings arrive in batches: wait this long before reading them.
const _timingsDrain = Duration(seconds: 2);

/// The finger's sweep over the canvas, peak to peak, and the wave's period.
const _sweep = 300.0;
const _period = Duration(seconds: 2);

const _summaryKeys = [
  'frame_count',
  'average_frame_build_time_millis',
  '90th_percentile_frame_build_time_millis',
  '99th_percentile_frame_build_time_millis',
  'worst_frame_build_time_millis',
  'missed_frame_build_budget_count',
  'average_frame_rasterizer_time_millis',
  '90th_percentile_frame_rasterizer_time_millis',
  '99th_percentile_frame_rasterizer_time_millis',
  'worst_frame_rasterizer_time_millis',
  'missed_frame_rasterizer_budget_count',
];

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

int _at(FrameTiming t, FramePhase phase) => t.timestampInMicroseconds(phase);

/// The scroll figures of one run, short enough for one logcat line.
Map<String, Object?> _scrollFigures(List<FrameTiming> timings) {
  final summary = FrameTimingSummarizer(timings).summary;
  final starts = [for (final t in timings) _at(t, FramePhase.vsyncStart)];
  final intervals = [
    for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1],
  ];
  return {
    for (final key in _summaryKeys) key: summary[key],
    'worst_interval_ms': intervals.fold(0, math.max) / 1000,
    'intervals_over_25ms': intervals.where((i) => i > 25000).length,
  };
}

/// The first render's figures: the slowest frame and the first five frames.
Map<String, Object?> _mountFigures(List<FrameTiming> timings) {
  final sorted = [...timings]
    ..sort(
      (a, b) => _at(a, FramePhase.vsyncStart) - _at(b, FramePhase.vsyncStart),
    );
  double ms(int a, int b) => (b - a) / 1000;
  return {
    'frames': sorted.length,
    'slowest_build_ms': sorted
        .map(
          (t) =>
              ms(_at(t, FramePhase.buildStart), _at(t, FramePhase.buildFinish)),
        )
        .fold<double>(0, math.max),
    'slowest_raster_ms': sorted
        .map(
          (t) => ms(
            _at(t, FramePhase.rasterStart),
            _at(t, FramePhase.rasterFinish),
          ),
        )
        .fold<double>(0, math.max),
    'first5_total_ms': [
      for (final t in sorted.take(5))
        ms(_at(t, FramePhase.vsyncStart), _at(t, FramePhase.rasterFinish)),
    ],
  };
}

/// A fresh app at the square, unmounting any earlier one first.
Future<void> _start(
  WidgetTester tester,
  List<Override> base, {
  SquareMode? mode,
  int? side,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: squareOverrides(base: base, mode: mode, side: side),
      child: const ZodiannApp(),
    ),
  );
}

/// Step 1: three rounds in a rotated mode order, in each the 61 x 61 start and
/// then its 17 x 17 control.
Future<void> _firstRender(WidgetTester tester, List<Override> base) async {
  const rounds = [
    [SquareMode.numbers, SquareMode.dates, SquareMode.datetime],
    [SquareMode.dates, SquareMode.datetime, SquareMode.numbers],
    [SquareMode.datetime, SquareMode.numbers, SquareMode.dates],
  ];
  var first = true;
  for (var round = 1; round <= rounds.length; round++) {
    for (final mode in rounds[round - 1]) {
      for (final side in [61, 17]) {
        final timings = <FrameTiming>[];
        void watch(List<FrameTiming> batch) => timings.addAll(batch);
        SchedulerBinding.instance.addTimingsCallback(watch);
        final t0 = Timeline.now;
        await _start(tester, base, mode: mode, side: side);
        await pause(tester, const Duration(seconds: 2));
        await pause(tester, _timingsDrain);
        SchedulerBinding.instance.removeTimingsCallback(watch);
        expect(readSquareInputs(tester).side, side);
        final window = [
          for (final t in timings)
            if (_at(t, FramePhase.vsyncStart) >= t0 &&
                _at(t, FramePhase.vsyncStart) <= t0 + 2000000)
              t,
        ];
        expect(window, isNotEmpty);
        final json = jsonEncode(_mountFigures(window));
        _print('PERF mount ${mode.name} $side $round $json');
        if (first) {
          first = false;
          _print('PERF mount cold ${mode.name} $side $round $json');
        }
      }
    }
  }
}

/// The finger's position along one axis: a triangle wave over [_sweep],
/// starting at the low end and back there after each whole period.
double _wave(Duration elapsed) {
  final phase =
      (elapsed.inMicroseconds % _period.inMicroseconds) /
      _period.inMicroseconds;
  final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
  return up * _sweep;
}

/// Step 2: [runs] runs of 10 s of a back-and-forth drag over the canvas, along
/// [axis], at 61 x 61 in [mode].
Future<void> _scrollRuns(
  WidgetTester tester,
  SquareMode mode,
  Axis axis,
) async {
  await setUpSquare(tester, mode: mode, side: 61);
  // The canvas in the middle of the view, then the finger's start: the low end
  // of the sweep, on the canvas.
  await bringIntoView(tester, find.byType(SquareCanvas));
  final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
  final view = tester.view.physicalSize / tester.view.devicePixelRatio;
  final centre = Offset(view.width / 2, (bar + view.height) / 2);
  final low = axis == Axis.horizontal
      ? centre - const Offset(_sweep / 2, 0)
      : centre - const Offset(0, _sweep / 2);
  Offset finger(Duration elapsed) =>
      low +
      (axis == Axis.horizontal
          ? Offset(_wave(elapsed), 0)
          : Offset(0, _wave(elapsed)));
  final position = axis == Axis.horizontal
      ? horizontalScroll(tester)
      : pageScroll(tester);

  final gesture = await tester.startGesture(low, kind: PointerDeviceKind.touch);
  final clock = Stopwatch()..start();
  // Whole periods, so the finger is back at the low end after each segment.
  // Returns how far the position moved in the first second, how many frames
  // it sat at an end, and how many frames were driven.
  Future<(double, int, int)> spin(Duration duration) async {
    clock.reset();
    final start = position.pixels;
    var lowest = start;
    var highest = start;
    var clamped = 0;
    var frames = 0;
    while (clock.elapsed < duration) {
      await gesture.moveTo(finger(clock.elapsed));
      await tester.pump();
      final p = position.pixels;
      if (clock.elapsed < const Duration(seconds: 1)) {
        lowest = math.min(lowest, p);
        highest = math.max(highest, p);
      }
      if (p <= position.minScrollExtent + 0.5 ||
          p >= position.maxScrollExtent - 0.5) {
        clamped++;
      }
      frames++;
    }
    return (highest - lowest, clamped, frames);
  }

  await spin(const Duration(seconds: 4)); // warm-up
  for (var run = 1; run <= 3; run++) {
    await pause(tester, _timingsDrain);
    final timings = <FrameTiming>[];
    void watch(List<FrameTiming> batch) => timings.addAll(batch);
    SchedulerBinding.instance.addTimingsCallback(watch);
    final (moved, clamped, frames) = await spin(const Duration(seconds: 10));
    await pause(tester, _timingsDrain);
    SchedulerBinding.instance.removeTimingsCallback(watch);
    expect(
      moved,
      greaterThanOrEqualTo(100),
      reason: 'the ${axis.name} scroll moved less than 100 dp in run $run',
    );
    expect(
      clamped / frames,
      lessThanOrEqualTo(0.1),
      reason: 'the ${axis.name} scroll sat at an end for $clamped of $frames',
    );
    _print(
      'PERF scroll ${mode.name} ${axis.name} $run ${jsonEncode({..._scrollFigures(timings), 'clamped_frames': clamped, 'frames_driven': frames})}',
    );
  }
  await gesture.up();
  await pause(tester, _timingsDrain);
}

/// Step 3 and 4: stand-in resize through widths at [side] in [mode]. With
/// [timed], every step is timed as an event and, at 61 x 61, must still
/// scroll; otherwise the step only checks that the square scrolls exactly when
/// the sizer says it does.
Future<void> _resizeSeries(
  WidgetTester tester,
  SquareMode mode,
  int side, {
  required bool timed,
}) async {
  final dpr = tester.view.devicePixelRatio;
  final heightPx = tester.view.physicalSize.height;
  await setUpSquare(tester, mode: mode, side: side);
  double? lastCell;
  ZodiannBreakpoint? lastBreakpoint;
  for (var w = 320.0; w <= 1400; w += 20) {
    final timings = <FrameTiming>[];
    void watch(List<FrameTiming> batch) => timings.addAll(batch);
    if (timed) SchedulerBinding.instance.addTimingsCallback(watch);
    final t0 = Timeline.now;
    tester.view.physicalSize = Size(w * dpr, heightPx);
    await tester.pump();
    await pause(
      tester,
      timed ? _timingsDrain : const Duration(milliseconds: 300),
    );
    if (timed) SchedulerBinding.instance.removeTimingsCallback(watch);

    expect(
      tester.getSize(find.byType(SquareScreen)).width,
      closeTo(w, 1),
      reason: 'the view did not follow the override at $w dp',
    );
    final inputs = readSquareInputs(tester);
    final breakpoint = ZodiannBreakpoint.forWidth(w);
    // (a) and (c) of the plan, and no horizontal scroll of the page.
    expectScrollsAsSized(tester, viewWidth: w);

    if (timed) {
      final frame = changeFrame(timings, t0);
      expect(frame, isNotNull, reason: 'resize to $w has no frame');
      final parts = latencyOf(frame!, t0);
      _print(
        'PERF resize ${mode.name} $side ${w.toInt()} ${jsonEncode({...latencyJson(parts), 'cell_size': inputs.cellSize, 'cell_size_changed': lastCell != null && inputs.cellSize != lastCell, 'breakpoint_changed': lastBreakpoint != null && breakpoint != lastBreakpoint})}',
      );
    }
    lastCell = inputs.cellSize;
    lastBreakpoint = breakpoint;
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  // No semantics handle of the test's own, and a phone with no accessibility
  // service builds none.
  testWidgets(
    '61 x 61 square rendering',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 60)),
    (tester) async {
      final base = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: tester.binding.platformDispatcher.locales,
        ephemeris: fullLoadDependencies(),
      );
      final view = tester.view;
      _print(
        'PERF env ${jsonEncode({'refreshRate': view.display.refreshRate, 'width': view.physicalSize.width / view.devicePixelRatio, 'height': view.physicalSize.height / view.devicePixelRatio, 'devicePixelRatio': view.devicePixelRatio, 'semantics': SemanticsBinding.instance.semanticsEnabled})}',
      );

      await _firstRender(tester, base);

      // Layout on the phone as it is.
      await _start(tester, base);
      await pause(tester, const Duration(seconds: 1));
      for (final mode in SquareMode.values) {
        await setUpSquare(tester, mode: mode, side: 61);
        expectNoPageHorizontalScroll(tester);
        expect(horizontalScroll(tester).maxScrollExtent, greaterThan(0));
        await dragOutsideSquare(tester);
        _print('PERF layout ${mode.name} phone ok');
      }

      for (final mode in SquareMode.values) {
        for (final axis in [Axis.horizontal, Axis.vertical]) {
          await _scrollRuns(tester, mode, axis);
        }
      }

      addTearDown(tester.view.resetPhysicalSize);
      for (final mode in SquareMode.values) {
        await _resizeSeries(tester, mode, 61, timed: true);
        await _resizeSeries(tester, mode, 21, timed: true);
        await _resizeSeries(tester, mode, 17, timed: false);
        for (final w in [320.0, 700.0, 1100.0, 1400.0]) {
          tester.view.physicalSize = Size(
            w * tester.view.devicePixelRatio,
            tester.view.physicalSize.height,
          );
          await setUpSquare(tester, mode: mode, side: 61);
          await dragOutsideSquare(tester);
        }
        _print('PERF layout ${mode.name} resize ok');
      }
      tester.view.resetPhysicalSize();
    },
  );
}
