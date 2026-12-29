// ZOD-XLS-011: the real export delivery on the phone: the app writes the file
// to temporary storage and opens the system share sheet (EX-7). The operator
// drives the sheet (the test cannot press Back or choose an app), so the test
// prints `XLS011 <phase>` markers that are read from logcat.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/export_share_test.dart
//   adb -d install -r build/app/outputs/flutter-apk/app-debug.apk
// Start the app. When logcat shows `XLS011 share sheet requested`, either press
// Back (`adb -d shell input keyevent KEYCODE_BACK`: the sheet is dismissed, the
// test then expects the Share action armed and no error) or choose a spreadsheet
// app (the file opens there; the test then expects no error).
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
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

void _mark(String line) {
  // ignore: avoid_print
  print('XLS011 $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Export writes the file and opens the share sheet', (
    tester,
  ) async {
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: const [Locale('en')],
      ephemeris: productionEphemerisDependencies(),
    );
    // The real delivery comes from `appOverrides`, inside `bootstrapOverrides`.
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));
    GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
        .go(AppRoute.square.path);
    await tester.pump(const Duration(seconds: 1));

    final l = ZodiannLocalizations.of(
      tester.element(find.byType(ZodiannTopBar)),
    );
    ProviderContainer container() =>
        ProviderScope.containerOf(tester.element(find.byType(ZodiannApp)));
    List<ZodiannToastEntry> toasts() =>
        container().read(toastControllerProvider).entries;
    Finder exportControl() => find.byWidgetPredicate(
      (w) =>
          (w is ZodiannButton && w.label == l.actionExportXlsx) ||
          (w is ZodiannIconButton && w.semanticLabel == l.actionExportXlsx),
    );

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

    Future<void> until(
      bool Function() done,
      String what, {
      Duration limit = const Duration(seconds: 30),
    }) async {
      final waited = Stopwatch()..start();
      while (!done()) {
        expect(waited.elapsed, lessThan(limit), reason: what);
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await until(() => exportControl().evaluate().isNotEmpty, 'Export');
    await startExport();
    await until(
      () =>
          toasts().isNotEmpty &&
          toasts().single.spec.kind == ZodiannToastKind.saved,
      'saved',
    );

    // The file is in the app's temporary storage, a real .xlsx.
    final root = await container().read(exportDirectoryProvider)();
    final files = (await tester.runAsync(
      () async => root.list(recursive: true).where((e) => e is File).toList(),
    ))!.cast<File>();
    // Earlier exports younger than the grace period are kept (D10): the newest
    // one is this export's.
    expect(files, isNotEmpty);
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    final exported = files.first;
    final bytes = (await tester.runAsync(exported.readAsBytes))!;
    expect(bytes.sublist(0, 2), Uint8List.fromList([0x50, 0x4B]));
    expect(bytes.length, greaterThan(1000));
    _mark(
      'saved ${exported.uri.pathSegments.last} ${bytes.length} bytes, '
      '${files.length} export file(s) kept',
    );

    // Share: the sheet opens and stays until the operator acts.
    final toast = container().read(toastControllerProvider);
    toast.fireAction(toasts().single.id);
    await tester.pump();
    expect(toasts().single.actionSpent, isTrue);
    _mark('share sheet requested');

    // Dismissed (Back): the action is armed again. A chosen app: it stays spent.
    final waited = Stopwatch()..start();
    while (toasts().single.actionSpent &&
        waited.elapsed < const Duration(seconds: 120)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      toasts().single.spec.kind,
      ZodiannToastKind.saved,
      reason: 'no error toast, whatever the sheet did',
    );
    _mark(
      toasts().single.actionSpent
          ? 'target chosen, no error'
          : 'dismissed ok, Share armed again',
    );
    expect(exported.existsSync(), isTrue, reason: 'file kept after share');
    _mark('done');
  });
}
