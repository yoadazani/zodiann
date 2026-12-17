// ZOD-NFR-001: the maximum-range crossing search on a phone, with a drag in
// parallel (NFR-P3), and Stop (the isolate really stops). It measures and
// prints; it judges nothing. A profile build only: a debug build's frame times
// mean nothing. The real Swiss Ephemeris source runs, in the device-test
// application's own storage.
// From apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true
//     -t integration_test/crossing_stop_performance_test.dart
// Check that the APK's package is com.zodiann.app.devicetest, then:
//   adb install -r -t build/app/outputs/flutter-apk/app-profile.apk
//   adb logcat -c
//   adb shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
//   adb logcat -d -s flutter   (after about 3 minutes: NFR001 lines,
//   "All tests passed!")
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming, PointerDeviceKind;

import 'package:astro_core/astro_core.dart'
    show CrossingQuerySuccess, queryCrossings;
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/toast/toast.dart';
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

const _revolution = Duration(seconds: 3);
const _stops = 10;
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
  'new_gen_gc_count',
  'old_gen_gc_count',
  'missed_frame_rasterizer_budget_count',
];

/// The figures of one run, short enough for one logcat line.
Map<String, Object?> _figures(List<FrameTiming> timings) {
  if (timings.isEmpty) return {'frame_count': 0};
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
    'intervals_over_25ms': intervals.where((i) => i > 25000).length,
  };
}

