// ZOD-L10-006 (L-7): the Saved squares list and the export toast in Hebrew on a
// phone, with the real font. The first test draws the list with Latin, Hebrew
// and mixed names and a date-time anchor and runs the glyph-position probe; the
// second runs a real export (the real isolate build, a capturing delivery) and
// holds the Hebrew toast. Each screen is held so it can be captured. The
// exported bytes are written to the app's cache so the file can be pulled and
// read off the phone.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/bidi_saved_export_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// then start the app and read the result from `adb logcat -d -s flutter`.
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export_files/file_export_delivery.dart'
    show fileExportDeliveryProvider;
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../test/localization/support/memory_settings_store.dart';
import '../test/saved/fake_square_store.dart';
import '../test/support/latin_isolation_probe.dart';

void _mark(String line) {
  // ignore: avoid_print
  print('L10006B $line');
}

class _Delivery implements ExportDelivery {
  final files = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    files.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Saved squares list in Hebrew', (tester) async {
    final overrides = await bootstrapOverrides(
      store: MemorySettingsStore(),
      squareStore: FakeSquareStore([
        fakeSquare('Gann 2026', mode: SquareMode.numbers, size: 17),
        fakeSquare('ריבוע שלי', mode: SquareMode.dates, day: 2),
        fakeSquare('Gann 2026 ריבוע', mode: SquareMode.datetime, day: 21),
        fakeSquare('BTC/USD Q3', mode: SquareMode.datetime, size: 13, day: 5),
        fakeSquare('ריבוע SPX 500 שבועי', mode: SquareMode.dates, day: 9),
      ]),
      deviceLocales: const [Locale('he')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));
    GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
        .go(AppRoute.saved.path);
    await _settle(tester);
    final r = scanLatinIsolation(tester);
    _mark(
      'saved runs ${r.runs} kinds ${r.kinds.toList()..sort()} '
      'unisolated ${r.unisolated.length} scrambled ${r.scrambled.length}',
    );
    for (final u in r.unisolated) {
      _mark('saved UNISOLATED $u');
    }
    for (final s in r.scrambled) {
      _mark('saved SCRAMBLED $s');
    }
    expect(r.unisolated, isEmpty);
    expect(r.scrambled, isEmpty);
    expect(r.kinds, contains('unit'));
    expect(tester.takeException(), isNull);
    _mark('saved HOLD');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 14)),
    );
    _mark('saved done');
  });

  testWidgets('the export toast in Hebrew', (tester) async {
    final delivery = _Delivery();
    final overrides = await bootstrapOverrides(
      store: MemorySettingsStore(),
      deviceLocales: const [Locale('he')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides,
          fileExportDeliveryProvider.overrideWithValue(delivery),
        ],
        child: const ZodiannApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
        .go(AppRoute.square.path);
    await tester.pump(const Duration(seconds: 1));
    final l = ZodiannLocalizations.of(
      tester.element(find.byType(ZodiannTopBar)),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZodiannApp)),
    );
    List<ZodiannToastEntry> toasts() =>
        container.read(toastControllerProvider).entries;

    final control = find.byWidgetPredicate(
      (w) =>
          (w is ZodiannButton && w.label == l.actionExportXlsx) ||
          (w is ZodiannIconButton && w.semanticLabel == l.actionExportXlsx),
    );
    await tester.tap(control);
    await tester.pump(const Duration(milliseconds: 500));
    // The Excel item is first; its Hebrew label carries isolate marks, so it is
    // found by position, not by its raw text.
    await tester.tap(find.byType(MenuItemButton).first);
    await tester.pump();
    final waited = Stopwatch()..start();
    while (toasts().isEmpty ||
        toasts().single.spec.kind != ZodiannToastKind.saved) {
      expect(waited.elapsed, lessThan(const Duration(seconds: 40)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 600));

    final file = delivery.files.single;
    final bytes = Uint8List.fromList(file.bytes);
    final dir = Directory.systemTemp;
    await tester.runAsync(
      () => File('${dir.path}/l10006_export.xlsx').writeAsBytes(bytes),
    );
    _mark('export ${file.name} ${bytes.length} bytes at ${dir.path}');
    final message = toasts().single.spec.message;
    _mark(
      'toast message has ${message.runes.where((c) => c == 0x2066).length} '
      'LRI and ${message.runes.where((c) => c == 0x2069).length} PDI',
    );
    final r = scanLatinIsolation(tester);
    _mark(
      'toast runs ${r.runs} kinds ${r.kinds.toList()..sort()} '
      'unisolated ${r.unisolated.length} scrambled ${r.scrambled.length}',
    );
    for (final u in r.unisolated) {
      _mark('toast UNISOLATED $u');
    }
    expect(r.unisolated, isEmpty);
    expect(r.scrambled, isEmpty);
    expect(
      message,
      contains('\u2066${file.name}\u2069'),
      reason: 'the file name is one isolate in the toast',
    );
    expect(tester.takeException(), isNull);
    _mark('toast HOLD');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 14)),
    );
    _mark('toast done');
  });
}
