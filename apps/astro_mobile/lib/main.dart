import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

import 'src/about/about_licenses.dart';
import 'src/app.dart';
import 'src/bootstrap.dart';
import 'src/di/ephemeris_wiring.dart';
import 'src/storage/open_app_square_store.dart';

Future<void> main() =>
    startZodiann(ephemeris: productionEphemerisDependencies());

/// Starts the app with the position-source dependencies [ephemeris] and the
/// saved-squares opener [openSquareStore] (ZOD-DAT-002; production by default,
/// which finds no platform directory under test and so binds no store). Tests
/// that run the real startup pass fakes.
Future<void> startZodiann({
  required EphemerisDependencies ephemeris,
  Future<SquareStore?> Function(StorageFailureReporter) openSquareStore =
      openProductionSquareStore,
}) async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // The bundled fonts' OFL texts, for the licence registry (ZOD-ABT-007).
  registerBundledFontLicenses();
  final reporter = StorageFailureReporter();
  // Built here, never at import time: SharedPreferencesAsync needs the
  // platform plugin registered.
  final overrides = await bootstrapOverrides(
    store: PrefsSettingsStore(SharedPreferencesAsync(), reporter: reporter),
    reporter: reporter,
    squareStore: await openSquareStore(reporter),
    deviceLocales: binding.platformDispatcher.locales,
    ephemeris: ephemeris,
  );
  runApp(ProviderScope(overrides: overrides, child: const ZodiannApp()));
}
