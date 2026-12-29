// ZOD-XLS-010: the Export button and its toast on the phone, with the real app,
// the real isolate build (`buildExportBytes`) and a fake delivery (real saving
// and sharing are ZOD-XLS-011). One run walks the four states of EX-6:
// preparing with the button non-interactive, saved with Share, canceled, error.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/export_status_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
//   adb -s <device id> shell am instrument ... (or `flutter test -d <device id>`
//   with the same -PzodiannDeviceTest=true property)
import 'dart:typed_data';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/export_failure.dart';
import 'package:astro_mobile/src/export_files/file_export_delivery.dart'
    show fileExportDeliveryProvider;
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

/// Hands out the scripted outcomes of the save step and keeps what it got.
class _Delivery implements ExportDelivery {
  final outcomes = <Object>[];
  final files = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    files.add(file);
    final next = outcomes.removeAt(0);
    if (next is ExportSaveOutcome) return next;
    throw next;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

// The result is read from logcat (`adb logcat -d -s flutter`), as in ZOD-XLS-009.
void _mark(String line) {
  // ignore: avoid_print
  print('XLS010 $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Export runs the real build and walks the four toast states', (
    tester,
  ) async {
    final delivery = _Delivery();
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: const [Locale('en')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides,
          // The app's own overrides bind `exportDeliveryProvider` to this one
          // (ZOD-XLS-011), so the fake takes its place: overriding the
          // export provider again would be an error.
          fileExportDeliveryProvider.overrideWithValue(delivery),
        ],
        child: const ZodiannApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
        .go(AppRoute.square.path);
    await tester.pump(const Duration(seconds: 1));

    // The app's own texts: the test app keeps its saved language.
    final l = ZodiannLocalizations.of(
      tester.element(find.byType(ZodiannTopBar)),
    );
    ProviderContainer container() =>
        ProviderScope.containerOf(tester.element(find.byType(ZodiannApp)));
    List<ZodiannToastEntry> toasts() =>
        container().read(toastControllerProvider).entries;

    /// The Export control, whichever form the bar gives it at this width.
    Finder exportControl() => find.byWidgetPredicate(
      (w) =>
          (w is ZodiannButton && w.label == l.actionExportXlsx) ||
          (w is ZodiannIconButton && w.semanticLabel == l.actionExportXlsx),
    );
    VoidCallback? onPressed() {
      final w = tester.widget(exportControl());
      return w is ZodiannButton
          ? w.onPressed
          : (w as ZodiannIconButton).onPressed;
    }

    /// Opens the Export menu (ZOD-XLS-014) and chooses the Excel item.
    Future<void> startExport() async {
      await tester.tap(exportControl());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text(l.actionExportMenuXlsx),
        ),
      );
      // The menu closes and the bar rebuilds with both items off.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> until(bool Function() done, String what) async {
      final waited = Stopwatch()..start();
      while (!done()) {
        expect(
          waited.elapsed,
          lessThan(const Duration(seconds: 30)),
          reason: what,
        );
        // No pumpAndSettle: the preparing bar never settles.
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> dismissToast() async {
      container()
          .read(toastControllerProvider)
          .dismissByUser(toasts().single.id);
      await tester.pump();
    }

    _mark(
      'start, language ${Localizations.localeOf(tester.element(find.byType(ZodiannTopBar))).languageCode}',
    );

    // 1. Preparing, then saved (the file is the real build).
    await until(
      () => exportControl().evaluate().isNotEmpty,
      'the Export control',
    );
    delivery.outcomes.add(ExportSaveOutcome.saved);
    expect(onPressed(), isNotNull);
    await startExport();
    await tester.pump();
    expect(toasts().single.spec.kind, ZodiannToastKind.progress);
    expect(toasts().single.spec.progress, isNull);
    _mark('preparing shown, indeterminate');
    expect(onPressed(), isNull, reason: 'non-interactive while exporting');
    await until(
      () =>
          toasts().isNotEmpty &&
          toasts().single.spec.kind == ZodiannToastKind.saved,
      'saved',
    );
    expect(onPressed(), isNotNull);
    expect(toasts().single.spec.actionLabel, l.exportShare);
    final file = delivery.files.single;
    expect(
      file.name,
      matches(RegExp(r'^gann-square-of-nine_\w+_\d+x\d+\.xlsx$')),
    );
    expect(file.bytes.sublist(0, 2), Uint8List.fromList([0x50, 0x4B]));
    expect(file.bytes.length, greaterThan(1000));
    _mark('saved ok: ${file.name} ${file.bytes.length} bytes');
    await dismissToast();

    // 2. The user closes the save step: canceled.
    delivery.outcomes.add(ExportSaveOutcome.canceled);
    await startExport();
    await until(
      () =>
          toasts().isNotEmpty &&
          toasts().single.spec.kind == ZodiannToastKind.canceled,
      'canceled',
    );
    expect(onPressed(), isNotNull);
    _mark('canceled ok');
    await dismissToast();

    // 3. The save step fails: the error with its cause and remedy.
    delivery.outcomes.add(
      const ExportDeliveryException(ExportFailure.storageFull),
    );
    await startExport();
    await until(
      () =>
          toasts().isNotEmpty &&
          toasts().single.spec.kind == ZodiannToastKind.error,
      'error',
    );
    expect(toasts().single.spec.message, l.exportErrorStorage);
    expect(onPressed(), isNotNull);
    _mark('error ok: ${toasts().single.spec.message}');
    await dismissToast();
    expect(toasts(), isEmpty);
    _mark('done');
  });
}
