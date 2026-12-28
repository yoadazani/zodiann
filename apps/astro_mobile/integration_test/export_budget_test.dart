// ZOD-XLS-009: the 61x61 export on the phone (EX-5, ARCH-1, NFR-P3). It
// measures and prints; it judges nothing, so one slow run cannot hide the
// others. A profile build only: a debug build's times mean nothing.
//
// Part 1, the time: every mode at 61x61, six runs each (the first of the launch
// is `cold`). A run is the call of `buildExportBytes` to the bytes written to a
// file under the system temporary directory (the file is deleted at once).
//   XLS009 time <mode> <cold|runN> <ms> ms <bytes> bytes
//
// Part 2, the frames: a continuously rotating widget, a 3 s warm-up, then three
// pairs of an export window (three exports back to back, the file written and
// deleted between them) and a baseline window of the same length with nothing
// exporting. The figures are those of ZOD-NFR-002 plus the interval cap of
// the plan (33.4 ms, two display frames).
//   XLS009 frames <n> export|baseline <json>
//
// The rules, fixed in docs/plans/ZOD-XLS-009-export-performance-budget.md
// (D5, as the owner amended it after the phone diagnosis: see "Implementation
// notes" there; the amended gate judges the build thread alone against the
// absolute rule and the raster thread and the gaps against the idle windows):
// the original rule was, on the build and raster threads p99 <= 16 ms and worst <= 32 ms, and
// the export window's worst interval <= max(33.4 ms, that pair's baseline
// worst interval), with no more intervals over 33.4 ms than the baseline.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only):
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true -t integration_test/export_budget_test.dart
// Check that the APK's package is com.zodiann.app.devicetest, then:
//   adb -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk
//   adb -s <device id> logcat -c
//   adb -s <device id> shell am start -n \
//     com.zodiann.app.devicetest/com.zodiann.app.MainActivity
//   adb -s <device id> logcat -d -s flutter   (the XLS009 lines)
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

const _runsPerMode = 6;
const _pairs = int.fromEnvironment('XLS009_PAIRS', defaultValue: 3);
// The variants of the frame part: `export` (the real export) and, to tell the
// cause of a slow frame, `spin` (the same CPU time in an isolate, no
// allocation) and `bytes` (the export without writing the file). Comma-separated.
const _variants = String.fromEnvironment(
  'XLS009_VARIANTS',
  defaultValue: 'export',
);
const _skipTime = bool.fromEnvironment('XLS009_SKIP_TIME');
const _exportsPerWindow = 3;
const _intervalCapMicros = 33400;
const _summaryKeys = [
  'frame_count',
  'average_frame_build_time_millis',
  '90th_percentile_frame_build_time_millis',
  '99th_percentile_frame_build_time_millis',
  'worst_frame_build_time_millis',
  'average_frame_rasterizer_time_millis',
  '90th_percentile_frame_rasterizer_time_millis',
  '99th_percentile_frame_rasterizer_time_millis',
  'worst_frame_rasterizer_time_millis',
];

/// A busy isolate for [ms] milliseconds: CPU, no allocation.
Future<void> _spin(int ms) => Isolate.run(() {
  final sw = Stopwatch()..start();
  var x = 1;
  while (sw.elapsedMilliseconds < ms) {
    x = (x * 1664525 + 1013904223) & 0xFFFFFFFF;
  }
  if (x == -1) throw StateError('unreachable');
});

void _print(String line) {
  // ignore: avoid_print
  print('XLS009 $line');
}

SquareSheetInput _input(SquareMode mode) => SquareSheetInput(
  mode: mode,
  size: SquareConfig.maxSize,
  anchor: switch (mode) {
    SquareMode.numbers => 1,
    SquareMode.dates => 46383,
    SquareMode.datetime => 46383.25,
  },
);

/// One export as the app will do it: the bytes on the isolate, then the file.
Future<int> _exportToFile(SquareMode mode) async {
  final exportedAt = DateTime.now().copyWith(isUtc: true);
  final bytes = await buildExportBytes(_input(mode), exportedAt: exportedAt);
  final file = File(
    '${Directory.systemTemp.path}/xls009_${mode.name}_${bytes.length}.xlsx',
  );
  await file.writeAsBytes(bytes, flush: true);
  final written = await file.length();
  await file.delete();
  expect(bytes.length, greaterThan(0));
  expect(bytes[0], 0x50); // 'P' of the ZIP signature
  expect(bytes[1], 0x4B); // 'K'
  expect(written, bytes.length);
  return bytes.length;
}

/// The figures of a window, short enough for one logcat line. The list holds
/// the frames from a little before the call, so a freeze at the call is an
/// interval too.
Map<String, Object?> _figures(List<FrameTiming> timings) {
  final summary = FrameTimingSummarizer(timings).summary;
  final starts = [
    for (final t in timings) t.timestampInMicroseconds(FramePhase.vsyncStart),
  ];
  final intervals = [
    for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1],
  ];
  return {
    for (final key in _summaryKeys) key: summary[key],
    'worst_interval_ms': intervals.fold(0, math.max) / 1000,
    'intervals_over_33_4ms': intervals
        .where((i) => i > _intervalCapMicros)
        .length,
  };
}

