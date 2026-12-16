// ZOD-NFR-005 investigation: the raster time of a scroll, for squares of
// different sizes, with the engine's timeline events. Measures nothing against
// a limit. A profile build only.
import 'dart:developer' as developer;
import 'dart:isolate' show Isolate;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_square/feature_square.dart' show SquareCanvas;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannTopBar;
import 'package:vm_service/vm_service.dart' as vms;
import 'package:vm_service/vm_service_io.dart';

import 'support/full_load.dart';
import 'support/square_load.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'raster time of a scroll by square size',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 15)),
    (tester) async {
      final base = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: tester.binding.platformDispatcher.locales,
        ephemeris: fullLoadDependencies(),
      );
      final info = await developer.Service.controlWebServer(enable: true);
      final vm = await vmServiceConnectUri(info.serverWebSocketUri.toString());
      await tester.pumpWidget(
        ProviderScope(
          overrides: squareOverrides(base: base),
          child: const ZodiannApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final available = (await vm.getVMTimelineFlags()).availableStreams ?? [];
      for (final side in [17, 61, 17, 61]) {
        await setUpSquare(tester, mode: SquareMode.dates, side: side);
        await bringIntoView(tester, find.byType(SquareCanvas));
        final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
        final view = tester.view.physicalSize / tester.view.devicePixelRatio;
        final centre = Offset(view.width / 2, (bar + view.height) / 2);
        final timings = <FrameTiming>[];
        void watch(List<FrameTiming> b) => timings.addAll(b);
        SchedulerBinding.instance.addTimingsCallback(watch);
        await vm.setVMTimelineFlags([
          for (final s in available)
            if (s == 'Embedder') s,
        ]);
        final gesture = await tester.startGesture(
          centre - const Offset(150, 0),
        );
        final clock = Stopwatch()..start();
        final from = (await vm.getVMTimelineMicros()).timestamp!;
        while (clock.elapsed < const Duration(seconds: 6)) {
          final phase = (clock.elapsedMicroseconds % 2000000) / 2000000;
          final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
          await gesture.moveTo(centre + Offset(up * 300 - 150, 0));
          await tester.pump();
        }
        final to = (await vm.getVMTimelineMicros()).timestamp!;
        await gesture.up();
        await vm.setVMTimelineFlags([]);
        await tester.pump(const Duration(seconds: 2));
        SchedulerBinding.instance.removeTimingsCallback(watch);
        final summary = FrameTimingSummarizer(timings).summary;
        _print(
          'PROBE side=$side frames=${timings.length} '
          'raster_avg=${summary['average_frame_rasterizer_time_millis']} '
          'raster_p99=${summary['99th_percentile_frame_rasterizer_time_millis']} '
          'raster_worst=${summary['worst_frame_rasterizer_time_millis']} '
          'build_p99=${summary['99th_percentile_frame_build_time_millis']}',
        );
        final timeline = await vm.getVMTimeline(
          timeOriginMicros: from,
          timeExtentMicros: to - from,
        );
        final totals = <String, (int, int)>{};
        final open = <String, List<int>>{};
        for (final e in timeline.traceEvents ?? const <vms.TimelineEvent>[]) {
          final json = e.json!;
          final name = '${json['name']}';
          final ph = json['ph'];
          if (ph == 'X') {
            final (n, d) = totals[name] ?? (0, 0);
            totals[name] = (n + 1, d + ((json['dur'] as num?)?.toInt() ?? 0));
          } else if (ph == 'B') {
            (open['${json['tid']}/$name'] ??= []).add(json['ts'] as int);
          } else if (ph == 'E') {
            final stack = open['${json['tid']}/$name'];
            if (stack != null && stack.isNotEmpty) {
              final (n, d) = totals[name] ?? (0, 0);
              totals[name] = (
                n + 1,
                d + (json['ts'] as int) - stack.removeLast(),
              );
            }
          }
        }
        final order = totals.keys.toList()
          ..sort((a, b) => totals[b]!.$2.compareTo(totals[a]!.$2));
        for (final name in order.take(9)) {
          final (n, d) = totals[name]!;
          _print(
            'PROBE side=$side ${(d / 1000).toStringAsFixed(0)}ms x$n $name',
          );
        }
      }
      _print('PROBE done');
      await vm.dispose();
      developer.Service.getIsolateId(Isolate.current);
    },
  );
}
