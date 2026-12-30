// A device preview of the English date order (ZOD-L10-010; L-12).
//
// It starts the real app (the real `bootstrapOverrides`, `ZodiannApp` and
// router) over an in-memory settings store seeded with the English date order
// `DATE_ORDER` (`mdy` or `dmy`) and the language `LANGUAGE` (`en` or `he`), so
// no real storage is read or written and no app data is touched. Build it only
// as a side-by-side test app, never over the installed one:
//
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t tool/date_order_preview.dart --dart-define=DATE_ORDER=mdy
//
// Check the APK's package name is `com.zodiann.app.devicetest` before
// installing. Change the order and the language in Settings to see every date
// follow, and Hebrew stay day.month.year.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

const String _order = String.fromEnvironment('DATE_ORDER', defaultValue: 'mdy');
const String _language = String.fromEnvironment('LANGUAGE');

/// An in-memory store holding only what the preview seeds.
final class _SeededStore implements SettingsStore {
  final Map<String, Object> _values = {
    'dateOrder': _order,
    if (_language.isNotEmpty) 'language': _language,
  };

  @override
  Future<T?> read<T>(SettingsKey<T> key) async => _values[key.name] as T?;

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async =>
      _values[key.name] = value as Object;

  @override
  Future<void> remove<T>(SettingsKey<T> key) async => _values.remove(key.name);

  @override
  Future<Map<String, Object>> readAll() async => {..._values};

  @override
  Future<void> replaceAll(Map<String, Object> values) async => _values
    ..clear()
    ..addAll(values);

  @override
  Future<void> clear() async => _values.clear();
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final overrides = await bootstrapOverrides(
    store: _SeededStore(),
    deviceLocales: binding.platformDispatcher.locales,
    ephemeris: productionEphemerisDependencies(),
  );
  runApp(ProviderScope(overrides: overrides, child: const ZodiannApp()));
}