void _print(String label, Object? value) {
  // ignore: avoid_print
  print('NFR001 $label ${jsonEncode(value)}');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'the maximum-range crossing search, a parallel drag, and Stop',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 12)),
    (tester) async {
      final overrides = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: const [Locale('en')],
        ephemeris: productionEphemerisDependencies(),
      );
      await tester.pumpWidget(
        ProviderScope(overrides: overrides, child: const ZodiannApp()),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(WheelScreen), findsOneWidget);
      final l10n = ZodiannLocalizations.of(
        tester.element(find.byType(WheelScreen)),
      );

      ProviderContainer container() =>
          ProviderScope.containerOf(tester.element(find.byType(ZodiannApp)));
      WheelController controller() =>
          container().read(wheelStateProvider.notifier);
      CrossingFilter filter() =>
          container().read(wheelStateProvider).crossingFilter;
      bool computing() =>
          find.text(l10n.crossingsComputing).evaluate().isNotEmpty;
      List<ZodiannToastEntry> toasts() =>
          container().read(toastControllerProvider).entries;

      Future<void> waitUntilDone(Duration limit) async {
        final waited = Stopwatch()..start();
        while (computing()) {
          expect(waited.elapsed, lessThan(limit), reason: 'still computing');
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      // The search that runs when the screen opens.
      await waitUntilDone(const Duration(seconds: 120));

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
      final canvas = tester.getRect(find.byType(WheelCanvas));
      final geometry = WheelGeometry.fit(canvas.size, painter().proportions);
      final centre = canvas.topLeft + geometry.center;
      final radius = geometry.ringRadius(geometry.proportions.innerDiscRadius);
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      _print('env', {
        'refreshRate': tester.view.display.refreshRate,
        'width': size.width,
        'height': size.height,
        'devicePixelRatio': tester.view.devicePixelRatio,
        'semantics': SemanticsBinding.instance.semanticsEnabled,
      });

      final clock = Stopwatch()..start();
      Offset finger() =>
          centre +
          Offset.fromDirection(
            -2 *
                math.pi *
                clock.elapsedMicroseconds /
                _revolution.inMicroseconds,
            radius,
          );
      final gesture = await tester.startGesture(
        finger(),
        kind: PointerDeviceKind.touch,
      );
      // One move and one frame per display frame; [each] runs after each frame.
      Future<void> spin(Duration duration, {void Function()? each}) async {
        final end = clock.elapsed + duration;
        while (clock.elapsed < end) {
          await gesture.moveTo(finger());
          await tester.pump();
          each?.call();
        }
      }

      Future<List<FrameTiming>> measure(Future<void> Function() body) async {
        await Future<void>.delayed(const Duration(seconds: 2));
        final timings = <FrameTiming>[];
        final TimingsCallback watch = timings.addAll;
        SchedulerBinding.instance.addTimingsCallback(watch);
        await body();
        await Future<void>.delayed(const Duration(seconds: 2));
        SchedulerBinding.instance.removeTimingsCallback(watch);
        return timings;
      }

      await spin(const Duration(seconds: 3)); // warm-up

      // Baseline: the same drag with nothing computing.
      final baseline = await measure(() => spin(const Duration(seconds: 10)));
      _print('baseline', _figures(baseline));

      // The maximum range, every body but the Moon, with the drag going on.
      final from = DateTime.utc(2020);
      final to = DateTime.utc(2029, 12, 31);
      final percents = <int>[];
      var toastSeen = Duration.zero;
      int? resultAt; // engine clock, when the toast went with the result
      final searchClock = Stopwatch();
      var searchStartAt = 0;
      final during = await measure(() async {
        searchStartAt = Timeline.now;
        controller().setCrossingFilter(
          filter().copyWith(from: from, to: to, degree: 1),
        );
        searchClock.start();
        var polls = 0;
        while (searchClock.elapsed < const Duration(minutes: 3)) {
          await spin(
            const Duration(milliseconds: 100),
            each: () {
              final entries = toasts();
              if (toastSeen != Duration.zero && entries.isEmpty) {
                resultAt ??= Timeline.now;
              }
              if (entries.isNotEmpty) {
                if (toastSeen == Duration.zero) toastSeen = searchClock.elapsed;
                final match = RegExp(r'(\d+)%')
                    .firstMatch(entries.first.spec.message);
                final percent = int.tryParse(match?.group(1) ?? '');
                if (percent != null &&
                    (percents.isEmpty || percents.last != percent)) {
                  percents.add(percent);
                }
              }
            },
          );
          if (++polls % 3 == 0 && !computing()) break;
        }
        searchClock.stop();
      });
      int vsync(FrameTiming t) =>
          t.timestampInMicroseconds(FramePhase.vsyncStart);
      final split = resultAt;
      if (split != null) {
        _print(
          'during_before_result',
          _figures([
            for (final t in during)
              if (vsync(t) < split) t,
          ]),
        );
        _print(
          'during_from_result',
          _figures([
            for (final t in during)
              if (vsync(t) >= split) t,
          ]),
        );
      }
      // Every frame whose build or raster took over 10 ms: when (ms after the
      // search began), build ms, raster ms. Shows whether slow frames cluster at
      // the start, at the toast, or spread over the whole search.
      _print('slow_frames', [
        for (final t in during)
          if (t.buildDuration.inMicroseconds > 10000 ||
              t.rasterDuration.inMicroseconds > 10000)
            [
              (vsync(t) - searchStartAt) ~/ 1000,
              t.buildDuration.inMicroseconds / 1000,
              t.rasterDuration.inMicroseconds / 1000,
            ],
      ]);
      _print('during', {
        ..._figures(during),
        'search_ms': searchClock.elapsedMilliseconds,
        'toast_after_ms': toastSeen.inMilliseconds,
        'percents_seen': percents,
        'toasts_left': toasts().length,
      });
      expect(computing(), isFalse, reason: 'the search finished');
      expect(toasts(), isEmpty, reason: 'the toast went with the result');

      // Stop, ten times, at different moments of the same long search.
      final tapToUi = <int>[];
      for (var i = 1; i <= _stops; i++) {
        controller().setCrossingFilter(
          filter().copyWith(from: from, to: to, degree: 2 + i % 28),
        );
        final waited = Stopwatch()..start();
        while (!toasts().any((e) => e.spec.kind == ZodiannToastKind.progress)) {
          expect(waited.elapsed, lessThan(const Duration(seconds: 10)));
          await spin(const Duration(milliseconds: 50));
        }
        // Stop at a different point of the run each time. The whole search
        // takes about two seconds on the phone and the toast shows after 0.6 s,
        // so the steps are short.
        await spin(Duration(milliseconds: i * 100));
        final stop = find.text(l10n.crossingsStop);
        expect(stop, findsOneWidget);
        final tap = Stopwatch()..start();
        await tester.tap(stop);
        await tester.pump();
        tapToUi.add(tap.elapsedMilliseconds);
        expect(
          toasts().map((e) => e.spec.kind),
          contains(ZodiannToastKind.canceled),
        );
        expect(computing(), isFalse, reason: 'no computing text after Stop');
        expect(find.byType(WheelCrossingResults), findsNothing);
        // Let the exit report of the isolate arrive (see the instrument below).
        await spin(const Duration(milliseconds: 500));
        _print('stop', {'n': i, 'ms_after_toast_before_tap': i * 100});
        // The canceled toast stays until the user dismisses it.
        for (final entry in toasts()) {
          container().read(toastControllerProvider).dismissByUser(entry.id);
        }
        await tester.pump();
      }
      _print('stop_tap_to_ui_ms', tapToUi);
      await gesture.up();

      // A search after Stop answers correctly: it equals the same query
      // computed here.
      controller().setCrossingFilter(
        filter().copyWith(
          from: DateTime.utc(2026),
          to: DateTime.utc(2026, 12, 31),
          degree: 0,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await waitUntilDone(const Duration(seconds: 120));
      final zone = container().read(wheelTimeZoneProvider);
      final expected = queryCrossings(
        container().read(wheelEphemerisProvider),
        crossingQueryFor(filter(), zone),
      );
      expect(expected, isA<CrossingQuerySuccess>());
      final total = (expected as CrossingQuerySuccess).total;
      expect(total, greaterThan(0));
      expect(find.text(l10n.crossingsCount(total)), findsOneWidget);
      _print('after_stop_correct', {'total': total});
    },
  );
}
