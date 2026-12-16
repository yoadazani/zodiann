// ZOD-NFR-005 investigation: where the time goes when the 61 x 61 square draws
// or changes. It samples the app's own main isolate through the VM service
// (the sampling profiler DevTools uses) around each action and prints the
// functions with the most samples, and it reads the engine's GPU and embedder
// timeline for a scroll. It changes nothing in the product and judges
// nothing. A profile build only.
// From apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true
//     -t integration_test/square_cpu_profile_test.dart
// Then as the other integration tests: check the package id, adb install -r -t,
// capture `adb logcat -v time -s flutter` to a file from before the start.
import 'dart:convert';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_square/feature_square.dart' show SquareCanvas;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannTopBar;
import 'package:vm_service/vm_service.dart' as vms;

import 'support/full_load.dart';
import 'support/square_load.dart';
import 'support/vm_profile.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

Future<void> _startAt(
  WidgetTester tester,
  List<Override> base,
  SquareMode mode,
  int side,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: squareOverrides(base: base, mode: mode, side: side),
      child: const ZodiannApp(),
    ),
  );
  await pause(tester, const Duration(seconds: 2));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'where the 61 x 61 square spends its time',
    semanticsEnabled: false,
    timeout: const Timeout(Duration(minutes: 20)),
    (tester) async {
      final base = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: tester.binding.platformDispatcher.locales,
        ephemeris: fullLoadDependencies(),
      );
      await connectProfiler();

      // First render, in each mode, with the 17 x 17 control for dates.
      for (final mode in [
        SquareMode.dates,
        SquareMode.datetime,
        SquareMode.numbers,
      ]) {
        await sampled(
          'mount ${mode.name} 61',
          () => _startAt(tester, base, mode, 61),
        );
      }
      await sampled(
        'mount dates 17',
        () => _startAt(tester, base, SquareMode.dates, 17),
      );

      // A mode change at 61 x 61 (a real tap on the segment).
      await setUpSquare(tester, mode: SquareMode.numbers, side: 61);
      final toDates = await bringIntoView(
        tester,
        modeSegment(tester, SquareMode.dates),
      );
      await pause(tester, const Duration(seconds: 1));
      await sampled('mode numbers->dates 61', () async {
        await tester.tapAt(toDates);
        await pause(tester, const Duration(seconds: 2));
      });
      final toTime = await bringIntoView(
        tester,
        modeSegment(tester, SquareMode.datetime),
      );
      await pause(tester, const Duration(seconds: 1));
      await sampled('mode dates->datetime 61', () async {
        await tester.tapAt(toTime);
        await pause(tester, const Duration(seconds: 2));
      });

      // The control: a selection change repaints without new labels.
      final cell = await cellPoint(tester, 2);
      await pause(tester, const Duration(seconds: 1));
      await sampled('select cell 61 datetime', () async {
        await tester.tapAt(cell);
        await pause(tester, const Duration(seconds: 2));
      });

      // A resize that changes the cell size at 61 x 61 (dates), as the render
      // test's stand-in does.
      await setUpSquare(tester, mode: SquareMode.dates, side: 61);
      final dpr = tester.view.devicePixelRatio;
      final heightPx = tester.view.physicalSize.height;
      tester.view.physicalSize = Size(660 * dpr, heightPx);
      await pause(tester, const Duration(seconds: 2));
      await sampled('resize dates 61 660->720', () async {
        tester.view.physicalSize = Size(720 * dpr, heightPx);
        await pause(tester, const Duration(seconds: 2));
      });
      tester.view.resetPhysicalSize();
      await pause(tester, const Duration(seconds: 1));

      // Raster: the engine's GPU and embedder timeline during a horizontal
      // scroll of 61 x 61 dates.
      await setUpSquare(tester, mode: SquareMode.dates, side: 61);
      await bringIntoView(tester, find.byType(SquareCanvas));
      final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;
      final centre = Offset(view.width / 2, (bar + view.height) / 2);
      final available =
          (await profilerVm.getVMTimelineFlags()).availableStreams ?? [];
      _print('PROF timeline streams $available');
      await profilerVm.setVMTimelineFlags([
        for (final s in available)
          if (s == 'Embedder' || s == 'GPU') s,
      ]);
      final gesture = await tester.startGesture(centre - const Offset(150, 0));
      final clock = Stopwatch()..start();
      final from = await profilerNow();
      while (clock.elapsed < const Duration(seconds: 6)) {
        final phase = (clock.elapsedMicroseconds % 2000000) / 2000000;
        final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
        await gesture.moveTo(centre + Offset(up * 300 - 150, 0));
        await tester.pump();
      }
      final to = await profilerNow();
      await gesture.up();
      await profilerVm.setVMTimelineFlags([]);
      final timeline = await profilerVm.getVMTimeline(
        timeOriginMicros: from,
        timeExtentMicros: to - from,
      );
      final totals = <String, (int, int)>{};
      final open = <String, List<int>>{};
      for (final e in timeline.traceEvents ?? const <vms.TimelineEvent>[]) {
        final json = e.json!;
        final name = '${json['cat']}:${json['name']}';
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
      _print(
        'PROF scroll window_ms=${(to - from) / 1000} events=${timeline.traceEvents?.length}',
      );
      for (final name in order.take(30)) {
        final (n, d) = totals[name]!;
        _print(
          'PROF scroll timeline ${(d / 1000).toStringAsFixed(0)}ms x$n $name',
        );
      }
      _print('PROF done ${jsonEncode({'ok': true})}');
      await profilerVm.dispose();
    },
  );
}
