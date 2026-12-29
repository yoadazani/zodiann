// ZOD-XLS-015: how much memory the image export needs on the phone. The
// resident set size of the app is sampled every few milliseconds while the
// largest square (61 by 61) is exported once, in one process per format (build
// with --dart-define=MEM_FORMAT=png or pdf). The numbers are printed (XLS015MEM
// lines in logcat); the test fails only when the PDF export needs more than the
// budget below above its starting point.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/image_export_memory_test.dart \
//     --dart-define=MEM_FORMAT=pdf
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat, PlatformDispatcher;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme, ImageExportFormat;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

/// What the PDF export of the largest square may need above where it started.
const int _pdfBudgetMb = 300;

void _mark(String line) {
  // ignore: avoid_print
  print('XLS015MEM $line');
}

int _mb(int bytes) => (bytes / (1024 * 1024)).round();

/// Runs [action] and returns the most the resident set grew above its start.
Future<int> _peakAbove(Future<void> Function() action) async {
  final start = ProcessInfo.currentRss;
  var peak = start;
  final timer = Timer.periodic(const Duration(milliseconds: 5), (_) {
    final rss = ProcessInfo.currentRss;
    if (rss > peak) peak = rss;
  });
  try {
    await action();
  } finally {
    timer.cancel();
  }
  final end = ProcessInfo.currentRss;
  if (end > peak) peak = end;
  _mark('start ${_mb(start)} MB, peak ${_mb(peak)} MB, end ${_mb(end)} MB');
  return peak - start;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the largest square as PNG and as PDF', (tester) async {
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: const [Locale('en')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZodiannApp)),
    );
    final l = lookupZodiannLocalizations(const Locale('en'));
    final controller = container.read(exportControllerProvider.notifier);
    container.read(squareStateProvider.notifier)
      ..setMode(SquareMode.datetime)
      ..setSize(61);

    // One export per process, so memory the system has not yet taken back from
    // an earlier export does not hide this one's need. A small square first
    // warms the fonts, the shaders and the code paths.
    // MEM_FORMAT: png and pdf run the whole export; render only draws the image
    // and drops it; raw draws it and reads its pixels (the PDF's input).
    const phase = String.fromEnvironment('MEM_FORMAT');
    final format = phase == 'pdf'
        ? ImageExportFormat.pdf
        : ImageExportFormat.png;
    Future<void> run() async {
      if (phase == 'render' || phase == 'raw') {
        final (image, _) = await renderScreenToImage(
          target: ImageExportTarget.square,
          theme: ExportImageTheme.light,
          container: container,
          locale: const Locale('en'),
          view: PlatformDispatcher.instance.views.first,
        );
        if (phase == 'raw') {
          await image.toByteData(format: ImageByteFormat.rawStraightRgba);
        }
        image.dispose();
        return;
      }
      await controller.runImage(
        l,
        ImageExportTarget.square,
        ExportImageTheme.light,
        format,
      );
    }

    container.read(squareStateProvider.notifier).setSize(9);
    await run();
    container.read(squareStateProvider.notifier).setSize(61);
    final before = ProcessInfo.maxRss;
    final growth = await _peakAbove(run);
    _mark(
      '${format.name} 61x61 growth ${_mb(growth)} MB, '
      'process peak ${_mb(ProcessInfo.maxRss)} MB (before ${_mb(before)} MB)',
    );
    if (phase == 'pdf') {
      expect(growth, lessThan(_pdfBudgetMb * 1024 * 1024));
    }
  });
}
