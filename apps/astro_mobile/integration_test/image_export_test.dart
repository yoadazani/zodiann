// ZOD-XLS-015: the PNG and PDF screen export on the phone, with the real app:
// the real off-screen render, the real encoders and the real delivery, which
// writes each file to the app's temporary storage. The test reads the files
// back and checks the signature, the size, the corner colour (the export theme's
// surface, whatever the app shows) and, for a PDF, the header and the one page.
// Timings and sizes are printed for the record.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/image_export_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// The result is read from logcat (`adb logcat -d -s flutter`).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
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

void _mark(String line) {
  // ignore: avoid_print
  print('XLS015 $line');
}

Color _surface(ExportImageTheme theme) =>
    (theme == ExportImageTheme.light
            ? ZodiannTheme.porcelain
            : ZodiannTheme.graphite)
        .extension<ZodiannSurfaces>()!
        .surface;

int _u32(Uint8List b, int at) =>
    b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every screen, theme and format exports a real file', (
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
    final en = lookupZodiannLocalizations(const Locale('en'));
    final he = lookupZodiannLocalizations(const Locale('he'));
    final controller = container.read(exportControllerProvider.notifier);

    final exports = await container.read(exportDirectoryProvider)();
    if (exports.existsSync()) exports.deleteSync(recursive: true);

    Future<File> run(
      ImageExportTarget target,
      ExportImageTheme theme,
      ImageExportFormat format, {
      ZodiannLocalizations? l,
    }) async {
      final before = exports.existsSync()
          ? exports.listSync(recursive: true).whereType<File>().length
          : 0;
      final clock = Stopwatch()..start();
      await controller.runImage(l ?? en, target, theme, format);
      final ms = clock.elapsedMilliseconds;
      final files = exports.listSync(recursive: true).whereType<File>().toList()
        ..sort(
          (a, b) => a.statSync().modified.compareTo(b.statSync().modified),
        );
      expect(files.length, before + 1, reason: 'one new file');
      final file = files.last;
      _mark('${file.uri.pathSegments.last} ${file.lengthSync()} bytes, $ms ms');
      return file;
    }

    Future<void> checkPng(File file, ExportImageTheme theme) async {
      final bytes = file.readAsBytesSync();
      expect(bytes.sublist(0, 8), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      final width = _u32(bytes, 16);
      final height = _u32(bytes, 20);
      expect(width <= maxImageSide && height <= maxImageSide, isTrue);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final data = (await frame.image.toByteData())!;
      final px = data.buffer.asUint8List();
      final want = _surface(theme);
      expect(
        [px[8], px[9], px[10]],
        [
          (want.r * 255).round(),
          (want.g * 255).round(),
          (want.b * 255).round(),
        ],
        reason: 'corner is the ${theme.name} surface',
      );
      _mark('${file.uri.pathSegments.last} ${width}x$height px');
      frame.image.dispose();
      codec.dispose();
    }

    /// The PDF's pixels are the PNG's, exactly (both are opaque), on the real
    /// raster path: what reading the image in bands of rows must not change.
    Future<void> checkPdfMatchesPng(File png, File pdf) async {
      final codec = await ui.instantiateImageCodec(png.readAsBytesSync());
      final frame = await codec.getNextFrame();
      final px = (await frame.image.toByteData())!.buffer.asUint8List();
      final bytes = pdf.readAsBytesSync();
      final text = String.fromCharCodes(bytes);
      final length = int.parse(
        RegExp(
          r'/Subtype /Image[^>]*?/Length (\d+)',
          dotAll: true,
        ).firstMatch(text)!.group(1)!,
      );
      final start =
          text.indexOf('stream\n', text.indexOf('/Subtype /Image')) + 7;
      expect(text.substring(start + length), startsWith('\nendstream'));
      final rgb = zlib.decode(bytes.sublist(start, start + length));
      final pixels = frame.image.width * frame.image.height;
      expect(rgb.length, pixels * 3);
      var differing = 0;
      for (var i = 0; i < pixels; i++) {
        if (px[i * 4 + 3] != 255 ||
            rgb[i * 3] != px[i * 4] ||
            rgb[i * 3 + 1] != px[i * 4 + 1] ||
            rgb[i * 3 + 2] != px[i * 4 + 2]) {
          differing++;
        }
      }
      _mark(
        '${pdf.uri.pathSegments.last} differs from the PNG in $differing '
        'of $pixels pixels',
      );
      expect(differing, 0);
      frame.image.dispose();
      codec.dispose();
    }

    void checkPdf(File file) {
      final bytes = file.readAsBytesSync();
      final text = String.fromCharCodes(bytes);
      expect(text, startsWith('%PDF-1.4'));
      expect(text.trimRight(), endsWith('%%EOF'));
      expect(text, contains('/Count 1'));
    }

    // The wheel, in both themes and formats.
    await checkPng(
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.light,
        ImageExportFormat.png,
      ),
      ExportImageTheme.light,
    );
    await checkPng(
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.dark,
        ImageExportFormat.png,
      ),
      ExportImageTheme.dark,
    );
    checkPdf(
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.light,
        ImageExportFormat.pdf,
      ),
    );
    // The wheel's PDF against its PNG.
    await checkPdfMatchesPng(
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.dark,
        ImageExportFormat.png,
      ),
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.dark,
        ImageExportFormat.pdf,
      ),
    );
    // The same wheel in Hebrew.
    await checkPng(
      await run(
        ImageExportTarget.wheel,
        ExportImageTheme.dark,
        ImageExportFormat.png,
        l: he,
      ),
      ExportImageTheme.dark,
    );

    // A small and the largest square, in each mode for the largest.
    final square = container.read(squareStateProvider.notifier);
    square
      ..setMode(SquareMode.dates)
      ..setSize(9);
    await checkPng(
      await run(
        ImageExportTarget.square,
        ExportImageTheme.light,
        ImageExportFormat.png,
      ),
      ExportImageTheme.light,
    );
    // A small square's PDF against its PNG.
    await checkPdfMatchesPng(
      await run(
        ImageExportTarget.square,
        ExportImageTheme.dark,
        ImageExportFormat.png,
      ),
      await run(
        ImageExportTarget.square,
        ExportImageTheme.dark,
        ImageExportFormat.pdf,
      ),
    );
    square.setSize(61);
    for (final mode in SquareMode.values) {
      square.setMode(mode);
      await checkPng(
        await run(
          ImageExportTarget.square,
          ExportImageTheme.dark,
          ImageExportFormat.png,
        ),
        ExportImageTheme.dark,
      );
    }
    // The largest square, as a PDF built in bands of rows, against its PNG.
    await checkPdfMatchesPng(
      await run(
        ImageExportTarget.square,
        ExportImageTheme.light,
        ImageExportFormat.png,
      ),
      await run(
        ImageExportTarget.square,
        ExportImageTheme.light,
        ImageExportFormat.pdf,
      ),
    );
  });
}
