// ZOD-XLS-013: the degree-crossings export on the phone, with the real app and
// the real search over the real ephemeris: the Moon at 0 degrees of every sign
// over a 3,650-day range, the busiest filter the panel offers (about 1,600
// rows; the panel's filter holds one degree, so no filter reaches the 2,500-row
// display cap, which the controller test covers with 2,600 rows), and both
// files hold every row the query found. Everything is real: the search, the isolate
// file build and the delivery, which writes each file to the app's temporary
// storage; the test reads the written files back.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/crossing_export_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// The result is read from logcat (`adb logcat -d -s flutter`).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

/// How many `<row>` elements the first worksheet of the `.xlsx` [zip] holds:
/// read from the file's own bytes (the app has no archive dependency), by
/// walking the local file headers and inflating the sheet's raw deflate data.
int _sheetRows(Uint8List zip) {
  final data = ByteData.sublistView(zip);
  var at = 0;
  while (at + 30 <= zip.length &&
      data.getUint32(at, Endian.little) == 0x04034b50) {
    final method = data.getUint16(at + 8, Endian.little);
    final size = data.getUint32(at + 18, Endian.little);
    final nameLength = data.getUint16(at + 26, Endian.little);
    final extraLength = data.getUint16(at + 28, Endian.little);
    final name = utf8.decode(zip.sublist(at + 30, at + 30 + nameLength));
    final start = at + 30 + nameLength + extraLength;
    final body = zip.sublist(start, start + size);
    if (name == 'xl/worksheets/sheet1.xml') {
      final xml = utf8.decode(
        method == 8 ? ZLibDecoder(raw: true).convert(body) : body,
      );
      return '<row '.allMatches(xml).length;
    }
    at = start + size;
  }
  throw StateError('no worksheet in the file');
}

void _mark(String line) {
  // ignore: avoid_print
  print('XLS013 $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every crossing of a long Moon range is exported, not 2,500', (
    tester,
  ) async {
    final builtRows = <int>[];
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: const [Locale('en')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides,
          // The real build, but it keeps how many rows it was given.
          crossingTableBuilderProvider.overrideWithValue((
            table,
            format, {
            required sheetName,
            rightToLeft = false,
          }) {
            builtRows.add(table.rows.length);
            return buildCrossingTableBytes(
              table,
              format,
              sheetName: sheetName,
              rightToLeft: rightToLeft,
            );
          }),
        ],
        child: const ZodiannApp(),
      ),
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

    final filter = CrossingFilter(
      body: Body.moon,
      from: DateTime.utc(2026),
      to: DateTime.utc(2035, 12, 30),
    );
    container.read(wheelStateProvider.notifier).setCrossingFilter(filter);
    final zone = container.read(wheelTimeZoneProvider);
    final expected = await container
        .read(wheelCrossingSearchProvider)(
          crossingQueryFor(filter, zone, allRows: true),
          (_) {},
        )
        .result;
    expect(expected, isA<CrossingQuerySuccess>());
    final total = (expected as CrossingQuerySuccess).total;
    _mark('rows $total');
    expect(total, greaterThan(1000));
    expect(expected.rows, hasLength(total));

    for (final format in WheelCrossingExportFormat.values) {
      final clock = Stopwatch()..start();
      await container
          .read(exportControllerProvider.notifier)
          .runCrossings(l, format);
      _mark('${format.name} whole export ${clock.elapsedMilliseconds} ms');
    }

    // The files the real delivery wrote, one folder per export.
    final root = await container.read(exportDirectoryProvider)();
    expect(root.existsSync(), isTrue);
    final written = {
      for (final f in root.listSync(recursive: true).whereType<File>())
        f.uri.pathSegments.last: f,
    };
    expect(builtRows, [total, total]);
    final xlsx = written['gann-degree-crossings_20260101_20351230.xlsx']!;
    final csv = written['gann-degree-crossings_20260101_20351230.csv']!;
    final xlsxBytes = xlsx.readAsBytesSync();
    final csvBytes = csv.readAsBytesSync();
    // A zip starts with PK.
    expect(xlsxBytes.sublist(0, 2), [0x50, 0x4B]);
    // The header and one row per crossing, read back from the file.
    expect(_sheetRows(xlsxBytes), total + 1);
    expect(csvBytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(Uint8List.sublistView(csvBytes, 3));
    // The header and one line per crossing, each ended by CRLF.
    expect(text.split('\r\n').length - 1, total + 1);
    _mark('csv ${csvBytes.length} bytes, xlsx ${xlsxBytes.length} bytes');
  });
}
