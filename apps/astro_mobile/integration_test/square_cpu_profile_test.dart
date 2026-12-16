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
import 'dart:developer' as developer;
import 'dart:isolate' show Isolate;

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
import 'package:vm_service/vm_service_io.dart';

import 'support/full_load.dart';
import 'support/square_load.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

late vms.VmService _vm;
late String _isolateId;
var _periodMicros = 1000;

Future<void> _connect() async {
  final info = await developer.Service.controlWebServer(enable: true);
  final uri = info.serverWebSocketUri;
  expect(uri, isNotNull, reason: 'the VM service did not start');
  _vm = await vmServiceConnectUri(uri.toString());
  _isolateId = developer.Service.getIsolateId(Isolate.current)!;
  for (final (flag, value) in [
    ('profiler', 'true'),
    ('profile_period', '250'),
  ]) {
    try {
      final r = await _vm.setFlag(flag, value);
      _print('PROF setFlag $flag ${r.runtimeType}');
    } on Object catch (e) {
      _print('PROF setFlag $flag failed: $e');
    }
  }
  final flags = await _vm.getFlagList();
  final period = flags.flags?.firstWhere(
    (f) => f.name == 'profile_period',
    orElse: () => vms.Flag(),
  );
  _print('PROF profile_period=${period?.valueAsString}');
  _periodMicros = int.tryParse(period?.valueAsString ?? '') ?? 1000;
}

String _nameOf(vms.ProfileFunction f) {
  final fn = f.function;
  if (fn is vms.FuncRef) {
    final owner = fn.owner;
    final ownerName = owner is vms.ClassRef
        ? owner.name
        : owner is vms.LibraryRef
        ? owner.uri?.split('/').last
        : owner is vms.FuncRef
        ? owner.name
        : null;
    return '${ownerName ?? '?'}.${fn.name}';
  }
  if (fn is vms.NativeFunction) return 'native ${fn.name}';
  return '$fn';
}

Future<int> _now() async => (await _vm.getVMTimelineMicros()).timestamp!;

/// Runs [action] and prints the top functions by inclusive and exclusive time
/// of the samples taken meanwhile.
Future<void> _sampled(String scenario, Future<void> Function() action) async {
  final t0 = await _now();
  await action();
  final t1 = await _now();
  final cpu = await _vm.getCpuSamples(_isolateId, t0, t1 - t0);
  final functions = cpu.functions!;
  final names = [for (final f in functions) _nameOf(f)];
  final inclusive = <int, int>{};
  final exclusive = <int, int>{};
  final samples = cpu.samples ?? const <vms.CpuSample>[];
  for (final s in samples) {
    final stack = s.stack ?? const <int>[];
    if (stack.isEmpty) continue;
    exclusive.update(stack.first, (v) => v + 1, ifAbsent: () => 1);
    for (final i in stack.toSet()) {
      inclusive.update(i, (v) => v + 1, ifAbsent: () => 1);
    }
  }
  final period = (cpu.samplePeriod ?? _periodMicros) / 1000;
  _print(
    'PROF $scenario window_ms=${(t1 - t0) / 1000} samples=${samples.length} period_ms=$period',
  );
  void top(String kind, Map<int, int> ticks, int count) {
    final order = ticks.keys.toList()
      ..sort((a, b) => ticks[b]!.compareTo(ticks[a]!));
    for (final i in order.take(count)) {
      _print(
        'PROF $scenario $kind ${(ticks[i]! * period).toStringAsFixed(0)}ms ${names[i]}',
      );
    }
  }

  top('incl', inclusive, 45);
  top('excl', exclusive, 14);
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
      await _connect();

      // First render, in each mode, with the 17 x 17 control for dates.
      for (final mode in [
        SquareMode.dates,
        SquareMode.datetime,
        SquareMode.numbers,
      ]) {
        await _sampled(
          'mount ${mode.name} 61',
          () => _startAt(tester, base, mode, 61),
        );
      }
      await _sampled(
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
      await _sampled('mode numbers->dates 61', () async {
        await tester.tapAt(toDates);
        await pause(tester, const Duration(seconds: 2));
      });
      final toTime = await bringIntoView(
        tester,
        modeSegment(tester, SquareMode.datetime),
      );
      await pause(tester, const Duration(seconds: 1));
      await _sampled('mode dates->datetime 61', () async {
        await tester.tapAt(toTime);
        await pause(tester, const Duration(seconds: 2));
      });

      // The control: a selection change repaints without new labels.
      final cell = await cellPoint(tester, 2);
      await pause(tester, const Duration(seconds: 1));
      await _sampled('select cell 61 datetime', () async {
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
      await _sampled('resize dates 61 660->720', () async {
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
      final available = (await _vm.getVMTimelineFlags()).availableStreams ?? [];
      _print('PROF timeline streams $available');
      await _vm.setVMTimelineFlags([
        for (final s in available)
          if (s == 'Embedder' || s == 'GPU') s,
      ]);
      final gesture = await tester.startGesture(centre - const Offset(150, 0));
      final clock = Stopwatch()..start();
      final from = await _now();
      while (clock.elapsed < const Duration(seconds: 6)) {
        final phase = (clock.elapsedMicroseconds % 2000000) / 2000000;
        final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
        await gesture.moveTo(centre + Offset(up * 300 - 150, 0));
        await tester.pump();
      }
      final to = await _now();
      await gesture.up();
      await _vm.setVMTimelineFlags([]);
      final timeline = await _vm.getVMTimeline(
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
      await _vm.dispose();
    },
  );
}
