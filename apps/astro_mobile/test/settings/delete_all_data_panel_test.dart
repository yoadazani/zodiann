// ZOD-DAT-010: "Delete all data" through the confirmation dialog: cancelling
// leaves everything alone, confirming wipes and resets in place, and a failure
// reaches the storage banner.
import 'dart:io';

import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/settings/your_data_panel.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart' show SquareDefaults;
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/support/memory_settings_store.dart';
import 'support/fake_square_store.dart';
import 'support/saved_square.dart';

/// The panel in an app whose theme and language come from the real providers,
/// so a reset is visible in `MaterialApp`.
class _Harness extends ConsumerWidget {
  const _Harness();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    theme: ZodiannTheme.porcelain,
    darkTheme: ZodiannTheme.graphite,
    themeMode: ref.watch(themeModeProvider),
    locale: ref.watch(appLocaleProvider),
    localizationsDelegates: const [
      ZodiannLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: ZodiannLocalizations.supportedLocales,
    home: const Scaffold(body: SingleChildScrollView(child: YourDataPanel())),
  );
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required MemorySettingsStore settings,
  required SquareStore squares,
  StorageFailureReporter? reporter,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  addTearDown(tester.view.reset);
  final theReporter = reporter ?? StorageFailureReporter();
  addTearDown(theReporter.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(settings),
        squareStoreProvider.overrideWithValue(squares),
        storageFailureReporterProvider.overrideWithValue(theReporter),
        deviceLocalesProvider.overrideWithValue(const [Locale('en')]),
        initialAppLocaleProvider.overrideWithValue(const Locale('he')),
        initialThemeModeProvider.overrideWithValue(ThemeMode.dark),
        initialSquareDefaultsProvider.overrideWithValue(
          const SquareDefaults(
            mode: SquareMode.numbers,
            size: 21,
            stepHours: 6,
          ),
        ),
      ],
      child: const _Harness(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(YourDataPanel)));
}

// The panel is in Hebrew at the start (the language is `he`), English after.
const _deleteHe = 'מחיקה';
const _cancelHe = 'ביטול';
const _confirmHe = 'מחיקת כל הנתונים';

Finder _inDialog(String label) => find.descendant(
  of: find.byType(ZodiannDialog),
  matching: find.widgetWithText(ZodiannButton, label),
);

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(ZodiannButton, _deleteHe));
  await tester.pumpAndSettle();
}

/// Waits (real time) until [done] holds, for the wipe's real async work.
Future<void> _until(WidgetTester tester, Future<bool> Function() done) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 100 && !await done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });
  await tester.pumpAndSettle();
}

ThemeMode _themeMode(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

Locale? _locale(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).locale;

MemorySettingsStore _saved() =>
    MemorySettingsStore({'language': 'he', 'theme': 'dark'});

void main() {
  group('cancelling leaves all data untouched (criterion 2)', () {
    for (final dismiss in ['Cancel', 'Escape', 'scrim']) {
      testWidgets(dismiss, (tester) async {
        final settings = _saved();
        final squares = FakeSquareStore([savedSquare('a')]);
        await _pump(tester, settings: settings, squares: squares);
        expect(_themeMode(tester), ThemeMode.dark);

        await _openDialog(tester);
        switch (dismiss) {
          case 'Cancel':
            await tester.tap(_inDialog(_cancelHe));
          case 'Escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          default:
            await tester.tapAt(const Offset(5, 5));
        }
        await tester.pumpAndSettle();

        expect(find.byType(ZodiannDialog), findsNothing);
        expect(settings.clears, 0);
        expect(settings.values, {'language': 'he', 'theme': 'dark'});
        expect(squares.deleteAllCalls, 0);
        expect(squares.items, hasLength(1));
        expect(_themeMode(tester), ThemeMode.dark);
        expect(_locale(tester), const Locale('he'));
      });
    }
  });

  testWidgets(
    'confirming wipes a real saved square and resets the app in place',
    (tester) async {
      final dir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('zodiann_panel'),
      );
      final squares = (await tester.runAsync(
        () => openSquareStore(File('${dir!.path}/squares.db')),
      ))!;
      addTearDown(() async {
        await tester.runAsync(() async {
          await squares.close();
          await dir!.delete(recursive: true);
        });
      });
      await tester.runAsync(() => squares.save(savedSquare('a')));
      final settings = _saved();
      await _pump(tester, settings: settings, squares: squares);
      expect(_themeMode(tester), ThemeMode.dark);
      expect(_locale(tester), const Locale('he'));

      await _openDialog(tester);
      await tester.tap(_inDialog(_confirmHe));
      await tester.pump();
      await _until(tester, () async => (await squares.list()).isEmpty);

      expect(await tester.runAsync(squares.list), isEmpty);
      expect(settings.values, {'language': 'en'});
      expect(_themeMode(tester), ThemeMode.system);
      expect(_locale(tester), const Locale('en'));
      // The panel is English now and its Delete button is usable again.
      final delete = find.widgetWithText(ZodiannButton, 'Delete');
      expect(tester.widget<ZodiannButton>(delete).onPressed, isNotNull);
    },
  );

  testWidgets(
    'a failing settings clear reaches the banner and resets nothing',
    (tester) async {
      final settings = _saved()
        ..clearError = StorageException(StorageFailureKind.unavailable, 'x');
      final squares = FakeSquareStore([savedSquare('a')]);
      final container = await _pump(
        tester,
        settings: settings,
        squares: squares,
      );
      container.listen(storageBannerProvider, (_, _) {});

      await _openDialog(tester);
      await tester.tap(_inDialog(_confirmHe));
      await tester.pumpAndSettle();

      expect(
        container.read(storageBannerProvider),
        StorageBannerKind.unavailable,
      );
      expect(_themeMode(tester), ThemeMode.dark);
      expect(_locale(tester), const Locale('he'));
      final delete = find.widgetWithText(ZodiannButton, _deleteHe);
      expect(tester.widget<ZodiannButton>(delete).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failing squares delete: banner, settings reset, square kept', (
    tester,
  ) async {
    final settings = _saved();
    final squares = FakeSquareStore([savedSquare('a')])
      ..deleteAllError = StorageException(StorageFailureKind.unavailable, 'x');
    final container = await _pump(tester, settings: settings, squares: squares);
    container.listen(storageBannerProvider, (_, _) {});

    await _openDialog(tester);
    await tester.tap(_inDialog(_confirmHe));
    await tester.pumpAndSettle();

    expect(
      container.read(storageBannerProvider),
      StorageBannerKind.unavailable,
    );
    expect(squares.items, hasLength(1));
    expect(settings.values, {'language': 'en'});
    expect(_themeMode(tester), ThemeMode.system);
    expect(_locale(tester), const Locale('en'));
    final delete = find.widgetWithText(ZodiannButton, 'Delete');
    expect(tester.widget<ZodiannButton>(delete).onPressed, isNotNull);
  });
}