/// A widget that never stops drawing while [Spinner.running] is on.
class Spinner extends StatefulWidget {
  const Spinner({super.key});

  @override
  State<Spinner> createState() => SpinnerState();
}

class SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  void start() => controller.repeat();
  void stop() => controller.stop();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RotationTransition(
          turns: controller,
          child: const SizedBox(
            width: 240,
            height: 240,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFF1E88E5)),
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  test(
    'time: every mode at 61x61, six runs each',
    timeout: const Timeout(Duration(minutes: 10)),
    () async {
      var first = true;
      for (final mode in _skipTime ? <SquareMode>[] : SquareMode.values) {
        for (var run = 1; run <= _runsPerMode; run++) {
          final sw = Stopwatch()..start();
          final bytes = await _exportToFile(mode);
          final ms = sw.elapsedMilliseconds;
          final kind = first ? 'cold' : 'run$run';
          first = false;
          _print('time ${mode.name} $kind $ms ms $bytes bytes');
        }
      }
    },
  );

  testWidgets(
    'frames: an animation while the date-and-time export runs',
    timeout: const Timeout(Duration(minutes: 10)),
    semanticsEnabled: false,
    (tester) async {
      final spinner = GlobalKey<SpinnerState>();
      await tester.pumpWidget(Spinner(key: spinner));

      // Runs [body] with the animation going (after 100 ms of warm-up), collects
      // the frames from the last one before the call to the end of the body, then stops the animation so no frame outside the
      // window is drawn.
      // The vsync time of the latest frame drawn (the engine clock of
      // FrameTiming.vsyncStart), so a window keeps only its own frames: the
      // test binding keeps drawing frames after the animation stops.
      var lastFrameMicros = 0;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        lastFrameMicros = SchedulerBinding
            .instance
            .currentSystemFrameTimeStamp
            .inMicroseconds;
      });
      Future<(List<FrameTiming>, Duration)> window(
        Future<void> Function() body,
      ) async {
        final timings = <FrameTiming>[];
        final TimingsCallback watch = timings.addAll;
        SchedulerBinding.instance.addTimingsCallback(watch);
        spinner.currentState!.start();
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        // The engine's frame time is the vsync target, about one frame after the
        // frame's vsyncStart: step back one 60 Hz frame and a margin so the last
        // frame before the call is kept and a freeze at the call is an interval.
        final from = lastFrameMicros - 20000;
        final sw = Stopwatch()..start();
        await body();
        final length = sw.elapsed;
        final to = lastFrameMicros;
        spinner.currentState!.stop();
        // Timings arrive in batches: wait for them before the next window.
        await Future<void>.delayed(const Duration(seconds: 2));
        SchedulerBinding.instance.removeTimingsCallback(watch);
        final inside = [
          for (final t in timings)
            if (t.timestampInMicroseconds(FramePhase.vsyncStart) >= from &&
                t.timestampInMicroseconds(FramePhase.vsyncStart) <= to)
              t,
        ];
        _print(
          'window frames raw ${timings.length} kept ${inside.length} '
          'lead ${inside.isEmpty ? 0 : inside.first.timestampInMicroseconds(FramePhase.vsyncStart) - from} us after the start point',
        );
        return (inside, length);
      }

      // The warm-up: the animation and one export, nothing recorded.
      spinner.currentState!.start();
      await Future<void>.delayed(const Duration(seconds: 3));
      await _exportToFile(SquareMode.datetime);
      spinner.currentState!.stop();
      await Future<void>.delayed(const Duration(seconds: 2));

      for (final variant in _variants.split(',')) {
        for (var n = 1; n <= _pairs; n++) {
          final (exportFrames, length) = await window(() async {
            for (var i = 0; i < _exportsPerWindow; i++) {
              if (variant == 'spin') {
                await _spin(800);
              } else if (variant == 'bytes') {
                final bytes = await buildExportBytes(
                  _input(SquareMode.datetime),
                  exportedAt: DateTime.now().copyWith(isUtc: true),
                );
                expect(bytes, isNotEmpty);
              } else {
                await _exportToFile(SquareMode.datetime);
              }
            }
          });
          final (baselineFrames, _) = await window(
            () => Future<void>.delayed(length),
          );
          _print(
            'frames $variant $n export window ${length.inMilliseconds} ms '
            '${jsonEncode(_figures(exportFrames))}',
          );
          _print(
            'frames $variant $n baseline window ${length.inMilliseconds} ms '
            '${jsonEncode(_figures(baselineFrames))}',
          );
        }
      }
    },
  );
}
