// ZOD-NFR-003: the time from a touch that changes the square's mode, anchor or
// size to the end of the frame that shows it (NFR-P2). It measures and prints;
// it judges nothing. A profile build only: a debug build's frame times mean
// nothing.
// From apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true
//     -t integration_test/square_refresh_latency_test.dart
// Check that the APK's package is com.zodiann.app.devicetest, then:
//   adb install -r -t build/app/outputs/flutter-apk/app-profile.apk
//   adb logcat -c
//   adb shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
//   adb logcat -d -s flutter   (after 10 to 15 minutes: PERF lines, "All tests
//   passed!")
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming, PointerDeviceKind;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

import 'support/full_load.dart';
import 'support/square_load.dart';
import 'support/square_timing.dart';

/// Frame timings arrive in batches: wait this long before reading them.
const _timingsDrain = Duration(seconds: 2);
const _repeats = 10;
const _limitMs = 100;

/// Collected latencies by `<event> <mode>`.
final Map<String, List<LatencyParts>> _results = {};
var _firstEvent = true;

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

/// The clock `Timeline.now` and the `FrameTiming` timestamps must share. Five
/// times: a change that forces a frame, and the first frame at or after the
/// reading starts within 17 ms of the end of the pump that produced it. Fails the test otherwise: no figure
/// is reported on an unchecked clock. It cannot see an offset smaller than
/// 17 ms.
Future<void> _checkClock(WidgetTester tester) async {
  final timings = <FrameTiming>[];
  void watch(List<FrameTiming> batch) => timings.addAll(batch);
  SchedulerBinding.instance.addTimingsCallback(watch);
  final readings = <(int, int)>[];
  final controller = squareContainer(tester).read(squareStateProvider.notifier);
  for (var i = 0; i < 5; i++) {
    // No frame in the 100 ms before the reading (a real delay, not a pump).
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final before = Timeline.now;
    controller.setMode(i.isEven ? SquareMode.numbers : SquareMode.dates);
    await tester.pump();
    final after = Timeline.now;
    readings.add((before, after));
    await pause(tester, const Duration(seconds: 1));
  }
  await pause(tester, _timingsDrain);
  SchedulerBinding.instance.removeTimingsCallback(watch);
  final starts = [
    for (final t in timings) t.timestampInMicroseconds(FramePhase.vsyncStart),
  ];
  // A change is followed by a short run of frames (the controls animate), so
  // "one frame" is not the test. The test: the 100 ms of idle before a reading
  // had no frame, and the first frame at or after the reading starts no later
  // than the end of the pump that produced it. Only the offsets are printed:
  // the frame list is longer than one logcat line.
  for (var i = 0; i < readings.length; i++) {
    final (before, after) = readings[i];
    final idle = starts.where(
      (s) => s >= before - 100000 && s < before - 17000,
    );
    final later = starts.where((s) => s >= before - 17000).toList()..sort();
    final first = later.isEmpty ? null : later.first;
    _print(
      'PERF clock ${i + 1} ${jsonEncode({'pump_ms': (after - before) / 1000, 'idle_frames_before': idle.length, 'first_frame_offset_ms': first == null ? null : (first - before) / 1000})}',
    );
    expect(idle, isEmpty, reason: 'a frame in the idle 100 ms before $before');
    expect(
      first,
      isNotNull,
      reason: 'no frame at or after $before: the clocks do not agree',
    );
    expect(
      first! <= after + 17000,
      isTrue,
      reason:
          'the first frame after $before starts at $first, after the pump '
          'ended at $after: the clocks do not agree',
    );
  }
  controller.setMode(SquareMode.dates);
  await pause(tester, const Duration(seconds: 1));
}

/// One timed touch at [point]. [t0] is read where D4 of the plan says:
/// before the pointer goes down for [t0BeforeDown], else just before it goes
/// up. [check] gets the canvas inputs before and after.
Future<void> _timedTap(
  WidgetTester tester, {
  required String event,
  required SquareMode mode,
  required int n,
  required Offset point,
  bool t0BeforeDown = false,
  required void Function(SquareInputs before, SquareInputs after) check,
}) async {
  final before = readSquareInputs(tester);
  final timings = <FrameTiming>[];
  void watch(List<FrameTiming> batch) => timings.addAll(batch);
  SchedulerBinding.instance.addTimingsCallback(watch);
  final int t0;
  final TestGesture gesture;
  if (t0BeforeDown) {
    t0 = Timeline.now;
    gesture = await tester.startGesture(point, kind: PointerDeviceKind.touch);
  } else {
    gesture = await tester.startGesture(point, kind: PointerDeviceKind.touch);
    t0 = Timeline.now;
  }
  await gesture.up();
  await tester.pump();
  await pause(tester, _timingsDrain);
  SchedulerBinding.instance.removeTimingsCallback(watch);

  check(before, readSquareInputs(tester));
  final frame = changeFrame(timings, t0);
  expect(
    frame,
    isNotNull,
    reason: '$event ${mode.name} $n has no change frame',
  );
  final parts = latencyOf(frame!, t0);
  (_results['$event ${mode.name}'] ??= []).add(parts);
  final line =
      'PERF event $event ${mode.name} $n ${jsonEncode(latencyJson(parts))}';
  _print(line);
  if (_firstEvent) {
    _firstEvent = false;
    _print('PERF cold $event ${mode.name} ${jsonEncode(latencyJson(parts))}');
  }
}

