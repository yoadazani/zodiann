// ZOD-NFR-001: the frames of a maximum-range crossing search with NO drag: the
// frame the filter changes in, the frame the progress toast appears in, and the
// frame the result arrives in. It shows which frame is slow on its own, apart
// from the isolate and from the wheel's own drag frames. It measures and prints;
// it judges nothing. A profile build only.
// From apps/astro_mobile (the language is the app's saved one unless set):
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true [--dart-define=NFR001_LOCALE=en]
//     -t integration_test/crossing_result_frame_test.dart
// Then install, start com.zodiann.app.devicetest and read `adb logcat -d -s
// flutter`: eight lines "NFR001 idle_search_N [[ms after the change, build ms,
// raster ms], ...]" for every frame over 4 ms of build.
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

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
      const forced = String.fromEnvironment('NFR001_LOCALE');
      if (forced.isNotEmpty) {
        overrides.add(
          initialAppLocaleProvider.overrideWithValue(Locale(forced)),
        );
      }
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

      Future<void> waitUntilDone(Duration limit) async {
        final waited = Stopwatch()..start();
        while (computing()) {
          expect(waited.elapsed, lessThan(limit), reason: 'still computing');
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final from0 = DateTime.utc(2020);
      final to0 = DateTime.utc(2029, 12, 31);
      // The search that runs when the screen opens.
      await waitUntilDone(const Duration(seconds: 120));

      // No drag: how long the frames of a search take when nothing else runs.
      for (var n = 0; n < 8; n++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        final timings = <FrameTiming>[];
        final TimingsCallback watch = timings.addAll;
        SchedulerBinding.instance.addTimingsCallback(watch);
        final startAt = Timeline.now;
        controller().setCrossingFilter(
          filter().copyWith(from: from0, to: to0, degree: 1 + (n % 2) * 14 + n),
        );
        final waited = Stopwatch()..start();
        await tester.pump();
        while (computing() ||
            waited.elapsed < const Duration(milliseconds: 300)) {
          expect(waited.elapsed, lessThan(const Duration(seconds: 60)));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await Future<void>.delayed(const Duration(seconds: 1));
        SchedulerBinding.instance.removeTimingsCallback(watch);
        _print('idle_search_$n', [
          for (final t in timings)
            if (t.buildDuration.inMicroseconds > 4000)
              [
                (t.timestampInMicroseconds(FramePhase.vsyncStart) - startAt) ~/
                    1000,
                t.buildDuration.inMicroseconds / 1000,
                t.rasterDuration.inMicroseconds / 1000,
              ],
        ]);
      }
    },
  );
}
