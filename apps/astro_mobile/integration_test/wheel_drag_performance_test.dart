// ZOD-NFR-002: frame times of a drag on the fully loaded wheel (NFR-P1). It
// measures and prints; it judges nothing. A profile build only: a debug build's
// frame times mean nothing.
// From apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true
//     -t integration_test/wheel_drag_performance_test.dart
// Check that the APK's package is com.zodiann.app.devicetest, then:
//   adb install -r -t build/app/outputs/flutter-apk/app-profile.apk
//   adb logcat -c
//   adb shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
//   adb logcat -d -s flutter   (after about 90 s: PERF lines, "All tests passed!")
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming, PointerDeviceKind;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/full_load.dart';

const _revolution = Duration(seconds: 3);
const _runs = 3;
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

/// The figures of one run, short enough for one logcat line.
Map<String, Object?> _figures(List<FrameTiming> timings) {
  final summary = FrameTimingSummarizer(timings).summary;
  final starts = [
    for (final t in timings) t.timestampInMicroseconds(FramePhase.vsyncStart),
  ];
  // A frame that starts late is a jump, however fast it was drawn.
  final intervals = [
    for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1],
  ];
  return {
    for (final key in _summaryKeys) key: summary[key],
    'worst_interval_ms': intervals.fold(0, math.max) / 1000,
    'intervals_over_25ms': intervals.where((i) => i > 25000).length,
  };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  // No semantics handle of the test's own: the wheel's semantics value changes
  // on every move, and a phone with no accessibility service builds none.
  testWidgets('frame times of a full-load wheel drag', semanticsEnabled: false, (
    tester,
  ) async {
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: tester.binding.platformDispatcher.locales,
      ephemeris: fullLoadDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));

    // The crossing search runs once when the screen opens: wait it out.
    expect(find.byType(WheelScreen), findsOneWidget);
    final l10n = ZodiannLocalizations.of(
      tester.element(find.byType(WheelScreen)),
    );
    final waited = Stopwatch()..start();
    while (find.text(l10n.crossingsComputing).evaluate().isNotEmpty) {
      expect(waited.elapsed, lessThan(const Duration(seconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    WheelPainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(WheelCanvas),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as WheelPainter;
    expect(
      painter().layers.whereType<AspectChordsLayer>().single.chords,
      hasLength(45),
    );
    expect(
      painter().layers.whereType<BodyMarkersLayer>().single.markers,
      hasLength(11),
    );

    // A circle on the inner disc's rim: on the wheel, outside the dead zone.
    final canvas = tester.getRect(find.byType(WheelCanvas));
    final geometry = WheelGeometry.fit(canvas.size, painter().proportions);
    final centre = canvas.topLeft + geometry.center;
    final radius = geometry.ringRadius(geometry.proportions.innerDiscRadius);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final screen = Offset.zero & size;
    expect(screen.contains(centre - Offset(radius, radius)), isTrue);
    expect(screen.contains(centre + Offset(radius, radius)), isTrue);

    // ignore: avoid_print
    print(
      'PERF env ${jsonEncode({'refreshRate': tester.view.display.refreshRate, 'width': size.width, 'height': size.height, 'devicePixelRatio': tester.view.devicePixelRatio, 'semantics': SemanticsBinding.instance.semanticsEnabled})}',
    );

    final clock = Stopwatch()..start();
    Offset finger() =>
        centre +
        Offset.fromDirection(
          -2 * math.pi * clock.elapsedMicroseconds / _revolution.inMicroseconds,
          radius,
        );
    final gesture = await tester.startGesture(
      finger(),
      kind: PointerDeviceKind.touch,
    );
    // One move and one frame per display frame.
    Future<void> spin(Duration duration) async {
      final end = clock.elapsed + duration;
      while (clock.elapsed < end) {
        await gesture.moveTo(finger());
        await tester.pump();
      }
    }

    await spin(const Duration(seconds: 3)); // warm-up
    for (var run = 1; run <= _runs; run++) {
      // Timings arrive in batches: let the earlier ones go by.
      await Future<void>.delayed(const Duration(seconds: 2));
      final timings = <FrameTiming>[];
      final TimingsCallback watch = timings.addAll;
      SchedulerBinding.instance.addTimingsCallback(watch);
      final before = painter().state.pointerLongitude;
      await spin(const Duration(seconds: 1));
      expect(painter().state.pointerLongitude, isNot(before));
      await spin(const Duration(seconds: 9));
      await Future<void>.delayed(const Duration(seconds: 2));
      SchedulerBinding.instance.removeTimingsCallback(watch);
      // ignore: avoid_print
      print('PERF run $run ${jsonEncode(_figures(timings))}');
    }
    await gesture.up();
  });
}
