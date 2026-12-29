// ZOD-XLS-014: the Square cell-list CSV export on the phone, with the real app:
// the largest square (61 by 61, 3,721 cells) in each mode goes through the real
// isolate build and the real delivery, which writes each file to the app's
// temporary storage; the test reads the written files back and checks the
// header, the byte-order mark and the number of data lines.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/cell_list_csv_export_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// The result is read from logcat (`adb logcat -d -s flutter`).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

void _mark(String line) {
  // ignore: avoid_print
  print('XLS014 $line');
}

const _headers = {
  SquareMode.numbers:
      'Number,Square,Square root,Ring,Angle,Direction,Highlight,Position',
  SquareMode.dates: 'Number,Date,Day,Ring,Angle,Direction,Highlight,Position',
  SquareMode.datetime:
      'Number,Date,Day,Time,Ring,Angle,Direction,Highlight,Position',
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a 61 x 61 cell list is exported as csv in every mode', (
    tester,
  ) async {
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

    // Only this run's files: an earlier run's folder (kept for the share grace
    // period) must not be the one read back. This is the test app's own
    // temporary storage.
    final exports = await container.read(exportDirectoryProvider)();
    if (exports.existsSync()) exports.deleteSync(recursive: true);

    container.read(squareStateProvider.notifier).setSize(61);
    for (final mode in SquareMode.values) {
      container.read(squareStateProvider.notifier).setMode(mode);
      final clock = Stopwatch()..start();
      await container.read(exportControllerProvider.notifier).runCellListCsv(l);
      _mark('${mode.name} whole export ${clock.elapsedMilliseconds} ms');
    }

    // The files the real delivery wrote, one folder per export.
    final root = await container.read(exportDirectoryProvider)();
    expect(root.existsSync(), isTrue);
    final written = {
      for (final f in root.listSync(recursive: true).whereType<File>())
        f.uri.pathSegments.last: f,
    };
    for (final mode in SquareMode.values) {
      final file =
          written['gann-square-of-nine_${mode.name}_61x61_cell-list.csv'];
      expect(file, isNotNull, reason: '${mode.name} file');
      final bytes = file!.readAsBytesSync();
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(Uint8List.sublistView(bytes, 3));
      final lines = text.split('\r\n')..removeLast();
      expect(lines.first, _headers[mode]);
      expect(lines, hasLength(3721 + 1), reason: '${mode.name} lines');
      _mark(
        '${mode.name} ${bytes.length} bytes, ${lines.length - 1} data lines',
      );
    }
  });
}
