// A device preview of the storage failure banner (ZOD-NFR-014; NFR-R1).
//
// It starts the real app (the real `bootstrapOverrides`, `ZodiannApp` and
// router) over a settings store that fails every call and reports the failure
// first, as the real stores do. No real storage is read, written or filled, so
// no app data is touched. Build it as a side-by-side test app, never over the
// installed one:
//
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t tool/storage_banner_preview.dart --dart-define=STORAGE_FAILURE=full
//
// `STORAGE_FAILURE` is `unavailable` (the default) or `full`.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

const String _mode = String.fromEnvironment(
  'STORAGE_FAILURE',
  defaultValue: 'unavailable',
);

/// Fails every call after reporting the failure on [reporter].
final class _FailingStore implements SettingsStore {
  _FailingStore(this.reporter, this.kind);

  final StorageFailureReporter reporter;
  final StorageFailureKind kind;

  Never _fail() {
    final failure = StorageException(kind, 'simulated by the preview');
    reporter.report(failure);
    throw failure;
  }

  @override
  Future<T?> read<T>(SettingsKey<T> key) async => _fail();

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async => _fail();

  @override
  Future<void> remove<T>(SettingsKey<T> key) async => _fail();

  @override
  Future<void> clear() async => _fail();
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final reporter = StorageFailureReporter();
  final kind = _mode == 'full'
      ? StorageFailureKind.full
      : StorageFailureKind.unavailable;
  final overrides = await bootstrapOverrides(
    store: _FailingStore(reporter, kind),
    reporter: reporter,
    deviceLocales: binding.platformDispatcher.locales,
    ephemeris: productionEphemerisDependencies(),
  );
  runApp(ProviderScope(overrides: overrides, child: const ZodiannApp()));
}
