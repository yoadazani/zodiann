import 'dart:collection';

import 'package:feature_square/feature_square.dart'
    show squareDefaultsProvider, squareRestoreProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show deviceZoneNameProvider, wheelRestoreProvider;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import 'di/app_overrides.dart';
import 'di/device_zone.dart';
import 'di/ephemeris_wiring.dart';
import 'localization/app_locale_provider.dart';
import 'localization/language.dart';
import 'localization/language_choice_provider.dart';
import 'navigation/app_router.dart';
import 'restore/last_state_restore.dart';
import 'settings/date_order_store.dart';
import 'settings/square_defaults_store.dart';
import 'storage/settings_store_provider.dart';
import 'storage/square_store_provider.dart';
import 'storage/storage_failure.dart';
import 'theme/theme_mode_provider.dart';

/// Everything `main()` resolves before the first frame, as the overrides for
/// the root `ProviderScope`: the DI bindings ([appOverrides]), the position
/// source chosen from [ephemeris] (ZOD-EPH-002), the language the app starts
/// in (ZOD-L10-002: saved, or detected from [deviceLocales] and saved on the
/// first launch), the saved theme mode and the settings [store] itself
/// (ZOD-SET-003), and the device's zone name ([resolveDeviceZoneName], null
/// when unknown: ZOD-WHL-014).
///
/// [squareStore] is the saved-squares store (ZOD-DAT-002), bound to
/// `squareStoreProvider` when given; `null` binds none (Save is then disabled).
///
/// [reporter] is the one the [store] reports failures on (ZOD-NFR-014). It is
/// listened to before the first storage read, and that listener is kept for the
/// reporter's lifetime, so a failure during startup is replayed to the banner
/// once the app exists (`earlyStorageFailuresProvider`) and none is lost. A
/// store that reports elsewhere is a store the banner never hears from.
///
/// Awaited before `runApp`, so the app never shows the wrong language first and
/// never asks an unbound source for a position.
Future<List<Override>> bootstrapOverrides({
  required SettingsStore store,
  required List<Locale> deviceLocales,
  required EphemerisDependencies ephemeris,
  StorageFailureReporter? reporter,
  SquareStore? squareStore,
  Future<String?> Function() resolveDeviceZoneName = resolveDeviceZoneName,
}) async {
  final failureReporter = reporter ?? StorageFailureReporter();
  // Never cancelled: it lives as long as the reporter, which is the app.
  final heard = <StorageException>[];
  failureReporter.failures.listen(heard.add);
  final language = await loadLanguageStart(
    store: store,
    deviceLocales: deviceLocales,
  );
  final dateOrder = await loadDateOrder(store);
  final themeMode = await loadThemeMode(store);
  final squareDefaults = await loadSquareDefaults(store);
  final lastState = await loadLastState(store);
  final restore = LastStateRestore(lastState);
  final lastRoute = lastState.route;
  String? zoneName;
  try {
    zoneName = await resolveDeviceZoneName();
  } catch (_) {
    zoneName = null;
  }
  return [
    ...appOverrides,
    ...await ephemerisOverrides(ephemeris),
    storageFailureReporterProvider.overrideWithValue(failureReporter),
    earlyStorageFailuresProvider.overrideWithValue(UnmodifiableListView(heard)),
    initialAppLocaleProvider.overrideWithValue(language.locale),
    initialLanguageChoiceProvider.overrideWithValue(language.choice),
    initialDateOrderProvider.overrideWithValue(dateOrder),
    settingsStoreProvider.overrideWithValue(store),
    if (squareStore != null) squareStoreProvider.overrideWithValue(squareStore),
    initialThemeModeProvider.overrideWithValue(themeMode),
    initialSquareDefaultsProvider.overrideWithValue(squareDefaults),
    // The Square screen reads these once, when it creates its state.
    squareDefaultsProvider.overrideWith(
      (ref) => ref.watch(squareDefaultsSettingProvider),
    ),
    deviceZoneNameProvider.overrideWithValue(zoneName),
    // The last screen and what each screen shows (ZOD-DAT-007). A cold-start
    // link still wins over the restored screen (go_router).
    if (lastRoute != null)
      appRouterProvider.overrideWith((ref) {
        final router = buildAppRouter(
          initialLocation: lastRoute.path,
          screenBuilder: appScreenFor,
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    lastStateRestoreProvider.overrideWithValue(restore),
    wheelRestoreProvider.overrideWithValue(restore.takeWheel),
    squareRestoreProvider.overrideWithValue(restore.takeSquare),
  ];
}