void _summarize() {
  for (final entry in _results.entries) {
    final totals = [for (final p in entry.value) p.total]..sort();
    _print(
      'PERF summary ${entry.key} ${jsonEncode({'count': totals.length, 'median_ms': totals[totals.length ~/ 2], 'max_ms': totals.last, 'over_${_limitMs}ms': totals.where((t) => t > _limitMs).length, 'late_placed': entry.value.where((p) => p.latePlaced).length})}',
    );
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  // No semantics handle of the test's own, and a phone with no accessibility
  // service builds none.
  testWidgets(
    'square refresh latency on mode, anchor and size changes',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 45)),
    (tester) async {
      final base = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: tester.binding.platformDispatcher.locales,
        ephemeris: fullLoadDependencies(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: squareOverrides(base: base),
          child: const ZodiannApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SquareScreen), findsOneWidget);
      expect(find.byType(WheelScreen), findsNothing);

      final view = tester.view;
      _print(
        'PERF env ${jsonEncode({'refreshRate': view.display.refreshRate, 'width': view.physicalSize.width / view.devicePixelRatio, 'height': view.physicalSize.height / view.devicePixelRatio, 'devicePixelRatio': view.devicePixelRatio, 'semantics': SemanticsBinding.instance.semanticsEnabled})}',
      );

      await _checkClock(tester);

      // Mode: all six ordered transitions, chained, ten laps of each.
      await setUpSquare(tester, mode: SquareMode.numbers, side: 61);
      const cycles = [
        [SquareMode.dates, SquareMode.datetime, SquareMode.numbers],
        [SquareMode.datetime, SquareMode.dates, SquareMode.numbers],
      ];
      for (var lap = 1; lap <= _repeats; lap++) {
        for (final cycle in cycles) {
          for (final to in cycle) {
            final from = readSquareInputs(tester).mode;
            await _timedTap(
              tester,
              event: 'mode ${from.name}->${to.name}',
              mode: to,
              n: lap,
              point: await bringIntoView(tester, modeSegment(tester, to)),
              check: (before, after) {
                expect(after.mode, to);
                expect(after.side, 61);
                expect(after.mode, isNot(before.mode));
              },
            );
          }
        }
      }

      // Anchor: "Anchor to today / now", after the anchor was put on
      // another day.
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        for (var n = 1; n <= _repeats; n++) {
          await setUpSquare(tester, mode: mode, side: 61, anchorDaysBack: 1);
          final point = await bringIntoView(tester, anchorShortcut(tester));
          await pause(tester, const Duration(seconds: 1));
          await _timedTap(
            tester,
            event: 'anchor',
            mode: mode,
            n: n,
            point: point,
            check: (before, after) {
              expect(after.anchor, isNot(before.anchor));
              expect(after.mode, before.mode);
              expect(after.side, before.side);
            },
          );
        }
      }

      // Size down: the 21 x 21 preset, from 61 x 61.
      for (final mode in SquareMode.values) {
        for (var n = 1; n <= _repeats; n++) {
          await setUpSquare(tester, mode: mode, side: 61);
          final point = await bringIntoView(tester, sizePreset(21));
          await pause(tester, const Duration(seconds: 1));
          await _timedTap(
            tester,
            event: 'size 61->21',
            mode: mode,
            n: n,
            point: point,
            check: (before, after) {
              expect(before.side, 61);
              expect(after.side, 21);
              expect(after.mode, before.mode);
            },
          );
        }
      }

      // Size up to 61 x 61. Dates and date and time: "Show up to today /
      // now" with an anchor too far back; numbers: a typed count, committed
      // by the touch that leaves the field.
      for (final mode in SquareMode.values) {
        for (var n = 1; n <= _repeats; n++) {
          if (mode == SquareMode.numbers) {
            await setUpSquare(tester, mode: mode, side: 17, customSize: true);
            // A user taps the field (it takes focus), types, then touches
            // elsewhere, which leaves the field and applies the count.
            final field = await bringIntoView(tester, cellsField());
            await tester.tapAt(field);
            await tester.pump(const Duration(milliseconds: 300));
            await tester.enterText(cellsField(), '3721');
            await tester.pump();
            final point = await bringIntoView(
              tester,
              find.byType(SquareCellsSummary),
            );
            await pause(tester, const Duration(seconds: 1));
            await _timedTap(
              tester,
              event: 'size 17->61',
              mode: mode,
              n: n,
              point: point,
              t0BeforeDown: true,
              check: (before, after) {
                expect(before.side, 17);
                if (after.side != 61) {
                  _print('PERF not_measured size 17->61 numbers $n');
                }
                expect(after.side, 61);
              },
            );
          } else {
            await setUpSquare(
              tester,
              mode: mode,
              side: 17,
              anchorDaysBack: mode == SquareMode.dates ? 4000 : 700,
            );
            final point = await bringIntoView(tester, showTodayButton(tester));
            await pause(tester, const Duration(seconds: 1));
            await _timedTap(
              tester,
              event: 'size 17->61',
              mode: mode,
              n: n,
              point: point,
              check: (before, after) {
                expect(before.side, 17);
                expect(after.side, 61);
                expect(after.anchor, before.anchor);
              },
            );
          }
        }
      }

      // Reference: selecting a cell repaints without laying the labels out
      // again. Two cells alternate.
      for (final mode in SquareMode.values) {
        await setUpSquare(tester, mode: mode, side: 61);
        for (var n = 1; n <= _repeats; n++) {
          final cell = n.isOdd ? 2 : 3;
          final point = await cellPoint(tester, cell);
          await pause(tester, const Duration(seconds: 1));
          await _timedTap(
            tester,
            event: 'select cell',
            mode: mode,
            n: n,
            point: point,
            check: (before, after) {
              expect(after.selectedCell, cell);
              expect(after.selectedCell, isNot(before.selectedCell));
              expect(after.mode, before.mode);
              expect(after.side, before.side);
              expect(after.anchor, before.anchor);
              expect(after.cellSize, before.cellSize);
            },
          );
        }
      }

      _summarize();
    },
  );
}
