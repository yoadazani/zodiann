// ZOD-NFR-005 investigation: the raster time of a vertical drag on the
// Settings screen, as a baseline for the Square screen's. Profile build only.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

import 'support/full_load.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'raster time of a drag on each other screen',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 10)),
    (tester) async {
      final base = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: tester.binding.platformDispatcher.locales,
        ephemeris: fullLoadDependencies(),
      );
      for (final route in [
        AppRoute.settings,
        AppRoute.about,
        AppRoute.square,
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              ...base,
              appRouterProvider.overrideWith((ref) {
                final router = buildAppRouter(
                  initialLocation: route.path,
                  screenBuilder: appScreenFor,
                );
                ref.onDispose(router.dispose);
                return router;
              }),
            ],
            child: const ZodiannApp(),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        final timings = <FrameTiming>[];
        void watch(List<FrameTiming> b) => timings.addAll(b);
        SchedulerBinding.instance.addTimingsCallback(watch);
        final gesture = await tester.startGesture(const Offset(200, 500));
        final clock = Stopwatch()..start();
        while (clock.elapsed < const Duration(seconds: 6)) {
          final phase = (clock.elapsedMicroseconds % 2000000) / 2000000;
          final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
          await gesture.moveTo(Offset(200, 350 + up * 300));
          await tester.pump();
        }
        await gesture.up();
        await tester.pump(const Duration(seconds: 2));
        SchedulerBinding.instance.removeTimingsCallback(watch);
        final s = FrameTimingSummarizer(timings).summary;
        _print(
          'CTRL ${route.name} frames=${timings.length} '
          'raster_avg=${s['average_frame_rasterizer_time_millis']} '
          'raster_p99=${s['99th_percentile_frame_rasterizer_time_millis']} '
          'raster_worst=${s['worst_frame_rasterizer_time_millis']} '
          'build_p99=${s['99th_percentile_frame_build_time_millis']}',
        );
      }
      _print('CTRL done');
    },
  );
}
